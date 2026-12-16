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

const avrupaUlkeleri = <Ulke>[
  Ulke('DE', 'Almanya', 'EUR', 84, 52),
  Ulke('GB', 'Birleşik Krallık', 'GBP', 68, 52),
  Ulke('FR', 'Fransa', 'EUR', 68, 45),
  Ulke('IT', 'İtalya', 'EUR', 59, 38),
  Ulke('ES', 'İspanya', 'EUR', 48, 34),
  Ulke('NL', 'Hollanda', 'EUR', 18, 62),
  Ulke('BE', 'Belçika', 'EUR', 12, 55),
  Ulke('CH', 'İsviçre', 'CHF', 9, 100),
  Ulke('AT', 'Avusturya', 'EUR', 9, 57),
  Ulke('SE', 'İsveç', 'SEK', 10.5, 56),
  Ulke('NO', 'Norveç', 'NOK', 5.5, 90),
  Ulke('PL', 'Polonya', 'PLN', 37, 24),
  Ulke('CZ', 'Çekya', 'CZK', 11, 31),
  Ulke('HU', 'Macaristan', 'HUF', 9.6, 22),
  Ulke('RO', 'Romanya', 'RON', 19, 17),
  Ulke('GR', 'Yunanistan', 'EUR', 10.4, 22),
];

/// Kur çekilen para birimleri.
final _paralar = {for (final u in avrupaUlkeleri) u.para};

/// İnternet ve kayıt yoksa kullanılan yaklaşık değerler (1 birim kaç TL). Gerçek kur gelince ezilir.
const _yaklasikKur = <String, double>{
  'EUR': 38.0,
  'GBP': 45.0,
  'CHF': 41.0,
  'SEK': 3.4,
  'NOK': 3.3,
  'PLN': 8.9,
  'CZK': 1.5,
  'HUF': 0.095,
  'RON': 7.6,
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
  Timer? _sayac;

  /// Veri gerçekten internetten (ya da önceki bir internet kaydından) mı geldi?
  bool get gercek => zaman != null;

  /// 1 [para] birimi kaç TL.
  double kur(String para) => _kurlar[para] ?? _yaklasikKur[para] ?? 0;

  /// TL tutarını [para] birimine çevirir.
  double cevir(double tl, String para) {
    final k = kur(para);
    return k <= 0 ? 0 : tl / k;
  }

  /// Kayıtlı kuru yükler, sonra yeniler; sonra düzenli yenilemeyi başlatır.
  Future<void> baslat() async {
    _sayac ??= Timer.periodic(yenilemeAraligi, (_) => yenile());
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

  @override
  void dispose() {
    _sayac?.cancel();
    super.dispose();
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

  @override
  void initState() {
    super.initState();
    _kur.addListener(_degisti);
    _kur.baslat();
  }

  void _degisti() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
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
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(color: kart, borderRadius: BorderRadius.circular(18), border: Border.all(color: cizgi)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.public_rounded, color: mavi, size: 22),
          const SizedBox(width: 8),
          const Expanded(child: Text('Avrupa pazarları', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: altin.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
            child: const Text('YAKINDA', style: TextStyle(color: altin, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('Türkiye\'de büyüyünce Avrupa\'ya açılacaksın. $alt.', style: const TextStyle(color: soluk, fontSize: 11.5)),
        const SizedBox(height: 8),
        for (final u in avrupaUlkeleri)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Text(u.bayrak, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.ad, style: TextStyle(fontWeight: FontWeight.w700, color: u.acik ? null : soluk)),
                  Text('${_nufus(u.nufusMilyon)} kişi • kişi başı ~${u.kisiBasiGelirBin.round()} bin \$', style: const TextStyle(color: soluk, fontSize: 10.5)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('1 ${u.para}', style: const TextStyle(fontSize: 11, color: soluk)),
                Text('₺${_kurYazi(_kur.kur(u.para))}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              ]),
              const SizedBox(width: 8),
              Icon(u.acik ? Icons.lock_open_rounded : Icons.lock_outline_rounded, size: 18, color: soluk),
            ]),
          ),
      ]),
    );
  }

  String _nufus(double m) => m >= 10 ? '${m.round()} milyon' : '${m.toString().replaceAll('.', ',')} milyon';
}
