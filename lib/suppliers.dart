// Tedarikçi firmaları, vadeli alım, ticari borç, uzun vadeli anlaşma ve sadakat indirimi.
// Arayüzden ve Oyun sınıfından bağımsızdır.
import 'dart:math';

import 'data.dart';
import 'economy.dart';
import 'products.dart';
import 'stock.dart';

/// Peşin ve vadeli alım seçenekleri (gün; 1 oyun günü = 1 dakika).
const vadeler = [0, 30, 60, 90];

String vadeAdi(int v) => v == 0 ? 'Peşin' : '$v dk';

/// Vade farkı oranı: politika faizine bağlı aylık oran x ay sayısı.
double vadeFarkiOrani(int vade, double politikaFaizi) => vade <= 0 ? 0 : (politikaFaizi + 0.06) / 12 * vade / 30;

/// Soğutmalı (frigorifik) araç nakliye farkı.
const frigorifikFarki = 0.25;

/// Soğuk zincir olmadan taşınan soğuk ürünün yolda saat başı fire oranı.
const sogutmasizFireSaat = 0.012;

/// Ticari borcun vadesinden sonra ödenmezse günlük gecikme faizi ve icra süresi (gün).
const gecikmeFaiziGunluk = 0.003;
const icraGunu = 10;

/// Uzun vadeli anlaşmada sabitlenen fiyattan indirim ve erken bitirme cezası oranı.
const anlasmaIndirimi = 0.04;
const anlasmaCezasi = 0.5;

// --- Sadakat ---

/// Sadakat kademeleri: toplam alım (bugünkü fiyatlarla) → indirim.
const sadakatKademeleri = <(double, double)>[(250000, 0.02), (1000000, 0.04), (4000000, 0.06), (12000000, 0.08)];

/// [alim] başlangıç fiyatlarıyla toplam alım (enflasyondan arındırılmış).
double sadakatIndirimi(double alim) {
  var o = 0.0;
  for (final (esik, oran) in sadakatKademeleri) {
    if (alim >= esik) o = oran;
  }
  return o;
}

/// Bir sonraki kademeye kalan alım (null: en üst kademe).
double? sonrakiKademe(double alim) {
  for (final (esik, _) in sadakatKademeleri) {
    if (alim < esik) return esik - alim;
  }
  return null;
}

// --- Tedarikçi firmalar ---

class Tedarikci {
  final String id, ad, meslekAdi;
  final int plaka, kalite;

  /// Liste fiyatı çarpanı (kalite farkı hariç).
  final double fiyat;

  /// Hazırlık süresi (oyun saati), yol süresine eklenir.
  final double hazirlik;

  /// Bir siparişte en az ve en çok kaç palet.
  final double minPalet, maksPalet;

  /// Sözünü tutma oranı: düşükse teslimat gecikir ya da eksik gelir.
  final double guvenilirlik;

  /// Toplu alım indiriminin bu firmadaki çarpanı ve kendi araçlarının nakliye çarpanı.
  final double topluCarpan, nakliyeCarpani;

  /// Verdiği en uzun vade (gün).
  final int enUzunVade;

  /// Soğutmalı aracı var mı.
  final bool soguk;

  /// Sattığı ürünler (raf sırası).
  final List<int> urunler;

  const Tedarikci(this.id, this.ad, this.meslekAdi, this.plaka, this.kalite,
      {required this.fiyat,
      required this.hazirlik,
      required this.minPalet,
      required this.maksPalet,
      required this.guvenilirlik,
      required this.topluCarpan,
      required this.nakliyeCarpani,
      required this.enUzunVade,
      required this.soguk,
      required this.urunler});

  Meslek get meslek => meslekBul(meslekAdi);
  Il get il => ilBul(plaka);
  double minAdet(Meslek m) => (minPalet * m.sektor.paletBasi).ceilToDouble();
  double maksAdet(Meslek m) => (maksPalet * m.sektor.paletBasi).floorToDouble();
  bool satar(int? urun) => urun == null || urunler.contains(urun);

