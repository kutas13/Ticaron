// Ürün bazlı stok: partiler, kalite seviyeleri, raf ömrü, stok kuralları ve satış istatistikleri.
// Arayüzden ve Oyun sınıfından bağımsızdır.
//
// Dükkanın toplam stoğu (Sube.stok) eskisi gibi tek sayı olarak durur; bu dosyadaki Stok
// onun ürün kırılımıdır ve toplamı her zaman Sube.stok'a eşittir. Böylece eski kayıtlar,
// eski hesaplar ve kapasite kuralları bozulmadan ürün bazında takip yapılır.
import 'dart:math';

import 'data.dart';
import 'products.dart';

// --- Kalite ---

const kaliteAdlari = ['Ekonomik', 'Standart', 'Premium'];

/// Kaliteye göre alış maliyeti çarpanı.
const kaliteMaliyetCarpani = [0.74, 1.0, 1.36];

/// Müşterinin fiyatı nasıl algıladığı: premium ürün aynı fiyatta daha çok satar.
const kaliteAlgiCarpani = [0.86, 1.0, 1.18];

/// Raftaki malın kalitesinin müşteri memnuniyetine etkisi (yıldız).
const kaliteMemnuniyeti = [-0.35, 0.0, 0.3];

/// 0-2 arası (ondalıklı olabilir) ortalama kalitenin karşılığı, doğrusal ara değerle.
double kaliteDegeri(List<double> tablo, double kalite) {
  final k = kalite.clamp(0.0, 2.0);
  final a = k.floor().clamp(0, 1);
  return tablo[a] + (tablo[a + 1] - tablo[a]) * (k - a);
}

String kaliteAdi(double k) => kaliteAdlari[k.round().clamp(0, 2)];

// --- Raf ömrü ---

/// Ürünün raf ömrü (oyun günü; null bozulmaz) ve soğuk zincir isteyip istemediği.
class Omur {
  final int? gun;
  final bool soguk;
  const Omur(this.gun, this.soguk);
  bool get bozulur => gun != null;
}

// Biçim: meslek başına altı ürünün ömrü; 0 bozulmaz, "s" soğukta saklanmalı.
const _omurler = <String, String>{
  'Bakkal': '3,5s,120,0,45s,0',
  'Manav': '7,40,6,25,12,20',
  'Çiçekçi': '4s,20,3s,15,3,15',
  'Petshop': '120,120,0,0,10,0',
  'Fırın': '3,3,3,3,3,10',
  'Dönerci': '4s,4s,7s,4,6,90',
  'Kafe': '0,0,4,3s,3s,0',
  'Pastane': '3s,7,10,3s,45s,3s',
  'Çiğ köfteci': '4,4s,7s,4s,30,90',
  'Pideci': '4,4,4,7s,4,90',
  'Kebapçı': '4s,4s,4,4,6,30',
  'Simitçi': '3,3,0,3,0,7s',
  'Dondurmacı': '45s,45s,4,3s,4,2s',
  'Kasap': '4s,4s,4s,30s,4s,4s',
  'Şarküteri': '30s,120,30s,0,120,4s',
  'Çiftçi': '0,40,40,10,30,3s',
  'Arıcı': '0,0,0,60,0,30s',
  'Süt üreticisi': '5s,10s,45s,45s,7s,5s',
  'Balıkçı': '3s,3s,3s,3s,3s,3s',
  'Tavukçu': '25,4s,4s,4s,4s,4s',
  'Seracı': '6,6,6,4,3s,10',
  'Zeytinci': '0,0,0,60,0,0',
  'Çay üreticisi': '0,0,3,0,0,30',
  'Fındıkçı': '0,0,60,0,0,10',
  'Eczane': '180,180,0,180,180,180',
  'Veteriner': '0,30s,120,0,90,0',
};

final _omurOnbellegi = <String, List<Omur>>{};

