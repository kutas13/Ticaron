// G09: Oyuncular arası ticaret pazarı, istemci tarafı: saf kurallar (nakliye, bozulma, fiyat bandı),
// sunucu cevaplarının modelleri, RPC istemcisi ve bekleyen işlem kuyruğu.
//
// Bütün işlemler sunucuda doğrulanır ve atomiktir (supabase/ticaret.sql). Karşı taraflar GERÇEK oyunculardır;
// bu dosya hiçbir ilan, teklif ya da oyuncu üretmez. Sunucu kurulu değilse, çevrimdışıysa ya da misafir
// moddaysa hiçbir çağrı oyunu durdurmaz: durum "sunucu kurulumu gerekli" / "giriş gerekli" olur.
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'filter.dart';
import 'game.dart';
import 'online.dart';

// --- Saf kurallar (sunucuyla aynı formüller) ---

/// Satıcıdan kesilen pazar komisyonu.
const ticaretKomisyonu = 0.01;

/// Emanetteki (soğuk depo) ve soğuk zincirli araçtaki bozulabilir malın ömür çarpanı.
const ticaretSogukOmur = 1.6;

bool ticaretSoguk(String mal) {
  final u = malUrunu(mal);
  return u != null && urunOmru(u.$1, u.$2).soguk;
}

int? ticaretOmru(String mal) {
  final u = malUrunu(mal);
  return u == null ? null : urunOmru(u.$1, u.$2).gun;
}

/// İki il arası ticaret nakliyesi (sunucudaki tic_nakliye ile aynı): oyunun başındaki fiyatlarla en ucuz
/// tır/kamyonet karışımı, soğuk zincir isteyen mal frigorifik araçla %25 pahalı, 12 saat hazırlık.
Nakliye ticaretNakliyesi(String mal, double miktar, int a, int b) => nakliyeHesapla(miktar / malPaletBasi(mal), mesafe(a, b),
    ucretCarpani: ticaretSoguk(mal) ? 1 + frigorifikFarki : 1, hazirlik: 12);

/// Bozulabilir malın [sn] gerçek saniye sonra kalan miktarı (1 oyun günü = 60 sn): miktar x exp(-gün / (ömür x çarpan)).
double ticaretBozulma(String mal, double miktar, double sn, {double carpan = ticaretSogukOmur}) {
  final o = ticaretOmru(mal);
  if (o == null || o <= 0 || sn <= 0 || miktar <= 0) return miktar;
  return miktar * exp(-(sn / gunSuresi) / (o * carpan));
}

/// Yolda kalan miktar: soğuk ürün frigorifikte, diğer bozulabilir mal normal araçta taşınır.
double ticaretYoldaKalan(String mal, double miktar, double sn) =>
    ticaretBozulma(mal, miktar, sn, carpan: ticaretSoguk(mal) ? ticaretSogukOmur : 1);

/// Sunucu hata kodlarının oyuncuya gösterilecek açıklaması.
String ticaretHataMesaji(String kod) => switch (kod) {
      'giris_yok' => 'Ticaret için giriş yapmalısın.',
      'engelli' => 'Hesabın ticaretten engellenmiş.',
      'sirket_yok' => 'Şirketin henüz sunucuda yok; biraz oynayıp bulut kaydının gitmesini bekle.',
      'bakiye_yetersiz' => 'Ticaret hesabında yeterli para yok. Önce para yatır.',
      'karsi_bakiye_yetersiz' => 'Karşı tarafın ticaret hesabında yeterli para yok.',
      'stok_yetersiz' => 'Ticaret stoğunda o ilde yeterli mal yok.',
      'fiyat_bandi' => 'Fiyat piyasa bandının dışında (vergi kaçırma ve para aktarmaya karşı sınır).',
      'gunluk_yatirma_siniri' => 'Bugünkü yatırma sınırına ulaştın.',
      'hesap_siniri' => 'Ticaret hesabında tutabileceğin en yüksek tutara ulaştın.',
      'gunluk_islem_siniri' => 'Bugünkü ticaret hacmi sınırına ulaştın.',
      'karsi_taraf_siniri' => 'Karşı tarafın bugünkü ticaret sınırı doldu.',
      'kendine_satis' => 'Kendi ilanına alım/satım yapamazsın.',
      'ilan_yok' => 'İlan bulunamadı.',
      'ilan_kapali' => 'İlan artık açık değil.',
      'ilan_siniri' => 'En çok 20 açık ilanın olabilir.',
      'teklif_yok' => 'Teklif bulunamadı.',
      'teklif_kapali' => 'Teklif artık geçerli değil.',
      'teklif_var' => 'Bu ilana zaten bekleyen bir teklifin var.',
      'teklif_siniri' => 'Çok fazla bekleyen teklifin var.',
      'karsi_tarafi_bekle' => 'Karşı tarafın cevabı bekleniyor.',
      'miktar_gecersiz' => 'Miktar geçersiz (en az sipariş ya da kalan miktar).',
      'en_az_gecersiz' => 'En az sipariş miktarı geçersiz.',
      'fiyat_gecersiz' => 'Fiyat geçersiz.',
      'tutar_gecersiz' => 'Tutar geçersiz.',
      'sure_gecersiz' => 'Süre geçersiz.',
      'nakliye_karsilanamaz' => 'Satış bedeli nakliyeyi karşılamıyor.',
      'teslim_bekleniyor' => 'Mal henüz gelmedi; teslimden sonra değerlendirebilirsin.',
      'zaten_degerlendirildi' => 'Bu işlemi zaten değerlendirdin.',
      'islem_yok' => 'İşlem bulunamadı.',
      'puan_gecersiz' => 'Puan 1 ile 5 arasında olmalı.',
      'uygunsuz' => 'Mesajında uygunsuz ifade var.',
      'metin_uzun' => 'Mesaj çok uzun.',
      'sozlesme_yok' => 'Sözleşme bulunamadı.',
      'sozlesme_kapali' => 'Sözleşme artık açık değil.',
      _ => 'İşlem yapılamadı ($kod).',
    };

