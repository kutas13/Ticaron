// Oyunun sabit verileri: iller, sektörler, meslekler, çalışanlar, aşamalar.
import 'dart:ui';

import 'economy.dart';
import 'provinces.dart';
import 'ulke.dart';

class Il {
  final int plaka;
  final String ad;
  final double enlem, boylam;
  const Il(this.plaka, this.ad, this.enlem, this.boylam);

  /// Bu ilin ekonomi tablosu satırı (lib/provinces.dart).
  IlVerisi get veri => plaka > 100 ? almanyaVerileri[plaka - 101] : ilVerileri[plaka - 1];

  /// Müşteri çarpanı (lib/provinces.dart tablosundan).
  double get talep => veri.musteri;

  /// Kira çarpanı (tablodan).
  double get kira => veri.kira;

  /// 2: büyükşehir (4 milyon+), 1: orta (800 bin+), 0: küçük il.
  int get buyukluk => veri.nufusBin >= 4000 ? 2 : (veri.nufusBin >= 800 ? 1 : 0);

  String get bolge => plaka > 100 ? 'Almanya' : bolgeler.entries.firstWhere((e) => e.value.contains(plaka)).key;

  String get ozet => this.uzmanlik.isEmpty ? (buyukluk == 0 ? 'Ucuz kira, sakin rekabet' : 'Dengeli müşteri ve kira') : this.uzmanlik.join(' • ');
}

/// Yedi coğrafi bölge ve illeri.
const bolgeler = <String, Set<int>>{
  'Marmara': {10, 11, 16, 17, 22, 34, 39, 41, 54, 59, 77},
  'Ege': {3, 9, 20, 35, 43, 45, 48, 64},
  'Akdeniz': {1, 7, 15, 31, 32, 33, 46, 80},
  'İç Anadolu': {6, 18, 26, 38, 40, 42, 50, 51, 58, 66, 68, 70, 71},
  'Karadeniz': {5, 8, 14, 19, 28, 29, 37, 52, 53, 55, 57, 60, 61, 67, 69, 74, 78, 81},
  'Doğu Anadolu': {4, 12, 13, 23, 24, 25, 30, 36, 44, 49, 62, 65, 75, 76},
  'Güneydoğu Anadolu': {2, 21, 27, 47, 56, 63, 72, 73, 79},
};