/// Bir ürünün raf ömrü.
Omur urunOmru(Meslek m, int urun) {
  final l = _omurOnbellegi.putIfAbsent(m.ad, () {
    final v = _omurler[m.ad];
    if (v == null) return List.filled(urunSayisi, const Omur(null, false));
    return [
      for (final p in v.split(','))
        () {
          final soguk = p.endsWith('s');
          final g = int.parse(soguk ? p.substring(0, p.length - 1) : p);
          return Omur(g <= 0 ? null : g, soguk);
        }()
    ];
  });
  return urun >= 0 && urun < l.length ? l[urun] : const Omur(null, false);
}

/// Mesleğin herhangi bir ürünü soğuk zincir istiyor mu.
bool sogukUrunVar(Meslek m) => [for (var i = 0; i < urunSayisi; i++) urunOmru(m, i)].any((o) => o.soguk);

/// Dükkan dolabında ve rafında mal bu kat daha uzun dayanır; yoksa ekmek birkaç
/// dakikada bozulur ve oyuncu sürekli sipariş vermek zorunda kalır.
const dukkanOmurKati = 8.0;

/// Ürünün bulunduğu yerde ömrünün ne hızla eridiği (1: normal).
/// Dükkanlarda dolap vardır. Soğuk hava deposu ömrü uzatır; normal depo ve soğutmasız
/// araç soğuk ürünü hızla bozar.
double omurCarpani(Omur o, {required bool sogukOrtam, bool dukkan = false}) {
  if (!o.bozulur) return 1;
  if (dukkan) return dukkanOmurKati;
  if (sogukOrtam) return 1.6;
  return o.soguk ? 0.4 : 1;
}

// --- Partiler ---

double _temiz(double x) => (x - x.roundToDouble()).abs() < 1e-6 ? x.roundToDouble() : x;

/// Aynı gün, aynı kalitede gelen mal. Miktar sektör birimiyle (ör. "ürün", "porsiyon").
class Parti {
  final int urun, kalite;

  /// Birim maliyet: alış + nakliye, KDV hariç.
  double miktar, maliyet;

  /// Kalan ömrün oranı (1 taze, 0 bozuldu). Bozulmayan üründe hep 1.
  double tazelik;

  /// Stoğa giriş günü (bekleme süresi buradan hesaplanır).
  int gun;
  Parti(this.urun, this.miktar, this.maliyet, {this.kalite = 1, this.gun = 0, this.tazelik = 1});

  Parti bol(double m) => Parti(urun, m, maliyet, kalite: kalite, gun: gun, tazelik: tazelik);

  List<num> toJson() => [urun, (miktar * 100).round() / 100, (maliyet * 100).round() / 100, kalite, gun, (tazelik * 1000).round()];

  factory Parti.fromJson(List<dynamic> j) => Parti((j[0] as num).toInt(), (j[1] as num).toDouble(), (j[2] as num).toDouble(),
      kalite: (j[3] as num).toInt().clamp(0, 2), gun: (j[4] as num).toInt(), tazelik: ((j[5] as num).toDouble() / 1000).clamp(0.0, 1.0));
}

/// Bozulan ya da hasar gören mal.
class Fire {
  final int urun;
  final double miktar, deger;
  const Fire(this.urun, this.miktar, this.deger);
}

/// Bir yerin (dükkan, depo, sevkiyat) ürün kırılımı.
class Stok {
  final List<Parti> partiler;
  Stok([List<Parti>? p]) : partiler = p ?? [];

  /// Aynı ürün ve kalitede en fazla bu kadar parti tutulur (kayıt küçük kalsın).
  static const enFazlaParti = 2;

  bool get bos => partiler.isEmpty;
  double get toplam => _temiz(partiler.fold(0.0, (t, p) => t + p.miktar));
  double get deger => partiler.fold(0.0, (t, p) => t + p.miktar * p.maliyet);
  double get ortMaliyet {
    final t = toplam;
    return t <= 0 ? 0 : deger / t;
  }

  Iterable<Parti> _u(int urun) => partiler.where((p) => p.urun == urun);
  double miktar(int urun) => _temiz(_u(urun).fold(0.0, (t, p) => t + p.miktar));
  Set<int> get urunler => {for (final p in partiler) p.urun};

