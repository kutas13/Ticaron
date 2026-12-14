import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/staff.dart';

void main() {
  test('ekip mesleğe göre adlandırılır', () {
    expect(gorevAdi('kasiyer', meslekBul('Berber')), 'Berber ustası');
    expect(gorevAdi('satis', meslekBul('Berber')), 'Çırak');
    expect(gorevAdi('kasiyer', meslekBul('Oto yıkama')), 'Yıkama ustası');
    expect(gorevAdi('satis', meslekBul('Bakkal')), 'Tezgahtar');
    expect(gorevAdi('kasiyer'), 'Kasiyer');
  });

  test('sade modda büyük dükkan ekipsiz kalınca ceza almaz', () {
    final o = Oyun.yeni('D', 0, meslekBul('Berber'), ilBul(34), 'Z', rastgele: Random(3));
    o.sube.seviye = 3;
    o.sube.ikYenile();
    expect(o.sube.ik.eksik, 2);
    o.sadeMod = true;
    expect(o.sube.ik.eksik, 0);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.sube.ik.eksik, 0);
  });
}
