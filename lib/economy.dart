// Ekonominin sabitleri: takvim, mevsimler, olaylar, tedarikçiler, nakliye, reklam.
// Arayüzden ve Oyun sınıfından bağımsızdır.
import 'dart:math';

import 'data.dart';
import 'provinces.dart';

/// Oyun gerçek dakikayla ilerler: içerideki "gün" 1 dakika, ödemelerin yapıldığı
/// "ay" (dönem) 30 dakikadır.
const aySuresi = 1800.0;
const gunSuresi = 60.0;

/// Saniyeyi oyuncuya gösterilecek süreye çevirir: "40 sn", "12 dk", "2 sa 5 dk".
String sureYazi(double saniye) {
  if (saniye < 60) return '${max(1, saniye.round())} sn';
  final dk = (saniye / 60).round();
  if (dk < 60) return '$dk dk';
  return dk % 60 == 0 ? '${dk ~/ 60} sa' : '${dk ~/ 60} sa ${dk % 60} dk';
}

/// Oyunun başladığı yıl. Ayın ilk günü 1, son günü 30 sayılır.
const baslangicYili = 2027;

// --- Para (oyunun başındaki fiyatlarla; enflasyonla birlikte artar) ---

const baslangicParasi = 150000.0;

/// Başlangıç kademesinde, normal talepte bir dükkanın aylık brüt kârı.
const temelBrutKar = 180000.0;
const temelKira = 22000.0;
const temelFatura = 4500.0;
const temelSubeAcilis = 400000.0;

/// Her yeni şube bir öncekinden bu kat pahalıdır; arka arkaya şube açılamasın.
const subeZamKatsayisi = 1.7;
const temelBuyutme = 220000.0;

const depoAcilisUcreti = 250000.0;
const depoKirasi = 24000.0;
const depocuMaasi = 34000.0;
const lojistikUzmaniMaasi = 45000.0;
const depoPaleti = 60.0;

const kurumlarVergisi = 0.25;
const nakliyeKdv = 0.20;
const alisKdvVarsayilan = 0.10;

/// Mülkün fiyatı yıllık kiranın bu katıdır (kira çarpanı).
const mulkKiraCarpani = 15.0;

// --- Takvim ---

const ayAdlari = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

class Tarih {
  final int yil, ay, gun;
  const Tarih(this.yil, this.ay, this.gun);

  /// Oyunun başından beri geçen gün (0'dan başlar).
  factory Tarih.gunden(int mutlakGun) {
    final ayNo = mutlakGun ~/ 30;
    return Tarih(baslangicYili + ayNo ~/ 12, ayNo % 12 + 1, mutlakGun % 30 + 1);
  }

  /// 0: kış, 1: ilkbahar, 2: yaz, 3: sonbahar.
  int get mevsim => const [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0][ay - 1];
  String get mevsimAdi => const ['Kış', 'İlkbahar', 'Yaz', 'Sonbahar'][mevsim];

  /// Yılın kaçıncı günü (0-359).
  int get yilinGunu => (ay - 1) * 30 + gun - 1;

  @override
  String toString() => '$gun ${ayAdlari[ay - 1]} $yil';
}

/// Bayramlar her yıl yaklaşık 11 gün öne gelir. 2027 için tahmini başlangıç günleri.
int _bayramGunu(int yil, int y2027) => ((y2027 - (yil - 2027) * 11) % 360 + 360) % 360;
int ramazanBayrami(int yil) => _bayramGunu(yil, 68); // 9 Mart civarı
int kurbanBayrami(int yil) => _bayramGunu(yil, 135); // 16 Mayıs civarı

// --- Mevsimler: [kış, ilkbahar, yaz, sonbahar] talep çarpanları ---

