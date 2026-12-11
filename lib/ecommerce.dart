// G16: E-ticaret. Oyun sınıfından bağımsız saf kurallar ve kayıt durumu (günlük akış: ecommerce_ops.dart).
//
// * Şirketin internet mağazası, dükkân raflarından bağımsızdır: yalnız DEPO stoğundan (G02) satar ve gönderir;
//   böylece dükkân satışıyla çifte sayım olmaz.
// * Her ürün 81 ile satılır; il ağırlığı G06 tablosundan (nüfus x müşteri x alım gücü), teslim süresi ve kargo ücreti
//   en yakın stoklu depodan il mesafesine göre hesaplanır.
// * Teslim süresi, kargo ücreti, fiyat ve iade puanı (müşteri memnuniyeti) belirler; puan talebi geri etkiler.
import 'dart:math';

import 'data.dart';
import 'economy.dart';
import 'factory.dart';

/// E-ticaret bölümünün açıldığı en yüksek şirket değeri (ayrıca en az bir depo gerekir).
const eticaretAcilisDegeri = 2000000.0;

/// Aynı anda listelenebilecek ürün sayısı ve saklanan yorum sayısı (kayıt boyutu sınırlı kalır).
const eUrunSiniri = 24;
const eYorumSiniri = 6;

/// Pazaryeri komisyonu (puan 4,5 ve üzerinde rozetle düşer) ve sanal pos kesintisi.
const ePazaryeriKomisyonu = 0.13;
const pazaryeriRozetKomisyonu = 0.11;
const sanalPosKesintisi = 0.018;

/// Müşteri kargo ücretinin bu kadarını öder (ücretsiz kargo açıksa 0).
const kargoYansitma = 0.6;

class KargoFirmasi {
  final String id, ad, aciklama;

  /// Sipariş başı taban (TL, endeks 1), km başı ücret, günlük gidilen km, hazırlık (gün), aylık anlaşma ücreti.
  final double taban, kmBasi, hizKm, hazirlik, aylik;
  const KargoFirmasi(this.id, this.ad, this.aciklama, this.taban, this.kmBasi, this.hizKm, this.hazirlik, this.aylik);
}

const kargoFirmalari = <KargoFirmasi>[
  KargoFirmasi('eko', 'Ekonomik Kargo', 'Ucuz ama yavaş', 45, 0.04, 450, 1.5, 3000),
  KargoFirmasi('std', 'Standart Kargo', 'Dengeli fiyat ve süre', 65, 0.06, 700, 1.0, 5000),
  KargoFirmasi('hizli', 'Hızlı Kargo', 'Pahalı, ertesi gün teslim yakın', 95, 0.09, 1000, 0.5, 9000),
];

KargoFirmasi kargoBul(String id) => kargoFirmalari.firstWhere((k) => k.id == id, orElse: () => kargoFirmalari[1]);

/// Teslim süresi (gün): hazırlık + yol; [ek] gecikme (G17 teslimat gecikmesi) gün olarak eklenir. En az 1.
int teslimGunu(double km, KargoFirmasi f, {double ek = 0}) => max(1, (f.hazirlik + km / f.hizKm + ek).ceil());

/// Bir siparişin kargo ücreti (TL, KDV hariç). Anlaşmalı firmada %20 indirim.
double kargoUcretiHesapla(double km, KargoFirmasi f, double endeks, {bool anlasma = false}) =>
    (f.taban + f.kmBasi * km) * endeks * (anlasma ? 0.8 : 1.0);

/// Teslim süresinin talebe etkisi: 2 gün ve altı +%10, 8 gün ve üstü -%40.
double teslimTalepEtkisi(double gun) => gun <= 2 ? 1.1 : (gun >= 8 ? 0.6 : 1.1 - (gun - 2) * (0.5 / 6));

/// Teslim süresinin memnuniyet cezası (yıldız): 3 günden sonra gün başına 0,14, en çok 1,2.
double teslimCezasi(double gun) => (0.14 * max(0.0, gun - 3)).clamp(0.0, 1.2).toDouble();

