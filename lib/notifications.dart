// Bildirimler: yükseltme bitti, fırsat başladı, günlük ödül, şirket durdu gibi geri çağıran hatırlatmalar.
// Telefon uyurken planlanır: oyun arka plana alınırken [planla], açılınca [iptalHepsi] çağrılır.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'game.dart';

class PlanliBildirim {
  final int id;
  final DateTime zaman;
  final String baslik, metin;
  const PlanliBildirim(this.id, this.zaman, this.baslik, this.metin);
}

/// Gece 23:00 ile sabah 08:00 arasına denk gelen bildirimi sabah 08:30'a kaydırır.
DateTime rahatSaat(DateTime t) {
  if (t.hour >= 23) return DateTime(t.year, t.month, t.day + 1, 8, 30);
  if (t.hour < 8) return DateTime(t.year, t.month, t.day, 8, 30);
  return t;
}

/// Oyunun durumuna göre planlanacak bildirimler. Saf işlev: test edilebilir.
List<PlanliBildirim> bildirimleriHesapla(Oyun o, DateTime simdi) {
  final l = <PlanliBildirim>[];
  void ekle(int id, DateTime t, String b, String m) {
    final z = rahatSaat(t);
    if (z.isAfter(simdi.add(const Duration(seconds: 20)))) l.add(PlanliBildirim(id, z, b, m));
  }

  for (var i = 0; i < o.subeler.length; i++) {
    final s = o.subeler[i];
    if (s.yukseltmeKalan > 0) {
      ekle(10 + i, simdi.add(Duration(seconds: s.yukseltmeKalan.ceil())), '${s.ad} yükseldi!', 'Yükseltme tamamlandı. Sıradaki hedefe bak.');
    }
  }
  var n = 0;
  for (final e in o.ilAciliyor.entries) {
    ekle(40 + n++, simdi.add(Duration(seconds: e.value.ceil())), '${ilBul(e.key).ad} ili açıldı!', 'Artık orada şube kurabilirsin.');
  }
  if (o.banka.krediler.isNotEmpty) {
    final kalan = aySuresi - o.aydaGecen;
    ekle(50, simdi.add(Duration(seconds: (kalan - 120).ceil())), 'Kredi taksiti yaklaşıyor', 'Kasada taksit için para olsun, gecikme faiz getirir.');
  }
  ekle(51, simdi.add(Duration(seconds: Oyun.cevrimdisiSiniriSn)), 'Şirketin seni bekliyor', 'Sen yokken çalışma süresi doldu. Gel, yükselt ve yeni hedefe bak.');
  final yarin = DateTime(simdi.year, simdi.month, simdi.day + 1, 10);
  ekle(52, yarin, 'Günlük ödülün hazır', 'Seriyi bozma: ödülünü al, görevlere bak.');
  if (o.canliEtkinlik) {
    var t = simdi;
    for (var k = 0; k < 2; k++) {
      final (tur, bas, bit) = o.siradakiFirsat(t);
      ekle(60 + k, bas, tur == 1 ? 'Fırsat başladı: yükseltmeler %30 indirimli' : 'Fırsat başladı: il açmak %30 indirimli', '2 saat sürer. Kaçırma!');
      t = bit;
    }
  }
  return l;
}

class Bildirim {
  static final _p = FlutterLocalNotificationsPlugin();
  static const _anahtar = 'ticaron_bildirim';

  /// Oyuncu bildirimleri açtı mı (izin verildi ve ayarı açık).
  static final acik = ValueNotifier<bool>(false);

  /// Oyuncu daha önce karar verdi mi (kapalı ya da açık); karar verdiyse tekrar sorulmaz.
  static final karar = ValueNotifier<bool>(true);
  static bool _hazir = false;

  static bool get destekli => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static Future<void> baslat() async {
    if (!destekli) return;
    try {
      tz.initializeTimeZones();
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
      );
      final k = (await SharedPreferences.getInstance()).getString(_anahtar);
      acik.value = k == 'acik';
      karar.value = k != null;
      _hazir = true;
    } catch (e) {
      debugPrint('Bildirimler başlatılamadı: $e');
    }
  }

  /// Sistem izin penceresini açar; sonucu kaydeder.
  static Future<bool> izinIste() async {
    if (!_hazir) return false;
    var tamam = false;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        tamam = await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true) ?? false;
      } else {
        tamam = await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
      }
    } catch (e) {
      debugPrint('Bildirim izni alınamadı: $e');
    }
    await ayarla(tamam);
    return tamam;
  }

  static Future<void> ayarla(bool ac) async {
    acik.value = ac;
    karar.value = true;
    await (await SharedPreferences.getInstance()).setString(_anahtar, ac ? 'acik' : 'kapali');
    if (!ac && _hazir) await _p.cancelAll();
  }

  static Future<void> iptalHepsi() async {
    if (_hazir) await _p.cancelAll();
  }

  /// Oyun arka plana alınırken sıradaki hatırlatmaları kurar.
  static Future<void> planla(Oyun o) async {
    if (!_hazir || !acik.value) return;
    try {
      await _p.cancelAll();
      final simdi = DateTime.now();
      for (final b in bildirimleriHesapla(o, simdi)) {
        await _p.zonedSchedule(
          id: b.id,
          title: b.baslik,
          body: b.metin,
          scheduledDate: tz.TZDateTime.from(b.zaman, tz.UTC),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('ticaron_hatirlatma', 'Hatırlatmalar', channelDescription: 'Yükseltme, fırsat ve ödül hatırlatmaları'),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Bildirimler planlanamadı: $e');
    }
  }
}
