// Mesleklere özel oynanış (G04): 99 meslek 16 mekanik arketipine bağlanır. Her arketipin kendi
// durumu (kayıtta Sube 'mk'), kararları ve günlük hesabı vardır. Bu dosya arayüzden ve Oyun
// sınıfından bağımsızdır: arketip haritası, meslek verileri, durum sınıfları ve saf hesaplar.
// Kurallar ve para hareketleri lib/jobs_ops.dart (Oyun parçası), ekranlar lib/jobs_ui.dart.
import 'dart:math';

import 'data.dart';

// --- Arketipler ---

enum Arketip {
  market('Market ve raf yönetimi', 'Raf kapasitesi, kampanya, müşteri yoğunluğu ve fiyat'),
  firin('Fırın üretimi', 'Girdi stoğu, fırın kapasitesi, dakikalık üretim hedefi ve bayat fire'),
  restoran('Restoran işletmesi', 'Menü ve tarif maliyeti, aşçı, masa kapasitesi, porsiyon ve memnuniyet'),
  galeri('Araç alım satımı', 'Sıfır ve ikinci el araç stoğu, değer kaybı, ilan fiyatı ve pazarlık'),
  konaklama('Kapasite ve rezervasyon', 'Oda (koltuk, saha) sayısı, grup rezervasyonu, doluluk ve sezon'),
  kuyumcu('Kıymetli maden', 'Altın (döviz) fiyatı, has stoğu, makas, işçilik, vitrin çeşidi ve stok değeri'),
  insaat('Müteahhitlik', 'Arsa, proje, inşaat maliyeti ve süresi, daire satışı ve kiralama'),
  lojistik('Filo ve taşıma sözleşmeleri', 'Araç filosu, şoför, sözleşme, yakıt, bakım ve zamanında teslim'),
  atolye('Sipariş üretimi ve ihracat', 'Ham madde, makine, işçi, üretim siparişi, termin ve ihracat'),
  tarim('Tarım ve hayvancılık', 'Arazi, ekim, hasat, gübre, sulama, hava; sürü ve dakikalık verim'),
  akaryakit('Akaryakıt istasyonu', 'Tank stoğu, rafineriden tanker, pompa, araç yoğunluğu ve litre fiyatı'),
  randevu('Randevu ve uzman kadrosu', 'Uzman yeteneği, randevu kapasitesi, eğitim, hizmet fiyatı ve memnuniyet'),
  eticaret('Mağaza ve online satış', 'Ürün listeleme, reklam, sipariş, kargo, pazaryeri komisyonu ve iade'),
  turizm('Tur paketleri', 'Otel anlaşması, tur paketi, sezon talebi, kontenjan ve rezervasyon'),
  proje('Proje ve abonelik', 'Proje teklifleri, ekip, proje maliyeti, teslim süresi ve düzenli abonelik geliri'),
  uyelik('Üyelik ve kayıt', 'Kontenjan, eğitmen, 30 dakikalık ücret, kayıt dönemi ve ayrılan üye');

  final String ad, aciklama;
  const Arketip(this.ad, this.aciklama);
}

/// Her mesleğin bağlı olduğu arketip. 99 meslek tam bir kez yer alır (test bunu doğrular).
const arketipMeslekleri = <Arketip, String>{
  Arketip.market: 'Bakkal,Manav,Kırtasiye,Çiçekçi,Petshop,Züccaciye,Kasap,Şarküteri,Eczane,Nalbur',
  Arketip.firin: 'Fırın,Simitçi,Pastane,Dondurmacı',
  Arketip.restoran: 'Dönerci,Kafe,Çiğ köfteci,Pideci,Kebapçı',
  Arketip.galeri: 'Oto galerici',
  Arketip.konaklama: 'Pansiyon,Kamp alanı,Düğün salonu,Sinema,Halı saha,Oyun salonu,İnternet kafe',
  Arketip.kuyumcu: 'Kuyumcu,Döviz bürosu',
  Arketip.insaat: 'Mimar,Emlakçı',
  Arketip.lojistik: 'Nakliyeci,Kurye,Taksici,Servisçi,Rent a car',
  Arketip.atolye: 'Tekstil atölyesi,Marangoz,Demirci,Camcı,Bakırcı,Halıcı,Matbaacı,Plastik atölyesi,Taş ocağı',
  Arketip.tarim: 'Çiftçi,Arıcı,Süt üreticisi,Balıkçı,Tavukçu,Besici,Seracı,Zeytinci,Çay üreticisi,Fındıkçı',
  Arketip.akaryakit: 'Akaryakıt istasyonu,Tüpçü',
  Arketip.randevu: 'Berber,Kuaför,Oto yıkama,Terzi,Kuru temizlemeci,Çilingir,Fotoğrafçı,Oto tamirci,Lastikçi,Kaportacı,'
      'Bilgisayar tamircisi,Diş kliniği,Optik,Veteriner,Diyetisyen,Laboratuvar',
  Arketip.eticaret: 'Telefoncu,Butik,Ayakkabıcı,Hediyelik eşyacı',
  Arketip.turizm: 'Seyahat acentesi,Tur rehberi,Organizasyoncu',
  Arketip.proje: 'Yazılımcı,Grafik tasarımcı,Oyun stüdyosu,Kamera kurulumcusu,Reklam ajansı,Muhasebe ofisi,Temizlik şirketi,'
      'Güneş paneli kurulumu,Boyacı,Elektrikçi,Tesisatçı,Fayans ustası',
  Arketip.uyelik: 'Özel ders,Kreş,Sürücü kursu,Dil kursu,Etüt merkezi,Spor salonu,Sigortacı',
};

final Map<String, Arketip> _arketipOnbellegi = {
  for (final e in arketipMeslekleri.entries)
    for (final m in e.value.split(',')) m: e.key,
};

/// Mesleğin arketipi; listede olmayan (ileride eklenen) meslek markete düşer.
Arketip arketipi(Meslek m) => _arketipOnbellegi[m.ad] ?? Arketip.market;
Arketip? arketipAdi(String meslek) => _arketipOnbellegi[meslek];

// --- Ortak yardımcılar ---

double _d(dynamic v, [double y = 0]) => v is num ? v.toDouble() : y;
int _i(dynamic v, [int y = 0]) => v is num ? v.toInt() : y;
double _y(double v) => (v * 100).round() / 100;
List<T> _liste<T>(dynamic j, T Function(List<dynamic>) f) {
  final l = <T>[];
  if (j is! List) return l;
  for (final x in j) {
    if (x is List) {
      try {
        l.add(f(x));
      } catch (_) {
        // Bozuk öğe atlanır.
      }
    }
  }
  return l;
}

// --- Meslek verileri ---

