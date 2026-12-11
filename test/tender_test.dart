// G10: ihaleler ve ticari sözleşmeler. Ağ yok; rakip şirket yok, sonuç sabit puan eşiğine bağlı.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/parts.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/tender_ui.dart';
import 'package:ticaron/theme.dart';
import 'package:ticaron/upcoming.dart';

Oyun zengin(String meslek, {int il = 34}) {
  final o = Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(il), 'Deneme', rastgele: Random(7));
  o
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  return o;
}

/// Oyun gününü [gun]'e getirir (ay sınırına taşmadan).
void gunAyarla(Oyun o, int gun) {
  o.ay = gun ~/ 30 + 1;
  o.aydaGecen = (gun % 30) * gunSuresi + 1;
  // Gün sayacını eşitler; bekleyen başarım ödülleri bu ilk günde verilir (sonraki ölçümler temiz kalır).
  o.ilerle(1);
}

/// Verilen şablon ve ölçekteki ilk ihale (pencere sırasıyla).
Ihale ihaleBulSablon(String sablon, int olcek, {bool? kamu}) {
  for (var p = 0; p < 3000; p++) {
    for (final i in ihaleleriUret(p)) {
      if (i.sablon.id == sablon && i.miktar == i.sablon.olcekler[olcek] && (kamu == null || i.kamu == kamu)) return i;
    }
  }
  throw StateError('ihale yok');
}

/// Un fabrikası (il 42): üretimi kapalı, yalnız elle konan stok vardır.
Fabrika unFabrikasi(Oyun o, double stok) {
  final f = o.fabrikaKur(fabrikaTuruBul('un')!, ilBul(42))!
    ..aktif = false
    ..otoTedarik = false
    ..hedef = null;
  f.ekle('un', stok, 380);
  return f;
}

IhaleSonucu puan(Ihale i, {double teklif = 0, double itibar = 50, double kredi = 1250, double kap = 1, int tamam = 0, int bas = 0}) => ihaleDegerlendir(i,
    referans: 100, teklif: teklif == 0 ? 100 : teklif, itibar: itibar, krediNotu: kredi, kapasiteOrani: kap, tamam: tamam, basarisiz: bas);