/// İade oranı: taban %5; geç teslimat, düşük puan ve kolay iade artırır.
double iadeOrani({required double gun, required double puan, bool kolay = false}) {
  final r = 0.05 + 0.012 * max(0.0, gun - 3) + 0.03 * max(0.0, 3.8 - puan);
  return (r * (kolay ? 1.25 : 1.0)).clamp(0.02, 0.30).toDouble();
}

/// Pazaryeri komisyonu: yüksek puanlı mağaza rozet alır.
double komisyonOrani(double puan) => puan >= 4.5 ? pazaryeriRozetKomisyonu : ePazaryeriKomisyonu;

/// Günlük hedef puan (1-5): teslim süresi, fiyat, kargo yükü, iade ve stoksuzluk belirler.
double hedefPuan({
  required double gun,
  required double fiyatCarpani,
  required double iade,
  required double kacanOrani,
  required bool ucretsizKargo,
  required double kargoOrani,
}) {
  final h = 4.4 -
      teslimCezasi(gun) -
      0.9 * max(0.0, fiyatCarpani - 1) -
      (ucretsizKargo ? 0.0 : min(0.5, kargoOrani * 3)) -
      2.0 * max(0.0, iade - 0.05) -
      1.6 * kacanOrani.clamp(0.0, 1.0) +
      (ucretsizKargo ? 0.15 : 0.0);
  return h.clamp(1.0, 5.0).toDouble();
}

/// [toplam] adedi ağırlıklara tam sayılarla paylaştırır (en büyük kalan); toplamı hep korur.
List<int> dagit(int toplam, List<double> agirlik) {
  final n = agirlik.length;
  final sonuc = List<int>.filled(n, 0);
  final s = agirlik.fold(0.0, (t, x) => t + x);
  if (toplam <= 0 || n == 0 || s <= 0) return sonuc;
  final kalan = List<double>.filled(n, 0);
  var verilen = 0;
  for (var i = 0; i < n; i++) {
    final x = toplam * agirlik[i] / s;
    sonuc[i] = x.floor();
    kalan[i] = x - sonuc[i];
    verilen += sonuc[i];
  }
  final sira = List<int>.generate(n, (i) => i)..sort((a, b) => kalan[b] != kalan[a] ? kalan[b].compareTo(kalan[a]) : a.compareTo(b));
  for (var i = 0; i < toplam - verilen; i++) {
    sonuc[sira[i % n]]++;
  }
  return sonuc;
}

/// 81 ilin talep ağırlığı (G06: nüfus x müşteri x alım gücü).
final List<double> ilAgirliklari = [for (final il in iller) il.veri.nufusBin * il.veri.musteri * (0.5 + il.veri.alimGucu / 100)];
final double ilAgirlikToplami = ilAgirliklari.fold(0.0, (t, x) => t + x);

List<List<double>>? _mesafeOnbellegi;

/// İki il arası mesafe (km), önbellekli.
double ilMesafesi(int a, int b) {
  final m = _mesafeOnbellegi ??= List.generate(81, (_) => List<double>.filled(81, -1));
  final x = m[a - 1][b - 1];
  if (x >= 0) return x;
  return m[a - 1][b - 1] = mesafe(a, b);
}

/// Müşteri yorumu kodları: (metin, yıldız).
const yorumKodlari = <(String, int)>[
  ('Ertesi gün kapımdaydı, çok memnun kaldım.', 5),
  ('Kargo çok geç geldi, sabrım tükendi.', 2),
  ('Ürün güzel ama kargo ücreti fazla.', 3),
  ('Ürün tam beklediğim gibi, tavsiye ederim.', 5),
  ('İade süreci sorunsuzdu, para hemen yattı.', 4),
  ('Aradığım ürün stokta yoktu.', 2),
  ('Fiyatı çok uygun, tekrar alırım.', 5),
  ('Fiyat piyasanın üstünde.', 2),
  ('Ürün hasarlı geldi.', 1),
  ('İdare eder, fena değil.', 3),
];