const _mevsimsel = <String, List<double>>{
  'Dondurmacı': [0.45, 1.0, 1.7, 0.85],
  'Kafe': [1.2, 1.0, 0.85, 1.05],
  'Tüpçü': [1.6, 0.9, 0.6, 1.1],
  'Kamp alanı': [0.2, 0.9, 2.0, 0.7],
  'Pansiyon': [0.5, 1.0, 1.8, 0.9],
  'Tur rehberi': [0.5, 1.1, 1.7, 1.0],
  'Hediyelik eşyacı': [0.7, 1.0, 1.5, 0.9],
  'Balıkçı': [1.35, 0.95, 0.7, 1.1],
  'Halı saha': [0.7, 1.1, 1.3, 1.0],
  'Oto yıkama': [0.8, 1.2, 1.1, 1.0],
  'Lastikçi': [1.3, 1.0, 0.8, 1.2],
  'Çiçekçi': [1.0, 1.3, 0.9, 0.9],
  'Çiftçi': [0.6, 1.1, 1.3, 1.1],
  'Arıcı': [0.6, 0.9, 1.3, 1.2],
  'Fındıkçı': [0.8, 0.8, 1.4, 1.1],
  'Çay üreticisi': [0.5, 1.3, 1.3, 0.9],
  'Zeytinci': [1.3, 0.8, 0.7, 1.3],
  'Spor salonu': [1.0, 1.3, 1.0, 0.9],
  'Kırtasiye': [1.0, 0.8, 0.6, 1.5],
  'Etüt merkezi': [1.1, 1.1, 0.6, 1.2],
  'Dil kursu': [1.1, 1.0, 0.8, 1.2],
  'Sürücü kursu': [0.9, 1.1, 1.2, 0.9],
  'Düğün salonu': [0.6, 1.1, 1.6, 1.0],
  'Organizasyoncu': [0.8, 1.1, 1.3, 1.0],
  'Akaryakıt istasyonu': [0.9, 1.0, 1.15, 1.0],
  'Eczane': [1.3, 1.0, 0.85, 1.0],
};

/// Sahil illerinde yaz turizmi daha güçlüdür.
const sahilIlleri = {7, 48, 35, 9, 10, 17, 33, 31, 1, 22, 59, 61, 55};

double mevsimCarpani(Meslek m, int plaka, int mevsim) {
  var c = _mevsimsel[m.ad]?[mevsim] ?? (m.sektor.ad == 'Turizm' ? const [0.6, 1.0, 1.6, 0.9][mevsim] : 1.0);
  if (m.sektor.ad == 'Turizm') {
    // Turizm yoğunluğu yüksek ilde yaz çok hareketli, diğer mevsimler sönüktür (G06).
    final t = plaka >= 1 && plaka <= 81 ? ilBul(plaka).turizmOrani : 0.3; // -1: ülke geneli
    c *= mevsim == 2 ? 0.9 + 0.6 * t : 1.0 - 0.18 * t;
  }
  return c;
}

// --- Olaylar ---

class OlayTipi {
  final String id, ad, ikon, aciklama;
  final int sure;

  /// Etkilenen meslekler ya da sektörler; ikisi de boşsa herkes etkilenir.
  final Map<String, double> meslekler, sektorler;
  final double genelTalep, alis, nakliye, nakliyeSuresi;

  /// Takvim olayı mı (her yıl aynı dönemde) yoksa rastgele mi.
  final bool takvim;

  /// Rastgele olayın görülebileceği mevsimler; boşsa her mevsim.
  final Set<int> mevsimler;
  final Set<String> alisSektorleri;

  /// Olay belli bir ilde mi geçer (festival gibi).
  final bool ilBazli;
  const OlayTipi(
    this.id,
    this.ad,
    this.ikon,
    this.aciklama, {
    this.sure = 5,
    this.meslekler = const {},
    this.sektorler = const {},
    this.genelTalep = 1,
    this.alis = 1,
    this.alisSektorleri = const {},
    this.nakliye = 1,
    this.nakliyeSuresi = 1,
    this.takvim = false,
    this.mevsimler = const {},
    this.ilBazli = false,
  });
}

