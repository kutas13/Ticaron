// G06: Türkiye ekonomisi. 81 ilin her biri için ayrı veri satırı (kurgusal oyun verisi, gerçek
// coğrafi ve ekonomik yapıya uygun) ve bundan türeyen çarpanlar. Il.talep, Il.kira ve Il.buyukluk
// bu tablodan gelir. Oyun içi zamanla değişen kısım (ekonomik büyüme) lib/provinces_ops.dart'ta.
import 'dart:math';

import 'data.dart';
import 'ulke.dart';

/// Bir ilin sabit ekonomik profili.
class IlVerisi {
  final int plaka;

  /// Bin kişi.
  final int nufusBin;

  /// Müşteri potansiyeli çarpanı (ülke ortalaması yaklaşık 1,05).
  final double musteri;

  /// Alım gücü, 0-100.
  final int alimGucu;

  /// Kira çarpanı (ülke ortalaması yaklaşık 0,8; İstanbul 2,4).
  final double kira;

  /// Çalışan maaş seviyesi çarpanı (ülke ortalaması yaklaşık 0,97).
  final double maas;

  /// Turizm, sanayi, tarım kapasitesi ve lojistik avantajı, 0-100.
  final int turizm, sanayi, tarim, lojistik;

  /// Altyapı harfleri: L liman, H havalimanı, O otoyol kavşağı, D demiryolu hattı.
  final String altyapi;

  /// Rekabet yoğunluğu, 0-100.
  final int rekabet;

  /// TL/m² (oyun başındaki fiyatlarla): arsa ve konut.
  final int arsa, gayrimenkul;

  /// Bölgesel piyasa fiyat seviyesi (1: ülke ortalaması).
  final double fiyatSeviyesi;

  /// Yıllık reel büyüme, yüzde. Oyunda yavaşça değişir (Oyun.ilBuyumeOrani).
  final double buyume;

  /// Sektöre özel ek çarpanlar: iki harfli sektör kodu ve çarpan ("tr1.2 sn1.1").
  final String ozel;
  const IlVerisi(this.plaka, this.nufusBin, this.musteri, this.alimGucu, this.kira, this.maas, this.turizm, this.sanayi, this.tarim,
      this.lojistik, this.altyapi, this.rekabet, this.arsa, this.gayrimenkul, this.fiyatSeviyesi, this.buyume, this.ozel);

  bool get liman => altyapi.contains('L');
  bool get havalimani => altyapi.contains('H');
  bool get otoyol => altyapi.contains('O');
  bool get demiryolu => altyapi.contains('D');
}

