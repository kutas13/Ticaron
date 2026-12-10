import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/province_ui.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

Oyun oyun(String meslek, {int il = 34}) =>
    Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(il), 'Deneme $meslek', rastgele: Random(7))..para = 2e8;

double ort(Iterable<double> l) => l.fold(0.0, (a, b) => a + b) / l.length;

int sira(Sektor s, int plaka) {
  final l = [...iller]..sort((a, b) => b.sektorTalebi(s).compareTo(a.sektorTalebi(s)));
  return l.indexWhere((x) => x.plaka == plaka);
}

Sektor sk(String ad) => sektorler.firstWhere((s) => s.ad == ad);

void main() {
  setUp(() => Ses.etkin = false);

  test('81 ilin hepsinde tüm alanlar geçerli aralıkta', () {
    expect(ilVerileri, hasLength(81));
    expect(iller, hasLength(81));
    for (final il in iller) {
      final v = il.veri;
      expect(v.plaka, il.plaka, reason: il.ad);
      expect(v.nufusBin, inInclusiveRange(50, 20000), reason: il.ad);
      expect(v.musteri, inInclusiveRange(0.7, 1.7), reason: il.ad);
      expect(v.alimGucu, inInclusiveRange(1, 100), reason: il.ad);
      expect(v.kira, inInclusiveRange(0.4, 2.6), reason: il.ad);
      expect(v.maas, inInclusiveRange(0.8, 1.4), reason: il.ad);
      for (final x in [v.turizm, v.sanayi, v.tarim, v.lojistik, v.rekabet]) {
        expect(x, inInclusiveRange(1, 100), reason: il.ad);
      }
      expect(RegExp(r'^[LHOD]*$').hasMatch(v.altyapi), isTrue, reason: il.ad);
      expect(v.arsa, inInclusiveRange(1000, 40000), reason: il.ad);
      expect(v.gayrimenkul, inInclusiveRange(20000, 70000), reason: il.ad);
      expect(v.fiyatSeviyesi, inInclusiveRange(0.9, 1.15), reason: il.ad);
      expect(v.buyume, inInclusiveRange(0, 8), reason: il.ad);
      expect(v.gayrimenkul, greaterThan(v.arsa), reason: il.ad);
      for (final s in sektorler) {
        expect(il.sektorTalebi(s), inInclusiveRange(0.5, 2.4), reason: '${il.ad} ${s.ad}');
        expect(il.firsatSkoru(s), inInclusiveRange(5, 99), reason: '${il.ad} ${s.ad}');
      }
      expect(il.rekabetCarpani, inInclusiveRange(0.8, 1.2), reason: il.ad);
      expect(il.buyukluk, inInclusiveRange(0, 2));
      expect(il.ozet, isNotEmpty);
    }
  });

  test('Il API tablodan türer, ülke ortalaması eski dengeye yakın kalır', () {
    for (final il in iller) {
      expect(il.talep, il.veri.musteri);
      expect(il.kira, il.veri.kira);
    }
    expect(ilBul(34).buyukluk, 2);
    expect(ilBul(62).buyukluk, 0);
    expect(ort(iller.map((i) => i.talep)), inInclusiveRange(0.95, 1.12), reason: 'eski ortalama 1,02');
    expect(ort(iller.map((i) => i.kira)), inInclusiveRange(0.7, 0.9), reason: 'eski ortalama 0,79');
    expect(ort(iller.map((i) => i.veri.maas)), inInclusiveRange(0.93, 1.02));
    expect(ort(iller.map((i) => i.veri.fiyatSeviyesi)), inInclusiveRange(0.97, 1.02));
    for (final s in sektorler) {
      expect(ort(iller.map((i) => i.sektorTalebi(s))), inInclusiveRange(0.9, 1.1), reason: s.ad);
    }
    // En az bir ilin her bölgede olması ve her bölgenin 81 ile eşleşmesi
    expect(bolgeler.values.fold(0, (a, b) => a + b.length), 81);
  });

  test('belirtilen il avantajları', () {
    expect(sira(sk('Turizm'), 7), 0, reason: 'Antalya turizmde birinci');
    expect(sira(sk('Tarım ve hayvancılık'), 42), 0, reason: 'Konya tarımda birinci');
    expect(sira(sk('Otomotiv ve ulaşım'), 16), lessThan(2), reason: 'Bursa otomotivde ilk ikide');
    expect(sira(sk('Sanayi ve zanaat'), 27), lessThan(2), reason: 'Gaziantep sanayide ilk ikide');
    expect(sira(sk('Finans'), 34), 0, reason: 'İstanbul finansta birinci');
    expect(sira(sk('Perakende'), 34), 0, reason: 'İstanbul ticarette birinci');
    expect(ilBul(6).sektorTalebi(sk('Hizmet')), greaterThan(1.2), reason: 'Ankara kamu/hizmet');
    expect(sira(sk('Enerji ve maden'), 41), lessThan(3), reason: 'Kocaeli sanayi ve liman');
    expect(ilBul(35).veri.liman && ilBul(33).veri.liman && ilBul(41).veri.liman, isTrue);
    expect(ilBul(7).veri.havalimani, isTrue);
    expect(ilBul(53).tarimOrani, greaterThan(0.7), reason: 'Rize çay');
    expect(ilBul(61).tarimOrani, greaterThan(0.5), reason: 'Trabzon fındık');
    expect(ilBul(34).veri.nufusBin, greaterThan(ilBul(6).veri.nufusBin));
    expect(ilBul(7).veri.turizm, greaterThan(90));
    expect(ilBul(42).veri.tarim, greaterThan(90));
    expect(ilBul(27).veri.sanayi, greaterThan(90));
    expect(ilBul(34).veri.alimGucu, greaterThan(ilBul(65).veri.alimGucu), reason: 'doğu illeri daha düşük alım gücü');
    expect(ilBul(34).veri.kira, greaterThan(ilBul(30).veri.kira));
    expect(ilBul(34).veri.arsa, greaterThan(ilBul(30).veri.arsa));
  });

  test('aynı sektör farklı illerde farklı kârlılık, her ilde her sektör aynı değil', () {
    for (final s in sektorler) {
      final l = [for (final il in iller) il.firsatSkoru(s)];
      expect(l.reduce(max) - l.reduce(min), greaterThan(12), reason: s.ad);
    }
    for (final il in iller) {
      final l = [for (final s in sektorler) il.firsatSkoru(s)];
      expect(l.reduce(max) - l.reduce(min), greaterThan(4), reason: il.ad);
    }
    final ant = ilBul(7).firsatlar(), kon = ilBul(42).firsatlar();
    expect(ant.first.$1.ad, 'Turizm');
    expect(kon.first.$1.ad, 'Tarım ve hayvancılık');
    expect(ant.last.$1.ad, isNot('Turizm'));
    // Etiketler her ikisinden de çıkar
    final etiketler = {for (final il in iller) for (final s in sektorler) firsatEtiketi(il.firsatSkoru(s))};
    expect(etiketler, containsAll(['Kârlı', 'Orta', 'Zayıf']));
  });

  test('veri gerçek hesaplara bağlı: talep, kira, maaş, fiyat, mülk, fabrika, nakliye, turizm, tarım', () {
    final a = oyun('Bakkal', il: 34), b = oyun('Bakkal', il: 30);
    expect(a.kiraBrut(a.sube), greaterThan(b.kiraBrut(b.sube) * 3));
    final olcu = a.ilTalebi(a.sube) / b.ilTalebi(b.sube);
    expect(olcu, closeTo(ilBul(34).talep * ilBul(34).sektorTalebi(sk('Perakende')) * ilBul(34).rekabetCarpani / (ilBul(30).talep * ilBul(30).sektorTalebi(sk('Perakende')) * ilBul(30).rekabetCarpani), 1e-9));
    // Talep ilin sektörüne göre değişir: aynı iki ilde turizm ile perakende ters yönde olabilir.
    final p1 = oyun('Pansiyon', il: 7), p2 = oyun('Pansiyon', il: 40);
    expect(p1.talep(p1.sube), greaterThan(p2.talep(p2.sube)));
    expect(p1.ilTalebi(p1.sube), greaterThan(p2.ilTalebi(p2.sube) * 1.5));
    // Maaş
    expect(piyasaMaasi('kasiyer', 34), closeTo(rolBul('kasiyer').maas * ilBul(34).veri.maas, 1e-9));
    expect(piyasaMaasi('kasiyer', 34), greaterThan(piyasaMaasi('kasiyer', 62)));
    // Fiyat farkı
    final tarla = meslekBul('Bakkal');
    expect(ilFiyatFarki(ilBul(34), tarla), closeTo(ilBul(34).veri.fiyatSeviyesi, 1e-9));
    expect(ilFiyatFarki(ilBul(34), tarla), greaterThan(ilFiyatFarki(ilBul(30), tarla)));
    // Mülk
    expect(a.ilMulkFiyati(34), greaterThan(a.ilMulkFiyati(30) * 1.8));
    expect(a.ilMulkFiyati(34, arsa: true), lessThan(a.ilMulkFiyati(34)));
    expect(a.daireM2Fiyati(34), a.ilMulkFiyati(34));
    // Fabrika
    expect(ilBul(41).fabrikaMaliyeti, lessThan(ilBul(30).fabrikaMaliyeti));
    final t = fabrikaTurleri.first;
    expect(a.fabrikaKurulumUcreti(t, ilBul(34)), greaterThan(a.fabrikaKurulumUcreti(t, ilBul(30))));
    // Nakliye
    expect(a.lojistikCarpani(34, 41), lessThan(a.lojistikCarpani(30, 62)));
    // Turizm sezonu: Antalya yazı çok hareketli, kışı sönük; iç bölge belirgin dalgalanmaz
    final pansiyon = meslekBul('Pansiyon');
    expect(mevsimCarpani(pansiyon, 7, 2), greaterThan(mevsimCarpani(pansiyon, 40, 2)));
    expect(mevsimCarpani(pansiyon, 7, 2) / mevsimCarpani(pansiyon, 7, 0), greaterThan(mevsimCarpani(pansiyon, 40, 2) / mevsimCarpani(pansiyon, 40, 0)));
    // Tarım
    final k = oyun('Seracı', il: 42), i = oyun('Seracı', il: 34);
    (k.mekanik(k.sube) as TarimDurumu).ekili = 10;
    (i.mekanik(i.sube) as TarimDurumu).ekili = 10;
    expect(k.hasatTahmini(k.sube) / i.hasatTahmini(i.sube), closeTo(ilBul(42).tarimVerimi / ilBul(34).tarimVerimi, 1e-9));
    expect(k.hasatTahmini(k.sube), greaterThan(i.hasatTahmini(i.sube)));
  });

  test('ekonomik büyüme: yıllık yavaş değişir, olayla kayar, sınırlıdır', () {
    final o = oyun('Bakkal');
    expect(o.ilEndeksi(7), 1.0);
    final talep0 = o.ilTalebi(o.sube);
    // 10 yıl
    for (var y = 0; y < 10; y++) {
      o.ilYillikGuncelle();
    }
    expect(o.ilEkonomiYili, greaterThan(2030));
    for (final il in iller) {
      expect(o.ilEndeksi(il.plaka), inInclusiveRange(0.75, 1.5));
    }
    // Hızlı büyüyen il (Antalya %5) yavaş büyüyenden (Hakkari %2) öne geçer; değişim yavaş kalır.
    expect(o.ilEndeksi(7), greaterThan(o.ilEndeksi(30)));
    expect((o.ilEndeksi(7) - 1).abs(), lessThan(0.35));
    expect(o.ilTalebi(o.sube) / talep0, inInclusiveRange(0.7, 1.4));
    // Olay etkisi (G08 için)
    final e = o.ilEndeksi(35);
    o.ilEndeksiKaydir(35, -0.05);
    expect(o.ilEndeksi(35), lessThan(e));
    final r0 = o.ilBuyumeOrani(35);
    o.ilBuyumeSoku(35, -3);
    expect(o.ilBuyumeOrani(35), closeTo(r0 - 3, 1e-9));
    o.ilBuyumeSoku(35, -100);
    expect(o.ilBuyumeOrani(35), closeTo(ilBul(35).veri.buyume - 8, 1e-9), reason: 'sınırlı');
    o.ilEndeksiKaydir(35, -0.9);
    expect(o.ilEndeksi(35), 0.75);
    // Kira ve mülk endeksle kayar
    final yuksek = o.ilMulkFiyati(7);
    o.ilEndeksiKaydir(7, 0.1);
    expect(o.ilMulkFiyati(7), greaterThan(yuksek));
  });

  test('yeni yıla girince ekonomi bir kez güncellenir', () {
    final o = oyun('Bakkal');
    o.ilerle(aySuresi * 12 + 2);
    expect(o.tarih.yil, baslangicYili + 1);
    expect(o.ilEkonomiYili, baslangicYili + 1);
    expect(o.ilEkonomiEndeksi, isNotEmpty);
    expect(o.ilEndeksi(7), greaterThan(o.ilEndeksi(30)));
  });

  test('kayıt-yükleme gidiş dönüşü, küçük yer kaplar, eski kayıt açılır', () {
    final o = oyun('Bakkal');
    final bos = o.kaydet(DateTime(2027));
    expect(jsonDecode(bos).containsKey('ile'), isFalse, reason: 'değişmeyen il kayda yazılmaz');
    o
      ..ilEndeksiKaydir(7, 0.08)
      ..ilEndeksiKaydir(30, -0.04)
      ..ilBuyumeSoku(7, 2.5);
    o.ilEkonomiYili = 2030;
    final json = o.kaydet(DateTime(2027));
    final (y, _) = Oyun.yukle(json);
    expect(y.ilEndeksi(7), closeTo(o.ilEndeksi(7), 0.001));
    expect(y.ilEndeksi(30), closeTo(o.ilEndeksi(30), 0.001));
    expect(y.ilBuyumeOrani(7), closeTo(o.ilBuyumeOrani(7), 0.1));
    expect(y.ilEkonomiYili, 2030);
    expect(y.ilEndeksi(34), 1.0);
    // Tam 81 il değişse de kayıtta küçük yer
    for (final il in iller) {
      o.ilEndeksiKaydir(il.plaka, 0.01 * (il.plaka % 5));
    }
    expect(jsonEncode(jsonDecode(o.kaydet(DateTime(2027)))['ile']).length, lessThan(2500));
    // Eski kayıt: 'ile' yok
    final j = jsonDecode(json) as Map<String, dynamic>..remove('ile');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.ilEndeksi(7), 1.0);
    expect(e.ilBuyumeOrani(7), ilBul(7).veri.buyume);
    // Bozuk kayıt çökertmez ve sınırlanır
    j['ile'] = {
      'e': {'7': 99999, 'abc': 1, '200': 1100, '9': 'x'},
      's': {'7': -5000},
      'y': 'bozuk'
    };
    final (b, _) = Oyun.yukle(jsonEncode(j));
    expect(b.ilEndeksi(7), 1.5);
    expect(b.ilBuyumeOrani(7), ilBul(7).veri.buyume - 8);
    expect(b.ilEndeksi(9), 1.0);
  });

  test('para ve stok oyun akarken bozulmaz (il verisi bağlandıktan sonra)', () {
    final o = oyun('Bakkal', il: 7);
    o.ilerle(gunSuresi * 40);
    expect(o.para.isFinite && o.deger.isFinite, isTrue);
    for (final s in o.subeler) {
      expect(s.stok, greaterThanOrEqualTo(0));
    }
  });

  testWidgets('harita katmanları ve il ekonomi kartı telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = oyun('Bakkal', il: 7)..fabrikaKur(fabrikaTurleri.first, ilBul(41));
    o.depoAc(ilBul(34));
    var secili = 7;
    await t.pumpWidget(MaterialApp(
      theme: ticaronTemasi(),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (c, set) => ListView(children: [
            HaritaKatmanliGorunum(o, secili: secili, onSec: (il) => set(() => secili = il.plaka)),
            IlEkonomiKarti(o, ilBul(secili)),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    for (final k in haritaKatmanlari) {
      expect(find.byKey(ValueKey('katman_${k.id}')), findsOneWidget);
    }
    // Fırsat katmanı açılınca sektör seçimi görünür
    expect(find.byKey(const ValueKey('sektor_0')), findsNothing);
    await t.tap(find.byKey(const ValueKey('katman_firsat')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('sektor_0')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('sektor_1')));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const ValueKey('katman_depo')));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    expect(find.text('Antalya ekonomisi'), findsOneWidget);
    expect(find.textContaining('Sektör fırsatları'), findsOneWidget);
    await t.scrollUntilVisible(find.text('TÜM SEKTÖRLER'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('TÜM SEKTÖRLER'), findsOneWidget);
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: SektorFirsatlari(o, ilBul(7)))));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Antalya: sektör fırsatları'), findsOneWidget);
    expect(find.textContaining('(sende var)'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
