// Personel ve insan kaynakları (G05): roller, tek tek kişiler, aday havuzu, verim ve mutluluk.
// Arayüzden ve Oyun sınıfından bağımsızdır; Oyun'a bağlayan kurallar staff_ops.dart içindedir.
import 'dart:collection';
import 'dart:math';

import 'data.dart';

/// Rolün çalışabileceği yerler.
const yerSube = 1, yerFabrika = 2, yerMerkez = 4;

class Rol {
  final String id, ad, ikon, bilgi;

  /// Aylık maaş (oyunun başındaki fiyatlarla, Calisan.maas gibi).
  final double maas;

  /// Çalışabileceği yerler (bit maskesi) ve rütbe: 0 saha, 1 yönetici.
  final int yer, rutbe;

  /// Terfi için en az tecrübe (ay) ve eğitim seviyesi.
  final int minTecrube, minEgitim;

  /// Asıl yeteneği (0 hız, 1 dikkat, 2 iletişim).
  final int yetenek;
  const Rol(this.id, this.ad, this.ikon, this.maas, this.bilgi, {required this.yer, this.rutbe = 0, this.minTecrube = 0, this.minEgitim = 0, this.yetenek = 0});

  bool yerde(int y) => yer & y != 0;
}

const yetenekAdlari = ['Hız', 'Dikkat', 'İletişim'];
const egitimAdlari = ['Ortaokul', 'Lise', 'Ön lisans', 'Lisans', 'Yüksek lisans'];

const roller = <Rol>[
  Rol('kasiyer', 'Kasiyer', '🧑‍💼', 32000, 'Hizmet kapasitesi artar, müşteri daha memnun', yer: yerSube, yetenek: 0),
  Rol('satis', 'Satış danışmanı', '🛍️', 33000, 'Müşteri sayısı ve memnuniyet artar', yer: yerSube, yetenek: 2),
  Rol('depo', 'Depo görevlisi', '📦', 26000, 'Depodan dükkâna sevki kendisi yapar, depoyu doldurur', yer: yerSube | yerMerkez, yetenek: 1),
  Rol('sofor', 'Şoför', '🚚', 27000, 'Teslimat süresini kısaltır', yer: yerSube | yerMerkez, yetenek: 0),
  Rol('uretim', 'Üretim personeli', '🏭', 29000, 'Usta işçi: fabrika üretimini artırır', yer: yerFabrika, yetenek: 0),
  Rol('guvenlik', 'Güvenlik görevlisi', '💂', 25000, 'Hırsızlık ve kaybı azaltır', yer: yerSube | yerFabrika, yetenek: 1),
  Rol('muhasebeci', 'Muhasebeci', '🧮', 30000, 'Vergi yükü azalır, denetimde ceza çıkmaz', yer: yerSube | yerMerkez, yetenek: 1),
  Rol('satinalma', 'Satın alma uzmanı', '🧾', 52000, 'Sipariş ve tedarikçi seçimini yapar', yer: yerSube | yerMerkez, rutbe: 1, minTecrube: 12, minEgitim: 2, yetenek: 2),
  Rol('pazarlama', 'Pazarlama uzmanı', '📣', 36000, 'Müşteri sayısı artar, kampanya ve reklamı yönetir', yer: yerSube | yerMerkez, rutbe: 1, minTecrube: 6, minEgitim: 1, yetenek: 2),
  Rol('mudur', 'Mağaza müdürü', '👔', 48000, 'Stok azalınca depodan ister ya da en ucuz tedarikçiden alır', yer: yerSube, rutbe: 1, minTecrube: 12, minEgitim: 1, yetenek: 1),
  Rol('fmudur', 'Fabrika müdürü', '🏗️', 90000, 'Fabrikayı yönetir: üretim hızı artar, tedariki kendisi yapar', yer: yerFabrika, rutbe: 1, minTecrube: 24, minEgitim: 2, yetenek: 1),
  Rol('bolge', 'Bölge müdürü', '🧭', 160000, 'Bir bölgedeki şubeleri yönetir, 25 şubeye bakar', yer: yerMerkez, rutbe: 1, minTecrube: 36, minEgitim: 3, yetenek: 2),
  Rol('finans', 'Finans müdürü', '💼', 220000, 'Nakit, mevduat, kredi ve vade ödemelerini yönetir', yer: yerMerkez, rutbe: 1, minTecrube: 48, minEgitim: 3, yetenek: 1),
  Rol('genel', 'Genel müdür', '🎩', 450000, 'Holdingi yönetir: 200 şubeye bakar, eksik yöneticilerin işini üstlenir', yer: yerMerkez, rutbe: 1, minTecrube: 72, minEgitim: 4, yetenek: 2),
];

