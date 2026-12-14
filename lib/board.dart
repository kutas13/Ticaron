/// Yönetim kurulu müdürleri: bir kez ücret ödenir, her müdür belli sayıda dükkana (ya da fabrikaya) bakar.
class KurulGorevi {
  final String id, ad, aciklama, birim;
  final double ucret;
  final int kapasite;
  const KurulGorevi(this.id, this.ad, this.aciklama, this.ucret, this.kapasite, [this.birim = 'dükkan']);
}

const kurulGorevleri = <KurulGorevi>[
  KurulGorevi('mali', 'Mali İşler Müdürü', 'Gelir gideri takip eder: ay sonu parası azken az mal alır, vergi cezası yedirmez.', 2000000, 20),
  KurulGorevi('ik', 'İnsan Kaynakları Müdürü', 'Dükkanlara mesleğine göre usta ve çırak, büyük dükkana güvenlik alır. Maaşlar ayın 5\'inde ödenir.', 750000, 10),
  KurulGorevi('pazarlama', 'Pazarlama Müdürü', 'Getirisi maliyetini karşılayan reklamı kendisi verir.', 1000000, 8),
  KurulGorevi('depo', 'Depo Müdürü', 'Depolara ürün çeker, depodan dükkanlara yollar.', 750000, 10),
  KurulGorevi('uretim', 'Üretim Müdürü', 'Fabrikaların ham maddesini kendisi alır.', 1500000, 5, 'fabrika'),
];

/// Bir sektördeki (market, oto yıkama...) dükkanların müdürü.
const magazaMudurUcreti = 500000.0;
const magazaMudurKapasitesi = 10;
String magazaMudurKimligi(String meslek) => 'magaza:$meslek';
