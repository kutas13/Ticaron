// Banka (faiz, kredi, mevduat), borsa ve yatırım fonları.
// Faizler ve getiriler yıllık; oyunda bir yıl 12 ay, bir ay 30 gündür.
import 'dart:math';

import 'economy.dart';

/// Kredi türleri (G14). Teminatlı türlerin faizi düşük, limiti teminatın değerine bağlıdır.
enum KrediTuru { isletme, yatirim, arac, fabrika, gayrimenkul, leasing }

class KrediTuruBilgi {
  final String ad, aciklama;

  /// Politika faizine göre ek (eksi: indirim).
  final double marj;
  final List<int> vadeler;

  /// Teminat değerinin ne kadarı kadar kredi verilir (0: teminatsız).
  final double ltv;

  /// Erken kapatma ücreti.
  final double erkenUcret;

  /// Açılması için en yüksek şirket değeri.
  final double acilis;
  const KrediTuruBilgi(this.ad, this.aciklama, this.marj, this.vadeler, {this.ltv = 0, this.erkenUcret = 0.02, this.acilis = 0});
}

const krediTurleri = <KrediTuru, KrediTuruBilgi>{
  KrediTuru.isletme: KrediTuruBilgi('İşletme kredisi', 'Teminatsız, kısa vadeli. Stok, maaş, dakikalık nakit için.', 0, [6, 12, 24, 36]),
  KrediTuru.yatirim: KrediTuruBilgi('Yatırım kredisi', 'Uzun vade, biraz daha ucuz. Yatırım teşviki haberinde ek indirim.', -0.01, [24, 36, 48, 60], acilis: 2e6),
  KrediTuru.arac: KrediTuruBilgi('Araç kredisi', 'Filo ve galeri araçları teminat. Teminatın %70\'i kadar.', -0.02, [12, 24, 36, 48], ltv: 0.7, acilis: 2e6),
  KrediTuru.fabrika: KrediTuruBilgi('Fabrika kredisi', 'Fabrika makine, bina ve arsası teminat. Değerin %60\'ı kadar.', -0.03, [24, 48, 72, 84], ltv: 0.6, acilis: 3e6),
  KrediTuru.gayrimenkul: KrediTuruBilgi('Gayrimenkul kredisi', 'Mülkler teminat (ipotek). Değerin %70\'i kadar, en uzun vade.', -0.04, [36, 60, 96, 120], ltv: 0.7, acilis: 3e6),
  KrediTuru.leasing: KrediTuruBilgi('Leasing', 'Dükkân, depo ve fabrika ekipmanı finansmanı. Değerin %50\'si kadar.', -0.03, [12, 24, 36, 48], ltv: 0.5, erkenUcret: 0.04, acilis: 3e6),
};

extension KrediTuruAd on KrediTuru {
  KrediTuruBilgi get bilgi => krediTurleri[this]!;
  bool get teminatli => bilgi.ltv > 0;
}

/// Oyun içi kurgusal bankalar (gerçek bir bankayı temsil etmez).
class BankaKurumu {
  final String ad, kisa, aciklama;

  /// Bankanın genel marjı (politika faizine ek) ve kredi türüne göre ek indirim/zam.
  final double marj;
  final Map<KrediTuru, double> turMarji;

  /// Kredi vermek için en düşük kredi notu ve teminatsız limitin en çok ne kadarını tek başına verir.
  final int enAzNot;
  final double limitPayi;

  /// Vadeli mevduata ek faiz.
  final double mevduatPrimi;
  const BankaKurumu(this.ad, this.kisa, this.aciklama, this.marj, this.turMarji, this.enAzNot, this.limitPayi, this.mevduatPrimi);
}

const bankaKurumlari = <BankaKurumu>[
  BankaKurumu('Ticaron Ticaret Bankası', 'TTB', 'Ana banka. Her türde standart fiyat.', 0, {}, 0, 1.0, 0),
  BankaKurumu('Anadolu Kalkınma Bankası', 'AKB', 'Yatırım ve fabrika kredisinde ucuz; işletme kredisinde pahalı.', 0.01,
      {KrediTuru.yatirim: -0.03, KrediTuru.fabrika: -0.03, KrediTuru.leasing: -0.015, KrediTuru.isletme: 0.01}, 900, 0.7, 0.002),
  BankaKurumu('Ege Katılım Bankası', 'EKB', 'Gayrimenkul ve araçta uygun kâr payı.', 0.005, {KrediTuru.gayrimenkul: -0.025, KrediTuru.arac: -0.02}, 700, 0.6, 0.004),
  BankaKurumu('Karadeniz Esnaf Bankası', 'KEB', 'Notu düşük küçük işletmelere de kredi verir; faizi yüksek.', 0.04, {}, 300, 0.5, 0.008),
  BankaKurumu('Başkent Yatırım Bankası', 'BYB', 'Yalnız notu yüksek şirketlere; en düşük faiz.', -0.015, {KrediTuru.isletme: -0.005}, 1450, 0.8, 0.006),
];