/// Konaklama arketipi: birimin adı, açılıştaki sayı ve bir birimin yatırım maliyeti.
const konaklamaBirimleri = <String, (String, int, double)>{
  'Pansiyon': ('oda', 8, 180000),
  'Kamp alanı': ('çadır yeri', 20, 40000),
  'Düğün salonu': ('salon', 2, 900000),
  'Sinema': ('salon', 3, 1200000),
  'Halı saha': ('saha', 2, 500000),
  'Oyun salonu': ('oyun masası', 12, 60000),
  'İnternet kafe': ('bilgisayar', 20, 45000),
};
(String, int, double) konaklamaBirimi(String meslek) => konaklamaBirimleri[meslek] ?? ('oda', 8, 180000);

/// Fırın arketipi girdileri (ana girdi kg, maya/katkı kg, su L) adları.
List<String> firinGirdileri(String meslek) => switch (meslek) {
      'Dondurmacı' => const ['Süt', 'Şeker', 'Su'],
      'Pastane' => const ['Un', 'Şeker ve maya', 'Su'],
      _ => const ['Un', 'Maya', 'Su'],
    };

/// Bir satış birimi için girdi: ana girdi kg, katkı kg, su L; kg/L fiyatları (oyun başı).
const firinRecetesi = (ana: 1.2, katki: 0.03, su: 0.8);
const firinFiyatlari = (ana: 22.0, katki: 140.0, su: 0.06, enerji: 5.0);

/// Randevu arketipinde uzmanın adı.
String uzmanAdi(String meslek) => const {
      'Berber': 'berber',
      'Kuaför': 'kuaför',
      'Diş kliniği': 'diş hekimi',
      'Veteriner': 'veteriner hekim',
      'Diyetisyen': 'diyetisyen',
      'Laboratuvar': 'laborant',
      'Optik': 'optisyen',
      'Fotoğrafçı': 'fotoğrafçı',
      'Terzi': 'terzi',
    }[meslek] ??
    'usta';

/// Galeri modelleri: ad ve sıfır liste fiyatı (oyun başı).
const aracModelleri = <(String, double)>[
  ('Şehir hatchback', 1100000),
  ('Aile sedanı', 1500000),
  ('Kompakt SUV', 2100000),
  ('Hafif ticari', 1300000),
  ('Elektrikli', 2000000),
  ('Pick-up', 1900000),
  ('Premium sedan', 3800000),
  ('Motosiklet', 250000),
];

/// Aracın piyasa değeri. Sıfır araç galeride beklerken model yılı eskir (en çok %10);
/// tescilli (ikinci el) araç ilk el değiştirmede %15 kaybeder, sonra ayda %1,2.
double aracDegeri(int model, {required bool sifir, required double yasAy, double endeks = 1}) {
  final liste = aracModelleri[model.clamp(0, aracModelleri.length - 1)].$2 * endeks;
  if (sifir) return liste * max(0.9, 1 - 0.04 * yasAy);
  return liste * max(0.22, 0.85 * pow(0.988, yasAy).toDouble());
}

/// Lojistik araç türü.
class AracTipi {
  final String ad;
  final double fiyat, litre, kmSefer, seferGun, ucret;
  const AracTipi(this.ad, this.fiyat, this.litre, this.kmSefer, this.seferGun, this.ucret);
}

const lojistikAraclari = <String, List<AracTipi>>{
  'Nakliyeci': [AracTipi('Kamyonet', 950000, 11, 60, 3, 4500), AracTipi('Kamyon', 3200000, 28, 220, 1, 22000)],
  'Kurye': [AracTipi('Motosiklet', 130000, 3, 8, 22, 180), AracTipi('Panelvan', 900000, 8, 40, 8, 900)],
  'Taksici': [AracTipi('Taksi', 1400000, 7, 12, 16, 450)],
  'Servisçi': [AracTipi('Minibüs', 2300000, 13, 30, 4, 1800), AracTipi('Midibüs', 4200000, 18, 35, 4, 3200)],
  'Rent a car': [AracTipi('Ekonomik araç', 1100000, 0, 0, 1, 2200), AracTipi('SUV', 2200000, 0, 0, 1, 4200)],
};
List<AracTipi> aracTipleri(String meslek) => lojistikAraclari[meslek] ?? lojistikAraclari['Nakliyeci']!;

/// Kiralık araçta şoför gerekmez (müşteri kendisi kullanır).
bool soforGerekir(String meslek) => meslek != 'Rent a car';

const musteriAdlari = [
  'Ege Gıda', 'Marmara Tekstil', 'Kuzey Market', 'Anka Yapı', 'Toros Kimya', 'Mavi Kargo', 'Belde Hastanesi', 'Yıldız Okulları',
  'Doğa Mobilya', 'Akdeniz Otelleri', 'Kardelen Belediyesi', 'Atlas Fabrikaları', 'Pınar Turizm', 'Delta Enerji',
];

/// Atölye ham maddesi: ekranda adı ve fabrikadaki ara mal kimliği (yoksa null).
(String, String?) atolyeHammaddesi(String meslek) => switch (meslek) {
      'Tekstil atölyesi' => ('Kumaş (pamuk)', 'pamuk'),
      'Halıcı' => ('İplik (pamuk)', 'pamuk'),
      'Marangoz' => ('Kereste', 'kereste'),
      'Demirci' || 'Bakırcı' => ('Metal sac', 'celik'),
      'Camcı' => ('Kum ve kireçtaşı', 'kum'),
      'Matbaacı' => ('Kâğıt ve ambalaj', 'ambalaj'),
      'Plastik atölyesi' => ('Plastik granül', 'plastik'),
      _ => ('Patlayıcı ve yakıt', null),
    };

/// Tarım arketipi meslek verisi.
class TarimBilgisi {
  /// tarla, sera, bahce ya da hayvan.
  final String tip;

  /// Ekim (bahçede sezon başlatma) yapılabilen mevsimler.
  final Set<int> ekim;

  /// Ekimden hasada gün (hayvanda kullanılmaz).
  final int sure;

  /// Dönüm başına hasat (satış birimi) ya da hayvan başına günlük verim.
  final double verim;

  /// Dönüm başına ekim maliyeti ya da hayvan fiyatı (oyun başı).
  final double maliyet;

  /// Hayvan başına günlük yem/yakıt (oyun başı).
  final double gunluk;

  /// Kiralık arazi (dönüm) ya da en çok hayvan (seviye başına).
  final double alan;
  final String birim;
  const TarimBilgisi(this.tip, this.ekim, this.sure, this.verim, this.maliyet, this.gunluk, this.alan, this.birim);
  bool get hayvan => tip == 'hayvan';
}

