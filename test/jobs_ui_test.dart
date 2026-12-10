import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/jobs_ui.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

/// Arketipin ekranında listelerin dolu olduğu bir oyun.
Oyun hazirla(String meslek) {
  final o = Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(7), 'Deneme $meslek', rastgele: Random(3))
    ..para = 1e9
    ..enYuksekDeger = 1e10;
  final s = o.sube..personel.add('mudur');
  o.ilerle(gunSuresi * 2);
  switch (o.mekanik(s)) {
    case FirinDurumu():
      o.girdiAl(s, 200, 10);
      o.uretimHedefi(s, 40);
    case final GaleriDurumu d:
      o.sifirAracAl(s, 2);
      o.sifirAracAl(s, 7);
      d.alicilar.add(AracTeklifi(2, 0, 2000000, o.bugun + 2, arac: d.araclar.first.id));
    case final KonaklamaDurumu d:
      final g = GrupTalebi(o.bugun + 2, 2, 1, 0.9, o.bugun + 2);
      d.talepler
        ..add(GrupTalebi(o.bugun + 3, 3, 2, 0.8, o.bugun + 2))
        ..add(g);
      o.grupKabul(s, g);
    case KuyumcuDurumu():
      o.hasAl(s, 50);
      o.bozdurmaAyarla(s, true);
    case final InsaatDurumu d:
      o.insaatArsaAl(s, d.arsaTeklifleri.first);
      o.insaatArsaAl(s, d.arsaTeklifleri.first);
      o.projeBaslat(s, d.arsalar.first);
    case final LojistikDurumu d:
      o.filoAracAl(s, 0);
      o.soforAl(s);
      o.sozlesmeKabul(s, d.teklifler.first);
    case final AtolyeDurumu d:
      o.siparisKabul(s, d.teklifler.first);
      o.atolyeHammaddeAl(s, 5);
    case TarimDurumu():
      if (tarimBilgisi(meslek).hayvan) {
        o.hayvanAl(s, 1);
      } else {
        o.ekimYap(s, donum: 5);
      }
    case RandevuDurumu():
      o.uzmanAl(s, 0);
    case EticaretDurumu():
      o.onlineAc(s, true);
    case final TurizmDurumu d:
      o.otelAnlasmasiYap(s, 7, 20, garantili: false);
      o.paketOlustur(s, d.anlasmalar.first, gece: 3, kontenjan: 10);
    case final ProjeDurumu d:
      o.projeKabul(s, d.teklifler.first);
    default:
      break;
  }
  o.ilerle(gunSuresi);
  return o;
}

void main() {
  setUp(() => Ses.etkin = false);

  testWidgets('her arketipin kartı ve yönetim sayfası telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final meslekler = [for (final a in Arketip.values) arketipMeslekleri[a]!.split(',').first, 'Süt üreticisi', 'Döviz bürosu', 'Tüpçü'];
    for (final m in meslekler) {
      final o = hazirla(m);
      for (final e in <String, Widget>{'kart': ListView(children: [MeslekKarti(o, o.sube)]), 'sayfa': MeslekSayfasi(o, o.sube)}.entries) {
        await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: e.value)));
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: '$m ${e.key}');
        final kaydir = find.byType(Scrollable);
        if (kaydir.evaluate().isNotEmpty) {
          for (var i = 0; i < 10; i++) {
            await t.drag(kaydir.first, const Offset(0, -500));
            await t.pump(const Duration(milliseconds: 50));
          }
          expect(t.takeException(), isNull, reason: '$m ${e.key} kaydırınca');
        }
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('karttan yönetim sayfası açılır, kampanya başlatılır', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))..para = 1e8;
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: ListView(children: [MeslekKarti(o, o.sube)]))));
    await t.tap(find.text('İŞLETMEYİ YÖNET'));
    await t.pumpAndSettle();
    expect(find.text('Market ve raf yönetimi'), findsWidgets);
    final dugme = find.text('BAŞLAT');
    await t.scrollUntilVisible(dugme, 300, scrollable: find.byType(Scrollable).last);
    await t.tap(dugme);
    await t.pump();
    expect((o.mekanik(o.sube) as MarketDurumu).kampanyaVar(o.bugun), isTrue);
    await t.pumpWidget(const SizedBox());
  });
}