/// 81 il, plaka sırasıyla.
const ilVerileri = <IlVerisi>[
  IlVerisi(1, 2274, 1.20, 52, 0.95, 0.97, 25, 60, 80, 78, 'LHO', 60, 9100, 30300, 1.01, 3.6, 'tr1.1'),
  IlVerisi(2, 604, 0.99, 34, 0.58, 0.92, 20, 25, 55, 30, 'H', 28, 4800, 25900, 0.97, 3.2, ''),
  IlVerisi(3, 747, 1.04, 44, 0.66, 0.94, 40, 45, 70, 40, 'O', 32, 5600, 26400, 0.98, 3.4, 'tz1.1'),
  IlVerisi(4, 510, 0.94, 28, 0.50, 0.90, 10, 8, 45, 20, 'H', 20, 3600, 25300, 0.96, 2.6, ''),
  IlVerisi(5, 337, 0.98, 40, 0.58, 0.92, 20, 30, 60, 22, 'O', 25, 4500, 25900, 0.97, 3.0, ''),
  IlVerisi(6, 5803, 1.42, 85, 2.00, 1.17, 25, 65, 15, 85, 'HOD', 78, 20300, 50600, 1.07, 3.6, 'fn1.2 eg1.3 tk1.2 sg1.2'),
  IlVerisi(7, 2696, 1.26, 72, 1.60, 1.12, 98, 30, 45, 80, 'LHO', 80, 16800, 48400, 1.06, 5.0, 'md1.1'),
  IlVerisi(8, 169, 0.94, 36, 0.55, 0.94, 25, 10, 25, 25, 'L', 15, 4200, 25900, 0.97, 2.8, 'en1.5'),
  IlVerisi(9, 1161, 1.10, 52, 0.85, 0.97, 55, 30, 70, 45, 'HO', 42, 7700, 30300, 1.01, 3.8, ''),
  IlVerisi(10, 1273, 1.10, 52, 0.82, 0.97, 55, 40, 70, 40, 'LO', 40, 7300, 29700, 1.00, 3.8, ''),
  IlVerisi(11, 223, 0.98, 50, 0.62, 0.97, 15, 60, 30, 45, 'O', 22, 5000, 27500, 0.99, 3.4, ''),
  IlVerisi(12, 283, 0.94, 28, 0.50, 0.90, 10, 8, 40, 15, '', 18, 3500, 25300, 0.96, 2.4, ''),
  IlVerisi(13, 351, 0.94, 28, 0.50, 0.90, 12, 10, 35, 15, '', 18, 3500, 25300, 0.96, 2.6, ''),
  IlVerisi(14, 322, 1.02, 62, 0.80, 1.02, 55, 40, 30, 60, 'O', 28, 6700, 29200, 1.01, 3.6, ''),
  IlVerisi(15, 273, 0.98, 44, 0.58, 0.92, 25, 30, 55, 28, 'O', 20, 4500, 26400, 0.97, 3.2, ''),
  IlVerisi(16, 3214, 1.26, 72, 1.30, 1.12, 35, 92, 55, 75, 'LHO', 70, 11900, 38000, 1.04, 3.8, 'ot1.5'),
  IlVerisi(17, 570, 1.04, 56, 0.85, 0.99, 65, 30, 55, 60, 'LHO', 30, 7700, 30800, 1.01, 3.9, 'en1.1'),
  IlVerisi(18, 195, 0.96, 40, 0.56, 0.92, 8, 25, 55, 22, 'O', 15, 3900, 25300, 0.96, 3.0, ''),
  IlVerisi(19, 527, 1.02, 42, 0.62, 0.94, 10, 55, 62, 28, 'O', 28, 4600, 26200, 0.97, 3.4, ''),
  IlVerisi(20, 1062, 1.14, 58, 0.95, 1.02, 45, 75, 40, 52, 'HO', 45, 8100, 31400, 1.01, 4.0, 'sn1.2'),
  IlVerisi(21, 1818, 1.14, 38, 0.85, 0.94, 28, 30, 55, 52, 'HO', 50, 5900, 27500, 0.98, 3.4, ''),
  IlVerisi(22, 417, 1.02, 50, 0.72, 0.96, 30, 35, 62, 70, 'O', 28, 5300, 28100, 1.00, 3.4, ''),
  IlVerisi(23, 587, 1.02, 40, 0.66, 0.94, 12, 40, 35, 30, 'H', 30, 4600, 26400, 0.97, 3.2, ''),
  IlVerisi(24, 238, 0.96, 34, 0.56, 0.92, 15, 20, 40, 25, 'HO', 18, 3900, 25500, 0.96, 3.0, ''),
  IlVerisi(25, 749, 1.06, 38, 0.72, 0.94, 40, 25, 35, 35, 'HO', 32, 4800, 26400, 0.97, 3.2, ''),
  IlVerisi(26, 914, 1.14, 66, 1.00, 1.04, 20, 70, 40, 62, 'HOD', 42, 8400, 32500, 1.02, 4.0, 'tk1.2 eg1.2'),
  IlVerisi(27, 2154, 1.20, 50, 1.00, 1.00, 30, 95, 35, 78, 'HOD', 62, 9800, 33000, 1.01, 5.0, 'sn1.3 ym1.1'),
  IlVerisi(28, 453, 0.98, 42, 0.56, 0.94, 25, 15, 70, 28, 'L', 20, 4500, 26000, 0.97, 2.8, ''),
  IlVerisi(29, 140, 0.94, 34, 0.50, 0.92, 15, 8, 35, 18, '', 10, 3500, 25300, 0.96, 2.6, ''),
  IlVerisi(30, 280, 0.94, 25, 0.50, 0.90, 10, 5, 25, 20, 'H', 15, 3400, 25300, 0.96, 2.0, ''),
  IlVerisi(31, 1544, 1.10, 44, 0.80, 0.96, 40, 62, 65, 78, 'LHO', 45, 6700, 28600, 0.99, 4.2, ''),
  IlVerisi(32, 445, 1.00, 48, 0.65, 0.94, 30, 30, 62, 35, 'HO', 24, 4800, 26600, 0.98, 3.4, ''),
  IlVerisi(33, 1938, 1.16, 54, 1.05, 1.00, 45, 65, 70, 90, 'LHO', 58, 9100, 31900, 1.02, 4.4, 'en1.2'),
  IlVerisi(34, 15900, 1.58, 90, 2.40, 1.22, 85, 80, 3, 95, 'LHOD', 92, 30800, 60500, 1.09, 3.8, 'fn1.5 md1.3 tk1.3 pk1.1'),
  IlVerisi(35, 4479, 1.38, 80, 1.90, 1.14, 75, 40, 92, 40, 'LHOD', 76, 15400, 44000, 1.07, 4.0, 'tk1.1'),
  IlVerisi(36, 275, 0.94, 28, 0.50, 0.90, 20, 8, 35, 25, 'H', 12, 3400, 25300, 0.95, 2.4, ''),
  IlVerisi(37, 380, 0.98, 42, 0.58, 0.92, 25, 15, 45, 25, '', 15, 4200, 25900, 0.96, 3.0, ''),
  IlVerisi(38, 1445, 1.16, 58, 0.98, 1.02, 30, 85, 45, 62, 'HOD', 48, 8400, 32500, 1.01, 4.2, 'sn1.1'),
  IlVerisi(39, 366, 1.00, 52, 0.70, 0.99, 15, 60, 65, 62, 'O', 22, 6300, 29700, 1.00, 3.8, ''),
  IlVerisi(40, 245, 0.96, 40, 0.58, 0.92, 25, 15, 65, 25, '', 15, 4100, 25500, 0.96, 3.0, ''),
  IlVerisi(41, 2102, 1.22, 82, 1.30, 1.15, 28, 98, 25, 92, 'LHOD', 62, 13300, 38500, 1.05, 4.2, 'en1.2 ot1.2'),
  IlVerisi(42, 2330, 1.20, 52, 0.95, 0.98, 25, 70, 98, 60, 'HOD', 45, 7300, 30300, 0.99, 4.4, 'tr1.2'),
  IlVerisi(43, 579, 1.00, 44, 0.62, 0.94, 25, 55, 40, 40, 'OD', 22, 4800, 26400, 0.97, 3.2, 'en1.2'),
  IlVerisi(44, 812, 1.06, 40, 0.72, 0.94, 15, 40, 70, 38, 'HO', 32, 5000, 26700, 0.98, 3.2, ''),
  IlVerisi(45, 1470, 1.12, 52, 0.88, 1.02, 28, 80, 70, 62, 'OD', 42, 7300, 29700, 1.00, 4.0, ''),
  IlVerisi(46, 1177, 1.10, 40, 0.78, 0.96, 25, 65, 50, 45, 'O', 40, 6000, 28100, 0.98, 3.8, ''),
  IlVerisi(47, 870, 1.02, 32, 0.70, 0.92, 45, 20, 55, 40, 'H', 30, 4600, 26400, 0.96, 3.4, ''),
  IlVerisi(48, 1049, 1.14, 76, 1.35, 1.06, 95, 20, 35, 70, 'LH', 50, 14000, 41800, 1.07, 4.4, ''),
  IlVerisi(49, 400, 0.94, 26, 0.50, 0.90, 8, 8, 55, 18, '', 15, 3400, 25300, 0.95, 2.4, ''),
  IlVerisi(50, 307, 1.00, 52, 0.75, 0.94, 85, 10, 30, 38, 'H', 28, 5900, 27500, 1.01, 4.0, ''),
  IlVerisi(51, 365, 0.98, 40, 0.58, 0.92, 15, 30, 65, 40, 'O', 18, 4100, 25600, 0.97, 3.2, ''),
  IlVerisi(52, 760, 1.02, 42, 0.62, 0.94, 30, 20, 70, 38, 'LH', 25, 4600, 26200, 0.97, 3.0, ''),
  IlVerisi(53, 345, 1.00, 44, 0.62, 0.94, 45, 15, 80, 40, 'LH', 20, 5000, 26400, 0.98, 3.2, 'tr1.1'),
  IlVerisi(54, 1087, 1.14, 60, 0.98, 1.04, 38, 78, 50, 70, 'OD', 42, 8100, 31400, 1.01, 4.0, 'ot1.1'),
  IlVerisi(55, 1368, 1.14, 52, 0.95, 1.00, 30, 42, 60, 78, 'LHOD', 48, 7400, 30300, 1.00, 3.9, ''),
  IlVerisi(56, 331, 0.94, 28, 0.50, 0.90, 10, 10, 45, 22, 'H', 15, 3400, 25300, 0.95, 2.4, ''),
  IlVerisi(57, 220, 0.98, 44, 0.58, 0.94, 40, 10, 35, 28, 'L', 12, 4200, 26000, 0.97, 3.0, ''),
  IlVerisi(58, 635, 1.02, 40, 0.66, 0.94, 18, 40, 50, 38, 'HOD', 28, 4300, 26200, 0.97, 3.2, ''),
  IlVerisi(59, 1167, 1.14, 66, 1.00, 1.08, 40, 88, 50, 82, 'LO', 45, 9800, 33600, 1.04, 4.4, 'sn1.1'),
  IlVerisi(60, 598, 1.00, 40, 0.60, 0.92, 20, 35, 65, 28, 'O', 22, 4300, 25900, 0.96, 3.0, ''),
  IlVerisi(61, 818, 1.10, 50, 0.82, 0.99, 60, 30, 55, 68, 'LH', 42, 6700, 29200, 1.01, 3.8, ''),
  IlVerisi(62, 84, 0.94, 32, 0.50, 0.90, 20, 5, 25, 12, '', 8, 3500, 25300, 0.95, 2.2, ''),
  IlVerisi(63, 2170, 1.12, 30, 0.72, 0.92, 40, 25, 85, 50, 'HO', 40, 5000, 26400, 0.96, 3.6, 'tr1.1'),
  IlVerisi(64, 371, 1.00, 48, 0.66, 0.96, 20, 60, 40, 35, 'O', 22, 4800, 26400, 0.98, 3.4, 'sn1.1'),
  IlVerisi(65, 1116, 1.06, 28, 0.60, 0.92, 35, 12, 35, 40, 'H', 34, 4200, 25900, 0.96, 2.6, ''),
  IlVerisi(66, 418, 0.96, 38, 0.56, 0.92, 12, 15, 70, 22, 'O', 12, 3800, 25300, 0.96, 2.8, ''),
  IlVerisi(67, 589, 1.02, 52, 0.72, 0.99, 25, 55, 15, 55, 'LH', 28, 5000, 26700, 0.99, 3.0, 'en1.6'),
  IlVerisi(68, 429, 0.98, 44, 0.60, 0.92, 25, 35, 80, 45, 'O', 20, 4200, 25700, 0.97, 3.6, ''),
  IlVerisi(69, 87, 0.94, 34, 0.50, 0.90, 8, 8, 30, 12, '', 6, 3400, 25300, 0.95, 2.6, ''),
  IlVerisi(70, 262, 0.98, 44, 0.60, 0.92, 15, 40, 75, 30, 'O', 18, 4200, 25700, 0.97, 3.8, ''),
  IlVerisi(71, 278, 0.98, 50, 0.62, 0.96, 5, 62, 30, 38, 'OD', 20, 4200, 26000, 0.98, 3.2, 'sn1.1'),
  IlVerisi(72, 620, 1.02, 30, 0.68, 0.94, 12, 40, 45, 32, 'H', 32, 4100, 25500, 0.96, 3.0, 'en1.5'),
  IlVerisi(73, 570, 0.96, 24, 0.50, 0.90, 8, 10, 30, 35, 'O', 18, 3400, 25300, 0.95, 2.8, ''),
  IlVerisi(74, 201, 0.98, 42, 0.58, 0.94, 22, 25, 35, 28, 'L', 12, 4200, 25900, 0.97, 3.0, ''),
  IlVerisi(75, 93, 0.94, 26, 0.50, 0.90, 10, 5, 45, 18, '', 6, 3400, 25300, 0.95, 2.4, ''),
  IlVerisi(76, 200, 0.96, 28, 0.50, 0.90, 8, 10, 60, 48, 'H', 14, 3400, 25300, 0.95, 3.0, ''),
  IlVerisi(77, 297, 1.06, 68, 0.95, 1.04, 40, 40, 25, 55, 'LO', 22, 9800, 33000, 1.04, 4.0, ''),
  IlVerisi(78, 252, 1.00, 48, 0.62, 0.99, 15, 68, 15, 32, 'O', 15, 4300, 26400, 0.98, 3.0, ''),
  IlVerisi(79, 148, 0.98, 34, 0.50, 0.90, 8, 25, 60, 40, 'O', 10, 3500, 25300, 0.96, 3.2, ''),
  IlVerisi(80, 559, 1.02, 38, 0.66, 0.94, 15, 55, 65, 52, 'O', 28, 4600, 26000, 0.97, 3.8, ''),
  IlVerisi(81, 413, 1.02, 52, 0.72, 0.99, 25, 55, 50, 50, 'O', 22, 4900, 26600, 0.99, 3.8, ''),
];