const tarimBilgileri = <String, TarimBilgisi>{
  'Çiftçi': TarimBilgisi('tarla', {1, 3}, 60, 18, 4500, 0, 40, 'dönüm'),
  'Seracı': TarimBilgisi('sera', {0, 1, 2, 3}, 45, 40, 12000, 0, 10, 'dönüm'),
  'Zeytinci': TarimBilgisi('bahce', {3}, 50, 14, 3000, 0, 30, 'dönüm'),
  'Çay üreticisi': TarimBilgisi('bahce', {1}, 40, 20, 3500, 0, 25, 'dönüm'),
  'Fındıkçı': TarimBilgisi('bahce', {2}, 40, 10, 3000, 0, 30, 'dönüm'),
  'Arıcı': TarimBilgisi('hayvan', {}, 0, 0.05, 3500, 2, 40, 'kovan'),
  'Süt üreticisi': TarimBilgisi('hayvan', {}, 0, 1.0, 90000, 180, 10, 'inek'),
  'Tavukçu': TarimBilgisi('hayvan', {}, 0, 0.8, 25000, 150, 10, 'kümes (100 tavuk)'),
  'Besici': TarimBilgisi('hayvan', {}, 0, 0.35, 70000, 160, 12, 'büyükbaş'),
  'Balıkçı': TarimBilgisi('hayvan', {}, 0, 3.0, 600000, 800, 1, 'tekne'),
};
TarimBilgisi tarimBilgisi(String meslek) => tarimBilgileri[meslek] ?? tarimBilgileri['Çiftçi']!;

/// Hava durumu: 0 normal, 1 kurak, 2 yağışlı, 3 don/fırtına.
const havaAdlari = ['Normal', 'Kurak ve sıcak', 'Yağışlı', 'Don / fırtına'];

/// Gübre: maliyet (dönüm başı, oyun başı) ve verim çarpanı.
const gubreler = [(0.0, 1.0), (1500.0, 1.15), (3000.0, 1.28)];

/// Ekili alanın bir günlük büyümesi (sağlıklı, normal havada 1/süre).
double tarimBuyumesi(TarimBilgisi b, int hava, {required bool sulama}) {
  if (b.sure <= 0) return 0;
  final c = switch (hava) {
    1 => sulama ? 1.0 : 0.7,
    2 => 1.1,
    3 => b.tip == 'sera' ? 1.0 : 0.5,
    _ => 1.0,
  };
  return c / b.sure;
}

/// Havanın bitki ya da hayvan sağlığına günlük etkisi (negatif: kayıp).
double tarimSaglikEtkisi(TarimBilgisi b, int hava, {required bool sulama}) => switch (hava) {
      1 => sulama ? 0 : -0.025,
      3 => b.tip == 'sera' ? 0 : -0.03,
      _ => 0.004,
    };

/// Akaryakıt: bir satış biriminin litresi ve bir tankerin birimi.
double litreBirim(String meslek) => meslek == 'Tüpçü' ? 30 : 80;
double tankerBirim(String meslek) => meslek == 'Tüpçü' ? 120 : 250;

/// Proje arketipi: proje adları, abonelik adı, malzeme oranı.
(List<String>, String, double) projeBilgisi(String meslek) => switch (meslek) {
      'Yazılımcı' => (const ['Kurumsal site', 'Mobil uygulama', 'Stok yazılımı', 'E-ticaret altyapısı'], 'bakım aboneliği', 0.0),
      'Grafik tasarımcı' => (const ['Kurumsal kimlik', 'Ambalaj tasarımı', 'Katalog', 'Sosyal medya paketi'], '30 dakikalık içerik paketi', 0.0),
      'Oyun stüdyosu' => (const ['Mobil oyun', 'Reklam oyunu', 'Eğitim oyunu', 'Oyun portu'], 'oyun içi gelir', 0.0),
      'Reklam ajansı' => (const ['Lansman kampanyası', 'Tanıtım filmi', 'Açık hava', 'Dijital kampanya'], '30 dakikalık ajans sözleşmesi', 0.2),
      'Muhasebe ofisi' => (const ['Şirket kuruluşu', 'Yıl sonu kapanış', 'Vergi incelemesi', 'Bordro kurulumu'], '30 dakikalık defter tutma', 0.0),
      'Temizlik şirketi' => (const ['İnşaat sonrası temizlik', 'Fabrika temizliği', 'Ofis derin temizlik', 'Cam cephe'], 'düzenli temizlik sözleşmesi', 0.1),
      'Kamera kurulumcusu' => (const ['Site güvenlik sistemi', 'Fabrika kamera ağı', 'Mağaza kurulumu', 'Plaka tanıma'], 'izleme ve bakım', 0.45),
      'Güneş paneli kurulumu' => (const ['Çatı GES', 'Tarımsal sulama GES', 'Fabrika çatısı', 'Villa sistemi'], 'bakım ve izleme', 0.55),
      'Boyacı' => (const ['Site dış cephe', 'Ofis boyası', 'Okul boyası', 'Daire tadilatı'], 'bakım sözleşmesi', 0.3),
      'Elektrikçi' => (const ['Site elektrik tesisatı', 'Pano yenileme', 'Aydınlatma projesi', 'Şarj istasyonu'], 'periyodik bakım', 0.35),
      'Tesisatçı' => (const ['Kombi ve petek', 'Site su tesisatı', 'Yangın tesisatı', 'Doğalgaz dönüşümü'], 'periyodik bakım', 0.35),
      'Fayans ustası' => (const ['Banyo yenileme', 'Mutfak tezgâhı', 'Havuz kaplama', 'Otel banyoları'], 'bakım sözleşmesi', 0.4),
      _ => (const ['Proje'], 'abonelik', 0.0),
    };

/// Üyelik arketipi: eğitmen başına kontenjan, aylık ücret (oyun başı), üyenin adı.
(int, double, String) uyelikBilgisi(String meslek) => switch (meslek) {
      'Kreş' => (12, 12000, 'çocuk'),
      'Spor salonu' => (150, 1500, 'üye'),
      'Özel ders' => (10, 4000, 'öğrenci'),
      'Sürücü kursu' => (20, 16000, 'kursiyer'),
      'Dil kursu' => (25, 4500, 'öğrenci'),
      'Etüt merkezi' => (20, 4000, 'öğrenci'),
      'Sigortacı' => (250, 900, 'poliçe'),
      _ => (20, 4000, 'üye'),
    };

/// Kayıt dönemi: ayın yeni üye isteğine etkisi.
double kayitDonemi(String meslek, int ay) {
  switch (meslek) {
    case 'Sigortacı':
      return 1;
    case 'Spor salonu':
      return const [2.0, 1.3, 1.0, 1.1, 1.6, 1.4, 0.8, 0.8, 1.2, 1.0, 0.9, 0.7][ay - 1];
    case 'Sürücü kursu':
      return const [1.0, 1.0, 1.1, 1.1, 1.2, 1.5, 1.5, 1.3, 1.0, 0.9, 0.8, 0.8][ay - 1];
    default:
      return const [1.6, 1.4, 0.8, 0.7, 0.6, 0.4, 0.4, 0.8, 3.0, 1.4, 0.9, 0.8][ay - 1];
  }
}

