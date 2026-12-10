// Ürün bazlı piyasa: arz, talep, fiyat geçmişi, fiyat hassasiyeti ve şehir farkları.
// Arayüzden ve Oyun sınıfından bağımsızdır.
import 'dart:math';

import 'data.dart';
import 'economy.dart';
import 'products.dart';

/// Bir üreticinin günlük üretimi: "Meslek:sıra" → adet. Oyuncunun fabrikaları ve ileride
/// yapay zekâ şirketleri aynı biçimle piyasa arzına bağlanır.
typedef ArzKaynagi = Map<String, double> Function();

/// Oyuncunun bugünkü üretimi ile ek kaynakların üretimini toplar.
Map<String, double> gunlukUretimArzi(Map<String, double> oyuncu, List<ArzKaynagi> ekler) {
  final t = Map<String, double>.of(oyuncu);
  for (final k in ekler) {
    for (final e in k().entries) {
      if (e.value > 0) t[e.key] = (t[e.key] ?? 0) + e.value;
    }
  }
  return t;
}

/// Günlük üretimin (palet) arz dengesine katkısı: hafif ve azalan getirili, en çok +0,25.
/// 10 palet/gün ≈ +0,04; 100 palet/gün ≈ +0,12.
double uretimArzKatkisi(double gunlukPalet) => gunlukPalet <= 0 ? 0 : min(0.25, 0.04 * log(1 + gunlukPalet / 5) / log(3));

/// Bir ürünün piyasa kaydının anahtarı: "Meslek:sıra".
String urunAnahtari(String meslekAdi, int urun) => '$meslekAdi:$urun';

/// Sektörün fiyat hassasiyeti: 1 standart, düşük değer temel ihtiyaç, yüksek değer lüks demektir.
const _sektorHassasiyeti = <String, double>{
  'Tarım ve hayvancılık': 0.75,
  'Yeme içme': 0.8,
  'Sağlık': 0.7,
  'Enerji ve maden': 0.7,
  'Eğitim': 0.85,
  'Perakende': 1.0,
  'Hizmet': 1.0,
  'Sanayi ve zanaat': 1.0,
  'Finans': 1.0,
  'Otomotiv ve ulaşım': 1.1,
  'İnşaat ve emlak': 1.1,
  'Teknoloji': 1.15,
  'Medya ve eğlence': 1.3,
  'Turizm': 1.35,
};

const _meslekHassasiyeti = <String, double>{
  'Bakkal': 0.8,
  'Manav': 0.85,
  'Fırın': 0.8,
  'Simitçi': 0.85,
  'Eczane': 0.85,
  'Tüpçü': 0.8,
  'Akaryakıt istasyonu': 0.85,
  'Kuyumcu': 1.5,
  'Butik': 1.25,
  'Oto galerici': 1.35,
  'Düğün salonu': 1.3,
  'Seyahat acentesi': 1.2,
  'Rent a car': 1.15,
  'Dondurmacı': 1.15,
  'Kafe': 1.1,
  'Pastane': 1.1,
  'Hediyelik eşyacı': 1.25,
  'Çiçekçi': 1.2,
  'Kamp alanı': 1.15,
  'Mimar': 1.15,
  'Güneş paneli kurulumu': 1.2,
};

final _hassasiyetOnbellegi = <String, double>{};

/// Ürünün fiyat hassasiyeti. Ekmek gibi temel ihtiyaçlar pahalansa da satılır,
/// lüks ürünler ise fiyat artınca hızla müşteri kaybeder. Meslek içinde pahalı ürün daha hassastır.
double fiyatHassasiyeti(Meslek m, int urun) => _hassasiyetOnbellegi.putIfAbsent(urunAnahtari(m.ad, urun), () {
      final l = urunleri(m);
      final fiyatlar = [for (final u in l) u.fiyat]..sort();
      final orta = fiyatlar[fiyatlar.length ~/ 2];
      final oran = orta <= 0 ? 1.0 : l[urun].fiyat / orta;
      final urunCarpani = pow(oran, 0.12).toDouble().clamp(0.85, 1.3).toDouble();
      final e = (_sektorHassasiyeti[m.sektor.ad] ?? 1.0) * (_meslekHassasiyeti[m.ad] ?? 1.0) * urunCarpani;
      return e.clamp(0.5, 1.8).toDouble();
    });

String hassasiyetAdi(double h) => h < 0.8 ? 'Temel ihtiyaç' : (h < 1.1 ? 'Standart' : (h < 1.35 ? 'İsteğe bağlı' : 'Lüks'));

/// İl büyüklüğüne göre (küçük, orta, büyükşehir) ortalama satış fiyatı çarpanı (eski sabit; il bazlı değer artık
/// lib/provinces.dart fiyatSeviyesi) ve üretim bölgesi farkı.
const kademeFiyatFarki = [0.96, 1.02, 1.07];
const uretimBolgesiFarki = 0.94;

