// G13: İthalat ve ihracat, saf kurallar (Oyun'dan bağımsız, test edilebilir).
//
// Ülkeler, fiyatlar, kur ve dünya piyasası oyun tarihinden DETERMİNİSTİK üretilir (herkes aynı piyasayı görür);
// ülkeler kurgusaldır. Sunucu gerekmez; rakip/AI yoktur. Para, stok ve muhasebe lib/trade_intl_ops.dart'ta.
//
// Risk kaynakları (ithalat her zaman ucuz, ihracat her zaman kârlı değildir):
// * Döviz: ülke parası kendi dalgasıyla oynar, ayrıca oyunun reel dolar endeksi (G08 "döviz kuru" olayı) çarpılır.
//   İthalatta bedelin %30'u siparişte kilitlenen kurla, kalan %70'i gelişte güncel kurla ödenir; ihracat bedeli gelişte
//   güncel kurla tahsil edilir. "Kur sabitleme" (Gelişmiş) %1,5 primle riski kapatır.
// * Gümrük (ülke x mal), beyan ücreti, nakliye (konteyner/TIR/hava kargo), gecikme ve bekleme (demuraj).
// * İl altyapısı (G06): liman/havalimanı/otoyol ve lojistik puanı nakliye maliyetini ve süreyi değiştirir.
import 'dart:math';

import 'factory.dart';
import 'news.dart' show HaberTohumu;
import 'provinces.dart';

enum Tasima { deniz, kara, hava }

class TasimaTipi {
  final String ad, birim;

  /// Bir birimin (konteyner, TIR, kargo paketi) taşıdığı palet.
  final double palet;
  const TasimaTipi(this.ad, this.birim, this.palet);
}

const tasimaTipleri = <Tasima, TasimaTipi>{
  Tasima.deniz: TasimaTipi('Deniz yolu', 'konteyner', 20),
  Tasima.kara: TasimaTipi('Kara yolu', 'TIR', 33),
  Tasima.hava: TasimaTipi('Hava yolu', 'kargo paketi', 6),
};

class Ulke {
  final int id, mesafe;
  final String ad, para, aciklama;
  final bool kara, deniz, hava;

  /// Türkiye'nin bu ülkeyle ticaretindeki gümrük oranı (ham maddede düşer, tekstil mamulünde artar).
  final double gumruk;

  /// Para biriminin dalgalanma genliği.
  final double oynaklik;

  /// Ucuz ürettiği mallar (ithalat fiyat çarpanı < 1) ve talep ettiği mallar (ihracat fiyat çarpanı > 1).
  final Map<String, double> uretir, talep;
  const Ulke(this.id, this.ad, this.para, this.aciklama, this.mesafe, this.kara, this.deniz, this.hava, this.gumruk, this.oynaklik, this.uretir, this.talep);

  bool yol(Tasima t) => switch (t) {
        Tasima.deniz => deniz,
        Tasima.kara => kara,
        Tasima.hava => hava,
      };
}

/// Uluslararası ticarete açık mallar: G03 fabrika çıktıları ve ara mallar (stoğa ve fabrikaya gerçekten bağlıdır).
const disTicaretMallari = [
  'pamuk', 'un', 'seker', 'kereste', 'plastik', 'celik', 'cip', 'ambalaj', 'yem', 'tohum', //
  'Tekstil atölyesi:0', 'Tekstil atölyesi:2', 'Butik:0', 'Butik:1',
];

bool disTicaretMaliMi(String mal) => disTicaretMallari.contains(mal);

const _hamMaddeler = {'pamuk', 'un', 'seker', 'kereste', 'yem', 'tohum'};

/// Gümrük oranının mala göre çarpanı: ham madde düşük, tekstil mamulü korumalı (yüksek).
double gumrukMalCarpani(String mal) => _hamMaddeler.contains(mal) ? 0.6 : (mal.startsWith('Tekstil') || mal.startsWith('Butik') ? 1.3 : 1.0);