/// Kuyumcu: gram (ya da dolar) fiyatı oyun başında.
double kiymetliTaban(String meslek) => meslek == 'Döviz bürosu' ? 42 : 4200;
String kiymetliAdi(String meslek) => meslek == 'Döviz bürosu' ? 'dolar' : 'gram altın';

/// Alış ve satış makası (her yönde).
const kiymetliMakas = 0.015;

// --- Durum sınıfları ---

abstract class MeslekDurumu {
  Arketip get tip;

  /// Müdür varsa günlük kararları kendisi versin.
  bool oto = false;

  /// Mekaniğin günlük net etkisinin (gelir - gider) yumuşatılmış ortalaması; tahmini kâra girer.
  double gunNet = 0;

  Map<String, dynamic> _json();
  void _oku(Map j);

  /// Varsayılan durumdaysa boş harita döner (kayıtta yer kaplamaz).
  Map<String, dynamic> toJson() {
    final j = _json();
    if (oto) j['o'] = true;
    if (gunNet.abs() >= 1) j['gn'] = gunNet.round();
    return j;
  }

  static MeslekDurumu yeni(Meslek m) => switch (arketipi(m)) {
        Arketip.market => MarketDurumu(),
        Arketip.firin => FirinDurumu(),
        Arketip.restoran => RestoranDurumu(),
        Arketip.galeri => GaleriDurumu(),
        Arketip.konaklama => KonaklamaDurumu(konaklamaBirimi(m.ad).$2),
        Arketip.kuyumcu => KuyumcuDurumu(),
        Arketip.insaat => InsaatDurumu(),
        Arketip.lojistik => LojistikDurumu(),
        Arketip.atolye => AtolyeDurumu(),
        Arketip.tarim => TarimDurumu(),
        Arketip.akaryakit => AkaryakitDurumu(),
        Arketip.randevu => RandevuDurumu(),
        Arketip.eticaret => EticaretDurumu(),
        Arketip.turizm => TurizmDurumu(),
        Arketip.proje => ProjeDurumu(),
        Arketip.uyelik => UyelikDurumu(),
      };

  /// Bozuk ya da eksik kayıtta varsayılan değerler kalır.
  static MeslekDurumu fromJson(Meslek m, dynamic j) {
    final d = yeni(m);
    if (j is Map) {
      try {
        d._oku(j);
        d.oto = j['o'] == true;
        d.gunNet = _d(j['gn']);
      } catch (_) {
        return yeni(m);
      }
    }
    return d;
  }
}

class MarketDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.market;
  int rafSeviye = 0;
  double kampanya = 0;
  int kampanyaBitis = 0;
  double dunMusteri = 0, dunKacan = 0;

  bool kampanyaVar(int bugun) => kampanya > 0 && kampanyaBitis > bugun;

  @override
  Map<String, dynamic> _json() => {
        if (rafSeviye > 0) 'r': rafSeviye,
        if (kampanya > 0) 'k': [kampanya, kampanyaBitis],
        if (dunMusteri > 0) 'dm': [_y(dunMusteri), _y(dunKacan)],
      };

  @override
  void _oku(Map j) {
    rafSeviye = _i(j['r']).clamp(0, 3);
    if (j['k'] case [final a, final b]) {
      kampanya = _d(a).clamp(0.0, 0.3);
      kampanyaBitis = _i(b);
    }
    if (j['dm'] case [final a, final b]) {
      dunMusteri = _d(a);
      dunKacan = _d(b);
    }
  }
}

class FirinDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.firin;

  /// Ana girdi (kg) ve katkı (kg) stoğu ile ortalama kg maliyetleri (KDV hariç).
  double ana = 0, anaMaliyet = 0, katki = 0, katkiMaliyet = 0;
  int firin = 1;

  /// Günlük üretim hedefi (satış birimi); 0 kendi üretimi kapalı.
  double hedef = 0;
  double dunUretim = 0, dunFire = 0;

  double get girdiDegeri => ana * anaMaliyet + katki * katkiMaliyet;

  @override
  Map<String, dynamic> _json() => {
        if (ana > 0 || katki > 0) 'g': [_y(ana), _y(anaMaliyet), _y(katki), _y(katkiMaliyet)],
        if (firin > 1) 'f': firin,
        if (hedef > 0) 'h': _y(hedef),
        if (dunUretim > 0 || dunFire > 0) 'd': [_y(dunUretim), _y(dunFire)],
      };

  @override
  void _oku(Map j) {
    if (j['g'] case [final a, final b, final c, final d]) {
      ana = max(0.0, _d(a));
      anaMaliyet = max(0.0, _d(b));
      katki = max(0.0, _d(c));
      katkiMaliyet = max(0.0, _d(d));
    }
    firin = _i(j['f'], 1).clamp(1, 4);
    hedef = max(0.0, _d(j['h']));
    if (j['d'] case [final a, final b]) {
      dunUretim = _d(a);
      dunFire = _d(b);
    }
  }
}

class RestoranDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.restoran;
  static const varsayilanMasa = 6;
  int masa = varsayilanMasa, asci = 1;
  bool bol = false;

  /// Bol porsiyon farkının hesaplandığı son SMM.
  double smmIz = 0;
  double dunKacan = 0, dunMusteri = 0;

  @override
  Map<String, dynamic> _json() => {
        if (masa != varsayilanMasa) 'm': masa,
        if (asci != 1) 'a': asci,
        if (bol) 'b': true,
        if (smmIz > 0) 'z': _y(smmIz),
        if (dunMusteri > 0) 'd': [_y(dunMusteri), _y(dunKacan)],
      };

  @override
  void _oku(Map j) {
    masa = _i(j['m'], varsayilanMasa).clamp(1, 60);
    asci = _i(j['a'], 1).clamp(1, 20);
    bol = j['b'] == true;
    smmIz = _d(j['z']);
    if (j['d'] case [final a, final b]) {
      dunMusteri = _d(a);
      dunKacan = _d(b);
    }
  }
}

class Arac {
  final int id, model;
  final bool sifir;

  /// Alışta aracın yaşı (ay), alış tutarı (TL, KDV dahil nakit) ve alış günü.
  final double yasAy, alis;
  final int gun;

  /// İlan fiyatı: piyasa değerinin kaç katı.
  double ilan;
  Arac(this.id, this.model, this.sifir, this.yasAy, this.alis, this.gun, {this.ilan = 1.05});

  double yas(int bugun) => yasAy + max(0, bugun - gun) / 30;
  String get ad => aracModelleri[model.clamp(0, aracModelleri.length - 1)].$1;

  List<num> toJson() => [id, model, sifir ? 1 : 0, _y(yasAy), alis.round(), gun, _y(ilan)];
  factory Arac.fromJson(List<dynamic> j) =>
      Arac(_i(j[0]), _i(j[1]), j[2] == 1, _d(j[3]), _d(j[4]), _i(j[5]), ilan: _d(j[6], 1.05).clamp(0.8, 1.4));
}

