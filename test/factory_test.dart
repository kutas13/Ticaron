import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

/// Zengin ve bütün fabrika türleri açık bir oyun.
Oyun zengin([int tohum = 7]) {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(tohum));
  o
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  return o;
}

FabrikaTuru tur(String id) => fabrikaTuruBul(id)!;

/// Fabrikanın kendi net değeri: stok + yarı mamul + makine-bina - ödenmemiş gider.
double fabrikaNet(Fabrika f) => f.stokDegeri + f.havuz + f.yatirim - f.odenecek;

void tutarli(Oyun o) {
  for (final f in o.fabrikalar) {
    for (final e in f.stok.entries) {
      expect(e.value, greaterThan(0), reason: '${f.ad} ${e.key}');
      expect(f.maliyet[e.key], isNotNull);
      expect(f.maliyet[e.key]!, greaterThanOrEqualTo(0));
    }
    expect(f.havuz, greaterThanOrEqualTo(-1e-6));
    expect(f.odenecek, greaterThanOrEqualTo(-1e-6));
    expect(f.yatirim, greaterThanOrEqualTo(f.toplamYatirim * 0.4 - 1e-6));
    expect(f.ilerleme, inInclusiveRange(0, 1));
  }
  for (final v in o.fabrikaSevkleri) {
    expect(v.adet, greaterThan(0));
  }
  for (final s in o.subeler) {
    expect(s.stok, greaterThanOrEqualTo(0));
    expect(s.urunStok.toplam, closeTo(s.stok, 1e-6));
  }
  for (final d in o.depolar) {
    for (final e in d.stok.entries) {
      expect(e.value, greaterThanOrEqualTo(0));
      expect(d.urunStok[e.key]!.toplam, closeTo(e.value, 1e-6));
    }
  }
  expect(o.para.isFinite && o.deger.isFinite, isTrue);
}

