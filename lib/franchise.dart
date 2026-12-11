// G12: Franchise (çok oyunculu). Marka sahibi GERÇEK bir oyuncudur, franchise alan da GERÇEK bir oyuncudur;
// yapay zekâ alıcı/marka yoktur. Para yalnızca sunucudaki ticaret hesabı (G09) ve sözleşme teminatı (emanet)
// üzerinden akar; kurallar supabase/franchise.sql'de doğrulanır (bu dosyadaki formüller onun aynısıdır).
//
// * Marka sahibi: koşullar (giriş bedeli, aylık sabit ücret, ciro komisyonu, süre, en düşük işletme seviyesi,
//   kalite standardı, il başına hak, bölgeler) ile markasını açar. Kendi şubelerinden ve franchise şubelerinden
//   gelir alır (royalty merkez gelir tablosuna).
// * Alan: ticaret hesabından giriş bedeli + teminat (2 aylık ücret) öder, şubeyi kendi kasasından kurar. Markanın
//   bilinirliği ve itibarı şubenin talebini artırır. Her oyun ayı sonunda ciro bildirilir; sunucu ücreti
//   ticaret hesabından tahsil eder, yetmezse borç + ihlal; kalite/seviye standardı altı da ihlaldir.
//   3 ihlalde marka sahibi feshedebilir; alan istediği an feshedebilir (teminat ceza olarak sahibe geçer).
// * Sunucu yoksa (misafir, kurulum yok) ekran "sunucu kurulumu gerekli" der; oyunun geri kalanı etkilenmez.
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'game.dart';
import 'trade.dart';

// --- Saf kurallar (supabase/franchise.sql ile aynı) ---

/// Bir franchise dönemi = 1 oyun ayı = 1800 sn gerçek zaman.
const frDonemSn = 1800;

/// Marka vermek için: en yüksek şirket değeri, zincirde şube, marka itibarı ve bilinirlik.
const frVermeDegeri = 20000000.0, frVermeSube = 5, frVermeItibar = 55.0, frVermeBilinirlik = 15.0;

/// Franchise ekranının (alım) açıldığı en yüksek şirket değeri ve şube sayısı.
const frAlmaDegeri = 5000000.0, frAlmaSube = 3;

/// Bir oyuncunun en çok aktif franchise sözleşmesi (alan) ve en çok markası.
const frEnCokSozlesme = 5, frEnCokMarka = 3;

/// Sınırlar.
const frEnCokRoyalty = 0.15, frEnAzSure = 6, frEnCokSure = 60, frEnAzKalite = 2.0, frEnCokKalite = 4.5;

/// Dönem ücreti: aylık sabit + ciro x komisyon + önceki borç.
double franchiseUcreti({required double ciro, required double aylik, required double royalty, double borc = 0}) =>
    _yuvarla(max(0.0, aylik) + max(0.0, ciro) * royalty.clamp(0.0, frEnCokRoyalty) + max(0.0, borc));

/// Tahsilat: bakiyeden ödenebilen kadar; kalan borç olur. Bakiye hiçbir zaman eksiye düşmez.
(double, double) franchiseTahsil(double bakiye, double ucret) {
  final o = _yuvarla(min(max(0.0, bakiye), max(0.0, ucret)));
  return (o, _yuvarla(max(0.0, ucret - o)));
}

/// Teminat: 2 aylık sabit ücret.
double franchiseTeminati(double aylik) => _yuvarla(max(0.0, aylik) * 2);

/// Marka bilinirliği ve itibarının franchise şubesinin talebine etkisi.
double franchiseMarkaBonusu(double bilinirlik, double itibar) =>
    (1 + 0.12 * bilinirlik.clamp(0.0, 100.0) / 100 + 0.08 * (itibar.clamp(0.0, 100.0) - 50) / 50).clamp(0.9, 1.25).toDouble();

/// Ciro bildirimi tavanı (sunucu kırpar): max(5 mn, şirket değeri x 0,5).
double franchiseCiroTavani(double sirketDegeri) => max(5000000.0, sirketDegeri * 0.5);