/// Galeriye gelen ikinci el araç teklifi (satıcı) ya da aracı isteyen alıcı.
class AracTeklifi {
  final int model;
  final double yasAy, tutar;
  final int sonGun;

  /// Alıcı teklifiyse hangi araç için (yoksa -1).
  final int arac;
  const AracTeklifi(this.model, this.yasAy, this.tutar, this.sonGun, {this.arac = -1});
  List<num> toJson() => [model, _y(yasAy), tutar.round(), sonGun, arac];
  factory AracTeklifi.fromJson(List<dynamic> j) => AracTeklifi(_i(j[0]), _d(j[1]), _d(j[2]), _i(j[3]), arac: _i(j[4], -1));
}

class GaleriDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.galeri;
  final List<Arac> araclar = [];
  final List<AracTeklifi> saticilar = [], alicilar = [];
  int sayac = 0, satilan = 0;
  double toplamKar = 0;

  @override
  Map<String, dynamic> _json() => {
        if (araclar.isNotEmpty) 'a': [for (final a in araclar) a.toJson()],
        if (saticilar.isNotEmpty) 's': [for (final a in saticilar) a.toJson()],
        if (alicilar.isNotEmpty) 'b': [for (final a in alicilar) a.toJson()],
        if (sayac > 0) 'n': [sayac, satilan, toplamKar.round()],
      };

  @override
  void _oku(Map j) {
    araclar.addAll(_liste(j['a'], Arac.fromJson));
    saticilar.addAll(_liste(j['s'], AracTeklifi.fromJson));
    alicilar.addAll(_liste(j['b'], AracTeklifi.fromJson));
    if (j['n'] case [final a, final b, final c]) {
      sayac = _i(a);
      satilan = _i(b);
      toplamKar = _d(c);
    }
    sayac = max(sayac, araclar.fold(0, (t, a) => max(t, a.id)));
  }
}

/// Grup rezervasyonu talebi: başlangıç günü, birim, gece, fiyat oranı, cevap için son gün.
class GrupTalebi {
  final int gun, adet, gece, sonGun;
  final double oran;
  const GrupTalebi(this.gun, this.adet, this.gece, this.oran, this.sonGun);
  List<num> toJson() => [gun, adet, gece, _y(oran), sonGun];
  factory GrupTalebi.fromJson(List<dynamic> j) => GrupTalebi(_i(j[0]), _i(j[1]), _i(j[2], 1), _d(j[3], 0.9), _i(j[4]));
}

class KonaklamaDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.konaklama;
  static const ufuk = 30;
  final int varsayilan;
  int birim;

  /// Önümüzdeki 30 günün grup rezervasyonları (birim) ve o günün brüt geliri; 0. gün [rezBas].
  final List<int> rez = List<int>.filled(ufuk, 0, growable: true);
  final List<double> rezGelir = List<double>.filled(ufuk, 0, growable: true);
  int rezBas = 0;
  final List<GrupTalebi> talepler = [];
  double dunDoluluk = 0;
  int grupSayisi = 0;
  KonaklamaDurumu(this.varsayilan) : birim = varsayilan;

  /// Mutlak bir gündeki rezervasyon (ufuk dışındaysa 0).
  int rezervasyon(int gun) {
    final i = gun - rezBas;
    return i < 0 || i >= ufuk ? 0 : rez[i];
  }

  /// Takvimi bugüne kaydırır.
  void kaydir(int bugun) {
    if (bugun - rezBas >= ufuk) {
      rez.fillRange(0, ufuk, 0);
      rezGelir.fillRange(0, ufuk, 0);
      rezBas = bugun;
      return;
    }
    while (rezBas < bugun) {
      rez
        ..removeAt(0)
        ..add(0);
      rezGelir
        ..removeAt(0)
        ..add(0);
      rezBas++;
    }
  }

  /// Talep kapasiteyi aşmadan sığıyor mu (her gece için).
  bool sigar(GrupTalebi t) {
    if (t.adet <= 0 || t.gece <= 0) return false;
    for (var g = t.gun; g < t.gun + t.gece; g++) {
      final i = g - rezBas;
      if (i < 0 || i >= ufuk) return false;
      if (rez[i] + t.adet > birim) return false;
    }
    return true;
  }

  @override
  Map<String, dynamic> _json() {
    final dolu = rez.any((x) => x > 0);
    return {
      if (birim != varsayilan) 'b': birim,
      if (dolu) 'r': [rezBas, ...rez],
      if (dolu) 'rg': [for (final x in rezGelir) x.round()],
      if (talepler.isNotEmpty) 't': [for (final t in talepler) t.toJson()],
      if (dunDoluluk > 0 || grupSayisi > 0) 'd': [_y(dunDoluluk), grupSayisi],
    };
  }

  @override
  void _oku(Map j) {
    birim = _i(j['b'], varsayilan).clamp(1, 1000);
    final r = j['r'];
    if (r is List && r.length == ufuk + 1) {
      rezBas = _i(r[0]);
      for (var i = 0; i < ufuk; i++) {
        rez[i] = _i(r[i + 1]).clamp(0, birim);
      }
      final g = j['rg'];
      if (g is List && g.length == ufuk) {
        for (var i = 0; i < ufuk; i++) {
          rezGelir[i] = max(0.0, _d(g[i]));
        }
      }
    }
    talepler.addAll(_liste(j['t'], GrupTalebi.fromJson));
    if (j['d'] case [final a, final b]) {
      dunDoluluk = _d(a);
      grupSayisi = _i(b);
    }
  }
}

class KuyumcuDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.kuyumcu;

  /// Has altın (gram) ya da döviz (dolar) stoğu ve ortalama maliyeti (TL).
  double has = 0, hasMaliyet = 0;
  int cesit = 0;

  /// Müşterinin bozdurduğu altını (dövizi) her gün satın al.
  bool bozdurma = false;
  double dunBozdurma = 0;

  @override
  Map<String, dynamic> _json() => {
        if (has > 0) 'h': [_y(has), _y(hasMaliyet)],
        if (cesit > 0) 'c': cesit,
        if (bozdurma) 'b': true,
        if (dunBozdurma > 0) 'd': _y(dunBozdurma),
      };

  @override
  void _oku(Map j) {
    if (j['h'] case [final a, final b]) {
      has = max(0.0, _d(a));
      hasMaliyet = max(0.0, _d(b));
    }
    cesit = _i(j['c']).clamp(0, 3);
    bozdurma = j['b'] == true;
    dunBozdurma = _d(j['d']);
  }
}

class Arsa {
  final int id, plaka;
  final double m2, maliyet;
  const Arsa(this.id, this.plaka, this.m2, this.maliyet);
  List<num> toJson() => [id, plaka, m2.round(), maliyet.round()];
  factory Arsa.fromJson(List<dynamic> j) => Arsa(_i(j[0]), _i(j[1], 34).clamp(1, 81), _d(j[2]), _d(j[3]));
}

