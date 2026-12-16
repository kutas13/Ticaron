// Fabrikalar ve üretim zincirleri: ara mallar, fabrika türleri, reçeteler ve fabrikanın durumu.
// Arayüzden ve Oyun sınıfından bağımsızdır; para ve stok işlemleri lib/factory_ops.dart'ta.
//
// Mal kimliği iki türlüdür:
// * "Meslek:sıra" (ör. "Çiftçi:0" buğday, "Bakkal:0" ekmek): dükkânlarda satılan ürünün kendisi.
//   Birimi mesleğin sektör birimidir (Sube.stok ile aynı), depoya ve dükkâna sevk edilebilir.
// * Ara mal kimliği (ör. "un", "seker"): yalnızca fabrikalar arasında dolaşır, toptan alınıp satılır.
import 'dart:math';
import 'dart:ui';

import 'data.dart';
import 'economy.dart';
import 'products.dart';
import 'staff.dart';

// --- Ara mallar ---

class AraMal {
  final String id, ad, birim;

  /// Oyunun başındaki toptan birim fiyatı (KDV hariç).
  final double fiyat;
  final double paletBasi, kdv;

  /// Fiyatı hangi sektörün toptan piyasasıyla birlikte oynar.
  final String sektor;

  /// Ucuz alındığı üretim illeri.
  final Set<int> iller;
  const AraMal(this.id, this.ad, this.birim, this.fiyat, this.paletBasi, this.kdv, this.sektor, this.iller);
}

const araMallar = <AraMal>[
  AraMal('tohum', 'Tohum ve gübre', 'çuval', 150, 40, 0.01, 'Tarım ve hayvancılık', {42, 26, 1, 35}),
  AraMal('yem', 'Hayvan yemi', 'çuval', 260, 40, 0.01, 'Tarım ve hayvancılık', {42, 3, 10, 16}),
  AraMal('pancar', 'Şeker pancarı', 'kasa', 120, 40, 0.01, 'Tarım ve hayvancılık', {42, 3, 66, 58}),
  AraMal('pamuk', 'Pamuk', 'balya', 600, 20, 0.01, 'Tarım ve hayvancılık', {63, 1, 9, 21}),
  AraMal('un', 'Un', 'çuval', 420, 40, 0.01, 'Tarım ve hayvancılık', {42, 26, 21, 63}),
  AraMal('seker', 'Toz şeker', 'çuval', 520, 40, 0.01, 'Tarım ve hayvancılık', {42, 3, 66}),
  AraMal('ambalaj', 'Ambalaj', 'koli', 200, 100, 0.20, 'Sanayi ve zanaat', {34, 41, 16}),
  AraMal('kereste', 'Kereste', 'm³', 1800, 12, 0.20, 'Sanayi ve zanaat', {37, 14, 81, 67}),
  AraMal('plastik', 'Plastik granül', 'çuval', 350, 40, 0.20, 'Enerji ve maden', {41, 31, 35}),
  AraMal('kum', 'Kum ve kireçtaşı', 'ton', 150, 60, 0.20, 'Enerji ve maden', {41, 54, 26}),
  AraMal('cip', 'Elektronik kart', 'koli', 2500, 50, 0.20, 'Teknoloji', {34, 41}),
  AraMal('celik', 'Çelik sac', 'ton', 9000, 2, 0.20, 'Enerji ve maden', {41, 80, 78, 67}),
  AraMal('sondaj', 'Sondaj ekipmanı', 'set', 20000, 10, 0.20, 'Enerji ve maden', {72, 2, 56, 73, 47}),
];

final _araMalOnbellegi = {for (final a in araMallar) a.id: a};
AraMal? araMal(String id) => _araMalOnbellegi[id];

// --- Mal kimliği yardımcıları ---

final _urunOnbellegi = <String, (Meslek, int)?>{};

/// "Meslek:sıra" kimliğinin meslek ve ürün sırası; ara malda null.
(Meslek, int)? malUrunu(String id) => _urunOnbellegi.putIfAbsent(id, () {
      final i = id.lastIndexOf(':');
      if (i <= 0) return null;
      final ad = id.substring(0, i);
      final u = int.tryParse(id.substring(i + 1));
      if (u == null || u < 0 || u >= urunSayisi || !tumMeslekler.any((m) => m.ad == ad)) return null;
      return (meslekBul(ad), u);
    });