double _yuvarla(double x) => (x * 100).roundToDouble() / 100;

String franchiseHataMesaji(String kod) => switch (kod) {
      'giris_yok' => 'Franchise için giriş yapmalısın.',
      'engelli' => 'Hesabın engellenmiş.',
      'sirket_yok' => 'Şirketin henüz sunucuda yok; biraz oynayıp bulut kaydının gitmesini bekle.',
      'deger_yetersiz' => 'Marka vermek için şirket değerin yetmiyor.',
      'sube_yetersiz' => 'Zincirinde en az $frVermeSube şube olmalı.',
      'itibar_yetersiz' => 'Marka itibarın en az ${frVermeItibar.round()} olmalı.',
      'bilinirlik_yetersiz' => 'Marka bilinirliğin en az %${frVermeBilinirlik.round()} olmalı.',
      'kosul_gecersiz' => 'Koşullar sınırların dışında.',
      'marka_sinir' => 'En çok $frEnCokMarka marka açabilirsin.',
      'marka_yok' => 'Marka bulunamadı ya da kapalı.',
      'kendi_marka' => 'Kendi markanı alamazsın.',
      'bolge_disi' => 'Marka bu ilde franchise vermiyor.',
      'il_dolu' => 'Bu ildeki franchise hakları dolu.',
      'zaten_var' => 'Bu markanın bu ilde zaten franchise şuben var.',
      'sozlesme_sinir' => 'En çok $frEnCokSozlesme aktif franchise sözleşmen olabilir.',
      'bakiye_yetersiz' => 'Ticaret hesabında yeterli para yok.',
      'sozlesme_yok' => 'Sözleşme bulunamadı.',
      'sozlesme_kapali' => 'Sözleşme artık aktif değil.',
      'yetki_yok' => 'Bu sözleşmede yetkin yok.',
      'erken' => 'Bu dönemin bildirimi zaten yapıldı.',
      'fesih_sarti_yok' => 'Feshetmek için alanın en az 3 ihlali olmalı.',
      'anahtar_gecersiz' || 'anahtar_cakisma' => 'İşlem anahtarı geçersiz; tekrar dene.',
      'metin_uzun' => 'Marka adı çok uzun.',
      'uygunsuz' => 'Marka adı uygunsuz.',
      _ => 'İşlem yapılamadı ($kod).',
    };

double _n(dynamic x) => x is num ? (x.isFinite ? x.toDouble() : 0) : (x is String ? double.tryParse(x) ?? 0 : 0);
int _t(dynamic x) => _n(x).toInt();
String _s(dynamic x) => x is String ? x : '';

// --- Sunucu verisi (kaydedilmez) ---

class FranchiseMarka {
  final int id;
  final String marka, meslek, sahipAd, durum;
  final int sahipIl, sureAy, minSeviye, ilHakki, subeSayisi, aktif;
  final double giris, aylik, royalty, kaliteStd, bilinirlik, itibar, ortMemnuniyet;
  final List<int> bolgeler, doluIller;
  final List<FranchiseSozlesme> sozlesmeler;
  const FranchiseMarka(this.id, this.marka, this.meslek, this.sahipAd, this.durum, this.sahipIl, this.sureAy, this.minSeviye, this.ilHakki, this.subeSayisi,
      this.aktif, this.giris, this.aylik, this.royalty, this.kaliteStd, this.bilinirlik, this.itibar, this.ortMemnuniyet, this.bolgeler, this.doluIller, this.sozlesmeler);

  bool get acik => durum == 'acik';
  bool ilAcik(int il) => (bolgeler.isEmpty || bolgeler.contains(il)) && !doluIller.contains(il);

