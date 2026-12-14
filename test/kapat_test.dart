import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';

void main() {
  test('dükkan kesintiyle satılır; son dükkan satılamaz', () {
    final o = Oyun.yeni('D', 0, meslekBul('Bakkal'), ilBul(34), 'Z', rastgele: Random(3))..sadeMod = true;
    expect(o.devirSorunu(o.sube), isNotNull);
    o.para = 1e9;
    final m = meslekBul('Bakkal');
    expect(o.subeAc(m, ilBul(34)), isTrue);
    expect(o.subeAc(m, ilBul(34)), isTrue);
    final orta = o.subeler[1], son = o.subeler[2];
    final ucret = orta.yatirim;
    final para = o.para;
    final h = o.devirHesabi(orta);
    expect(h.bedel, closeTo(ucret * 0.6, 1));
    expect(h.net, lessThan(ucret), reason: 'kesinti var');
    expect(o.subeDevret(orta), isTrue);
    expect(o.para - para, closeTo(h.net, 1));
    expect(o.subeler, hasLength(2));
    expect(o.subeler.last, son);
    // Numara çakışmaz.
    expect(o.subeAc(m, ilBul(34)), isTrue);
    expect(o.subeler.map((s) => s.no).toSet(), hasLength(3));
    // Hediye dükkanın açılış bedeli geri gelmez.
    expect(o.devirHesabi(o.subeler.first).bedel, 0);
    o.ilerle(2000);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(geri.subeler, hasLength(3));
  });
}
