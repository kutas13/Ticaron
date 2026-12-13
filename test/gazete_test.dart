import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/online.dart';
import 'package:ticaron/player_news_ui.dart';

void main() {
  testWidgets('gazete sayfası telefon ekranına taşmadan sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: HaberSayfasi()));
    await t.pump(const Duration(milliseconds: 100));
    final simdi = DateTime.now();
    HaberServisi.liste.value = [
      OyuncuHaberi(1, 'sube', 'KTS şirketi Bursa ilinde yeni bir kafe açtı.', simdi),
      OyuncuHaberi(2, 'yildiz', 'SİMUTRA ilk franchise yıldızını kazandı.', simdi),
      OyuncuHaberi(3, 'deger', 'Yıldız Market değeri 10 milyon lirayı aştı ve büyümeye devam ediyor.', simdi),
      OyuncuHaberi(4, 'sube', 'KTS şirketi İzmir ilinde yeni bir market açtı.', simdi),
    ];
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('TİCARON GAZETESİ'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.drag(find.byType(ListView), const Offset(0, -500));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
  });

  test('gazete tarihi Türkçe yazılır', () => expect(gazeteTarihi(DateTime(2026, 12, 13)), '13 Aralık 2026 Pazar'));
}