Rol rolBul(String id) => roller.firstWhere((r) => r.id == id, orElse: () => roller.first);
bool rolVarMi(String id) => roller.any((r) => r.id == id);

/// Eski kayıt ve kodlardaki kısa adlar.
String rolKimligi(String id) => id == 'pazarlamaci' ? 'pazarlama' : id;

/// Dükkandaki ekip mesleğine göre adlandırılır: kasiyer yerine usta, satış danışmanı yerine çırak.
const _ustaAdlari = <String, String>{
  'Berber': 'Berber ustası', 'Kuaför': 'Kuaför ustası', 'Oto yıkama': 'Yıkama ustası', 'Terzi': 'Terzi ustası',
  'Kuru temizlemeci': 'Ütü ustası', 'Temizlik şirketi': 'Ekip şefi', 'Düğün salonu': 'Salon şefi', 'Spor salonu': 'Antrenör',
  'Fırın': 'Fırın ustası', 'Dönerci': 'Döner ustası', 'Kafe': 'Barista', 'Pastane': 'Pasta ustası', 'Çiğ köfteci': 'Çiğ köfte ustası',
  'Pideci': 'Pide ustası', 'Kebapçı': 'Kebap ustası', 'Simitçi': 'Simit ustası', 'Dondurmacı': 'Dondurma ustası', 'Kasap': 'Kasap ustası',
  'Oto tamirci': 'Tamir ustası', 'Lastikçi': 'Lastik ustası', 'Kaportacı': 'Kaporta ustası', 'Taksici': 'Şoför', 'Kurye': 'Kurye',
  'Nakliyeci': 'Şoför', 'Servisçi': 'Servis şoförü', 'Boyacı': 'Boya ustası', 'Elektrikçi': 'Elektrik ustası', 'Tesisatçı': 'Tesisat ustası',
  'Fayans ustası': 'Fayans ustası', 'Tekstil atölyesi': 'Atölye ustası', 'Plastik atölyesi': 'Atölye ustası', 'Eczane': 'Eczacı kalfası',
  'Diş kliniği': 'Diş hekimi', 'Veteriner': 'Veteriner hekim', 'Diyetisyen': 'Diyetisyen', 'Optik': 'Gözlükçü',
  'Kreş': 'Öğretmen', 'Özel ders': 'Öğretmen', 'Dil kursu': 'Öğretmen', 'Etüt merkezi': 'Öğretmen', 'Sürücü kursu': 'Direksiyon hocası',
};

/// Rolün, verilen meslekteki görünen adı. Meslek yoksa (merkez, fabrika) rolün kendi adı.
String gorevAdi(String rol, [Meslek? m]) {
  if (m != null && rol == 'kasiyer') {
    final ad = _ustaAdlari[m.ad];
    if (ad != null) return ad;
    return switch (m.sektor.ad) {
      'Tarım ve hayvancılık' => 'Çiftlik ustası',
      'Sanayi ve zanaat' => '${m.ad} ustası',
      _ => 'Kasiyer',
    };
  }
  if (m != null && rol == 'satis') {
    if (m.ad == 'Spor salonu') return 'Yardımcı antrenör';
    return switch (m.sektor.ad) {
      'Perakende' => 'Tezgahtar',
      'Tarım ve hayvancılık' => 'Çiftlik işçisi',
      'Hizmet' || 'Yeme içme' || 'Sanayi ve zanaat' || 'Otomotiv ve ulaşım' || 'İnşaat ve emlak' => 'Çırak',
      _ => 'Yardımcı',
    };
  }
  return rolBul(rol).ad;
}

/// Terfi yolu: bir üst rol.
const terfiYolu = <String, String>{
  'kasiyer': 'satis',
  'satis': 'mudur',
  'sofor': 'depo',
  'depo': 'satinalma',
  'uretim': 'fmudur',
  'guvenlik': 'mudur',
  'muhasebeci': 'finans',
  'satinalma': 'mudur',
  'pazarlama': 'bolge',
  'mudur': 'bolge',
  'fmudur': 'bolge',
  'bolge': 'genel',
  'finans': 'genel',
};

/// Kapsam: '' tüm şirket, 'b:Bölge' bölge, 'm:Meslek' bir zincir.
String kapsamAdi(String k) => k.isEmpty ? 'Tüm şirket' : (k.startsWith('b:') ? '${k.substring(2)} bölgesi' : '${k.substring(2)} zinciri');

