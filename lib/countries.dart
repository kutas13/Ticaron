// Avrupa ülkeleri: oyuna açılmadan önce altyapı. Ülkeler "yakında" görünür, kurlar güncel çekilir.
//
// Kur kaynağı: Avrupa Merkez Bankası günlük kurları (frankfurter.dev, ücretsiz ve anahtarsız).
// Alınan kur telefonda saklanır; internet yoksa son kayıt, o da yoksa yaklaşık değer kullanılır.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'economy.dart';
import 'theme.dart';

/// Oyunda yer alacak bir ülke.
class Ulke {
  /// ISO 3166 kodu (bayrak buradan çizilir).
  final String kod;
  final String ad;

  /// Para birimi kodu (EUR, GBP...).
  final String para;

  /// Milyon kişi ve kişi başı yıllık gelir (bin dolar), yaklaşık.
  final double nufusMilyon, kisiBasiGelirBin;

  /// Oyuncuya açık mı? Şimdilik yalnız Türkiye açık.
  final bool acik;
  const Ulke(this.kod, this.ad, this.para, this.nufusMilyon, this.kisiBasiGelirBin, {this.acik = false});

  /// "TR" → 🇹🇷
  String get bayrak => String.fromCharCodes([for (final c in kod.codeUnits) 0x1F1E6 + c - 0x41]);
}

/// Avrupa'da yalnız euro kullanan ülkeler yer alır; işlemler euro ile yapılır.
const avrupaUlkeleri = <Ulke>[
  Ulke('DE', 'Almanya', 'EUR', 84, 52),
  Ulke('FR', 'Fransa', 'EUR', 68, 45),
  Ulke('IT', 'İtalya', 'EUR', 59, 38),
  Ulke('ES', 'İspanya', 'EUR', 48, 34),
  Ulke('NL', 'Hollanda', 'EUR', 18, 62),
  Ulke('BE', 'Belçika', 'EUR', 12, 55),
  Ulke('AT', 'Avusturya', 'EUR', 9, 57),
  Ulke('PT', 'Portekiz', 'EUR', 10.4, 27),
  Ulke('IE', 'İrlanda', 'EUR', 5.3, 100),
  Ulke('FI', 'Finlandiya', 'EUR', 5.6, 53),
  Ulke('GR', 'Yunanistan', 'EUR', 10.4, 22),
  Ulke('SK', 'Slovakya', 'EUR', 5.4, 24),
  Ulke('SI', 'Slovenya', 'EUR', 2.1, 32),
  Ulke('HR', 'Hırvatistan', 'EUR', 3.9, 21),
  Ulke('LT', 'Litvanya', 'EUR', 2.9, 27),
  Ulke('LV', 'Letonya', 'EUR', 1.9, 22),
  Ulke('EE', 'Estonya', 'EUR', 1.4, 30),
  Ulke('LU', 'Lüksemburg', 'EUR', 0.7, 128),
];

/// Kur çekilen para birimleri.
final _paralar = {'USD', for (final u in avrupaUlkeleri) u.para};

/// İnternet ve kayıt yoksa kullanılan yaklaşık değerler (1 birim kaç TL). Gerçek kur gelince ezilir.
const _yaklasikKur = <String, double>{
  'EUR': 49.0,
  'USD': 42.0,
};

/// Güncel kur servisi: açıkken yarım saatte bir yeniler.
class KurServisi extends ChangeNotifier {
  KurServisi._();
  static final KurServisi ornek = KurServisi._();

  static const _anahtar = 'ticaron_kurlar', _zamanAnahtari = 'ticaron_kur_zamani';
  static const yenilemeAraligi = Duration(minutes: 30);
  static const adres = 'https://api.frankfurter.dev/v1/latest';

  final Map<String, double> _kurlar = {};
  DateTime? zaman;
  bool _calisiyor = false;

  /// Veri gerçekten internetten (ya da önceki bir internet kaydından) mı geldi?
  bool get gercek => zaman != null;

  /// 1 [para] birimi kaç TL.
  double kur(String para) => _kurlar[para] ?? _yaklasikKur[para] ?? 0;

  /// TL tutarını [para] birimine çevirir.
  double cevir(double tl, String para) {
    final k = kur(para);
    return k <= 0 ? 0 : tl / k;
  }

