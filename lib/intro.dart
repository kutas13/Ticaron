// Her açılışta görünen giriş ekranı: logo, yükleme çubuğu ve ipuçları.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

const ipuclari = [
  'Kasan sen yokken de dolar. 8 saatte bir uğrayıp topla.',
  'Raf boşalırsa satış durur. "DOLDUR" ile tek dokunuşta mal al.',
  'Her gün gel: günlük ödül 7. güne kadar büyür.',
  'Günün 3 görevini bitirince sandık açılır.',
  'Dükkanını büyütmek hem satışı hem kasa kazancını artırır.',
  'İkinci dükkan indirimli. İlk büyük hedefin o olsun.',
  'Müdür tutarsan siparişleri sen yokken de verir.',
  'Fiyatı çok yükseltirsen müşteri azalır, mal rafta kalır.',
  'Seviye atladıkça para ödülü kazanırsın.',
  'Mevsimi gelen ürünü rafa koy, daha çok satar.',
  'Tırla toplu alım birim maliyeti düşürür.',
  'Boşta duran parayı Banka bölümünden mevduata koy.',
];

class IpucuEkrani extends StatefulWidget {
  final VoidCallback onBitti;
  const IpucuEkrani({super.key, required this.onBitti});

  @override
  State<IpucuEkrani> createState() => _IpucuEkraniState();
}

class _IpucuEkraniState extends State<IpucuEkrani> with SingleTickerProviderStateMixin {
  late final AnimationController _yukleme = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  int _no = Random().nextInt(ipuclari.length);
  Timer? _degis;
  bool _bitti = false;

  @override
  void initState() {
    super.initState();
    _yukleme.forward().then((_) => _gec());
    _degis = Timer.periodic(const Duration(milliseconds: 2100), (_) => setState(() => _no = (_no + 1) % ipuclari.length));
  }

  void _gec() {
    if (_bitti || !mounted) return;
    _bitti = true;
    widget.onBitti();
  }

  @override
  void dispose() {
    _degis?.cancel();
    _yukleme.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF061233),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _gec,
          child: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -0.35), radius: 1.1, colors: [Color(0xFF12327A), Color(0xFF040A1F)]),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
                child: Column(children: [
                  const Spacer(flex: 2),
                  Flexible(
                    flex: 8,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.8, end: 1),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutBack,
                      builder: (_, v, c) => Transform.scale(scale: v, child: c),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Image.asset('assets/logo.png', filterQuality: FilterQuality.medium),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Bakkaldan holdinge', style: TextStyle(color: Color(0xFFC9D6FF), fontSize: 16, fontWeight: FontWeight.w600)),
                  const Spacer(flex: 2),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: Container(
                      key: ValueKey(_no),
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 92),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: altinAcik.withValues(alpha: 0.45)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Text('İPUCU', style: TextStyle(color: altinAcik, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                        const SizedBox(height: 6),
                        Text(ipuclari[_no], textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedBuilder(
                    animation: _yukleme,
                    builder: (_, _) => Ilerleme(_yukleme.value, renk: altinAcik, kalinlik: 6),
                  ),
                  const SizedBox(height: 10),
                  const Text('Geçmek için dokun', style: TextStyle(color: Color(0xFFB9C4E8), fontSize: 12)),
                ]),
              ),
            ),
          ),
        ),
      );
}
