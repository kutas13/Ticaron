// G12: Pazarlama ve kampanyalar, saf mantık (Flutter'sız; test edilir).
//
// * Kampanya türleri: reklam (sosyal medya, internet, televizyon, billboard/afiş-tabela, bölgesel, influencer),
//   indirim (yüzde, 2 al 1 öde, sepet, belirli ürün, açılış, sezon sonu) ve sadakat (sadakat kartı, puan sistemi).
// * Her kampanyanın bütçesi (günlük), süresi, hedef ili (0 = Türkiye geneli) ve hedef sektörü (-1 = hepsi) vardır.
// * Etki AZALAN GETİRİLİDİR: güç = 1 - e^(-bütçe / (hedef şubelerin günlük cirosu x referans)); aynı türü üst üste
//   kullanmak yorgunluk biriktirir (etki %70'e kadar düşer); kötü hizmette (düşük memnuniyet) kampanya TERS TEPER:
//   müşteri azalır ve marka itibarı düşer.
// * Kalıcı değerler: il bazında ve Türkiye geneli marka bilinirliği (0-100), marka itibarı (0-100, 50 nötr) ve
//   müşteri sadakati (0-100). Kampanya bitince yavaşça söner; hiç kampanya yapmayan oyuncuda etki tam 1'dir.
// * Oyun tarafı (talep/fiyat çarpanı, gider, ROI) lib/marketing_ops.dart; arayüz lib/marketing_ui.dart.
import 'dart:math';

enum KampanyaTuru {
  sosyalMedya,
  internet,
  bolgesel,
  billboard,
  influencer,
  televizyon,
  yuzdeIndirim,
  ikiAlBirOde,
  sepetIndirimi,
  urunKampanyasi,
  acilisIndirimi,
  sezonSonu,
  sadakatKarti,
  puanSistemi,
}

enum KampanyaGrubu { reklam, indirim, sadakat }

class KampanyaBilgisi {
  final String ad, aciklama;
  final KampanyaGrubu grup;

  /// Türkiye geneli ve il hedefli yapılabilir mi.
  final bool ulusal, yerel;

  /// Tam güçte müşteri artışı (0,22 = +%22).
  final double musteri;

  /// Tam güçte günlük bilinirlik artışı (kalan payın oranı).
  final double bilinirlik;

  /// İtibar duyarlılığı (iyi hizmette artırır, kötü hizmette düşürür).
  final double itibar;

  /// Tam güçte günlük sadakat artışı (kalan payın oranı).
  final double sadakat;

  /// Fiyat indirimi (reklamda 0).
  final double indirim;

  /// Bütçe referansı: günlük bütçe, hedef şubelerin günlük net cirosunun bu oranındayken güç %63.
  final double referans;

  /// Enflasyonsuz en düşük günlük bütçe (TL).
  final double enAzGunluk;
  final int enAzGun, enCokGun;

  /// Tam güçte günlük tekrar yorgunluğu artışı.
  final double yorgunluk;

  /// Açılması için gereken en yüksek şirket değeri.
  final double acilis;

  const KampanyaBilgisi(this.ad, this.aciklama,
      {required this.grup,
      this.ulusal = true,
      this.yerel = true,
      required this.musteri,
      this.bilinirlik = 0,
      this.itibar = 0.3,
      this.sadakat = 0,
      this.indirim = 0,
      required this.referans,
      required this.enAzGunluk,
      required this.enAzGun,
      required this.enCokGun,
      required this.yorgunluk,
      this.acilis = 0});
}

