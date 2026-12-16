import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ticaron/art.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/home.dart';
import 'package:ticaron/main.dart';
import 'package:ticaron/online.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/upcoming.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market');

void main() {
  setUp(() => Ses.etkin = false);

  test('81 il ve 99 meslek var, plakalar sıralı', () {
    expect(iller.length, 81);
    for (var i = 0; i < iller.length; i++) {
      expect(iller[i].plaka, i + 1);
    }
    expect(tumMeslekler.length, 99);
    expect(tumMeslekler.map((m) => m.ad).toSet().length, 99);
  });

  test('başta yalnızca başlangıç meslekleri açık, büyüdükçe artar', () {
    final o = yeni();
    expect(tumMeslekler.where(o.meslekAcik).length, 10);
    expect(o.meslekAcik(meslekBul('Akaryakıt istasyonu')), isFalse);
    o.para = 1e9;
    expect(o.subeAc(meslekBul('Fırın'), ilBul(6), yeniZincir: 'Lezzet'), isFalse, reason: 'değer henüz işlenmedi');
    o.ilerle(0.25);
    expect(tumMeslekler.where(o.meslekAcik).length, 99);
    expect(o.subeAc(meslekBul('Fırın'), ilBul(6), yeniZincir: 'Lezzet'), isTrue);
  });

  test('zincir adı ilk şubede verilir, sonrakiler numarayla açılır ve zincirde toplanır', () {
    final o = yeni()..para = 1e8;
    expect(o.sube.ad, 'Yıldız Market');
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    expect(o.sube.ad, 'Yıldız Market 2');
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(35), yeniZincir: 'Başka'), isTrue);
    expect(o.sube.ad, 'Yıldız Market 3', reason: 'var olan zincirde yeni isim yok sayılır');
    expect(o.subeAc(meslekBul('Manav'), ilBul(6)), isFalse, reason: 'yeni zincir isim ister');
    expect(o.zincirAdiHatasi('yildiz market'), isNotNull, reason: 'aynı isim iki zincirde olmaz');
    expect(o.subeAc(meslekBul('Manav'), ilBul(6), yeniZincir: 'Taze Bahçe'), isTrue);
    expect(o.zincirler.map((z) => (z.ad, z.subeler.length)), [('Yıldız Market', 3), ('Taze Bahçe', 1)]);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.subeler.map((s) => s.ad), ['Yıldız Market', 'Yıldız Market 2', 'Yıldız Market 3', 'Taze Bahçe']);
  });

  test('işe alım ücretsiz; kredili hesap sınırı aşılırsa maaş borca yazılır, çalışan kalır', () {
    final o = yeni()..para = 0;
    expect(o.iseAl(o.sube, calisanlar.first), isTrue);
    expect(o.para, 0);
    o.para = -o.banka.kmhLimiti(o.deger);
    o.sube.stok = 0;
    o.ilerle(aySuresi);
    expect(o.sube.personel, isNotEmpty);
    expect(o.gecikenMaas, greaterThan(0));
    expect(o.para, lessThan(0), reason: 'kira kredili hesaptan ödenir');
  });

  test('zaman ilerleyince satış olur; ciro KDV hariç, maliyet yazılır', () {
    final o = yeni();
    final stok = o.sube.stok;
    final para = o.para;
    o.ilerle(10);
    final satilan = stok - o.sube.stok;
    expect(satilan, greaterThan(0));
    expect(o.sube.buAy.smm, closeTo(satilan * o.sube.birimMaliyet, 1));
    expect(o.para - para, closeTo(o.sube.buAy.gelir * 1.1, 1), reason: 'kasaya KDV dahil girer');
    expect(o.kdvHesaplanan, closeTo(o.sube.buAy.gelir * 0.1, 1));
  });

  test('sipariş parayla verilir, mal yoldan sonra gelir', () {
    final o = yeni()..sube.stok = 0;
    final s = o.sube;
    final t = o.teklifler(s.meslek, s.plaka, 500).first;
    final para = o.para;
    expect(o.siparisVer(t, Hedef.sube(s)), isTrue);
    expect(o.para, closeTo(para - t.odenecek, 0.01));
    expect(s.stok, 0, reason: 'mal henüz yolda');
    expect(o.yoldaSube(s), 500);
    s.fiyatCarpani = 1.5;
    o.ilerle(t.nakliye.sure + 1);
    expect(o.sevkiyatlar, isEmpty);
    expect(s.stok, greaterThan(0));
    expect(s.birimMaliyet, closeTo(t.birimMaliyet, 0.01));
  });

  test('uzak ilden getirmek daha pahalı ve daha yavaş', () {
    final o = yeni();
    final yakin = o.nakliye(34, 34, 20);
    final ankara = o.nakliye(6, 34, 20);
    final van = o.nakliye(65, 34, 20);
    expect(ankara.ucret, greaterThan(yakin.ucret));
    expect(van.ucret, greaterThan(ankara.ucret));
    expect(van.saat, greaterThan(ankara.saat));
    expect(mesafe(6, 34), inInclusiveRange(380, 520));
    // Aynı mal başına nakliye: tam tır, yarım kamyonetten ucuz.
    expect(o.nakliye(6, 34, 33).ucret / 33, lessThan(o.nakliye(6, 34, 4).ucret / 4));
  });

  test('depodan dükkana sevkiyat nakliyeyi birim maliyete ekler', () {
    final o = yeni()..para = 5e6;
    expect(o.depoAc(ilBul(6)), isTrue);
    expect(o.depoAc(ilBul(6)), isFalse, reason: 'bir ilde bir depo');
    final d = o.depolar.single;
    final m = o.sube.meslek;
    final t = o.teklif(m, 6, 6, 5000);
    expect(o.siparisVer(t, Hedef.depo(d)), isTrue);
    o.sube.stok = 0;
    o.ilerle(t.nakliye.sure + 1);
    expect(d.adet(m.ad), 5000);
    final maliyet = d.maliyet[m.ad]!;
    expect(o.sevkEt(d, o.sube, 400), isTrue);
    expect(d.adet(m.ad), 4600);
    final v = o.sevkiyatlar.single;
    expect(v.birimMaliyet, greaterThan(maliyet), reason: 'Ankara-İstanbul yolu eklenir');
    o.ilerle(v.sure + 1);
    expect(o.sube.stok, greaterThan(0));
  });

  test('müdür stok azalınca kendisi sipariş verir', () {
    final o = yeni()
      ..sube.stok = 0
      ..para = 1e6; // tam parti alabilsin
    o.iseAl(o.sube, calisanlar.firstWhere((c) => c.id == 'mudur'));
    o.ilerle(2);
    expect(o.siparisSayisi, 1);
    o.ilerle(150); // yol süresi gerçek dakikayla
    expect(o.sube.buAy.gelir, greaterThan(0));
  });

  test('maaş ayın 5\'inde, kira 15\'inde ödenir; ay sonu özetine girer', () {
    final o = yeni()..para = 1e6;
    o.iseAl(o.sube, calisanlar.first);
    o.sube.stok = 0;
    o.ilerle((maasGunu - 1) * gunSuresi - 1);
    final maas = o.aylikMaas(o.sube);
    // G08: o aya küresel bir haber (ör. asgari ücret) düşmüşse maaş gideri onunla çarpılır; taban 32000.
    expect(maas, closeTo(32000 * o.haberEtkisi.maas, 1));
    expect(o.sube.buAy.maas, 0);
    o.ilerle(1);
    expect(o.sube.buAy.maas, maas);
    o.ilerle((kiraGunu - maasGunu) * gunSuresi - 1);
    final kira = o.aylikKira(o.sube);
    expect(o.sube.buAy.kira, 0);
    o.ilerle(1);
    expect(o.sube.buAy.kira, kira);
    AySonu? ozet;
    o.ayBitti = (x) => ozet = x;
    o.ilerle(aySuresi - (kiraGunu - 1) * gunSuresi);
    expect(o.ay, 2);
    expect(ozet!.kira, kira);
    expect(ozet!.maas, maas);
    expect(o.sube.hesaplar.first.maas, maas);
    expect(o.banka.endeks, greaterThan(1), reason: 'enflasyon işler');
  });

  test('kredi taksitle ödenir, mevduat faiz getirir', () {
    final o = yeni()..para = 1e6;
    expect(o.krediCek(o.krediLimiti + 1000, 12), isFalse);
    expect(o.krediCek(100000, 12), isTrue);
    expect(o.para, 1.1e6);
    final k = o.banka.krediler.single;
    expect(k.taksit * 12, greaterThan(100000));
    expect(o.mevduatYatir(500000), isTrue);
    o.ilerle(aySuresi);
    expect(k.kalan, lessThan(100000));
    expect(k.kalanAy, 11);
    expect(o.banka.mevduat, greaterThan(500000));
    expect(o.krediKapat(k), isTrue);
    expect(o.banka.krediler, isEmpty);
  });

  test('hisse ve fon alınıp satılır', () {
    final o = yeni()..para = 1e6;
    final h = o.borsa.hisseler.first;
    expect(o.hisseAl(h, 100), isTrue);
    expect(h.adet, 100);
    expect(o.hisseSat(h, 101), isFalse);
    expect(o.hisseSat(h, 100), isTrue);
    expect(o.para, closeTo(1e6 - 100 * h.fiyat * 0.004, 1), reason: 'yalnızca komisyon gider');
    final f = o.borsa.fon('para');
    expect(o.fonAl(f, 10000), isTrue);
    f.fiyat *= 1.1;
    expect(o.fonSat(f, f.deger), closeTo(11000 - 1000 * 0.175, 1), reason: 'stopaj yalnızca kazançtan');
  });

  test('reklam talebi artırır, mülk kirayı bitirir', () {
    final o = yeni()..para = 5e7;
    final once = o.talep(o.sube);
    expect(o.reklamVer(o.sube, reklamlar[1]), isTrue);
    expect(o.talep(o.sube), closeTo(once * 1.2, 0.01));
    expect(o.reklamVer(o.sube, reklamlar[0]), isFalse, reason: 'biri yayındayken ikincisi olmaz');
    final deger = o.deger;
    expect(o.mulkAl(o.sube), isTrue);
    expect(o.aylikKira(o.sube), 0);
    expect(o.deger, closeTo(deger, 1), reason: 'para mülke dönüşür');
  });

  test('on yıl boyunca ekonomi tutarlı kalır', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(6), 'Yıldız Market', rastgele: Random(7))..para = 2e6;
    o.iseAl(o.sube, calisanlar.firstWhere((c) => c.id == 'mudur'));
    for (var i = 0; i < 120; i++) {
      o.ilerle(aySuresi);
    }
    expect(o.ay, 121);
    expect(o.deger.isFinite && o.para.isFinite, isTrue);
    expect(o.banka.enflasyon, inInclusiveRange(0.05, 0.9));
    for (final s in sektorler) {
      expect(o.piyasa[s.ad], inInclusiveRange(0.8, 1.2));
    }
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.deger, closeTo(o.deger, 1));
    expect(geri.ay, o.ay);
    expect(geri.olaylar.length, o.olaylar.length);
  });

  test('görev bitince ödül bir kez alınır', () {
    final o = yeni()..sube.stok = 0;
    expect(o.gorevOdulunuAl(), isFalse);
    expect(o.siparisVer(o.teklifler(o.sube.meslek, 34, 100).first, Hedef.sube(o.sube)), isTrue);
    final para = o.para;
    expect(o.gorevOdulunuAl(), isTrue);
    expect(o.para, para + 4000);
    expect(o.gorevNo, 1);
    expect(o.gorevOdulunuAl(), isFalse);
  });

  test('günlük ödül günde bir kez, üst üste gelince büyür', () {
    final o = yeni();
    expect(o.gunlukOdulAl(DateTime(2026, 12, 10, 9)), gunlukOduller[0]);
    expect(o.gunlukOdulAl(DateTime(2026, 12, 10, 23)), 0);
    expect(o.gunlukOdulAl(DateTime(2026, 12, 11, 1)), gunlukOduller[1]);
    expect(o.gunlukOdulAl(DateTime(2026, 12, 14)), gunlukOduller[0]);
  });

  test('müdür yoksa sen yokken eldeki stok kadar satılır', () {
    final o = yeni();
    final enFazla = o.sube.stok * o.netFiyat(o.sube) * 1.5;
    final r = o.cevrimdisi(const Duration(hours: 20));
    expect(r.ay, 2); // en fazla 1 saat sayılır
    expect(r.ciro, greaterThan(0));
    expect(r.ciro, lessThanOrEqualTo(enFazla));
    expect(o.sube.stok, 0);
  });

  test('kayıt geri yüklenir', () {
    final o = yeni()
      ..para = 1234567
      ..gorevNo = 3;
    o.depoAc(ilBul(6));
    o.krediCek(50000, 6);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.para, o.para);
    expect(geri.gorevNo, 3);
    expect(geri.sube.meslekAdi, 'Bakkal');
    expect(geri.depolar.single.plaka, 6);
    expect(geri.banka.krediler.single.kalan, 50000);
    expect(geri.deger, closeTo(o.deger, 1));
  });

  test('önceki sürümün kaydı açılır ve paralar yeni fiyatlara çevrilir', () {
    const eski = '{"ad":"Eski","logo":1,"para":5000,"satis":10,"aktif":0,"zaman":0,'
        '"subeler":[{"m":"Fırın","p":6,"s":2,"st":10,"f":1.0,"y":9000,"c":["kasiyer"]}]}';
    final (o, _) = Oyun.yukle(eski);
    expect(o.sube.seviye, 2);
    expect(o.ay, 1);
    expect(o.para, baslangicParasi);
    expect(o.sube.stok, greaterThan(0));
    expect(o.sube.birimMaliyet, greaterThan(0));
    expect(o.sube.hesaplar, hasLength(1));
    expect(o.sube.ad, 'Eski', reason: 'eski kayıtta zincir adı şirket adı olur');
  });

  test('çok oyunculu özellik bayrakları açık', () {
    // G09 ticaret, G10 ihale, G13 dış ticaret ve G15 ortaklık açıldı (kademeli); eski "yakında" ortaklık sınıfı G15'te kaldırıldı.
    expect(Ozellikler.ticaret && Ozellikler.ihale && Ozellikler.disTicaret && Ozellikler.ortaklik, isTrue);
  });

  testWidgets('her meslek her seviyede hatasız çizilir', (t) async {
    for (final m in tumMeslekler) {
      for (final seviye in [1, 12]) {
        await t.pumpWidget(CustomPaint(
          size: const Size(360, 300),
          painter: DukkanPainter(t: 1.5, meslek: m, tabela: 'Yıldız Market', seviye: seviye, stokVar: true, yogunluk: 1),
        ));
        expect(t.takeException(), isNull, reason: m.ad);
      }
    }
  });

  test('her mesleğin altı ürünü var, ilk üçü her mevsim satılır', () {
    for (final m in tumMeslekler) {
      final l = urunleri(m);
      expect(l.length, urunSayisi, reason: m.ad);
      expect(l.take(enAzRaf).every((u) => u.mevsim == null), isTrue, reason: m.ad);
      expect(l.every((u) => u.fiyat > 0), isTrue, reason: m.ad);
      expect(l.map((u) => u.ad).toSet().length, urunSayisi, reason: m.ad);
    }
  });

  test('raf sayısı seviyeyle artar, seçim müşteriyi etkiler ve kaydedilir', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme Market', rastgele: Random(1));
    final s = o.sube;
    expect(s.raftakiler, [0, 1, 2]);
    expect(o.rafEtkisi(s), 1);
    expect(o.rafDegistir(s, 3), isFalse, reason: 'raf dolu');
    s.seviye = 2;
    expect(s.raftakiler, [0, 1, 2, 3], reason: 'oyuncu seçmediyse yeni raf kendiliğinden dolar');
    expect(o.rafEtkisi(s), closeTo(1.05, 1e-9));
    expect(o.rafDegistir(s, 3), isTrue);
    expect(o.rafEtkisi(s), closeTo(1, 1e-9));
    expect(o.rafDegistir(s, 3), isTrue);
    final (yuklenen, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(yuklenen.sube.raftakiler, s.raftakiler);
    for (final i in [...s.raftakiler].skip(1)) {
      expect(o.rafDegistir(s, i), isTrue);
    }
    expect(o.rafDegistir(s, s.raftakiler.single), isFalse, reason: 'son ürün kalmalı');
  });

  test('her ürünün fiyatı ayrı; pahalı satınca mal geç biter ve kaydedilir', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme Market', rastgele: Random(1));
    final s = o.sube;
    final sure = o.stokSuresi(s), hiz = o.satisHizi(s);
    expect(o.urunFiyati(s, 0), closeTo(o.urunPiyasaFiyati(s, 0), 1e-9));
    o.urunFiyatAyarla(s, 0, 9);
    expect(o.urunFiyati(s, 0), closeTo(o.urunTavanFiyati(s, 0), 1e-9), reason: 'tavanın üstüne çıkılamaz');
    expect(o.urunFiyati(s, 1), closeTo(o.urunPiyasaFiyati(s, 1), 1e-9), reason: 'diğer ürün değişmez');
    expect(o.satisHizi(s), lessThan(hiz));
    expect(o.stokSuresi(s), greaterThan(sure));
    final yavas = o.stokSuresi(s);
    for (final i in s.raftakiler) {
      o.urunFiyatAyarla(s, i, tavanCarpan);
    }
    expect(o.stokSuresi(s), greaterThan(yavas * 2), reason: 'her şey tavandaysa temel ihtiyaçta bile belirgin yavaşlar');
    final (yuklenen, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(yuklenen.sube.fiyatlar, s.fiyatlar);
  });

  test('ekonomi: yeni şube pahalı ve her biri bir öncekinden zor', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme Market', rastgele: Random(1));
    final ikinci = o.subeUcreti(ilBul(34), meslekBul('Bakkal'));
    expect(o.para, lessThan(ikinci));
    o.para = 1e9;
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(34)), isTrue);
    // İkinci şube indirimli; üçüncüden itibaren tam fiyat ve zam.
    expect(o.subeUcreti(ilBul(34), meslekBul('Bakkal')), closeTo(ikinci / ikinciSubeIndirimi * subeZamKatsayisi, 2000));
  });

  testWidgets('internet yokken oyuna girilmez, gelince giriş ekranı açılır', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var baglanti = false;
    Online.erisimTesti = () async => baglanti;
    addTearDown(() => Online.erisimTesti = null);
    await t.pumpWidget(const Ticaron());
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('İnternet bağlantısı gerekli'), findsOneWidget);
    expect(find.text('Google ile devam et'), findsNothing);
    baglanti = true;
    await t.tap(find.byKey(const ValueKey('internetTekrar')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Google ile devam et'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('giriş yapmadan oyuna girilemez', (t) async {
    SharedPreferences.setMockInitialValues({});
    Online.erisimTesti = () async => true;
    addTearDown(() => Online.erisimTesti = null);
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const Ticaron());
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Google ile devam et'), findsOneWidget);
    expect(find.text('Apple ile devam et'), findsOneWidget);
    expect(find.textContaining('MİSAFİR'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('kurulumdan oyuna ve hesap sıfırlamaya kadar akış telefon ekranında çalışır', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> bekle() async {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    await t.pumpWidget(const Ticaron(girisGerekli: false));
    await bekle();
    await t.enterText(find.byType(TextField), 'Yıldız Market');
    await bekle();
    await t.tap(find.text('DEVAM'));
    await bekle();
    await t.tap(find.text('Bakkal'));
    await bekle();
    await t.tap(find.text('DEVAM'));
    await bekle();
    await t.enterText(find.byType(TextField), 'Köşe Bakkal');
    await bekle();
    await t.tap(find.text('DEVAM'));
    await bekle();
    await t.enterText(find.byType(TextField), 'ankara');
    await bekle();
    await t.tap(find.text('Ankara'));
    await bekle();
    await t.tap(find.text('İLK ŞUBEYİ AÇ'));
    await bekle();
    // Oyun yönetim panelinde açılır; kasada toplanacak para vardır.
    expect(find.text('Kasa'), findsNothing);
    expect(find.text('SIRADAKİ HEDEF'), findsOneWidget);
    expect(find.text('KASAYI TOPLA'), findsNothing);
    Future<void> bas(Finder f) async {
      await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).hitTestable().first);
      await t.ensureVisible(f);
      await bekle();
      await t.tap(f);
      await bekle();
    }

    await bas(find.text('Görevler'));
    expect(find.text('Günlük ödül'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('anaEkran')));
    await bekle();
    await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, 900));
    await bekle();
    await bas(find.text('Köşe Bakkal'));
    expect(find.byType(IsletmeOzeti), findsOneWidget);
    Future<void> sonunaKadar(String ad) async {
      for (var i = 0; i < 12; i++) {
        await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, -450));
        await bekle();
        expect(t.takeException(), isNull, reason: ad);
      }
    }

    Future<void> basaDon() async {
      for (var i = 0; i < 12; i++) {
        await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, 600));
        await t.pump(const Duration(milliseconds: 200));
      }
      await bekle();
    }

    Future<void> bulVeBas(Finder f) async {
      await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).hitTestable().first);
      await t.ensureVisible(f);
      await bekle();
      await t.tap(f);
      await bekle();
    }

    // Her bölüme ana ekrandan girilir.
    Future<void> sekmeAc(String ad) async {
      final don = find.byKey(const ValueKey('anaEkran'));
      if (don.evaluate().isNotEmpty) {
        await t.tap(don);
        await bekle();
      }
      Future<void> sekme(String anahtar) async {
        await t.tap(find.byKey(ValueKey('sekme_$anahtar')));
        await bekle();
      }

      await sekme('isletmeler');
      await basaDon();
      if (ad == 'Panel') return;
      if (ad == 'Merkez') return sekme('profil');
      if (ad == 'Depo' || ad == 'Banka') {
        await sekme('merkez');
        await bulVeBas(find.text(ad == 'Depo' ? 'Depo ve lojistik' : 'Banka ve finans'));
        return;
      }
      final hedef = switch (ad) { 'Dükkan' => 'Köşe Bakkal', 'Harita' => 'Yeni işletme aç', _ => ad };
      final bina = find.text(hedef).first;
      await t.scrollUntilVisible(find.text(hedef), 150, scrollable: find.byType(Scrollable).hitTestable().first);
      await t.ensureVisible(bina);
      await bekle();
      await t.tap(bina);
      await bekle();
    }

    Future<void> kapat() async {
      await t.tap(find.byTooltip('Kapat').last);
      await bekle();
      await bekle();
    }

    // Yeni oyuncuda tek dokunuşla doldurma var; zincir listesi tek dükkanda gizli.
    await basaDon();
    expect(find.text('İşletmelerim'), findsNothing);
    Future<void> sayfayiKapat() async {
      await t.tapAt(const Offset(195, 20));
      await bekle();
      await bekle();
    }

    // Dört temel işlem: ürün al, satışa çıkar, yükselt, yönet.
    for (final a in ['urunAl', 'satisaCikar', 'yukselt', 'yonet']) {
      expect(find.byKey(ValueKey(a)), findsOneWidget, reason: a);
    }
    await sekmeAc('Dükkan');
    // Sipariş formu.
    await bulVeBas(find.byKey(const ValueKey('urunAl')));
    await bulVeBas(find.text('SİPARİŞ VER'));
    expect(find.text('TEDARİKÇİLER'), findsOneWidget);
    expect(t.takeException(), isNull, reason: 'sipariş formu');
    await kapat();
    await sayfayiKapat();
    await basaDon();

    // Satış stratejisi: Yüksek kâr seçilince fiyatlar yükselir.
    await bulVeBas(find.byKey(const ValueKey('satisaCikar')));
    await bulVeBas(find.byKey(const ValueKey('strateji_Yüksek kâr')));
    expect(t.takeException(), isNull, reason: 'strateji');
    await sayfayiKapat();
    await bulVeBas(find.byKey(const ValueKey('yukselt')));
    expect(t.takeException(), isNull, reason: 'yükselt');
    await sayfayiKapat();

    // Her sayfayı sonuna kadar kaydırıp taşma olmadığını doğrula.
    for (final sekme in ['Panel', 'Dükkan', 'Görevler', 'Harita']) {
      await sekmeAc(sekme);
      await sonunaKadar(sekme);
      await basaDon();
    }

    // Gizli kartlar açılınca da taşma olmamalı.
    await sekmeAc('Dükkan');
    await bulVeBas(find.byKey(const ValueKey('yonet')));
    await basaDon();
    await sonunaKadar('Yönet sayfası');
    await t.tap(find.byType(BackButton));
    await bekle();
    await bekle();

    // Şirket büyüyünce depo, borsa ve diğer ileri bölümler açılır.
    t.widget<AnaEkran>(find.byType(AnaEkran)).oyun
      ..enYuksekDeger = 2e6
      ..kasaSayisi = 100;
    await t.pump(const Duration(seconds: 2));
    for (final sekme in ['Depo', 'Harita', 'Banka']) {
      await sekmeAc(sekme);
      await sonunaKadar('$sekme ileri');
      await basaDon();
    }

    // Depo açma listesi.
    await sekmeAc('Depo');
    await bulVeBas(find.text('DEPO AÇ'));
    expect(t.takeException(), isNull, reason: 'depo formu');
    await kapat();

    // Finans formları.
    await sekmeAc('Banka');
    await bulVeBas(find.text('KREDİ ÇEK'));
    expect(find.text('VADE'), findsOneWidget);
    expect(t.takeException(), isNull, reason: 'kredi formu');
    await kapat();
    await bulVeBas(find.text('Anadolu Gıda'));
    expect(t.takeException(), isNull, reason: 'hisse formu');
    await kapat();
    await bulVeBas(find.text('Altın Fonu'));
    expect(t.takeException(), isNull, reason: 'fon formu');
    await kapat();

    // Sıralama Merkez sayfasından açılır.
    await sekmeAc('Merkez');
    await basaDon();
    await bulVeBas(find.text('Türkiye ve il sıralamasında yerini gör'));
    expect(find.text('Şirket değerine göre en büyükler'), findsOneWidget);
    expect(t.takeException(), isNull, reason: 'sıralama');

    // Hesabı sıfırlayınca yeni ID verilir ve şirket kurma ekranı gelir.
    await t.tap(find.byTooltip('Geri'));
    await bekle();
    await bekle();
    final eskiId = Kimlik.kod.value;
    await bulVeBas(find.text('Hesabı sıfırla'));
    await t.tap(find.text('Sıfırla'));
    await bekle();
    await bekle();
    expect(find.text('Şirketini kur'), findsOneWidget);
    expect(Kimlik.kod.value, isNot(eskiId));
    expect((await SharedPreferences.getInstance()).getString('ticaron_kayit'), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
