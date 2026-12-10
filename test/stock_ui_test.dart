import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/logistics_ui.dart';
import 'package:ticaron/parts.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/stock_ui.dart';
import 'package:ticaron/theme.dart';

/// Depolu, borçlu, anlaşmalı, kurallı bir oyun.
Oyun dolu() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))..para = 1e8;
  final m = o.sube.meslek;
  o.subeAc(m, ilBul(6));
  o.subeAc(meslekBul('Manav'), ilBul(7), yeniZincir: 'Taze Bahçe');
  o.depoAc(ilBul(34));
  final d = o.depolar.first;
  o.siparisVer(o.teklif(m, 34, 34, 4000), Hedef.depo(d));
  final f = tedarikcileri(m).firstWhere((f) => f.enUzunVade >= 30);
  o.siparisVer(o.firmaTeklifi(f, m, hedefPlaka: 34, adet: min(f.maksAdet(m), max(f.minAdet(m), 2000.0)), vade: 60), Hedef.depo(d));
  o.anlasmaYap(f, m, adet: f.minAdet(m), periyot: 3, sureAy: 3, h: Hedef.depo(d));
  o.zincirKuraliUygula(m, 0, UrunKurali(1, 3, firma: f.id, vade: 30));
  o.urunAyariYap(o.sube, 1, StokAyari(20, 300));
  o.subeler[0].personel.add('mudur');
  o.ilerle(gunSuresi * 2);
  o.sevkiyatlariGetir();
  return o;
}

void main() {
  setUp(() => Ses.etkin = false);

  testWidgets('stok ve tedarikçi ekranları telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = dolu();
    final s = o.sube, m = s.meslek;
    final f = tedarikcileri(m).first;
    final ekranlar = <String, Widget>{
      'ürün stoğu': UrunStoguSayfasi(o, s),
      'kural': StokAyarFormu(o, s, 0),
      'rapor': UrunRaporuSayfasi(o),
      'şube raporu': UrunRaporuSayfasi(o, sube: s),
      'toplu': TopluYonetimSayfasi(o),
      'zincir kuralı': ZincirKuralFormu(o, m, 0),
      'tedarikçiler': TedarikcilerSayfasi(o),
      'anlaşma': AnlasmaFormu(o, f),
      'transfer': TransferFormu(o),
      'şube transferi': TransferFormu(o, kaynak: Hedef.sube(s), urun: 0),
      'sipariş': SiparisFormu(o, hedef: Hedef.sube(s), urun: 1),
      'firma siparişi': SiparisFormu(o, meslek: m, firma: f.id),
      'lojistik': LojistikSayfasi(o),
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

  testWidgets('sipariş formunda vadeli firma seçilip sipariş verilir', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))..para = 1e8;
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final f = tedarikcileri(m).firstWhere((f) => f.enUzunVade >= 30);
    await t.pumpWidget(MaterialApp(
        theme: ticaronTemasi(),
        home: Scaffold(
            body: Builder(
                builder: (c) => TextButton(
                    onPressed: () => alttanAc(c, (_) => SiparisFormu(o, hedef: Hedef.depo(o.depolar.single), firma: f.id)), child: const Text('aç'))))));
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('30 gün'));
    await t.pumpAndSettle();
    await t.tap(find.text('30 gün'));
    await t.pump();
    await t.scrollUntilVisible(find.text('Vade farkı'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Vade farkı'), findsOneWidget);
    final para = o.para;
    final buton = find.textContaining('VADELİ SİPARİŞ VER');
    await t.scrollUntilVisible(buton, 300, scrollable: find.byType(Scrollable).first);
    await t.tap(buton);
    await t.pumpAndSettle();
    expect(o.ticariBorclar, hasLength(1));
    expect(o.para, para);
    await t.pumpWidget(const SizedBox());
  });
}