// --- Modeller (sunucu cevabı; yalnızca herkese açık karşı taraf bilgisi içerir) ---

double _d(dynamic x) => x is num ? x.toDouble() : (x is String ? double.tryParse(x) ?? 0 : 0);
int _i(dynamic x) => x is num ? x.toInt() : (x is String ? int.tryParse(x) ?? 0 : 0);
DateTime? _t(dynamic x) => x is String ? DateTime.tryParse(x)?.toLocal() : null;
String _s(dynamic x) => x is String ? x : '';

class TicaretIlani {
  final int id, kalite, il, logo, merkez, puanSayisi, islemSayisi, teklifSayisi;
  final String tur, mal, aciklama, sahip, sirket, durum;
  final double miktar, kalan, fiyat, enAz, puan, emanetPara;
  final DateTime? bitis;
  final bool benim;
  const TicaretIlani({
    required this.id,
    required this.tur,
    required this.mal,
    required this.kalite,
    required this.il,
    required this.miktar,
    required this.kalan,
    required this.fiyat,
    this.enAz = 1,
    this.aciklama = '',
    this.bitis,
    this.sahip = '',
    this.sirket = '',
    this.logo = 0,
    this.merkez = 34,
    this.puan = 0,
    this.puanSayisi = 0,
    this.islemSayisi = 0,
    this.benim = false,
    this.durum = 'acik',
    this.teklifSayisi = 0,
    this.emanetPara = 0,
  });

  bool get satis => tur == 'sat';
  bool get acik => durum == 'acik';

  factory TicaretIlani.fromJson(Map j) => TicaretIlani(
        id: _i(j['id']),
        tur: _s(j['tur']),
        mal: _s(j['mal']),
        kalite: _i(j['k']).clamp(0, 2),
        il: _i(j['il']).clamp(1, 81),
        miktar: _d(j['miktar']),
        kalan: _d(j['kalan']),
        fiyat: _d(j['fiyat']),
        enAz: _d(j['en_az']),
        aciklama: _s(j['aciklama']),
        bitis: _t(j['bitis']),
        sahip: _s(j['sahip']),
        sirket: _s(j['sirket']),
        logo: _i(j['logo']),
        merkez: j['merkez'] == null ? 34 : _i(j['merkez']).clamp(1, 81),
        puan: _d(j['puan']),
        puanSayisi: _i(j['puan_sayisi']),
        islemSayisi: _i(j['islem_sayisi']),
        benim: j['benim'] == true,
        durum: j['durum'] is String ? j['durum'] : 'acik',
        teklifSayisi: _i(j['teklif']),
        emanetPara: _d(j['emanet_para']),
      );
}

/// Pazarlık teklifi. [gelen]: benim ilanıma gelen; değilse benim verdiğim.
class PazarlikTeklifi {
  final int id, ilan, kalite, il, islemSayisi;
  final String tur, mal, mesaj, karsiMesaj, durum, karsiAd, karsiId;
  final double ilanFiyat, miktar, fiyat, puan, emanetPara, emanetMal;
  final double? karsiFiyat;
  final DateTime? zaman;
  final bool gelen;
  const PazarlikTeklifi({
    required this.id,
    required this.ilan,
    required this.tur,
    required this.mal,
    required this.kalite,
    required this.ilanFiyat,
    required this.miktar,
    required this.fiyat,
    this.karsiFiyat,
    required this.il,
    this.mesaj = '',
    this.karsiMesaj = '',
    required this.durum,
    this.zaman,
    this.karsiAd = '',
    this.karsiId = '',
    this.puan = 0,
    this.islemSayisi = 0,
    this.emanetPara = 0,
    this.emanetMal = 0,
    required this.gelen,
  });

  bool get bekliyor => durum == 'bekliyor';
  bool get karsi => durum == 'karsi';
  bool get acik => bekliyor || karsi;

  /// Şu an kabul edilirse geçerli fiyat.
  double get gecerliFiyat => karsi ? (karsiFiyat ?? fiyat) : fiyat;

  /// Bu cihazdaki oyuncu kabul edebilir mi (bekleyeni ilan sahibi, karşı teklifi teklifi veren).
  bool get benKabulEderim => gelen ? bekliyor : karsi;