const olayTipleri = <OlayTipi>[
  // Takvim olayları
  OlayTipi('yilbasi', 'Yılbaşı alışverişi', '🎄', 'Hediye, pasta ve tatil talebi arttı.',
      sure: 11,
      takvim: true,
      meslekler: {'Pastane': 1.7, 'Hediyelik eşyacı': 1.9, 'Kuyumcu': 1.6, 'Çiçekçi': 1.4, 'Butik': 1.5, 'Şarküteri': 1.3},
      sektorler: {'Turizm': 1.3}),
  OlayTipi('sevgililer', 'Sevgililer Günü', '💝', 'Çiçekçi ve kuyumcuda yoğunluk.',
      sure: 5, takvim: true, meslekler: {'Çiçekçi': 3.0, 'Kuyumcu': 1.8, 'Pastane': 1.3, 'Kafe': 1.2}),
  OlayTipi('anneler', 'Anneler Günü', '💐', 'Hediye alışverişi hızlandı.',
      sure: 5, takvim: true, meslekler: {'Çiçekçi': 2.5, 'Butik': 1.4, 'Kuyumcu': 1.4, 'Pastane': 1.3}),
  OlayTipi('okul', 'Okullar açılıyor', '🎒', 'Kırtasiye, ayakkabı ve kurslara talep var.',
      sure: 15,
      takvim: true,
      meslekler: {'Kırtasiye': 3.0, 'Ayakkabıcı': 1.5, 'Butik': 1.3, 'Kreş': 1.4, 'Etüt merkezi': 1.5, 'Dil kursu': 1.4, 'Servisçi': 1.6}),
  OlayTipi('ramazan', 'Ramazan ayı', '🌙', 'İftar ve sahur alışverişi; pide fırınları dolu.',
      sure: 27, takvim: true, meslekler: {'Fırın': 1.4, 'Pideci': 1.6, 'Kebapçı': 1.2, 'Şarküteri': 1.25, 'Kafe': 0.8}),
  OlayTipi('ramazanBayrami', 'Ramazan Bayramı', '🍬', 'Bayramlık alışverişi ve tatil yolculukları.',
      sure: 6,
      takvim: true,
      meslekler: {'Pastane': 2.0, 'Şarküteri': 1.4, 'Butik': 1.6, 'Ayakkabıcı': 1.6, 'Kuaför': 1.4, 'Berber': 1.4},
      sektorler: {'Turizm': 1.4}),
  OlayTipi('kurban', 'Kurban Bayramı', '🐑', 'Kasap ve besicilerde yoğunluk, tatil bölgeleri dolu.',
      sure: 7, takvim: true, meslekler: {'Kasap': 2.5, 'Besici': 3.0, 'Kuaför': 1.3, 'Berber': 1.3}, sektorler: {'Turizm': 1.4}),
  // Rastgele olaylar
  OlayTipi('akaryakit', 'Motorine zam', '⛽', 'Nakliye ücretleri %15 arttı.', sure: 20, nakliye: 1.15),
  OlayTipi('indirim', 'Akaryakıta indirim', '🛢️', 'Nakliye ücretleri %8 düştü.', sure: 15, nakliye: 0.92),
  OlayTipi('kur', 'Kur şoku', '💱', 'Döviz yükseldi; ithal ürünlerin alış fiyatı arttı.',
      sure: 30, alis: 1.12, alisSektorleri: {'Teknoloji', 'Otomotiv ve ulaşım', 'Enerji ve maden', 'Sağlık'}),
  OlayTipi('kuraklik', 'Kuraklık', '🏜️', 'Tarım ürünleri pahalandı.',
      sure: 30, alis: 1.2, alisSektorleri: {'Tarım ve hayvancılık', 'Yeme içme'}, mevsimler: {2, 3}),
  OlayTipi('bereket', 'Bereketli hasat', '🌾', 'Hal fiyatları düştü.',
      sure: 20, alis: 0.85, alisSektorleri: {'Tarım ve hayvancılık'}, mevsimler: {2, 3}),
  OlayTipi('festival', 'Şehir festivali', '🎪', 'Festival kalabalığı yemek, eğlence ve turizme yaradı.',
      sure: 5, ilBazli: true, sektorler: {'Yeme içme': 1.5, 'Turizm': 1.5, 'Medya ve eğlence': 1.6}),
  OlayTipi('yogunluk', 'Yollarda yoğunluk', '🚧', 'Sevkiyatlar iki kat yavaş.', sure: 7, nakliyeSuresi: 2),
  OlayTipi('kar', 'Yoğun kar yağışı', '❄️', 'Yollar kapandı; sıcak içecek ve tüp satışı arttı.',
      sure: 6, mevsimler: {0}, nakliyeSuresi: 1.6, nakliye: 1.1, meslekler: {'Kafe': 1.25, 'Tüpçü': 1.5, 'Dondurmacı': 0.6}),
  OlayTipi('sicak', 'Sıcak hava dalgası', '🌡️', 'Dondurma ve serinleme talebi patladı.',
      sure: 7, mevsimler: {2}, meslekler: {'Dondurmacı': 1.7, 'Kamp alanı': 0.8, 'Kafe': 0.9}),
  OlayTipi('grip', 'Grip sezonu', '🤧', 'Eczanelerde yoğunluk.', sure: 15, mevsimler: {0, 3}, meslekler: {'Eczane': 1.5}),
  OlayTipi('durgunluk', 'Piyasada durgunluk', '📉', 'Tüketici harcamaları azaldı.', sure: 40, genelTalep: 0.9),
  OlayTipi('canlanma', 'Piyasa canlandı', '📈', 'Tüketici güveni arttı, harcamalar yükseldi.', sure: 30, genelTalep: 1.08),
  OlayTipi('viral', 'Sosyal medyada viral oldun', '🔥', 'Bir dükkanın paylaşıldı, kuyruk oluştu.', sure: 5, ilBazli: true),
  OlayTipi('denetim', 'Vergi denetimi', '🧾', 'Muhasebecisi olmayan dükkanlara eksik belge cezası kesildi.', sure: 1),
];