/// Türkiye'nin 81 ili, plaka sırasıyla.
const turkiyeIlleri = <Il>[
  Il(1, 'Adana', 37.0, 35.3), Il(2, 'Adıyaman', 37.8, 38.3), Il(3, 'Afyonkarahisar', 38.8, 30.5),
  Il(4, 'Ağrı', 39.7, 43.1), Il(5, 'Amasya', 40.7, 35.8), Il(6, 'Ankara', 39.9, 32.9),
  Il(7, 'Antalya', 36.9, 30.7), Il(8, 'Artvin', 41.2, 41.8), Il(9, 'Aydın', 37.8, 27.8),
  Il(10, 'Balıkesir', 39.6, 27.9), Il(11, 'Bilecik', 40.1, 30.0), Il(12, 'Bingöl', 38.9, 40.5),
  Il(13, 'Bitlis', 38.4, 42.1), Il(14, 'Bolu', 40.7, 31.6), Il(15, 'Burdur', 37.7, 30.3),
  Il(16, 'Bursa', 40.2, 29.1), Il(17, 'Çanakkale', 40.15, 26.4), Il(18, 'Çankırı', 40.6, 33.6),
  Il(19, 'Çorum', 40.55, 34.95), Il(20, 'Denizli', 37.8, 29.1), Il(21, 'Diyarbakır', 37.9, 40.2),
  Il(22, 'Edirne', 41.7, 26.6), Il(23, 'Elazığ', 38.7, 39.2), Il(24, 'Erzincan', 39.75, 39.5),
  Il(25, 'Erzurum', 39.9, 41.3), Il(26, 'Eskişehir', 39.75, 30.5), Il(27, 'Gaziantep', 37.05, 37.4),
  Il(28, 'Giresun', 40.9, 38.4), Il(29, 'Gümüşhane', 40.45, 39.5), Il(30, 'Hakkari', 37.6, 43.75),
  Il(31, 'Hatay', 36.2, 36.15), Il(32, 'Isparta', 37.75, 30.95), Il(33, 'Mersin', 36.8, 34.6),
  Il(34, 'İstanbul', 41.05, 28.95), Il(35, 'İzmir', 38.4, 27.15), Il(36, 'Kars', 40.6, 43.1),
  Il(37, 'Kastamonu', 41.4, 33.8), Il(38, 'Kayseri', 38.7, 35.5), Il(39, 'Kırklareli', 41.75, 27.2),
  Il(40, 'Kırşehir', 39.15, 34.15), Il(41, 'Kocaeli', 40.8, 29.9), Il(42, 'Konya', 37.9, 32.5),
  Il(43, 'Kütahya', 39.4, 29.9), Il(44, 'Malatya', 38.35, 38.3), Il(45, 'Manisa', 38.6, 27.45),
  Il(46, 'Kahramanmaraş', 37.6, 36.9), Il(47, 'Mardin', 37.3, 40.75), Il(48, 'Muğla', 37.2, 28.35),
  Il(49, 'Muş', 38.75, 41.5), Il(50, 'Nevşehir', 38.6, 34.7), Il(51, 'Niğde', 37.95, 34.7),
  Il(52, 'Ordu', 40.95, 37.9), Il(53, 'Rize', 41.0, 40.5), Il(54, 'Sakarya', 40.75, 30.4),
  Il(55, 'Samsun', 41.3, 36.35), Il(56, 'Siirt', 37.9, 41.95), Il(57, 'Sinop', 41.9, 35.15),
  Il(58, 'Sivas', 39.75, 37.0), Il(59, 'Tekirdağ', 41.0, 27.5), Il(60, 'Tokat', 40.3, 36.55),
  Il(61, 'Trabzon', 40.95, 39.7), Il(62, 'Tunceli', 39.1, 39.5), Il(63, 'Şanlıurfa', 37.15, 38.8),
  Il(64, 'Uşak', 38.7, 29.4), Il(65, 'Van', 38.5, 43.4), Il(66, 'Yozgat', 39.8, 34.8),
  Il(67, 'Zonguldak', 41.45, 31.8), Il(68, 'Aksaray', 38.4, 34.0), Il(69, 'Bayburt', 40.25, 40.2),
  Il(70, 'Karaman', 37.2, 33.2), Il(71, 'Kırıkkale', 39.85, 33.5), Il(72, 'Batman', 37.9, 41.15),
  Il(73, 'Şırnak', 37.5, 42.45), Il(74, 'Bartın', 41.65, 32.35), Il(75, 'Ardahan', 41.1, 42.7),
  Il(76, 'Iğdır', 39.9, 44.0), Il(77, 'Yalova', 40.65, 29.25), Il(78, 'Karabük', 41.2, 32.6),
  Il(79, 'Kilis', 36.7, 37.1), Il(80, 'Osmaniye', 37.1, 36.25), Il(81, 'Düzce', 40.85, 31.15),
];

/// İşlenen ülkenin illeri (Türkiye: 81 il, Almanya: 27 şehir). Bkz. [ulkeBaglami].
List<Il> get iller => ulkeBaglami == 'DE' ? almanyaIlleri : turkiyeIlleri;

/// Plakadan il; 101 ve üstü Almanya şehirleri.
Il ilBul(int plaka) => plaka > 100 ? almanyaIlleri[(plaka - 101).clamp(0, almanyaIlleri.length - 1)] : turkiyeIlleri[plaka - 1];

class Sektor {
  final String ad, ikon, urun;
  final Color renk;

  /// Ürünün KDV dahil piyasa satış fiyatı (TL, oyunun başındaki fiyatlarla).
  final double fiyat;

  /// Malın ya da malzemenin satış fiyatına (KDV hariç) oranı. Kalanı brüt kârdır.
  final double maliyet;

  /// Satışta uygulanan KDV oranı.
  final double kdv;

  /// Bir palete sığan ürün adedi; depo ve nakliye bununla hesaplanır.
  final double paletBasi;
  final String _meslekler;
  const Sektor(this.ad, this.ikon, this.renk, this.urun, this.fiyat, this.maliyet, this.kdv, this.paletBasi, this._meslekler);

  List<Meslek> get meslekler => _meslekler.split(',').map((m) {
        final p = m.split(':');
        return Meslek(p[0], p[1], this);
      }).toList();
}

class Meslek {
  final String ad, ikon;
  final Sektor sektor;
  const Meslek(this.ad, this.ikon, this.sektor);

  /// Kademe: 0 başlangıç mesleği, 4 en büyük işler.
  int get kademe {
    for (final k in const [0, 1, 2, 4]) {
      if (_kademeler[k]!.contains(ad)) return k;
    }
    return 3;
  }

  Kademe get kademeBilgisi => kademeler[kademe];

  /// Dükkanın hangi bina görseliyle çizileceği.
  Yapi get yapi {
    for (final e in _yapilar.entries) {
      if (e.value.split(',').contains(ad)) return e.key;
    }
    return Yapi.dukkan;
  }
}