class Kredi {
  double kalan;
  final double faiz; // yıllık
  int kalanAy;
  final int vade;
  double taksit;

  /// G14: tür, banka (bankaKurumlari sırası), üst üste gecikme sayısı, yeniden yapılandırıldı mı.
  final KrediTuru tur;
  final int banka;
  int gecikme;
  bool yapilandi;

  /// Taksidi oyuncunun elle ödediği ay (-1: ödenmedi); o ayın otomatik çekimi atlanır.
  int odenenAy = -1;
  Kredi(this.kalan, this.faiz, this.vade,
      {int? kalanAy, double? taksit, this.tur = KrediTuru.isletme, this.banka = 0, this.gecikme = 0, this.yapilandi = false})
      : kalanAy = kalanAy ?? vade,
        taksit = taksit ?? taksitHesapla(kalan, faiz, vade);

  /// Eşit taksitli kredinin aylık ödemesi.
  static double taksitHesapla(double anapara, double yillikFaiz, int ay) {
    final r = yillikFaiz / 12;
    if (r <= 0) return anapara / ay;
    return anapara * r / (1 - pow(1 + r, -ay));
  }

  double get toplamGeriOdeme => taksit * kalanAy;
  BankaKurumu get kurum => bankaKurumlari[banka.clamp(0, bankaKurumlari.length - 1)];

  List<num> toJson() => [kalan, faiz, vade, kalanAy, taksit, if (tur != KrediTuru.isletme || banka != 0 || gecikme != 0 || yapilandi || odenenAy >= 0) ...[tur.index, banka, gecikme, yapilandi ? 1 : 0, odenenAy + 1]];
  factory Kredi.fromJson(List<dynamic> j) {
    int i(int n) => n < j.length && j[n] is num ? (j[n] as num).toInt() : 0;
    return Kredi((j[0] as num).toDouble(), (j[1] as num).toDouble(), j[2], kalanAy: j[3], taksit: (j[4] as num).toDouble(),
        tur: KrediTuru.values[i(5).clamp(0, KrediTuru.values.length - 1)], banka: i(6).clamp(0, bankaKurumlari.length - 1), gecikme: i(7), yapilandi: i(8) == 1)..odenenAy = i(9) - 1;
  }
}

/// Vadeli mevduat hesabı: vade sonunda anapara + net faiz kasaya döner; erken bozulursa faiz yanar.
class VadeliHesap {
  final int banka, baslangic, gun;
  final double tutar, faiz;
  VadeliHesap(this.banka, this.tutar, this.faiz, this.baslangic, this.gun);
  int get bitis => baslangic + gun;
  double get brutFaiz => tutar * faiz * gun / 360;
  double get netFaiz => brutFaiz * (1 - Banka.mevduatStopaji);
  List<num> toJson() => [banka, tutar.round(), (faiz * 10000).round() / 10000, baslangic, gun];
  static VadeliHesap? dene(dynamic j) {
    if (j is! List || j.length < 5) return null;
    return VadeliHesap((j[0] as num).toInt().clamp(0, bankaKurumlari.length - 1), (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num).toInt(), (j[4] as num).toInt());
  }
}

/// Oyun içi devlet tahvili / hazine bonosu (kurgusal). Kupon alış günündeki faize sabitlenir;
/// faizler sonradan yükselirse piyasa değeri düşer, inerse artar.
class Tahvil {
  final double nominal, kupon, maliyet;
  final int alis, gun;
  Tahvil(this.nominal, this.kupon, this.maliyet, this.alis, this.gun);
  int get bitis => alis + gun;
  double get odeme => nominal * (1 + kupon * gun / 360);

  /// Bugünkü piyasa değeri: vadedeki ödemenin güncel faizle iskontosu.
  double deger(int bugun, double faiz) {
    final kalan = max(0, bitis - bugun) / 360;
    return odeme / (1 + max(0.0, faiz) * kalan);
  }

  List<num> toJson() => [nominal.round(), (kupon * 10000).round() / 10000, maliyet.round(), alis, gun];
  static Tahvil? dene(dynamic j) {
    if (j is! List || j.length < 5) return null;
    return Tahvil((j[0] as num).toDouble(), (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num).toInt(), (j[4] as num).toInt());
  }
}