  /// Kayıtlı kuru yükler; eskimişse yeniler.
  Future<void> baslat() async {
    if (_kurlar.isEmpty) await _kayittanOku();
    if (zaman == null || DateTime.now().difference(zaman!) > yenilemeAraligi) await yenile();
  }

  Future<void> _kayittanOku() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_anahtar);
      if (s == null) return;
      _kurlar
        ..clear()
        ..addAll((jsonDecode(s) as Map).map((k, v) => MapEntry('$k', (v as num).toDouble())));
      gercekKurlar.addAll(_kurlar);
      final z = p.getInt(_zamanAnahtari);
      zaman = z == null ? null : DateTime.fromMillisecondsSinceEpoch(z);
      notifyListeners();
    } catch (_) {}
  }

  /// Kurları internetten çeker. Hata olursa eldeki değer kalır.
  Future<bool> yenile() async {
    if (_calisiyor) return false;
    _calisiyor = true;
    try {
      final r = await http.get(Uri.parse('$adres?base=TRY&symbols=${_paralar.join(',')}')).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return false;
      final tl = ((jsonDecode(r.body) as Map)['rates'] as Map).map((k, v) => MapEntry('$k', (v as num).toDouble()));
      final yeni = <String, double>{for (final e in tl.entries) if (e.value > 0) e.key: 1 / e.value};
      if (yeni.isEmpty) return false;
      _kurlar.addAll(yeni);
      gercekKurlar.addAll(yeni);
      zaman = DateTime.now();
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(_anahtar, jsonEncode(_kurlar));
        await p.setInt(_zamanAnahtari, zaman!.millisecondsSinceEpoch);
      } catch (_) {}
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Kur alınamadı: $e');
      return false;
    } finally {
      _calisiyor = false;
    }
  }

}

String _kurYazi(double v) => v >= 10 ? v.toStringAsFixed(2).replaceAll('.', ',') : v.toStringAsFixed(v >= 1 ? 2 : 3).replaceAll('.', ',');

/// Haritanın altında: açılacak Avrupa ülkeleri ve güncel kurları.
class AvrupaKarti extends StatefulWidget {
  const AvrupaKarti({super.key});

  @override
  State<AvrupaKarti> createState() => _AvrupaKartiState();
}

class _AvrupaKartiState extends State<AvrupaKarti> {
  final _kur = KurServisi.ornek;
  Timer? _sayac;
  bool _acik = false;

  @override
  void initState() {
    super.initState();
    _kur.addListener(_degisti);
    _kur.baslat();
    // Kart ekrandayken yarım saatte bir yenilenir.
    _sayac = Timer.periodic(KurServisi.yenilemeAraligi, (_) => _kur.yenile());
  }

  void _degisti() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _sayac?.cancel();
    _kur.removeListener(_degisti);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = _kur.zaman;
    final alt = z == null
        ? 'Kurlar yaklaşık, bağlanınca güncellenir'
        : 'Güncel kur, ${z.hour.toString().padLeft(2, '0')}:${z.minute.toString().padLeft(2, '0')} itibarıyla';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: kart, borderRadius: BorderRadius.circular(18), border: Border.all(color: cizgi)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => setState(() => _acik = !_acik),
          child: Row(children: [
            const Icon(Icons.euro_rounded, color: mavi, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Avrupa pazarları', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('${avrupaUlkeleri.length} euro ülkesi • 1 € = ₺${_kurYazi(_kur.kur('EUR'))}', style: const TextStyle(color: soluk, fontSize: 11.5)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: altin.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
              child: const Text('YAKINDA', style: TextStyle(color: altin, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
            ),
            Icon(_acik ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: soluk),
          ]),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 2, children: [for (final u in avrupaUlkeleri) Text(u.bayrak, style: const TextStyle(fontSize: 20))]),
        if (_acik) ...[
          const SizedBox(height: 6),
          Text('Türkiye\'de büyüyünce Avrupa\'ya açılacaksın; işlemler euro ile yapılır. $alt.', style: const TextStyle(color: soluk, fontSize: 11.5)),
          const SizedBox(height: 4),
          for (final u in avrupaUlkeleri)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Text(u.bayrak, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(child: Text(u.ad, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text('${_nufus(u.nufusMilyon)} kişi', style: const TextStyle(color: soluk, fontSize: 11)),
              ]),
            ),
        ],
      ]),
    );
  }

  String _nufus(double m) => m >= 10 ? '${m.round()} milyon' : '${m.toString().replaceAll('.', ',')} milyon';
}