class Kademe {
  final String ad;

  /// Bu kademenin açılması için gereken şirket değeri.
  final double gerekenDeger;

  /// Kazanç ve açılış/büyütme maliyeti çarpanları.
  final double gelir, maliyet;
  const Kademe(this.ad, this.gerekenDeger, this.gelir, this.maliyet);
}

const kademeler = <Kademe>[
  Kademe('Başlangıç', 0, 1, 1),
  Kademe('Küçük esnaf', 1500000, 1.6, 1.8),
  Kademe('Usta işletme', 5000000, 2.5, 3.5),
  Kademe('Büyük işletme', 20000000, 4, 7),
  Kademe('Dev yatırım', 150000000, 7, 15),
];

const _kademeler = <int, Set<String>>{
  0: {'Bakkal', 'Manav', 'Simitçi', 'Çiğ köfteci', 'Berber', 'Terzi', 'Çiftçi', 'Boyacı', 'Kurye', 'Özel ders'},
  1: {
    'Kırtasiye', 'Çiçekçi', 'Butik', 'Ayakkabıcı', 'Petshop', 'Züccaciye', 'Fırın', 'Dönerci', 'Kafe', 'Dondurmacı',
    'Arıcı', 'Tavukçu', 'Seracı', 'Balıkçı', 'Kuaför', 'Çilingir', 'Oto yıkama', 'Kuru temizlemeci', 'Fotoğrafçı',
    'Taksici', 'Lastikçi', 'Tüpçü', 'Elektrikçi', 'Tesisatçı', 'Bilgisayar tamircisi', 'Hediyelik eşyacı', 'Tur rehberi',
  },
  2: {
    'Telefoncu', 'Pastane', 'Pideci', 'Kebapçı', 'Kasap', 'Şarküteri', 'Süt üreticisi', 'Besici', 'Zeytinci',
    'Çay üreticisi', 'Fındıkçı', 'Temizlik şirketi', 'Spor salonu', 'Marangoz', 'Demirci', 'Camcı', 'Bakırcı', 'Halıcı',
    'Oto tamirci', 'Kaportacı', 'Servisçi', 'Nalbur', 'Fayans ustası', 'Emlakçı', 'İnternet kafe', 'Grafik tasarımcı',
    'Optik', 'Diyetisyen', 'Pansiyon', 'Kamp alanı', 'Etüt merkezi', 'Dil kursu', 'Sigortacı', 'Muhasebe ofisi',
    'Oyun salonu', 'Halı saha', 'Kamera kurulumcusu',
  },
  4: {'Akaryakıt istasyonu', 'Taş ocağı', 'Oto galerici', 'Oyun stüdyosu', 'Düğün salonu', 'Laboratuvar', 'Sinema', 'Mimar'},
};

enum Yapi { dukkan, lokanta, firin, ciftlik, salon, garaj, atolye, ofis, klinik, otel, okul, istasyon, eglence }

const _yapilar = <Yapi, String>{
  Yapi.lokanta: 'Dönerci,Kafe,Pastane,Çiğ köfteci,Pideci,Kebapçı,Dondurmacı',
  Yapi.firin: 'Fırın,Simitçi',
  Yapi.ciftlik: 'Çiftçi,Arıcı,Süt üreticisi,Balıkçı,Tavukçu,Besici,Seracı,Zeytinci,Çay üreticisi,Fındıkçı',
  Yapi.salon: 'Berber,Kuaför,Terzi,Kuru temizlemeci,Fotoğrafçı,Spor salonu,Düğün salonu',
  Yapi.garaj: 'Oto tamirci,Oto yıkama,Taksici,Kurye,Nakliyeci,Lastikçi,Kaportacı,Servisçi,Oto galerici,Rent a car',
  Yapi.atolye: 'Marangoz,Demirci,Tekstil atölyesi,Camcı,Bakırcı,Halıcı,Matbaacı,Plastik atölyesi,Boyacı,Tesisatçı,Fayans ustası,Taş ocağı,Güneş paneli kurulumu',
  Yapi.ofis: 'Emlakçı,Mimar,Elektrikçi,Yazılımcı,Grafik tasarımcı,Oyun stüdyosu,Kamera kurulumcusu,Bilgisayar tamircisi,Döviz bürosu,Sigortacı,Muhasebe ofisi,Reklam ajansı,Temizlik şirketi,Seyahat acentesi',
  Yapi.klinik: 'Eczane,Diş kliniği,Optik,Veteriner,Diyetisyen,Laboratuvar',
  Yapi.otel: 'Pansiyon,Kamp alanı,Tur rehberi',
  Yapi.okul: 'Özel ders,Kreş,Sürücü kursu,Dil kursu,Etüt merkezi',
  Yapi.istasyon: 'Akaryakıt istasyonu,Tüpçü',
  Yapi.eglence: 'Oyun salonu,Halı saha,Sinema,Organizasyoncu,İnternet kafe',
};