void main() {
  setUp(() => Ses.etkin = false);

  test('ihaleler deterministik: aynı pencere aynı ihale, 3 farklı şablon, kurgusal alıcı', () {
    for (final p in [0, 1, 7, 123]) {
      final a = ihaleleriUret(p), b = ihaleleriUret(p);
      expect(a.map((i) => '${i.id}${i.sablon.id}${i.miktar}${i.alici}${i.butceCarpani}'), b.map((i) => '${i.id}${i.sablon.id}${i.miktar}${i.alici}${i.butceCarpani}'));
      expect(a.map((i) => i.sablon.id).toSet().length, 3);
      for (final i in a) {
        expect((i.kamu ? kamuAlicilar : ozelAlicilar), contains(i.alici));
        expect(ihaleBul(i.id)!.baslik, i.baslik);
      }
    }
    // Aynı gün iki oyuncu aynı listeyi görür.
    expect(acikIhaleler(42).map((i) => i.id), acikIhaleler(42).map((i) => i.id));
    expect(acikIhaleler(42), isNotEmpty);
    for (final i in acikIhaleler(42)) {
      expect(i.acilis <= 42 && 42 <= i.kapanis, isTrue);
    }
    expect(ihaleBul(-1), isNull);
    expect(ihaleBul(9), isNull, reason: 'slot 9 yok');
  });

  test('görevdeki örneklerin hepsi var', () {
    final basliklar = <String>{};
    for (var p = 0; p < 3000; p++) {
      for (final i in ihaleleriUret(p)) {
        basliklar.add(i.baslik);
      }
    }
    for (final b in [
      '100.000 ekmek teslimatı',
      '50 ton un tedariki',
      '1 milyon tekstil ürünü üretimi',
      '200 araçlık taşıma sözleşmesi',
      '10.000 kişilik yemek organizasyonu',
      '500 konutluk inşaat projesi'
    ]) {
      expect(basliklar, contains(b));
    }
    expect(basliklar.any((b) => b.startsWith('Uzun süreli lojistik anlaşması')), isTrue);
    expect(ihaleSablonlari.map((s) => s.tur).toSet(), IhaleTuru.values.toSet());
  });

  test('puan fiyata, güvenilirliğe, kapasiteye ve teslimat geçmişine göre değişir', () {
    final i = ihaleBulSablon('ekmek', 0, kamu: false);
    final butce = 100 * i.butceCarpani;
    final ucuz = puan(i, teklif: 90), pahali = puan(i, teklif: butce - 1);
    expect(ucuz.fiyat, greaterThan(pahali.fiyat));
    expect(ucuz.toplam, greaterThan(pahali.toplam));
    expect(puan(i, itibar: 90).toplam, greaterThan(puan(i, itibar: 30).toplam));
    expect(puan(i, kredi: 1800).toplam, greaterThan(puan(i, kredi: 600).toplam));
    expect(puan(i, kap: 1).toplam, greaterThan(puan(i, kap: 0.6).toplam));
    expect(puan(i, tamam: 10).toplam, greaterThan(puan(i, bas: 10).toplam));
    expect(puan(i, tamam: 0).gecmis, closeTo(50, 1e-9));
    // Sabit eşik: aynı girdi hep aynı sonuç.
    expect(puan(i, teklif: 95).toplam, puan(i, teklif: 95).toplam);
    expect(puan(i, teklif: 100).kazandi, isTrue);
    expect(puan(i, teklif: 100, kap: 0.55, itibar: 30, kredi: 700, bas: 5).kazandi, isFalse, reason: 'zayıf şirket eşiği geçemez');
  });

  test('elenme kuralları: bütçe, aşırı düşük teklif, kapasite, kamuda itibar', () {
    final ozel = ihaleBulSablon('ekmek', 0, kamu: false), kamu = ihaleBulSablon('ekmek', 0, kamu: true);
    expect(puan(ozel, teklif: 100 * ozel.butceCarpani + 1).girdi, isFalse);
    expect(puan(ozel, teklif: 60).girdi, isFalse);
    expect(puan(ozel, teklif: 60).red, contains('düşük'));
    expect(puan(ozel, kap: 0.4).girdi, isFalse);
    expect(puan(kamu, itibar: 10).girdi, isFalse);
    expect(puan(ozel, itibar: 10).girdi, isTrue, reason: 'özel ihalede itibar sınırı yok');
    expect(puan(ozel, teklif: -5).girdi, isFalse);
    expect(puan(ozel, teklif: double.nan).girdi, isFalse);
  });

  test('kademeli açılış: yeni oyuncuya ihale görünmez', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    expect(o.ihaleAcik, isFalse);
    o.enYuksekDeger = ihaleAcilisDegeri;
    expect(o.ihaleAcik, isTrue);
    expect(Ozellikler.ihale, isTrue);
  });

  test('mal ihalesi: teklif, kazanma, gerçek stoktan teslim, gelir + itibar, tek yerden muhasebe', () {
    final o = zengin('Bakkal');
    final f = unFabrikasi(o, 5000);
    final i = ihaleBulSablon('un', 0);
    gunAyarla(o, i.acilis);
    expect(acikIhaleler(o.bugun).map((x) => x.id), contains(i.id));
    expect(o.ihaleKapasiteOrani(i), 1);
    final fiyat = o.ihaleVarsayilanTeklif(i);
    expect(o.ihaleOnizleme(i, fiyat).kazandi, isTrue);
    expect(o.ihaleTeklifVer(i.id, fiyat), isNull);
    expect(o.ihaleDurumu.teklifler[i.id], fiyat);
    expect(o.ihaleTeklifVer(i.id, 1), isNotNull, reason: 'aşırı düşük teklif reddedilir');
    expect(o.ihaleDurumu.teklifler[i.id], fiyat);
    final paraOnce = o.para;
    final merkezGelirOnce = o.merkez.fold(0.0, (t, h) => t + h.gelir), smmOnce = o.merkez.fold(0.0, (t, h) => t + h.smm);
    o.sube.stok = 0;
    final satisOnce = o.toplamSatis;
    // Kapanıştan sonra sonuç; kazanılır ve stoktan teslim edilir.
    o.ilerle(gunSuresi * (i.kapanis - o.bugun + 2));
    final d = o.ihaleDurumu;
    expect(d.teklifler, isEmpty);
    expect(d.sozlesmeler, isEmpty, reason: 'ilk gün tamamen teslim edildi');
    expect(d.gecmis, hasLength(1));
    expect(d.gecmis.single.zamaninda, isTrue);
    expect(d.tamam, 1);
    expect(d.itibar, greaterThan(50));
    final net = i.miktar * fiyat;
    expect(d.gecmis.single.gelir, closeTo(net, 0.01));
    expect(f.adet('un'), closeTo(5000 - i.miktar, 1e-6), reason: 'teslimat gerçek stoktan düşer');
    expect(o.merkez.fold(0.0, (t, h) => t + h.gelir) - merkezGelirOnce, closeTo(net, 0.01));
    expect(o.merkez.fold(0.0, (t, h) => t + h.smm) - smmOnce, greaterThanOrEqualTo(i.miktar * 380 - 0.01));
    expect(o.toplamSatis - satisOnce, greaterThanOrEqualTo(net - 0.01));
    expect(o.para, greaterThan(paraOnce - 1e8), reason: 'gelir kasaya girdi (KDV dahil)');
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('zamanında tamamlama: itibar ve kredi notu artar, geçmişe yazılır', () {
    final o = zengin('Bakkal');
    unFabrikasi(o, 5000);
    final i = ihaleBulSablon('un', 0);
    gunAyarla(o, 5);
    o.sube.stok = 0;
    o.ihaleDurumu.sozlesmeler.add(IhaleSozlesmesi(i.id, i.miktar.toDouble(), o.bugun, o.bugun + i.sure, 600));
    final gelir0 = o.merkez.last.gelir, kdv0 = o.kdvHesaplanan;
    o.ilerle(gunSuresi);
    final d = o.ihaleDurumu;
    expect(d.sozlesmeler, isEmpty);
    expect(d.tamam, 1);
    expect(d.itibar - 50, inInclusiveRange(5.0, 6.0));
    expect(o.banka.krediNotu, greaterThanOrEqualTo(1258));
    expect(d.gecmis.single.zamaninda, isTrue);
    expect(d.gecmis.single.net, closeTo(i.miktar * (600 - 380), 0.01));
    expect(o.merkez.last.gelir - gelir0, closeTo(i.miktar * 600, 0.01), reason: 'gelir merkez hesaba tek yerden yazılır');
    expect(o.kdvHesaplanan - kdv0, closeTo(i.miktar * 600 * malKdv('un'), 0.01), reason: 'satış KDV\'si hesaplanan KDV\'ye');
  });

  test('stok yetmeyen mal ihalesi süresinde bitmez: ceza, itibar ve kredi notu kaybı; para negatife düşmez', () {
    final o = zengin('Bakkal');
    final i = ihaleBulSablon('un', 0, kamu: true);
    gunAyarla(o, 5);
    o.sube.stok = 0;
    o.ihaleDurumu.sozlesmeler.add(IhaleSozlesmesi(i.id, i.miktar.toDouble(), o.bugun, o.bugun + 1, 600, oto: true));
    final smm0 = o.merkez.last.smm, itibar0 = o.ihaleDurumu.itibar, not0 = o.banka.krediNotu;
    o.ilerle(gunSuresi * 3);
    final d = o.ihaleDurumu;
    expect(d.sozlesmeler, isEmpty);
    expect(d.basarisiz, 1);
    expect(d.gecmis.single.zamaninda, isFalse);
    expect(d.itibar, lessThan(itibar0 - 10));
    expect(o.banka.krediNotu, lessThan(not0));
    final ceza = 0.15 * i.miktar * 600;
    expect(o.merkez.last.smm - smm0, closeTo(ceza, 1), reason: 'ceza = %15 x kalan tutar, SMM\'ye yazılır');
    // Para yetmezse ceza yetene kadar kesilir.
    final p = zengin('Bakkal');
    p.sube.stok = 0;
    gunAyarla(p, 5);
    p.ihaleDurumu.sozlesmeler.add(IhaleSozlesmesi(i.id, i.miktar.toDouble(), p.bugun, p.bugun + 1, 600));
    p.para = 100;
    p.ilerle(gunSuresi * 3);
    expect(p.para, greaterThanOrEqualTo(0));
    expect(p.ihaleDurumu.itibar, lessThan(itibar0 - 12), reason: 'ödenemeyen ceza ek itibar kaybı');
  });

  test('stok kısmen yeterse teslim eldeki kadar yapılır, stok negatife düşmez', () {
    final o = zengin('Bakkal');
    final f = unFabrikasi(o, 40);
    final i = ihaleBulSablon('un', 1);
    gunAyarla(o, i.acilis);
    final c = IhaleSozlesmesi(i.id, i.miktar.toDouble(), o.bugun, o.bugun + 10, 500);
    o.ihaleDurumu.sozlesmeler.add(c);
    final n = o.ihaleTeslimEt(c);
    expect(n, 40);
    expect(f.adet('un'), 0);
    expect(c.ilerleme, 40);
    expect(c.bitti, isFalse);
    expect(o.ihaleTeslimEt(c), 0, reason: 'stok yok, çoğaltma yok');
    expect(c.ilerleme, 40);
  });

  test('yemek ihalesi: mutfak kapasitesi, günlük gider ve gelir, raf kapasitesi düşer', () {
    final o = zengin('Kebapçı');
    final i = ihaleBulSablon('yemek', 0);
    gunAyarla(o, 5);
    expect(o.ihaleKapasiteOrani(i), 1);
    expect(o.ihaleRestoranCarpani(o.sube), 1);
    final c = IhaleSozlesmesi(i.id, i.miktar.toDouble(), o.bugun, o.bugun + i.sure, 120);
    o.ihaleDurumu.sozlesmeler.add(c);
    expect(o.ihaleRestoranCarpani(o.sube), lessThan(1), reason: 'mutfağın bir kısmı ihaleye ayrıldı');
    o.sube.stok = 0;
    final para0 = o.para;
    o.ilerle(gunSuresi * 2);
    expect(c.ilerleme, closeTo(2 * i.gunlukYuk, 1e-6));
    expect(c.ilerleme, lessThan(i.miktar));
    expect(c.gelir, closeTo(c.ilerleme * 120, 0.01));
    expect(c.maliyet, closeTo(c.ilerleme * o.ihaleHizmetMaliyeti(i), o.ihaleHizmetMaliyeti(i) * 2));
    expect(o.para, greaterThan(para0 - 1e7));
    o.ilerle(gunSuresi * (i.sure + 2));
    expect(o.ihaleDurumu.sozlesmeler, isEmpty);
    expect(o.ihaleDurumu.tamam, 1);
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('yemek: para yetmezse iş yapılmaz, para negatife düşmez', () {
    final o = zengin('Kebapçı');
    final i = ihaleBulSablon('yemek', 0);
    gunAyarla(o, 5);
    final c = IhaleSozlesmesi(i.id, i.miktar.toDouble(), o.bugun, o.bugun + 100, 120);
    o.ihaleDurumu.sozlesmeler.add(c);
    o.sube.stok = 0;
    o.para = 5000;
    o.ilerle(gunSuresi * 2);
    expect(o.para, greaterThanOrEqualTo(0));
    expect(c.ilerleme, lessThan(i.gunlukYuk * 2), reason: 'giderini ödeyemeyince ilerleme yavaşlar');
  });

  test('kapasitesiz hizmet ihalesine teklif verilemez (filo ve inşaat)', () {
    final o = zengin('Bakkal');
    for (final s in ['tasima', 'lojistik', 'insaat', 'yemek']) {
      final i = ihaleBulSablon(s, 0);
      gunAyarla(o, i.acilis);
      expect(o.ihaleKapasiteOrani(i), 0, reason: s);
      expect(o.ihaleTeklifVer(i.id, o.ihaleReferans(i)), contains('Kapasite'));
    }
  });

  test('teklif kuralları: kapalı ihale, çift kazanç, teklif geri çekme', () {
    final o = zengin('Bakkal');
    unFabrikasi(o, 5000);
    final i = ihaleBulSablon('un', 0);
    gunAyarla(o, i.kapanis + 3);
    expect(o.ihaleTeklifVer(i.id, 500), contains('açık değil'));
    gunAyarla(o, i.acilis);
    expect(o.ihaleTeklifVer(i.id, o.ihaleVarsayilanTeklif(i)), isNull);
    o.ihaleTeklifGeri(i.id);
    expect(o.ihaleDurumu.teklifler, isEmpty);
    expect(o.ihaleTeklifVer(i.id, double.nan), isNotNull);
  });

  test('kayıt: gidiş dönüş, geçmiş en çok 50, eski kayıt ve bozuk veri açılır', () {
    final o = zengin('Bakkal');
    final i = ihaleBulSablon('un', 0);
    final d = o.ihaleDurumu
      ..itibar = 63.5
      ..tamam = 4
      ..basarisiz = 1
      ..tanitildi = true
      ..teklifler[i.id] = 480.5
      ..sozlesmeler.add(IhaleSozlesmesi(i.id, 100, 3, 20, 470, ilerleme: 30, gelir: 14100, maliyet: 11400, oto: false));
    for (var k = 0; k < 70; k++) {
      d.kayitEkle(IhaleKaydi(i.id, 1000.0 + k, 100, k % 2 == 0, k));
    }
    expect(d.gecmis, hasLength(IhaleDurumu.enFazlaGecmis));
    final (y, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(jsonEncode(y.ihaleDurumu.toJson()), jsonEncode(d.toJson()));
    expect(y.ihaleDurumu.sozlesmeler.single.oto, isFalse);
    expect(y.ihaleDurumu.gecmis, hasLength(50));
    expect(o.kaydet(DateTime(2027)).length, lessThan(200000), reason: 'bulut sınırı');
    // Eski kayıt: ih anahtarı yok.
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>..remove('ih');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.ihaleDurumu.bos, isTrue);
    expect(e.ihaleAcik, isTrue, reason: 'değer eşiği kayıttan gelir');
    // Bozuk veri atlanır.
    j['ih'] = {
      'i': 'x',
      'c': [1],
      'b': {'abc': 5, '${i.id}': -3, '99999999': 4},
      's': [
        [1, 2],
        'xx',
        null
      ],
      'g': [
        [1, 2, 3, 4, 'a']
      ]
    };
    final (b, _) = Oyun.yukle(jsonEncode(j));
    expect(b.ihaleDurumu.itibar, 50);
    expect(b.ihaleDurumu.sozlesmeler, isEmpty);
    expect(b.ihaleDurumu.teklifler, isEmpty);
    expect(b.ihaleDurumu.gecmis, isEmpty);
  });

  test('çevrimdışı ilerleme: bir saatlik ilerlemede teklif sonuçlanır ve sözleşme biter', () {
    final o = zengin('Bakkal');
    unFabrikasi(o, 5000);
    final i = ihaleBulSablon('un', 0);
    gunAyarla(o, i.acilis);
    expect(o.ihaleTeklifVer(i.id, o.ihaleVarsayilanTeklif(i)), isNull);
    o.sube.stok = 0;
    o.ilerle(3600);
    expect(o.ihaleDurumu.teklifler, isEmpty);
    expect(o.ihaleDurumu.tamam, 1);
    expect(o.para.isFinite && o.deger.isFinite, isTrue);
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('itibar diğer sistemlerle bağlı: kredi notu ve ihale puanı', () {
    final o = zengin('Bakkal');
    final i = ihaleBulSablon('ekmek', 0, kamu: false);
    final once = o.ihaleOnizleme(i, o.ihaleReferans(i)).guven;
    o.ihaleDurumu.itibar = 90;
    expect(o.ihaleOnizleme(i, o.ihaleReferans(i)).guven, greaterThan(once));
    o.banka.krediNotu = 1800;
    expect(o.ihaleOnizleme(i, o.ihaleReferans(i)).guven, greaterThan(once + 20));
  });

  testWidgets('ihale ekranı çizilir: giriş kartı kademeli, sayfa tanıtım ve teklif', (t) async {
    t.view.physicalSize = const Size(360, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = zengin('Bakkal');
    unFabrikasi(o, 5000);
    final i = ihaleBulSablon('un', 0);
    gunAyarla(o, i.acilis);
    final yeni = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: ListView(children: [IhaleGirisi(yeni)]))));
    expect(t.takeException(), isNull, reason: 'adim1');
    expect(find.text('İhaleler'), findsNothing, reason: 'yeni oyuncuya görünmez');
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: ListView(children: [IhaleGirisi(o)]))));
    expect(t.takeException(), isNull, reason: 'adim2');
    expect(find.text('İhaleler'), findsOneWidget);
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: IhaleSayfasi(o)));
    expect(t.takeException(), isNull, reason: 'adim3 sayfa');
    expect(find.text('Nasıl çalışır?'), findsOneWidget);
    expect(find.textContaining('ton un tedariki', skipOffstage: false), findsWidgets);
    await t.tap(find.text('Anladım'));
    await t.pump();
    expect(t.takeException(), isNull, reason: 'adim4 anladim');
    expect(find.text('Nasıl çalışır?'), findsNothing);
    await t.pumpWidget(MaterialApp(
        theme: ticaronTemasi(),
        home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => alttanAc(c, (_) => IhaleTeklifSayfasi(o, i)), child: const Text('AC'))))));
    expect(t.takeException(), isNull, reason: 'adim5 ac butonu');
    await t.tap(find.text('AC'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    final hata = t.takeException();
    if (hata != null) {
      final d = hata is FlutterError ? hata.toStringDeep() : '$hata';
      fail('Error ayrinti: ${d.replaceAll('\n', ' ')}');
    }
    expect(find.text('TEKLİF VER'), findsOneWidget);
    await t.ensureVisible(find.text('TEKLİF VER'));
    await t.tap(find.text('TEKLİF VER'));
    await t.pumpAndSettle();
    expect(o.ihaleDurumu.teklifler, contains(i.id));
  });
}