  /// Gecikme ve eksik teslimat olasılıkları.
  double get gecikmeRiski => (1 - guvenilirlik) * 1.6;
  double get eksikRiski => (1 - guvenilirlik) * 0.9;

  /// Toplu alım indirimi (palet sayısına göre, firmanın çarpanıyla).
  double topluIndirimi(double palet) => min(0.15, topluIndirim(palet) * topluCarpan);
}

/// 32 bitlik FNV-1a: Dart'ın String.hashCode'u sürümler arasında sabit sayılmaz.
int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

const _onEkler = [
  'Anadolu', 'Toros', 'Ege', 'Karadeniz', 'Marmara', 'Yıldız', 'Güneş', 'Birlik', 'Kardeşler', 'Altın', 'Ulu', 'Çınar', 'Doğu', 'Akdeniz', 'Kuzey', 'Saray',
];

final _firmaOnbellegi = <String, List<Tedarikci>>{};

/// Mesleğin tedarikçi firmaları. Kayda yazılmaz; her zaman aynı listeyi üretir.
/// Her ürünün en az iki tedarikçisi olur; ekonomik, standart ve premium firmalar bulunur;
/// büyük dağıtıcı (ikinci firma) 90 güne kadar vade verir.
List<Tedarikci> tedarikcileri(Meslek m) => _firmaOnbellegi.putIfAbsent(m.ad, () {
      final r = Random(_fnv(m.ad));
      final kaliteler = [0, 1, 1, 2, r.nextInt(3)];
      final uretim = uretimBolgeleri[m.ad]?.toList() ?? const <int>[];
      final merkez = merkezIller.toList();
      final adlar = [..._onEkler]..shuffle(r);
      final soguk = sogukUrunVar(m);
      final kapsam = <List<int>>[];
      for (var i = 0; i < kaliteler.length; i++) {
        final l = [for (var u = 0; u < urunSayisi; u++) u]..shuffle(r);
        kapsam.add((l.take(3 + r.nextInt(4)).toList())..sort());
      }
      // Her ürün en az iki firmada bulunsun.
      for (var u = 0; u < urunSayisi; u++) {
        var n = kapsam.where((k) => k.contains(u)).length;
        for (var i = 0; n < 2 && i < kapsam.length; i++) {
          final k = kapsam[(u + i) % kapsam.length];
          if (!k.contains(u)) {
            k
              ..add(u)
              ..sort();
            n++;
          }
        }
      }
      return [
        for (var i = 0; i < kaliteler.length; i++)
          () {
            final k = kaliteler[i];
            final buyuk = r.nextDouble();
            final plaka = uretim.isNotEmpty && r.nextDouble() < 0.5
                ? uretim[r.nextInt(uretim.length)]
                : (r.nextDouble() < 0.6 ? merkez[r.nextInt(merkez.length)] : iller[r.nextInt(iller.length)].plaka);
            return Tedarikci('${m.ad}#$i', '${adlar[i]} ${tedarikciAdi(m)}', m.ad, plaka, k,
                fiyat: 0.92 + r.nextDouble() * 0.16,
                hazirlik: (6 + r.nextDouble() * 34).roundToDouble(),
                minPalet: const [0.5, 1.0, 2.0, 4.0, 8.0][min(4, (buyuk * 5).floor())],
                maksPalet: const [12.0, 25.0, 50.0, 100.0, 200.0][min(4, (buyuk * 5).floor())],
                guvenilirlik: ((k == 2 ? 0.9 : (k == 0 ? 0.78 : 0.84)) + r.nextDouble() * 0.09).clamp(0.75, 0.99),
                topluCarpan: 0.6 + r.nextDouble(),
                nakliyeCarpani: 0.8 + r.nextDouble() * 0.35,
                enUzunVade: i == 1 ? 90 : vadeler[min(3, (buyuk * 3.4 + r.nextDouble() * 0.8).floor())],
                soguk: soguk && r.nextDouble() < 0.7,
                urunler: List.unmodifiable(kapsam[i]));
          }()
      ];
    });

Tedarikci? tedarikciBul(String? id) {
  if (id == null) return null;
  final i = id.indexOf('#');
  if (i <= 0) return null;
  final m = tumMeslekler.where((x) => x.ad == id.substring(0, i)).firstOrNull;
  if (m == null) return null;
  return tedarikcileri(m).where((f) => f.id == id).firstOrNull;
}