  double maliyet(int urun) {
    var a = 0.0, d = 0.0;
    for (final p in _u(urun)) {
      a += p.miktar;
      d += p.miktar * p.maliyet;
    }
    return a <= 0 ? 0 : d / a;
  }

  /// Ortalama kalite (0 ekonomik, 2 premium); ürün yoksa standart.
  double kalite(int urun) {
    var a = 0.0, k = 0.0;
    for (final p in _u(urun)) {
      a += p.miktar;
      k += p.miktar * p.kalite;
    }
    return a <= 0 ? 1 : k / a;
  }

  /// Miktara göre ağırlıklı bekleme süresi (gün).
  double yas(int urun, int bugun) {
    var a = 0.0, y = 0.0;
    for (final p in _u(urun)) {
      a += p.miktar;
      y += p.miktar * max(0, bugun - p.gun);
    }
    return a <= 0 ? 0 : y / a;
  }

  /// En bayat partinin tazeliği (ürün yoksa 1).
  double tazelik(int urun) => _u(urun).fold(1.0, (t, p) => min(t, p.tazelik));

  /// Partiyi ekler; aynı ürün ve kalitede benzer bir parti varsa birleştirir.
  void ekle(Parti p) {
    if (p.miktar <= 1e-9) return;
    for (final x in partiler) {
      if (x.urun == p.urun && x.kalite == p.kalite && (x.gun - p.gun).abs() <= 1 && (x.tazelik - p.tazelik).abs() < 0.05) {
        _birlestir(x, p);
        return;
      }
    }
    partiler.add(p);
    final ayni = partiler.where((x) => x.urun == p.urun && x.kalite == p.kalite).toList();
    if (ayni.length > enFazlaParti) {
      // En yeni iki parti birleşir; en eskisi ayrı kalır ki önce o satılsın.
      ayni.sort((a, b) => a.tazelik != b.tazelik ? a.tazelik.compareTo(b.tazelik) : a.gun.compareTo(b.gun));
      final a = ayni[ayni.length - 2], b = ayni.last;
      partiler.remove(b);
      _birlestir(a, b);
    }
  }

  static void _birlestir(Parti a, Parti b) {
    final t = a.miktar + b.miktar;
    if (t <= 0) return;
    a.maliyet = (a.miktar * a.maliyet + b.miktar * b.maliyet) / t;
    a.tazelik = min(a.tazelik, b.tazelik) * 0.5 + (a.miktar * a.tazelik + b.miktar * b.tazelik) / t * 0.5;
    a.gun = ((a.miktar * a.gun + b.miktar * b.gun) / t).round();
    a.miktar = t;
  }

  /// Bir üründen en bayat partiden başlayarak alır; alınan parçaları döndürür.
  List<Parti> cek(int urun, double adet) {
    final l = _u(urun).toList()..sort((a, b) => a.tazelik != b.tazelik ? a.tazelik.compareTo(b.tazelik) : a.gun.compareTo(b.gun));
    final sonuc = <Parti>[];
    var kalan = adet;
    for (final p in l) {
      if (kalan <= 1e-9) break;
      final al = min(kalan, p.miktar);
      sonuc.add(p.bol(al));
      p.miktar -= al;
      kalan -= al;
      if (p.miktar <= 1e-6) partiler.remove(p);
    }
    return sonuc;
  }