const Map<KampanyaTuru, KampanyaBilgisi> kampanyaBilgileri = {
  KampanyaTuru.sosyalMedya: KampanyaBilgisi('Sosyal medya reklamı', 'Ucuz, hızlı erişim; çabuk bıkkınlık yapar',
      grup: KampanyaGrubu.reklam, musteri: 0.22, bilinirlik: 0.020, itibar: 0.5, referans: 0.04, enAzGunluk: 1500, enAzGun: 3, enCokGun: 30, yorgunluk: 0.05),
  KampanyaTuru.internet: KampanyaBilgisi('İnternet reklamı', 'Arama ve site reklamı; istikrarlı, az yorar',
      grup: KampanyaGrubu.reklam, musteri: 0.18, bilinirlik: 0.015, itibar: 0.3, referans: 0.035, enAzGunluk: 2000, enAzGun: 5, enCokGun: 30, yorgunluk: 0.035),
  KampanyaTuru.bolgesel: KampanyaBilgisi('Bölgesel reklam', 'El ilanı ve yerel radyo; yalnız bir ilde',
      grup: KampanyaGrubu.reklam, ulusal: false, musteri: 0.20, bilinirlik: 0.025, referans: 0.03, enAzGunluk: 1000, enAzGun: 3, enCokGun: 20, yorgunluk: 0.06),
  KampanyaTuru.billboard: KampanyaBilgisi('Billboard ve tabela', 'Afiş/tabela; bilinirliği kalıcı artırır',
      grup: KampanyaGrubu.reklam, ulusal: false, musteri: 0.16, bilinirlik: 0.035, itibar: 0.4, referans: 0.05, enAzGunluk: 4000, enAzGun: 7, enCokGun: 45, yorgunluk: 0.03, acilis: 500000),
  KampanyaTuru.influencer: KampanyaBilgisi('Influencer', 'Güçlü ama riskli: kötü hizmette itibarı hızla düşürür',
      grup: KampanyaGrubu.reklam, musteri: 0.30, bilinirlik: 0.030, itibar: 1.0, referans: 0.06, enAzGunluk: 8000, enAzGun: 3, enCokGun: 14, yorgunluk: 0.09, acilis: 1500000),
  KampanyaTuru.televizyon: KampanyaBilgisi('Televizyon reklamı', 'Türkiye geneli, pahalı; en yüksek bilinirlik',
      grup: KampanyaGrubu.reklam, yerel: false, musteri: 0.28, bilinirlik: 0.045, itibar: 0.6, referans: 0.08, enAzGunluk: 60000, enAzGun: 7, enCokGun: 30, yorgunluk: 0.04, acilis: 10000000),
  KampanyaTuru.yuzdeIndirim: KampanyaBilgisi('Yüzde indirim (%10)', 'Fiyat %10 düşer, müşteri artar',
      grup: KampanyaGrubu.indirim, musteri: 0.30, bilinirlik: 0.005, itibar: 0.2, indirim: 0.10, referans: 0.01, enAzGunluk: 300, enAzGun: 3, enCokGun: 20, yorgunluk: 0.08),
  KampanyaTuru.ikiAlBirOde: KampanyaBilgisi('2 al 1 öde', 'Çok müşteri getirir, kârı ciddi düşürür',
      grup: KampanyaGrubu.indirim, musteri: 0.45, bilinirlik: 0.008, itibar: 0.2, indirim: 0.22, referans: 0.01, enAzGunluk: 500, enAzGun: 3, enCokGun: 10, yorgunluk: 0.10, acilis: 300000),
  KampanyaTuru.sepetIndirimi: KampanyaBilgisi('Sepet indirimi', 'Belli tutarın üstüne indirim; ılımlı etki',
      grup: KampanyaGrubu.indirim, musteri: 0.18, itibar: 0.2, indirim: 0.06, referans: 0.01, enAzGunluk: 300, enAzGun: 5, enCokGun: 30, yorgunluk: 0.05),
  KampanyaTuru.urunKampanyasi: KampanyaBilgisi('Belirli ürünlerde kampanya', 'Seçili raf ürünlerinde indirim',
      grup: KampanyaGrubu.indirim, musteri: 0.14, itibar: 0.2, indirim: 0.04, referans: 0.01, enAzGunluk: 300, enAzGun: 3, enCokGun: 20, yorgunluk: 0.04),
  KampanyaTuru.acilisIndirimi: KampanyaBilgisi('Açılışa özel indirim', 'Yalnız yeni açılan şubelerde (ilk 2 ay)',
      grup: KampanyaGrubu.indirim, musteri: 0.35, bilinirlik: 0.02, itibar: 0.3, indirim: 0.15, referans: 0.01, enAzGunluk: 300, enAzGun: 3, enCokGun: 10, yorgunluk: 0.0),
  KampanyaTuru.sezonSonu: KampanyaBilgisi('Sezon sonu indirimi', 'Stok eritir; yorgunluk yapar',
      grup: KampanyaGrubu.indirim, musteri: 0.25, itibar: 0.1, indirim: 0.15, referans: 0.01, enAzGunluk: 300, enAzGun: 3, enCokGun: 15, yorgunluk: 0.07),
  KampanyaTuru.sadakatKarti: KampanyaBilgisi('Sadakat kartı', 'Küçük indirim, kalıcı müşteri sadakati',
      grup: KampanyaGrubu.sadakat, musteri: 0.06, bilinirlik: 0.004, itibar: 0.3, sadakat: 0.012, indirim: 0.03, referans: 0.02, enAzGunluk: 500, enAzGun: 15, enCokGun: 60, yorgunluk: 0.01),
  KampanyaTuru.puanSistemi: KampanyaBilgisi('Müşteri puan sistemi', 'Alışverişte puan; sadakat ve tekrar gelen müşteri',
      grup: KampanyaGrubu.sadakat, musteri: 0.05, itibar: 0.3, sadakat: 0.010, indirim: 0.02, referans: 0.015, enAzGunluk: 800, enAzGun: 15, enCokGun: 60, yorgunluk: 0.01, acilis: 1000000),
};

