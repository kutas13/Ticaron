// Banka (faiz, kredi, mevduat), borsa ve yatırım fonları.
// Faizler ve getiriler yıllık; oyunda bir yıl 12 ay, bir ay 30 gündür.
import 'dart:math';

import 'economy.dart';

class Kredi {
  double kalan;
  final double faiz; // yıllık
  int kalanAy;
  final int vade;
  double taksit;
  Kredi(this.kalan, this.faiz, this.vade, {int? kalanAy, double? taksit})
      : kalanAy = kalanAy ?? vade,
        taksit = taksit ?? taksitHesapla(kalan, faiz, vade);

  /// Eşit taksitli kredinin aylık ödemesi.
  static double taksitHesapla(double anapara, double yillikFaiz, int ay) {
    final r = yillikFaiz / 12;
    if (r <= 0) return anapara / ay;
    return anapara * r / (1 - pow(1 + r, -ay));
  }

  double get toplamGeriOdeme => taksit * kalanAy;

  List<num> toJson() => [kalan, faiz, vade, kalanAy, taksit];
  factory Kredi.fromJson(List<dynamic> j) =>
      Kredi((j[0] as num).toDouble(), (j[1] as num).toDouble(), j[2], kalanAy: j[3], taksit: (j[4] as num).toDouble());
}

/// Ay sonunda bankanın yaptıkları.
class BankaAySonu {
  double taksit = 0, faizGideri = 0, mevduatFaizi = 0, kmhFaizi = 0;
  int geciken = 0;
  String? karar;
}

class Banka {
  /// Merkez bankası politika faizi ve yıllık enflasyon.
  double politika, enflasyon;

  /// G08 haber olaylarının geçici etkisi (politika faizine ve yıllık enflasyona puan); kaydedilmez, olay bitince 0.
  double olayFaizi = 0, olayEnflasyon = 0;
  double get etkinPolitika => (politika + olayFaizi).clamp(0.03, 0.95).toDouble();
  double get etkinEnflasyon => (enflasyon + olayEnflasyon).clamp(0.0, 0.95).toDouble();

  /// Fiyat endeksi: oyunun başında 1. Kira, maaş, fiyatlar bununla çarpılır.
  double endeks;
  int krediNotu;
  double mevduat;

  /// Bu ay biriken brüt mevduat faizi; ay sonunda hesaba geçer.
  double birikenFaiz = 0;
  int kapatilanKredi;
  final List<Kredi> krediler;
  final List<double> faizGecmisi;

  Banka({
    this.politika = 0.38,
    this.enflasyon = 0.31,
    this.endeks = 1,
    this.krediNotu = 1250,
    this.mevduat = 0,
    this.kapatilanKredi = 0,
    List<Kredi>? krediler,
    List<double>? faizGecmisi,
  })  : krediler = krediler ?? [],
        faizGecmisi = faizGecmisi ?? [];

  static const mevduatStopaji = 0.15;

  double get mevduatFaizi => max(0.05, etkinPolitika - 0.04);
  double get krediFaizi => etkinPolitika + 0.07 + (1900 - krediNotu) / 15000;
  double get kmhFaizi => etkinPolitika + 0.15;
  double get toplamBorc => krediler.fold(0.0, (t, k) => t + k.kalan);
  double get aylikTaksit => krediler.fold(0.0, (t, k) => t + k.taksit);

  String get notAdi => krediNotu >= 1700
      ? 'Çok iyi'
      : krediNotu >= 1400
          ? 'İyi'
          : krediNotu >= 1100
              ? 'Orta'
              : krediNotu >= 700
                  ? 'Riskli'
                  : 'Çok riskli';

  /// Çekilebilecek en yüksek kredi.
  double krediLimiti(double sirketDegeri, double aylikKar) {
    final taban = max(0.0, sirketDegeri * 0.35 + max(0.0, aylikKar) * 6) * (krediNotu / 1900);
    return max(0.0, taban - toplamBorc).floorToDouble();
  }

  /// Hesabın eksiye düşebileceği sınır (kredili mevduat hesabı).
  double kmhLimiti(double sirketDegeri) => max(50000 * endeks, sirketDegeri * 0.05).roundToDouble();

  Kredi krediAc(double tutar, int vade) {
    final k = Kredi(tutar, krediFaizi, vade);
    krediler.add(k);
    return k;
  }