  factory PazarlikTeklifi.fromJson(Map j, {required bool gelen}) => PazarlikTeklifi(
        id: _i(j['id']),
        ilan: _i(j['ilan']),
        tur: _s(j['tur']),
        mal: _s(j['mal']),
        kalite: _i(j['k']).clamp(0, 2),
        ilanFiyat: _d(j['ilan_fiyat']),
        miktar: _d(j['miktar']),
        fiyat: _d(j['fiyat']),
        karsiFiyat: j['karsi_fiyat'] == null ? null : _d(j['karsi_fiyat']),
        il: _i(j['il']).clamp(1, 81),
        mesaj: _s(j['mesaj']),
        karsiMesaj: _s(j['karsi_mesaj']),
        durum: _s(j['durum']),
        zaman: _t(j['zaman']),
        karsiAd: _s(gelen ? j['kimden'] : j['kime']),
        karsiId: _s(gelen ? j['kimden_id'] : j['kime_id']),
        puan: _d(j['puan']),
        islemSayisi: _i(j['islem_sayisi']),
        emanetPara: _d(j['emanet_para']),
        emanetMal: _d(j['emanet_mal']),
        gelen: gelen,
      );
}

class TicaretSozlesmesi {
  final int id, kalite, periyot, toplam, yapilan, kacanSatici, kacanAlici, saticiIl, aliciIl;
  final String rol, karsi, karsiId, mal, durum, sonOlay, mesaj;
  final double miktar, fiyat, teminat, benimTeminat;
  final bool onerenBenim;
  final DateTime? sonraki;
  const TicaretSozlesmesi({
    required this.id,
    required this.rol,
    required this.onerenBenim,
    required this.karsi,
    required this.karsiId,
    required this.mal,
    required this.kalite,
    required this.miktar,
    required this.fiyat,
    required this.periyot,
    required this.toplam,
    required this.yapilan,
    this.kacanSatici = 0,
    this.kacanAlici = 0,
    required this.saticiIl,
    required this.aliciIl,
    required this.teminat,
    required this.benimTeminat,
    required this.durum,
    this.sonraki,
    this.sonOlay = '',
    this.mesaj = '',
  });

  bool get saticiyim => rol == 'satici';
  bool get acik => durum == 'teklif' || durum == 'aktif';

  factory TicaretSozlesmesi.fromJson(Map j) => TicaretSozlesmesi(
        id: _i(j['id']),
        rol: _s(j['rol']),
        onerenBenim: j['oneren_benim'] == true,
        karsi: _s(j['karsi']),
        karsiId: _s(j['karsi_id']),
        mal: _s(j['mal']),
        kalite: _i(j['k']).clamp(0, 2),
        miktar: _d(j['miktar']),
        fiyat: _d(j['fiyat']),
        periyot: _i(j['periyot']),
        toplam: _i(j['toplam']),
        yapilan: _i(j['yapilan']),
        kacanSatici: _i(j['kacan_satici']),
        kacanAlici: _i(j['kacan_alici']),
        saticiIl: _i(j['satici_il']).clamp(1, 81),
        aliciIl: _i(j['alici_il']).clamp(1, 81),
        teminat: _d(j['teminat']),
        benimTeminat: _d(j['benim_teminat']),
        durum: _s(j['durum']),
        sonraki: _t(j['sonraki']),
        sonOlay: _s(j['son_olay']),
        mesaj: _s(j['mesaj']),
      );
}

class TicaretIslemi {
  final int id, kalite, cikis, varis;
  final int? sozlesme;
  final String rol, karsi, karsiId, mal, odeyen, durum;
  final double miktar, teslimMiktar, fiyat, tutar, komisyon, nakliye;
  final DateTime? zaman, teslimZamani;
  final bool degerlendirdim;
  const TicaretIslemi({
    required this.id,
    required this.rol,
    this.karsi = '',
    this.karsiId = '',
    required this.mal,
    required this.kalite,
    required this.miktar,
    required this.teslimMiktar,
    required this.fiyat,
    required this.tutar,
    this.komisyon = 0,
    this.nakliye = 0,
    this.odeyen = 'alici',
    required this.cikis,
    required this.varis,
    this.zaman,
    this.teslimZamani,
    this.durum = 'yolda',
    this.sozlesme,
    this.degerlendirdim = false,
  });

  bool get sattim => rol == 'satici';
  bool get geldi => teslimZamani != null && !teslimZamani!.isAfter(DateTime.now());

  factory TicaretIslemi.fromJson(Map j) => TicaretIslemi(
        id: _i(j['id']),
        rol: _s(j['rol']),
        karsi: _s(j['karsi']),
        karsiId: _s(j['karsi_id']),
        mal: _s(j['mal']),
        kalite: _i(j['k']).clamp(0, 2),
        miktar: _d(j['miktar']),
        teslimMiktar: _d(j['teslim_miktar']),
        fiyat: _d(j['fiyat']),
        tutar: _d(j['tutar']),
        komisyon: _d(j['komisyon']),
        nakliye: _d(j['nakliye']),
        odeyen: _s(j['odeyen']),
        cikis: _i(j['cikis']).clamp(1, 81),
        varis: _i(j['varis']).clamp(1, 81),
        zaman: _t(j['zaman']),
        teslimZamani: _t(j['teslim_zamani']),
        durum: _s(j['durum']),
        sozlesme: j['sozlesme'] == null ? null : _i(j['sozlesme']),
        degerlendirdim: j['degerlendirdim'] == true,
      );
}