OlayTipi olayTipi(String id) => olayTipleri.firstWhere((t) => t.id == id);

class Olay {
  final String id;
  final int baslangic, bitis;

  /// İl bazlı olaylarda il; viral olayda dükkanın sırası.
  final int? il, sube;
  const Olay(this.id, this.baslangic, this.bitis, {this.il, this.sube});

  OlayTipi get tip => olayTipi(id);

  String get baslik => il != null && tip.id == 'festival' ? '${ilBul(il!).ad}: ${tip.ad}' : tip.ad;

  double talep(Meslek m, int plaka, int? subeNo) {
    final t = tip;
    if (t.id == 'viral') return subeNo == sube ? 2.0 : 1.0;
    if (t.ilBazli && plaka != il) return 1;
    return t.genelTalep * (t.meslekler[m.ad] ?? t.sektorler[m.sektor.ad] ?? 1);
  }

  double alis(Meslek m) => tip.alisSektorleri.isEmpty || tip.alisSektorleri.contains(m.sektor.ad) ? tip.alis : 1;

  /// Bu olay bir mesleği etkiliyor mu (arayüzde göstermek için).
  bool ilgili(Meslek m, int plaka, int? subeNo) =>
      (talep(m, plaka, subeNo) - 1).abs() > 0.01 || (alis(m) - 1).abs() > 0.01 || tip.nakliye != 1 || tip.nakliyeSuresi != 1;

  List<int> toJson() => [olayTipleri.indexWhere((t) => t.id == id), baslangic, bitis, il ?? -1, sube ?? -1];
  factory Olay.fromJson(List<dynamic> j) =>
      Olay(olayTipleri[j[0]].id, j[1], j[2], il: j[3] < 0 ? null : j[3], sube: j[4] < 0 ? null : j[4]);
}