/// Dükkânda satılan bir ürün mü (depoya ve şubeye gidebilir).
bool bagliMal(String id) => malUrunu(id) != null;

/// Kimlik tanınıyor mu (bozuk kayıtları ayıklamak için).
bool gecerliMal(String id) => araMal(id) != null || malUrunu(id) != null;

String malAdi(String id) {
  final u = malUrunu(id);
  if (u != null) return urunleri(u.$1)[u.$2].ad;
  return araMal(id)?.ad ?? id;
}

String malBirimi(String id) => malUrunu(id)?.$1.sektor.urun ?? araMal(id)?.birim ?? 'birim';
double malPaletBasi(String id) => malUrunu(id)?.$1.sektor.paletBasi ?? araMal(id)?.paletBasi ?? 40;
double malKdv(String id) => malUrunu(id)?.$1.sektor.kdv ?? araMal(id)?.kdv ?? 0.2;

/// Ürünün hangi meslekte satıldığı (ara malda null).
String? malMeslegi(String id) => malUrunu(id)?.$1.ad;

// --- Fabrika türleri ---

enum FabrikaCizim { tarla, ahir, degirmen, firin, rafineri, mandira, sise, dokuma, atolye, silo, elektronik, montaj }

/// Bir partinin girdileri ve çıktısı. Bir üretim hattı [FabrikaTuru.sure] saniyede bir parti üretir.
class Recete {
  final String ad, cikti;
  final double miktar;
  final Map<String, double> girdi;
  const Recete(this.ad, this.cikti, this.miktar, this.girdi);
}

class FabrikaTuru {
  final String id, ad, aciklama;

  /// Açılması için gereken en yüksek şirket değeri.
  final double gerekenDeger;

  /// Kurulum bedeli; aylık (30 dakika) elektrik (tam çalışırken), bakım ve kira (oyunun başındaki fiyatlarla).
  final double kurulum, elektrik, bakim, kira;

  /// Bir üretim hattının tam kadrosu.
  final int isci;

  /// Bir partinin üretim süresi (sn).
  final double sure;

  /// Ham madde ve ürün için depolama (palet), 1. seviyede.
  final double stokPalet;

  /// Verimin %12 arttığı iller (ham maddeye ve ustaya yakınlık).
  final Set<int> iller;
  final FabrikaCizim cizim;
  final Color renk;
  final List<Recete> receteler;

  /// Nitelikli işgücü ister: küçük illerde verim düşer.
  final bool ileriTeknoloji;
  const FabrikaTuru(this.id, this.ad, this.aciklama,
      {required this.gerekenDeger,
      required this.kurulum,
      required this.isci,
      required this.elektrik,
      required this.bakim,
      required this.kira,
      required this.sure,
      required this.stokPalet,
      required this.iller,
      required this.cizim,
      required this.renk,
      required this.receteler,
      this.ileriTeknoloji = false});

  /// Bu türün kullandığı bütün ham maddeler.
  Set<String> get girdiler => {for (final r in receteler) ...r.girdi.keys};
}