/// Kurgusal ülkeler ve pazarlar (gerçek ülke değildir).
const ulkeler = <Ulke>[
  Ulke(0, 'Borealya', 'BRL', 'Kuzey ticaret birliği: düşük gümrük, kereste ve çelik', 2, true, true, true, 0.04, 0.03,
      {'kereste': 0.72, 'celik': 0.85, 'ambalaj': 0.8}, {'seker': 1.25, 'Tekstil atölyesi:0': 1.30, 'Butik:0': 1.35, 'pamuk': 1.1}),
  Ulke(1, 'Valdoria', 'VLD', 'Batı sanayi pazarı: elektronik ve plastik', 3, true, true, true, 0.06, 0.04,
      {'cip': 0.78, 'plastik': 0.85, 'Butik:1': 0.9}, {'un': 1.2, 'tohum': 1.2, 'Butik:0': 1.28, 'Tekstil atölyesi:2': 1.3}),
  Ulke(2, 'Pontika', 'PNT', 'Komşu pazar: yakın ama dalgalı para', 1, true, true, false, 0.10, 0.09,
      {'celik': 0.70, 'yem': 0.8, 'un': 0.78}, {'Butik:0': 1.2, 'plastik': 1.15, 'cip': 1.25}),
  Ulke(3, 'Zenara', 'ZNR', 'Doğu pazarı: tekstil ve ambalaj talebi yüksek', 2, true, true, true, 0.12, 0.07,
      {'plastik': 0.68, 'seker': 0.85}, {'Tekstil atölyesi:0': 1.4, 'un': 1.25, 'ambalaj': 1.3, 'Butik:1': 1.3}),
  Ulke(4, 'Altara', 'ALT', 'Uzak doğu fabrikası: ucuz mamul, uzun yol', 5, false, true, true, 0.08, 0.05,
      {'cip': 0.60, 'plastik': 0.66, 'Tekstil atölyesi:0': 0.62, 'Tekstil atölyesi:2': 0.64, 'Butik:0': 0.66, 'ambalaj': 0.65}, {'pamuk': 1.3, 'kereste': 1.3, 'seker': 1.2}),
  Ulke(5, 'Meridya', 'MRD', 'Güney kıyı pazarı: yüksek gümrük, dalgalı para', 3, false, true, true, 0.15, 0.11,
      {'pamuk': 0.70, 'tohum': 0.75}, {'celik': 1.3, 'un': 1.3, 'plastik': 1.25, 'Tekstil atölyesi:2': 1.35}),
  Ulke(6, 'Solvenya', 'SLV', 'Okyanus ötesi tarım ülkesi: ucuz şeker, pamuk, yem', 5, false, true, true, 0.18, 0.13,
      {'seker': 0.55, 'pamuk': 0.66, 'yem': 0.62, 'tohum': 0.70}, {'cip': 1.35, 'celik': 1.2, 'Butik:1': 1.3}),
  Ulke(7, 'Kuzeyada', 'KZY', 'Büyük tüketici pazarı: moda ve tekstil', 5, false, true, true, 0.05, 0.05,
      {'yem': 0.75, 'un': 0.80}, {'Butik:0': 1.45, 'Butik:1': 1.40, 'Tekstil atölyesi:0': 1.30, 'kereste': 1.2}),
];

Ulke ulkeBul(int id) => ulkeler[id.clamp(0, ulkeler.length - 1)];

int _h(String s) {
  var x = 7;
  for (final c in s.codeUnits) {
    x = (x * 31 + c) & 0x7FFFFFFF;
  }
  return x;
}

// --- Fiyat ve kur ---

/// Dünya piyasası dalgası (±%6): ülke ve mala göre farklı fazda.
double dunyaDalgasi(Ulke u, String mal, int gun) => 1 + 0.06 * sin(2 * pi * gun / (37 + (u.id % 5) * 9) + (_h(mal) % 628) / 100);

/// Ülke parasının dalgası: genlik ülkenin oynaklığı kadar (çarpan 1 civarı).
double ulkeKuru(Ulke u, int gun) => 1 + u.oynaklik * (0.75 * sin(2 * pi * gun / (70 + u.id * 11) + u.id) + 0.25 * sin(2 * pi * gun / 23 + u.id * 2));

/// İthalat fiyat çarpanı: ucuz ürettiği malda < 1, diğerlerinde yerli fiyatın biraz üstü.
double ithalatFaktoru(Ulke u, String mal) => u.uretir[mal] ?? (1.12 + 0.03 * (u.id % 3));

/// İhracat fiyat çarpanı; ülke bu malı talep etmiyorsa null (satılamaz).
double? ihracatFaktoru(Ulke u, String mal) => u.talep[mal];

/// Kur çarpanı: oyunun reel dolar endeksi x ülke parası dalgası. TL maliyet = birim taban x bu çarpan.
double kurCarpani(Ulke u, int gun, double kurOrani) => kurOrani * ulkeKuru(u, gun);