/// Sektör kodları, [sektorler] sırasıyla.
const _sektorKodlari = ['pk', 'ym', 'tr', 'hz', 'sn', 'ot', 'in', 'tk', 'sg', 'tz', 'eg', 'fn', 'md', 'en'];

// Sütunlar: turizm, sanayi, tarım, kentleşme, alım gücü, lojistik. Her sektör bu özelliklere farklı bağlıdır.
const _agirlik = <List<double>>[
  [0, 0, 0, .4, .3, 0], // perakende
  [.5, 0, 0, .3, .3, 0], // yeme içme
  [0, .1, 2.0, -.4, -.2, 0], // tarım
  [0, 0, 0, .4, .4, 0], // hizmet
  [0, 1.8, 0, .1, 0, .4], // sanayi
  [0, 1.0, 0, .3, .2, .3], // otomotiv
  [0, 0, 0, .4, .3, 0], // inşaat
  [0, .3, 0, .8, .8, 0], // teknoloji
  [0, 0, 0, .4, .2, 0], // sağlık
  [2.2, 0, 0, 0, .2, .1], // turizm
  [0, 0, 0, .5, .2, 0], // eğitim
  [0, 0, 0, 1.0, .8, .2], // finans
  [.5, 0, 0, .7, .5, 0], // medya
  [0, 1.0, .3, .1, 0, .5], // enerji
];
const _merkez = [.3, .45, .45, .4, .5, .45];