const fabrikaTurleri = <FabrikaTuru>[
  FabrikaTuru('tarim', 'Tarım işletmesi', 'Tarlada buğday, mısır, pancar, pamuk ve yem bitkisi yetiştirir. Kışın verim düşer.',
      gerekenDeger: 750000,
      kurulum: 600000,
      isci: 4,
      elektrik: 38000,
      bakim: 23000,
      kira: 25000,
      sure: 60,
      stokPalet: 30,
      iller: {42, 26, 6, 1, 63, 21, 22, 59, 45, 9, 33, 31},
      cizim: FabrikaCizim.tarla,
      renk: Color(0xFF65A30D),
      receteler: [
        Recete('Buğday', 'Çiftçi:0', 84, {'tohum': 23.5}),
        Recete('Mısır', 'Çiftçi:3', 84, {'tohum': 23.5}),
        Recete('Patates', 'Çiftçi:1', 84, {'tohum': 27}),
        Recete('Şeker pancarı', 'pancar', 133, {'tohum': 21}),
        Recete('Pamuk', 'pamuk', 27, {'tohum': 26}),
        Recete('Yem bitkisi', 'yem', 62, {'tohum': 21}),
      ]),
  FabrikaTuru('hayvan', 'Hayvancılık tesisi', 'Yemle süt ve besi hayvanı üretir. Yemi tarım işletmenden alabilirsin.',
      gerekenDeger: 1500000,
      kurulum: 1200000,
      isci: 6,
      elektrik: 58000,
      bakim: 35000,
      kira: 37000,
      sure: 60,
      stokPalet: 40,
      iller: {42, 25, 36, 3, 10, 16, 20},
      cizim: FabrikaCizim.ahir,
      renk: Color(0xFFB45309),
      receteler: [
        Recete('Çiğ süt', 'Süt üreticisi:0', 168, {'yem': 59}),
        Recete('Besi danası', 'Besici:0', 168, {'yem': 64}),
        Recete('Kuzu', 'Besici:1', 168, {'yem': 61.5}),
      ]),
  FabrikaTuru('un', 'Un fabrikası', 'Buğdayı una, mısırı karma yeme işler.',
      gerekenDeger: 3000000,
      kurulum: 2500000,
      isci: 10,
      elektrik: 100000,
      bakim: 60000,
      kira: 65000,
      sure: 30,
      stokPalet: 40,
      iller: {42, 26, 21, 63, 1},
      cizim: FabrikaCizim.degirmen,
      renk: Color(0xFFD6B77A),
      receteler: [
        Recete('Un', 'un', 79, {'Çiftçi:0': 101}),
        Recete('Karma yem', 'yem', 128, {'Çiftçi:3': 96}),
      ]),
  FabrikaTuru('ekmek', 'Ekmek fabrikası', 'Undan markete paket ekmek, fırınlara ekmek, simit ve kurabiye.',
      gerekenDeger: 3000000,
      kurulum: 2000000,
      isci: 8,
      elektrik: 80000,
      bakim: 48000,
      kira: 52000,
      sure: 20,
      stokPalet: 24,
      iller: {34, 6, 35, 42},
      cizim: FabrikaCizim.firin,
      renk: Color(0xFFF97316),
      receteler: [
        Recete('Paket ekmek (market)', 'Bakkal:0', 572, {'un': 17.8, 'ambalaj': 5.3}),
        Recete('Ekmek (fırın)', 'Fırın:0', 302, {'un': 20.3}),
        Recete('Simit', 'Fırın:1', 302, {'un': 16.9, 'seker': 2.05}),
        Recete('Simit (simitçi)', 'Simitçi:0', 302, {'un': 16.9, 'seker': 2.05}),
        Recete('Kurabiye', 'Fırın:5', 302, {'un': 11.9, 'seker': 4.8, 'Süt üreticisi:3': 9.3}),
      ]),
  FabrikaTuru('seker', 'Şeker fabrikası', 'Pancardan toz şeker, şeker ve sütten çikolata.',
      gerekenDeger: 8000000,
      kurulum: 6000000,
      isci: 24,
      elektrik: 240000,
      bakim: 144000,
      kira: 156000,
      sure: 40,
      stokPalet: 120,
      iller: {42, 3, 26, 66, 58},
      cizim: FabrikaCizim.rafineri,
      renk: Color(0xFFE5E7EB),
      receteler: [
        Recete('Toz şeker', 'seker', 205, {'pancar': 498}),
        Recete('Çikolata (market)', 'Bakkal:2', 3430, {'seker': 61.5, 'Süt üreticisi:0': 78, 'ambalaj': 32}),
      ]),
  FabrikaTuru('sut', 'Süt ürünleri fabrikası', 'Çiğ sütten paket süt, yoğurt, peynir, tereyağı ve dondurma.',
      gerekenDeger: 8000000,
      kurulum: 5000000,
      isci: 20,
      elektrik: 200000,
      bakim: 120000,
      kira: 130000,
      sure: 30,
      stokPalet: 90,
      iller: {10, 16, 3, 20, 45},
      cizim: FabrikaCizim.mandira,
      renk: Color(0xFF38BDF8),
      receteler: [
        Recete('Paket süt (market)', 'Bakkal:1', 2140, {'Süt üreticisi:0': 168, 'ambalaj': 23}),
        Recete('Yoğurt', 'Süt üreticisi:1', 350, {'Süt üreticisi:0': 192}),
        Recete('Peynir', 'Süt üreticisi:2', 350, {'Süt üreticisi:0': 203}),
        Recete('Tereyağı', 'Süt üreticisi:3', 350, {'Süt üreticisi:0': 203}),
        Recete('Beyaz peynir (şarküteri)', 'Şarküteri:0', 1130, {'Süt üreticisi:0': 175, 'ambalaj': 16.7}),
        Recete('Dondurma (market)', 'Bakkal:4', 2140, {'Süt üreticisi:0': 98, 'seker': 23, 'ambalaj': 20}),
      ]),
  FabrikaTuru('icecek', 'İçecek fabrikası', 'Ayran, gazlı içecek, limonata ve soğuk çay şişeler.',
      gerekenDeger: 15000000,
      kurulum: 9000000,
      isci: 35,
      elektrik: 360000,
      bakim: 216000,
      kira: 234000,
      sure: 20,
      stokPalet: 90,
      iller: {34, 41, 35, 16},
      cizim: FabrikaCizim.sise,
      renk: Color(0xFF06B6D4),
      receteler: [
        Recete('Ayran', 'Dönerci:2', 1360, {'Süt üreticisi:0': 176, 'ambalaj': 32}),
        Recete('Gazlı içecek', 'Dönerci:5', 1360, {'seker': 49, 'ambalaj': 56}),
        Recete('Limonata', 'Kafe:4', 1360, {'seker': 46, 'ambalaj': 48}),
        Recete('Soğuk çay', 'Çay üreticisi:5', 420, {'seker': 31, 'ambalaj': 48, 'Çay üreticisi:0': 63}),
      ]),
  FabrikaTuru('tekstil', 'Tekstil fabrikası', 'Pamuktan tişört, nevresim ve pantolon dokur.',
      gerekenDeger: 25000000,
      kurulum: 14000000,
      isci: 55,
      elektrik: 560000,
      bakim: 336000,
      kira: 364000,
      sure: 40,
      stokPalet: 160,
      iller: {16, 20, 27, 46, 34},
      cizim: FabrikaCizim.dokuma,
      renk: Color(0xFFEC4899),
      receteler: [
        Recete('Tişört (atölye)', 'Tekstil atölyesi:0', 603, {'pamuk': 207}),
        Recete('Nevresim', 'Tekstil atölyesi:2', 603, {'pamuk': 216}),
        Recete('Tişört (butik)', 'Butik:0', 8010, {'pamuk': 174, 'ambalaj': 62}),
        Recete('Pantolon (butik)', 'Butik:1', 8010, {'pamuk': 191, 'ambalaj': 50}),
      ]),
  FabrikaTuru('mobilya', 'Mobilya fabrikası', 'Keresteden sandalye, masa ve dolap; plastikten bahçe sandalyesi.',
      gerekenDeger: 40000000,
      kurulum: 20000000,
      isci: 79,
      elektrik: 800000,
      bakim: 480000,
      kira: 520000,
      sure: 60,
      stokPalet: 250,
      iller: {38, 16, 34, 54},
      cizim: FabrikaCizim.atolye,
      renk: Color(0xFF8B5A2B),
      receteler: [
        Recete('Sandalye', 'Marangoz:1', 1290, {'kereste': 148}),
        Recete('Masa', 'Marangoz:2', 1290, {'kereste': 154}),
        Recete('Dolap', 'Marangoz:3', 1290, {'kereste': 136, 'plastik': 61}),
        Recete('Plastik sandalye', 'Plastik atölyesi:3', 1290, {'plastik': 792}),
      ]),
  FabrikaTuru('insaat', 'İnşaat malzemesi fabrikası', 'Kireçtaşından çimento, plastik ve kumdan boya. Elektrik canavarı.',
      gerekenDeger: 80000000,
      kurulum: 40000000,
      isci: 157,
      elektrik: 1600000,
      bakim: 960000,
      kira: 1040000,
      sure: 60,
      stokPalet: 450,
      iller: {41, 54, 26, 6, 16},
      cizim: FabrikaCizim.silo,
      renk: Color(0xFFD97706),
      receteler: [
        Recete('Çimento', 'Nalbur:3', 427, {'kum': 2990}),
        Recete('Boya', 'Nalbur:1', 427, {'plastik': 914, 'kum': 853}),
      ]),
  FabrikaTuru('elektronik', 'Elektronik üretim tesisi', 'Elektronik karttan telefon, kulaklık, şarj aleti ve bilgisayar.',
      gerekenDeger: 150000000,
      kurulum: 80000000,
      isci: 314,
      elektrik: 3200000,
      bakim: 1920000,
      kira: 2080000,
      sure: 45,
      stokPalet: 700,
      iller: {34, 41, 45, 16},
      cizim: FabrikaCizim.elektronik,
      renk: Color(0xFF8B5CF6),
      ileriTeknoloji: true,
      receteler: [
        Recete('Akıllı telefon', 'Telefoncu:5', 51500, {'cip': 288, 'plastik': 320}),
        Recete('Kulaklık', 'Telefoncu:2', 51500, {'cip': 224, 'plastik': 549}),
        Recete('Şarj aleti', 'Telefoncu:1', 51500, {'cip': 192, 'plastik': 686}),
        Recete('Bilgisayar', 'Bilgisayar tamircisi:5', 2490, {'cip': 320}),
      ]),
  FabrikaTuru('otomotiv', 'Otomotiv fabrikası', 'Çelik, elektronik kart ve plastikten otomobil, motosiklet ve lastik.',
      gerekenDeger: 400000000,
      kurulum: 250000000,
      isci: 982,
      elektrik: 10000000,
      bakim: 6000000,
      kira: 6500000,
      sure: 120,
      stokPalet: 4000,
      iller: {16, 41, 54, 34},
      cizim: FabrikaCizim.montaj,
      renk: Color(0xFF3B82F6),
      ileriTeknoloji: true,
      receteler: [
        Recete('Otomobil', 'Oto galerici:3', 14200, {'celik': 444, 'cip': 747, 'plastik': 3050}),
        Recete('Motosiklet', 'Oto galerici:4', 14200, {'celik': 444, 'cip': 533, 'plastik': 3050}),
        Recete('Lastik', 'Lastikçi:3', 14200, {'plastik': 17100}),
      ]),
  FabrikaTuru('petrol', 'Petrol sondaj sahası', 'Kuyu açıp ham petrolü işler; benzin, motorin ve LPG üretir. Çok pahalı bir yatırım.',
      gerekenDeger: 10000000000,
      kurulum: 7500000000,
      isci: 600,
      elektrik: 120000000,
      bakim: 80000000,
      kira: 60000000,
      sure: 120,
      stokPalet: 6000,
      iller: {72, 2, 56, 73, 47},
      cizim: FabrikaCizim.rafineri,
      renk: Color(0xFF111827),
      ileriTeknoloji: true,
      receteler: [
        Recete('Benzin', 'Akaryakıt istasyonu:0', 90000, {'sondaj': 60}),
        Recete('Motorin', 'Akaryakıt istasyonu:1', 90000, {'sondaj': 60}),
        Recete('LPG', 'Akaryakıt istasyonu:2', 90000, {'sondaj': 45}),
      ]),
];