/// Ticaret stoğunda bir satır: bir ildeki bir mal.
class TicaretStokSatiri {
  final String mal;
  final int kalite, il;
  final double miktar;
  const TicaretStokSatiri(this.mal, this.kalite, this.il, this.miktar);
}

/// Fiyat bandı (standart kalite için): referans, en düşük, en yüksek.
class FiyatBandi {
  final double ref, alt, ust;
  const FiyatBandi(this.ref, this.alt, this.ust);
  FiyatBandi kalite(int k) {
    final c = kaliteMaliyetCarpani[k.clamp(0, 2)];
    return FiyatBandi(ref * c, alt * c, ust * c);
  }

  bool icinde(double f) => f >= alt - 0.005 && f <= ust + 0.005;
}

/// Oyuncunun kendi ticaret durumu (yalnızca kendisi görür).
class TicaretDurumu {
  final double bakiye, puan, emanetPara, yatirmaKalan, hacimKalan, tutmaKalan;
  final int puanSayisi, islemSayisi;
  final bool yeniHesap, sirket;
  final List<TicaretStokSatiri> stok;
  final List<TicaretIlani> ilanlar;
  final List<PazarlikTeklifi> gelenTeklifler, gidenTeklifler;
  final List<TicaretSozlesmesi> sozlesmeler;
  final List<TicaretIslemi> gecmis;
  final List<dynamic> yeniIslemler;
  final Map<String, FiyatBandi> fiyatlar;
  const TicaretDurumu({
    this.bakiye = 0,
    this.puan = 0,
    this.puanSayisi = 0,
    this.islemSayisi = 0,
    this.emanetPara = 0,
    this.yatirmaKalan = 0,
    this.hacimKalan = 0,
    this.tutmaKalan = 0,
    this.yeniHesap = false,
    this.sirket = true,
    this.stok = const [],
    this.ilanlar = const [],
    this.gelenTeklifler = const [],
    this.gidenTeklifler = const [],
    this.sozlesmeler = const [],
    this.gecmis = const [],
    this.yeniIslemler = const [],
    this.fiyatlar = const {},
  });

  factory TicaretDurumu.fromJson(Map j) {
    final h = (j['hesap'] as Map?) ?? const {};
    List<Map> liste(String a) => [for (final x in (j[a] as List? ?? const [])) if (x is Map) x];
    return TicaretDurumu(
      bakiye: _d(h['bakiye']),
      puan: _d(h['puan']),
      puanSayisi: _i(h['puan_sayisi']),
      islemSayisi: _i(h['islem_sayisi']),
      yeniHesap: h['yeni'] == true,
      sirket: h['sirket'] != false,
      yatirmaKalan: _d(h['yatirma_kalan']),
      hacimKalan: _d(h['hacim_kalan']),
      tutmaKalan: _d(h['tutma_kalan']),
      emanetPara: _d(j['emanet_para']),
      stok: [
        for (final x in (j['stok'] as List? ?? const []))
          if (x is List && x.length >= 4 && x[0] is String && ticaretMaliMi(x[0]) && _d(x[3]) > 0)
            TicaretStokSatiri(x[0], _i(x[1]).clamp(0, 2), _i(x[2]).clamp(1, 81), _d(x[3])),
      ],
      ilanlar: [for (final x in liste('ilanlar')) TicaretIlani.fromJson(x)],
      gelenTeklifler: [for (final x in liste('gelen_teklif')) PazarlikTeklifi.fromJson(x, gelen: true)],
      gidenTeklifler: [for (final x in liste('giden_teklif')) PazarlikTeklifi.fromJson(x, gelen: false)],
      sozlesmeler: [for (final x in liste('sozlesmeler')) TicaretSozlesmesi.fromJson(x)],
      gecmis: [for (final x in liste('gecmis')) TicaretIslemi.fromJson(x)],
      yeniIslemler: j['yeni'] as List? ?? const [],
      fiyatlar: {
        for (final e in ((j['fiyatlar'] as Map?) ?? const {}).entries)
          if (e.value is List && (e.value as List).length >= 3)
            e.key as String: FiyatBandi(_d(e.value[0]), _d(e.value[1]), _d(e.value[2])),
      },
    );
  }

  /// Sunucudaki mallarım ('mal|kalite' → miktar): emanet stok, satış ilanı, teklif emaneti, bana gelen yoldaki mal.
  Map<String, double> mallar() {
    final m = <String, double>{};
    void ekle(String mal, int k, double x) {
      if (x > 0 && ticaretMaliMi(mal)) m.update(ticaretAnahtari(mal, k), (v) => v + x, ifAbsent: () => x);
    }

    for (final s in stok) {
      ekle(s.mal, s.kalite, s.miktar);
    }
    for (final i in ilanlar) {
      if (i.satis && i.acik) ekle(i.mal, i.kalite, i.kalan);
    }
    for (final t in gidenTeklifler) {
      if (t.acik) ekle(t.mal, t.kalite, t.emanetMal);
    }
    for (final x in gecmis) {
      if (!x.sattim && x.durum == 'yolda') ekle(x.mal, x.kalite, x.teslimMiktar);
    }
    return m;
  }

