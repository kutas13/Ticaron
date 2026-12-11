import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/staff_ui.dart';
import 'package:ticaron/theme.dart';

Oyun dolu() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))
    ..para = 1e10
    ..enYuksekDeger = 1e11;
  for (var i = 1; i < 40; i++) {
    o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: iller[i % iller.length].plaka, zincir: 'Yıldız Market', no: i + 1, ay: o.ay)..stok = 30);
  }
  o.sube.seviye = 3;
  o.eksikRolAta(o.subeler.take(10), 'mudur');
  for (final r in ['satinalma', 'pazarlama', 'finans', 'depo', 'bolge']) {
    o.kisiIseAl(const KadroYeri.merkez(), o.adaylar(const KadroYeri.merkez(), r).first);
  }
  final f = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(34))!;
  o.kisiIseAl(KadroYeri.fabrika(f), o.adaylar(KadroYeri.fabrika(f), 'fmudur').first);
  o.ilerle(gunSuresi * 2);
  return o;
}

void main() {
  setUp(() => Ses.etkin = false);

  testWidgets('personel ekranları telefon ekranına sığar ve işlemler çalışır', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = dolu();
    final s = o.sube, f = o.fabrikalar.first;
    final ekranlar = <String, Widget>{
      'kadro bölümü': SingleChildScrollView(child: KadroBolumu(o, s)),
      'şube kadrosu': PersonelSayfasi(o, KadroYeri.sube(o.subeler[1])),
      'merkez kadrosu': PersonelSayfasi(o, const KadroYeri.merkez()),
      'fabrika kadrosu': PersonelSayfasi(o, KadroYeri.fabrika(f)),
      'işe alım': IseAlimSayfasi(o, KadroYeri.sube(s)),
      'merkez işe alım': IseAlimSayfasi(o, const KadroYeri.merkez(), rol: 'finans'),
      'personel merkezi': PersonelMerkeziSayfasi(o),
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

  testWidgets('işe alım ekranından aday işe alınır', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))..para = 1e8;
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: IseAlimSayfasi(o, KadroYeri.sube(o.sube)))));
    await t.pump(const Duration(milliseconds: 300));
    final dugme = find.textContaining('İŞE AL •');
    expect(dugme, findsWidgets);
    final buton = t.widget<OyunButonu>(find.ancestor(of: dugme.first, matching: find.byType(OyunButonu)));
    buton.onTap!();
    await t.pump(const Duration(milliseconds: 300));
    expect(o.sube.kadro.length, 1, reason: 'aday işe alınmalı');
    expect(o.sube.var_('kasiyer'), isTrue);
    await t.pumpWidget(const SizedBox());
  });
}