class InsaatProjesi {
  final int id, plaka, daire, sure;

  /// Arsa bedeli, planlanan inşaat maliyeti, şimdiye kadar harcanan.
  final double arsaMaliyeti, butce;
  double harcanan;
  int ilerleme, satilan, kiralik, bitisGunu;
  InsaatProjesi(this.id, this.plaka, this.daire, this.sure, this.arsaMaliyeti, this.butce,
      {this.harcanan = 0, this.ilerleme = 0, this.satilan = 0, this.kiralik = 0, this.bitisGunu = -1});

  bool get bitti => ilerleme >= sure;
  int get satilik => bitti ? max(0, daire - satilan - kiralik) : 0;
  double get birimMaliyet => daire <= 0 ? 0 : (arsaMaliyeti + harcanan) / daire;

  /// Henüz satılmamış dairelerin defter değeri (arsa + harcanan inşaat).
  double get defterDegeri => daire <= 0 ? 0 : (arsaMaliyeti + harcanan) * (daire - satilan) / daire;

  List<num> toJson() => [id, plaka, daire, sure, arsaMaliyeti.round(), butce.round(), harcanan.round(), ilerleme, satilan, kiralik, bitisGunu];
  factory InsaatProjesi.fromJson(List<dynamic> j) => InsaatProjesi(
      _i(j[0]), _i(j[1], 34).clamp(1, 81), _i(j[2]), max(1, _i(j[3], 1)), _d(j[4]), _d(j[5]),
      harcanan: _d(j[6]), ilerleme: _i(j[7]), satilan: _i(j[8]), kiralik: _i(j[9]), bitisGunu: _i(j[10], -1));
}

class InsaatDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.insaat;
  final List<Arsa> arsalar = [], arsaTeklifleri = [];
  final List<InsaatProjesi> projeler = [];
  int sayac = 0, teklifGunu = -99;

  /// Daire ilan fiyatı: piyasanın kaç katı.
  double fiyat = 1;

  @override
  Map<String, dynamic> _json() => {
        if (arsalar.isNotEmpty) 'a': [for (final a in arsalar) a.toJson()],
        if (arsaTeklifleri.isNotEmpty) 't': [for (final a in arsaTeklifleri) a.toJson()],
        if (projeler.isNotEmpty) 'p': [for (final p in projeler) p.toJson()],
        if (sayac > 0) 'n': [sayac, teklifGunu],
        if (fiyat != 1) 'f': _y(fiyat),
      };

  @override
  void _oku(Map j) {
    arsalar.addAll(_liste(j['a'], Arsa.fromJson));
    arsaTeklifleri.addAll(_liste(j['t'], Arsa.fromJson));
    projeler.addAll(_liste(j['p'], InsaatProjesi.fromJson));
    if (j['n'] case [final a, final b]) {
      sayac = _i(a);
      teklifGunu = _i(b, -99);
    }
    fiyat = _d(j['f'], 1).clamp(0.8, 1.3);
  }
}

class FiloArac {
  final int id, tip, gun;
  final double alis;
  double bakim;
  bool arizali;
  FiloArac(this.id, this.tip, this.alis, this.gun, {this.bakim = 1, this.arizali = false});

  /// Ayda ~%1,2 değer kaybı, en az %30.
  double deger(int bugun) => alis * max(0.3, 1 - 0.0004 * max(0, bugun - gun));
  List<num> toJson() => [id, tip, alis.round(), gun, _y(bakim), arizali ? 1 : 0];
  factory FiloArac.fromJson(List<dynamic> j) =>
      FiloArac(_i(j[0]), _i(j[1]), _d(j[2]), _i(j[3]), bakim: _d(j[4], 1).clamp(0.0, 1.0), arizali: j[5] == 1);
}

/// Taşıma sözleşmesi: günlük sefer, sefer başı ücret (KDV hariç), bitiş günü, gecikmeli gün.
class Sozlesme {
  final int id, musteri, bitis;
  final double sefer, ucret;
  int gecikme;
  Sozlesme(this.id, this.musteri, this.sefer, this.ucret, this.bitis, {this.gecikme = 0});
  String get musteriAdi => musteriAdlari[musteri % musteriAdlari.length];
  List<num> toJson() => [id, musteri, _y(sefer), ucret.round(), bitis, gecikme];
  factory Sozlesme.fromJson(List<dynamic> j) => Sozlesme(_i(j[0]), _i(j[1]), _d(j[2]), _d(j[3]), _i(j[4]), gecikme: _i(j[5]));
}

class LojistikDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.lojistik;
  final List<FiloArac> araclar = [];
  final List<Sozlesme> sozlesmeler = [], teklifler = [];
  int sofor = 0, sayac = 0;
  double dunSefer = 0, dunIstenen = 0, dunYakit = 0;

  /// Bugüne kadar istenen ve yapılan sefer (zamanında teslim oranı).
  double toplamIstenen = 0, toplamYapilan = 0;
  double get zamanindaOrani => toplamIstenen <= 0 ? 1 : (toplamYapilan / toplamIstenen).clamp(0.0, 1.0);

  @override
  Map<String, dynamic> _json() => {
        if (araclar.isNotEmpty) 'a': [for (final a in araclar) a.toJson()],
        if (sozlesmeler.isNotEmpty) 's': [for (final a in sozlesmeler) a.toJson()],
        if (teklifler.isNotEmpty) 't': [for (final a in teklifler) a.toJson()],
        if (sofor > 0) 'f': sofor,
        if (sayac > 0) 'n': sayac,
        if (toplamIstenen > 0) 'd': [_y(dunSefer), _y(dunIstenen), _y(dunYakit), _y(toplamIstenen), _y(toplamYapilan)],
      };

  @override
  void _oku(Map j) {
    araclar.addAll(_liste(j['a'], FiloArac.fromJson));
    sozlesmeler.addAll(_liste(j['s'], Sozlesme.fromJson));
    teklifler.addAll(_liste(j['t'], Sozlesme.fromJson));
    sofor = max(0, _i(j['f']));
    sayac = _i(j['n']);
    if (j['d'] case [final a, final b, final c, final d, final e]) {
      dunSefer = _d(a);
      dunIstenen = _d(b);
      dunYakit = _d(c);
      toplamIstenen = _d(d);
      toplamYapilan = _d(e);
    }
    sayac = max(sayac, [...araclar.map((a) => a.id), ...sozlesmeler.map((a) => a.id), ...teklifler.map((a) => a.id), 0].reduce(max));
  }
}

