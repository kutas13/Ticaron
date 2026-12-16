import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/countries.dart';
import 'package:ticaron/map.dart';
import 'package:ticaron/world_data.dart';
import 'package:ticaron/world_map.dart';

void main() {
  test('Avrupa ülkeleri kilitli, yalnız euro, bayrak ve yaklaşık kur var', () {
    expect(avrupaUlkeleri.length, greaterThan(10));
    expect(avrupaUlkeleri.every((u) => u.para == 'EUR'), isTrue);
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

  test('dünya haritası: Türkiye açık, Avrupa yakında, dokunulan ülke bulunur, çizim hatasız', () {
    final tr = dunyaUlkeleri.firstWhere((u) => u.iso == turkiyeIso);
    expect(ulkeDurumu(tr), UlkeDurumu.acik);
    expect(ulkeAdi(tr), 'Türkiye');
    expect(dunyaUlkeleri.where((u) => ulkeDurumu(u) == UlkeDurumu.yakinda).length, avrupaUlkeleri.length - 1);
    expect(ulkeDurumu(dunyaUlkeleri.firstWhere((u) => u.iso == '276')), UlkeDurumu.acilabilir);
    expect(ulkeDurumu(dunyaUlkeleri.firstWhere((u) => u.iso == '276'), {'TR', 'DE'}), UlkeDurumu.acik);
    const s = Size(360, 248);
    // Ankara (32.8, 39.9) ekranda: x = (32.8+180)/360*w, y = y0 + (84-39.9)*k
    final k = s.width / 360, y0 = (s.height - 142 * k) / 2;
    final u = DunyaPainter.ulkeBul(Offset((32.8 + 180) * k, y0 + (84 - 39.9) * k), s);
    expect(u?.iso, turkiyeIso);
    for (final z in [1.0, 3.2, 8.0]) {
      final d = TransformationController(Matrix4.identity()..scale(z));
      final r = PictureRecorder();
      DunyaPainter(secili: tr, donusum: d).paint(Canvas(r), s);
      r.endRecording();
      d.dispose();
    }
  });
}
