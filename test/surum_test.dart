import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/simutra.dart';

void main() {
  test('sürüm karşılaştırma', () {
    expect(surumKarsilastir('1.0.1', '1.0.0') > 0, isTrue);
    expect(surumKarsilastir('1.0.0', '1.0.0'), 0);
    expect(surumKarsilastir('1.2', '1.10') < 0, isTrue);
    expect(surumKarsilastir('2.0.0+5', '1.9.9') > 0, isTrue);
  });

  test('güncelleme bilgisi: yeni sürüm, adres ve zorunluluk', () {
    const json = '{"son":"1.1.0","enAz":"1.0.5","ios":"https://apps.example/ios","android":"https://play.example/a","not":"Yeni özellikler"}';
    final b = Guncelleme.coz(json, yuklu: '1.0.0', platform: TargetPlatform.iOS)!;
    expect(b.surum, '1.1.0');
    expect(b.adres, 'https://apps.example/ios');
    expect(b.zorunlu, isTrue);
    expect(Guncelleme.coz(json, yuklu: '1.0.8', platform: TargetPlatform.android)!.zorunlu, isFalse);
    expect(Guncelleme.coz(json, yuklu: '1.1.0', platform: TargetPlatform.android), isNull, reason: 'güncel');
    expect(Guncelleme.coz('{"son":"2.0.0","ios":""}', yuklu: '1.0.0', platform: TargetPlatform.iOS), isNull, reason: 'adres yoksa sorma');
    expect(Guncelleme.coz('bozuk', yuklu: '1.0.0'), isNull);
  });
}
