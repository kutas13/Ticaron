import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/factory_art.dart';
import 'package:ticaron/factory_ui.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/logistics_ui.dart';
import 'package:ticaron/map.dart';
import 'package:ticaron/parts.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

Oyun fabrikali() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  o.depoAc(ilBul(42));
  final tarla = o.fabrikaKur(fabrikaTuruBul('tarim')!, ilBul(42))!;
  final un = o.fabrikaKur(fabrikaTuruBul('un')!, ilBul(42))!;
  final ekmek = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(34))!;
  o.otoTedarikAyarla(tarla, true);
  o.fabrikaHedefi(tarla, 'f${un.id}');
  un.ekle('Çiftçi:0', 500, 150);
  o.fabrikaHedefi(un, 'f${ekmek.id}');
  o.otoTedarikAyarla(ekmek, true);
  o.fabrikaHedefi(ekmek, 'd42');
  o.isciAyarla(ekmek, 3);
  o.ilerle(gunSuresi * 2);
  o.hamMaddeAl(un, 'Çiftçi:0', 100);
  return o;
}

void main() {
  setUp(() => Ses.etkin = false);

  testWidgets('fabrika ekranları telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = fabrikali();
    final f = o.fabrikalar[1];
    final ekranlar = <String, Widget>{
      'fabrika': FabrikaSayfasi(o, f),
      'eksik kadro': FabrikaSayfasi(o, o.fabrikalar[2]),
      'kurulum': FabrikaKurFormu(o),
      'il kurulumu': FabrikaKurFormu(o, il: ilBul(6)),
      'ham madde': HamMaddeFormu(o, f, 'Çiftçi:0'),
      'gönder': UrunGonderFormu(o, f, 'Çiftçi:0'),
      'lojistik': LojistikSayfasi(o),
      'il kartı': ListView(children: [FabrikaIlKarti(o, ilBul(42))]),
      'boş bölüm': ListView(children: [FabrikalarBolumu(Oyun.yeni('B', 0, meslekBul('Bakkal'), ilBul(6), 'Boş Market'))]),
      'harita': TurkiyeHaritasi(subeli: const {34}, fabrikali: const {42, 34}, onSec: (_) {}),
    };
    for (final e in ekranlar.entries) {
      await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: e.value)));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: e.key);
      final kaydir = find.byType(Scrollable);
      if (kaydir.evaluate().isNotEmpty) {
        for (var i = 0; i < 8; i++) {
          await t.drag(kaydir.first, const Offset(0, -500));
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(t.takeException(), isNull, reason: '${e.key} kaydırınca');
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('bütün fabrika türlerinin çizimi hatasız', (t) async {
    for (final tur in fabrikaTurleri) {
      for (final (sv, hat, oto, calisiyor) in [(1, 1, 0, true), (5, 6, 3, false)]) {
        await t.pumpWidget(MaterialApp(
            home: Scaffold(
                body: Column(children: [
          SizedBox(width: 360, child: FabrikaSahnesi(tur, seviye: sv, hat: hat, otomasyon: oto, calisiyor: calisiyor)),
          FabrikaSimgesi(tur, seviye: sv, hat: hat),
        ]))));
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull, reason: '${tur.id} $sv');
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('fabrika sayfasından ham madde alınır ve ürün toptancıya satılır', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = fabrikali();
    final f = o.fabrikalar[1];
    f.ekle('un', 50, 300);
    Future<void> ac(Widget Function() sayfa) async {
      await t.pumpWidget(MaterialApp(
          theme: ticaronTemasi(),
          home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => alttanAc(c, (_) => sayfa()), child: const Text('aç'))))));
      await t.tap(find.text('aç'));
      await t.pumpAndSettle();
    }

    await ac(() => UrunGonderFormu(o, f, 'un'));
    final para = o.para;
    final sat = find.textContaining('SAT  •');
    await t.scrollUntilVisible(sat, 300, scrollable: find.byType(Scrollable).first);
    await t.tap(sat);
    await t.pumpAndSettle();
    expect(f.adet('un'), 0);
    expect(o.para, greaterThan(para));

    final sevk = o.fabrikaSevkleri.length;
    await ac(() => HamMaddeFormu(o, f, 'Çiftçi:0'));
    final al = find.textContaining('AL  •');
    await t.scrollUntilVisible(al, 300, scrollable: find.byType(Scrollable).first);
    await t.tap(al);
    await t.pumpAndSettle();
    expect(o.fabrikaSevkleri.length, sevk + 1);
    await t.pumpWidget(const SizedBox());
  });
}