  /// Krediyi erken kapatma tutarı (kalan anapara + %2 erken ödeme ücreti).
  double kapatmaTutari(Kredi k) => (k.kalan * 1.02).roundToDouble();

  void krediKapat(Kredi k) {
    krediler.remove(k);
    kapatilanKredi++;
    krediNotu = min(1900, krediNotu + 40);
  }

  void mevduataYatir(double t) => mevduat += t;

  void mevduattanCek(double t) => mevduat -= t;

  /// Faiz her oyun günü, o günkü bakiyeye işler.
  void gunlukFaiz() => birikenFaiz += mevduat * mevduatFaizi / 360;

  /// Ay sonu. para: kasadaki para (eksi olabilir). odeyebilir: taksit ödenirse kasa sınırı aşmıyor mu.
  BankaAySonu ayKapat(double para, double kmhLimiti, Random r) {
    final s = BankaAySonu();
    s.mevduatFaizi = birikenFaiz * (1 - mevduatStopaji);
    mevduat += s.mevduatFaizi;
    birikenFaiz = 0;
    var kasa = para + 0;
    if (kasa < 0) {
      s.kmhFaizi = -kasa * kmhFaizi / 12;
      kasa -= s.kmhFaizi;
      krediNotu = max(0, krediNotu - 10);
    }
    for (final k in [...krediler]) {
      final faiz = k.kalan * k.faiz / 12;
      if (kasa - k.taksit < -kmhLimiti) {
        // Taksit ödenemedi: faiz anaparaya eklenir, gecikme faizi işler, not düşer.
        k.kalan += faiz * 1.3;
        k.taksit = Kredi.taksitHesapla(k.kalan, k.faiz, max(1, k.kalanAy));
        s.geciken++;
        krediNotu = max(0, krediNotu - 80);
        continue;
      }
      kasa -= k.taksit;
      s.taksit += k.taksit;
      s.faizGideri += faiz;
      k.kalan = max(0, k.kalan + faiz - k.taksit);
      k.kalanAy--;
      krediNotu = min(1900, krediNotu + 6);
      if (k.kalanAy <= 0 || k.kalan < 1) {
        krediler.remove(k);
        kapatilanKredi++;
        krediNotu = min(1900, krediNotu + 30);
      }
    }
    // Enflasyon ve para politikası. Enflasyon yavaşça hedefe iner; ara sıra şok gelir.
    endeks *= 1 + etkinEnflasyon / 12;
    enflasyon = (enflasyon + (0.15 - enflasyon) * 0.03 + normal(r) * 0.006).clamp(0.05, 0.9);
    final hedef = enflasyon + 0.05;
    final fark = hedef - politika;
    final adim = fark.abs() < 0.0075 ? 0.0 : (fark.abs() < 0.02 ? 0.01 : (fark.abs() < 0.05 ? 0.025 : 0.05)) * fark.sign;
    politika = (politika + adim).clamp(0.08, 0.9);
    s.karar = adim == 0
        ? 'Oyun içi Merkez Bankası politika faizini ${yuzde(politika)} seviyesinde sabit bıraktı.'
        : 'Oyun içi Merkez Bankası politika faizini ${(adim.abs() * 10000).round()} baz puan ${adim > 0 ? 'artırdı' : 'indirdi'}: ${yuzde(politika)}.';
    faizGecmisi.add(politika);
    if (faizGecmisi.length > 24) faizGecmisi.removeAt(0);
    return s;
  }

  /// Kur şoku gibi olaylarda politika faizi aniden yükselir.
  void sok(double faizArtisi, double enflasyonArtisi) {
    politika = min(0.9, politika + faizArtisi);
    enflasyon = min(0.9, enflasyon + enflasyonArtisi);
  }

  Map<String, dynamic> toJson() => {
        'p': politika,
        'e': enflasyon,
        'x': endeks,
        'n': krediNotu,
        'm': mevduat,
        'a': birikenFaiz,
        'k': [for (final k in krediler) k.toJson()],
        'kk': kapatilanKredi,
        'g': faizGecmisi,
      };

  factory Banka.fromJson(Map<String, dynamic> j) => Banka(
        politika: (j['p'] as num).toDouble(),
        enflasyon: (j['e'] as num).toDouble(),
        endeks: (j['x'] as num).toDouble(),
        krediNotu: j['n'],
        mevduat: (j['m'] as num).toDouble(),
        kapatilanKredi: j['kk'] ?? 0,
        krediler: [for (final k in j['k']) Kredi.fromJson(k)],
        faizGecmisi: [for (final f in j['g'] ?? const []) (f as num).toDouble()],
      )..birikenFaiz = (j['a'] as num).toDouble();
}

