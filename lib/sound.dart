// Oyun sesleri. Ses çalınamazsa oyun sessizce devam eder.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class Ses {
  /// Testlerde kapatılır.
  static bool etkin = true;

  /// Oyuncunun ayarı.
  static bool acik = true;

  static final Map<String, AudioPlayer> _calarlar = {};

  static void satis() => _cal('satis');
  static void al() => _cal('al');
  static void seviye() => _cal('seviye');
  static void odul() => _cal('odul');
  static void ayBitti() => _cal('ay');

  static Future<void> _cal(String ad) async {
    if (!etkin || !acik) return;
    try {
      final p = _calarlar.putIfAbsent(ad, AudioPlayer.new);
      await p.stop();
      await p.play(AssetSource('sounds/$ad.wav'));
    } catch (e) {
      debugPrint('Ses çalınamadı: $e');
    }
  }
}