/// Belirli bir günde başlaması gereken takvim olayları.
List<Olay> takvimOlaylari(int mutlakGun) {
  final t = Tarih.gunden(mutlakGun);
  final g = t.yilinGunu;
  final l = <Olay>[];
  void ekle(String id, int baslangicGunu) {
    if (g == baslangicGunu) l.add(Olay(id, mutlakGun, mutlakGun + olayTipi(id).sure));
  }

  ekle('yilbasi', 11 * 30 + 19); // 20 Aralık
  ekle('sevgililer', 30 + 9); // 10 Şubat
  ekle('anneler', 4 * 30 + 5); // 6 Mayıs
  ekle('okul', 8 * 30); // 1 Eylül
  final rb = ramazanBayrami(t.yil);
  ekle('ramazan', (rb - 30 + 360) % 360);
  ekle('ramazanBayrami', (rb - 3 + 360) % 360);
  ekle('kurban', (kurbanBayrami(t.yil) - 3 + 360) % 360);
  return l;
}

// --- Tedarikçiler ve bölgesel fiyatlar ---

/// Mesleğin malı nereden alınır.
String tedarikciAdi(Meslek m) =>
    const {
      'Manav': 'Hal',
      'Seracı': 'Tarım kooperatifi',
      'Çiftçi': 'Tarım kooperatifi',
      'Balıkçı': 'Balık hali',
      'Kasap': 'Et kombinası',
      'Besici': 'Yem fabrikası',
      'Tavukçu': 'Yem fabrikası',
      'Süt üreticisi': 'Yem fabrikası',
      'Fırın': 'Un fabrikası',
      'Simitçi': 'Un fabrikası',
      'Pideci': 'Un fabrikası',
      'Pastane': 'Un ve şeker toptancısı',
      'Kuyumcu': 'Kapalıçarşı toptancısı',
      'Akaryakıt istasyonu': 'Rafineri dağıtım',
      'Tüpçü': 'Gaz dolum tesisi',
      'Eczane': 'Ecza deposu',
      'Nalbur': 'Hırdavat toptancısı',
      'Telefoncu': 'Distribütör',
    }[m.ad] ??
    switch (m.sektor.ad) {
      'Perakende' => 'Toptancı',
      'Yeme içme' => 'Gıda toptancısı',
      'Tarım ve hayvancılık' => 'Tarım kooperatifi',
      'Sanayi ve zanaat' => 'Ham madde tedarikçisi',
      'Otomotiv ve ulaşım' => 'Yedek parça toptancısı',
      'İnşaat ve emlak' => 'Yapı market toptancısı',
      'Teknoloji' => 'Distribütör',
      'Sağlık' => 'Medikal toptancı',
      'Enerji ve maden' => 'Enerji dağıtım',
      _ => 'Malzeme toptancısı',
    };

/// Ham maddenin üretildiği, en ucuz alındığı iller.
const uretimBolgeleri = <String, Set<int>>{
  'Manav': {7, 33, 35, 1, 16},
  'Seracı': {7, 33},
  'Balıkçı': {61, 55, 35, 17, 52, 53},
  'Fındıkçı': {52, 28, 61, 81, 14},
  'Çay üreticisi': {53, 61, 8},
  'Zeytinci': {35, 9, 10, 17, 48, 31},
  'Kasap': {25, 36, 4, 49, 65},
  'Besici': {42, 25, 36, 3},
  'Süt üreticisi': {10, 16, 3, 20},
  'Fırın': {42, 26, 21, 63},
  'Simitçi': {42, 26},
  'Pideci': {42, 55},
  'Kebapçı': {27, 63, 1},
  'Dondurmacı': {46},
  'Kuyumcu': {34},
  'Butik': {34, 16, 27},
  'Tekstil atölyesi': {16, 20, 27, 46},
  'Halıcı': {20, 64, 27},
  'Ayakkabıcı': {34, 42},
  'Marangoz': {38, 16, 34},
  'Demirci': {41, 80, 78},
  'Camcı': {41, 34},
  'Akaryakıt istasyonu': {41, 35, 31},
  'Tüpçü': {41, 35},
};

const merkezIller = {34, 6, 35, 16, 7, 1, 33, 27, 42, 41};

/// Tedarikçinin bu ildeki fiyat çarpanı: üretim bölgeleri ve büyük merkezler ucuzdur.
double bolgeCarpani(Meslek m, int plaka) {
  if (uretimBolgeleri[m.ad]?.contains(plaka) ?? false) return 0.84;
  if (merkezIller.contains(plaka)) return 0.94;
  return ilBul(plaka).buyukluk == 1 ? 1.0 : 1.07;
}

