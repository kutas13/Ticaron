import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/home.dart';

void main() {
  Oyun yeni() => Oyun.yeni('D', 0, meslekBul('Bakkal'), ilBul(34), 'Z', rastgele: Random(3))..sadeMod = true;

  test('küçük, orta, büyük: fiyat ve tahmini kazanç artar; mesleklerin fiyatı farklı', () {
    final o = yeni()..para = 1e9;
    final il = ilBul(34);
    for (final ad in ['Manav', 'Oto yıkama', 'Berber']) {
      final m = meslekBul(ad);
      expect(o.subeUcreti(il, m, 1), greaterThan(o.subeUcreti(il, m, 0)));
      expect(o.subeUcreti(il, m, 2), greaterThan(o.subeUcreti(il, m, 1)));
      final k = o.subeTahmini(il, m, 0).kazanc, b = o.subeTahmini(il, m, 2).kazanc;
      expect(k, greaterThan(0), reason: '$ad küçük dükkan kâr etmeli');
      expect(b, greaterThan(k));
    }
    expect(o.subeUcreti(il, meslekBul('Oto yıkama')), greaterThan(o.subeUcreti(il, meslekBul('Manav'))));
    expect(o.subeAc(meslekBul('Manav'), il, yeniZincir: 'Yeşil Manav', boyut: 2), isTrue);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.subeler.last.boyut, 2);
    expect(geri.subeler.first.boyut, 0);
  });

  testWidgets('boyut seçimi telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: BoyutSecimi(yeni(), ilBul(34), meslekBul('Oto yıkama')))));
    expect(find.text('Küçük'), findsOneWidget);
    expect(find.text('Büyük'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
