// Oyunda açılabilen ülkelerin bayrakları: emoji yerine çizilir, her cihazda aynı görünür.
import 'dart:math';

import 'package:flutter/material.dart';

/// [kod] ülkesinin bayrağı ('TR', 'DE'); [en] genişlik, oran 3:2.
class Bayrak extends StatelessWidget {
  final String kod;
  final double en;
  const Bayrak(this.kod, {super.key, this.en = 28});

  @override
  Widget build(BuildContext context) => Container(
        width: en,
        height: en * 2 / 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(en * 0.1),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(en * 0.1),
          child: CustomPaint(painter: _BayrakCizici(kod)),
        ),
      );
}

class _BayrakCizici extends CustomPainter {
  final String kod;
  const _BayrakCizici(this.kod);

  @override
  void paint(Canvas c, Size s) {
    switch (kod) {
      case 'DE':
        const renkler = [Color(0xFF000000), Color(0xFFDD0000), Color(0xFFFFCE00)];
        for (var i = 0; i < 3; i++) {
          c.drawRect(Rect.fromLTWH(0, s.height * i / 3, s.width, s.height / 3 + 0.5), Paint()..color = renkler[i]);
        }
      default:
        // Türk bayrağı: kırmızı zemin, ay ve yıldız (resmi oranlara yakın).
        const kirmizi = Color(0xFFE30A17);
        c.drawRect(Offset.zero & s, Paint()..color = kirmizi);
        final g = s.height;
        final ay = Offset(g / 2 + g * 0.0, g / 2);
        c.drawCircle(ay, g / 4, Paint()..color = Colors.white);
        c.drawCircle(ay + Offset(g * 0.0625, 0), g * 0.2, Paint()..color = kirmizi);
        final merkez = Offset(ay.dx + g * 0.3335 - g * 0.04, g / 2);
        final r = g / 8;
        final yildiz = Path();
        for (var i = 0; i < 10; i++) {
          final a = -pi + i * pi / 5;
          final yr = i.isEven ? r : r * 0.4;
          final p = merkez + Offset(cos(a), sin(a)) * yr;
          i == 0 ? yildiz.moveTo(p.dx, p.dy) : yildiz.lineTo(p.dx, p.dy);
        }
        c.drawPath(yildiz..close(), Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_BayrakCizici o) => o.kod != kod;
}
