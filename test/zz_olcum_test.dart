import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void olc(String ad, List<String> ek) {
  final o = Oyun.yeni('Olcum', 0, meslekBul(ek.first), ilBul(34), 'Z', rastgele: Random(7))..sadeMod = true;
  if (ek.length > 1) {
    o.para = 1e9;
    for (final m in ek.skip(1)) {
      o.subeAc(meslekBul(m), ilBul(34));
    }
    o.para = 5e5 * ek.length;
  }
  final bas = o.para;
  for (var a = 0; a < 6; a++) {
    o.ilerle(aySuresi.toDouble());
    final h = o.merkez.length > 1 ? null : null;
    var ciro = 0.0, net = 0.0;
    for (final x in [...o.subeler.map((s) => s.hesaplar), o.merkez]) {
      final y = x[x.length - 2];
      ciro += y.gelir;
      net += y.net;
    }
    // ignore: avoid_print
    print('OLCUM $ad ay${a + 1} ciro=${ciro.round()} net=${net.round()} marj=${(net / max(1, ciro) * 100).toStringAsFixed(1)}% para=${o.para.round()} ${h ?? ''}');
  }
  // ignore: avoid_print
  print('OLCUM $ad TOPLAM kasa degisimi=${(o.para - bas).round()} deger=${o.deger.round()}');
}

void main() {
  setUp(() => Ses.acik = false);
  test('olcum', () {
    for (final m in ['Bakkal', 'Fırın', 'Manav', 'Berber', 'Butik', 'Oto yıkama']) {
      olc(m, [m]);
    }
    olc('4dukkan', ['Bakkal', 'Fırın', 'Manav', 'Berber']);
  });
}