const _adlar = [
  'Ahmet', 'Mehmet', 'Mustafa', 'Ali', 'Hasan', 'Hüseyin', 'İbrahim', 'Yusuf', 'Emre', 'Burak', 'Can', 'Cem', 'Deniz', 'Kerem', 'Murat', 'Serkan', 'Onur', 'Tolga',
  'Ayşe', 'Fatma', 'Emine', 'Zeynep', 'Elif', 'Merve', 'Esra', 'Büşra', 'Seda', 'Selin', 'Derya', 'Gül', 'Hülya', 'İpek', 'Nur', 'Özge', 'Pınar', 'Sibel', 'Yasemin', 'Cansu',
];
const _soyadlar = [
  'Yılmaz', 'Kaya', 'Demir', 'Şahin', 'Çelik', 'Yıldız', 'Yıldırım', 'Öztürk', 'Aydın', 'Özdemir', 'Arslan', 'Doğan', 'Kılıç', 'Aslan', 'Çetin', 'Kara', 'Koç', 'Kurt',
  'Özkan', 'Şimşek', 'Polat', 'Erdoğan', 'Güneş', 'Aksoy', 'Acar', 'Korkmaz', 'Tekin', 'Bulut', 'Türk', 'Avcı',
];

String adUret(int tohum) {
  final r = Random(tohum & 0x7fffffff);
  return '${_adlar[r.nextInt(_adlar.length)]} ${_soyadlar[r.nextInt(_soyadlar.length)]}';
}

int tohumKar(List<int> l) {
  var h = 0x811c9dc5;
  for (final x in l) {
    h ^= x & 0xffffffff;
    h = (h * 0x01000193) & 0xffffffff;
    h ^= h >> 15;
  }
  return h & 0x3fffffff;
}

/// Maaş piyasası (başlangıç fiyatlarıyla): rolün maaşı, il maaş seviyesine göre (fabrikadaki gibi kira çarpanıyla).
double piyasaMaasi(String rol, int plaka) => rolBul(rol).maas * ilBul(plaka).veri.maas;

/// Mutluluk 0-100 → verim çarpanı: 70'te 1,0; 0'da 0,55; 100'de 1,1.
double mutlulukCarpani(double m) => m <= 70 ? 0.55 + 0.45 * (m.clamp(0, 70) / 70) : 1 + 0.1 * ((m - 70).clamp(0, 30) / 30);

class Kisi {
  final int tohum;
  String rol;

  /// Aylık maaş, oyunun başındaki fiyatlarla (ödenen = maas x enflasyon endeksi).
  double maas;

  /// Tecrübe (ay), temel verim, mutluluk (0-100), eğitim seviyesi, yetenekler (hız, dikkat, iletişim; 1-5).
  int tecrube, egitim;
  double verim, mutluluk;
  List<int> yet;

  /// Kapsam (bölge/zincir) ve rolün otomasyon ayarı (rol tablosuna bakın).
  String kapsam;
  int ayar;

  /// Prim etkisi (mutluluğa eklenir, günde %8 sönümlenir), bu ay eğitimde mi, eğitim sayısı, son zam ayı.
  double prim;
  bool egitimde;
  int egitimSayisi, sonZam, mutsuzGun;

  Kisi(this.tohum, this.rol,
      {required this.maas,
      this.tecrube = 0,
      this.egitim = 1,
      this.verim = 1.0,
      this.mutluluk = 70,
      List<int>? yet,
      this.kapsam = '',
      this.ayar = 0,
      this.prim = 0,
      this.egitimde = false,
      this.egitimSayisi = 0,
      this.sonZam = 0,
      this.mutsuzGun = 0})
      : yet = yet ?? [3, 3, 3];

  /// Eski kayıttaki sabit çalışanın kişi karşılığı: maaş ve etkiler eskisiyle aynıdır.
  factory Kisi.eski(String id, int tohum) {
    final rol = rolKimligi(id);
    return Kisi(tohum, rol, maas: rolBul(rol).maas);
  }

  String get ad => adUret(tohum);
  Rol get rolu => rolBul(rol);

  /// Eğitim, tecrübe ve yeteneğe göre beklediği maaşın piyasaya oranı (nötr kişi 1,0).
  double get kalite =>
      0.94 + 0.06 * egitim + 0.0012 * min(tecrube, 150) + 0.15 * (verim - 1) + 0.02 * ((yet[0] + yet[1] + yet[2]) / 3 - 3);

  double beklenenMaas(int plaka) => piyasaMaasi(rol, plaka) * kalite;

