// Reklamlar: 3 dakikada bir geçiş reklamı ve isteğe bağlı ödüllü reklam (AdMob).
//
// iPhone yayın sürümü Ticaron'un kendi AdMob birimlerini kullanır; geliştirme
// sürümünde ve Android'de Google'ın deneme reklamları çıkar.
// Başka kimlik vermek için: --dart-define=REKLAM_GECIS_IOS=... (diğerleri aynı biçimde)
// Telefon dışında (web önizleme) gerçek reklam yerine deneme penceresi çıkar.
import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

const _gecisIos = String.fromEnvironment('REKLAM_GECIS_IOS',
    defaultValue: kReleaseMode ? 'ca-app-pub-1723084284646020/9671582558' : 'ca-app-pub-3940256099942544/4411468910');
const _odulluIos = String.fromEnvironment('REKLAM_ODULLU_IOS',
    defaultValue: kReleaseMode ? 'ca-app-pub-1723084284646020/2201779937' : 'ca-app-pub-3940256099942544/1712485313');
const _gecisAndroid = String.fromEnvironment('REKLAM_GECIS_ANDROID', defaultValue: 'ca-app-pub-3940256099942544/1033173712');
const _odulluAndroid = String.fromEnvironment('REKLAM_ODULLU_ANDROID', defaultValue: 'ca-app-pub-3940256099942544/5224354917');

class ReklamServisi {
  /// İki geçiş reklamı arasındaki oyun süresi (saniye).
  static const aralik = 180.0;
  static const gunlukOdulSiniri = 8;
  static const _kaldirAnahtari = 'ticaron_reklamsiz';
  static const _sayacAnahtari = 'ticaron_odullu';

  static final navigator = GlobalKey<NavigatorState>();
  static final kaldirildi = ValueNotifier<bool>(false);

  static bool _hazir = false;
  static bool _gosteriliyor = false;
  static double _gecen = 0;
  static InterstitialAd? _gecis;
  static RewardedAd? _odullu;

