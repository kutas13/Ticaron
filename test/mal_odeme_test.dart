import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  test('sade modda mal peşin ödenmez, ayın 25\'inde toplu ödenir', () {
    Ses.acik = false;
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3))
      ..sadeMod = true
      ..para = 5000000;
    final s = o.subeler.first
      ..otoSiparis = false
      ..stok = 0;
    final t = o.teklifler(s.meslek, s.plaka, 500).first;
    expect(o.siparisVer(t, Hedef.sube(s)), isTrue);
    expect(o.para, 5000000);
    expect(o.ticariBorcToplam, closeTo(t.pesinOdeme, 1));
    final mal = o.yaklasanOdemeler().firstWhere((x) => x.ad == 'Mal ödemesi');
    expect(mal.kalan, malGunu - 1);
    for (var i = 0; i < malGunu * 60; i++) {
      o.ilerle(1);
    }
    expect(o.ticariBorclar, isEmpty);
  });
}