String bolgeNotu(Meslek m, int plaka) {
  if (uretimBolgeleri[m.ad]?.contains(plaka) ?? false) return 'Üretim bölgesi';
  if (merkezIller.contains(plaka)) return 'Büyük merkez';
  return ilBul(plaka).buyukluk == 1 ? 'Orta ölçek' : 'Küçük tedarikçi';
}

/// Toplu alım indirimi (palet sayısına göre).
double topluIndirim(double palet) => palet >= 99 ? 0.08 : (palet >= 33 ? 0.05 : (palet >= 8 ? 0.02 : 0));

// --- Nakliye ---

/// İki il arası tahmini karayolu mesafesi (km). Aynı il içinde 15 km.
double mesafe(int a, int b) {
  if (a == b) return 15;
  final x = ilBul(a), y = ilBul(b);
  const r = 6371.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(y.enlem - x.enlem), dLon = rad(y.boylam - x.boylam);
  final h = pow(sin(dLat / 2), 2) + cos(rad(x.enlem)) * cos(rad(y.enlem)) * pow(sin(dLon / 2), 2);
  return (2 * r * asin(sqrt(h)) * 1.3).roundToDouble();
}

class Nakliye {
  final int tir, kamyonet;
  final double km, ucret, saat;
  const Nakliye(this.tir, this.kamyonet, this.km, this.ucret, this.saat);

  String get araclar => [if (tir > 0) '$tir tır', if (kamyonet > 0) '$kamyonet kamyonet'].join(' + ');

  /// Gerçek saniye cinsinden yol süresi.
  double get sure => saat / 24 * gunSuresi;
}

const _tirPalet = 33.0, _tirSabit = 3000.0, _tirKm = 42.0;
const _kamyonetPalet = 8.0, _kamyonetSabit = 900.0, _kamyonetKm = 22.0;

/// En ucuz araç karışımı. hazirlik: yükleme ve tedarikçinin hazırlık süresi (saat).
Nakliye nakliyeHesapla(double palet, double km, {double endeks = 1, double ucretCarpani = 1, double sureCarpani = 1, double hazirlik = 6}) {
  if (palet <= 0) return Nakliye(0, 0, km, 0, 0);
  var tir = (palet / _tirPalet).floor();
  final kalan = palet - tir * _tirPalet;
  var kamyonet = 0;
  if (kalan > 0.001) {
    final k = (kalan / _kamyonetPalet).ceil();
    final kUcret = k * (_kamyonetSabit + km * _kamyonetKm);
    final tUcret = _tirSabit + km * _tirKm;
    if (kUcret <= tUcret) {
      kamyonet = k;
    } else {
      tir++;
    }
  }
  final ucret = (tir * (_tirSabit + km * _tirKm) + kamyonet * (_kamyonetSabit + km * _kamyonetKm)) * endeks * ucretCarpani;
  final saat = (hazirlik + km / 65) * sureCarpani;
  return Nakliye(tir, kamyonet, km, ucret.roundToDouble(), saat);
}

// --- Reklam ---

class Reklam {
  final String ad, ikon;
  final double ucret, etki;
  final int gun;
  const Reklam(this.ad, this.ikon, this.ucret, this.gun, this.etki);
}

const reklamlar = <Reklam>[
  Reklam('El ilanı', '📄', 6000, 5, 0.10),
  Reklam('Sosyal medya', '📱', 22000, 10, 0.20),
  Reklam('Yerel radyo', '📻', 55000, 15, 0.25),
  Reklam('Billboard', '🪧', 110000, 30, 0.35),
];

// --- Yardımcılar ---

/// Standart normal dağılımdan sayı (Box-Muller).
double normal(Random r) {
  final u = max(1e-12, r.nextDouble());
  return sqrt(-2 * log(u)) * cos(2 * pi * r.nextDouble());
}

String yuzde(double v, {int basamak = 1}) => '%${(v * 100).toStringAsFixed(basamak).replaceAll('.', ',')}';