// --- Borsa ---

class Hisse {
  final String ad, ikon, sektor;

  /// Yıllık oynaklık ve piyasaya duyarlılık.
  final double oynaklik, beta;
  double fiyat;
  int adet;
  double maliyet; // ortalama alış fiyatı
  final List<double> gecmis;
  Hisse(this.ad, this.ikon, this.sektor, this.oynaklik, this.beta, this.fiyat, {this.adet = 0, this.maliyet = 0, List<double>? gecmis})
      : gecmis = gecmis ?? [fiyat];

  double get degisim => gecmis.length < 2 ? 0 : fiyat / gecmis[gecmis.length - 2] - 1;
  double get deger => adet * fiyat;
  double get karZarar => adet * (fiyat - maliyet);
}

class Fon {
  final String id, ad, ikon, aciklama;
  final double oynaklik, stopaj;
  double fiyat;
  double pay;
  double maliyet; // toplam alış tutarı
  final List<double> gecmis;
  Fon(this.id, this.ad, this.ikon, this.aciklama, this.oynaklik, this.stopaj, {this.fiyat = 1, this.pay = 0, this.maliyet = 0, List<double>? gecmis})
      : gecmis = gecmis ?? [fiyat];

  double get deger => pay * fiyat;
  double get karZarar => deger - maliyet;

  /// Son 30 günün getirisi.
  double get aylikGetiri => gecmis.length < 2 ? 0 : fiyat / gecmis[max(0, gecmis.length - 31)] - 1;
}

/// Hayali şirketler; gerçek bir şirketi temsil etmez.
List<Hisse> _ilkHisseler() => [
      Hisse('Anadolu Gıda', '🍞', 'Yeme içme', 0.35, 0.8, 84.5),
      Hisse('Boğaziçi Enerji', '⚡', 'Enerji ve maden', 0.45, 1.1, 46.2),
      Hisse('Toroslar Lojistik', '🚚', 'Otomotiv ve ulaşım', 0.5, 1.2, 128.0),
      Hisse('Ege Kıyı Turizm', '🏖️', 'Turizm', 0.55, 1.1, 37.8),
      Hisse('Karadeniz Tarım', '🌾', 'Tarım ve hayvancılık', 0.4, 0.7, 22.6),
      Hisse('Başkent Yapı', '🏗️', 'İnşaat ve emlak', 0.6, 1.3, 15.4),
      Hisse('Mavi Yazılım', '💻', 'Teknoloji', 0.65, 1.4, 312.0),
      Hisse('Çınaraltı Mağazaları', '🛒', 'Perakende', 0.38, 0.9, 241.5),
      Hisse('Şifa Sağlık Grubu', '⚕️', 'Sağlık', 0.4, 0.7, 168.0),
      Hisse('Kuzey Katılım Bankası', '🏦', 'Finans', 0.5, 1.3, 58.9),
      Hisse('Demirtepe Çelik', '🔩', 'Sanayi ve zanaat', 0.5, 1.2, 73.2),
      Hisse('Kule Medya', '🎬', 'Medya ve eğlence', 0.6, 1.0, 19.7),
    ];

List<Fon> _ilkFonlar() => [
      Fon('para', 'Para Piyasası Fonu', '💵', 'Düşük risk. Getirisi faize yakın, her gün az az artar.', 0.01, 0.175),
      Fon('altin', 'Altın Fonu', '🥇', 'Gram altına endeksli. Kur şoklarında değer kazanır.', 0.17, 0.175),
      Fon('hisse', 'Hisse Senedi Fonu', '📈', 'Borsa endeksini izler. Yüksek risk, uzun vadede yüksek getiri.', 0, 0),
      Fon('doviz', 'Döviz Fonu', '💶', 'Dolar ve euroya endeksli. Kur artışından kazanır.', 0.09, 0.175),
    ];

class Borsa {
  final List<Hisse> hisseler;
  final List<Fon> fonlar;
  double endeks;
  final List<double> endeksGecmisi;

  /// Hisse alım satımında aracı kurum komisyonu.
  static const komisyon = 0.002;

  Borsa({List<Hisse>? hisseler, List<Fon>? fonlar, this.endeks = 10000, List<double>? endeksGecmisi})
      : hisseler = hisseler ?? _ilkHisseler(),
        fonlar = fonlar ?? _ilkFonlar(),
        endeksGecmisi = endeksGecmisi ?? [10000];