/// Tahvil vadeleri (gün) ve politika faizine göre kupon farkı.
const tahvilVadeleri = <int, double>{90: -0.03, 180: -0.02, 360: -0.01, 720: 0.0};
const tahvilStopaji = 0.10;

/// Vadeli mevduat vadeleri (gün) ve ek faiz.
const vadeliVadeler = <int, double>{30: 0.005, 90: 0.015, 180: 0.025, 360: 0.035};

/// Döviz ve altın alış-satış makası.
const dovizMakasi = 0.01, altinMakasi = 0.015;

/// Döviz hesabının yıllık faizi (dolar, euro).
const dovizFaizi = [0.02, 0.015];

/// Ay sonunda bankanın yaptıkları.
class BankaAySonu {
  /// taksit: ödenen toplam taksit (anapara + faizOdenen); faizGideri: ödenen ve geciken kredilere tahakkuk eden faiz.
  double taksit = 0, faizGideri = 0, faizOdenen = 0, mevduatFaizi = 0, kmhFaizi = 0, gecikmeCezasi = 0, mahsup = 0;
  int geciken = 0, takip = 0;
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

  /// G14: ödeme geçmişi (zamanında ödenen / geciken taksit), takip bitişi (ay; o aya kadar yeni kredi yok).
  int odenenTaksit = 0, gecikenTaksit = 0, takipBitis = 0;

  /// Vadeli hesaplar, tahviller, döviz hesabı (dolar, euro; TL maliyetleriyle), altın hesabı (gram, TL maliyet).
  final List<VadeliHesap> vadeliler = [];
  final List<Tahvil> tahviller = [];
  final List<double> doviz = [0, 0], dovizMaliyet = [0, 0];
  double altinGram = 0, altinMaliyet = 0;

  /// Ticari kredi kartı: açık mı, borç, kasada para yetmezse ödemeyi karta alsın mı, üst üste asgari ödenmeyen ay.
  bool kartAcik = false, kartOtomatik = true;
  double kartBorcu = 0;
  int kartGecikme = 0;

  /// Gelişmiş bankacılık tanıtımı gösterildi mi.
  bool tanitildi = false;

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

  /// Üst üste bu kadar taksit gecikince kredi takibe düşer.
  static const takipGecikmesi = 3;

  /// Geciken taksite işleyen ceza (taksitin oranı) ve gecikme faizi çarpanı.
  static const gecikmeCezasi = 0.02, gecikmeFaizi = 1.3;

  double get mevduatFaizi => max(0.05, etkinPolitika - 0.04);
  double get krediFaizi => etkinPolitika + 0.07 + (1900 - krediNotu) / 15000;
  double get kmhFaizi => etkinPolitika + 0.15;
  double get kartFaizi => etkinPolitika + 0.22;
  double get krediBorcu => krediler.fold(0.0, (t, k) => t + k.kalan);
  double get toplamBorc => krediBorcu + kartBorcu;
  double get teminatsizBorc => krediler.fold(0.0, (t, k) => t + (k.tur.teminatli ? 0 : k.kalan));
  double get aylikTaksit => krediler.fold(0.0, (t, k) => t + k.taksit);
  double get vadeliToplam => vadeliler.fold(0.0, (t, v) => t + v.tutar);
  bool takipte(int ay) => ay < takipBitis;

  /// Zamanında ödenen taksit oranı (gecikme üç kat ağır); geçmiş yoksa 0,7.
  double get odemeOrani => odenenTaksit + gecikenTaksit == 0 ? 0.7 : odenenTaksit / (odenenTaksit + gecikenTaksit * 3);

  String get notAdi => krediNotu >= 1700
      ? 'Çok iyi'
      : krediNotu >= 1400
          ? 'İyi'
          : krediNotu >= 1100
              ? 'Orta'
              : krediNotu >= 700
                  ? 'Riskli'
                  : 'Çok riskli';

  /// Teminatsız (işletme ve yatırım) kredilerin toplam tavanı; teminatlı krediler kendi teminatına bağlıdır.
  double krediTavani(double sirketDegeri, double aylikKar) => max(0.0, sirketDegeri * 0.35 + max(0.0, aylikKar) * 6) * (krediNotu / 1900);

  /// Çekilebilecek en yüksek teminatsız kredi.
  double krediLimiti(double sirketDegeri, double aylikKar) => max(0.0, krediTavani(sirketDegeri, aylikKar) - teminatsizBorc).floorToDouble();

