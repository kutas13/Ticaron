import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';

void main() {
  test('kira ayın 15\'inde bir kez ödenir, ay sonunda tekrar çekilmez', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3))..para = 5000000;
    final s = o.subeler.first..mulk = false;
    for (var i = 0; i < 13 * 60; i++) {
      o.ilerle(1);
    }
    expect(s.buAy.kira, 0);
    for (var i = 0; i < 2 * 60; i++) {
      o.ilerle(1);
    }
    final kira = s.buAy.kira;
    expect(kira, greaterThan(0));
    expect(o.kiraAyi, o.ay);
    final (yeni, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(yeni.kiraAyi, yeni.ay);
    expect(yeni.ayGunu, o.ayGunu);
    for (var i = 0; i < 14 * 60; i++) {
      o.ilerle(1);
    }
    expect(s.buAy.kira, kira);
    expect(maasGunu, 5);
  });
}