/// İthalatın kur=1'deki birim bedeli (TL); [taban] malın yerli nötr piyasa fiyatı.
double ithalatBirimTaban(Ulke u, String mal, int gun, double taban) => taban * ithalatFaktoru(u, mal) * dunyaDalgasi(u, mal, gun);

/// İhracatın kur=1'deki birim bedeli (TL); alıcı ülkenin gümrüğünün yarısı fiyattan düşer.
double? ihracatBirimTaban(Ulke u, String mal, int gun, double taban) {
  final f = ihracatFaktoru(u, mal);
  return f == null ? null : taban * f * dunyaDalgasi(u, mal, gun) * (1 - 0.5 * u.gumruk);
}

// --- Nakliye ---

int konteynerSayisi(String mal, double miktar, Tasima t) {
  if (miktar <= 0) return 0;
  return (miktar / (malPaletBasi(mal) * tasimaTipleri[t]!.palet) - 1e-9).ceil().clamp(1, 1 << 20);
}

/// Bir konteynerin (TIR, kargo paketi) ücreti, TL (il çarpanı hariç).
double konteynerUcreti(Tasima t, int mesafe, double endeks) {
  final taban = switch (t) {
    Tasima.deniz => 42000 * (0.6 + 0.25 * mesafe),
    Tasima.kara => 36000 * (0.5 + 0.35 * mesafe),
    Tasima.hava => 90000 * (0.5 + 0.5 * mesafe),
  };
  return endeks * taban;
}

bool _altyapiVar(IlVerisi v, Tasima t) => v.altyapi.contains(switch (t) {
      Tasima.deniz => 'L',
      Tasima.hava => 'H',
      Tasima.kara => 'O',
    });

/// İlin lojistik avantajı (G06): lojistik puanı ve ilgili altyapı (liman, havalimanı, otoyol). Altyapısız ilde karadan taşıma +%22.
double ilLojistikCarpani(IlVerisi v, Tasima t) => (1.12 - 0.002 * v.lojistik) * (_altyapiVar(v, t) ? 1.0 : 1.22);

/// Teslimat süresi (gün): ülke mesafesi, yol ve ilin altyapısı.
int tasimaSuresi(Tasima t, int mesafe, IlVerisi v) {
  final yol = switch (t) {
    Tasima.deniz => 6 + 5 * mesafe,
    Tasima.kara => 1 + 2 * mesafe,
    Tasima.hava => 1 + (mesafe + 1) ~/ 2,
  };
  final ek = switch (t) {
    Tasima.deniz => 3,
    Tasima.hava => 2,
    Tasima.kara => 1,
  };
  return yol + (_altyapiVar(v, t) ? 0 : ek);
}

/// Gecikme olasılığı; itibar yüksekse gümrükte öncelik, düşükse ek kontrol (0,70-1,15 çarpan).
double gecikmeOlasiligi(Tasima t, int mesafe, double itibar) {
  final taban = switch (t) {
    Tasima.deniz => 0.20 + 0.03 * mesafe,
    Tasima.kara => 0.12,
    Tasima.hava => 0.06,
  };
  return taban * (1.15 - 0.45 * itibar.clamp(0.0, 100.0) / 100);
}

/// Bu sevkiyatın gecikme günü (0: zamanında); yalnız sevkiyat kimliği ve ülkeden türer, yeniden denenemez.
int gecikmeGunu(int sevkiyatId, Ulke u, Tasima t, double itibar) {
  final r = HaberTohumu(sevkiyatId, 500 + u.id);
  if (r.d() >= gecikmeOlasiligi(t, u.mesafe, itibar)) return 0;
  return switch (t) { Tasima.deniz => 3 + r.n(10), Tasima.kara => 1 + r.n(4), Tasima.hava => 1 + r.n(2) };
}

// --- Gümrük ve maliyet ---

/// İthalat gümrük oranı: ülke tarifesi x mal çarpanı.
double gumrukOrani(Ulke u, String mal) => u.gumruk * gumrukMalCarpani(mal);

/// Beyan ve belge ücreti (TL, sevkiyat başına).
double beyanUcreti(bool ithalat, double endeks) => (ithalat ? 12000 : 8000) * endeks;

/// Kur sabitleme primi (mal bedelinin oranı).
const kurSabitlemePrimi = 0.015;