extension KampanyaTuruBilgi on KampanyaTuru {
  KampanyaBilgisi get bilgi => kampanyaBilgileri[this]!;
}

/// Aynı anda en çok aktif kampanya ve saklanan geçmiş.
const enFazlaKampanya = 6, kampanyaGecmisSiniri = 20;

/// İndirimler üst üste binince fiyat en çok bu kadar düşer.
const enDusukKampanyaFiyati = 0.65;

// --- Formüller ---

/// Azalan getiri: günlük bütçenin hedefin günlük cirosuna oranına göre güç (0-1).
double kampanyaGucu(double gunluk, double olcek, KampanyaBilgisi b) {
  if (!(gunluk > 0) || !gunluk.isFinite) return 0;
  final ref = max(1.0, (olcek.isFinite ? olcek : 0) * b.referans);
  return 1 - exp(-gunluk / ref);
}

/// Hizmet kalitesi çarpanı (memnuniyet 1-5): iyi hizmette ~1, ortalamada 0,8, 2,5 altında NEGATİF (ters tepme).
double kaliteCarpani(double memnuniyet) {
  final m = memnuniyet.isFinite ? memnuniyet.clamp(1.0, 5.0) : 3.0;
  if (m >= 3) return 0.8 + 0.1 * (m - 3);
  if (m >= 2.5) return (m - 2.5) * 1.6;
  return -(2.5 - m) / 1.5 * 0.5;
}

/// Tekrar yorgunluğu (0-1) etkiyi en çok %70 düşürür.
double yorgunlukCarpani(double y) => 1 - 0.7 * (y.isFinite ? y.clamp(0.0, 1.0) : 0);

/// Kampanya etkilerinin birleşimi: artılar doygunlaşır (en çok +%80), eksiler toplanır (en çok -%30).
double birlesikEtki(Iterable<double> etkiler) {
  var arti = 0.0, eksi = 0.0;
  for (final e in etkiler) {
    if (!e.isFinite) continue;
    if (e > 0) {
      arti += e;
    } else {
      eksi += e;
    }
  }
  return 0.8 * (1 - exp(-arti / 0.8)) + max(-0.3, eksi);
}

/// İl ve Türkiye geneli bilinirliğin birleşimi (0-100).
double etkinBilinirlik(double il, double ulusal) => 100 * (1 - (1 - il.clamp(0.0, 100.0) / 100) * (1 - ulusal.clamp(0.0, 100.0) / 100));