final _turOnbellegi = {for (final t in fabrikaTurleri) t.id: t};
FabrikaTuru? fabrikaTuruBul(String id) => _turOnbellegi[id];

/// Aşamaya (Esnaf, Zincir, Toptancı, Üretici, Holding) göre en fazla fabrika sayısı.
const fabrikaSiniri = [3, 6, 15, 40, 100];

/// Fabrika işçisinin aylık maaşı (işverene maliyet, oyunun başındaki fiyatlarla).
const fabrikaIsciMaasi = 28000.0;

/// Otomasyonun en yüksek kademesi ve en fazla seviye.
const enFazlaOtomasyon = 3;
const enFazlaFabrikaSeviyesi = 5;

/// Toptancıya satışta piyasa değerinin bu oranı alınır.
const toptanSatisOrani = 0.9;

/// Kapanışta stok bu oranla, makine ve bina defter değerinin bu oranıyla satılır.
const kapanisStokOrani = 0.7;
const kapanisHurdaOrani = 0.5;

/// Mevsime göre tarla ve ahır verimi (0 kış, 1 ilkbahar, 2 yaz, 3 sonbahar).
double mevsimVerimi(String tur, int mevsim) => switch (tur) {
      'tarim' => const [0.35, 1.0, 1.35, 0.9][mevsim.clamp(0, 3)],
      'hayvan' => const [0.9, 1.05, 1.0, 1.0][mevsim.clamp(0, 3)],
      _ => 1.0,
    };

