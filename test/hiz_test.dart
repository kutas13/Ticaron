import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';

void main() {
  test('1,5 hız yalnız yeni kazanılan puanı ve yükseltme süresini etkiler, kayıtta kalır', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız')..siparisSayisi = 10;
    final once = o.xp;
    final sure = o.yukseltmeSuresi(o.sube);
    o.hizAyarla(1.5);
    expect(o.xp, once);
    o.siparisSayisi += 10;
    expect(o.xp, once + 150);
    expect(o.yukseltmeSuresi(o.sube), closeTo(sure / 1.5, 1e-9));
    final (yeni, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(yeni.xp, o.xp);
    expect(yeni.hiz, 1.5);
  });
}