/// İthalat bedelinin siparişte (kilitli kurla) ödenen oranı.
const pesinOrani = 0.3;

/// Bir ithalatın maliyet dökümü (hepsi TL).
class IthalatMaliyeti {
  final double mal, nakliye, gumruk, beyan, kdv, prim, demuraj;
  const IthalatMaliyeti(this.mal, this.nakliye, this.gumruk, this.beyan, this.kdv, this.prim, this.demuraj);

  /// Stoğa giren malın maliyeti (KDV hariç; KDV indirilecek olarak ayrı izlenir).
  double get toplam => mal + nakliye + gumruk + beyan + prim + demuraj;
}

/// Gümrük matrahı = mal bedeli + nakliye; KDV (indirilecek) = (matrah + gümrük) x mal KDV oranı.
IthalatMaliyeti ithalatMaliyeti({
  required Ulke ulke,
  required String mal,
  required double miktar,
  required double malBedeli,
  required double nakliye,
  required double endeks,
  bool kilit = false,
  double demuraj = 0,
}) {
  final gumruk = (malBedeli + nakliye) * gumrukOrani(ulke, mal);
  final kdv = (malBedeli + nakliye + gumruk) * malKdv(mal);
  return IthalatMaliyeti(malBedeli, nakliye, gumruk, beyanUcreti(true, endeks), kdv, kilit ? malBedeli * kurSabitlemePrimi : 0, demuraj);
}

// --- İhracat sözleşmeleri ve ülke talebi ---

const dtPencereGunu = 15;
const dtTeklifAcikGun = 10;
const dtPencereBasinaTeklif = 4;

/// Ülkenin bir mala 15 günlük pencerede alabileceği en çok miktar (palet x palet başına birim).
double talepHacmi(Ulke u, String mal, int pencere) {
  if (!u.talep.containsKey(mal)) return 0;
  final r = HaberTohumu(pencere * 100 + u.id, _h(mal));
  return ((40 + r.n(121)) * malPaletBasi(mal)).floorToDouble();
}

class IhracatTeklifi {
  final int id, pencere, ulke, acilis, kapanis, sure;
  final String mal;
  final double miktar, prim;
  const IhracatTeklifi(this.id, this.pencere, this.ulke, this.mal, this.miktar, this.prim, this.acilis, this.kapanis, this.sure);
}

List<IhracatTeklifi> ihracatTeklifleriUret(int pencere) {
  final r = HaberTohumu(pencere, 7919);
  final l = <IhracatTeklifi>[];
  for (var s = 0; s < dtPencereBasinaTeklif; s++) {
    final u = ulkeler[r.n(ulkeler.length)];
    final mallar = [...u.talep.keys]..sort();
    final mal = mallar[r.n(mallar.length)];
    final palet = 10 + r.n(41);
    final acilis = pencere * dtPencereGunu;
    l.add(IhracatTeklifi(pencere * 10 + s, pencere, u.id, mal, (palet * malPaletBasi(mal)).floorToDouble(), 1.08 + 0.12 * r.d(), acilis, acilis + dtTeklifAcikGun - 1, 30 + r.n(41)));
  }
  return l;
}

IhracatTeklifi? ihracatTeklifBul(int id) {
  if (id < 0 || id % 10 >= dtPencereBasinaTeklif) return null;
  return ihracatTeklifleriUret(id ~/ 10)[id % 10];
}

List<IhracatTeklifi> acikIhracatTeklifleri(int bugun) {
  final p = bugun ~/ dtPencereGunu;
  return [for (final t in ihracatTeklifleriUret(p)) if (t.acilis <= bugun && bugun <= t.kapanis) t];
}

// --- Durum ---

double _y(double v) => (v * 100).round() / 100;
double _n(dynamic v) => v is num && v.isFinite ? v.toDouble() : 0;

class DisSevkiyat {
  final int id, ulke, konteyner, baslangic, il;
  final bool ithalat;
  final String mal;
  final double miktar;
  final Tasima mod;

  /// Kur=1'deki birim bedel (TL): ithalatta alış, ihracatta satış.
  final double birimTaban;

  /// Siparişteki kur çarpanı; kur sabitlemede (kilit) bütün bedel bununla çevrilir.
  final double kilitKur;
  final bool kilit;

  /// İthalatta hedef yer (`f<id>`/`d<plaka>`); ihracatta null.
  final String? yer;

  /// İhracat sözleşmesi kimliği (-1: serbest satış).
  final int sozlesme;