const sektorler = <Sektor>[
  Sektor('Perakende', '🛒', Color(0xFFEF4444), 'ürün', 45, 0.76, 0.10, 500,
      'Bakkal:🏪,Manav:🥬,Kırtasiye:✏️,Telefoncu:📱,Butik:👗,Ayakkabıcı:👟,Kuyumcu:💍,Çiçekçi:💐,Petshop:🐶,Züccaciye:🍽️'),
  Sektor('Yeme içme', '🍞', Color(0xFFF97316), 'porsiyon', 180, 0.36, 0.10, 600,
      'Fırın:🥖,Dönerci:🥙,Kafe:☕,Pastane:🍰,Çiğ köfteci:🌯,Pideci:🍕,Kebapçı:🍢,Simitçi:🥨,Dondurmacı:🍦,Kasap:🥩,Şarküteri:🧀'),
  Sektor('Tarım ve hayvancılık', '🌾', Color(0xFF65A30D), 'kasa', 350, 0.55, 0.01, 40,
      'Çiftçi:🚜,Arıcı:🐝,Süt üreticisi:🥛,Balıkçı:🐟,Tavukçu:🐔,Besici:🐄,Seracı:🍅,Zeytinci:🫒,Çay üreticisi:🍵,Fındıkçı:🌰'),
  Sektor('Hizmet', '✂️', Color(0xFFEC4899), 'hizmet', 400, 0.14, 0.20, 800,
      'Berber:💈,Kuaför:💇,Oto yıkama:🚿,Terzi:🧵,Kuru temizlemeci:👔,Çilingir:🔑,Fotoğrafçı:📷,Temizlik şirketi:🧹,Düğün salonu:💒,Spor salonu:🏋️'),
  Sektor('Sanayi ve zanaat', '🔨', Color(0xFF8B7E74), 'parça', 900, 0.55, 0.20, 60,
      'Marangoz:🪚,Demirci:⚒️,Tekstil atölyesi:🧶,Camcı:🪟,Bakırcı:🫖,Halıcı:🧿,Matbaacı:🖨️,Plastik atölyesi:🧴'),
  Sektor('Otomotiv ve ulaşım', '🚗', Color(0xFF3B82F6), 'iş', 2500, 0.45, 0.20, 40,
      'Oto tamirci:🔧,Taksici:🚕,Kurye:🛵,Nakliyeci:🚚,Lastikçi:🛞,Kaportacı:🚘,Servisçi:🚐,Oto galerici:🏎️,Rent a car:🚙'),
  Sektor('İnşaat ve emlak', '🏗️', Color(0xFFD97706), 'iş', 6000, 0.50, 0.20, 15,
      'Boyacı:🎨,Elektrikçi:💡,Emlakçı:🏡,Tesisatçı:🚰,Mimar:📐,Nalbur:🔩,Fayans ustası:🧱'),
  Sektor('Teknoloji', '💻', Color(0xFF8B5CF6), 'iş', 3500, 0.22, 0.20, 200,
      'Bilgisayar tamircisi:🖥️,Yazılımcı:👨‍💻,İnternet kafe:🌐,Grafik tasarımcı:🖌️,Oyun stüdyosu:🎮,Kamera kurulumcusu:📹'),
  Sektor('Sağlık', '⚕️', Color(0xFF14B8A6), 'hasta', 900, 0.45, 0.10, 300,
      'Eczane:💊,Diş kliniği:🦷,Optik:👓,Veteriner:🐾,Diyetisyen:🥗,Laboratuvar:🔬'),
  Sektor('Turizm', '🏖️', Color(0xFF06B6D4), 'misafir', 2800, 0.30, 0.10, 300,
      'Pansiyon:🛏️,Tur rehberi:🗺️,Seyahat acentesi:✈️,Kamp alanı:⛺,Hediyelik eşyacı:🎁'),
  Sektor('Eğitim', '🎓', Color(0xFF6366F1), 'ders', 1200, 0.10, 0.10, 1000,
      'Özel ders:📚,Kreş:🧸,Sürücü kursu:🚦,Dil kursu:🗣️,Etüt merkezi:📝'),
  Sektor('Finans', '💰', Color(0xFF10B981), 'işlem', 1500, 0.10, 0.20, 2000, 'Döviz bürosu:💱,Sigortacı:🛡️,Muhasebe ofisi:🧮'),
  Sektor('Medya ve eğlence', '🎬', Color(0xFFDB2777), 'bilet', 300, 0.30, 0.20, 1000,
      'Oyun salonu:🕹️,Halı saha:⚽,Sinema:🍿,Organizasyoncu:🎉,Reklam ajansı:📣'),
  Sektor('Enerji ve maden', '⚡', Color(0xFFCA8A04), 'sevkiyat', 4000, 0.82, 0.20, 8,
      'Tüpçü:🔥,Güneş paneli kurulumu:☀️,Taş ocağı:⛏️,Akaryakıt istasyonu:⛽'),
];

