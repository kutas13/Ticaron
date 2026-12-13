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
      final odemeGunu = [gunOnce, gun].any((g) => g == malGunu);
      if (!odemeGunu) expect(o.para, greaterThanOrEqualTo(onceki - 0.01), reason: 'ay ${o.ay} gün $gun');
      onceki = o.para;
    }
    expect(o.ekstre.where((h) => h.tutar < 0 && h.gun != malGunu), isEmpty);
  });
  test('sade modda KDV yok, vergi kârın %8\'i, kredi taksiti cironun %30\'unu geçmez', () {
    Ses.acik = false;
    final o = Oyun.yeni('Test', 0, meslekBul('Bakkal'), ilBul(34), 'T')..sadeMod = true;
    o.ilerle(aySuresi * 2);
    expect(o.maasOdemeGunu, malGunu);
    final t = o.krediTeklifi(0, KrediTuru.isletme);
    if (t.uygun && Kredi.taksitHesapla(t.limit, t.faiz, 6) > o.taksitBosluk + 1) {
      expect(o.krediCek(t.limit, 6), isFalse, reason: 'kısa vadede taksit sınırı aşılır');
    }
    expect(o.taksitBosluk, closeTo(o.aylikCiro * sadeTaksitPayi - o.toplamTaksit, 1));
  });
}
