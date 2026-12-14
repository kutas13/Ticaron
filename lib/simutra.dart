// Simutra açılış perdesi ve güncelleme denetimi.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

/// Yüklü sürüm. pubspec.yaml'daki `version` ile aynı tutulur.
const uygulamaSurumu = '1.0.0';

/// Sürüm bilgisinin okunduğu dosya (depodaki surum.json).
const surumAdresi = 'https://raw.githubusercontent.com/kutas13/Ticaron/main/surum.json';

/// "1.2.0" gibi iki sürümü karşılaştırır: a > b ise pozitif.
int surumKarsilastir(String a, String b) {
  List<int> parca(String s) => s.split('+').first.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
  final x = parca(a), y = parca(b);
  for (var i = 0; i < 3; i++) {
    final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
    if (p != q) return p - q;
  }
  return 0;
}

class GuncellemeBilgisi {
  final String surum, adres, not;
  final bool zorunlu;
  const GuncellemeBilgisi(this.surum, this.adres, this.not, this.zorunlu);
}

class Guncelleme {
  /// surum.json içeriğinden, bu cihaz için bir güncelleme varsa bilgisini çıkarır.
  static GuncellemeBilgisi? coz(String govde, {String yuklu = uygulamaSurumu, TargetPlatform? platform}) {
    try {
      final j = jsonDecode(govde) as Map<String, dynamic>;
      final son = '${j['son'] ?? ''}';
      final p = platform ?? defaultTargetPlatform;
      final adres = '${(p == TargetPlatform.iOS ? j['ios'] : p == TargetPlatform.android ? j['android'] : null) ?? ''}';
      if (son.isEmpty || adres.isEmpty) return null;
      final enAz = '${j['enAz'] ?? ''}';
      final zorunlu = enAz.isNotEmpty && surumKarsilastir(yuklu, enAz) < 0;
      if (surumKarsilastir(son, yuklu) <= 0) return null;
      return GuncellemeBilgisi(son, adres, '${j['not'] ?? ''}', zorunlu);
    } catch (_) {
      return null;
    }
  }

  /// Ağdan bakar; bağlantı yoksa ya da güncelleme yoksa null döner.
  static Future<GuncellemeBilgisi?> kontrol() async {
    if (kIsWeb) return null;
    try {
      final r = await http.get(Uri.parse(surumAdresi)).timeout(const Duration(seconds: 5));
      if (r.statusCode != 200) return null;
      return coz(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  /// Güncelleme varsa pencereyi gösterir.
  static Future<void> sor(BuildContext context) async {
    final b = await kontrol();
    if (b == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: !b.zorunlu,
      builder: (c) => PopScope(
        canPop: !b.zorunlu,
        child: AlertDialog(
          backgroundColor: kart,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: altinGecis),
              child: const Icon(Icons.system_update_rounded, color: Color(0xFF3A2200), size: 28),
            ),
            const SizedBox(height: 12),
            const Text('Yeni sürüm var', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Ticaron ${b.surum} yayınlandı. Sen ${uygulamaSurumu} sürümünü kullanıyorsun.', textAlign: TextAlign.center, style: const TextStyle(color: soluk, height: 1.35)),
            if (b.not.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(b.not, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
            ],
            if (b.zorunlu) ...[
              const SizedBox(height: 10),
              const Text('Devam etmek için güncellemen gerekiyor.', textAlign: TextAlign.center, style: TextStyle(color: kirmizi, fontWeight: FontWeight.w700)),
            ],
          ]),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowDirection: VerticalDirection.down,
          actions: [
            SizedBox(
              width: double.infinity,
              child: OyunButonu(
                key: const ValueKey('guncelle'),
                renk: altin,
                ikon: Icons.download_rounded,
                onTap: () => launchUrl(Uri.parse(b.adres), mode: LaunchMode.externalApplication),
                child: const Text('GÜNCELLE'),
              ),
            ),
            if (!b.zorunlu) TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Sonra')),
          ],
        ),
      ),
    );
  }
}

/// Simutra logosunu yumuşakça gösteren açılış perdesi.
class SimutraAcilisi extends StatefulWidget {
  final VoidCallback onBitti;
  const SimutraAcilisi({super.key, required this.onBitti});

  @override
  State<SimutraAcilisi> createState() => _SimutraAcilisiState();
}

class _SimutraAcilisiState extends State<SimutraAcilisi> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _bitti = false;

  @override
  void initState() {
    super.initState();
    _c.forward().then((_) => _gec());
  }

  void _gec() {
    if (_bitti || !mounted) return;
    _bitti = true;
    widget.onBitti();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF4F0E4),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _gec,
          child: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -0.1), radius: 1.0, colors: [Color(0xFFFBF8F0), Color(0xFFEDE6D3)]),
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = _c.value;
                // 0-0.3 belirir, 0.3-0.8 durur, 0.8-1 kaybolur.
                final g = t < 0.3 ? Curves.easeOut.transform(t / 0.3) : (t > 0.8 ? 1 - (t - 0.8) / 0.2 : 1.0);
                final olcek = 0.9 + 0.1 * Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0));
                return Center(
                  child: Opacity(
                    opacity: g.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: olcek,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: Image.asset('assets/simutra.png', filterQuality: FilterQuality.high),
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
}
