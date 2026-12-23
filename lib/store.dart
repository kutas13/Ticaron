// Mağaza: gerçek parayla satış yok; gelir yalnızca reklamdan gelir.
// Sınıf, ödüllü reklam sayfası ve main.dart bağlantıları için korunuyor.
import 'package:flutter/foundation.dart';

import 'game.dart';

class Magaza {
  /// Oyuncuya gösterilecek kısa mesaj.
  static final mesaj = ValueNotifier<String?>(null);

  /// Açık oyun ve onu kaydeden işlev; main.dart bağlar.
  static Oyun? Function() oyun = () => null;
  static Future<void> Function() kaydet = () async {};

  static Future<void> baslat() async {}
  static Future<void> bekleyenleriIsle() async {}
}
