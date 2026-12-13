// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  setUp(() => Ses.etkin = false);
  test('her meslek: 5 saat kapali', () {
    String f(double v) => v.round().toString();
    for (final m in [for (final s in sektorler) ...s.meslekler]) {
      try {
        final o = Oyun.yeni('Deneme', 0, m, ilBul(34), 'Test', rastgele: Random(4))..sadeMod = true;
        o.ilerle(60);
        final (y, _) = Oyun.yukle(o.kaydet(DateTime.now()));
        final d0 = y.deger, p0 = y.para, k0 = y.aylikKar;
        final r = y.cevrimdisi(const Duration(hours: 5));
        final nakit = NakitDefteri();
        for (final a in y.muhasebe.aylar) {
          nakit.ekle(a.nakit);
        }
        print('TESHIS ${m.ad} | deger ${f(d0)} > ${f(y.deger)} para ${f(p0)} > ${f(y.para)} tahminiKar ${f(k0)} > ${f(y.aylikKar)} stok ${f(y.sube.stok.toDouble())} satis ${f(y.toplamSatis)} ay ${y.ay} rapor ${r.paraFarki.round()}');
        if (y.deger < d0 * 1.3) {
          print('TESHIS   ${m.ad} KOTU nakit ${{for (final k in nakit.kalemler) k: nakit.net(k).round()}}');
        }
      } catch (e, s) {
        print('TESHIS ${m.ad} HATA $e ${s.toString().split('\n').take(3).join(' / ')}');
      }
    }
  });
}