/// Her il ve sektör için talep çarpanı. Sektör başına ülke ortalaması yaklaşık 1'dir.
List<List<double>> _tabloKur(List<IlVerisi> veriler) {
  final t = <List<double>>[];
  for (final v in veriler) {
    final f = [v.turizm / 100, v.sanayi / 100, v.tarim / 100, min(1.0, sqrt(v.nufusBin / 6000)), v.alimGucu / 100, v.lojistik / 100];
    t.add([
      for (final w in _agirlik)
        (1 + 0.7 * [for (var i = 0; i < 6; i++) w[i] * (f[i] - _merkez[i])].fold(0.0, (a, b) => a + b)).clamp(0.55, 2.0).toDouble()
    ]);
  }
  for (var s = 0; s < _sektorKodlari.length; s++) {
    final ort = t.fold(0.0, (a, r) => a + r[s]) / t.length;
    for (var i = 0; i < t.length; i++) {
      var c = t[i][s] / ort;
      for (final o in veriler[i].ozel.split(' ')) {
        if (o.length > 2 && o.startsWith(_sektorKodlari[s])) c *= double.tryParse(o.substring(2)) ?? 1.0;
      }
      t[i][s] = c.clamp(0.5, 2.4).toDouble();
    }
  }
  return t;
}

final List<List<double>> _sektorTablosu = _tabloKur(ilVerileri);
final List<List<double>> _almanyaTablosu = _tabloKur(almanyaVerileri);

