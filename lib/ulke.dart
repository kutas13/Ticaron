// Ülkeler: Türkiye (ana şirket) ve açılabilen yabancı pazarlar (şimdilik Almanya).
//
// Oyun mantığı tek bir ülkenin illeriyle çalışır. Yabancı şirket ayrı bir Oyun nesnesidir; onu
// işletirken ya da ekranda gösterirken [ulkeBaglami] o ülkeye çevrilir. Böylece [iller], il verileri,
// harita ve para biçimi (₺ / €) kendiliğinden o ülkeninki olur.
import 'data.dart';
import 'provinces.dart';

/// Şu an işlenen ya da ekranda olan ülke ('TR', 'DE').
String ulkeBaglami = 'TR';

/// [f]'yi [kod] ülkesi bağlamında çalıştırır; bitince eski bağlama döner.
T ulkedeCalis<T>(String kod, T Function() f) {
  final onceki = ulkeBaglami;
  ulkeBaglami = kod;
  try {
    return f();
  } finally {
    ulkeBaglami = onceki;
  }
}

/// Açılabilen bir ülke pazarı.
class PazarUlkesi {
  final String kod, ad, bayrak, para, paraSimgesi;

  /// Açılış için gereken en düşük patron seviyesi ve ana şirket değeri (TL).
  final int seviye;
  final double deger;

  /// Açılış bedeli (TL): lisans, şirket kuruluşu ve ilk dükkan.
  final double bedel;

  /// Kurumlar vergisi oranı (kârdan).
  final double vergi;

  /// Ülkeler arası transfer masrafı (tutarın oranı).
  final double transferMasrafi;
  const PazarUlkesi(this.kod, this.ad, this.bayrak, this.para, this.paraSimgesi,
      {required this.seviye, required this.deger, required this.bedel, required this.vergi, required this.transferMasrafi});
}

const turkiyePazari = PazarUlkesi('TR', 'Türkiye', '🇹🇷', 'TRY', '₺', seviye: 1, deger: 0, bedel: 0, vergi: 0.20, transferMasrafi: 0);
const almanyaPazari =
    PazarUlkesi('DE', 'Almanya', '🇩🇪', 'EUR', '€', seviye: 10, deger: 20000000, bedel: 12000000, vergi: 0.30, transferMasrafi: 0.015);

/// Oyunda açılabilen ülkeler (Türkiye her zaman açık).
const pazarUlkeleri = [turkiyePazari, almanyaPazari];

PazarUlkesi pazarUlkesi(String kod) => pazarUlkeleri.firstWhere((u) => u.kod == kod, orElse: () => turkiyePazari);

/// Bölge (il / şehir) kodundan ülke.
String bolgeUlkesi(int plaka) => plaka > 100 ? 'DE' : 'TR';

/// Almanya'nın büyük şehirleri (kod 101-127). Haritada her şehrin bölgesi, kendi eyaleti içinde en yakın şehre göre ayrılır.
const almanyaIlleri = <Il>[
  Il(101, 'Berlin', 52.52, 13.405),
  Il(102, 'Hamburg', 53.55, 9.99),
  Il(103, 'Münih', 48.137, 11.575),
  Il(104, 'Köln', 50.94, 6.96),
  Il(105, 'Frankfurt', 50.11, 8.68),
  Il(106, 'Stuttgart', 48.78, 9.18),
  Il(107, 'Düsseldorf', 51.23, 6.78),
  Il(108, 'Dortmund', 51.51, 7.47),
  Il(109, 'Leipzig', 51.34, 12.37),
  Il(110, 'Bremen', 53.08, 8.8),
  Il(111, 'Dresden', 51.05, 13.74),
  Il(112, 'Hannover', 52.37, 9.73),
  Il(113, 'Nürnberg', 49.45, 11.08),
  Il(114, 'Münster', 51.96, 7.63),
  Il(115, 'Karlsruhe', 49.01, 8.4),
  Il(116, 'Augsburg', 48.37, 10.9),
  Il(117, 'Freiburg', 47.99, 7.85),
  Il(118, 'Kiel', 54.32, 10.13),
  Il(119, 'Rostock', 54.09, 12.1),
  Il(120, 'Magdeburg', 52.13, 11.63),
  Il(121, 'Erfurt', 50.98, 11.03),
  Il(122, 'Mainz', 50.0, 8.27),
  Il(123, 'Saarbrücken', 49.24, 6.99),
  Il(124, 'Potsdam', 52.39, 13.06),
  Il(125, 'Kassel', 51.31, 9.48),
  Il(126, 'Braunschweig', 52.27, 10.52),
  Il(127, 'Würzburg', 49.79, 9.95),
];

/// Alman plaka kodları (almanyaIlleri sırasıyla).
const almanyaPlakaKodlari = ['B', 'HH', 'M', 'K', 'F', 'S', 'D', 'DO', 'L', 'HB', 'DD', 'H', 'N', 'MS', 'KA', 'A', 'FR', 'KI', 'HRO', 'MD', 'EF', 'MZ', 'SB', 'P', 'KS', 'BS', 'WÜ'];