  static bool get _telefon =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> baslat() async {
    final p = await SharedPreferences.getInstance();
    kaldirildi.value = p.getBool(_kaldirAnahtari) ?? false;
    if (_telefon) {
      try {
        // Apple, reklam takibinden önce izin sorulmasını şart koşar.
        if (_ios && await AppTrackingTransparency.trackingAuthorizationStatus == TrackingStatus.notDetermined) {
          await Future<void>.delayed(const Duration(seconds: 1));
          await AppTrackingTransparency.requestTrackingAuthorization();
        }
        await MobileAds.instance.initialize();
        // Oyunda küfür yasak; reklamlar da genel izleyiciye uygun olsun.
        await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg));
      } catch (e) {
        debugPrint('Reklam sistemi açılamadı: $e');
        return;
      }
      _gecisYukle();
      _odulluYukle();
    }
    _hazir = true;
  }

  static Future<void> kaldir() async {
    kaldirildi.value = true;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kaldirAnahtari, true);
  }

  static void _gecisYukle() => InterstitialAd.load(
        adUnitId: _ios ? _gecisIos : _gecisAndroid,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(onAdLoaded: (r) => _gecis = r, onAdFailedToLoad: (e) => _gecis = null),
      );

  static void _odulluYukle() => RewardedAd.load(
        adUnitId: _ios ? _odulluIos : _odulluAndroid,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(onAdLoaded: (r) => _odullu = r, onAdFailedToLoad: (e) => _odullu = null),
      );

  /// Oyun açıkken geçen süreyi sayar; süre dolunca geçiş reklamı gösterir.
  static void sureEkle(double saniye) {
    if (!_hazir || kaldirildi.value || _gosteriliyor) return;
    _gecen += saniye;
    if (_gecen >= aralik) gecisGoster();
  }

  static Future<void> gecisGoster() async {
    if (_gosteriliyor) return;
    _gecen = 0;
    if (!_telefon) {
      await _deneme(odullu: false);
      return;
    }
    final r = _gecis;
    if (r == null) {
      _gecisYukle();
      return;
    }
    _gecis = null;
    _gosteriliyor = true;
    void bitti(InterstitialAd a) {
      a.dispose();
      _gosteriliyor = false;
      _gecisYukle();
    }

    r.fullScreenContentCallback =
        FullScreenContentCallback(onAdDismissedFullScreenContent: bitti, onAdFailedToShowFullScreenContent: (a, _) => bitti(a));
    await r.show();
  }

  /// Ödüllü reklam gösterir. Oyuncu sonuna kadar izlediyse true.
  static Future<bool> odulluGoster() async {
    if (_gosteriliyor) return false;
    // Ödüllü reklam izleyene hemen ardından geçiş reklamı gösterme.
    _gecen = 0;
    if (!_telefon) return _deneme(odullu: true);
    final r = _odullu;
    if (r == null) {
      _odulluYukle();
      return false;
    }
    _odullu = null;
    _gosteriliyor = true;
    var kazandi = false;
    final sonuc = Completer<bool>();
    void bitti(RewardedAd a) {
      a.dispose();
      _gosteriliyor = false;
      _odulluYukle();
      if (!sonuc.isCompleted) sonuc.complete(kazandi);
    }

    r.fullScreenContentCallback =
        FullScreenContentCallback(onAdDismissedFullScreenContent: bitti, onAdFailedToShowFullScreenContent: (a, _) => bitti(a));
    await r.show(onUserEarnedReward: (_, _) => kazandi = true);
    return sonuc.future;
  }

  static String _bugun() => DateTime.now().toIso8601String().substring(0, 10);

  /// Bugün kaç para ödülü hakkı kaldı.
  static Future<int> kalanOdul() async {
    final p = await SharedPreferences.getInstance();
    final k = (p.getString(_sayacAnahtari) ?? '').split(':');
    final izlenen = k.length == 2 && k[0] == _bugun() ? int.tryParse(k[1]) ?? 0 : 0;
    return gunlukOdulSiniri - izlenen;
  }

  static Future<void> odulSay() async {
    final izlenen = gunlukOdulSiniri - await kalanOdul() + 1;
    final p = await SharedPreferences.getInstance();
    await p.setString(_sayacAnahtari, '${_bugun()}:$izlenen');
  }

  static Future<bool> _deneme({required bool odullu}) async {
    final context = navigator.currentContext;
    if (context == null) return false;
    _gosteriliyor = true;
    final sonuc = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _DenemeReklami(odullu));
    _gosteriliyor = false;
    return sonuc ?? false;
  }
}

class _DenemeReklami extends StatefulWidget {
  final bool odullu;
  const _DenemeReklami(this.odullu);

  @override
  State<_DenemeReklami> createState() => _DenemeReklamiState();
}

class _DenemeReklamiState extends State<_DenemeReklami> {
  int kalan = 5;
  late final Timer _sayac = Timer.periodic(const Duration(seconds: 1), (t) {
    setState(() => kalan--);
    if (kalan <= 0) t.cancel();
  });

  @override
  void initState() {
    super.initState();
    _sayac.isActive;
  }

  @override
  void dispose() {
    _sayac.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.odullu ? 'Ödüllü reklam (deneme)' : 'Reklam (deneme)', textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('📺', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 10),
          Text(kalan > 0 ? '$kalan saniye…' : 'Bitti', style: const TextStyle(color: soluk)),
          const SizedBox(height: 6),
          const Text('Telefonda burada gerçek reklam çıkar.', textAlign: TextAlign.center, style: TextStyle(color: soluk, fontSize: 12)),
        ]),
        actions: [
          if (widget.odullu && kalan > 0) TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: kalan > 0 ? null : () => Navigator.pop(context, true), child: const Text('Kapat')),
        ],
      );
}
