import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/home.dart';
import 'package:ticaron/notifications.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3))..sadeMod = true;

/// İl açılışının bitmesini bekler.
void ilAcTamam(Oyun o, Il il) {
  expect(o.ilAc(il), isTrue);
  o.ilerle(o.ilAciliyor[il.plaka]! + 1);
}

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
    expect(o.sube.seviye, 1, reason: 'yükseltme zaman alır');
    o.ilerle(o.sube.yukseltmeKalan + 1);
    expect(o.sube.seviye, 2);
    expect(o.gunlukGorevler(simdi).firstWhere((x) => x.ad.contains('yükselt')).tamam, isTrue);
  });

  test('kredi taksiti ay sonunu beklemeden elle ödenir, ay sonunda tekrar çekilmez', () {
    final o = yeni();
    o.para = 5e6;
    o.merkez.last.gelir = 1e8; // taksit sınırı (cironun %30'u) yetsin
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
    fakir.merkez.last.gelir = 1e8;
    fakir.krediCek(500000, 12);
    fakir.para = 10;
    expect(fakir.krediTaksitiOde(fakir.banka.krediler.first), isFalse);
  });

  test('haber: yeni şube ve değer eşiği geçince oyun haber verir', () {
    final o = yeni();
    final haberler = <String>[];
    o.haberVer = (t, a, b) => haberler.add('$t|$a|$b');
    o.para = 1e9;
    ilAcTamam(o, ilBul(6));
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    expect(haberler, contains('sube|Bakkal|Ankara'));
    o.enYuksekDeger = 0;
    o.ilerle(1);
    expect(haberler.any((h) => h.startsWith('deger|₺1 Mn') || h.startsWith('deger|₺2,5 Mn')), isTrue, reason: '1 milyar para ile değer eşikleri aşılır');
    expect(haberEsikEtiketi(2.5e6), '₺2,5 Mn');
    expect(haberEsikEtiketi(1e7), '₺10 Mn');
    expect(haberEsikEtiketi(1e9), '₺1 Milyar');
  });

  test('süreli fırsat pencereleri ve indirimleri', () {
    final o = yeni()..canliEtkinlik = true;
    o.para = 1e9;
    o.saatKaynagi = () => DateTime(2027, 1, 5, 9, 0);
    expect(o.firsatTuru(o.saatKaynagi()), 0);
    final tam = o.yukseltmeUcreti(o.sube);
    final sira = o.siradakiFirsat(o.saatKaynagi());
    expect(sira.$1, 1);
    expect(sira.$2, DateTime(2027, 1, 5, 12, 30));
    o.saatKaynagi = () => DateTime(2027, 1, 5, 13, 0);
    expect(o.firsatTuru(o.saatKaynagi()), 1);
    expect(o.yukseltmeUcreti(o.sube), closeTo(tam * 0.7, tam * 0.02));
    o.saatKaynagi = () => DateTime(2027, 1, 5, 20, 30);
    expect(o.firsatTuru(o.saatKaynagi()), 2);
    expect(o.yukseltmeUcreti(o.sube), tam);
    final ilTam = (o..saatKaynagi = () => DateTime(2027, 1, 5, 9, 0)).ilAcmaUcreti(ilBul(6));
    o.saatKaynagi = () => DateTime(2027, 1, 5, 21, 0);
    expect(o.ilAcmaUcreti(ilBul(6)), closeTo(ilTam * 0.7, ilTam * 0.02));
    o.saatKaynagi = () => DateTime(2027, 1, 5, 23, 0);
    expect(o.siradakiFirsat(o.saatKaynagi()).$2, DateTime(2027, 1, 6, 12, 30));
    expect(yeni().firsatTuru(DateTime(2027, 1, 5, 13, 0)), 0, reason: 'etkinlik kapalıysa fırsat yok');
  });

  test('yükseltme süreleri artar; reklam süreyi kısaltır; kayıtta korunur', () {
    final o = yeni();
    o.para = 1e9;
    final s = o.sube;
    expect(o.yukseltmeSuresi(s), 120);
    s.seviye = 3;
    expect(o.yukseltmeSuresi(s), 1800);
    s.seviye = 1;
    expect(o.yukselt(s), isTrue);
    expect(o.yukselt(s), isFalse, reason: 'yükseltme sürerken ikincisi başlamaz');
    o.hizlandir(sube: s, sn: 60);
    expect(s.yukseltmeKalan, closeTo(60, 1));
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(geri.sube.yukseltmeKalan, closeTo(60, 1));
    o.hizlandir(sube: s, sn: 9999);
    o.ilerle(2);
    expect(s.seviye, 2);
  });

  test('çevrimdışı kazanç: sade modda 4 saat sınırı', () {
    final o = yeni();
    o.para = 1e9;
    final kisa = o.cevrimdisi(const Duration(hours: 2));
    expect(kisa.sinirlandi, isFalse);
    final uzun = o.cevrimdisi(const Duration(hours: 10));
    expect(uzun.sinirlandi, isTrue);
    expect(uzun.gun, closeTo(4 * 3600 / gunSuresi, 1));
  });

  test('bildirimler: yükseltme bitişi, il açılışı, fırsat ve ödül planlanır; gece rahatsız edilmez', () {
    final o = yeni()..canliEtkinlik = true;
    o.para = 1e9;
    o.yukselt(o.sube);
    final simdi = DateTime(2027, 1, 5, 11, 0);
    final l = bildirimleriHesapla(o, simdi);
    expect(l.any((b) => b.baslik.contains('yükseldi') && b.zaman == simdi.add(Duration(seconds: o.sube.yukseltmeKalan.ceil()))), isTrue);
    expect(l.any((b) => b.baslik.contains('Fırsat başladı: yükseltmeler') && b.zaman == DateTime(2027, 1, 5, 12, 30)), isTrue);
    expect(l.any((b) => b.baslik.contains('Fırsat başladı: il açmak') && b.zaman == DateTime(2027, 1, 5, 20, 0)), isTrue);
    expect(l.any((b) => b.baslik == 'Günlük ödülün hazır' && b.zaman == DateTime(2027, 1, 6, 10, 0)), isTrue);
    expect(l.any((b) => b.baslik == 'Şirketin seni bekliyor'), isTrue);
    expect(l.every((b) => b.zaman.hour >= 8 && b.zaman.hour < 23), isTrue, reason: 'gece bildirimi yok');
    expect(l.map((b) => b.id).toSet().length, l.length, reason: 'kimlikler benzersiz');
    expect(rahatSaat(DateTime(2027, 1, 5, 23, 30)), DateTime(2027, 1, 6, 8, 30));
    expect(rahatSaat(DateTime(2027, 1, 5, 3, 0)), DateTime(2027, 1, 5, 8, 30));
    final eski = yeni();
    expect(bildirimleriHesapla(eski, simdi).any((b) => b.baslik.contains('Fırsat')), isFalse, reason: 'etkinlik kapalıyken fırsat bildirimi yok');
  });

  test('bölümler seviyeyle açılır', () {
    final o = yeni();
    expect(o.kilitSeviyesi(1), isNull);
    expect(o.kilitSeviyesi(99), 99);
    o.para = 1e9;
    for (var i = 0; i < 4; i++) {
      ilAcTamam(o, ilBul(6 + i));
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
    expect(o.ilAciliyorMu(ankara), isTrue);
    expect(o.subeAc(meslekBul('Bakkal'), ankara), isFalse, reason: 'il henüz açılmadı');
    o.ilerle(o.ilAciliyor[6]! + 1);
    expect(o.ilAcik(ankara), isTrue);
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
    ilAcTamam(o, ilBul(6));
    ilAcTamam(o, ilBul(35));
    o.subeAc(meslekBul('Fırın'), ilBul(6));
    o.subeAc(meslekBul('Manav'), ilBul(35));
    o.kasaSayisi = 100;
    for (var i = 0; i < 300; i++) {
      o.ilerle(1);
    }
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: AnaEkran(oyun: o, onSifirla: () {}, onYeniSehir: (_) {})));
    o.enYuksekDeger = 2e6;
    await t.pump(const Duration(seconds: 1));
    // (sekme anahtarı, sekmeden sonra basılacak yazı)
    final yollar = <(String, String?)>[
      ('merkez', 'Banka ve finans'),
      ('merkez', 'Depo ve lojistik'),
      ('uretim', null),
      ('ticaret', null),
      ('profil', null),
      ('isletmeler', 'Görevler'),
      ('isletmeler', 'Yeni işletme aç'),
    ];
    for (final (sekme, yazi) in yollar) {
      await t.tap(find.byKey(ValueKey('sekme_$sekme')));
      await t.pump(const Duration(milliseconds: 400));
      if (yazi != null) {
        final f = find.text(yazi);
        await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).hitTestable().first);
        await t.ensureVisible(f.first);
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(f.first);
        for (var i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 300));
        }
        await t.tap(find.byKey(const ValueKey('anaEkran')));
        await t.pump(const Duration(milliseconds: 600));
      }
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(t.takeException(), isNull, reason: '$sekme $yazi');
    }
    await t.pumpWidget(const SizedBox());
  });
}