  /// İşin etkisi: nötr kişi (verim 1, mutluluk 70, tecrübesiz, yetenek 3) 1,0 verir.
  double get etkin {
    final y = yet[rolu.yetenek.clamp(0, 2)];
    final ort = (yet[0] + yet[1] + yet[2]) / 3;
    final beceri = 1 + 0.06 * (y - 3) + 0.02 * (ort - 3);
    return verim * mutlulukCarpani(mutluluk) * (1 + min(0.25, tecrube / 240)) * beceri * (egitimde ? 0.75 : 1.0);
  }

  List<dynamic> toJson() => [
        tohum,
        rol,
        (maas * 100).round() / 100,
        tecrube,
        (verim * 1000).round() / 1000,
        mutluluk.round(),
        egitim,
        yet[0] * 100 + yet[1] * 10 + yet[2],
        if (kapsam.isNotEmpty || ayar != 0 || prim > 0.5 || egitimde || egitimSayisi != 0 || sonZam != 0 || mutsuzGun != 0)
          [kapsam, ayar, prim.round(), egitimde ? 1 : 0, egitimSayisi, sonZam, mutsuzGun],
      ];

  /// Bozuk kayıt null döner.
  static Kisi? fromJson(dynamic j) {
    try {
      if (j is! List || j.length < 8) return null;
      final rol = rolKimligi(j[1] as String);
      if (!rolVarMi(rol)) return null;
      final y = (j[7] as num).toInt();
      final ek = j.length > 8 && j[8] is List ? j[8] as List : const [];
      return Kisi((j[0] as num).toInt(), rol,
          maas: max(0.0, (j[2] as num).toDouble()),
          tecrube: max(0, (j[3] as num).toInt()),
          verim: (j[4] as num).toDouble().clamp(0.5, 1.6),
          mutluluk: (j[5] as num).toDouble().clamp(0.0, 100.0),
          egitim: (j[6] as num).toInt().clamp(0, 4),
          yet: [(y ~/ 100).clamp(1, 5), (y ~/ 10 % 10).clamp(1, 5), (y % 10).clamp(1, 5)],
          kapsam: ek.isNotEmpty ? ek[0] as String : '',
          ayar: ek.length > 1 ? (ek[1] as num).toInt() : 0,
          prim: ek.length > 2 ? (ek[2] as num).toDouble() : 0,
          egitimde: ek.length > 3 && ek[3] == 1,
          egitimSayisi: ek.length > 4 ? (ek[4] as num).toInt() : 0,
          sonZam: ek.length > 5 ? (ek[5] as num).toInt() : 0,
          mutsuzGun: ek.length > 6 ? (ek[6] as num).toInt() : 0);
    } catch (_) {
      return null;
    }
  }
}

/// İşe alım ekranındaki aday: henüz işe alınmamış kişi (maaş talebi dahil).
Kisi adayUret(int tohum, String rol, int plaka) {
  final r = Random(tohum);
  final rl = rolBul(rol);
  final egitim = rl.rutbe == 0 ? r.nextInt(3) : (rl.minEgitim + r.nextInt(2)).clamp(0, 4);
  final tecrube = rl.rutbe == 0 ? r.nextInt(80) : rl.minTecrube + r.nextInt(60);
  final k = Kisi(tohum, rol,
      maas: 0,
      tecrube: tecrube,
      egitim: egitim,
      verim: (0.8 + r.nextDouble() * 0.45).clamp(0.5, 1.6),
      mutluluk: 70,
      yet: [1 + r.nextInt(5), 1 + r.nextInt(5), 1 + r.nextInt(5)]);
  // Talep: kaliteye göre piyasa maaşı, %-6..+8 pazarlık payı.
  k.maas = (piyasaMaasi(rol, plaka) * k.kalite * (0.94 + r.nextDouble() * 0.14) / 100).round() * 100.0;
  return k;
}

/// Aday havuzu: oyun, il, rol, ay ve yenileme sayısına bağlı tohumlu ve değişmez.
List<Kisi> adayHavuzu(int oyunTohumu, int plaka, String rol, int ay, int yenileme, {int adet = 6, Set<int>? alinanlar}) {
  final rolNo = max(0, roller.indexWhere((r) => r.id == rol));
  final l = <Kisi>[];
  for (var i = 0; i < adet + 4 && l.length < adet; i++) {
    final t = tohumKar([oyunTohumu, plaka, rolNo, ay, yenileme, i]);
    if (alinanlar != null && alinanlar.contains(t)) continue;
    l.add(adayUret(t, rol, plaka));
  }
  return l;
}

