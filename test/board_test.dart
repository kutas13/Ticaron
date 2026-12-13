import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3))..sadeMod = true;

void main() {
  setUp(() => Ses.etkin = false);

  test('kasa derin eksideyken dükkan mal almaya devam eder ve toparlanır', () {
    final o = yeni();
    o.para = -200000;
    o.ilerle(2 * 3600);
    expect(o.toplamSatis, greaterThan(0));
    expect(o.sube.stok + o.yoldaSube(o.sube), greaterThan(0));
    expect(o.para, greaterThan(-200000));
  });

  test('yeni oyun iki saatte eksiye saplanmaz ve büyür', () {
    final o = yeni();
    final bas = o.deger;
    o.ilerle(2 * 3600);
    expect(o.para, greaterThan(0));
    expect(o.deger, greaterThan(bas));
  });

  test('müdür bir kez ödenir, kapasitesi vardır ve kayıtta kalır', () {
    final o = yeni();
    o.para = 1e8;
    final id = magazaMudurKimligi('Bakkal');
    final u = o.kurulUcreti(id);
    expect(o.kurulaAl(id), isTrue);
    expect(o.para, closeTo(1e8 - u, 1));
    expect(o.magazaMudurlu(o.sube), isTrue);
    expect(o.kurulKapasitesi(id), magazaMudurKapasitesi);
    final (y, _) = Oyun.yukle(o.kaydet(DateTime.now()));
    expect(y.kurulSayisi(id), 1);
  });

  test('parası yetmeyen müdür tutamaz', () {
    final o = yeni();
    o.para = 0;
    expect(o.kurulaAl('mali'), isFalse);
    expect(o.kurulSayisi('mali'), 0);
  });

  test('insan kaynakları müdürü eksik kasiyeri alır', () {
    final o = yeni();
    o.para = 1e8;
    expect(o.kurulaAl('ik'), isTrue);
    expect(o.sube.var_('kasiyer'), isTrue);
  });

  test('oyuncu yokken satış olmasa da şirket değeri düşmez', () {
    final o = yeni();
    o.para = 1000000;
    o.sube
      ..otoSiparis = false
      ..stok = 0;
    final once = o.deger;
    final r = o.cevrimdisi(const Duration(hours: 5));
    expect(o.deger, greaterThanOrEqualTo(once - 1));
    expect(r.degerFarki, greaterThanOrEqualTo(-1));
  });

  test('açılış özeti gelir ve giderleri kalem kalem toplar', () {
    final o = yeni();
    final once = o.para;
    final r = o.cevrimdisi(const Duration(hours: 2));
    expect(r.nakit!.toplamGiris, greaterThan(0));
    expect(r.nakit!.toplamCikis, greaterThan(0));
    expect(r.nakit!.toplamNet, closeTo(o.para - once, 1));
  });
}
