import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/online.dart';
import 'package:ticaron/player_news_ui.dart';

Future<void> font(String aile, String yol) async {
  final b = File(yol).readAsBytesSync();
  await (FontLoader(aile)..addFont(Future.value(ByteData.sublistView(b)))).load();
}

void main() {
  testWidgets('goruntu', (t) async {
    await t.runAsync(() async {
      await font('Georgia', '/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf');
      await font('MaterialIcons', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      await font('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    });
    t.view.physicalSize = const Size(780, 1600);
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: HaberSayfasi()));
    await t.pump(const Duration(milliseconds: 100));
    final simdi = DateTime.now();
    HaberServisi.liste.value = [
      OyuncuHaberi(1, 'sube', 'KTS şirketi Bursa ilinde yeni bir kafe açtı.', simdi),
      OyuncuHaberi(2, 'yildiz', 'SİMUTRA ilk franchise yıldızını kazandı.', simdi),
      OyuncuHaberi(3, 'deger', 'Yıldız Market değeri 10 milyon lirayı aştı.', simdi),
      OyuncuHaberi(4, 'sube', 'KTS şirketi İzmir ilinde yeni bir market açtı.', simdi),
      OyuncuHaberi(5, 'deger', 'Demir Holding 50 milyon liralık değere ulaştı.', simdi),
    ];
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('gazete.png'));
  });
}