class EMagaza {
  bool acik = false, tanitildi = false;

  /// Satış kanalları: kendi site (komisyonsuz, bilinirlik ister) ve pazaryeri (komisyonlu, hazır trafik).
  bool kendiSite = true, pazaryeri = true;
  String kargo = 'std';
  final Set<String> anlasmalar = {};
  bool ucretsizKargo = false, kolayIade = false;

  /// Günlük reklam bütçesi (TL, KDV hariç).
  double reklam = 0;

  /// Listelenen ürünler: mal kimliği ("Meslek:sıra") -> fiyat çarpanı (perakende referans fiyatına göre).
  final Map<String, double> urunler = {};

  /// Kesirli sipariş ve iade artıkları (kayıtlı tutulur; günlük sonuç tutarlı kalır).
  final Map<String, double> artik = {};

  /// Müşteri puanı (1-5), değerlendirme sayısı ve son yorumlar (kod, yıldız).
  double puan = 4.0;
  int yorum = 0;
  final List<(int, int)> yorumlar = [];

  /// Dün ve bu ayın özeti.
  int dunSiparis = 0, dunIade = 0, dunKacan = 0;
  double dunCiro = 0, dunGider = 0, dunTeslim = 0;
  int aySiparis = 0, ayIade = 0, ayKacan = 0;
  double ayCiro = 0, ayKargo = 0, ayKomisyon = 0, ayReklam = 0, ayKar = 0, ayTeslim = 0;
  int toplamSiparis = 0;
  double toplamKar = 0;

  /// Bu ay il bazında sipariş (plaka -> adet).
  final Map<int, int> ilSiparis = {};

  /// G17 teslimat gecikmesi: bu güne kadar tüm teslimata eklenen gün.
  int gecikmeBitis = 0;
  double gecikmeEk = 0;

  /// Son işlenen gün (aynı gün iki kez işlenmez).
  int sonGun = -1;

  bool get bos => !acik && !tanitildi && toplamSiparis == 0 && urunler.isEmpty;

  /// Bu ayın siparişle ilgili ortalama teslim süresi (gün).
  double get ortTeslim => aySiparis <= 0 ? 0 : ayTeslim / aySiparis;

  void yorumEkle(int kod, int yildiz) {
    yorumlar.insert(0, (kod, yildiz));
    if (yorumlar.length > eYorumSiniri) yorumlar.removeRange(eYorumSiniri, yorumlar.length);
  }

  void ayiSifirla() {
    aySiparis = ayIade = ayKacan = 0;
    ayCiro = ayKargo = ayKomisyon = ayReklam = ayKar = ayTeslim = 0;
    ilSiparis.clear();
  }

  double _y(double v) => (v * 100).round() / 100;

  Map<String, dynamic> toJson() => {
        'a': acik ? 1 : 0,
        if (tanitildi) 't': 1,
        'ks': kendiSite ? 1 : 0,
        'pz': pazaryeri ? 1 : 0,
        'kg': kargo,
        if (anlasmalar.isNotEmpty) 'an': anlasmalar.toList(),
        if (ucretsizKargo) 'uk': 1,
        if (kolayIade) 'ki': 1,
        if (reklam > 0) 'r': reklam.round(),
        if (urunler.isNotEmpty) 'u': {for (final e in urunler.entries) e.key: _y(e.value)},
        if (artik.isNotEmpty) 'ar': {for (final e in artik.entries) if (e.value.abs() > 1e-6) e.key: _y(e.value)},
        'p': _y(puan),
        'y': yorum,
        if (yorumlar.isNotEmpty) 'yl': [for (final (k, y) in yorumlar) [k, y]],
        'd': [dunSiparis, dunIade, dunKacan, dunCiro.round(), dunGider.round(), _y(dunTeslim)],
        'm': [aySiparis, ayIade, ayKacan, ayCiro.round(), ayKargo.round(), ayKomisyon.round(), ayReklam.round(), ayKar.round(), _y(ayTeslim)],
        'ts': toplamSiparis,
        'tk': toplamKar.round(),
        if (ilSiparis.isNotEmpty) 'il': {for (final e in ilSiparis.entries) '${e.key}': e.value},
        if (gecikmeBitis > 0) 'gb': [gecikmeBitis, _y(gecikmeEk)],
        'sg': sonGun,
      };