// --- Fabrikanın durumu ---

/// Fabrikanın bir aylık özeti.
class FabrikaAy {
  /// uretim: üretilen parti; uretimDegeri: üretilen malın maliyeti; gider: ödenen nakit gider;
  /// gelir: toptan satış (KDV hariç); bos: boşta geçen kapasitenin gidere yazılan kısmı; fire: bozulan mal.
  double uretim, uretimDegeri, gider, gelir, bos, fire;
  FabrikaAy({this.uretim = 0, this.uretimDegeri = 0, this.gider = 0, this.gelir = 0, this.bos = 0, this.fire = 0});

  List<num> toJson() => [for (final v in [uretim, uretimDegeri, gider, gelir, bos, fire]) (v * 10).round() / 10];
  factory FabrikaAy.fromJson(dynamic j) {
    if (j is! List) return FabrikaAy();
    double d(int i) => i < j.length && j[i] is num ? (j[i] as num).toDouble() : 0;
    return FabrikaAy(uretim: d(0), uretimDegeri: d(1), gider: d(2), gelir: d(3), bos: d(4), fire: d(5));
  }
}

/// Engel: üretim neden durdu.
enum FabrikaDurumu { calisiyor, hammaddeYok, depoDolu, isciYok, durduruldu, receteYok }

