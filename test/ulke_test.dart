import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/servet.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/ulke.dart';

Oyun zenginOyun() {
  final o = Oyun.yeni('Deneme Ticaret', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(3))..sadeMod = true;
  o.para = 5e8;
  o.kaliciXp = 5000000;
  return o;
}

void main() {
  setUp(() => Ses.etkin = false);

  test('Almanya: şehirler, il verisi ve harita bağlamı', () {
    expect(almanyaIlleri.length, 27);
    expect(ilBul(105).ad, 'Frankfurt');
    expect(ilBul(103).ad, 'Münih');
    expect(ilBul(101).ad, 'Berlin');
    expect(ilBul(101).veri.kira, greaterThan(ilBul(34).veri.kira));
    expect(ulkedeCalis('DE', () => iller.length), 27);
    expect(iller.length, 81);
    expect(ulkedeCalis('DE', () => tl(avroKuru * 10)), '€10,00');
  });

  test('Almanya açılır, işler, para transferi olur, kayıt korunur', () {
    final o = zenginOyun();
    expect(o.patronSeviyesi, greaterThanOrEqualTo(almanyaPazari.seviye));
    expect(o.ulkeAcmaEngeli(almanyaPazari), isNull);
    final once = o.para;
    expect(o.ulkeAc(almanyaPazari, meslekBul('Bakkal'), ilBul(101)), isTrue);
    expect(o.para, closeTo(once - almanyaPazari.bedel, 1));
    final de = o.yanSirketler['DE']!;
    expect(de.ulke, 'DE');
    expect(de.subeler.single.plaka, 101);
    expect(de.para, greaterThan(0));
    // Para defteri iki şirkette de tutarlı.
    expect(o.muhasebe.kasaBasi + o.muhasebe.defter.toplamNet, closeTo(o.para, 1e-3));
    expect(de.muhasebe.kasaBasi + de.muhasebe.defter.toplamNet, closeTo(de.para, 1e-3));

    final ciro0 = de.toplamSatis;
    o.ilerle(600);
    expect(de.toplamSatis, greaterThan(ciro0), reason: 'Almanya dükkanı ana şirketle birlikte satış yapar');
    expect(o.deger, greaterThan(o.yanSirketDegeri));

    final trOnce = o.para, deOnce = de.para;
    expect(o.paraGonder('TR', 'DE', 1e6), isNull);
    expect(o.para, closeTo(trOnce - 1e6, 1));
    expect(de.para, closeTo(deOnce + 1e6 - o.transferMasrafi('TR', 'DE', 1e6), 1));
    expect(o.paraGonder('DE', 'TR', de.para + 1), isNotNull);
    expect(o.muhasebe.kasaBasi + o.muhasebe.defter.toplamNet, closeTo(o.para, 1e-3));
    expect(de.muhasebe.kasaBasi + de.muhasebe.defter.toplamNet, closeTo(de.para, 1e-3));

    final (y, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(y.yanSirketler.keys, ['DE']);
    expect(y.yanSirketler['DE']!.subeler.single.plaka, 101);
    expect(y.yanSirketler['DE']!.para, closeTo(de.para, 1));
    expect(y.yanSirketler['DE']!.ulke, 'DE');
  });

  test('Almanya Türkiye\'den daha zor: vergi yüksek, kira pahalı', () {
    final o = zenginOyun();
    o.ulkeAc(almanyaPazari, meslekBul('Bakkal'), ilBul(101));
    final de = o.yanSirketler['DE']!;
    expect(de.vergiOrani, greaterThan(o.vergiOrani));
    final kiraDe = ulkedeCalis('DE', () => de.aylikKira(de.sube));
    expect(kiraDe, greaterThan(o.aylikKira(o.sube)));
  });

  test('Kişisel servet: ülkesinin kasasından alınır, değeri değişir, kayıtta kalır, satılır', () {
    final o = zenginOyun();
    final araba = servetUrunu('tr_ar2')!, ev = servetUrunu('de_ev1')!;
    expect(o.servetAlmaEngeli(ev), isNotNull, reason: 'Almanya açılmadan Almanya ilanı alınamaz');
    o.ulkeAc(almanyaPazari, meslekBul('Bakkal'), ilBul(101));
    final de = o.yanSirketler['DE']!;
    o.paraGonder('TR', 'DE', 1e8);
    final tr0 = o.para, de0 = de.para;
    expect(o.servetAl(araba), isTrue);
    expect(o.para, closeTo(tr0 - o.servetFiyati(araba), 1));
    expect(o.servetAl(ev), isTrue);
    expect(de.para, closeTo(de0 - o.servetFiyati(ev), 1));
    expect(o.servet.length, 2);
    expect(o.toplamServet, greaterThan(o.deger));
    o.ilerle(60.0 * 60);
    final a = o.servet.firstWhere((v) => v.id == 'tr_ar2'), e = o.servet.firstWhere((v) => v.id == 'de_ev1');
    expect(a.deger(o.bugun), lessThan(a.alis), reason: 'araba değer kaybeder');
    expect(e.deger(o.bugun), greaterThan(e.alis), reason: 'ev değer kazanır');
    final (y, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(y.servet.map((v) => v.id), ['tr_ar2', 'de_ev1']);
    final dePara = de.para;
    expect(o.servetSat(e), isTrue);
    expect(de.para, greaterThan(dePara));
    expect(o.muhasebe.kasaBasi + o.muhasebe.defter.toplamNet, closeTo(o.para, 1e-3));
    expect(de.muhasebe.kasaBasi + de.muhasebe.defter.toplamNet, closeTo(de.para, 1e-3));
  });
}