/// Kalıcı marka değerlerinin talebe etkisi (hiç kampanya yoksa 1).
double markaTalepCarpani({required double bilinirlik, required double itibar, required double sadakat}) =>
    (1 + 0.15 * bilinirlik.clamp(0.0, 100.0) / 100 + 0.10 * (itibar.clamp(0.0, 100.0) - 50) / 50 + 0.10 * sadakat.clamp(0.0, 100.0) / 100)
        .clamp(0.85, 1.4)
        .toDouble();

/// Kampanyanın getirisi: (ek brüt kâr - harcama - indirim maliyeti) / (harcama + indirim maliyeti).
double kampanyaRoi({required double ekKar, required double harcanan, required double indirimMaliyeti}) {
  final m = harcanan + indirimMaliyeti;
  if (m <= 0) return 0;
  return (ekKar - m) / m;
}

// --- Kampanya ve geçmiş ---

double _d(dynamic x, [double v = 0]) => x is num && x.isFinite ? x.toDouble() : v;
int _i(dynamic x, [int v = 0]) => x is num && x.isFinite ? x.toInt() : v;

class Kampanya {
  final int id;
  final KampanyaTuru tur;

  /// Hedef il (0 = Türkiye geneli) ve sektör no (-1 = hepsi).
  final int plaka, sektor;
  final double gunluk;
  final int baslangic, bitis;

  /// Ödenen bütçe, indirimle verilen ciro, tahmini ek net ciro ve ek brüt kâr, ödenen gün sayısı.
  double harcanan, indirimMaliyeti, ekCiro, ekKar;
  int gun;

  /// Son günün gücü (0-1) ve hizmet kalitesi çarpanı (kaydedilir; yüklenince etki aynen sürer).
  double guc, kalite;

  Kampanya(this.id, this.tur,
      {this.plaka = 0,
      this.sektor = -1,
      required this.gunluk,
      required this.baslangic,
      required this.bitis,
      this.harcanan = 0,
      this.indirimMaliyeti = 0,
      this.ekCiro = 0,
      this.ekKar = 0,
      this.gun = 0,
      this.guc = 0,
      this.kalite = 1});

  KampanyaBilgisi get bilgi => tur.bilgi;
  int get sure => bitis - baslangic;
  double get butce => gunluk * sure;
  double get roi => kampanyaRoi(ekKar: ekKar, harcanan: harcanan, indirimMaliyeti: indirimMaliyeti);
  bool get tersTepti => kalite < 0;

  bool hedefler(int il, int sk) => (plaka == 0 || plaka == il) && (sektor < 0 || sektor == sk);

  List<num> toJson() => [
        id,
        tur.index,
        plaka,
        sektor,
        gunluk.round(),
        baslangic,
        bitis,
        harcanan.round(),
        indirimMaliyeti.round(),
        ekCiro.round(),
        ekKar.round(),
        gun,
        (guc * 1000).round(),
        (kalite * 1000).round(),
      ];

  static Kampanya? fromJson(dynamic j) {
    if (j is! List || j.length < 14) return null;
    final t = _i(j[1], -1);
    if (t < 0 || t >= KampanyaTuru.values.length) return null;
    final gunluk = _d(j[4]);
    if (gunluk <= 0) return null;
    return Kampanya(_i(j[0]), KampanyaTuru.values[t],
        plaka: _i(j[2]).clamp(0, 81),
        sektor: _i(j[3], -1).clamp(-1, 99),
        gunluk: gunluk,
        baslangic: _i(j[5]),
        bitis: _i(j[6]),
        harcanan: max(0.0, _d(j[7])),
        indirimMaliyeti: max(0.0, _d(j[8])),
        ekCiro: _d(j[9]),
        ekKar: _d(j[10]),
        gun: max(0, _i(j[11])),
        guc: (_d(j[12]) / 1000).clamp(0.0, 1.0),
        kalite: (_d(j[13], 1000) / 1000).clamp(-1.0, 1.0));
  }
}