  /// Bir ildeki emanet stok miktarı.
  double stokta(String mal, int kalite, int il) =>
      stok.where((s) => s.mal == mal && s.kalite == kalite && s.il == il).fold(0.0, (t, s) => t + s.miktar);

  FiyatBandi? bant(String mal, int kalite) => fiyatlar[mal]?.kalite(kalite);
}

// --- Sunucu erişimi ---

/// Sunucu erişimi (testte bellek içi sahte sunucuyla değiştirilir; sahte OYUNCU üretmez, yalnız ağ cevabını taklit eder).
abstract class TicaretArka {
  bool get acik;
  Future<dynamic> rpc(String ad, Map<String, dynamic> parametreler);
}

class SupabaseTicaretArka implements TicaretArka {
  const SupabaseTicaretArka();
  @override
  bool get acik => Online.girisYapildi;
  @override
  Future<dynamic> rpc(String ad, Map<String, dynamic> parametreler) => Online.rpc(ad, parametreler);
}

/// Sunucunun kesin reddi (`tic:<kod>`): yeniden denemek sonucu değiştirmez.
class TicaretHatasi implements Exception {
  final String kod;
  const TicaretHatasi(this.kod);
  String get mesaj => ticaretHataMesaji(kod);
  @override
  String toString() => 'tic:$kod';
}

/// Sunucuda ticaret.sql kurulu değil.
class TicaretKurulumYok implements Exception {
  const TicaretKurulumYok();
}

/// Ağ hatası: sonucu bilinmiyor; aynı anahtarla yeniden denenir.
class TicaretAgHatasi implements Exception {
  final String ayrinti;
  const TicaretAgHatasi(this.ayrinti);
}

enum TicaretBaglanti {
  /// Giriş yapılmamış ya da sunucu bağlı değil (misafir / çevrimdışı).
  kapali,

  /// Sunucuda ticaret.sql kurulu değil.
  kurulumYok,

  /// Geçici ağ hatası.
  hata,

  /// Pazar açık.
  hazir,
}

/// Pazar filtresi.
class PazarFiltresi {
  final String? tur, mal;
  final int? il, kalite;
  final double? fiyatMax, puanMin;
  final String sira;
  const PazarFiltresi({this.tur, this.mal, this.il, this.kalite, this.fiyatMax, this.puanMin, this.sira = 'fiyat'});

  Map<String, dynamic> toJson() =>
      {'p_tur': tur, 'p_mal': mal, 'p_il': il, 'p_kalite': kalite, 'p_fiyat_max': fiyatMax, 'p_puan_min': puanMin, 'p_sira': sira};
}

class TicaretServisi {
  static TicaretArka arka = const SupabaseTicaretArka();
  static final baglanti = ValueNotifier<TicaretBaglanti>(TicaretBaglanti.kapali);
  static final veri = ValueNotifier<TicaretDurumu?>(null);
  static Duration okumaAraligi = const Duration(minutes: 2);
  static DateTime? _sonOkuma;
  static bool _calisiyor = false;
  static final _r = Random.secure();

  /// Testler için başlangıç durumuna döner.
  static void sifirla() {
    _sonOkuma = null;
    _calisiyor = false;
    baglanti.value = TicaretBaglanti.kapali;
    veri.value = null;
  }

  /// Benzersiz idempotency anahtarı (sunucu: ^[A-Za-z0-9_.:-]{8,64}$).
  static String yeniAnahtar() {
    const h = 'abcdefghijkmnpqrstuvwxyz23456789';
    return 't${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-${List.generate(12, (_) => h[_r.nextInt(h.length)]).join()}';
  }

  /// Sunucu hatası ticaret.sql'in kurulmadığını mı gösteriyor.
  static bool kurulumHatasi(Object e) {
    final m = e.toString();
    return m.contains('PGRST202') ||
        m.contains('42883') ||
        m.contains('42P01') ||
        m.contains('Could not find the function') ||
        ((m.contains('ticaret_') || m.contains('tic_')) && m.contains('does not exist'));
  }

  static bool get acik {
    try {
      return arka.acik;
    } catch (_) {
      return false;
    }
  }

  /// Bir RPC; hata türünü ayırır. Hiçbir zaman ham hata fırlatmaz (yalnız üç tür).
  static Future<Map<String, dynamic>> _rpc(String ad, Map<String, dynamic> p) async {
    if (!acik) {
      baglanti.value = TicaretBaglanti.kapali;
      throw const TicaretHatasi('giris_yok');
    }
    try {
      final r = await arka.rpc(ad, p);
      if (baglanti.value != TicaretBaglanti.hazir && ad == 'ticaret_durum') baglanti.value = TicaretBaglanti.hazir;
      return r is Map ? Map<String, dynamic>.from(r) : {'sonuc': r};
    } on TicaretHatasi {
      rethrow;
    } catch (e) {
      final k = RegExp(r'tic:([a-z_]+)').firstMatch(e.toString());
      if (k != null) throw TicaretHatasi(k[1]!);
      if (kurulumHatasi(e)) {
        baglanti.value = TicaretBaglanti.kurulumYok;
        throw const TicaretKurulumYok();
      }
      debugPrint('Ticaret ($ad): $e');
      if (baglanti.value == TicaretBaglanti.hazir) baglanti.value = TicaretBaglanti.hata;
      throw TicaretAgHatasi(e.toString());
    }
  }