  /// İhracatta malın cihazdaki birim maliyeti.
  final double birimMaliyet;

  /// Tahmini ve gerçek varış günü (gecikme siparişte belirlenir, gelince açığa çıkar).
  final int tahmin;
  int varis;

  /// Şimdiye kadar ödenen TL (ithalat: peşinat + nakliye + prim; ihracat: nakliye + belge).
  double odenen;

  /// Geldi ama gümrük ödemesi için para bekliyor; biriken bekleme gideri.
  bool bekliyor;
  double demuraj;
  DisSevkiyat(this.id, this.ithalat, this.ulke, this.mal, this.miktar, this.konteyner, this.mod, this.baslangic, this.il, this.birimTaban, this.kilitKur, this.kilit, this.yer, this.sozlesme,
      this.birimMaliyet, this.tahmin, this.varis, this.odenen,
      {this.bekliyor = false, this.demuraj = 0});

  Ulke get ulkeBilgisi => ulkeBul(ulke);
  List<dynamic> toJson() => [
        id, ithalat ? 1 : 0, ulke, mal, _y(miktar), konteyner, mod.index, baslangic, il, _y(birimTaban), _y(kilitKur * 1000), kilit ? 1 : 0, yer ?? '', sozlesme, //
        _y(birimMaliyet), tahmin, varis, _y(odenen), bekliyor ? 1 : 0, _y(demuraj),
      ];

  static DisSevkiyat? fromJson(dynamic j) {
    if (j is! List || j.length < 20) return null;
    final mal = j[3];
    if (mal is! String || !disTicaretMaliMi(mal) || j[12] is! String) return null;
    final miktar = _n(j[4]);
    final mod = _n(j[6]).toInt();
    if (miktar <= 0 || mod < 0 || mod >= Tasima.values.length) return null;
    final yer = j[12] as String;
    return DisSevkiyat(_n(j[0]).toInt(), j[1] == 1, _n(j[2]).toInt().clamp(0, ulkeler.length - 1), mal, miktar, max(1, _n(j[5]).toInt()), Tasima.values[mod], _n(j[7]).toInt(),
        _n(j[8]).toInt().clamp(1, 81), max(0.0, _n(j[9])), max(0.01, _n(j[10]) / 1000), j[11] == 1, yer.isEmpty ? null : yer, _n(j[13]).toInt(), max(0.0, _n(j[14])), _n(j[15]).toInt(),
        _n(j[16]).toInt(), max(0.0, _n(j[17])),
        bekliyor: j[18] == 1, demuraj: max(0.0, _n(j[19])));
  }
}

/// Kabul edilmiş ihracat sözleşmesi: miktar, teslim tarihi (varış), fiyat (kur=1 birim bedel, sözleşme gününde kilitli).
class DisSozlesme {
  final int id, ulke, baslangic, termin;
  final String mal;
  final double miktar, birimTaban;

  /// Henüz sevk edilmemiş miktar ve tahsil edilen gelir (TL).
  double kalan, gelir;
  DisSozlesme(this.id, this.ulke, this.mal, this.miktar, this.birimTaban, this.baslangic, this.termin, {double? kalan, this.gelir = 0}) : kalan = kalan ?? miktar;

  List<num> toJson() => [id, ulke, miktar, _y(birimTaban), baslangic, termin, _y(kalan), _y(gelir)];
  static DisSozlesme? fromJson(dynamic j) {
    if (j is! List || j.length < 8 || j.any((x) => x is! num)) return null;
    final t = ihracatTeklifBul(_n(j[0]).toInt());
    if (t == null || _n(j[2]) <= 0 || _n(j[3]) <= 0) return null;
    return DisSozlesme(t.id, t.ulke, t.mal, _n(j[2]), _n(j[3]), _n(j[4]).toInt(), _n(j[5]).toInt(), kalan: max(0.0, min(_n(j[2]), _n(j[6]))), gelir: max(0.0, _n(j[7])));
  }
}

/// Tamamlanan işlem özeti (en çok [DisTicaretDurumu.enFazlaGecmis]).
class DisKayit {
  final bool ithalat;
  final int ulke, gun;
  final String mal;
  final double miktar, tutar, net;
  const DisKayit(this.ithalat, this.ulke, this.mal, this.miktar, this.tutar, this.net, this.gun);

