// Gelir-gider ve şirket değeri grafikleri.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'data.dart';
import 'draw.dart';
import 'game.dart';
import 'theme.dart';

void _kesikCizgi(Canvas c, Offset a, Offset b, Paint p) {
  const parca = 4.0, bosluk = 4.0;
  final d = (b - a).distance;
  final yon = (b - a) / d;
  for (var x = 0.0; x < d; x += parca + bosluk) {
    c.drawLine(a + yon * x, a + yon * min(x + parca, d), p);
  }
}

/// Grafik ilk açıldığında soldan sağa büyür.
class _Buyuyen extends StatelessWidget {
  final Widget Function(double v) builder;
  const _Buyuyen(this.builder);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => builder(v),
      );
}

/// Ay ay gelir ve gider çubukları.
class GelirGiderGrafigi extends StatelessWidget {
  final List<AyHesabi> hesaplar;
  const GelirGiderGrafigi(this.hesaplar, {super.key});

  @override
  Widget build(BuildContext context) {
    final son = hesaplar.length > 6 ? hesaplar.sublist(hesaplar.length - 6) : hesaplar;
    return Semantics(
      label: 'Gelir gider grafiği. Bu dönem gelir ${tl(son.last.gelir)}, gider ${tl(son.last.gider)}.',
      child: _Buyuyen((v) => SizedBox(height: 170, width: double.infinity, child: CustomPaint(painter: _CubukPainter(son, v)))),
    );
  }
}

class _CubukPainter extends CustomPainter {
  final List<AyHesabi> aylar;
  final double v;
  _CubukPainter(this.aylar, this.v);

  @override
  void paint(Canvas c, Size s) {
    const alt = 22.0, ust = 26.0, sol = 38.0;
    final h = s.height - alt - ust;
    final w = s.width - sol;
    final enBuyuk = max(1.0, aylar.fold(0.0, (m, a) => max(m, max(a.gelir, a.gider)))) * 1.1;
    final kilavuz = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = ust + h * i / 3;
      _kesikCizgi(c, Offset(sol, y), Offset(s.width, y), kilavuz);
      yazi(c, tl(enBuyuk * (3 - i) / 3), Offset(sol / 2 - 2, y), 9, renk: soluk, kalinlik: FontWeight.w600, enFazla: sol);
    }

    // Her zaman 6 aylık yer ayrılır; veri soldan dolar.
    final g = w / 6;
    for (var i = 0; i < aylar.length; i++) {
      final a = aylar[i];
      final buAy = i == aylar.length - 1;
      final x = sol + i * g + g / 2;
      final bw = min(16.0, g * 0.28);
      void cubuk(double sol, double deger, List<Color> renk) {
        final y = max(2.0, h * deger / enBuyuk * v);
        final r = Rect.fromLTRB(sol, ust + h - y, sol + bw, ust + h);
        final rr = RRect.fromRectAndCorners(r, topLeft: const Radius.circular(6), topRight: const Radius.circular(6));
        if (buAy) {
          c.drawRRect(
              rr,
              Paint()
                ..color = renk[0].withValues(alpha: 0.45)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
        }
        c.drawRRect(
            rr,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [renk[0].withValues(alpha: buAy ? 1 : 0.55), renk[1].withValues(alpha: buAy ? 0.85 : 0.35)],
              ).createShader(r));
      }

      cubuk(x - bw - 2, a.gelir, const [Color(0xFF5CF2BE), Color(0xFF16A877)]);
      cubuk(x + 2, a.gider, const [Color(0xFFFF8D9C), Color(0xFFD9364F)]);
      if (buAy && v > 0.9) {
        final net = a.gelir - a.gider;
        final yazi1 = '${net >= 0 ? '+' : '-'}${tl(net.abs())}';
        final tepe = ust + h - h * max(a.gelir, a.gider) / enBuyuk - 14;
        final tp = TextPainter(
          text: TextSpan(
              text: yazi1,
              style: TextStyle(
                  fontFamily: yaziTipi, fontSize: 10.5, fontWeight: FontWeight.w800, color: net >= 0 ? yesil : kirmizi)),
          textDirection: TextDirection.ltr,
        )..layout();
        final kutu = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, max(10, tepe)), width: tp.width + 12, height: tp.height + 6), const Radius.circular(6));
        c.drawRRect(kutu, Paint()..color = const Color(0xFF0B1028));
        c.drawRRect(
            kutu,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = (net >= 0 ? yesil : kirmizi).withValues(alpha: 0.5));
        tp.paint(c, kutu.center - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      }
      yazi(c, buAy ? 'Şimdi' : '${a.ay}. dönem', Offset(x, s.height - 8), 10,
          renk: buAy ? Colors.white : soluk, kalinlik: buAy ? FontWeight.w800 : FontWeight.w600);
    }
  }

  @override
  bool shouldRepaint(_CubukPainter o) => true;
}