class Fabrika {
  final int id;
  final String tur;
  final int plaka;
  String ad;
  int seviye, hat, otomasyon, isci, recete;

  /// Oyuncu üretimi durdurmadıysa true.
  bool aktif;

  /// Ham madde azalınca kendiliğinden tedarik et.
  bool otoTedarik;

  /// Ürünün otomatik gideceği yer: `p` toptancı, `d<plaka>` depo, `s<sıra>` şube, `f<kimlik>` fabrika; null elde tut.
  String? hedef;

  /// Arsa satın alındıysa kira ödenmez.
  bool arsa;
  double arsaDegeri;

  /// Makine ve binanın defter değeri (amortismanla azalır) ve toplam yatırım.
  double yatirim, toplamYatirim;

  /// Mal kimliği → miktar ve ortalama birim maliyet (KDV hariç).
  final Map<String, double> stok, maliyet;

  /// Sürmekte olan partinin ilerlemesi (0-1).
  double ilerleme;

  /// Henüz bir partiye yüklenmemiş dönüşüm gideri (yarı mamul): işçilik, elektrik, bakım, kira, amortisman.
  double havuz;

  /// Tahakkuk edip gün sonunda ödenecek nakit gider (KDV hariç).
  double odenecek;

  /// Bugün tahakkuk eden giderin kırılımı: maaş, elektrik, bakım, kira, amortisman.
  final List<double> bugun;

  FabrikaAy buAy, gecenAy;

  /// Kadro (G05): fabrika müdürü, usta işçiler (üretim personeli), güvenlik. Maaşları merkezi bordrodan ödenir.
  final List<Kisi> kadro;
  IkEtki? _ik;

  /// Anonim işçilerin mutluluğu (0-100), zam oranı (standart maaşın üstü), prim etkisi ve üretime etkisi (günlük hesaplanır).
  double isciMutluluk, isciZam, isciPrim;
  double ikVerim = 1;

  IkEtki get ik => _ik ??= IkEtki.hesapla(kadro);
  void ikYenile() => _ik = null;

  /// Anlık durum (kaydedilmez).
  FabrikaDurumu durum = FabrikaDurumu.calisiyor;

  Fabrika({
    required this.id,
    required this.tur,
    required this.plaka,
    required this.ad,
    this.seviye = 1,
    this.hat = 1,
    this.otomasyon = 0,
    this.isci = 0,
    this.recete = 0,
    this.aktif = true,
    this.otoTedarik = false,
    this.hedef,
    this.arsa = false,
    this.arsaDegeri = 0,
    this.yatirim = 0,
    this.toplamYatirim = 0,
    Map<String, double>? stok,
    Map<String, double>? maliyet,
    this.ilerleme = 0,
    this.havuz = 0,
    this.odenecek = 0,
    List<double>? bugun,
    FabrikaAy? buAy,
    FabrikaAy? gecenAy,
    List<Kisi>? kadro,
    this.isciMutluluk = 70,
    this.isciZam = 0,
    this.isciPrim = 0,
  })  : kadro = kadro ?? [],
        stok = stok ?? {},
        maliyet = maliyet ?? {},
        bugun = bugun != null && bugun.length == 5 ? bugun : List.filled(5, 0.0),
        buAy = buAy ?? FabrikaAy(),
        gecenAy = gecenAy ?? FabrikaAy();

