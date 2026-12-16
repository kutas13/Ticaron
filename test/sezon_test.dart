import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  test('Yeni sezon: eski kayıt eski sayılır, yeni kayıt sayılmaz', () {
    Ses.etkin = false;
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(1));
    final yeni = o.kaydet(DateTime.now());
    expect(Oyun.eskiSezon(yeni), isFalse);
    final eski = jsonDecode(yeni) as Map<String, dynamic>..remove('sz');
    expect(Oyun.eskiSezon(jsonEncode(eski)), isTrue);
    expect(Oyun.eskiSezon('bozuk'), isFalse);
  });
}
