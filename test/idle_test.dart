import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/home.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3))..sadeMod = true;

void main() {
  setUp(() => Ses.etkin = false);

  test('sade modda işletme stoğunu kendisi yeniler, müdür gerekmez', () {
    final o = yeni();
    o.para = 1e9;
    for (var i = 0; i < 3600; i++) {
      o.ilerle(1);
    }
    expect(o.sube.stok, greaterThan(o.sube.kapasite * 0.2));
    expect(o.toplamSatis, greaterThan(0));
  });

  test('sade modda ekstra kasa yok; günlük görev işletmeyi yükseltmek', () {
    final o = yeni();
    final simdi = DateTime.now();
    expect(o.kasaBirikimi(simdi), 0);
    final g = o.gunlukGorevler(simdi);
    expect(g.any((x) => x.ad.contains('Kasa')), isFalse);
    final yuk = g.firstWhere((x) => x.ad.contains('yükselt'));
    expect(yuk.tamam, isFalse);
    o.para = 1e9;
    expect(o.yukselt(o.sube), isTrue);
    expect(o.gunlukGorevler(simdi).firstWhere((x) => x.ad.contains('yükselt')).tamam, isTrue);
  });

  test('kredi taksiti ay sonunu beklemeden elle ödenir, ay sonunda tekrar çekilmez', () {
    final o = yeni();
    o.para = 5e6;
    expect(o.krediCek(1e6, 12), isTrue);
    final k = o.banka.krediler.first;
    k.gecikme = 1;
    final taksit = k.taksit, kalanOnce = k.kalan, para = o.para;
    expect(o.krediTaksitiOde(k), isTrue);
    expect(para - o.para, closeTo(taksit, 1));
    expect(k.gecikme, 0);
    expect(k.kalanAy, 11);
    expect(k.kalan, lessThan(kalanOnce));
    expect(o.krediTaksitiOde(k), isFalse, reason: 'aynı ay ikinci kez ödenmez');
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(geri.banka.krediler.first.odenenAy, k.odenenAy);
    final ay = o.ay;
    final kalanAy = k.kalanAy;
    o.ilerle(aySuresi + 5);
    expect(o.ay, greaterThan(ay));
    expect(o.banka.krediler.first.kalanAy, kalanAy, reason: 'ay sonunda ikinci taksit çekilmedi');
    o.ilerle(aySuresi);
    expect(o.banka.krediler.first.kalanAy, kalanAy - 1, reason: 'sonraki ay normal çekilir');
    final fakir = yeni()..para = 1e6;
    fakir.krediCek(500000, 12);
    fakir.para = 10;
    expect(fakir.krediTaksitiOde(fakir.banka.krediler.first), isFalse);
  });

  test('haber: yeni şube ve değer eşiği geçince oyun haber verir', () {
    final o = yeni();
    final haberler = <String>[];
    o.haberVer = (t, a, b) => haberler.add('$t|$a|$b');
    o.para = 1e9;
    expect(o.ilAc(ilBul(6)), isTrue);
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    expect(haberler, contains('sube|Bakkal|Ankara'));
    o.enYuksekDeger = 0;
    o.ilerle(1);
    expect(haberler.any((h) => h.startsWith('deger|₺1 Mn') || h.startsWith('deger|₺2,5 Mn')), isTrue, reason: '1 milyar para ile değer eşikleri aşılır');
    expect(haberEsikEtiketi(2.5e6), '₺2,5 Mn');
    expect(haberEsikEtiketi(1e7), '₺10 Mn');
    expect(haberEsikEtiketi(1e9), '₺1 Milyar');
  });

  test('bölümler seviyeyle açılır', () {
    final o = yeni();
    expect(o.kilitSeviyesi(1), isNull);
    expect(o.kilitSeviyesi(99), 99);
    o.para = 1e9;
    for (var i = 0; i < 4; i++) {
      o.ilAc(ilBul(6 + i));
      o.subeAc(meslekBul('Bakkal'), ilBul(6 + i));
    }
    expect(o.kilitSeviyesi(o.patronSeviyesi), isNull);
  });

  test('franchise yıldızı: değer büyüyünce hak doğar, yeni şehir sıfırlar ve satışı artırır', () {
    final o = yeni();
    expect(o.yildizHakki, 0);
    o.enYuksekDeger = 12e6;
    expect(o.yildizHakki, 2);
    o.kasaSayisi = 100;
    final seviye = o.patronSeviyesi;
    final y = o.yeniSehir(il: ilBul(6), rastgele: Random(1));
    expect(y.sube.plaka, 6, reason: 'seçilen ilde başlar');
    expect(y.patronSeviyesi, greaterThanOrEqualTo(seviye), reason: 'seviye kalır');
    expect(y.para, greaterThan(yeni().para + 99000), reason: 'yıldız başına bonus para');
    expect(y.yildiz, 2);
    expect(y.subeler, hasLength(1));
    expect(y.sadeMod, isTrue);
    expect(y.yildizCarpani, closeTo(1.3, 1e-9));
    expect(y.yildizHakki, 0, reason: 'yeni oyunda yeniden hak yok');
    final (tekrar, _) = Oyun.yukle(y.kaydet(DateTime.now()));
    expect(tekrar.yildiz, 2);
    expect(tekrar.sadeMod, isTrue);
    final temel = yeni().satisHizi(yeni().sube);
    expect(y.satisHizi(y.sube), closeTo(temel * 1.3, temel * 0.01));
  });

  test('iller parayla açılır: kilitli ilde şube açılmaz', () {
    final o = yeni();
    o.para = 1e9;
    final ankara = ilBul(6);
    expect(o.ilAcik(ilBul(34)), isTrue);
    expect(o.ilAcik(ankara), isFalse);
    expect(o.subeAc(meslekBul('Bakkal'), ankara), isFalse, reason: 'il kilitli');
    final bedel = o.ilAcmaUcreti(ankara);
    final once = o.para;
    expect(o.ilAc(ankara), isTrue);
    expect(once - o.para, bedel);
    expect(o.ilAcmaUcreti(ilBul(35)), greaterThan(bedel * 0.9), reason: 'sonraki il daha pahalı');
    expect(o.subeAc(meslekBul('Bakkal'), ankara), isTrue);
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(geri.ilAcik(ankara), isTrue);
    final fakir = yeni()..para = 10;
    expect(fakir.ilAc(ilBul(35)), isFalse);
  });

  testWidgets('kilitli bölümler açılınca taşma olmadan açılır', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    final o = yeni();
    o.para = 1e9;
    o.ilAc(ilBul(6));
    o.ilAc(ilBul(35));
    o.subeAc(meslekBul('Fırın'), ilBul(6));
    o.subeAc(meslekBul('Manav'), ilBul(35));
    o.kasaSayisi = 100;
    for (var i = 0; i < 300; i++) {
      o.ilerle(1);
    }
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: AnaEkran(oyun: o, onSifirla: () {}, onYeniSehir: (_) {})));
    for (final ad in ['Depo', 'Banka', 'Merkez', 'Görevler', 'Harita']) {
      await t.pump(const Duration(milliseconds: 300));
      final f = find.text(ad);
      await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).hitTestable().first);
      await t.ensureVisible(f.first);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(f.first);
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(t.takeException(), isNull, reason: ad);
      await t.tap(find.byKey(const ValueKey('anaEkran')));
      await t.pump(const Duration(milliseconds: 600));
      await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, 2000));
    }
    await t.pumpWidget(const SizedBox());
  });
}