/// Bir ildeki satış fiyatı çarpanı (ülke ortalaması yaklaşık 1): büyük şehirler pahalı,
/// ürünün üretildiği iller ucuzdur.
double ilFiyatFarki(Il il, Meslek m) {
  var c = il.veri.fiyatSeviyesi;
  if (uretimBolgeleri[m.ad]?.contains(il.plaka) ?? false) c *= uretimBolgesiFarki;
  return c;
}

/// Ürünün mevsime göre talebi: mevsimindeyse artar, karşı mevsimde düşer.
double urunMevsimTalebi(RafUrunu u, int mevsim) {
  final m = u.mevsim;
  if (m == null) return 1;
  if (m == mevsim) return 1.18;
  if ((m + 2) % 4 == mevsim) return 0.85;
  return 0.97;
}

const _abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

/// Bir ürünün piyasası: arz ve talep dengesinden günlük fiyat çarpanı çıkar.
class UrunPiyasasi {
  /// 1: denge. Talep arzdan fazlaysa fiyat yükselir.
  double arz, talep;

  /// Arz ve talepten doğan fiyat çarpanı (enflasyon hariç).
  double fiyat;

  /// Son 90 günün fiyat çarpanı, eskiden yeniye.
  final List<double> gecmis;

  UrunPiyasasi(this.arz, this.talep, this.fiyat, [List<double>? gecmis]) : gecmis = gecmis ?? [fiyat];

  factory UrunPiyasasi.yeni(Random r) {
    final f = (1 + normal(r) * 0.025).clamp(0.94, 1.06).toDouble();
    return UrunPiyasasi(1, pow(f, 1 / 0.6).toDouble(), f);
  }

  /// Arz ve talep dengesinin gösterdiği fiyat.
  double get hedefFiyat => pow(talep / arz, 0.6).toDouble().clamp(0.7, 1.45).toDouble();

  /// Tedarikçinin toptan fiyatına yansıyan etki: arz azalınca mal pahalıya gelir.
  double get alisCarpani => pow(1 / arz, 0.5).toDouble().clamp(0.8, 1.3).toDouble();

  /// Pozitifse fiyat yükselmeye, negatifse düşmeye meyillidir.
  double get egilim => hedefFiyat - fiyat;

  /// Son [gun] günlük değişim oranı (0,05: %5 arttı).
  double degisim(int gun) {
    if (gecmis.length < 2) return 0;
    final onceki = gecmis[max(0, gecmis.length - 1 - gun)];
    return onceki <= 0 ? 0 : fiyat / onceki - 1;
  }

  /// Grafik için son [gun] günün fiyat çarpanları.
  List<double> son(int gun) => gecmis.length <= gun ? List.of(gecmis) : gecmis.sublist(gecmis.length - gun);

  /// Bir gün geçer. [talepHedefi] mevsim ve olaylardan, [arzHedefi] olaylardan ve nakliyeden gelir.
  void gunGecti(Random r, {required double talepHedefi, required double arzHedefi}) {
    talep = (talep + (talepHedefi - talep) * 0.3 + normal(r) * 0.012).clamp(0.5, 2.0).toDouble();
    arz = (arz + (arzHedefi - arz) * 0.15 + normal(r) * 0.012).clamp(0.5, 1.8).toDouble();
    fiyat += (hedefFiyat - fiyat) * 0.35;
    gecmis.add(fiyat);
    if (gecmis.length > 90) gecmis.removeAt(0);
  }

  // Kayıt boyutu küçük kalsın diye geçmiş iki harfle (binde bir hassasiyetle) saklanır.
  String _kodla() {
    final b = StringBuffer();
    for (final g in gecmis) {
      final v = ((g - 0.4) * 1000).round().clamp(0, 4095).toInt();
      b
        ..write(_abc[v >> 6])
        ..write(_abc[v & 63]);
    }
    return b.toString();
  }

  static List<double> _coz(String k) {
    final l = <double>[];
    for (var i = 0; i + 1 < k.length; i += 2) {
      final a = _abc.indexOf(k[i]), b = _abc.indexOf(k[i + 1]);
      if (a < 0 || b < 0) continue;
      l.add(((a << 6) | b) / 1000 + 0.4);
    }
    return l;
  }

  List<dynamic> toJson() => [(arz * 1000).round(), (talep * 1000).round(), (fiyat * 1000).round(), _kodla()];

  factory UrunPiyasasi.fromJson(List<dynamic> j) {
    final f = (j[2] as num).toDouble() / 1000;
    final g = _coz(j[3] as String);
    return UrunPiyasasi((j[0] as num).toDouble() / 1000, (j[1] as num).toDouble() / 1000, f, g.isEmpty ? null : g);
  }
}