  List<dynamic> toJson() => [ithalat ? 1 : 0, ulke, mal, _y(miktar), tutar.round(), net.round(), gun];
  static DisKayit? fromJson(dynamic j) {
    if (j is! List || j.length < 7 || j[2] is! String || !disTicaretMaliMi(j[2] as String)) return null;
    return DisKayit(j[0] == 1, _n(j[1]).toInt().clamp(0, ulkeler.length - 1), j[2] as String, _n(j[3]), _n(j[4]), _n(j[5]), _n(j[6]).toInt());
  }
}

class DisTicaretDurumu {
  static const enFazlaGecmis = 50;
  static const enFazlaSevkiyat = 24;
  static const enFazlaSozlesme = 3;
  bool tanitildi = false;
  int sayac = 0;
  final List<DisSevkiyat> sevkiyatlar = [];
  final List<DisSozlesme> sozlesmeler = [];
  final List<DisKayit> gecmis = [];

  /// Kabul edilmiş (bitmiş olsa da) teklif kimlikleri; aynı teklif ikinci kez alınmaz. Eski pencereler silinir.
  final Set<int> kabul = {};

  /// Bu pencerede ülkelere satılan miktar ("ulke|mal|pencere" → birim).
  final Map<String, double> talepKullanim = {};

  bool get bos => !tanitildi && sayac == 0 && sevkiyatlar.isEmpty && sozlesmeler.isEmpty && gecmis.isEmpty && kabul.isEmpty && talepKullanim.isEmpty;

  void kayitEkle(DisKayit k) {
    gecmis.add(k);
    while (gecmis.length > enFazlaGecmis) {
      gecmis.removeAt(0);
    }
  }

  double kullanilan(int ulke, String mal, int pencere) => talepKullanim['$ulke|$mal|$pencere'] ?? 0;
  double kalanTalep(Ulke u, String mal, int pencere) => max(0.0, talepHacmi(u, mal, pencere) - kullanilan(u.id, mal, pencere));

  void talepEkle(int ulke, String mal, int pencere, double miktar) {
    final k = '$ulke|$mal|$pencere';
    talepKullanim[k] = (talepKullanim[k] ?? 0) + miktar;
    talepKullanim.removeWhere((a, _) => int.tryParse(a.split('|').last) != pencere);
  }

  Map<String, dynamic> toJson() => {
        if (tanitildi) 't': 1,
        if (sayac > 0) 'n': sayac,
        if (sevkiyatlar.isNotEmpty) 'v': [for (final s in sevkiyatlar) s.toJson()],
        if (sozlesmeler.isNotEmpty) 's': [for (final s in sozlesmeler) s.toJson()],
        if (gecmis.isNotEmpty) 'g': [for (final k in gecmis) k.toJson()],
        if (kabul.isNotEmpty) 'k': kabul.toList(),
        if (talepKullanim.isNotEmpty) 'u': {for (final e in talepKullanim.entries) e.key: _y(e.value)},
      };

  void yukle(dynamic j) {
    tanitildi = false;
    sayac = 0;
    sevkiyatlar.clear();
    sozlesmeler.clear();
    gecmis.clear();
    kabul.clear();
    talepKullanim.clear();
    if (j is! Map) return;
    tanitildi = j['t'] == 1;
    sayac = max(0, _n(j['n']).toInt());
    for (final x in (j['v'] as List? ?? const [])) {
      final s = DisSevkiyat.fromJson(x);
      if (s != null && sevkiyatlar.length < enFazlaSevkiyat) {
        sevkiyatlar.add(s);
        sayac = max(sayac, s.id);
      }
    }
    for (final x in (j['s'] as List? ?? const [])) {
      final s = DisSozlesme.fromJson(x);
      if (s != null && sozlesmeler.length < enFazlaSozlesme) sozlesmeler.add(s);
    }
    for (final x in (j['g'] as List? ?? const [])) {
      final k = DisKayit.fromJson(x);
      if (k != null) kayitEkle(k);
    }
    for (final x in (j['k'] as List? ?? const [])) {
      if (x is num && kabul.length < 12) kabul.add(x.toInt());
    }
    final u = j['u'];
    if (u is Map) {
      for (final e in u.entries) {
        final v = _n(e.value);
        final p = '${e.key}'.split('|');
        if (v > 0 && p.length == 3 && disTicaretMaliMi(p[1]) && talepKullanim.length < 40) talepKullanim['${e.key}'] = v;
      }
    }
  }
}