  static String _mesaj(Object e) => switch (e) {
        TicaretHatasi h => h.mesaj,
        TicaretKurulumYok _ => 'Sunucu kurulumu gerekli (supabase/ticaret.sql).',
        _ => 'Bağlantı kurulamadı; tekrar dene.',
      };

  /// Kuyruğu işler ve (zamanı geldiyse) durumu okur. Hiçbir zaman hata fırlatmaz; oyunu durdurmaz.
  static Future<void> calis(Oyun o, {DateTime? simdi, bool zorla = false}) async {
    final t = simdi ?? DateTime.now();
    if (_calisiyor) return;
    if (!acik) {
      baglanti.value = TicaretBaglanti.kapali;
      return;
    }
    if (!zorla && _sonOkuma != null && t.difference(_sonOkuma!) < okumaAraligi && o.ticaretYerel.kuyruk.isEmpty) return;
    _calisiyor = true;
    try {
      await kuyruguIsle(o);
      await yenile(o);
      _sonOkuma = t;
    } catch (_) {
      // Durum zaten ayarlandı.
    } finally {
      _calisiyor = false;
    }
  }

  /// Sunucudaki durumu okur, yeni işlemleri muhasebeye ve özeti cihaza işler.
  static Future<TicaretDurumu?> yenile(Oyun o) async {
    try {
      final j = await _rpc('ticaret_durum', {'p_sonra': o.ticaretYerel.sonIslem});
      final d = TicaretDurumu.fromJson(j);
      o.ticaretIslemleriIsle(d.yeniIslemler);
      o.ticaretOzetGuncelle(d.bakiye, d.emanetPara, d.mallar());
      veri.value = d;
      baglanti.value = TicaretBaglanti.hazir;
      return d;
    } on TicaretHatasi catch (h) {
      if (h.kod == 'giris_yok') baglanti.value = TicaretBaglanti.kapali;
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Bekleyen işlem kuyruğu (yatırma / çekme) ---

  /// Bekleyen bütün işlemleri sırayla dener. Dönüş: hâlâ bekleyen sayısı.
  static Future<int> kuyruguIsle(Oyun o) async {
    for (final b in [...o.ticaretYerel.kuyruk]) {
      try {
        await _bekleyeniIsle(o, b);
      } on TicaretAgHatasi {
        b.deneme++;
        break;
      } on TicaretKurulumYok {
        break;
      } on TicaretHatasi catch (h) {
        if (h.kod == 'giris_yok') break;
      }
    }
    return o.ticaretYerel.kuyruk.length;
  }

  static Future<void> _bekleyeniIsle(Oyun o, BekleyenIslem b) async {
    final k = o.ticaretYerel.kuyruk;
    if (b.tur == 'yatir') {
      try {
        final r = await _rpc('ticaret_yatir', {
          'p_anahtar': b.anahtar,
          'p_tutar': b.tutar,
          'p_mal': b.mal,
          'p_kalite': b.kalite,
          'p_miktar': b.miktar,
          'p_il': b.il,
        });
        k.remove(b);
        o.ticaretYerel.bakiye = _d(r['bakiye']);
        if (!b.para) o.ticaretMaliyetEkle(b.mal!, b.kalite, b.miktar, b.birimMaliyet);
      } on TicaretHatasi catch (h) {
        if (h.kod == 'giris_yok') rethrow;
        // Kesin ret: düşülen para/mal geri konur.
        k.remove(b);
        o.ticaretIadeEt(b);
        rethrow;
      } on TicaretKurulumYok {
        // Sunucuda fonksiyon yok: işlem hiç yapılmadı, geri konur.
        k.remove(b);
        o.ticaretIadeEt(b);
        rethrow;
      }
      return;
    }
    // Çekme: önce sunucu düşer; sonuç cihaza bir kez eklenir, sonra onay gider.
    if (!b.uygulandi) {
      final Map<String, dynamic> r;
      try {
        r = await _rpc('ticaret_cek', {
          'p_anahtar': b.anahtar,
          'p_tutar': b.tutar,
          'p_mal': b.mal,
          'p_kalite': b.kalite,
          'p_miktar': b.miktar,
          'p_il': b.il,
        });
      } on TicaretHatasi catch (h) {
        if (h.kod != 'giris_yok') k.remove(b);
        rethrow;
      }
      if (r['onaylandi'] == true) {
        // Bu çekme daha sonraki bir kayıtta zaten işlenmişti (eski kayıt geri yüklendi): ikinci kez eklenmez.
        k.remove(b);
        return;
      }
      if (b.para) {
        o.ticaretParaKoy(b.tutar);
        o.ticaretYerel.bakiye = _d(r['bakiye']);
      } else {
        final kk = ticaretAnahtari(b.mal!, b.kalite);
        final birim = o.ticaretBirimMaliyet(b.mal!, b.kalite);
        o.ticaretMalKoy(b.yer, b.mal!, b.kalite, b.il ?? 34, b.miktar, birim);
        final kalan = max(0.0, (o.ticaretYerel.mallar[kk] ?? 0) - b.miktar);
        if (kalan <= 1e-6) {
          o.ticaretYerel.mallar.remove(kk);
        } else {
          o.ticaretYerel.mallar[kk] = kalan;
        }
      }
      b.uygulandi = true;
    }
    await _rpc('ticaret_onayla', {'p_anahtar': b.anahtar});
    k.remove(b);
  }

  static String? _kuyrugaEkle(Oyun o, BekleyenIslem b) {
    if (o.ticaretYerel.kuyruk.length >= TicaretYerel.enFazlaKuyruk) return 'Çok fazla bekleyen işlem var; bağlantı gelince tekrar dene.';
    o.ticaretYerel.kuyruk.add(b);
    return null;
  }

  static Future<String?> _kuyrukCalistir(Oyun o, BekleyenIslem b) async {
    try {
      await _bekleyeniIsle(o, b);
      await yenile(o);
      return null;
    } on TicaretAgHatasi {
      b.deneme++;
      return 'Bağlantı koptu; işlem bekleyenlere alındı, internet gelince kendiliğinden tamamlanır.';
    } catch (e) {
      return _mesaj(e);
    }
  }

  /// Kasadan ticaret hesabına para yatırır.
  static Future<String?> paraYatir(Oyun o, double tutar) async {
    tutar = tutar.floorToDouble();
    if (!acik) return ticaretHataMesaji('giris_yok');
    if (tutar < 1) return ticaretHataMesaji('tutar_gecersiz');
    if (!o.ticaretParaAyir(tutar)) return 'Kasada yeterli para yok.';
    final b = BekleyenIslem(yeniAnahtar(), 'yatir', tutar: tutar);
    final e = _kuyrugaEkle(o, b);
    if (e != null) {
      o.ticaretParaKoy(tutar);
      return e;
    }
    return _kuyrukCalistir(o, b);
  }

  /// Ticaret hesabından kasaya para çeker.
  static Future<String?> paraCek(Oyun o, double tutar) async {
    tutar = (tutar * 100).floorToDouble() / 100;
    if (!acik) return ticaretHataMesaji('giris_yok');
    if (tutar <= 0) return ticaretHataMesaji('tutar_gecersiz');
    final b = BekleyenIslem(yeniAnahtar(), 'cek', tutar: tutar);
    final e = _kuyrugaEkle(o, b);
    return e ?? _kuyrukCalistir(o, b);
  }

  /// Fabrika/depodaki malı ticaret stoğuna (aynı ile) yatırır.
  static Future<String?> malYatir(Oyun o, TicaretKaynagi k, double miktar) async {
    if (!acik) return ticaretHataMesaji('giris_yok');
    final ayr = o.ticaretMalAyir(k.yer, k.mal, k.kalite, miktar);
    if (ayr == null) return 'Bu kadar mal yok.';
    final b = BekleyenIslem(yeniAnahtar(), 'yatir', mal: k.mal, kalite: k.kalite, il: k.plaka, miktar: ayr.$1, yer: k.yer, birimMaliyet: ayr.$2);
    final e = _kuyrugaEkle(o, b);
    if (e != null) {
      o.ticaretMalKoy(k.yer, k.mal, k.kalite, k.plaka, ayr.$1, ayr.$2);
      return e;
    }
    return _kuyrukCalistir(o, b);
  }

  /// Ticaret stoğundaki malı aynı ildeki fabrika/depoya çeker.
  static Future<String?> malCek(Oyun o, TicaretStokSatiri s, double miktar, TicaretHedefi h) async {
    if (!acik) return ticaretHataMesaji('giris_yok');
    miktar = miktar.floorToDouble();
    if (miktar < 1 || miktar > s.miktar + 1e-6) return ticaretHataMesaji('miktar_gecersiz');
    if (miktar > h.bosYer + 1e-6) return '${h.ad} içinde yeterli yer yok.';
    final b = BekleyenIslem(yeniAnahtar(), 'cek', mal: s.mal, kalite: s.kalite, il: s.il, miktar: miktar, yer: h.yer);
    final e = _kuyrugaEkle(o, b);
    return e ?? _kuyrukCalistir(o, b);
  }

  // --- Pazar işlemleri (sunucuda atomik; aynı anahtarla bir kez yeniden denenir) ---

  static Future<String?> _islem(Oyun o, String ad, Map<String, dynamic> p) async {
    final anahtar = yeniAnahtar();
    for (var deneme = 0; deneme < 2; deneme++) {
      try {
        await _rpc(ad, {'p_anahtar': anahtar, ...p});
        await yenile(o);
        return null;
      } on TicaretAgHatasi {
        if (deneme == 1) return _mesaj(const TicaretAgHatasi(''));
      } catch (e) {
        return _mesaj(e);
      }
    }
    return null;
  }

  static String? _metinKontrol(String metin) => metin.trim().isNotEmpty && uygunsuzMu(metin) ? ticaretHataMesaji('uygunsuz') : null;

  static Future<String?> ilanAc(Oyun o,
      {required String tur,
      required String mal,
      required int kalite,
      required int il,
      required double miktar,
      required double fiyat,
      double enAz = 1,
      int gun = 7,
      String aciklama = ''}) async {
    final m = _metinKontrol(aciklama);
    if (m != null) return m;
    return _islem(o, 'ilan_ac', {
      'p_tur': tur,
      'p_mal': mal,
      'p_kalite': kalite,
      'p_il': il,
      'p_miktar': miktar,
      'p_fiyat': fiyat,
      'p_en_az': enAz,
      'p_gun': gun,
      'p_aciklama': aciklama.trim(),
    });
  }

  static Future<String?> ilanIptal(Oyun o, int ilan) => _islem(o, 'ilan_iptal', {'p_ilan': ilan});

  /// Satış ilanından alım (il: teslim ili) ya da alış ilanına satış (il: malın bulunduğu il).
  static Future<String?> ilanDoldur(Oyun o, TicaretIlani i, double miktar, int il) =>
      _islem(o, i.satis ? 'satin_al' : 'ilan_doldur', {'p_ilan': i.id, 'p_miktar': miktar, 'p_il': il});

  static Future<String?> teklifVer(Oyun o, TicaretIlani i, double miktar, double fiyat, int il, String mesaj) async {
    final m = _metinKontrol(mesaj);
    if (m != null) return m;
    return _islem(o, 'teklif_ver', {'p_ilan': i.id, 'p_miktar': miktar, 'p_fiyat': fiyat, 'p_il': il, 'p_mesaj': mesaj.trim()});
  }

  static Future<String?> karsiTeklif(Oyun o, int teklif, double fiyat, String mesaj) async {
    final m = _metinKontrol(mesaj);
    if (m != null) return m;
    return _islem(o, 'teklif_karsi', {'p_teklif': teklif, 'p_fiyat': fiyat, 'p_mesaj': mesaj.trim()});
  }

  static Future<String?> teklifKabul(Oyun o, int teklif) => _islem(o, 'teklif_kabul', {'p_teklif': teklif});
  static Future<String?> teklifReddet(Oyun o, int teklif) => _islem(o, 'teklif_reddet', {'p_teklif': teklif});

  static Future<String?> degerlendir(Oyun o, int islem, int puan, String yorum) async {
    final m = _metinKontrol(yorum);
    if (m != null) return m;
    return _islem(o, 'degerlendir', {'p_islem': islem, 'p_puan': puan, 'p_yorum': yorum.trim()});
  }

  static Future<String?> sozlesmeOner(Oyun o,
      {required String karsi,
      required String rol,
      required String mal,
      required int kalite,
      required double miktar,
      required double fiyat,
      required int periyot,
      required int teslim,
      required int saticiIl,
      required int aliciIl,
      String mesaj = ''}) async {
    final m = _metinKontrol(mesaj);
    if (m != null) return m;
    return _islem(o, 'sozlesme_oner', {
      'p_karsi': karsi,
      'p_rol': rol,
      'p_mal': mal,
      'p_kalite': kalite,
      'p_miktar': miktar,
      'p_fiyat': fiyat,
      'p_periyot_gun': periyot,
      'p_teslim': teslim,
      'p_satici_il': saticiIl,
      'p_alici_il': aliciIl,
      'p_mesaj': mesaj.trim(),
    });
  }

  static Future<String?> sozlesmeYanit(Oyun o, int id, bool kabul) => _islem(o, 'sozlesme_yanit', {'p_sozlesme': id, 'p_kabul': kabul});
  static Future<String?> sozlesmeIptal(Oyun o, int id) => _islem(o, 'sozlesme_iptal', {'p_sozlesme': id});

  /// Pazardaki açık ilanlar. Hata olursa (null, açıklama).
  static Future<(List<TicaretIlani>?, String?)> pazar(PazarFiltresi f) async {
    try {
      final j = await _rpc('ticaret_pazar', f.toJson());
      return ([for (final x in (j['ilanlar'] as List? ?? const [])) if (x is Map) TicaretIlani.fromJson(x)], null);
    } catch (e) {
      return (null, _mesaj(e));
    }
  }

  /// Şirketin herkese açık ticaret profili (ad, il, puan, işlem sayısı, yorumlar). Bulunamazsa null.
  static Future<Map<String, dynamic>?> profil(String id) async {
    try {
      final j = await _rpc('ticaret_profili', {'p_id': id});
      return j.containsKey('ad') ? j : null;
    } catch (_) {
      return null;
    }
  }

  /// Oyuncuya gösterilecek durum açıklaması (pazar kullanılamıyorken).
  static String aciklama() => switch (baglanti.value) {
        TicaretBaglanti.kapali => Online.hazir
            ? 'Ticaret pazarı gerçek oyuncularla çalışır. Holding sekmesinden giriş yap.'
            : 'Sunucuya bağlı değilsin. Tek oyunculu oyun etkilenmez; pazar için internet ve giriş gerekir.',
        TicaretBaglanti.kurulumYok => 'Sunucu kurulumu gerekli: ticaret pazarı için supabase/ticaret.sql çalıştırılmalı.',
        TicaretBaglanti.hata => 'Pazara şu an ulaşılamıyor. İnternetini kontrol et.',
        TicaretBaglanti.hazir => '',
      };
}
