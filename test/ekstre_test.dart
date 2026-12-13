import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/accounting.dart';
import 'package:ticaron/chat_ui.dart';
import 'package:ticaron/online.dart';

void main() {
  test('aynı gün aynı kalem tek satırda toplanır', () {
    final l = <KasaHareketi>[];
    KasaHareketi.ekle(l, 1, 1, 'satis', 100, 100);
    KasaHareketi.ekle(l, 1, 1, 'alim', -40, 60);
    KasaHareketi.ekle(l, 1, 1, 'satis', 50, 110);
    expect(l.map((h) => h.kalem), ['alim', 'satis']);
    expect(l.last.tutar, 150);
    expect(l.last.bakiye, 110);
    KasaHareketi.ekle(l, 1, 2, 'satis', 10, 120);
    expect(l.length, 3);
    expect(KasaHareketi.dene(l.last.toJson())!.tutar, 10);
  });

  test('ekstre sınırlı tutulur', () {
    final l = <KasaHareketi>[];
    for (var g = 0; g < 200; g++) {
      KasaHareketi.ekle(l, g, 1, 'kira', -1, 0);
    }
    expect(l.length, KasaHareketi.enCok);
  });

  test('okunmamış: kendi, gizli, engelli ve görülen mesajlar sayılmaz', () {
    Mesaj m(int id, String kim, {bool benim = false, bool gizli = false}) =>
        Mesaj(id, kim, 'TC', 'ad', 0, 'x', DateTime(2026), benim: benim, gizli: gizli);
    expect(SohbetBildirimi.say([m(1, 'a'), m(2, 'a'), m(3, 'b', benim: true), m(4, 'c'), m(5, 'a', gizli: true)], 1, {'c'}), 1);
  });
}