  factory FranchiseMarka.fromJson(Map j) => FranchiseMarka(
        _t(j['id']),
        _s(j['marka']),
        _s(j['meslek']),
        _s(j['sahip_ad']),
        _s(j['durum']).isEmpty ? 'acik' : _s(j['durum']),
        _t(j['sahip_il']),
        _t(j['sure_ay']),
        _t(j['min_seviye']),
        _t(j['il_hakki']),
        _t(j['sube_sayisi']),
        _t(j['aktif']),
        _n(j['giris_ucreti']),
        _n(j['aylik_ucret']),
        _n(j['royalty']),
        _n(j['kalite_std']),
        _n(j['bilinirlik']),
        _n(j['itibar']),
        _n(j['ort_memnuniyet']),
        [for (final x in (j['bolgeler'] as List? ?? const [])) _t(x)],
        [for (final x in (j['dolu_iller'] as List? ?? const [])) _t(x)],
        [for (final x in (j['sozlesmeler'] as List? ?? const [])) if (x is Map) FranchiseSozlesme.fromJson(x)],
      );
}

class FranchiseSozlesme {
  final int id, markaId, il, sureAy, sonDonem, ihlal, minSeviye;
  final String marka, meslek, karsiAd, durum, sonOlay;
  final double giris, aylik, royalty, kaliteStd, teminat, borc, toplamCiro, toplamOdenen, sonMemnuniyet, bilinirlik, itibar;
  final DateTime? bitis;
  const FranchiseSozlesme(this.id, this.markaId, this.il, this.sureAy, this.sonDonem, this.ihlal, this.minSeviye, this.marka, this.meslek, this.karsiAd, this.durum,
      this.sonOlay, this.giris, this.aylik, this.royalty, this.kaliteStd, this.teminat, this.borc, this.toplamCiro, this.toplamOdenen, this.sonMemnuniyet,
      this.bilinirlik, this.itibar, this.bitis);

  bool get aktif => durum == 'aktif';

  factory FranchiseSozlesme.fromJson(Map j) => FranchiseSozlesme(
        _t(j['id']),
        _t(j['marka_id']),
        _t(j['il']),
        _t(j['sure_ay']),
        _t(j['son_donem']),
        _t(j['ihlal']),
        _t(j['min_seviye']),
        _s(j['marka']),
        _s(j['meslek']),
        _s(j['karsi_ad']),
        _s(j['durum']),
        _s(j['son_olay']),
        _n(j['giris_ucreti']),
        _n(j['aylik_ucret']),
        _n(j['royalty']),
        _n(j['kalite_std']),
        _n(j['teminat']),
        _n(j['borc']),
        _n(j['toplam_ciro']),
        _n(j['toplam_odenen']),
        _n(j['son_memnuniyet']),
        _n(j['bilinirlik']),
        _n(j['itibar']),
        DateTime.tryParse(_s(j['bitis'])),
      );
}

class FranchiseOdeme {
  final int id, sozlesme;
  final String tur;
  final double tutar;

  /// Bana gelen (marka sahibi olarak) mı, benden giden mi.
  final bool gelen;
  const FranchiseOdeme(this.id, this.sozlesme, this.tur, this.tutar, this.gelen);

  /// Gelir tablosuna girer mi (teminat hareketi kendi paranın emanete gidip gelmesidir).
  bool get gelirGider => tur == 'giris' || tur == 'aylik' || tur == 'ceza';

  factory FranchiseOdeme.fromJson(Map j) => FranchiseOdeme(_t(j['id']), _t(j['sozlesme']), _s(j['tur']), _n(j['tutar']), j['gelen'] == true);
}

class FranchiseDurumu {
  final double bakiye;
  final List<FranchiseMarka> markalarim;
  final List<FranchiseSozlesme> alinanlar;
  final List<FranchiseOdeme> odemeler;
  const FranchiseDurumu(this.bakiye, this.markalarim, this.alinanlar, this.odemeler);

  factory FranchiseDurumu.fromJson(Map j) => FranchiseDurumu(
        _n(j['bakiye']),
        [for (final x in (j['markalar'] as List? ?? const [])) if (x is Map) FranchiseMarka.fromJson(x)],
        [for (final x in (j['alinanlar'] as List? ?? const [])) if (x is Map) FranchiseSozlesme.fromJson(x)],
        [for (final x in (j['odemeler'] as List? ?? const [])) if (x is Map) FranchiseOdeme.fromJson(x)],
      );
}