final tumMeslekler = [for (final s in sektorler) ...s.meslekler];

Meslek meslekBul(String ad) => tumMeslekler.firstWhere((m) => m.ad == ad, orElse: () => tumMeslekler.first);

class Calisan {
  final String id, ad, ikon, bilgi;

  /// Aylık maaş (işverene toplam maliyet, oyunun başındaki fiyatlarla).
  final double maas;
  const Calisan(this.id, this.ad, this.ikon, this.maas, this.bilgi);
}

const calisanlar = <Calisan>[
  Calisan('kasiyer', 'Kasiyer', '🧑‍💼', 32000, 'Dükkanın hizmet kapasitesi %45 artar, müşteri daha memnun'),
  Calisan('pazarlamaci', 'Pazarlamacı', '📣', 36000, 'Müşteri sayısı %20 artar'),
  Calisan('mudur', 'Müdür', '👔', 48000, 'Stok azalınca depodan sevk ister ya da en ucuz tedarikçiden sipariş verir'),
  Calisan('muhasebeci', 'Muhasebeci', '🧮', 30000, 'Vergi yükü azalır, vergi denetiminde ceza çıkmaz'),
];

class Asama {
  final String ad, ikon;
  final int sube, il;
  final double deger;
  const Asama(this.ad, this.ikon, this.sube, this.il, this.deger);
}

const asamalar = <Asama>[
  Asama('Tek dükkan', '🏪', 1, 1, 0),
  Asama('Zincir işletme', '🏬', 3, 1, 3000000),
  Asama('Toptancı', '🚚', 10, 1, 50000000),
  Asama('Üretici', '🏭', 10, 3, 300000000),
  Asama('Holding', '🏙️', 10, 10, 2000000000),
];

/// Türkçe harflere duyarsız arama anahtarı.
String sade(String s) {
  const harita = {'İ': 'i', 'I': 'i', 'ı': 'i', 'Ç': 'c', 'ç': 'c', 'Ğ': 'g', 'ğ': 'g', 'Ö': 'o', 'ö': 'o', 'Ş': 's', 'ş': 's', 'Ü': 'u', 'ü': 'u'};
  return s.split('').map((c) => harita[c] ?? c.toLowerCase()).join();
}

/// Ekrandaki para birimi: Almanya şirketinde euro, diğer her yerde TL. Oyun içi hesaplar hep TL karşılığıdır.
String get paraSimgesi => ulkeBaglami == 'DE' ? '€' : '₺';

/// 1 € kaç TL (internetten alınan gerçek kur; yoksa yaklaşık değer).
double get avroKuru => gercekKurlar['EUR'] ?? 49.0;

/// TL karşılığını ekrandaki para birimine çevirir.
double ekranTutari(double tlTutar) => ulkeBaglami == 'DE' ? tlTutar / avroKuru : tlTutar;

/// Ekrandaki para birimindeki tutarı TL karşılığına çevirir (kullanıcının yazdığı tutarlar için).
double tlKarsiligi(double ekran) => ulkeBaglami == 'DE' ? ekran * avroKuru : ekran;

String tl(double v) {
  if (v < 0) return '-${tl(-v)}';
  final sim = paraSimgesi;
  v = ekranTutari(v);
  String ondalik(double x) => x.toStringAsFixed(x >= 100 ? 0 : (x >= 10 ? 1 : 2)).replaceAll('.', ',');
  if (v >= 1e12) return '$sim${ondalik(v / 1e12)} Tr';
  if (v >= 1e9) return '$sim${ondalik(v / 1e9)} Mr';
  if (v >= 1e6) return '$sim${ondalik(v / 1e6)} Mn';
  if (sim == '€' && v < 100) return '€${v.toStringAsFixed(2).replaceAll('.', ',')}';
  final s = v.floor().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$sim$b';
}