  /// Hesabın eksiye düşebileceği sınır (kredili mevduat hesabı).
  double kmhLimiti(double sirketDegeri) => max(50000 * endeks, sirketDegeri * 0.05).roundToDouble();

  /// Ticari kredi kartı limiti: şirket değeri ve nota bağlı.
  double kartLimiti(double sirketDegeri) => (max(30000 * endeks, sirketDegeri * 0.04) * (krediNotu / 1900)).roundToDouble();

  /// Bir bankanın bir kredi türü için yıllık faizi.
  double teklifFaizi(int banka, KrediTuru tur, {double tesvik = 0}) {
    final b = bankaKurumlari[banka];
    return max(0.02, krediFaizi + b.marj + (b.turMarji[tur] ?? 0) + tur.bilgi.marj - tesvik);
  }

  Kredi krediAc(double tutar, int vade, {KrediTuru tur = KrediTuru.isletme, int banka = 0, double? faiz}) {
    final k = Kredi(tutar, faiz ?? teklifFaizi(banka, tur), vade, tur: tur, banka: banka);
    krediler.add(k);
    return k;
  }

  /// Krediyi erken kapatma tutarı (kalan anapara + türün erken ödeme ücreti; leasing %4, diğerleri %2).
  double kapatmaTutari(Kredi k) => (k.kalan * (1 + k.tur.bilgi.erkenUcret)).roundToDouble();

  void krediKapat(Kredi k) {
    krediler.remove(k);
    kapatilanKredi++;
    krediNotu = min(1900, krediNotu + 40);
  }

  /// Taksidi beklemeden ödemek: ay sonu çekimiyle aynı hesap (faiz işler, anapara düşer, gecikme silinir).
  /// Dönüş: ödenen taksit içindeki faiz; ödenemezse (bu ay zaten ödendi) null.
  double? taksitOde(Kredi k, int ay) {
    if (!krediler.contains(k) || k.odenenAy == ay) return null;
    final faiz = k.kalan * k.faiz / 12;
    final odenen = k.taksit;
    k.kalan = max(0, k.kalan + faiz - odenen);
    k.kalanAy--;
    k.gecikme = 0;
    k.odenenAy = ay;
    odenenTaksit++;
    krediNotu = min(1900, krediNotu + 6);
    if (k.kalanAy <= 0 || k.kalan < 1) {
      krediler.remove(k);
      kapatilanKredi++;
      krediNotu = min(1900, krediNotu + 30);
    }
    return faiz;
  }

  /// Yeniden yapılandırma: kalan borca %1 ücret eklenir, vade uzar, faiz 2 puan artar, gecikme sıfırlanır; not 25 düşer.
  /// Her kredi bir kez yapılandırılabilir. Yeni krediyi döndürür.
  Kredi? yapilandir(Kredi k, int ekAy) {
    if (k.yapilandi || !krediler.contains(k) || ekAy <= 0) return null;
    final yeni = Kredi(k.kalan * 1.01, max(k.faiz, teklifFaizi(k.banka, k.tur)) + 0.02, k.kalanAy + ekAy,
        tur: k.tur, banka: k.banka, yapilandi: true);
    krediler[krediler.indexOf(k)] = yeni;
    krediNotu = max(0, krediNotu - 25);
    return yeni;
  }

  void mevduataYatir(double t) => mevduat += t;

  void mevduattanCek(double t) => mevduat -= t;

  /// Faiz her oyun günü, o günkü bakiyeye işler.
  void gunlukFaiz() => birikenFaiz += mevduat * mevduatFaizi / 360;