  /// Toplam [adet] kadar malı ürünlere ağırlığa göre paylaştırarak alır. Bir ürün yetmezse
  /// kalanı diğerlerinden tamamlanır. [agirlik] boşsa ya da sıfırsa eldeki miktara göre paylaşır.
  /// [izinli] verilirse yalnızca o ürünlerden alınır (ör. rafta duranlar).
  List<Parti> cekKarisik(double adet, Map<int, double> agirlik, {Set<int>? izinli}) {
    final sonuc = <Parti>[];
    var kalan = adet;
    for (var tur = 0; tur < 4 && kalan > 1e-6; tur++) {
      final mevcut = {
        for (final u in urunler)
          if (izinli == null || izinli.contains(u)) u: miktar(u)
      }..removeWhere((_, v) => v <= 1e-9);
      if (mevcut.isEmpty) break;
      var w = {for (final u in mevcut.keys) u: max(0.0, agirlik[u] ?? 0)};
      if (w.values.fold(0.0, (t, x) => t + x) <= 0) w = Map.of(mevcut);
      final tw = w.values.fold(0.0, (t, x) => t + x);
      var alinan = 0.0;
      for (final e in w.entries) {
        final pay = min(mevcut[e.key]!, kalan * e.value / tw);
        if (pay <= 1e-9) continue;
        final l = cek(e.key, pay);
        sonuc.addAll(l);
        alinan += l.fold(0.0, (t, p) => t + p.miktar);
      }
      kalan -= alinan;
      // Ağırlığı olan ürünler bittiyse kalanı eldekilerden al.
      if (alinan <= 1e-9) agirlik = const {};
    }
    return sonuc;
  }

  /// Toplamı [hedef]e eşitler: fazlası en çok olan partilerden düşülür, eksik varsa
  /// [urunler]e eşit paylaştırılır (eski kayıtlar ve doğrudan stok değişiklikleri için).
  void esitle(double hedef, double maliyet, List<int> urunler, int gun) {
    hedef = max(0, hedef);
    var fark = hedef - toplam;
    if (fark.abs() < 1e-6) return;
    if (hedef <= 1e-6) {
      partiler.clear();
      return;
    }
    if (fark < 0) {
      // Önce bütün partilerden oransal azalt.
      final oran = hedef / (hedef - fark);
      for (final p in partiler) {
        p.miktar *= oran;
      }
      partiler.removeWhere((p) => p.miktar <= 1e-6);
    } else if (partiler.isNotEmpty && fark < 1) {
      // Yuvarlama farkı: en büyük partiye eklenir.
      partiler.reduce((a, b) => a.miktar >= b.miktar ? a : b).miktar += fark;
    } else {
      final l = urunler.isEmpty ? [0] : urunler;
      for (final u in l) {
        ekle(Parti(u, fark / l.length, maliyet, gun: gun));
      }
    }
    fark = hedef - toplam;
    if (fark.abs() >= 1e-9 && partiler.isNotEmpty) {
      partiler.reduce((a, b) => a.miktar >= b.miktar ? a : b).miktar += fark;
    }
  }

  /// Bir gün geçer: bozulabilir ürünlerin ömrü azalır, ömrü biten parti fire olur.
  List<Fire> gunGecti(Omur Function(int urun) omur, double Function(Omur o) carpan) {
    final fire = <Fire>[];
    for (final p in [...partiler]) {
      final o = omur(p.urun);
      if (!o.bozulur) continue;
      p.tazelik -= 1 / (o.gun! * carpan(o));
      if (p.tazelik <= 1e-6) {
        fire.add(Fire(p.urun, p.miktar, p.miktar * p.maliyet));
        partiler.remove(p);
      }
    }
    return fire;
  }

  /// Yoldaki mal için: ömür gün kadar azalır ama yol bitene kadar fire yazılmaz.
  void yaslan(Omur Function(int urun) omur, double Function(Omur o) carpan) {
    for (final p in partiler) {
      final o = omur(p.urun);
      if (o.bozulur) p.tazelik = max(0, p.tazelik - 1 / (o.gun! * carpan(o)));
    }
  }

  List<List<num>> toJson() => [for (final p in partiler) p.toJson()];
  factory Stok.fromJson(dynamic j) {
    final s = Stok();
    if (j is List) {
      for (final x in j) {
        try {
          final p = Parti.fromJson(x as List);
          if (p.miktar > 0 && p.urun >= 0 && p.urun < urunSayisi) s.partiler.add(p);
        } catch (_) {
          // Bozuk parti atlanır; toplam Sube.stok ile yeniden eşitlenir.
        }
      }
    }
    return s;
  }
}

// --- Stok kuralları ---