void main() {
  setUp(() => Ses.etkin = false);

  test('katalog: 12 tür, her reçetenin mal kimlikleri geçerli, farklı gider ve kapasite', () {
    expect(fabrikaTurleri, hasLength(12));
    for (final t in fabrikaTurleri) {
      expect(t.receteler, isNotEmpty, reason: t.id);
      for (final r in t.receteler) {
        expect(gecerliMal(r.cikti), isTrue, reason: '${t.id} ${r.cikti}');
        expect(r.miktar, greaterThan(0));
        for (final g in r.girdi.keys) {
          expect(gecerliMal(g), isTrue, reason: '${t.id} $g');
        }
        // Bir parti depoya sığmalı.
        final palet = r.miktar / malPaletBasi(r.cikti) + r.girdi.entries.fold(0.0, (x, e) => x + e.value / malPaletBasi(e.key));
        expect(palet, lessThan(t.stokPalet), reason: '${t.id} ${r.ad}');
      }
    }
    for (final alan in <double Function(FabrikaTuru)>[(t) => t.kurulum, (t) => t.elektrik, (t) => t.bakim, (t) => t.sure, (t) => t.stokPalet, (t) => t.isci.toDouble()]) {
      expect(fabrikaTurleri.map(alan).toSet().length, greaterThan(5));
    }
    // Zincir: buğday → un → ekmek (market).
    expect(tur('tarim').receteler.any((r) => r.cikti == 'Çiftçi:0'), isTrue);
    expect(tur('un').receteler.first.girdi.keys, contains('Çiftçi:0'));
    expect(tur('ekmek').receteler.first.girdi.keys, contains('un'));
    expect(tur('ekmek').receteler.first.cikti, 'Bakkal:0');
  });

  test('türler şirket değeri ve aşamayla kademeli açılır; kurulum değeri korur', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(1))..para = 1e9;
    o.enYuksekDeger = 1e6;
    expect(o.fabrikaTuruAcik(tur('tarim')), isTrue);
    expect(o.fabrikaTuruAcik(tur('un')), isFalse);
    expect(o.fabrikaKur(tur('un'), ilBul(42)), isNull);
    final once = o.deger;
    final f = o.fabrikaKur(tur('tarim'), ilBul(42));
    expect(f, isNotNull);
    expect(o.deger, closeTo(once, 1), reason: 'para yatırıma dönüştü');
    expect(f!.isci, f.gerekenIsci);
    o.enYuksekDeger = 1e10;
    expect(o.fabrikaLimiti, fabrikaSiniri[o.asama]);
    while (o.fabrikalar.length < o.fabrikaLimiti) {
      expect(o.fabrikaKur(tur('ekmek'), ilBul(34)), isNotNull);
    }
    expect(o.fabrikaKurSorunu(tur('ekmek'), ilBul(34)), isNotNull);
    expect(o.fabrikaKur(tur('ekmek'), ilBul(34)), isNull);
  });

  test('ham madde yoksa üretim durur, stok ve yarı mamul negatife düşmez', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('un'), ilBul(42))!;
    o.ilerle(45);
    expect(f.durum, FabrikaDurumu.hammaddeYok);
    expect(f.stok, isEmpty);
    expect(f.buAy.uretim, 0);
    expect(f.ilerleme, 0);
    // Yarım parti kadar buğday da yetmez.
    f.ekle('Çiftçi:0', 50, 150);
    o.ilerle(45);
    expect(f.buAy.uretim, 0);
    expect(f.adet('Çiftçi:0'), 50);
    // İşçi yoksa da durur.
    f.ekle('Çiftçi:0', 500, 150);
    o.isciAyarla(f, 0);
    o.ilerle(45);
    expect(f.durum, FabrikaDurumu.isciYok);
    expect(f.buAy.uretim, 0);
    tutarli(o);
  });

  test('üretim girdiyi stoktan düşer; birim maliyet ham madde + dönüşüm gideridir', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('un'), ilBul(42))!;
    final r = f.aktifRecete;
    f.ekle('Çiftçi:0', 1010, 150);
    f.ilerleme = 0.999;
    final net = fabrikaNet(f);
    o.ilerle(1);
    expect(f.buAy.uretim, 1);
    expect(f.adet('Çiftçi:0'), closeTo(1010 - 101, 1e-6));
    expect(f.adet('un'), closeTo(r.miktar, 1e-6));
    // Havuzdaki bir saniyelik gider partiye yüklendi.
    final tahakkuk = f.bugun.fold(0.0, (t, x) => t + x);
    expect(tahakkuk, greaterThan(0));
    expect(f.havuz, closeTo(0, 1e-6));
    expect(f.maliyet['un']!, closeTo((101 * 150 + tahakkuk) / r.miktar, 1e-6));
    expect(fabrikaNet(f), closeTo(net, 1e-6), reason: 'üretim değer yaratmaz, maliyeti taşır');
    // Tam kapasitede birim maliyet: girdi + aylık gider / aylık üretim.
    f.ilerleme = 0;
    final bm = o.birimMaliyet(f);
    expect(bm.hamMadde, closeTo(101 * 150 / r.miktar, 1e-6));
    expect(bm.donusum, closeTo(o.fabrikaAylikGider(f) / (o.aylikParti(f) * r.miktar), 1e-6));
    expect(bm.iscilik, greaterThan(0));
    expect(bm.elektrik, greaterThan(0));
    expect(bm.amortisman, greaterThan(0));
    // Bir gün boyunca: net değer yalnızca boşta kalan kapasite ve gün sonu ödemesiyle değişir.
    o.ilerle(gunSuresi * 1.5);
    expect(f.buAy.uretim, greaterThan(1));
    expect(f.buAy.gider, greaterThan(0), reason: 'gün sonunda giderler ödendi');
    expect(f.odenecek, lessThan(o.fabrikaAylikGider(f) / 30 * 0.6));
    tutarli(o);
  });

  test('eksik işçi üretimi yavaşlatır, otomasyon kadroyu azaltıp verimi artırır', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('ekmek'), ilBul(34))!;
    final tam = f.hiz(1);
    o.isciAyarla(f, f.gerekenIsci ~/ 2);
    expect(f.hiz(1), closeTo(tam * f.personelOrani, 1e-9));
    expect(f.personelOrani, lessThan(0.6));
    o.isciAyarla(f, f.gerekenIsci);
    final kadro = f.gerekenIsci;
    final maas = o.fabrikaMaasi(f);
    expect(o.otomasyonKur(f), isTrue);
    expect(f.gerekenIsci, lessThan(kadro));
    expect(f.isci, f.gerekenIsci);
    expect(o.fabrikaMaasi(f), lessThan(maas));
    expect(f.hiz(1), greaterThan(tam));
    // Makine hattı kapasiteyi artırır; bina büyüyünce depo büyür.
    final palet = f.kapasitePalet;
    expect(o.makineAl(f), isTrue);
    expect(f.hat, 2);
    expect(o.makineAl(f), isFalse, reason: '1. seviyede en çok 2 hat');
    expect(o.fabrikaBuyut(f), isTrue);
    expect(f.kapasitePalet, greaterThan(palet));
    expect(o.makineAl(f), isTrue);
    expect(f.toplamYatirim, greaterThan(o.fabrikaKurulumUcreti(tur('ekmek'), ilBul(34))));
  });

  test('para ve stok negatife düşmez, çoğaltma yok', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('ekmek'), ilBul(34))!;
    o.para = 100;
    expect(o.hamMaddeAl(f, 'un', 50), isFalse);
    expect(o.para, 100);
    expect(o.fabrikaSevkleri, isEmpty);
    expect(o.fabrikaBuyut(f), isFalse);
    expect(o.makineAl(f), isFalse);
    expect(o.arsaAl(f), isFalse);
    expect(o.para, 100);
    o.para = 1e9;
    // Yerden fazlası alınamaz.
    expect(o.hamMaddeAl(f, 'un', o.fabrikaBosYer(f, 'un') + 50), isFalse);
    expect(o.hamMaddeAl(f, 'un', 200), isTrue);
    expect(o.hamMaddeAl(f, 'gecersiz', 10), isFalse);
    o.sevkiyatlariGetir();
    expect(f.adet('un'), 200);
    // Eldekinden fazlası satılamaz ya da gönderilemez.
    final kasa = o.para;
    final gelen = o.fabrikaSat(f, 'un', 1000);
    expect(f.adet('un'), 0);
    expect(o.para - kasa, closeTo(gelen, 1e-6));
    expect(o.fabrikaSat(f, 'un', 10), 0);
    f.ekle('Bakkal:0', 100, 20);
    o.depoAc(ilBul(34));
    expect(o.fabrikadanSevk(f, 'Bakkal:0', Hedef.depo(o.depolar.first), 101), isFalse);
    expect(o.fabrikadanSevk(f, 'Bakkal:0', Hedef.depo(o.depolar.first), 100), isTrue);
    expect(o.fabrikadanSevk(f, 'Bakkal:0', Hedef.depo(o.depolar.first), 1), isFalse);
    // Yanlış dükkâna gitmez.
    f.ekle('Fırın:0', 10, 40);
    expect(o.fabrikadanSevk(f, 'Fırın:0', Hedef.sube(o.sube), 5), isFalse);
    o.sevkiyatlariGetir();
    expect(o.depolar.first.adet('Bakkal'), 100);
    expect(o.depolar.first.urunStok['Bakkal']!.maliyet(0), greaterThan(20), reason: 'nakliye maliyete eklenir');
    // Rastgele işlemler sonrası her şey tutarlı.
    final r = Random(3);
    final b = o.fabrikaKur(tur('un'), ilBul(42))!..otoTedarik = true;
    for (var i = 0; i < 60; i++) {
      switch (r.nextInt(5)) {
        case 0:
          o.hamMaddeAl(b, 'Çiftçi:0', r.nextDouble() * 400);
        case 1:
          o.fabrikaSat(b, 'un', r.nextDouble() * 200);
        case 2:
          o.fabrikayaGonder(b, f, 'un', r.nextDouble() * 100);
        case 3:
          o.isciAyarla(b, r.nextInt(b.gerekenIsci + 3));
        default:
          o.ilerle(r.nextDouble() * 20);
      }
      tutarli(o);
    }
  });

  test('zincir: tarla → un fabrikası → ekmek fabrikası → depo, kendi kendine akar', () {
    final o = zengin();
    o.depoAc(ilBul(42));
    final d = o.depolar.first;
    final tarla = o.fabrikaKur(tur('tarim'), ilBul(42))!;
    final un = o.fabrikaKur(tur('un'), ilBul(42))!;
    final ekmek = o.fabrikaKur(tur('ekmek'), ilBul(42))!;
    o.otoTedarikAyarla(tarla, true);
    o.fabrikaHedefi(tarla, 'f${un.id}');
    o.fabrikaHedefi(un, 'f${ekmek.id}');
    o.otoTedarikAyarla(ekmek, true);
    o.fabrikaHedefi(ekmek, 'd42');
    expect(o.fabrikaHedefAdi(ekmek.hedef), d.ad);
    o.ilerle(aySuresi * 0.75);
    o.sevkiyatlariGetir();
    expect(tarla.buAy.uretim + tarla.gecenAy.uretim, greaterThan(0));
    expect(un.buAy.uretim + un.gecenAy.uretim, greaterThan(0), reason: 'un kendi tarlamızın buğdayıyla');
    expect(ekmek.buAy.uretim + ekmek.gecenAy.uretim, greaterThan(0));
    expect(d.adet('Bakkal'), greaterThan(0), reason: 'ekmek depoya ulaştı');
    // Depodan dükkâna gider, müşteriye satılır.
    final s = o.sube;
    expect(o.sevkEt(d, s, min(d.adet('Bakkal'), o.bosYer(Hedef.sube(s), s.meslek))), isTrue);
    tutarli(o);
    // Yazın kendi tarlanın buğdayı piyasadan ucuz; kışın verim düşer, birim maliyet artar.
    o.ay = 7;
    final yaz = o.birimMaliyet(tarla).toplam;
    expect(yaz, lessThan(o.malDegeri('Çiftçi:0', 42)));
    o.ay = 1;
    expect(o.birimMaliyet(tarla).toplam, greaterThan(yaz));
  });

  test('üretim ürünün piyasa arzını hafifçe artırır', () {
    Oyun kur(bool fabrika) {
      final o = zengin(11);
      if (fabrika) {
        final f = o.fabrikaKur(tur('sut'), ilBul(10))!;
        o.fabrikaHedefi(f, 'p');
        f.ekle('Süt üreticisi:0', 2000, 150);
        f.ekle('ambalaj', 500, 200);
      }
      o.ilerle(gunSuresi * 3);
      return o;
    }

    final a = kur(false), b = kur(true);
    final anahtar = urunAnahtari('Bakkal', 1);
    expect(b.fabrikalar.first.buAy.uretim, greaterThan(0));
    expect(b.fabrikalar.first.buAy.gelir, greaterThan(0), reason: 'toptancıya otomatik satıldı');
    expect(b.urunPiyasalari[anahtar]!.arz, greaterThan(a.urunPiyasalari[anahtar]!.arz));
    expect(uretimArzKatkisi(0), 0);
    expect(uretimArzKatkisi(10), closeTo(0.04, 1e-9));
    expect(uretimArzKatkisi(1e6), lessThanOrEqualTo(0.25));
  });

  test('gelir ve giderler merkez hesabına ve şirket değerine yansır', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('un'), ilBul(42))!;
    f.ekle('Çiftçi:0', 1500, 150);
    o.ilerle(gunSuresi * 2);
    expect(f.buAy.uretim, greaterThan(2));
    expect(o.merkez.last.maas + o.merkez.last.fatura + o.merkez.last.kira + o.merkez.last.smm, greaterThanOrEqualTo(0));
    final satis = o.fabrikaSat(f, 'un', f.adet('un'));
    expect(satis, greaterThan(0));
    expect(o.merkez.last.gelir, greaterThan(0));
    expect(o.merkez.last.smm, greaterThan(0));
    expect(o.buAyToplam.gelir, greaterThanOrEqualTo(o.merkez.last.gelir));
    // Değer: stok, yatırım, arsa dahil.
    expect(o.stokDegeri, greaterThanOrEqualTo(o.fabrikaStokDegeri));
    final once = o.deger;
    expect(o.arsaAl(f), isTrue);
    expect(o.deger, closeTo(once, 1));
    expect(o.fabrikaKirasi(f), 0);
    // Ay kapanır: istatistik devreder.
    o.ilerle(aySuresi);
    expect(f.gecenAy.gider, greaterThan(0));
    expect(o.aylikKar.isFinite, isTrue);
    tutarli(o);
  });

  test('fabrika kapatılınca varlıklar paraya döner, yolda mal varken kapanmaz', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('un'), ilBul(42))!;
    expect(o.hamMaddeAl(f, 'Çiftçi:0', 300), isTrue);
    expect(o.fabrikaKapatSorunu(f), isNotNull);
    expect(o.fabrikaKapat(f), isFalse);
    o.sevkiyatlariGetir();
    o.ilerle(30);
    final para = o.para;
    final tahmin = o.fabrikaKapanisTutari(f);
    expect(o.fabrikaKapat(f), isTrue);
    expect(o.fabrikalar, isEmpty);
    expect(o.para - para, closeTo(tahmin, tahmin.abs() * 0.02 + 10));
    tutarli(o);
  });

  test('kayıt ve yükleme gidiş dönüşü; eski kayıt açılır; bozuk fabrika atlanır', () {
    final o = zengin();
    o.depoAc(ilBul(42));
    final a = o.fabrikaKur(tur('tarim'), ilBul(42))!;
    final b = o.fabrikaKur(tur('un'), ilBul(42))!;
    o.otoTedarikAyarla(a, true);
    o.fabrikaHedefi(a, 'f${b.id}');
    o.otomasyonKur(b);
    o.arsaAl(b);
    o.receteSec(b, 1);
    b.ekle('Çiftçi:3', 500, 140);
    o.ilerle(gunSuresi * 1.3);
    o.hamMaddeAl(b, 'Çiftçi:3', 100);
    final veri = o.kaydet(DateTime(2026));
    expect(veri.length, lessThan(200000));
    final (y, _) = Oyun.yukle(veri);
    expect(y.fabrikalar, hasLength(2));
    for (var i = 0; i < 2; i++) {
      final x = o.fabrikalar[i], z = y.fabrikalar[i];
      expect(z.toJson(), x.toJson());
    }
    expect(y.fabrikaSevkleri.length, o.fabrikaSevkleri.length);
    expect(y.deger, closeTo(o.deger, 50));
    // Yeni kurulan fabrikanın kimliği eskilerle çakışmaz.
    final c = y.fabrikaKur(tur('tarim'), ilBul(6))!;
    expect(y.fabrikalar.where((f) => f.id == c.id), hasLength(1));
    expect(y.fabrikaSevkleri.map((v) => v.hedef).toSet().difference({a.id, b.id}), isEmpty);

    // G02 kaydı (fabrika alanı yok) açılır.
    final j = jsonDecode(veri) as Map<String, dynamic>;
    final eski = Map<String, dynamic>.of(j)
      ..remove('fabrika')
      ..remove('fsevk');
    final (e, _) = Oyun.yukle(jsonEncode(eski));
    expect(e.fabrikalar, isEmpty);
    e.ilerle(gunSuresi);
    tutarli(e);

    // Bozuk ya da bilinmeyen kayıtlar atlanır.
    final bozuk = Map<String, dynamic>.of(j)
      ..['fabrika'] = [
        {'t': 'uzay', 'i': 99},
        'saçma',
        (j['fabrika'] as List).first,
      ]
      ..['fsevk'] = [
        ['yok', 1, 1, 'a', 'b', 1, 1, 1],
        42,
      ];
    final (z, _) = Oyun.yukle(jsonEncode(bozuk));
    expect(z.fabrikalar, hasLength(1));
    expect(z.fabrikaSevkleri, isEmpty);
    z.ilerle(gunSuresi);
    tutarli(z);
  });

  test('çevrimdışı ilerleme fabrikaları da işletir', () {
    final o = zengin();
    final f = o.fabrikaKur(tur('un'), ilBul(42))!;
    o.otoTedarikAyarla(f, true);
    o.fabrikaHedefi(f, 'p');
    final once = o.toplamSatis;
    final rapor = o.cevrimdisi(const Duration(minutes: 40));
    expect(rapor.gun, closeTo(2400 / gunSuresi, 1e-9));
    expect(f.buAy.uretim + f.gecenAy.uretim, greaterThan(20));
    expect(o.toplamSatis, greaterThan(once));
    expect(o.siparisSayisi, greaterThan(0), reason: 'ham madde kendiliğinden alındı');
    tutarli(o);
  });

  test('çok sayıda fabrikada performans makul', () {
    final o = zengin();
    o.depoAc(ilBul(34));
    final r = Random(9);
    for (var i = 0; i < 120; i++) {
      final t = fabrikaTurleri[i % fabrikaTurleri.length];
      final f = Fabrika(id: 1000 + i, tur: t.id, plaka: iller[r.nextInt(81)].plaka, ad: 'F$i', yatirim: t.kurulum, toplamYatirim: t.kurulum, recete: i % t.receteler.length);
      f.isci = f.gerekenIsci;
      f.otoTedarik = i.isEven;
      f.hedef = i % 3 == 0 ? 'p' : null;
      for (final e in f.aktifRecete.girdi.entries) {
        f.ekle(e.key, e.value * 3, 100);
      }
      o.fabrikalar.add(f);
    }
    final sw = Stopwatch()..start();
    o.ilerle(600);
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(15000));
    expect(o.fabrikalar.where((f) => f.buAy.uretim > 0).length, greaterThan(60));
    tutarli(o);
    final veri = o.kaydet(DateTime(2026));
    final (y, _) = Oyun.yukle(veri);
    expect(y.fabrikalar, hasLength(120));
  });
}