/// Bir yerdeki (şube, fabrika, merkez) kadro. Etkileri önbelleğe alınır; kadro değişince [yenile] çağrılır.
class IkEtki {
  /// Rol başına kişi sayısı ve etkin toplamı.
  final Map<String, int> sayi = {};
  final Map<String, double> etkin = {};

  /// En iyi kişinin etkini (yoksa 0).
  final Map<String, double> enIyi = {};

  /// Şube için hizmet kapasitesi ve müşteri sayısı çarpanı (eksik kadro dahil), eksik saha kişi sayısı.
  double kapasite = 1, talep = 1, memnuniyet = 0;
  int saha = 0, gereken = 0;

  int adet(String rol) => sayi[rol] ?? 0;
  bool var_(String rol) => (sayi[rol] ?? 0) > 0;
  double e(String rol) => etkin[rol] ?? 0;
  int get eksik => max(0, gereken - saha);

  /// [serbest]: eksik kadro cezası yok (ekibi oyuncu tek tek kurmaz, İK müdürü kurar).
  static IkEtki hesapla(Iterable<Kisi> kadro, {int seviye = 1, bool serbest = false}) {
    final x = IkEtki();
    final grup = <String, List<double>>{};
    for (final k in kadro) {
      grup.putIfAbsent(k.rol, () => []).add(k.etkin);
    }
    for (final g in grup.entries) {
      g.value.sort((a, b) => b.compareTo(a));
      x.sayi[g.key] = g.value.length;
      x.etkin[g.key] = g.value.fold(0.0, (t, v) => t + v);
      x.enIyi[g.key] = g.value.first;
    }
    // Kasiyer: ilki %45, sonrakiler %20'şer (en çok +%130).
    final kas = grup['kasiyer'] ?? const <double>[];
    var kap = 1.0;
    for (var i = 0; i < kas.length; i++) {
      kap += i == 0 ? 0.45 * kas[i] : 0.2 * kas[i];
    }
    x.kapasite = min(kap, 2.3);
    // Depo görevlisi raf işini hızlandırır (%5 / kişi, en çok 3).
    x.kapasite *= 1 + 0.05 * min(3, x.adet('depo'));
    // Pazarlama uzmanı: ilki +%20, sonrakiler +%5; satış danışmanı +%6 (en çok 3 kişi).
    final paz = grup['pazarlama'] ?? const <double>[];
    var t = 1.0;
    for (var i = 0; i < paz.length; i++) {
      t += i == 0 ? 0.2 * paz[i] : 0.05 * paz[i];
    }
    final sat = grup['satis'] ?? const <double>[];
    for (var i = 0; i < sat.length && i < 3; i++) {
      t += 0.06 * sat[i];
      x.memnuniyet += 0.1 * min(1.0, sat[i]);
    }
    x.talep = t;
    // Eksik kadro: seviye başına bir saha çalışanı gerekir (sahibi ilk seviyeyi tek başına çevirir).
    x.saha = ['kasiyer', 'satis', 'depo', 'guvenlik', 'sofor'].fold(0, (a, r) => a + x.adet(r));
    x.gereken = serbest ? 0 : max(0, seviye - 1);
    if (x.eksik > 0) {
      x.kapasite *= max(0.55, 1 - 0.12 * x.eksik);
      x.talep *= max(0.7, 1 - 0.06 * x.eksik);
    }
    return x;
  }
}

/// [Sube.personel] eski kodlar için: kadrodaki rollerin kümesi gibi davranır (ekleme kişi işe alır).
class PersonelKumesi extends SetBase<String> {
  final List<Kisi> Function() _liste;
  final void Function(String id) _ekle;
  final void Function() _degisti;
  PersonelKumesi(this._liste, this._ekle, this._degisti);

  @override
  bool add(String value) {
    final r = rolKimligi(value);
    if (!rolVarMi(r) || _liste().any((k) => k.rol == r)) return false;
    _ekle(r);
    return true;
  }

  @override
  bool contains(Object? element) => element is String && _liste().any((k) => k.rol == rolKimligi(element));

  @override
  Iterator<String> get iterator => {for (final k in _liste()) k.rol}.iterator;

  @override
  int get length => {for (final k in _liste()) k.rol}.length;

  @override
  String? lookup(Object? element) => contains(element) ? element as String : null;

  @override
  bool remove(Object? value) {
    if (value is! String) return false;
    final r = rolKimligi(value);
    final n = _liste().length;
    _liste().removeWhere((k) => k.rol == r);
    final degisti = _liste().length != n;
    if (degisti) _degisti();
    return degisti;
  }

  @override
  Set<String> toSet() => {for (final k in _liste()) k.rol};
}