/// Şubeye özel ürün kuralı (adet). Zincir kuralını ezer.
class StokAyari {
  double min, max;

  /// Tercih edilen tedarikçi (null: en ucuz) ve vade (gün).
  String? firma;
  int vade;
  StokAyari(this.min, this.max, {this.firma, this.vade = 0});

  List<dynamic> toJson() => [min.round(), max.round(), firma, vade];
  factory StokAyari.fromJson(List<dynamic> j) =>
      StokAyari((j[0] as num).toDouble(), (j[1] as num).toDouble(), firma: j[2] as String?, vade: (j[3] as num?)?.toInt() ?? 0);
}

/// Zincirin bütün şubelerine uygulanan ürün kuralı: satış günü cinsinden.
class UrunKurali {
  double minGun, maxGun;
  String? firma;
  int vade;
  UrunKurali(this.minGun, this.maxGun, {this.firma, this.vade = 0});

  List<dynamic> toJson() => [minGun, maxGun, firma, vade];
  factory UrunKurali.fromJson(List<dynamic> j) =>
      UrunKurali((j[0] as num).toDouble(), (j[1] as num).toDouble(), firma: j[2] as String?, vade: (j[3] as num?)?.toInt() ?? 0);
}

/// Bir zincirin toplu yönetim ayarları.
class ZincirAyari {
  final Map<int, UrunKurali> urunler;
  ZincirAyari([Map<int, UrunKurali>? u]) : urunler = u ?? {};

  Map<String, dynamic> toJson() => {for (final e in urunler.entries) '${e.key}': e.value.toJson()};
  factory ZincirAyari.fromJson(Map<String, dynamic> j) =>
      ZincirAyari({for (final e in j.entries) int.parse(e.key): UrunKurali.fromJson(e.value as List)});
}

// --- Satış istatistikleri ---

/// Bir ürünün bu ay ve geçen ayki satışı, kârı ve firesi.
class UrunIstatistik {
  double adet, ciro, kar, fire;
  double gAdet, gCiro, gKar, gFire;

  /// Son satıldığı gün (-1: hiç satılmadı).
  int sonSatis;
  UrunIstatistik({this.adet = 0, this.ciro = 0, this.kar = 0, this.fire = 0, this.gAdet = 0, this.gCiro = 0, this.gKar = 0, this.gFire = 0, this.sonSatis = -1});

  /// Yaklaşık son 30 gün: bu ay + geçen ayın henüz düşmemiş kısmı.
  double son30(double bu, double gecen, double ayOrani) => bu + gecen * (1 - ayOrani.clamp(0.0, 1.0));

  void ayKapat() {
    gAdet = adet;
    gCiro = ciro;
    gKar = kar;
    gFire = fire;
    adet = ciro = kar = fire = 0;
  }

  List<num> toJson() => [for (final v in [adet, ciro, kar, fire, gAdet, gCiro, gKar, gFire]) (v * 10).round() / 10, sonSatis];
  factory UrunIstatistik.fromJson(List<dynamic> j) {
    double d(int i) => i < j.length ? (j[i] as num).toDouble() : 0;
    return UrunIstatistik(
        adet: d(0), ciro: d(1), kar: d(2), fire: d(3), gAdet: d(4), gCiro: d(5), gKar: d(6), gFire: d(7), sonSatis: j.length > 8 ? (j[8] as num).toInt() : -1);
  }
}

/// Raporda bir ürünün özeti (bir şube ya da bütün zincir).
class UrunRaporu {
  final Meslek meslek;
  final int urun;
  double adet = 0, ciro = 0, kar = 0, fire = 0, stok = 0, stokDegeri = 0, yasToplam = 0;
  int sonSatis = -1, subeSayisi = 0;
  UrunRaporu(this.meslek, this.urun);

  RafUrunu get bilgi => urunleri(meslek)[urun];

  /// Stoktaki malın ortalama bekleme süresi (gün).
  double get ortYas => stok <= 0 ? 0 : yasToplam / stok;
  double get marj => ciro <= 0 ? 0 : kar / ciro;
}