// --- Cihaz kaydı ('fr') ---

/// Aktif bir franchise sözleşmesinin (alan tarafı) cihazdaki özeti: şube talebi ve şirket değeri bundan hesaplanır.
class FranchiseBagi {
  final int id, il;
  final String marka, meslek, sahipAd;
  double royalty, aylik, teminat, borc, bilinirlik, itibar, kaliteStd;
  int minSeviye, ihlal;
  FranchiseBagi(this.id, this.il, this.marka, this.meslek, this.sahipAd,
      {this.royalty = 0, this.aylik = 0, this.teminat = 0, this.borc = 0, this.bilinirlik = 0, this.itibar = 50, this.kaliteStd = 3, this.minSeviye = 1, this.ihlal = 0});

  factory FranchiseBagi.sozlesmeden(FranchiseSozlesme s) => FranchiseBagi(s.id, s.il, s.marka, s.meslek, s.karsiAd)..guncelle(s);

  void guncelle(FranchiseSozlesme s) {
    royalty = s.royalty;
    aylik = s.aylik;
    teminat = s.teminat;
    borc = s.borc;
    bilinirlik = s.bilinirlik;
    itibar = s.itibar;
    kaliteStd = s.kaliteStd;
    minSeviye = s.minSeviye;
    ihlal = s.ihlal;
  }

  List<Object> toJson() => [id, il, marka, meslek, sahipAd, royalty, aylik, teminat, borc, bilinirlik, itibar, kaliteStd, minSeviye, ihlal];

  static FranchiseBagi? fromJson(dynamic j) {
    if (j is! List || j.length < 14 || j[2] is! String || j[3] is! String) return null;
    final id = _t(j[0]), il = _t(j[1]);
    if (id <= 0 || il < 1 || il > 81) return null;
    return FranchiseBagi(id, il, j[2], j[3], _s(j[4]),
        royalty: _n(j[5]).clamp(0.0, frEnCokRoyalty),
        aylik: max(0.0, _n(j[6])),
        teminat: max(0.0, _n(j[7])),
        borc: max(0.0, _n(j[8])),
        bilinirlik: _n(j[9]).clamp(0.0, 100.0),
        itibar: _n(j[10]).clamp(0.0, 100.0),
        kaliteStd: _n(j[11]).clamp(frEnAzKalite, frEnCokKalite),
        minSeviye: _t(j[12]).clamp(1, 5),
        ihlal: max(0, _t(j[13])));
  }
}

/// Ay sonunda sunucuya gidecek ciro bildirimi (idempotency anahtarıyla; ağ koparsa aynı anahtarla yeniden denenir).
class FranchiseBildirimi {
  final String anahtar;
  final int sozlesme, ay, seviye;
  final double ciro, memnuniyet;
  const FranchiseBildirimi(this.anahtar, this.sozlesme, this.ay, this.ciro, this.memnuniyet, this.seviye);

  List<Object> toJson() => [anahtar, sozlesme, ay, ciro.round(), (memnuniyet * 100).round() / 100, seviye];

  static FranchiseBildirimi? fromJson(dynamic j) {
    if (j is! List || j.length < 6 || j[0] is! String) return null;
    return FranchiseBildirimi(j[0], _t(j[1]), _t(j[2]), max(0.0, _n(j[3])), _n(j[4]).clamp(1.0, 5.0), _t(j[5]).clamp(1, 5));
  }
}

class FranchiseYerel {
  static const enFazlaBekleyen = 12;
  final Map<int, FranchiseBagi> baglar = {};
  final List<FranchiseBildirimi> bekleyen = [];

  /// Muhasebeye işlenen son sunucu ödeme kimliği.
  int sonOdeme = 0;

  /// Toplam royalty geliri (marka sahibi) ve gideri (alan).
  double gelir = 0, gider = 0;

  /// Bu cihazdaki şirketin sunucuda açık bir markası var (son okunan durum).
  bool markaVar = false;
  bool tanitildi = false;

  bool get bos => baglar.isEmpty && bekleyen.isEmpty && sonOdeme == 0 && gelir == 0 && gider == 0 && !markaVar && !tanitildi;