  /// Ay sonu. para: kasadaki para (eksi olabilir); kmhLimiti: kasanın inebileceği en düşük değer (eksi).
  /// ay: oyunun ayı (takip süresi için).
  BankaAySonu ayKapat(double para, double kmhLimiti, Random r, {int ay = 0}) {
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
      // Bu ayın taksidi elle ödendiyse tekrar çekilmez.
      if (k.odenenAy == ay) {
        k.odenenAy = -1;
        continue;
      }
      final faiz = k.kalan * k.faiz / 12;
      if (kasa - k.taksit < -kmhLimiti) {
        // Taksit ödenemedi: faiz ve gecikme faizi anaparaya eklenir, gecikme cezası işler, not düşer.
        final ceza = k.taksit * gecikmeCezasi;
        k.kalan += faiz * gecikmeFaizi + ceza;
        s.faizGideri += faiz * gecikmeFaizi + ceza;
        s.gecikmeCezasi += ceza;
        k.gecikme++;
        gecikenTaksit++;
        s.geciken++;
        krediNotu = max(0, krediNotu - (k.gecikme >= 2 ? 120 : 80));
        if (k.gecikme >= takipGecikmesi) {
          // Takip: banka hesaplardaki parayı (mevduat, sonra vadeli) borca mahsup eder; 6 ay yeni kredi yok.
          s.takip++;
          takipBitis = max(takipBitis, ay + 6);
          var al = min(mevduat, k.kalan);
          mevduat -= al;
          for (final v in [...vadeliler]) {
            if (al >= k.kalan - 1e-6) break;
            final x = min(v.tutar, k.kalan - al);
            vadeliler.remove(v);
            if (v.tutar - x > 1) vadeliler.add(VadeliHesap(v.banka, v.tutar - x, v.faiz, v.baslangic, v.gun));
            al += x;
          }
          s.mahsup += al;
          k.kalan -= al;
          k.gecikme = 0;
          if (k.kalan < 1) {
            krediler.remove(k);
            continue;
          }
        }
        k.taksit = Kredi.taksitHesapla(k.kalan, k.faiz, max(1, k.kalanAy));
        continue;
      }
      kasa -= k.taksit;
      s.taksit += k.taksit;
      s.faizGideri += faiz;
      s.faizOdenen += min(faiz, k.taksit);
      k.kalan = max(0, k.kalan + faiz - k.taksit);
      k.kalanAy--;
      k.gecikme = 0;
      odenenTaksit++;
      krediNotu = min(1900, krediNotu + 6);
      if (k.kalanAy <= 0 || k.kalan < 1) {
        // Son taksitte kalan küçük artık da kapanır (kalan anapara taksitle ödendi sayılır).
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
        if (odenenTaksit + gecikenTaksit + takipBitis > 0) 'og': [odenenTaksit, gecikenTaksit, takipBitis],
        if (vadeliler.isNotEmpty) 'v': [for (final v in vadeliler) v.toJson()],
        if (tahviller.isNotEmpty) 't': [for (final t in tahviller) t.toJson()],
        if (doviz.any((x) => x > 0)) 'd': [for (final x in [...doviz, ...dovizMaliyet]) (x * 100).round() / 100],
        if (altinGram > 0) 'au': [(altinGram * 1000).round() / 1000, altinMaliyet.round()],
        if (kartAcik || kartBorcu > 0) 'kr': [kartAcik ? 1 : 0, kartOtomatik ? 1 : 0, kartBorcu.round(), kartGecikme],
        if (tanitildi) 'tn': 1,
      };

  factory Banka.fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : 0;
    final b = Banka(
      politika: (j['p'] as num).toDouble(),
      enflasyon: (j['e'] as num).toDouble(),
      endeks: (j['x'] as num).toDouble(),
      krediNotu: j['n'],
      mevduat: (j['m'] as num).toDouble(),
      kapatilanKredi: j['kk'] ?? 0,
      krediler: [for (final k in j['k']) Kredi.fromJson(k)],
      faizGecmisi: [for (final f in j['g'] ?? const []) (f as num).toDouble()],
    )..birikenFaiz = (j['a'] as num).toDouble();
    if (j['og'] case [final num a, final num c, final num t]) {
      b
        ..odenenTaksit = a.toInt()
        ..gecikenTaksit = c.toInt()
        ..takipBitis = t.toInt();
    }
    for (final x in j['v'] ?? const []) {
      final v = VadeliHesap.dene(x);
      if (v != null && v.tutar > 0) b.vadeliler.add(v);
    }
    for (final x in j['t'] ?? const []) {
      final t = Tahvil.dene(x);
      if (t != null && t.nominal > 0) b.tahviller.add(t);
    }
    if (j['d'] case [final a, final e, final am, final em]) {
      b.doviz
        ..[0] = max(0.0, d(a))
        ..[1] = max(0.0, d(e));
      b.dovizMaliyet
        ..[0] = max(0.0, d(am))
        ..[1] = max(0.0, d(em));
    }
    if (j['au'] case [final g, final m]) {
      b
        ..altinGram = max(0.0, d(g))
        ..altinMaliyet = max(0.0, d(m));
    }
    if (j['kr'] case [final a, final o, final borc, final gec]) {
      b
        ..kartAcik = a == 1
        ..kartOtomatik = o == 1
        ..kartBorcu = max(0.0, d(borc))
        ..kartGecikme = gec is num ? gec.toInt() : 0;
    }
    b.tanitildi = j['tn'] == 1;
    return b;
  }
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
      Fon('para', 'Para Piyasası Fonu', '💵', 'Düşük risk. Getirisi faize yakın, her dakika az az artar.', 0.01, 0.175),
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