  FabrikaTuru get turu => fabrikaTuruBul(tur)!;
  Il get il => ilBul(plaka);
  Recete get aktifRecete => turu.receteler[recete.clamp(0, turu.receteler.length - 1)];

  /// Tam kadro: hat başına işçi, otomasyonla azalır.
  int get gerekenIsci => max(1, (turu.isci * hat * (1 - 0.22 * otomasyon)).ceil());

  /// Kadronun doluluğu (0-1). Eksik işçi üretimi aynı oranda düşürür.
  double get personelOrani => isci <= 0 ? 0 : min(1.0, isci / gerekenIsci);

  /// Bir binada kurulabilecek en fazla hat (makine).
  int get enFazlaHat => seviye + 1;

  double get kapasitePalet => turu.stokPalet * (1 + 0.6 * (seviye - 1));
  double get doluPalet => stok.entries.fold(0.0, (t, e) => t + e.value / malPaletBasi(e.key));
  double adet(String mal) => stok[mal] ?? 0.0;
  double get stokDegeri => stok.entries.fold(0.0, (t, e) => t + e.value * (maliyet[e.key] ?? 0.0));

  /// Üretim bölgesinde (ya da ürünün kendi üretim bölgesinde) verim %12 fazla.
  double get bolgeVerimi {
    final m = malMeslegi(aktifRecete.cikti);
    final bolge = turu.iller.contains(plaka) || (m != null && (uretimBolgeleri[m]?.contains(plaka) ?? false));
    final teknoloji = turu.ileriTeknoloji && il.buyukluk == 0 ? 0.9 : 1.0;
    return (bolge ? 1.12 : 1.0) * teknoloji;
  }

  /// Tam kadroyla saniyede üretilen parti (bütün hatlar).
  double nominalHiz(int mevsim) =>
      hat * (1 + 0.08 * otomasyon) * (1 + 0.04 * (seviye - 1)) * bolgeVerimi * mevsimVerimi(tur, mevsim) / turu.sure;

  /// Eldeki kadroyla saniyede üretilen parti.
  double hiz(int mevsim) => nominalHiz(mevsim) * personelOrani * ikVerim;

  /// Mal fabrikanın şu anki reçetesinde girdi mi.
  bool girdiMi(String mal) => aktifRecete.girdi.containsKey(mal);

  /// Stoka mal ekler, ortalama maliyeti günceller.
  void ekle(String mal, double miktar, double birimMaliyet) {
    if (miktar <= 1e-9) return;
    final double eski = stok[mal] ?? 0;
    final double eskiMaliyet = maliyet[mal] ?? 0;
    final yeni = eski + miktar;
    maliyet[mal] = (eski * eskiMaliyet + miktar * max(0.0, birimMaliyet)) / yeni;
    stok[mal] = yeni;
  }

  /// Stoktan düşer (en fazla eldeki kadar); düşülen miktarı döndürür.
  double cek(String mal, double miktar) {
    final double mevcut = stok[mal] ?? 0;
    final al = min(mevcut, max(0.0, miktar));
    final kalan = mevcut - al;
    if (kalan <= 1e-6) {
      stok.remove(mal);
      maliyet.remove(mal);
    } else {
      stok[mal] = kalan;
    }
    return al;
  }

  static double _y(double v) => (v * 100).round() / 100;

  Map<String, dynamic> toJson() => {
        'i': id,
        't': tur,
        'p': plaka,
        'a': ad,
        's': seviye,
        'h': hat,
        'o': otomasyon,
        'c': isci,
        'r': recete,
        if (!aktif) 'ak': false,
        if (otoTedarik) 'ot': true,
        if (hedef != null) 'hd': hedef,
        if (arsa) 'ar': _y(arsaDegeri),
        'y': _y(yatirim),
        'ty': _y(toplamYatirim),
        'st': {for (final e in stok.entries) e.key: _y(e.value)},
        'm': {for (final e in maliyet.entries) e.key: _y(e.value)},
        'il': (ilerleme * 1000).round() / 1000,
        'hv': _y(havuz),
        'od': _y(odenecek),
        'g': [for (final v in bugun) _y(v)],
        'ba': buAy.toJson(),
        'ga': gecenAy.toJson(),
        if (kadro.isNotEmpty) 'k': [for (final k in kadro) k.toJson()],
        if ((isciMutluluk - 70).abs() > 0.5) 'im': isciMutluluk.round(),
        if (isciZam > 0) 'iz': (isciZam * 1000).round() / 1000,
        if (isciPrim > 0.5) 'ip': isciPrim.round(),
      };