  void bildirimEkle(FranchiseBildirimi b) {
    bekleyen.add(b);
    if (bekleyen.length > enFazlaBekleyen) bekleyen.removeAt(0);
  }

  Map<String, dynamic> toJson() => {
        if (baglar.isNotEmpty) 'b': [for (final b in baglar.values) b.toJson()],
        if (bekleyen.isNotEmpty) 'q': [for (final b in bekleyen) b.toJson()],
        if (sonOdeme > 0) 's': sonOdeme,
        if (gelir > 0) 'g': gelir.round(),
        if (gider > 0) 'x': gider.round(),
        if (markaVar) 'm': 1,
        if (tanitildi) 't': 1,
      };

  void yukle(dynamic j) {
    baglar.clear();
    bekleyen.clear();
    sonOdeme = 0;
    gelir = gider = 0;
    markaVar = tanitildi = false;
    if (j is! Map) return;
    for (final x in (j['b'] is List ? j['b'] as List : const [])) {
      final b = FranchiseBagi.fromJson(x);
      if (b != null && baglar.length < frEnCokSozlesme * 2) baglar[b.id] = b;
    }
    for (final x in (j['q'] is List ? j['q'] as List : const [])) {
      final b = FranchiseBildirimi.fromJson(x);
      if (b != null && bekleyen.length < enFazlaBekleyen) bekleyen.add(b);
    }
    sonOdeme = max(0, _t(j['s']));
    gelir = max(0.0, _n(j['g']));
    gider = max(0.0, _n(j['x']));
    markaVar = j['m'] == 1;
    tanitildi = j['t'] == 1;
  }
}

// --- Sunucu erişimi (G09 ticaret arka ucunu paylaşır; testte bellek içi sahte sunucu) ---

enum FranchiseBaglanti { kapali, kurulumYok, hata, hazir }

class _FrHata implements Exception {
  final String kod;
  const _FrHata(this.kod);
}

class _FrKurulumYok implements Exception {
  const _FrKurulumYok();
}

class _FrAg implements Exception {
  const _FrAg();
}

class FranchiseServisi {
  static final baglanti = ValueNotifier<FranchiseBaglanti>(FranchiseBaglanti.kapali);
  static final veri = ValueNotifier<FranchiseDurumu?>(null);
  static Duration okumaAraligi = const Duration(minutes: 3);
  static DateTime? _sonOkuma, _sonMarkaBildirimi;
  static bool _calisiyor = false;

  static void sifirla() {
    _sonOkuma = _sonMarkaBildirimi = null;
    _calisiyor = false;
    baglanti.value = FranchiseBaglanti.kapali;
    veri.value = null;
  }

  static bool get acik => TicaretServisi.acik;

  static bool kurulumHatasi(Object e) {
    final m = e.toString();
    return m.contains('PGRST202') ||
        m.contains('42883') ||
        m.contains('42P01') ||
        m.contains('Could not find the function') ||
        ((m.contains('franchise_') || m.contains('fr_')) && m.contains('does not exist'));
  }

  static Future<Map<String, dynamic>> _rpc(String ad, Map<String, dynamic> p) async {
    if (!acik) {
      baglanti.value = FranchiseBaglanti.kapali;
      throw const _FrHata('giris_yok');
    }
    try {
      final r = await TicaretServisi.arka.rpc(ad, p);
      return r is Map ? Map<String, dynamic>.from(r) : {'sonuc': r};
    } catch (e) {
      final k = RegExp(r'(?:fr|tic):([a-z_]+)').firstMatch(e.toString());
      if (k != null) throw _FrHata(k[1]!);
      if (kurulumHatasi(e)) {
        baglanti.value = FranchiseBaglanti.kurulumYok;
        throw const _FrKurulumYok();
      }
      debugPrint('Franchise ($ad): $e');
      if (baglanti.value == FranchiseBaglanti.hazir) baglanti.value = FranchiseBaglanti.hata;
      throw const _FrAg();
    }
  }

