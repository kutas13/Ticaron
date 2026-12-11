// G07: Rakip şirketler ve pazar payları, saf mantık (ağ ve arayüz yok).
//
// RAKİP = SUNUCUDAKİ GERÇEK OYUNCULAR. Burada hiçbir yapay zekâ ya da üretilmiş şirket yoktur:
// veriler yalnızca diğer oyuncuların sunucuya gönderdiği il x sektör özetlerinden (supabase/pazar.sql)
// gelir. Veri yoksa her etki 1,0'dır ve tek oyunculu oyun aynen çalışır.
import 'dart:math';

/// Ayarlanabilir aralıklar ve sınırlar.
class PazarAyari {
  /// Özetin sunucuya gönderilme aralığı (sunucu en sık 5 dakikada bir kabul eder).
  static Duration gonderimAraligi = const Duration(minutes: 15);

  /// Pazar haritasının yeniden okunma aralığı.
  static Duration okumaAraligi = const Duration(minutes: 10);

  /// Bu süreden eski önbellek kullanılmaz (etki 1,0'a döner).
  static const veriOmru = Duration(days: 7);

  /// Rakiplerin müşteri payına etkisi en çok ±%25.
  static const enCokEtki = 0.25;

  /// Kayıtta tutulacak en çok hücre (bulut kaydı sınırlı).
  static const kayitSiniri = 300;
}

/// Sunucunun kabul ettiği aralıklar (pazar.sql ile aynı).
const pazarSubeSiniri = 500, pazarIlSayisi = 81, pazarSektorSayisi = 14;

int hucreAnahtari(int il, int sk) => il * 100 + sk;

/// Oyuncunun bir il x sektördeki özeti (sunucuya giden). Özel finansal veri içermez:
/// nakit, kasa, borç yok; satış hacmi sunucuda yalnızca pay hesabına girer, kimseye dönmez.
class PazarSatiri {
  final int il, sk, sube;

  /// Aylık satış hacmi (TL, KDV hariç).
  final double satis;

  /// Ortalama fiyat endeksi (1: piyasa fiyatı).
  final double fiyat;

  /// Marka puanı (0-100).
  final double marka;

  PazarSatiri(int il, int sk, int sube, double satis, double fiyat, double marka)
      : il = il.clamp(1, pazarIlSayisi),
        sk = sk.clamp(0, pazarSektorSayisi - 1),
        sube = sube.clamp(1, pazarSubeSiniri),
        satis = satis.isFinite ? max(0.0, satis) : 0,
        fiyat = fiyat.isFinite ? fiyat.clamp(0.3, 3.0).toDouble() : 1,
        marka = marka.isFinite ? marka.clamp(0.0, 100.0).toDouble() : 0;

  Map<String, num> toJson() => {
        'il': il,
        'sk': sk,
        'sube': sube,
        'satis': satis.round(),
        'fiyat': (fiyat * 1000).round() / 1000,
        'marka': (marka * 10).round() / 10,
      };
}

/// Sunucudan okunan bir il x sektör hücresi (çağıran oyuncuya göre).
class PazarHucresi {
  final int il, sk, oyuncu, sube, rakipOyuncu, rakipSube;

  /// Rakiplerin şube ağırlıklı ortalama fiyat endeksi ve marka puanı.
  final double rakipFiyat, rakipMarka, ortFiyat;

  /// Bu oyuncunun pazar payı (yüzde, 0-100).
  final double benimPay;
  final String? lider;
  final bool benLider;

  const PazarHucresi(this.il, this.sk,
      {this.oyuncu = 0,
      this.sube = 0,
      this.rakipOyuncu = 0,
      this.rakipSube = 0,
      this.rakipFiyat = 1,
      this.rakipMarka = 0,
      this.ortFiyat = 1,
      this.benimPay = 0,
      this.lider,
      this.benLider = false});

  static double _d(Object? x, double v) => x is num && x.isFinite ? x.toDouble() : v;
  static int _i(Object? x) => x is num ? x.toInt() : 0;

  /// [il, sk, oyuncu, sube, rakip_oyuncu, rakip_sube, rakip_fiyat, rakip_marka, ort_fiyat, benim_pay, lider, ben_lider]
  static PazarHucresi? listeden(Object? l) {
    if (l is! List || l.length < 12) return null;
    final il = _i(l[0]), sk = _i(l[1]);
    if (il < 1 || il > pazarIlSayisi || sk < 0 || sk >= pazarSektorSayisi) return null;
    return PazarHucresi(il, sk,
        oyuncu: max(0, _i(l[2])),
        sube: max(0, _i(l[3])),
        rakipOyuncu: max(0, _i(l[4])),
        rakipSube: max(0, _i(l[5])),
        rakipFiyat: _d(l[6], 1).clamp(0.3, 3.0).toDouble(),
        rakipMarka: _d(l[7], 0).clamp(0.0, 100.0).toDouble(),
        ortFiyat: _d(l[8], 1).clamp(0.3, 3.0).toDouble(),
        benimPay: _d(l[9], 0).clamp(0.0, 100.0).toDouble(),
        lider: l[10] is String ? l[10] as String : null,
        benLider: l[11] == true);
  }