/// Biten kampanyanın ROI raporu satırı.
class KampanyaOzeti {
  final KampanyaTuru tur;
  final int plaka, sektor, gun, bitis;
  final double harcanan, indirimMaliyeti, ekCiro, ekKar;
  final String neden;
  const KampanyaOzeti(this.tur, this.plaka, this.sektor, this.gun, this.bitis, this.harcanan, this.indirimMaliyeti, this.ekCiro, this.ekKar, this.neden);

  factory KampanyaOzeti.kampanyadan(Kampanya k, int bugun, String neden) =>
      KampanyaOzeti(k.tur, k.plaka, k.sektor, k.gun, bugun, k.harcanan, k.indirimMaliyeti, k.ekCiro, k.ekKar, neden);

  double get roi => kampanyaRoi(ekKar: ekKar, harcanan: harcanan, indirimMaliyeti: indirimMaliyeti);

  List<Object> toJson() => [tur.index, plaka, sektor, gun, bitis, harcanan.round(), indirimMaliyeti.round(), ekCiro.round(), ekKar.round(), neden];

  static KampanyaOzeti? fromJson(dynamic j) {
    if (j is! List || j.length < 10) return null;
    final t = _i(j[0], -1);
    if (t < 0 || t >= KampanyaTuru.values.length) return null;
    return KampanyaOzeti(KampanyaTuru.values[t], _i(j[1]).clamp(0, 81), _i(j[2], -1), max(0, _i(j[3])), _i(j[4]), max(0.0, _d(j[5])), max(0.0, _d(j[6])),
        _d(j[7]), _d(j[8]), j[9] is String ? j[9] as String : '');
  }
}

/// Şirketin pazarlama durumu: aktif kampanyalar, ROI geçmişi ve kalıcı marka değerleri (kayıt 'pzl').
class PazarlamaDurumu {
  final List<Kampanya> aktif = [];
  final List<KampanyaOzeti> gecmis = [];

  /// İl bazında marka bilinirliği (0-100; yalnız 0,5'ten büyükler tutulur) ve Türkiye geneli kampanya bilinirliği.
  final Map<int, double> bilinirlik = {};
  double ulusal = 0;

  /// Marka itibarı (0-100; 50 nötr) ve müşteri sadakati (0-100).
  double itibar = 50, sadakat = 0;

  /// Tür başına tekrar yorgunluğu (0-1).
  final Map<KampanyaTuru, double> yorgunluk = {};
  int sayac = 0;
  bool tanitildi = false;

  bool get bos =>
      aktif.isEmpty && gecmis.isEmpty && bilinirlik.isEmpty && ulusal == 0 && itibar == 50 && sadakat == 0 && yorgunluk.isEmpty && sayac == 0 && !tanitildi;

  /// Kalıcı değerlerin hepsi nötr ve aktif kampanya yok: talep çarpanı tam 1.
  bool get notr => aktif.isEmpty && bilinirlik.isEmpty && ulusal < 0.05 && (itibar - 50).abs() < 0.05 && sadakat < 0.05;

  double ilBilinirligi(int plaka) => etkinBilinirlik(bilinirlik[plaka] ?? 0, ulusal);

  double yorgun(KampanyaTuru t) => yorgunluk[t] ?? 0;

  void gecmiseEkle(KampanyaOzeti o) {
    gecmis.insert(0, o);
    if (gecmis.length > kampanyaGecmisSiniri) gecmis.removeRange(kampanyaGecmisSiniri, gecmis.length);
  }