  static double _d(Object? x, [double v = 0]) => x is num && x.isFinite ? x.toDouble() : v;
  static int _i(Object? x, [int v = 0]) => x is num && x.isFinite ? x.toInt() : v;

  /// Bozuk ya da eksik kayıt varsayılana düşer, çökmez.
  void yukle(Object? j) {
    if (j is! Map) return;
    acik = j['a'] == 1;
    tanitildi = j['t'] == 1;
    kendiSite = j['ks'] != 0;
    pazaryeri = j['pz'] != 0;
    if (!kendiSite && !pazaryeri) kendiSite = true;
    kargo = kargoBul('${j['kg']}').id;
    final an = j['an'];
    if (an is List) anlasmalar.addAll([for (final x in an) if (x is String && kargoFirmalari.any((k) => k.id == x)) x]);
    ucretsizKargo = j['uk'] == 1;
    kolayIade = j['ki'] == 1;
    reklam = max(0.0, _d(j['r']));
    final u = j['u'];
    if (u is Map) {
      for (final e in u.entries) {
        if (urunler.length >= eUrunSiniri) break;
        final k = e.key;
        if (k is String && bagliMal(k)) urunler[k] = _d(e.value, 1).clamp(0.7, 1.5).toDouble();
      }
    }
    final ar = j['ar'];
    if (ar is Map) {
      for (final e in ar.entries) {
        if (e.key is String && artik.length < eUrunSiniri * 2) artik[e.key as String] = _d(e.value).clamp(-1.0, 1.0).toDouble();
      }
    }
    puan = _d(j['p'], 4).clamp(1.0, 5.0).toDouble();
    yorum = max(0, _i(j['y']));
    final yl = j['yl'];
    if (yl is List) {
      for (final x in yl) {
        if (x is List && x.length >= 2 && yorumlar.length < eYorumSiniri) {
          yorumlar.add((_i(x[0]).clamp(0, yorumKodlari.length - 1), _i(x[1], 3).clamp(1, 5)));
        }
      }
    }
    if (j['d'] case [final a, final b, final c, final d, final e, final f]) {
      dunSiparis = max(0, _i(a));
      dunIade = max(0, _i(b));
      dunKacan = max(0, _i(c));
      dunCiro = _d(d);
      dunGider = _d(e);
      dunTeslim = _d(f);
    }
    if (j['m'] case [final a, final b, final c, final d, final e, final f, final g, final h, final i]) {
      aySiparis = max(0, _i(a));
      ayIade = max(0, _i(b));
      ayKacan = max(0, _i(c));
      ayCiro = _d(d);
      ayKargo = _d(e);
      ayKomisyon = _d(f);
      ayReklam = _d(g);
      ayKar = _d(h);
      ayTeslim = _d(i);
    }
    toplamSiparis = max(0, _i(j['ts']));
    toplamKar = _d(j['tk']);
    final il = j['il'];
    if (il is Map) {
      for (final e in il.entries) {
        final p = int.tryParse('${e.key}');
        if (p != null && p >= 1 && p <= 81) ilSiparis[p] = max(0, _i(e.value));
      }
    }
    if (j['gb'] case [final a, final b]) {
      gecikmeBitis = _i(a);
      gecikmeEk = _d(b).clamp(0.0, 5.0).toDouble();
    }
    sonGun = _i(j['sg'], -1);
  }
}