  List<Object?> toList() => [il, sk, oyuncu, sube, rakipOyuncu, rakipSube, rakipFiyat, rakipMarka, ortFiyat, benimPay, lider, benLider];

  /// Bu hücrede gerçekten rekabet var mı (en az bir rakip oyuncu şubesi).
  bool get rakipVar => rakipSube > 0 && rakipOyuncu > 0;
}

/// Türkiye geneli bir sektör özeti.
class SektorPazari {
  final int sk, oyuncu, sube, benimSira;
  final double benimPay;
  final String? lider;
  final bool benLider;
  const SektorPazari(this.sk, {this.oyuncu = 0, this.sube = 0, this.benimPay = 0, this.benimSira = 0, this.lider, this.benLider = false});

  /// [sk, oyuncu, sube, benim_pay, benim_sira, lider, ben_lider]
  static SektorPazari? listeden(Object? l) {
    if (l is! List || l.length < 7) return null;
    final sk = PazarHucresi._i(l[0]);
    if (sk < 0 || sk >= pazarSektorSayisi) return null;
    return SektorPazari(sk,
        oyuncu: max(0, PazarHucresi._i(l[1])),
        sube: max(0, PazarHucresi._i(l[2])),
        benimPay: PazarHucresi._d(l[3], 0).clamp(0.0, 100.0).toDouble(),
        benimSira: max(0, PazarHucresi._i(l[4])),
        lider: l[5] is String ? l[5] as String : null,
        benLider: l[6] == true);
  }

  List<Object?> toList() => [sk, oyuncu, sube, benimPay, benimSira, lider, benLider];

  /// Türkiye liderliği en az iki oyunculu sektörde sayılır.
  bool get gercekLider => benLider && oyuncu >= 2;
}

/// Pazar haritasının cihazdaki kopyası. Bilgi amaçlıdır: etkisi [rakipEtkisi] ile sınırlıdır.
class PazarOnbellegi {
  final Map<int, PazarHucresi> hucreler = {};
  final Map<int, SektorPazari> turkiye = {};
  DateTime? alinma;

  bool get bos => alinma == null;

  /// Veri var ve [PazarAyari.veriOmru]'ndan yeni.
  bool guncel(DateTime simdi) => alinma != null && simdi.difference(alinma!) < PazarAyari.veriOmru && !simdi.isBefore(alinma!.subtract(const Duration(days: 1)));

  PazarHucresi? hucre(int il, int sk) => hucreler[hucreAnahtari(il, sk)];

  void temizle() {
    hucreler.clear();
    turkiye.clear();
    alinma = null;
  }

  /// Sunucu cevabından (pazar_haritasi) doldurur; bozuk satırlar atlanır.
  void sunucudan(Map<String, dynamic> j, DateTime simdi) {
    hucreler.clear();
    turkiye.clear();
    for (final x in (j['hucreler'] as List? ?? const [])) {
      final h = PazarHucresi.listeden(x);
      if (h != null) hucreler[hucreAnahtari(h.il, h.sk)] = h;
    }
    for (final x in (j['turkiye'] as List? ?? const [])) {
      final s = SektorPazari.listeden(x);
      if (s != null) turkiye[s.sk] = s;
    }
    alinma = simdi;
  }

  /// Rakip oyuncu şubesi olan iller (verilen sektörlerde).
  Set<int> rakipliIller(Set<int> sektorler) => {
        for (final h in hucreler.values)
          if (h.rakipVar && sektorler.contains(h.sk)) h.il,
      };

  /// Bir ildeki hücreler (oyuncu sayısına göre).
  List<PazarHucresi> ilHucreleri(int il) => [
        for (final h in hucreler.values)
          if (h.il == il) h,
      ]..sort((a, b) => b.oyuncu.compareTo(a.oyuncu));

  /// Kayıt: yalnızca [oncelikli] hücreler (oyuncunun şubesi olanlar) ve Türkiye özeti, sınırlı sayıda.
  Map<String, dynamic>? kayit(Set<int> oncelikli) {
    if (alinma == null) return null;
    final l = [
      for (final a in oncelikli)
        if (hucreler[a] != null) hucreler[a]!.toList(),
    ];
    return {
      't': alinma!.millisecondsSinceEpoch,
      'h': l.take(PazarAyari.kayitSiniri).toList(),
      'tr': [for (final s in turkiye.values) s.toList()],
    };
  }