/// Şirket değerinin zaman içindeki yumuşak eğrisi.
class DegerGrafigi extends StatelessWidget {
  final List<double> degerler;

  /// Eksen yazılarının biçimi; borsa puanı gibi para olmayan veriler için.
  final String Function(double) bicim;
  const DegerGrafigi(this.degerler, {super.key, this.bicim = tl});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Değer grafiği. Güncel: ${bicim(degerler.last)}.',
        child: _Buyuyen((v) => SizedBox(height: 170, width: double.infinity, child: CustomPaint(painter: _CizgiPainter(List.of(degerler), v, bicim)))),
      );
}

class _CizgiPainter extends CustomPainter {
  final List<double> d;
  final double v;
  final String Function(double) bicim;
  _CizgiPainter(this.d, this.v, this.bicim);

  @override
  void paint(Canvas c, Size s) {
    final veri = d.length == 1 ? [d.first, d.first] : d;
    final enAz = veri.reduce(min), enCok = veri.reduce(max);
    final aralik = max(enCok - enAz, enCok * 0.05 + 1);
    const ust = 20.0, alt = 20.0, sag = 8.0;
    final h = s.height - ust - alt;
    final w = s.width - sag;
    Offset nokta(int i) => Offset(i / (veri.length - 1) * (w - 6) + 3, ust + h - (veri[i] - enAz) / aralik * h * 0.9 - h * 0.05);

    final kilavuz = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      _kesikCizgi(c, Offset(0, ust + h * i / 3), Offset(s.width, ust + h * i / 3), kilavuz);
    }

    // Catmull-Rom ile yumuşak eğri
    final p = [for (var i = 0; i < veri.length; i++) nokta(i)];
    final yol = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < p.length - 1; i++) {
      final p0 = p[max(0, i - 1)], p1 = p[i], p2 = p[i + 1], p3 = p[min(p.length - 1, i + 2)];
      yol.cubicTo(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6, p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6,
          p2.dx, p2.dy);
    }
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, s.width * v + 8, s.height));
    final dolgu = Path.from(yol)
      ..lineTo(p.last.dx, s.height - alt)
      ..lineTo(p.first.dx, s.height - alt)
      ..close();
    c.drawPath(
        dolgu,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, ust), Offset(0, s.height - alt),
              [altin.withValues(alpha: 0.38), altin.withValues(alpha: 0.0)]));
    c.drawPath(
        yol,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = altin.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawPath(
        yol,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = ui.Gradient.linear(Offset.zero, Offset(s.width, 0), [const Color(0xFFFFE39A), turuncu]));
    c.restore();

    if (v > 0.95) {
      final son = p.last;
      c.drawCircle(son, 11, Paint()..color = altin.withValues(alpha: 0.2));
      c.drawCircle(son, 5.5, Paint()..color = Colors.white);
      c.drawCircle(son, 3.2, Paint()..color = turuncu);
    }
    yazi(c, 'En yüksek ${bicim(enCok)}', Offset(s.width - 54, 8), 9.5, renk: soluk, kalinlik: FontWeight.w600);
    yazi(c, 'En düşük ${bicim(enAz)}', Offset(52, s.height - 7), 9.5, renk: soluk, kalinlik: FontWeight.w600);
  }

  @override
  bool shouldRepaint(_CizgiPainter o) => true;
}


/// Küçük çizgi grafik (kıvılcım): son değer ilk değerden yüksekse yeşil.
class MiniGrafik extends StatelessWidget {
  final List<double> degerler;
  final double genislik, yukseklik;
  final Color? renk;
  const MiniGrafik(this.degerler, {super.key, this.genislik = 64, this.yukseklik = 26, this.renk});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: genislik,
        height: yukseklik,
        child: CustomPaint(painter: _MiniPainter(degerler, renk ?? (degerler.isEmpty || degerler.last >= degerler.first ? yesil : kirmizi))),
      );
}

class _MiniPainter extends CustomPainter {
  final List<double> d;
  final Color renk;
  _MiniPainter(this.d, this.renk);

  @override
  void paint(Canvas c, Size s) {
    if (d.length < 2) return;
    final enAz = d.reduce(min), enCok = d.reduce(max);
    final aralik = max(1e-9, enCok - enAz);
    Offset n(int i) => Offset(s.width * i / (d.length - 1), s.height - 2 - (d[i] - enAz) / aralik * (s.height - 4));
    final yol = Path()..moveTo(n(0).dx, n(0).dy);
    for (var i = 1; i < d.length; i++) {
      yol.lineTo(n(i).dx, n(i).dy);
    }
    final alan = Path.from(yol)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
        alan,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [renk.withValues(alpha: 0.28), renk.withValues(alpha: 0)])
              .createShader(Offset.zero & s));
    c.drawPath(
        yol,
        Paint()
          ..color = renk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_MiniPainter o) => true;
}
