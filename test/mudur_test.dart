import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/board.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';

void main() {
  test('Yönetim Kurulu müdürü alınınca iş mekaniği müdüre bırakılabilir', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Berber'), ilBul(34), 'The Best', rastgele: Random(3))
      ..sadeMod = true
      ..para = 50000000;
    final s = o.subeler.first;
    expect(o.mudurVar(s), isFalse);
    expect(o.kurulaAl(magazaMudurKimligi(s.meslekAdi)), isTrue);
    expect(o.mudurVar(s), isTrue);
    o.ilerle(2);
    o.mkOtoAyarla(s, true);
    expect(o.mkOtomatik(s), isTrue);
  });
}