double _ort(double Function(IlVerisi) f) => ilVerileri.fold(0.0, (a, v) => a + f(v)) / ilVerileri.length;

// Ortalamalar Türkiye'ye göredir: Almanya'nın pahalı kirası ve yoğun rekabeti bu yüzden oyunda zorluk olarak hissedilir.
final double _ortKira = _ort((v) => v.kira);
final double _ortRekabet = _ort((v) => v.rekabet.toDouble());
final double _ortArsa = _ort((v) => v.arsa.toDouble());
final double _ortBuyume = _ort((v) => v.buyume);

/// Ülke ortalaması yıllık büyüme (yüzde); iller buna göre öne geçer ya da geride kalır.
double get ortalamaBuyume => _ortBuyume;

/// Aynı büyüklükteki illerin ortalama fiyat seviyesi (piyasa ekranı özeti).
double ortalamaFiyatSeviyesi(int buyukluk) {
  final l = [for (final il in iller) if (il.buyukluk == buyukluk) il.veri.fiyatSeviyesi];
  return l.fold(0.0, (a, b) => a + b) / l.length;
}

int sektorNo(Sektor s) => sektorler.indexWhere((x) => x.ad == s.ad);

/// 0-100 skorun etiketi.
String firsatEtiketi(double skor) => skor >= 62 ? 'Kârlı' : (skor <= 44 ? 'Zayıf' : 'Orta');

