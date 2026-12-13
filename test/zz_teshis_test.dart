// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  setUp(() => Ses.etkin = false);
  test('kasa eksi ya da bos, 5 saat kapali', () {
    String f(double v) => v.round().toString();
    for (final para in [-226907.0, 0.0, 20000.0, 300000.0]) {
      final o = Oyun.yeni('Deneme', 0, meslekBul('Berber'), ilBul(34), 'Test', rastgele: Random(4))..sadeMod = true;
      o.para = 1e9;
      o.enYuksekDeger = 5e7;
      o.subeAc(meslekBul('Market'), ilBul(34), yeniZincir: 'T Market');
      o.subeAc(meslekBul('Bakkal'), ilBul(34), yeniZincir: 'T Bakkal');
      for (final s in o.subeler) {
        o.yukselt(s);
      }
      o.ilerle(700);
      o.para = para;
      final (y, _) = Oyun.yukle(o.kaydet(DateTime.now()));
      final d0 = y.deger;
      final r = y.cevrimdisi(const Duration(hours: 5));
      print('TESHIS para ${f(para)} | deger ${f(d0)} > ${f(y.deger)} | kasa ${f(y.para)} | satis ${f(r.ciro)} | stok ${[for (final s in y.subeler) s.stok.round()]}');
    }
  });
}
