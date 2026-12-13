import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';

void main() {
  test('dükkan elemanı bir ayda maaşından fazlasını kazandırır', () {
    for (final meslek in ['Bakkal', 'Berber', 'Manav']) {
      double kasa(bool elemanli) {
        final o = Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(34), 'Yıldız', rastgele: Random(3))
          ..sadeMod = true
          ..para = 5000000;
        final s = o.subeler.first..kadroSerbest = true;
        if (elemanli) {
          s.personel.add('kasiyer');
          expect(o.elemanKazanci(s), greaterThan(o.aylikMaas(s) * 1.7));
        }
        final once = o.para;
        for (var i = 0; i < 29 * 60; i++) {
          o.ilerle(1);
        }
        return o.para - once;
      }

      expect(kasa(true), greaterThan(kasa(false)), reason: meslek);
    }
  });
}
