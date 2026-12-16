import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/countries.dart';
import 'package:ticaron/map.dart';

void main() {
  test('Avrupa ülkeleri kilitli, bayrak ve yaklaşık kur var', () {
    expect(avrupaUlkeleri.length, greaterThan(10));
    expect(avrupaUlkeleri.any((u) => u.acik), isFalse);
    expect(avrupaUlkeleri.first.bayrak, '🇩🇪');
    for (final u in avrupaUlkeleri) {
      expect(KurServisi.ornek.kur(u.para), greaterThan(0), reason: u.para);
    }
    expect(KurServisi.ornek.cevir(KurServisi.ornek.kur('EUR') * 5, 'EUR'), closeTo(5, 1e-9));
  });

  test('harita her yakınlaştırmada hatasız çizilir', () {
    for (final z in [1.0, 2.5, 4.0, 6.0]) {
      final d = TransformationController(Matrix4.identity()..scale(z));
      final p = HaritaPainter(donusum: d, secili: 34, subeli: const {34, 6, 35}, fabrikali: const {34, 41}, acikIller: const {16});
      final r = PictureRecorder();
      p.paint(Canvas(r), const Size(360, 160 * 1.0 + 160));
      r.endRecording();
      d.dispose();
    }
  });
}
