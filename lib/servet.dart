// Kişisel servet: patronun şirket kasasından kendi adına aldığı ev, araba, yat ve uçak.
// Her ülkenin kendi ilanları vardır; alınan varlık o ülkenin şirket kasasından ödenir.
// Evler zamanla değer kazanır; araba, yat ve uçak değer kaybeder (bir tabana kadar).
import 'dart:math';

enum ServetTuru { ev, araba, yat, ucak }

String servetTuruAdi(ServetTuru t) => switch (t) {
      ServetTuru.ev => 'Ev',
      ServetTuru.araba => 'Araba',
      ServetTuru.yat => 'Yat',
      ServetTuru.ucak => 'Uçak',
    };

/// Aylık değer değişimi ve en düşük değer oranı.
(double, double) servetDegisimi(ServetTuru t) => switch (t) {
      ServetTuru.ev => (0.012, 1.0),
      ServetTuru.araba => (-0.02, 0.35),
      ServetTuru.yat => (-0.012, 0.5),
      ServetTuru.ucak => (-0.01, 0.55),
    };

/// Satın alınabilen bir ilan.
class ServetUrunu {
  final String id, ad, aciklama, ulke;
  final ServetTuru tur;

  /// Liste fiyatı: Türkiye'de TL (oyunun başındaki fiyatlarla, enflasyonla artar), Almanya'da euro.
  final double fiyat;
  const ServetUrunu(this.id, this.tur, this.ad, this.aciklama, this.ulke, this.fiyat);

  /// Fotoğraf dosyası (yoksa ekranda çizimli kart gösterilir).
  String get resim => 'assets/servet/$id.jpg';
}

/// Sahip olunan varlık.
class ServetVarligi {
  final String id;
  final double alis;
  final int alisGunu;
  const ServetVarligi(this.id, this.alis, this.alisGunu);

  ServetUrunu? get urun => servetUrunu(id);

  /// Bugünkü değeri.
  double deger(int bugun) {
    final u = urun;
    if (u == null) return 0;
    final (aylik, taban) = servetDegisimi(u.tur);
    final ay = max(0, bugun - alisGunu) / 30;
    final v = alis * pow(1 + aylik, ay);
    return aylik < 0 ? max(v, alis * taban) : v;
  }

  List<Object> toJson() => [id, alis.round(), alisGunu];

  static ServetVarligi? fromJson(Object? j) {
    if (j is! List || j.length < 3) return null;
    final id = '${j[0]}';
    if (servetUrunu(id) == null) return null;
    return ServetVarligi(id, (j[1] as num).toDouble(), (j[2] as num).toInt());
  }
}

ServetUrunu? servetUrunu(String id) {
  for (final u in servetKatalogu) {
    if (u.id == id) return u;
  }
  return null;
}

/// İlanlar. Marka adları gerçek markalardan değiştirilmiştir; fotoğraflarda logo yoktur.
const servetKatalogu = <ServetUrunu>[
  // Türkiye (TL)
  ServetUrunu('tr_ev1', ServetTuru.ev, 'Kadıköy 2+1 daire', 'Moda\'da, deniz manzaralı, asansörlü', 'TR', 4500000),
  ServetUrunu('tr_ev2', ServetTuru.ev, 'Bodrum yazlık villa', 'Havuzlu, 4+1, koyda özel iskele', 'TR', 28000000),
  ServetUrunu('tr_ev3', ServetTuru.ev, 'Boğaz yalısı', 'Tarihi ahşap yalı, kayıkhaneli', 'TR', 450000000),
  ServetUrunu('tr_ar1', ServetTuru.araba, 'Toyoda Korolla', 'Hibrit sedan, şehir için ideal', 'TR', 1600000),
  ServetUrunu('tr_ar2', ServetTuru.araba, 'BMV 5 Serisi', 'İş insanının sedanı, tam donanım', 'TR', 4800000),
  ServetUrunu('tr_ar3', ServetTuru.araba, 'Porshe 911 Karera', 'Arkadan motorlu efsane spor', 'TR', 14000000),
  ServetUrunu('tr_ar4', ServetTuru.araba, 'Lamborgini Uragan', 'V10, 640 beygir', 'TR', 32000000),
  ServetUrunu('tr_yat1', ServetTuru.yat, 'Ahşap gulet (24 m)', 'Bodrum yapımı, 5 kamaralı', 'TR', 60000000),
  ServetUrunu('tr_yat2', ServetTuru.yat, 'Süper yat (45 m)', 'Helikopter pisti, 6 kamara, mürettebatlı', 'TR', 380000000),
  ServetUrunu('tr_uc1', ServetTuru.ucak, 'Cesna Sitasyon', 'Hafif iş jeti, 8 yolcu', 'TR', 250000000),
  ServetUrunu('tr_uc2', ServetTuru.ucak, 'Gulfstrim G650', 'Kıtalar arası özel jet', 'TR', 1600000000),
  // Almanya (euro)
  ServetUrunu('de_ev1', ServetTuru.ev, 'Berlin çatı katı', 'Prenzlauer Berg, teraslı 3 oda', 'DE', 650000),
  ServetUrunu('de_ev2', ServetTuru.ev, 'Münih villa', 'Bahçeli, Alpler manzaralı', 'DE', 3500000),
  ServetUrunu('de_ev3', ServetTuru.ev, 'Hamburg Elbe konağı', 'Nehir kıyısında tarihi konak', 'DE', 12000000),
  ServetUrunu('de_ar1', ServetTuru.araba, 'Folksvagen Golf', 'Avrupa\'nın en sevilen hatchback\'i', 'DE', 35000),
  ServetUrunu('de_ar2', ServetTuru.araba, 'Mersedes S Serisi', 'Makam sedanı, şoförlü konfor', 'DE', 140000),
  ServetUrunu('de_ar3', ServetTuru.araba, 'Porshe Taykan', 'Elektrikli spor sedan', 'DE', 190000),
  ServetUrunu('de_yat1', ServetTuru.yat, 'Bodensee yelkenlisi', 'Göl için 12 m yelkenli', 'DE', 400000),
  ServetUrunu('de_yat2', ServetTuru.yat, 'Kuzey Denizi motoryatı', '38 m, okyanus geçer', 'DE', 8000000),
  ServetUrunu('de_uc1', ServetTuru.ucak, 'Bombardiye Global 7500', 'Uzun menzilli lüks jet', 'DE', 60000000),
];
