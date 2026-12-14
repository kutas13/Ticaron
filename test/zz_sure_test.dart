import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';
import 'accounting_test.dart' show herSeyli;

void main() {
  test('sure', () {
    Ses.etkin = false;
    final o = herSeyli()..sadeMod = true;
    final w = Stopwatch()..start();
    o.cevrimdisi(const Duration(hours: 4));
    // ignore: avoid_print
    print('SURE_OLCUM cevrimdisi 4 saat: ${w.elapsedMilliseconds} ms, isletme ${o.subeler.length}');
    w.reset();
    final (g, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    // ignore: avoid_print
    print('SURE_OLCUM kaydet+yukle: ${w.elapsedMilliseconds} ms, ${g.subeler.length}');
  });
}
