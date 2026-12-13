import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  test('sade modda ödeme günleri dışında kasadan para çıkmaz', () {
    Ses.acik = false;
    final o = Oyun.yeni('Test', 0, meslekBul('Bakkal'), ilBul(34), 'T')..sadeMod = true;
    var onceki = o.para;
    for (var sn = 0; sn < aySuresi * 3; sn++) {
      final gunOnce = o.ayGunu;
      o.ilerle(1);
      final gun = o.ayGunu;
      final odemeGunu = [gunOnce, gun].any((g) => g == maasGunu || g == kiraGunu || g == malGunu);
      if (!odemeGunu) expect(o.para, greaterThanOrEqualTo(onceki - 0.01), reason: 'ay ${o.ay} gün $gun');
      onceki = o.para;
    }
    expect(o.ekstre.where((h) => h.tutar < 0 && ![maasGunu, kiraGunu, malGunu].contains(h.gun)), isEmpty);
  });
}