/// Şehir verileri. Türkiye'ye göre müşteri ve alım gücü yüksek; kira, maaş ve rekabet çok daha yüksek.
/// Sütunlar [IlVerisi] ile aynı (kira ve maaş Türkiye ölçeğinde çarpan).
const almanyaVerileri = <IlVerisi>[
  IlVerisi(101, 3880, 1.59, 88, 4.10, 2.9, 85, 40, 5, 85, 'HOD', 96, 70000, 120000, 1.40, 2.0, 'tk1.4 md1.3 fn1.1'),
  IlVerisi(102, 1910, 1.62, 97, 4.32, 3.1, 70, 70, 5, 98, 'LHOD', 96, 78000, 135000, 1.48, 1.3, 'fn1.3 md1.2'),
  IlVerisi(103, 5500, 1.52, 95, 3.89, 3.0, 70, 90, 25, 80, 'HOD', 89, 56000, 110000, 1.44, 1.6, 'fn1.3 tk1.3 ot1.2'),
  IlVerisi(104, 5200, 1.44, 88, 3.24, 2.9, 40, 90, 5, 92, 'LHOD', 90, 42000, 76000, 1.38, 1.0, 'md1.3'),
  IlVerisi(105, 4800, 1.46, 94, 3.56, 3.0, 40, 75, 5, 90, 'HOD', 86, 50000, 92000, 1.42, 1.2, 'fn1.6'),
  IlVerisi(106, 5300, 1.49, 94, 3.67, 3.0, 45, 95, 10, 80, 'HOD', 89, 52000, 98000, 1.42, 1.4, 'ot1.5 tk1.2'),
  IlVerisi(107, 4600, 1.44, 88, 3.24, 2.9, 40, 90, 5, 92, 'LHOD', 90, 42000, 76000, 1.38, 1.0, 'md1.3 fn1.1'),
  IlVerisi(108, 5300, 1.44, 88, 3.24, 2.9, 40, 90, 5, 92, 'LHOD', 90, 42000, 76000, 1.38, 1.0, 'en1.3 sn1.2'),
  IlVerisi(109, 2000, 1.12, 80, 1.98, 2.6, 50, 70, 45, 70, 'HOD', 60, 24000, 50000, 1.30, 1.1, 'tr1.2'),
  IlVerisi(110, 690, 1.22, 84, 2.34, 2.8, 30, 70, 5, 90, 'LHOD', 66, 34000, 64000, 1.34, 0.9, ''),
  IlVerisi(111, 2090, 1.12, 80, 1.98, 2.6, 50, 70, 45, 70, 'HOD', 60, 24000, 50000, 1.30, 1.1, 'tk1.2'),
  IlVerisi(112, 4900, 1.29, 85, 2.70, 2.7, 45, 75, 45, 75, 'LHOD', 74, 30000, 60000, 1.34, 1.0, 'tr1.2'),
  IlVerisi(113, 3500, 1.45, 95, 3.24, 3.0, 70, 90, 55, 80, 'HOD', 79, 56000, 110000, 1.44, 1.6, 'tr1.1'),
  IlVerisi(114, 3040, 1.37, 88, 2.70, 2.9, 40, 90, 35, 92, 'LHOD', 80, 42000, 76000, 1.38, 1.0, ''),
  IlVerisi(115, 3200, 1.42, 94, 3.06, 3.0, 45, 95, 40, 80, 'HOD', 79, 52000, 98000, 1.42, 1.4, 'tk1.2'),
  IlVerisi(116, 2200, 1.45, 95, 3.24, 3.0, 70, 90, 55, 80, 'HOD', 79, 56000, 110000, 1.44, 1.6, 'sn1.1'),
  IlVerisi(117, 2780, 1.42, 94, 3.06, 3.0, 45, 95, 40, 80, 'HOD', 79, 52000, 98000, 1.42, 1.4, 'tz1.2'),
  IlVerisi(118, 2960, 1.15, 85, 2.25, 2.7, 70, 45, 65, 75, 'LHOD', 60, 32000, 64000, 1.34, 1.0, 'tz1.2'),
  IlVerisi(119, 1630, 1.02, 76, 1.80, 2.5, 75, 30, 70, 55, 'LHO', 49, 22000, 46000, 1.28, 0.8, 'tz1.3'),
  IlVerisi(120, 2190, 0.99, 76, 1.71, 2.5, 30, 60, 65, 60, 'HOD', 52, 18000, 40000, 1.26, 0.7, ''),
  IlVerisi(121, 2110, 0.99, 77, 1.71, 2.5, 40, 60, 55, 60, 'HOD', 52, 18000, 40000, 1.26, 0.7, ''),
  IlVerisi(122, 4160, 1.22, 86, 2.59, 2.7, 50, 70, 25, 70, 'HOD', 72, 28000, 56000, 1.34, 0.9, ''),
  IlVerisi(123, 990, 1.05, 80, 1.89, 2.6, 25, 70, 20, 60, 'HOD', 54, 22000, 44000, 1.30, 0.6, 'ot1.2'),
  IlVerisi(124, 2580, 1.12, 80, 1.98, 2.6, 35, 50, 65, 65, 'HOD', 56, 26000, 52000, 1.30, 1.2, 'tr1.2 en1.3'),
  IlVerisi(125, 1590, 1.39, 94, 2.97, 3.0, 40, 75, 35, 90, 'HOD', 76, 50000, 92000, 1.42, 1.2, ''),
  IlVerisi(126, 3240, 1.22, 85, 2.25, 2.7, 45, 75, 75, 75, 'LHOD', 64, 30000, 60000, 1.34, 1.0, 'ot1.3'),
  IlVerisi(127, 2170, 1.45, 95, 3.24, 3.0, 70, 90, 55, 80, 'HOD', 79, 56000, 110000, 1.44, 1.6, ''),
];