  static String _mesaj(Object e) => switch (e) {
        _FrHata h => franchiseHataMesaji(h.kod),
        _FrKurulumYok _ => 'Sunucu kurulumu gerekli (supabase/franchise.sql).',
        _ => 'Bağlantı kurulamadı; tekrar dene.',
      };

  /// Bekleyen bildirimleri gönderir, durumu okur, marka istatistiğini günceller. Hata fırlatmaz.
  static Future<void> calis(Oyun o, {DateTime? simdi, bool zorla = false}) async {
    final t = simdi ?? DateTime.now();
    if (_calisiyor) return;
    if (!acik) {
      baglanti.value = FranchiseBaglanti.kapali;
      return;
    }
    final y = o.franchiseYerel;
    if (!zorla && _sonOkuma != null && t.difference(_sonOkuma!) < okumaAraligi && y.bekleyen.isEmpty) return;
    _calisiyor = true;
    try {
      await bildirimleriGonder(o);
      await yenile(o);
      if (y.markaVar && (_sonMarkaBildirimi == null || t.difference(_sonMarkaBildirimi!) >= const Duration(minutes: 10))) {
        for (final m in veri.value?.markalarim ?? const <FranchiseMarka>[]) {
          final z = o.franchiseMarkaIstatistigi(m.meslek);
          if (z == null) continue;
          try {
            await _rpc('franchise_marka_bildir', {'p_marka': m.id, 'p_bilinirlik': z.$1, 'p_itibar': z.$2, 'p_sube': z.$3});
          } catch (_) {
            // İstatistik bir sonraki turda yeniden gönderilir.
          }
        }
        _sonMarkaBildirimi = t;
      }
      _sonOkuma = t;
    } catch (_) {
      // Durum zaten ayarlandı; oyun etkilenmez.
    } finally {
      _calisiyor = false;
    }
  }

  /// Ay sonu bildirimleri sırayla gider. 'erken' gelirse bekler; kesin ret silinir; ağ hatasında durur.
  static Future<void> bildirimleriGonder(Oyun o) async {
    final y = o.franchiseYerel;
    for (final b in [...y.bekleyen]) {
      try {
        final r = await _rpc('franchise_bildir', {
          'p_anahtar': b.anahtar,
          'p_sozlesme': b.sozlesme,
          'p_ciro': b.ciro,
          'p_memnuniyet': b.memnuniyet,
          'p_seviye': b.seviye,
        });
        y.bekleyen.remove(b);
        if (r['bakiye'] != null) o.ticaretYerel.bakiye = _n(r['bakiye']);
      } on _FrHata catch (h) {
        if (h.kod == 'erken' || h.kod == 'giris_yok') break;
        y.bekleyen.remove(b);
      } catch (_) {
        break;
      }
    }
  }

  static Future<FranchiseDurumu?> yenile(Oyun o) async {
    try {
      final j = await _rpc('franchise_durum', {'p_sonra': o.franchiseYerel.sonOdeme});
      final d = FranchiseDurumu.fromJson(j);
      o.franchiseDurumIsle(d);
      veri.value = d;
      baglanti.value = FranchiseBaglanti.hazir;
      return d;
    } catch (_) {
      return null;
    }
  }

  static String yeniAnahtar() => 'f${TicaretServisi.yeniAnahtar()}';

  static Future<String?> _islem(Oyun o, String ad, Map<String, dynamic> p, {void Function(Map<String, dynamic>)? sonuc}) async {
    final anahtar = yeniAnahtar();
    for (var deneme = 0; deneme < 2; deneme++) {
      try {
        final r = await _rpc(ad, {'p_anahtar': anahtar, ...p});
        sonuc?.call(r);
        await yenile(o);
        return null;
      } on _FrAg {
        if (deneme == 1) return _mesaj(const _FrAg());
      } catch (e) {
        return _mesaj(e);
      }
    }
    return null;
  }

