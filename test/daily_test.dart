import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market');

void main() {
  setUp(() => Ses.etkin = false);

  test('kasa zamanla dolar, 8 saatte durur, toplanınca sıfırlanır', () {
    final o = yeni();
    final simdi = DateTime.now();
    expect(o.kasaBirikimi(simdi), closeTo(o.kasaHizi * 2, 200), reason: 'yeni oyunda iki saatlik hazır');
    expect(o.kasaBirikimi(simdi.add(const Duration(days: 3))), closeTo(o.kasaSiniri, 200));
    final para = o.para;
    final alinan = o.kasaTopla(simdi);
    expect(alinan, greaterThan(0));
    expect(o.para, para + alinan);
    expect(o.kasaTopla(simdi), 0);
    expect(o.kasaBirikimi(simdi.add(const Duration(hours: 1))), closeTo(o.kasaHizi, 200));
  });

  test('dükkan büyüdükçe ve çoğaldıkça kasa hızlanır', () {
    final o = yeni();
    final tek = o.kasaHizi;
    o.sube.seviye = 3;
    expect(o.kasaHizi, closeTo(tek * 2, 1));
    o.para = 1e9;
    o.subeAc(meslekBul('Bakkal'), ilBul(34));
    expect(o.kasaHizi, closeTo(tek * 3, 1));
  });

  test('üç görev bitince sandık günde bir kez açılır, ertesi gün sayaç sıfırlanır', () {
    final o = yeni();
    final gun = DateTime.now();
    expect(o.sandikHazir(gun), isFalse);
    expect(o.sandikAc(gun), 0);
    final hedefSatis = o.gunlukGorevler(gun).last.hedef;
    o.siparisSayisi += 2;
    o.kasaSayisi += 2;
    o.toplamSatis += hedefSatis;
    expect(o.sandikHazir(gun), isTrue);
    expect(o.sandikAc(gun), greaterThan(0));
    expect(o.sandikAc(gun), 0);
    final yarin = gun.add(const Duration(days: 1));
    expect(o.sandikAlindi(yarin), isFalse);
    expect(o.gunlukGorevler(yarin).every((g) => !g.tamam), isTrue);
  });

  test('seviye puanla atlanır ve her seviyenin ödülü bir kez alınır', () {
    final o = yeni();
    expect(o.patronSeviyesi, 1);
    expect(o.seviyeOduluVar, isFalse);
    o.kasaSayisi = 5; // 100 puan
    expect(o.patronSeviyesi, 2);
    expect(o.seviyeOduluAl(), greaterThan(0));
    expect(o.seviyeOduluAl(), 0);
  });

  test('kasa, görev ve seviye kaydedilir; eski kayıtta kasa kapalı geçen sürede dolmuş sayılır', () {
    final o = yeni();
    final gun = DateTime.now();
    o.kasaTopla(gun);
    o.gunuYenile(gun);
    final (geri, _) = Oyun.yukle(o.kaydet(gun));
    expect(geri.kasaZamani, o.kasaZamani);
    expect(geri.kasaSayisi, 1);
    expect(geri.gunBasi, o.gunBasi);
    expect(geri.odenenSeviye, o.odenenSeviye);
    final eski = o.kaydet(gun.subtract(const Duration(hours: 5))).replaceAll(RegExp(r'"kasa":\[[^\]]*\],'), '');
    final (yuklenen, _) = Oyun.yukle(eski);
    expect(yuklenen.kasaBirikimi(gun), closeTo(yuklenen.kasaHizi * 5, 500));
  });

  test('müdür yoksa kapalı süre eldeki mal bitince durur', () {
    final o = yeni();
    final s = o.cevrimdisiSuresi(const Duration(hours: 10));
    expect(s.inSeconds, closeTo(o.stokSuresi(o.sube), 2));
    expect(o.cevrimdisiSuresi(const Duration(seconds: 30)), const Duration(seconds: 30));
  });
}