  /// Eski ya da bozuk kayıt sessizce boş önbellek verir.
  void kayittan(Object? j) {
    temizle();
    if (j is! Map) return;
    try {
      for (final x in (j['h'] as List? ?? const [])) {
        final h = PazarHucresi.listeden(x);
        if (h != null) hucreler[hucreAnahtari(h.il, h.sk)] = h;
      }
      for (final x in (j['tr'] as List? ?? const [])) {
        final s = SektorPazari.listeden(x);
        if (s != null) turkiye[s.sk] = s;
      }
      final t = j['t'];
      alinma = t is int ? DateTime.fromMillisecondsSinceEpoch(t) : null;
      if (alinma == null) temizle();
    } catch (_) {
      temizle();
    }
  }
}

/// İlde sektör lideri: en büyük pay bizde ve en az bir rakip oyuncu var.
bool ilLideriMi(PazarHucresi? h) => h != null && h.benLider && h.rakipVar;

/// Rakip yoğunluğunun oyuncunun müşteri payına etkisi (çarpan, 0,75-1,25).
/// Rakip şube çoksa pay düşer; oyuncu rakiplerden ucuz ve markalıysa artar; liderlik küçük bonus verir.
/// Veri yoksa ya da hücrede rakip yoksa tam 1,0 (etkisiz).
double rakipEtkisi(PazarHucresi? h,
    {required int benimSube, required double benimFiyat, required double benimMarka, bool turkiyeLideri = false}) {
  if (h == null || !h.rakipVar) return 1.0;
  final r = h.rakipSube.toDouble(), b = max(1, benimSube).toDouble();
  // Rakip yoğunluğu: hücredeki şubelerin rakiplere ait oranı (0-1).
  final y = r / (r + b);
  final fiyatFarki = (h.rakipFiyat - (benimFiyat.isFinite ? benimFiyat : 1)).clamp(-0.5, 0.5);
  final markaFarki = (((benimMarka.isFinite ? benimMarka : 0) - h.rakipMarka) / 100).clamp(-1.0, 1.0);
  var e = 1 - 0.22 * y + y * (0.35 * fiyatFarki + 0.25 * markaFarki);
  if (ilLideriMi(h)) e += 0.04;
  if (turkiyeLideri) e += 0.02;
  return e.clamp(1 - PazarAyari.enCokEtki, 1 + PazarAyari.enCokEtki).toDouble();
}

/// Satış hacimlerinden pay yüzdeleri (toplam 100). Satış toplamı 0 ise şube sayısına göre.
List<double> payYuzdeleri(List<double> satislar, List<int> subeler) {
  assert(satislar.length == subeler.length);
  final ts = satislar.fold(0.0, (t, x) => t + max(0.0, x));
  if (ts > 0) return [for (final x in satislar) max(0.0, x) * 100 / ts];
  final tb = subeler.fold(0, (t, x) => t + max(0, x));
  if (tb > 0) return [for (final x in subeler) max(0, x) * 100 / tb];
  return [for (final _ in satislar) satislar.isEmpty ? 0.0 : 100 / satislar.length];
}

/// Grafik dilimleri: en büyük [enCok] oyuncu + kalan "Diğer". Toplam her zaman 100.
/// Sunucu payları yuvarlanmış ve listede ilk 30 oyuncu olabilir; fark "Diğer"e gider, taşma ölçeklenir.
List<(String, double)> grafikDilimleri(List<(String, double)> paylar, {int enCok = 5}) {
  final l = [...paylar.where((p) => p.$2 > 0)]..sort((a, b) => b.$2.compareTo(a.$2));
  final toplam = l.fold(0.0, (t, p) => t + p.$2);
  final k = toplam > 100 ? 100 / toplam : 1.0;
  final ust = [for (final p in l.take(enCok)) (p.$1, p.$2 * k)];
  final kalan = 100.0 - ust.fold(0.0, (t, p) => t + p.$2);
  return [...ust, if (kalan > 0.05) ('Diğer', kalan)];
}

/// Marka puanı (0-100): müşteri memnuniyeti (1-5), reklam oranı (0-1), zincir büyüklüğü, liderlik.
double markaPuani({required double memnuniyet, required double reklamOrani, required int zincirSube, bool ilLideri = false, bool turkiyeLideri = false}) {
  final m = ((memnuniyet.isFinite ? memnuniyet : 3).clamp(1.0, 5.0) - 1) / 4 * 60;
  final r = reklamOrani.clamp(0.0, 1.0) * 15;
  final z = min(15.0, 3 * log(1 + max(0, zincirSube)) / ln2);
  return (m + r + z + (ilLideri ? 5 : 0) + (turkiyeLideri ? 5 : 0)).clamp(0.0, 100.0).toDouble();
}