extension IlEkonomisi on Il {
  /// Bu ilde sektörün talep çarpanı (ülke ortalaması 1).
  double sektorTalebi(Sektor s) => plaka > 100 ? _almanyaTablosu[plaka - 101][sektorNo(s)] : _sektorTablosu[plaka - 1][sektorNo(s)];

  /// Çok rakip varsa talep paylaşılır: kalabalık ilde ~0,9, sakin ilde ~1,05.
  double get rekabetCarpani => 1 + 0.2 * (_ortRekabet - veri.rekabet) / 100;

  /// Kapasite oranları 0-1.
  double get turizmOrani => veri.turizm / 100;
  double get sanayiOrani => veri.sanayi / 100;
  double get tarimOrani => veri.tarim / 100;
  double get lojistikOrani => veri.lojistik / 100;

  /// Nakliyede iki ucun ortalaması: liman, havalimanı ve otoyolu iyi iller ucuz (0,94-1,06).
  double get nakliyeCarpani => 1.06 - 0.12 * lojistikOrani;

  /// Sanayi altyapısı güçlü ilde fabrika kurmak ucuzdur (OSB, hazır altyapı).
  double get fabrikaMaliyeti => 1.06 - 0.12 * sanayiOrani;

  /// Tarım verimi: yüksek kapasiteli ilde hasat fazla, düşükte az (0,8-1,2).
  double get tarimVerimi => 0.8 + 0.4 * tarimOrani;

  /// Arsa fiyatının kiraya göre ağırlığı (arsa pahalı ama kira ucuzsa büyür).
  double get arsaCarpani => pow((veri.arsa / _ortArsa) / (veri.kira / _ortKira), 0.5).clamp(0.7, 1.4).toDouble();

  /// Bu ilde sektörün kârlılık skoru 0-100: talep (müşteri, sektör, rekabet) ve kira yükü. 50 ortalama.
  double firsatSkoru(Sektor s, {double buyumeEndeksi = 1}) {
    final oran = talep * sektorTalebi(s) * rekabetCarpani * buyumeEndeksi / (0.5 + 0.5 * kira / _ortKira);
    return (50 * oran).clamp(5.0, 99.0).toDouble();
  }

  /// Sektörleri en kârlıdan en zayıfa sıralar.
  List<(Sektor, double)> firsatlar({double buyumeEndeksi = 1}) =>
      [for (final s in sektorler) (s, firsatSkoru(s, buyumeEndeksi: buyumeEndeksi))]..sort((a, b) => b.$2.compareTo(a.$2));

  /// Kısa uzmanlık etiketleri.
  List<String> get uzmanlik => [
        if (veri.turizm >= 60) 'Turizm',
        if (veri.sanayi >= 70) 'Sanayi',
        if (veri.tarim >= 70) 'Tarım',
        if (veri.lojistik >= 70) 'Lojistik',
        if (veri.nufusBin >= 3000) 'Ticaret ve finans',
        if (veri.alimGucu >= 75 && veri.nufusBin < 3000) 'Yüksek gelir',
        if (veri.ozel.contains('en1.5') || veri.ozel.contains('en1.6')) 'Enerji',
      ];
}