/// Oyuncunun bir firmayla geçmişi.
class TedarikciIliskisi {
  /// Başlangıç fiyatlarıyla toplam alım (sadakat buradan gelir).
  double alim;
  int siparis, gecikme, eksik;

  /// Vadesi geçmiş ödenmemiş borç sayısı (varken vadeli satmaz).
  int geciken;
  TedarikciIliskisi({this.alim = 0, this.siparis = 0, this.gecikme = 0, this.eksik = 0, this.geciken = 0});

  double get indirim => geciken > 0 ? 0 : sadakatIndirimi(alim);

  List<num> toJson() => [alim.round(), siparis, gecikme, eksik, geciken];
  factory TedarikciIliskisi.fromJson(List<dynamic> j) {
    int n(int i) => i < j.length ? (j[i] as num).toInt() : 0;
    return TedarikciIliskisi(alim: (j[0] as num).toDouble(), siparis: n(1), gecikme: n(2), eksik: n(3), geciken: n(4));
  }
}

/// Vadeli alımdan doğan, tedarikçiye olan borç.
class TicariBorc {
  final int id;
  final String firma;

  /// Ödenecek tutar (KDV ve vade farkı dahil).
  double tutar;
  final int vadeGunu;
  int gecikenGun;
  TicariBorc(this.id, this.firma, this.tutar, this.vadeGunu, {this.gecikenGun = 0});

  String get firmaAdi => switch (firma) {
        'fatura' => 'Fatura, vergi ve taksit',
        'gider' => 'İşletme giderleri',
        _ => tedarikciBul(firma)?.ad ?? 'Tedarikçi',
      };

  List<dynamic> toJson() => [id, firma, (tutar * 100).round() / 100, vadeGunu, gecikenGun];
  factory TicariBorc.fromJson(List<dynamic> j) =>
      TicariBorc((j[0] as num).toInt(), j[1] as String, (j[2] as num).toDouble(), (j[3] as num).toInt(), gecikenGun: (j[4] as num?)?.toInt() ?? 0);
}

/// Bir firmayla uzun vadeli tedarik anlaşması: belirli aralıkla, sabit fiyatla düzenli sipariş.
class Anlasma {
  final int id;
  final String firma, meslekAdi;

  /// null: karışık (rafa göre paylaştırılır).
  final int? urun;
  final double adet;
  final int periyot, vade;

  /// Hedef: 's' şube, 'd' depo ve sırası.
  final String hedefTur;
  int hedefNo;

  /// İmza günündeki birim alış fiyatı ve enflasyon endeksi: fiyat yalnızca enflasyonla değişir.
  final double birimAlis, endeks;
  final int baslangic, bitis;
  int sonraki, teslim, aksama;
  Anlasma(this.id, this.firma, this.meslekAdi, this.urun, this.adet, this.periyot, this.vade, this.hedefTur, this.hedefNo, this.birimAlis, this.endeks,
      this.baslangic, this.bitis,
      {required this.sonraki, this.teslim = 0, this.aksama = 0});

  Meslek get meslek => meslekBul(meslekAdi);
  Tedarikci? get tedarikci => tedarikciBul(firma);
  int get kalanTeslim => max(0, ((bitis - sonraki) / periyot).ceil());

  List<dynamic> toJson() =>
      [id, firma, meslekAdi, urun, adet, periyot, vade, hedefTur, hedefNo, (birimAlis * 1000).round() / 1000, endeks, baslangic, bitis, sonraki, teslim, aksama];
  factory Anlasma.fromJson(List<dynamic> j) {
    int n(int i) => (j[i] as num).toInt();
    double d(int i) => (j[i] as num).toDouble();
    return Anlasma(n(0), j[1] as String, j[2] as String, (j[3] as num?)?.toInt(), d(4), n(5), n(6), j[7] as String, n(8), d(9), d(10), n(11), n(12),
        sonraki: n(13), teslim: n(14), aksama: n(15));
  }
}