  Fon fon(String id) => fonlar.firstWhere((f) => f.id == id);

  double get hisseDegeri => hisseler.fold(0.0, (t, h) => t + h.deger);
  double get fonDegeri => fonlar.fold(0.0, (t, f) => t + f.deger);
  double get toplam => hisseDegeri + fonDegeri;

  /// Bir oyun günü geçer. sektorEtkisi: olayların sektöre günlük ek etkisi.
  void gun(Random r, double politika, double enflasyon, {double piyasaSoku = 0, Map<String, double> sektorEtkisi = const {}}) {
    const dt = 1 / 360;
    final piyasa = normal(r) * 0.28 * sqrt(dt) + piyasaSoku;
    var once = 0.0, sonra = 0.0;
    for (final h in hisseler) {
      once += h.fiyat;
      final mu = enflasyon + 0.06;
      final ozel = sqrt(max(0.0, h.oynaklik * h.oynaklik - pow(h.beta * 0.28, 2))) * sqrt(dt) * normal(r);
      final getiri = mu * dt + h.beta * piyasa + ozel + (sektorEtkisi[h.sektor] ?? 0);
      h.fiyat = max(0.5, h.fiyat * exp(getiri - 0.5 * h.oynaklik * h.oynaklik * dt));
      h.fiyat = (h.fiyat * 100).roundToDouble() / 100;
      sonra += h.fiyat;
      h.gecmis.add(h.fiyat);
      if (h.gecmis.length > 90) h.gecmis.removeAt(0);
    }
    final endeksGetirisi = sonra / once - 1;
    endeks *= 1 + endeksGetirisi;
    endeksGecmisi.add(endeks);
    if (endeksGecmisi.length > 90) endeksGecmisi.removeAt(0);
    for (final f in fonlar) {
      final double g = switch (f.id) {
        // Yönetim ücreti (yıllık ~%1,5) düşülmüş getiriler.
        'para' => (politika - 0.03) * dt + normal(r) * f.oynaklik * sqrt(dt),
        'hisse' => endeksGetirisi - 0.025 * dt,
        'altin' => (enflasyon + 0.02) * dt + normal(r) * f.oynaklik * sqrt(dt),
        _ => (enflasyon - 0.06) * dt + normal(r) * f.oynaklik * sqrt(dt),
      };
      f.fiyat = max(0.01, f.fiyat * (1 + g));
      f.gecmis.add(f.fiyat);
      if (f.gecmis.length > 90) f.gecmis.removeAt(0);
    }
  }

  /// Kur şoku: döviz ve altın fırlar, borsa düşer.
  void kurSoku() {
    fon('doviz').fiyat *= 1.08;
    fon('altin').fiyat *= 1.05;
  }

  Map<String, dynamic> toJson() => {
        'e': endeks,
        'eg': endeksGecmisi,
        'h': [for (final h in hisseler) [h.fiyat, h.adet, h.maliyet, h.gecmis]],
        'f': [for (final f in fonlar) [f.fiyat, f.pay, f.maliyet, f.gecmis]],
      };

  factory Borsa.fromJson(Map<String, dynamic> j) {
    List<double> d(List<dynamic> l) => [for (final x in l) (x as num).toDouble()];
    final hisseler = _ilkHisseler();
    final fonlar = _ilkFonlar();
    final hj = j['h'] as List, fj = j['f'] as List;
    for (var i = 0; i < min(hisseler.length, hj.length); i++) {
      final x = hj[i] as List, h = hisseler[i];
      h
        ..fiyat = (x[0] as num).toDouble()
        ..adet = x[1]
        ..maliyet = (x[2] as num).toDouble()
        ..gecmis.clear()
        ..gecmis.addAll(d(x[3]));
    }
    for (var i = 0; i < min(fonlar.length, fj.length); i++) {
      final x = fj[i] as List, f = fonlar[i];
      f
        ..fiyat = (x[0] as num).toDouble()
        ..pay = (x[1] as num).toDouble()
        ..maliyet = (x[2] as num).toDouble()
        ..gecmis.clear()
        ..gecmis.addAll(d(x[3]));
    }
    return Borsa(hisseler: hisseler, fonlar: fonlar, endeks: (j['e'] as num).toDouble(), endeksGecmisi: d(j['eg']));
  }
}
