import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';

void main() {
  test('önceki sezonun kaydı eski sayılır, yeni kayıt sayılmaz', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market');
    final yeni = o.kaydet(DateTime(2026));
    expect(Oyun.eskiSezon(yeni), isFalse);
    final eski = (jsonDecode(yeni) as Map<String, dynamic>)..remove('sz');
    expect(Oyun.eskiSezon(jsonEncode(eski)), isTrue);
    expect(Oyun.eskiSezon('bozuk'), isFalse);
  });
}
