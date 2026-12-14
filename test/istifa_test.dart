import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  test('sade modda çalışan mutsuz olsa da ayrılmaz; maaş ayın 1\'inde değil 5\'inde çıkar', () {
    Ses.acik = false;
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız', rastgele: Random(3))
      ..sadeMod = true
      ..para = 5000000;
    final s = o.subeler.first..kadroSerbest = true;
    s.personel.add('kasiyer');
    s.kadro.first
      ..maas = 100
      ..mutluluk = 0;
    for (var i = 0; i < 3 * 60; i++) {
      o.ilerle(1);
    }
    expect(o.maasAyi, isNot(o.ay), reason: 'ilk günlerde maaş ödenmez');
    for (var i = 0; i < 25 * 60; i++) {
      o.ilerle(1);
    }
    expect(o.maasAyi, o.ay);
    expect(s.kadro, hasLength(1));
    expect(maasGunu, 5);
  });
}