  /// Bozuk ya da bilinmeyen alanlar atlanır; tür bilinmiyorsa null.
  static Fabrika? fromJson(dynamic x) {
    if (x is! Map) return null;
    final j = Map<String, dynamic>.from(x);
    final tur = j['t'];
    if (tur is! String || fabrikaTuruBul(tur) == null) return null;
    double d(String a) => (j[a] as num?)?.toDouble() ?? 0;
    Map<String, double> harita(String a) {
      final m = <String, double>{};
      for (final e in ((j[a] ?? const {}) as Map).entries) {
        final k = e.key as String;
        final v = (e.value as num).toDouble();
        if (gecerliMal(k) && v.isFinite && v > 0) m[k] = v;
      }
      return m;
    }

    final stok = harita('st'), maliyet = harita('m');
    maliyet.removeWhere((k, _) => !stok.containsKey(k));
    final turu = fabrikaTuruBul(tur)!;
    final seviye = ((j['s'] as num?)?.toInt() ?? 1).clamp(1, enFazlaFabrikaSeviyesi);
    return Fabrika(
      id: (j['i'] as num).toInt(),
      tur: tur,
      plaka: ((j['p'] as num?)?.toInt() ?? 34).clamp(1, 81),
      ad: j['a'] as String? ?? turu.ad,
      seviye: seviye,
      hat: ((j['h'] as num?)?.toInt() ?? 1).clamp(1, seviye + 1),
      otomasyon: ((j['o'] as num?)?.toInt() ?? 0).clamp(0, enFazlaOtomasyon),
      isci: max(0, (j['c'] as num?)?.toInt() ?? 0),
      recete: ((j['r'] as num?)?.toInt() ?? 0).clamp(0, turu.receteler.length - 1),
      aktif: j['ak'] ?? true,
      otoTedarik: j['ot'] ?? false,
      hedef: j['hd'] as String?,
      arsa: j['ar'] != null,
      arsaDegeri: d('ar'),
      yatirim: max(0.0, d('y')),
      toplamYatirim: max(0.0, d('ty')),
      stok: stok,
      maliyet: {for (final k in stok.keys) k: maliyet[k] ?? 0.0},
      ilerleme: d('il').clamp(0.0, 1.0),
      havuz: max(0.0, d('hv')),
      odenecek: max(0.0, d('od')),
      bugun: [for (final v in (j['g'] as List? ?? const [])) max(0.0, (v as num).toDouble())],
      buAy: FabrikaAy.fromJson(j['ba']),
      gecenAy: FabrikaAy.fromJson(j['ga']),
      kadro: [for (final x in (j['k'] as List? ?? const [])) ?Kisi.fromJson(x)],
      isciMutluluk: ((j['im'] as num?)?.toDouble() ?? 70).clamp(0.0, 100.0),
      isciZam: ((j['iz'] as num?)?.toDouble() ?? 0).clamp(0.0, 0.5),
      isciPrim: max(0.0, (j['ip'] as num?)?.toDouble() ?? 0),
    );
  }
}

/// Fabrikaya gelen (ham madde) ya da fabrikalar arası yoldaki mal.
class FabrikaSevki {
  final String mal, kaynak, araclar;
  final double adet, birimMaliyet, sure;
  final int hedef;
  double kalan;
  FabrikaSevki(this.mal, this.adet, this.birimMaliyet, this.kaynak, this.araclar, this.sure, this.hedef, {double? kalan}) : kalan = kalan ?? sure;

  double get ilerleme => sure <= 0 ? 1 : (1 - kalan / sure).clamp(0.0, 1.0);

  List<dynamic> toJson() => [mal, (adet * 100).round() / 100, (birimMaliyet * 100).round() / 100, kaynak, araclar, sure, hedef, kalan];
  static FabrikaSevki? fromJson(dynamic j) {
    if (j is! List || j.length < 8 || j[0] is! String || !gecerliMal(j[0] as String)) return null;
    final adet = (j[1] as num).toDouble();
    if (adet <= 0) return null;
    return FabrikaSevki(j[0], adet, max(0.0, (j[2] as num).toDouble()), j[3] as String, j[4] as String, (j[5] as num).toDouble(), (j[6] as num).toInt(),
        kalan: (j[7] as num).toDouble());
  }
}
