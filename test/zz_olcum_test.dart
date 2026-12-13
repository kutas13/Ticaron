import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';

void main() {
  test('olcum', () {
    for (final plaka in [34, 6, 59]) {
      for (final m in tumMeslekler) {
        for (var b = 0; b < 3; b++) {
          final ilk = Oyun.yeni('Deneme', 0, m, ilBul(plaka), 'Zincir', rastgele: Random(3));
          final j = jsonDecode(ilk.kaydet(DateTime(2026))) as Map<String, dynamic>;
          (j['subeler'] as List).first['bo'] = b;
          final (o, _) = Oyun.yukle(jsonEncode(j));
          o
            ..sadeMod = true
            ..para = 1e8;
          final s = o.subeler.first..kadroSerbest = true;
          if (s.boyut != b) throw StateError('boyut');
          final ucret = o.subeUcreti(ilBul(plaka), m, b);
          final t = o.subeTahmini(ilBul(plaka), m, b);
          for (var i = 0; i < 1800; i++) {
            o.ilerle(1);
          }
          final once = o.para;
          for (var i = 0; i < 3600; i++) {
            o.ilerle(1);
          }
          final net = (o.para - once) / 2;
          // ignore: avoid_print
          print('OLC;$plaka;${m.ad};$b;${m.kademe};${ucret.round()};${net.round()};${t.kazanc.round()};${s.seviye}');
        }
      }
    }
  });
}