  /// Açık markalar (başkalarının). Dönüş: liste ya da hata metni.
  static Future<(List<FranchiseMarka>?, String?)> pazar({String? meslek, int? il}) async {
    try {
      final j = await _rpc('franchise_pazari', {'p_meslek': meslek, 'p_il': il});
      final l = [for (final x in (j['markalar'] as List? ?? const [])) if (x is Map) FranchiseMarka.fromJson(x)];
      baglanti.value = FranchiseBaglanti.hazir;
      return (l, null);
    } catch (e) {
      return (null, _mesaj(e));
    }
  }

  /// Franchise alır: önce ticaret hesabında giriş + teminat yoksa eksik kasadan yatırılır; sonra şube kurulur.
  static Future<String?> al(Oyun o, FranchiseMarka m, int il) async {
    final engel = o.franchiseAlmaEngeli(m, il);
    if (engel != null) return engel;
    final gerek = m.giris + franchiseTeminati(m.aylik);
    final eksik = (gerek - o.ticaretYerel.bakiye).ceilToDouble();
    if (eksik > 0) {
      final e = await TicaretServisi.paraYatir(o, eksik);
      if (e != null) return e;
    }
    int? id;
    final e = await _islem(o, 'franchise_al', {'p_marka': m.id, 'p_il': il}, sonuc: (r) => id = _t(r['sozlesme']));
    if (e != null) return e;
    final b = id == null ? null : o.franchiseYerel.baglar[id];
    if (b == null) return null;
    return o.franchiseSubesiKur(b);
  }

  static Future<String?> markaAc(Oyun o, Zincir z, FranchiseKosullari k) async {
    final engel = o.franchiseVermeEngeli(z);
    if (engel != null) return engel;
    final ist = o.franchiseMarkaIstatistigi(z.meslek.ad)!;
    final e = await _islem(o, 'franchise_marka_ac', {
      'p_marka': z.ad,
      'p_meslek': z.meslek.ad,
      'p_giris': k.giris,
      'p_aylik': k.aylik,
      'p_royalty': k.royalty,
      'p_sure': k.sureAy,
      'p_min_seviye': k.minSeviye,
      'p_kalite': k.kaliteStd,
      'p_il_hakki': k.ilHakki,
      'p_bolgeler': k.bolgeler,
      'p_bilinirlik': ist.$1,
      'p_itibar': ist.$2,
      'p_sube': ist.$3,
    });
    if (e == null) o.franchiseYerel.markaVar = true;
    return e;
  }

  static Future<String?> markaKapat(Oyun o, int marka) => _islem(o, 'franchise_marka_kapat', {'p_marka': marka});
  static Future<String?> feshet(Oyun o, int sozlesme) => _islem(o, 'franchise_feshet', {'p_sozlesme': sozlesme});
}

/// Marka sahibinin franchise koşulları (akıllı varsayılanlarla).
class FranchiseKosullari {
  double giris, aylik, royalty, kaliteStd;
  int sureAy, minSeviye, ilHakki;
  List<int> bolgeler;
  FranchiseKosullari(
      {required this.giris, required this.aylik, this.royalty = 0.05, this.kaliteStd = 3.0, this.sureAy = 24, this.minSeviye = 1, this.ilHakki = 2, List<int>? bolgeler})
      : bolgeler = bolgeler ?? [];

  /// Sınır denetimi (sunucuyla aynı). Hata metni ya da null.
  String? get hata {
    if (!(giris >= 0) || !(aylik >= 0) || !giris.isFinite || !aylik.isFinite) return 'Ücretler geçersiz.';
    if (royalty < 0 || royalty > frEnCokRoyalty) return 'Ciro komisyonu en çok %${(frEnCokRoyalty * 100).round()}.';
    if (sureAy < frEnAzSure || sureAy > frEnCokSure) return 'Süre $frEnAzSure-$frEnCokSure ay olmalı.';
    if (minSeviye < 1 || minSeviye > 5) return 'Seviye 1-5 olmalı.';
    if (kaliteStd < frEnAzKalite || kaliteStd > frEnCokKalite) return 'Kalite standardı 2-4,5 yıldız olmalı.';
    if (ilHakki < 1 || ilHakki > 10) return 'İl başına hak 1-10 olmalı.';
    return null;
  }
}
