// Oyun içi satın alma. Ürün kodları App Store Connect ve Play Console'da
// aynı adla oluşturulmalı; fiyatlar oradan gelir.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads.dart';
import 'game.dart';

class Urun {
  final String id, ikon, ad, aciklama;

  /// Oyunda kasaya eklenecek para; 0 ise reklamsız paketi.
  final double para;
  const Urun(this.id, this.ikon, this.ad, this.aciklama, this.para);

  bool get kalici => para == 0;
}

const urunler = [
  Urun('ticaron_reklamsiz', '🚫', 'Reklamsız Ticaron', '3 dakikada bir çıkan reklamlar kalıcı olarak kalkar. Ödüllü reklamlar isteğe bağlı kalır.', 0),
  Urun('ticaron_para_1', '💵', 'Küçük sermaye', 'Kasana ₺500.000 eklenir.', 500000),
  Urun('ticaron_para_2', '💰', 'Orta sermaye', 'Kasana ₺2.500.000 eklenir.', 2500000),
  Urun('ticaron_para_3', '🏦', 'Büyük sermaye', 'Kasana ₺10.000.000 eklenir.', 10000000),
];

class Magaza {
  static const _islenenAnahtari = 'ticaron_islenen_odemeler';

  /// Mağazadan gelen ürünler ve fiyatları. Boşsa mağazaya ulaşılamıyor.
  static final fiyatlar = ValueNotifier<Map<String, ProductDetails>>({});

  /// Satın alma sonucunu oyuncuya gösterecek mesaj.
  static final mesaj = ValueNotifier<String?>(null);

  /// Açık oyun ve onu kaydeden işlev; main.dart bağlar.
  static Oyun? Function() oyun = () => null;
  static Future<void> Function() kaydet = () async {};

  static StreamSubscription<List<PurchaseDetails>>? _akis;

  /// Oyun henüz yüklenmeden gelen para satın almaları burada bekler.
  static final List<PurchaseDetails> _bekleyen = [];

  static bool get destekli =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static Future<void> baslat() async {
    if (!destekli || _akis != null) return;
    try {
      final iap = InAppPurchase.instance;
      _akis = iap.purchaseStream.listen((l) async {
        for (final p in l) {
          await _isle(p);
        }
      });
      if (!await iap.isAvailable()) return;
      final cevap = await iap.queryProductDetails({for (final u in urunler) u.id});
      fiyatlar.value = {for (final d in cevap.productDetails) d.id: d};
    } catch (e) {
      debugPrint('Mağaza açılamadı: $e');
    }
  }

  static Future<void> satinAl(Urun u) async {
    final d = fiyatlar.value[u.id];
    if (d == null) {
      mesaj.value = 'Bu ürün şu an mağazada yok.';
      return;
    }
    final istek = PurchaseParam(productDetails: d);
    try {
      if (u.kalici) {
        await InAppPurchase.instance.buyNonConsumable(purchaseParam: istek);
      } else {
        await InAppPurchase.instance.buyConsumable(purchaseParam: istek);
      }
    } catch (e) {
      debugPrint('Satın alma başlatılamadı: $e');
      mesaj.value = 'Satın alma başlatılamadı.';
    }
  }

  /// Apple şartı: kalıcı satın almalar yeni telefonda geri yüklenebilmeli.
  static Future<void> geriYukle() async {
    if (!destekli) return;
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (e) {
      mesaj.value = 'Satın almalar geri yüklenemedi.';
    }
  }

  /// Oyun yüklenince bekleyen ödemeleri teslim eder.
  static Future<void> bekleyenleriIsle() async {
    final l = [..._bekleyen];
    _bekleyen.clear();
    for (final p in l) {
      await _isle(p);
    }
  }

  static Future<void> _isle(PurchaseDetails p) async {
    if (p.status == PurchaseStatus.pending) return;
    if (p.status == PurchaseStatus.error) mesaj.value = 'Ödeme tamamlanamadı.';
    if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
      if (!await teslimEt(p.productID, p.purchaseID)) {
        _bekleyen.add(p);
        return;
      }
    }
    if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
  }

  /// Ürünü oyuncuya verir; aynı ödeme ikinci kez verilmez.
  /// Oyun açık değilse false döner ve ödeme tamamlanmış sayılmaz.
  static Future<bool> teslimEt(String urunId, String? odemeId) async {
    final u = urunler.where((x) => x.id == urunId).firstOrNull;
    if (u == null) return true;
    if (u.kalici) {
      await ReklamServisi.kaldir();
      mesaj.value = 'Reklamlar kaldırıldı. Teşekkürler!';
      return true;
    }
    final o = oyun();
    if (o == null) return false;
    final p = await SharedPreferences.getInstance();
    final islenen = p.getStringList(_islenenAnahtari) ?? [];
    if (odemeId != null && islenen.contains(odemeId)) return true;
    o.paraEkle(u.para);
    await kaydet();
    if (odemeId != null) await p.setStringList(_islenenAnahtari, [...islenen, odemeId]);
    mesaj.value = '${u.ad} kasana eklendi.';
    return true;
  }
}