/// Üretim siparişi: miktar (satış birimi), üretilen, birim fiyat (TL; ihracatta dolar), termin, yarı mamul maliyeti.
class UretimSiparisi {
  final int id, musteri, termin;
  final double miktar, fiyat;
  final bool ihracat;
  double uretilen, yariMamul;
  UretimSiparisi(this.id, this.musteri, this.miktar, this.fiyat, this.termin, this.ihracat, {this.uretilen = 0, this.yariMamul = 0});
  String get musteriAdi => ihracat ? const ['Berlin GmbH', 'Lyon SARL', 'Rotterdam BV', 'Dubai LLC', 'Milano SpA'][musteri % 5] : musteriAdlari[musteri % musteriAdlari.length];
  double get kalan => max(0.0, miktar - uretilen);
  List<num> toJson() => [id, musteri, _y(miktar), _y(fiyat), termin, ihracat ? 1 : 0, _y(uretilen), _y(yariMamul)];
  factory UretimSiparisi.fromJson(List<dynamic> j) =>
      UretimSiparisi(_i(j[0]), _i(j[1]), _d(j[2]), _d(j[3]), _i(j[4]), j[5] == 1, uretilen: _d(j[6]), yariMamul: _d(j[7]));
}

class AtolyeDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.atolye;
  int makine = 1, isci = 0, sayac = 0;
  double hammadde = 0, hmMaliyet = 0, dunUretim = 0;
  final List<UretimSiparisi> siparisler = [], teklifler = [];

  @override
  Map<String, dynamic> _json() => {
        if (makine != 1) 'm': makine,
        if (isci > 0) 'i': isci,
        if (hammadde > 0) 'h': [_y(hammadde), _y(hmMaliyet)],
        if (siparisler.isNotEmpty) 's': [for (final x in siparisler) x.toJson()],
        if (teklifler.isNotEmpty) 't': [for (final x in teklifler) x.toJson()],
        if (sayac > 0) 'n': sayac,
        if (dunUretim > 0) 'd': _y(dunUretim),
      };

  @override
  void _oku(Map j) {
    makine = _i(j['m'], 1).clamp(1, 30);
    isci = _i(j['i']).clamp(0, 200);
    if (j['h'] case [final a, final b]) {
      hammadde = max(0.0, _d(a));
      hmMaliyet = max(0.0, _d(b));
    }
    siparisler.addAll(_liste(j['s'], UretimSiparisi.fromJson));
    teklifler.addAll(_liste(j['t'], UretimSiparisi.fromJson));
    sayac = _i(j['n']);
    dunUretim = _d(j['d']);
  }
}

class TarimDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.tarim;

  /// Satın alınan arazi (dönüm) ve değeri; kiralık arazi meslek verisinden gelir.
  double arazi = 0, araziDegeri = 0;

  /// Ekili alan (dönüm) ya da hayvan sayısı ve hayvanların alış değeri.
  double ekili = 0, hayvanDegeri = 0;
  int urun = 0, ekimGunu = -1, gubre = 0, hava = 0;
  double buyume = 0, saglik = 1;

  /// Ekime harcanan ve hasatla stoğa geçecek maliyet (yarı mamul).
  double maliyet = 0;
  bool sulama = false;
  double dunUretim = 0;

  bool get ekiliMi => ekili > 0;

  @override
  Map<String, dynamic> _json() => {
        if (arazi > 0) 'a': [_y(arazi), araziDegeri.round()],
        if (ekili > 0) 'e': [_y(ekili), urun, ekimGunu, gubre, _y(buyume), _y(saglik), maliyet.round(), hayvanDegeri.round()],
        if (sulama) 's': true,
        if (hava != 0) 'h': hava,
        if (dunUretim > 0) 'd': _y(dunUretim),
      };

  @override
  void _oku(Map j) {
    if (j['a'] case [final a, final b]) {
      arazi = max(0.0, _d(a));
      araziDegeri = max(0.0, _d(b));
    }
    if (j['e'] case [final a, final b, final c, final d, final e, final f, final g, final h]) {
      ekili = max(0.0, _d(a));
      urun = _i(b).clamp(0, 5);
      ekimGunu = _i(c, -1);
      gubre = _i(d).clamp(0, 2);
      buyume = _d(e).clamp(0.0, 1.0);
      saglik = _d(f, 1).clamp(0.0, 1.0);
      maliyet = max(0.0, _d(g));
      hayvanDegeri = max(0.0, _d(h));
    }
    sulama = j['s'] == true;
    hava = _i(j['h']).clamp(0, 3);
    dunUretim = _d(j['d']);
  }
}

class AkaryakitDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.akaryakit;
  int tank = 0, pompa = 2;
  double yogunluk = 1, dunArac = 0;

  @override
  Map<String, dynamic> _json() => {
        if (tank > 0) 't': tank,
        if (pompa != 2) 'p': pompa,
        if (yogunluk != 1) 'y': _y(yogunluk),
        if (dunArac > 0) 'd': dunArac.round(),
      };

  @override
  void _oku(Map j) {
    tank = _i(j['t']).clamp(0, 3);
    pompa = _i(j['p'], 2).clamp(1, 30);
    yogunluk = _d(j['y'], 1).clamp(0.5, 1.6);
    dunArac = _d(j['d']);
  }
}

class RandevuDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.randevu;

  /// Uzmanların yeteneği (1-5); ilki dükkân sahibi, maaş almaz.
  final List<double> uzmanlar = [3];
  final List<double> adaylar = [];
  int adayGunu = -99;
  bool sistem = false;
  double dunRandevu = 0, dunKacan = 0;

  double get ortYetenek => uzmanlar.isEmpty ? 3 : uzmanlar.reduce((a, b) => a + b) / uzmanlar.length;

  @override
  Map<String, dynamic> _json() => {
        if (uzmanlar.length != 1 || uzmanlar.first != 3) 'u': [for (final u in uzmanlar) _y(u)],
        if (adaylar.isNotEmpty) 'c': [adayGunu, for (final u in adaylar) _y(u)],
        if (sistem) 's': true,
        if (dunRandevu > 0) 'd': [_y(dunRandevu), _y(dunKacan)],
      };

  @override
  void _oku(Map j) {
    final u = j['u'];
    if (u is List && u.isNotEmpty) {
      uzmanlar
        ..clear()
        ..addAll([for (final x in u) _d(x, 3).clamp(1.0, 5.0)]);
    }
    final c = j['c'];
    if (c is List && c.isNotEmpty) {
      adayGunu = _i(c.first, -99);
      adaylar.addAll([for (final x in c.skip(1)) _d(x, 3).clamp(1.0, 5.0)]);
    }
    sistem = j['s'] == true;
    if (j['d'] case [final a, final b]) {
      dunRandevu = _d(a);
      dunKacan = _d(b);
    }
  }
}

class EticaretDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.eticaret;
  bool acik = false, hizliKargo = false;

  /// Online listelenen ürünler (raftaki sıra numaraları).
  final Set<int> liste = {};

  /// Reklam seviyesi 0-3.
  int reklam = 0;
  double dunSiparis = 0, dunIade = 0, dunCiro = 0;

  @override
  Map<String, dynamic> _json() => {
        if (acik) 'a': true,
        if (hizliKargo) 'h': true,
        if (liste.isNotEmpty) 'l': (liste.toList()..sort()),
        if (reklam > 0) 'r': reklam,
        if (dunSiparis > 0) 'd': [_y(dunSiparis), _y(dunIade), dunCiro.round()],
      };

  @override
  void _oku(Map j) {
    acik = j['a'] == true;
    hizliKargo = j['h'] == true;
    final l = j['l'];
    if (l is List) liste.addAll([for (final x in l) _i(x).clamp(0, 5)]);
    reklam = _i(j['r']).clamp(0, 3);
    if (j['d'] case [final a, final b, final c]) {
      dunSiparis = _d(a);
      dunIade = _d(b);
      dunCiro = _d(c);
    }
  }
}

/// Otel anlaşması: il, günlük kontenjan (kişi), gece fiyatı (KDV hariç), bitiş, garantili mi.
class OtelAnlasmasi {
  final int id, plaka, kontenjan, bitis;
  final double gece;
  final bool garantili;
  const OtelAnlasmasi(this.id, this.plaka, this.kontenjan, this.gece, this.bitis, this.garantili);
  List<num> toJson() => [id, plaka, kontenjan, gece.round(), bitis, garantili ? 1 : 0];
  factory OtelAnlasmasi.fromJson(List<dynamic> j) =>
      OtelAnlasmasi(_i(j[0]), _i(j[1], 7).clamp(1, 81), _i(j[2]), _d(j[3]), _i(j[4]), j[5] == 1);
}

/// Tur paketi: kişi başı satış fiyatı (KDV dahil) ve maliyeti (KDV hariç); garantili odalar peşin ödenir.
class TurPaketi {
  final int id, anlasma, plaka, gece, kalkis, kontenjan;
  final double fiyat, maliyet, onOdeme;
  double satilan;
  TurPaketi(this.id, this.anlasma, this.plaka, this.gece, this.kalkis, this.kontenjan, this.fiyat, this.maliyet, this.onOdeme, {this.satilan = 0});
  int get satilanKisi => satilan.floor();
  List<num> toJson() => [id, anlasma, plaka, gece, kalkis, kontenjan, fiyat.round(), maliyet.round(), onOdeme.round(), _y(satilan)];
  factory TurPaketi.fromJson(List<dynamic> j) => TurPaketi(
      _i(j[0]), _i(j[1]), _i(j[2], 7).clamp(1, 81), max(1, _i(j[3], 1)), _i(j[4]), max(1, _i(j[5], 1)), _d(j[6]), _d(j[7]), _d(j[8]),
      satilan: _d(j[9]));
}

class TurizmDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.turizm;
  final List<OtelAnlasmasi> anlasmalar = [];
  final List<TurPaketi> paketler = [];
  int sayac = 0, toplamYolcu = 0;

  @override
  Map<String, dynamic> _json() => {
        if (anlasmalar.isNotEmpty) 'a': [for (final a in anlasmalar) a.toJson()],
        if (paketler.isNotEmpty) 'p': [for (final p in paketler) p.toJson()],
        if (sayac > 0) 'n': [sayac, toplamYolcu],
      };

  @override
  void _oku(Map j) {
    anlasmalar.addAll(_liste(j['a'], OtelAnlasmasi.fromJson));
    paketler.addAll(_liste(j['p'], TurPaketi.fromJson));
    if (j['n'] case [final a, final b]) {
      sayac = _i(a);
      toplamYolcu = _i(b);
    }
  }
}

/// Proje: iş (puan), yapılan, bedel (KDV hariç), termin, peşin ödenen malzeme (yarı mamul).
class Proje {
  final int id, ad, termin;
  final double is_, bedel;
  double yapilan, malzeme;
  Proje(this.id, this.ad, this.is_, this.bedel, this.termin, {this.yapilan = 0, this.malzeme = 0});
  double get kalan => max(0.0, is_ - yapilan);
  List<num> toJson() => [id, ad, _y(is_), bedel.round(), termin, _y(yapilan), malzeme.round()];
  factory Proje.fromJson(List<dynamic> j) =>
      Proje(_i(j[0]), _i(j[1]), max(1.0, _d(j[2], 1)), _d(j[3]), _i(j[4]), yapilan: _d(j[5]), malzeme: _d(j[6]));
}

class ProjeDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.proje;

  /// Sahibin dışındaki çalışan sayısı ve ekibin ortalama yeteneği (1-5).
  int calisan = 0, sayac = 0, teklifGunu = -99, tamamlanan = 0;
  double yetenek = 3;
  final List<Proje> projeler = [], teklifler = [];
  int aboneler = 0;

  /// Abonelerin toplam aylık ücreti (KDV hariç).
  double aylikAbonelik = 0;

  @override
  Map<String, dynamic> _json() => {
        if (calisan > 0) 'c': calisan,
        if (yetenek != 3) 'y': _y(yetenek),
        if (projeler.isNotEmpty) 'p': [for (final p in projeler) p.toJson()],
        if (teklifler.isNotEmpty) 't': [for (final p in teklifler) p.toJson()],
        if (sayac > 0) 'n': [sayac, teklifGunu, tamamlanan],
        if (aboneler > 0) 'a': [aboneler, aylikAbonelik.round()],
      };

  @override
  void _oku(Map j) {
    calisan = _i(j['c']).clamp(0, 200);
    yetenek = _d(j['y'], 3).clamp(1.0, 5.0);
    projeler.addAll(_liste(j['p'], Proje.fromJson));
    teklifler.addAll(_liste(j['t'], Proje.fromJson));
    if (j['n'] case [final a, final b, final c]) {
      sayac = _i(a);
      teklifGunu = _i(b, -99);
      tamamlanan = _i(c);
    }
    if (j['a'] case [final a, final b]) {
      aboneler = max(0, _i(a));
      aylikAbonelik = max(0.0, _d(b));
    }
  }
}

class UyelikDurumu extends MeslekDurumu {
  @override
  Arketip get tip => Arketip.uyelik;
  double uye = 0;
  int egitmen = 1;

  /// Aylık ücret: oyun başı ücretin (endeksle) kaç katı.
  double aidat = 1;
  double dunKayit = 0, dunAyrilan = 0;

  @override
  Map<String, dynamic> _json() => {
        if (uye > 0) 'u': _y(uye),
        if (egitmen != 1) 'e': egitmen,
        if (aidat != 1) 'a': _y(aidat),
        if (dunKayit > 0 || dunAyrilan > 0) 'd': [_y(dunKayit), _y(dunAyrilan)],
      };

  @override
  void _oku(Map j) {
    uye = max(0.0, _d(j['u']));
    egitmen = _i(j['e'], 1).clamp(1, 100);
    aidat = _d(j['a'], 1).clamp(0.6, 1.8);
    if (j['d'] case [final a, final b]) {
      dunKayit = _d(a);
      dunAyrilan = _d(b);
    }
  }
}
