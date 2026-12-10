import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/filter.dart';

void main() {
  test('küfür, kılık değiştirmiş küfür, bağlantı ve telefon engellenir', () {
    for (final m in [
      'siktir git', 'SİKTİR', 'SIKTIR', 'siiiktir', 's i k t i r', 's.i.k.t.i.r', '\$iktir', 'orospu çocuğu',
      'amk ya', 'a q', 'piç', 'göt', 'yavşak herif', 'şerefsiz', 'ananı', 'sen salak mısın',
      'gel www.dolandirici.com', 'http://x.y', 'numaram 0532 123 45 67',
    ]) {
      expect(uygunsuzMu(m), isTrue, reason: m);
    }
  });

  test('normal ticaret konuşması engellenmez', () {
    for (final m in [
      'Selam patronlar', 'sık sık sipariş veriyorum', 'çok sıkıştım nakitte', 'sıkıntı yok', 'depoya mal aldım',
      'malları götürdüm', 'Götür beni', 'amcam bakkal', 'Amasya’da şube açtım', 'piknik yapalım', 'kârım 1.250.000 TL',
      'Pazartesi indirim var', 'ananas satıyorum', 'sikke biriktiriyorum',
    ]) {
      expect(uygunsuzMu(m), isFalse, reason: m);
    }
  });
}