  /// Günlük sönme: bilinirlik ve sadakat azalır, itibar 50'ye döner, yorgunluk geçer.
  void son() {
    for (final k in [...bilinirlik.keys]) {
      final v = bilinirlik[k]! * 0.992;
      if (v < 0.5) {
        bilinirlik.remove(k);
      } else {
        bilinirlik[k] = v;
      }
    }
    ulusal = ulusal * 0.994;
    if (ulusal < 0.05) ulusal = 0;
    itibar += (50 - itibar) * 0.005;
    if ((itibar - 50).abs() < 0.05) itibar = 50;
    sadakat *= 0.995;
    if (sadakat < 0.05) sadakat = 0;
    for (final t in [...yorgunluk.keys]) {
      final v = yorgunluk[t]! * 0.95;
      if (v < 0.005) {
        yorgunluk.remove(t);
      } else {
        yorgunluk[t] = v;
      }
    }
  }

  Map<String, dynamic> toJson() => {
        if (aktif.isNotEmpty) 'a': [for (final k in aktif) k.toJson()],
        if (gecmis.isNotEmpty) 'g': [for (final g in gecmis) g.toJson()],
        if (bilinirlik.isNotEmpty) 'b': {for (final e in bilinirlik.entries) '${e.key}': (e.value * 10).round() / 10},
        if (ulusal > 0) 'u': (ulusal * 10).round() / 10,
        if (itibar != 50) 'i': (itibar * 10).round() / 10,
        if (sadakat > 0) 's': (sadakat * 10).round() / 10,
        if (yorgunluk.isNotEmpty) 'y': {for (final e in yorgunluk.entries) '${e.key.index}': (e.value * 1000).round() / 1000},
        if (sayac > 0) 'n': sayac,
        if (tanitildi) 't': 1,
      };

  /// Eski kayıtta anahtar yoksa varsayılan; bozuk girdiler atlanır.
  void yukle(dynamic j) {
    aktif.clear();
    gecmis.clear();
    bilinirlik.clear();
    yorgunluk.clear();
    ulusal = 0;
    itibar = 50;
    sadakat = 0;
    sayac = 0;
    tanitildi = false;
    if (j is! Map) return;
    for (final x in (j['a'] is List ? j['a'] as List : const [])) {
      final k = Kampanya.fromJson(x);
      if (k != null && aktif.length < enFazlaKampanya) aktif.add(k);
    }
    for (final x in (j['g'] is List ? j['g'] as List : const [])) {
      final g = KampanyaOzeti.fromJson(x);
      if (g != null && gecmis.length < kampanyaGecmisSiniri) gecmis.add(g);
    }
    if (j['b'] is Map) {
      for (final e in (j['b'] as Map).entries) {
        final p = int.tryParse('${e.key}') ?? 0;
        final v = _d(e.value);
        if (p >= 1 && p <= 81 && v > 0) bilinirlik[p] = v.clamp(0.0, 100.0);
      }
    }
    if (j['y'] is Map) {
      for (final e in (j['y'] as Map).entries) {
        final t = int.tryParse('${e.key}') ?? -1;
        final v = _d(e.value);
        if (t >= 0 && t < KampanyaTuru.values.length && v > 0) yorgunluk[KampanyaTuru.values[t]] = v.clamp(0.0, 1.0);
      }
    }
    ulusal = _d(j['u']).clamp(0.0, 100.0);
    itibar = _d(j['i'], 50).clamp(0.0, 100.0);
    sadakat = _d(j['s']).clamp(0.0, 100.0);
    sayac = max(0, _i(j['n']));
    for (final k in aktif) {
      sayac = max(sayac, k.id);
    }
    tanitildi = j['t'] == 1;
  }
}

/// Tek dokunuşla başlatılan akıllı varsayılan kampanya.
class KampanyaOnerisi {
  final KampanyaTuru tur;
  final int plaka, sektor, gun;
  final double gunluk;
  final String neden;

  /// Tahmini ek brüt kâr ve toplam maliyet (bütçe + indirim).
  final double tahminiKar, tahminiMaliyet;
  const KampanyaOnerisi(this.tur, this.plaka, this.sektor, this.gun, this.gunluk, this.neden, this.tahminiKar, this.tahminiMaliyet);

  double get tahminiRoi => tahminiMaliyet <= 0 ? 0 : (tahminiKar - tahminiMaliyet) / tahminiMaliyet;
}
