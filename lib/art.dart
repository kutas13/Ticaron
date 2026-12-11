// Kodla çizilen sahneler: açılıştaki gece şehri ve oyuncunun dükkanı.
//
// Dükkan sahnesi gün içinde döner: sabah, öğle, gün batımı ve gece.
// Gece pencereler, sokak lambaları, tabela ve araba farları yanar.
import 'dart:math';

import 'package:flutter/material.dart';

import 'buildings.dart';
import 'data.dart';
import 'draw.dart';
import 'theme.dart';

// --- Gün ışığı ---

class _Isik {
  final Color ust, orta, alt;
  final double gece, sicak;
  const _Isik(this.ust, this.orta, this.alt, this.gece, this.sicak);

  static _Isik lerp(_Isik a, _Isik b, double t) => _Isik(Color.lerp(a.ust, b.ust, t)!, Color.lerp(a.orta, b.orta, t)!,
      Color.lerp(a.alt, b.alt, t)!, a.gece + (b.gece - a.gece) * t, a.sicak + (b.sicak - a.sicak) * t);
}

// saat: 0 = sabah 06:00, 1 = ertesi sabah.
const _kareler = <(double, _Isik)>[
  (0.00, _Isik(Color(0xFF34407E), Color(0xFFD98FA0), Color(0xFFFFCFA0), 0.35, 0.7)),
  (0.10, _Isik(Color(0xFF3A86EE), Color(0xFF8CC6FF), Color(0xFFE3F2FF), 0.0, 0.1)),
  (0.45, _Isik(Color(0xFF2C7BEA), Color(0xFF79BEFF), Color(0xFFE8F5FF), 0.0, 0.0)),
  (0.60, _Isik(Color(0xFF4C6CCB), Color(0xFFF0A97F), Color(0xFFFFD69C), 0.05, 0.7)),
  (0.68, _Isik(Color(0xFF2B2D6B), Color(0xFFDA5F7E), Color(0xFFFFA25A), 0.35, 1.0)),
  (0.76, _Isik(Color(0xFF131943), Color(0xFF392E69), Color(0xFF7A4B7C), 0.75, 0.4)),
  (0.83, _Isik(Color(0xFF060A20), Color(0xFF0F183C), Color(0xFF213060), 1.0, 0.0)),
  (0.95, _Isik(Color(0xFF070B22), Color(0xFF121B42), Color(0xFF26305A), 1.0, 0.0)),
  (1.00, _Isik(Color(0xFF34407E), Color(0xFFD98FA0), Color(0xFFFFCFA0), 0.35, 0.7)),
];

_Isik _isikAl(double saat) {
  final s = saat % 1.0;
  for (var i = 0; i < _kareler.length - 1; i++) {
    final (a, x) = _kareler[i];
    final (b, y) = _kareler[i + 1];
    if (s <= b) return _Isik.lerp(x, y, Curves.easeInOut.transform(((s - a) / (b - a)).clamp(0.0, 1.0)));
  }
  return _kareler.last.$2;
}

// --- Ortak çizim parçaları ---

void _bulut(Canvas c, Offset o, double k, Color renk) {
  final yol = Path()
    ..addOval(Rect.fromCircle(center: o, radius: 13 * k))
    ..addOval(Rect.fromCircle(center: o + Offset(16 * k, -8 * k), radius: 17 * k))
    ..addOval(Rect.fromCircle(center: o + Offset(34 * k, -2 * k), radius: 13 * k))
    ..addRRect(RRect.fromLTRBR(o.dx - 13 * k, o.dy - 2 * k, o.dx + 47 * k, o.dy + 13 * k, Radius.circular(9 * k)));
  final r = yol.getBounds();
  c.drawPath(
      yol,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [renk, Color.lerp(renk, const Color(0xFF8FA6D8), 0.35)!],
        ).createShader(r));
}

/// Uzaktaki binalar. Gece pencereleri yanar.
void _silueti(Canvas c, double genislik, double taban, Color renk, int tohum, double enYuksek, double gece) {
  final r = Random(tohum);
  var x = -10.0;
  final p = Paint()..color = renk;
  final isik = Paint()..color = const Color(0xFFFFD27A).withValues(alpha: 0.85 * gece);
  while (x < genislik) {
    final g = 22 + r.nextDouble() * 30;
    final h = enYuksek * (0.35 + r.nextDouble() * 0.65);
    final tur = r.nextInt(4);
    c.drawRect(Rect.fromLTRB(x, taban - h, x + g, taban), p);
    if (tur == 0) c.drawRect(Rect.fromLTRB(x + g * 0.4, taban - h - 10, x + g * 0.48, taban - h), p); // anten
    if (tur == 1) {
      c.drawPath(Path()..addPolygon([Offset(x, taban - h), Offset(x + g / 2, taban - h - 9), Offset(x + g, taban - h)], true), p);
    }
    for (var wy = taban - h + 6; wy < taban - 6; wy += 8) {
      for (var wx = x + 4; wx < x + g - 4; wx += 6) {
        if (r.nextDouble() < 0.28 && gece > 0.05) c.drawRect(Rect.fromLTWH(wx, wy, 2.4, 3.2), isik);
      }
    }
    x += g + 2;
  }
}

void _agac(Canvas c, Offset dip, double k) {
  c.drawOval(Rect.fromCenter(center: dip + Offset(4 * k, 0), width: 40 * k, height: 8 * k),
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
  c.drawRRect(RRect.fromLTRBR(dip.dx - 3 * k, dip.dy - 24 * k, dip.dx + 3 * k, dip.dy, Radius.circular(2 * k)),
      Paint()..color = const Color(0xFF7A4E35));
  final govde = Path()
    ..addOval(Rect.fromCircle(center: dip + Offset(0, -40 * k), radius: 17 * k))
    ..addOval(Rect.fromCircle(center: dip + Offset(-12 * k, -28 * k), radius: 12 * k))
    ..addOval(Rect.fromCircle(center: dip + Offset(12 * k, -28 * k), radius: 12 * k));
  final r = govde.getBounds();
  c.drawPath(
      govde,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5FD08A), Color(0xFF239A5B), Color(0xFF16733F)],
        ).createShader(r));
  c.drawCircle(dip + Offset(-6 * k, -47 * k), 6 * k, Paint()..color = Colors.white.withValues(alpha: 0.18));
}

void _insan(Canvas c, Offset dip, Color renk, double adim, double k) {
  c.drawOval(Rect.fromCenter(center: dip, width: 18 * k, height: 5 * k), Paint()..color = const Color(0x40000000));
  final bacak = Paint()
    ..color = const Color(0xFF283052)
    ..strokeWidth = 4 * k
    ..strokeCap = StrokeCap.round;
  final a = sin(adim) * 5 * k;
  c.drawLine(dip + Offset(0, -12 * k), dip + Offset(a, -2 * k), bacak);
  c.drawLine(dip + Offset(0, -12 * k), dip + Offset(-a, -2 * k), bacak);
  final beden = RRect.fromLTRBR(dip.dx - 6.5 * k, dip.dy - 27 * k, dip.dx + 6.5 * k, dip.dy - 10 * k, Radius.circular(6 * k));
  c.drawRRect(beden, Paint()..shader = LinearGradient(colors: [acik(renk, 0.15), koyu(renk, 0.2)]).createShader(beden.outerRect));
  c.drawCircle(dip + Offset(0, -33 * k), 6 * k, Paint()..color = const Color(0xFFF7C9A3));
  c.drawArc(Rect.fromCircle(center: dip + Offset(0, -34 * k), radius: 6.3 * k), pi, pi, true, Paint()..color = koyu(renk, 0.6));
}

/// Açılış ve kurulum ekranlarındaki gece şehri.
class SehirPainter extends CustomPainter {
  final double t;
  SehirPainter(this.t);

  @override
  void paint(Canvas c, Size s) {
    final r = Random(7);
    for (var i = 0; i < 70; i++) {
      final parlak = 0.3 + 0.7 * (0.5 + 0.5 * sin(t * 2 * pi * 3 + i));
      c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height * 0.55), r.nextDouble() * 1.3 + 0.3,
          Paint()..color = Colors.white.withValues(alpha: parlak * 0.7));
    }
    // Ay
    final ay = Offset(s.width * 0.82, s.height * 0.1);
    c.drawCircle(
        ay,
        70,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x33FFE7B0), Color(0x00FFE7B0)]).createShader(Rect.fromCircle(center: ay, radius: 70)));
    c.drawCircle(ay, 15, Paint()..color = const Color(0xFFFFF1CF));
    c.drawCircle(ay + const Offset(6.5, -4), 13, Paint()..color = const Color(0xFF0C1229));

    // Ufuk parıltısı
    final ufuk = Rect.fromLTWH(0, s.height * 0.5, s.width, s.height * 0.5);
    c.drawRect(
        ufuk,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0x00FF8A3D), const Color(0xFFFF8A3D).withValues(alpha: 0.16), const Color(0x007B55F5)],
          ).createShader(ufuk));
    _silueti(c, s.width, s.height, const Color(0xFF1C2457), 3, s.height * 0.34, 0.55);
    _silueti(c, s.width, s.height, const Color(0xFF10163A), 11, s.height * 0.24, 1);
    // Alttan kararma
    final alt = Rect.fromLTWH(0, s.height * 0.62, s.width, s.height * 0.38);
    c.drawRect(
        alt,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00070B18), Color(0xFF070B18)])
              .createShader(alt));
  }

  @override
  bool shouldRepaint(SehirPainter o) => o.t != t;
}

/// Oyuncunun dükkanı. Seviye arttıkça bina yükselir.
class DukkanPainter extends CustomPainter {
  final double t; // saniye
  final Meslek meslek;

  /// Tabelada yazan şube adı (ör. "Yıldız Market 2").
  final String tabela;
  final int seviye;
  final bool stokVar;
  final double yogunluk;

  /// Günün saati: 0 sabah, 0.65 gün batımı, 0.85 gece.
  final double saat;

  DukkanPainter({
    required this.t,
    required this.meslek,
    required this.tabela,
    required this.seviye,
    required this.stokVar,
    required this.yogunluk,
    this.saat = 0.3,
  });

  /// Bu saatte gece mi (0..1)? Arayüz de buna göre ikon gösterir.
  static double geceMi(double saat) => _isikAl(saat).gece;

  @override
  void paint(Canvas c, Size s) {
    // Sahne 360x300 birimlik bir alanda çizilir, ekrana oranlanır.
    final k = max(s.width / 360, s.height / 300);
    c.save();
    c.clipRect(Offset.zero & s);
    c.translate((s.width - 360 * k) / 2, s.height - 300 * k);
    c.scale(k);
    _ciz(c);
    c.restore();
    // Kenarlarda hafif kararma
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            radius: 0.95,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.28)],
            stops: const [0.6, 1],
          ).createShader(r));
  }

  void _ciz(Canvas c) {
    final isik = _isikAl(saat);
    final gece = isik.gece;
    const sahne = Rect.fromLTWH(-40, -200, 440, 520);

    // --- Gökyüzü ---
    const gok = Rect.fromLTWH(-40, -200, 440, 445);
    c.drawRect(
        gok,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [isik.ust, isik.orta, isik.alt],
            stops: const [0.35, 0.75, 1],
          ).createShader(gok));

    // Yıldızlar
    if (gece > 0.2) {
      final r = Random(3);
      for (var i = 0; i < 50; i++) {
        final p = Offset(r.nextDouble() * 360, r.nextDouble() * 150);
        final boy = r.nextDouble() * 0.9 + 0.4;
        final parla = 0.5 + 0.5 * sin(t * 2 + i * 1.7);
        c.drawCircle(p, boy, Paint()..color = Colors.white.withValues(alpha: ((gece - 0.2) * parla).clamp(0.0, 1.0)));
      }
    }

    // Güneş ya da ay
    final s = saat % 1.0;
    if (s < 0.74) {
      final p = s / 0.74;
      final m = Offset(20 + p * 320, 175 - sin(p * pi) * 140);
      final renk = Color.lerp(const Color(0xFFFFE58A), const Color(0xFFFF8A4C), isik.sicak)!;
      c.drawCircle(
          m,
          80,
          Paint()
            ..shader = RadialGradient(colors: [renk.withValues(alpha: 0.45), renk.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: m, radius: 80)));
      c.drawCircle(m, 20, Paint()..color = Color.lerp(renk, Colors.white, 0.45)!);
    } else {
      final p = (s - 0.74) / 0.26;
      final m = Offset(40 + p * 280, 130 - sin(p * pi) * 85);
      final a = gece.clamp(0.0, 1.0);
      c.drawCircle(
          m,
          46,
          Paint()
            ..shader = RadialGradient(colors: [const Color(0xFFDCE6FF).withValues(alpha: 0.25 * a), const Color(0x00DCE6FF)])
                .createShader(Rect.fromCircle(center: m, radius: 46)));
      c.drawCircle(m, 12, Paint()..color = const Color(0xFFF2F5FF).withValues(alpha: a));
      c.drawCircle(m + const Offset(5, -3), 10.5, Paint()..color = isik.ust.withValues(alpha: a));
    }

    // Bulutlar
    final bulutRengi = Color.lerp(
        Color.lerp(Colors.white, const Color(0xFFFFC4A6), isik.sicak * 0.7)!, Color.lerp(isik.orta, isik.ust, 0.3)!, gece * 0.75)!;
    _bulut(c, Offset((t * 6) % 480 - 70, 48), 1, bulutRengi.withValues(alpha: 0.95));
    _bulut(c, Offset((t * 3.5 + 240) % 480 - 70, 92), 0.7, bulutRengi.withValues(alpha: 0.85));
    _bulut(c, Offset((t * 2.5 + 120) % 480 - 70, 20), 0.55, bulutRengi.withValues(alpha: 0.7));

    // Kuşlar (gündüz)
    if (gece < 0.5) {
      for (var i = 0; i < 3; i++) {
        final x = (t * 20 + i * 17) % 520 - 60;
        final y = 74 + i * 9 + sin(t * 3 + i) * 3;
        final kanat = 3 + sin(t * 12 + i) * 2;
        c.drawPath(
            Path()
              ..moveTo(x - 6, y - kanat)
              ..quadraticBezierTo(x - 3, y - kanat - 1, x, y)
              ..quadraticBezierTo(x + 3, y - kanat - 1, x + 6, y - kanat),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFF34507A).withValues(alpha: (1 - gece * 2).clamp(0.0, 1.0)));
      }
    }

    // Uzak manzara: hava perspektifiyle soluklaşır.
    final uzak = Color.lerp(isik.alt, isik.ust, 0.38)!;
    final yakin = Color.lerp(uzak, const Color(0xFF1A2550), 0.22 + gece * 0.35)!;
    if (meslek.yapi == Yapi.ciftlik) {
      _tepeler(c, uzak, yakin);
    } else {
      _silueti(c, 380, 238, uzak, 21, 110, gece);
      _silueti(c, 380, 238, yakin, 4, 66, gece);
    }

    // --- Ön plan: ışığa göre renklenen katman ---
    final ton = Color.lerp(
        Color.lerp(Colors.white, const Color(0xFFFFD2B0), isik.sicak * 0.45)!, const Color(0xFF3A4890), gece * 0.78)!;
    c.saveLayer(sahne, Paint()..colorFilter = ColorFilter.mode(ton, BlendMode.modulate));
    _zemin(c);
    if (meslek.yapi != Yapi.ciftlik && meslek.yapi != Yapi.otel) {
      _agac(c, const Offset(22, 246), 1.1);
      _agac(c, const Offset(342, 246), 0.95);
    }
    _lambaDirek(c, 8);
    _lambaDirek(c, 352);
    final bina = BinaCizici(c, t: t, meslek: meslek, ad: tabela, seviye: seviye, stokVar: stokVar, gece: gece)..ciz();

    final ax = (t * 50) % 580 - 110;
    _araba(c, Offset(ax, 293), const Color(0xFFEF4B5F));

    // Müşteriler: kaldırımdan gelip kapıya yürür.
    if (stokVar) {
      final adet = (1 + yogunluk * 1.5).round().clamp(1, 3);
      const renkler = [Color(0xFF3B82F6), Color(0xFFF97316), Color(0xFF8B5CF6), Color(0xFF10B981), Color(0xFFEC4899), Color(0xFFEAB308)];
      for (var i = 0; i < adet; i++) {
        final f = (t * 0.07 + i / adet) % 1.0;
        final soldan = i.isEven;
        final x = soldan ? -20 + f * 200 : 380 - f * 200;
        _insan(c, Offset(x, 262 + (i % 3) * 3.0), renkler[i % renkler.length], t * 5 + i, 1);
      }
    }
    c.restore();

    // --- Işıklar (gece parlar) ---
    if (gece > 0.02) {
      const sicakIsik = Color(0xFFFFCF7A);
      for (final r in bina.isiklar) {
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = sicakIsik.withValues(alpha: 0.82 * gece));
        c.drawRRect(
            RRect.fromRectAndRadius(r.inflate(4), const Radius.circular(6)),
            Paint()
              ..blendMode = BlendMode.plus
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
              ..color = const Color(0xFFFFA940).withValues(alpha: 0.35 * gece));
      }
      final tb = bina.tabelaAlani;
      if (tb != null) {
        c.drawRRect(
            RRect.fromRectAndRadius(tb.inflate(6), const Radius.circular(14)),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = acik(meslek.sektor.renk, 0.3).withValues(alpha: 0.45 * gece)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
        bina.tabelaYaz(gece);
      }
      for (final x in [8.0, 352.0]) {
        _lambaIsigi(c, x, gece);
      }
      // Araba farları
      c.drawPath(
          Path()..addPolygon([Offset(ax + 60, 285), Offset(ax + 140, 276), Offset(ax + 140, 300), Offset(ax + 60, 289)], true),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFFF1C2).withValues(alpha: 0.28 * gece)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      c.drawCircle(Offset(ax + 59, 287), 2.6, Paint()..color = const Color(0xFFFFF6D8).withValues(alpha: gece));
      c.drawCircle(Offset(ax + 1, 287), 2.2, Paint()..color = const Color(0xFFFF3B4E).withValues(alpha: gece));
    }
  }

  void _zemin(Canvas c) {
    // Çimen şeridi
    const cim = Rect.fromLTWH(-40, 230, 440, 16);
    c.drawRect(
        cim,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF79D47A), Color(0xFF4DB062)])
              .createShader(cim));
    // Kaldırım
    const kal = Rect.fromLTWH(-40, 244, 440, 28);
    c.drawRect(
        kal,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE6E1D8), Color(0xFFCFC8BC)])
              .createShader(kal));
    final derz = Paint()
      ..color = const Color(0xFFB9B1A4)
      ..strokeWidth = 0.8;
    for (var x = -40.0; x < 400; x += 22) {
      c.drawLine(Offset(x, 244), Offset(x - 8, 272), derz);
    }
    c.drawLine(const Offset(-40, 258), const Offset(400, 258), derz);
    // Bordür
    c.drawRect(const Rect.fromLTWH(-40, 270, 440, 4), Paint()..color = const Color(0xFF9C9589));
    // Yol
    const yol = Rect.fromLTWH(-40, 274, 440, 40);
    c.drawRect(
        yol,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4B5270), Color(0xFF363C55)])
              .createShader(yol));
    for (var x = -40.0; x < 400; x += 40) {
      c.drawRRect(RRect.fromLTRBR(x, 289, x + 20, 292, const Radius.circular(2)), Paint()..color = const Color(0xFFF4E3A1));
    }
  }

  void _tepeler(Canvas c, Color uzak, Color yakin) {
    c.drawOval(const Rect.fromLTWH(-140, 170, 340, 150), Paint()..color = Color.lerp(uzak, const Color(0xFF7CC27A), 0.55)!);
    c.drawOval(const Rect.fromLTWH(150, 182, 360, 130), Paint()..color = Color.lerp(yakin, const Color(0xFF5FB56A), 0.6)!);
  }

  void _lambaDirek(Canvas c, double x) {
    c.drawRect(Rect.fromLTWH(x - 1.6, 194, 3.2, 54), Paint()..color = const Color(0xFF2F3550));
    c.drawRRect(RRect.fromLTRBR(x - 9, 186, x + 9, 193, const Radius.circular(3)), Paint()..color = const Color(0xFF2F3550));
    c.drawRRect(RRect.fromLTRBR(x - 7, 192, x + 7, 195, const Radius.circular(1.5)), Paint()..color = const Color(0xFFFFF1C8));
  }

  void _lambaIsigi(Canvas c, double x, double gece) {
    // Işık konisi ve kaldırımdaki halka
    c.drawPath(
        Path()..addPolygon([Offset(x - 7, 195), Offset(x + 7, 195), Offset(x + 34, 262), Offset(x - 34, 262)], true),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFFFFE3A0).withValues(alpha: 0.35 * gece), const Color(0x00FFE3A0)],
          ).createShader(Rect.fromLTRB(x - 34, 195, x + 34, 262)));
    c.drawOval(
        Rect.fromCenter(center: Offset(x, 258), width: 80, height: 18),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFFFD98A).withValues(alpha: 0.22 * gece)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawCircle(
        Offset(x, 193),
        9,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFFFE6A8).withValues(alpha: 0.7 * gece)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
  }

  void _araba(Canvas c, Offset o, Color renk) {
    c.drawOval(
        Rect.fromLTRB(o.dx - 2, o.dy + 2, o.dx + 62, o.dy + 10),
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    final ust = Path()
      ..moveTo(o.dx + 12, o.dy - 9)
      ..quadraticBezierTo(o.dx + 18, o.dy - 22, o.dx + 28, o.dy - 22)
      ..lineTo(o.dx + 38, o.dy - 22)
      ..quadraticBezierTo(o.dx + 46, o.dy - 21, o.dx + 50, o.dy - 9)
      ..close();
    c.drawPath(ust, Paint()..color = koyu(renk, 0.1));
    final cam = Rect.fromLTRB(o.dx + 17, o.dy - 19, o.dx + 46, o.dy - 10);
    c.drawPath(
        Path()
          ..moveTo(o.dx + 17, o.dy - 10)
          ..quadraticBezierTo(o.dx + 21, o.dy - 19, o.dx + 29, o.dy - 19)
          ..lineTo(o.dx + 37, o.dy - 19)
          ..quadraticBezierTo(o.dx + 43, o.dy - 18, o.dx + 46, o.dy - 10)
          ..close(),
        Paint()..shader = const LinearGradient(colors: [Color(0xFFD9F0FF), Color(0xFF7FB6E6)]).createShader(cam));
    c.drawRect(Rect.fromLTRB(o.dx + 31, o.dy - 19, o.dx + 33, o.dy - 10), Paint()..color = koyu(renk, 0.1));
    final govde = RRect.fromLTRBR(o.dx, o.dy - 11, o.dx + 62, o.dy + 3, const Radius.circular(6));
    c.drawRRect(
        govde,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [acik(renk, 0.2), renk, koyu(renk, 0.25)],
          ).createShader(govde.outerRect));
    c.drawLine(
        Offset(o.dx + 6, o.dy - 8),
        Offset(o.dx + 56, o.dy - 8),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1);
    c.drawRRect(RRect.fromLTRBR(o.dx + 56, o.dy - 7, o.dx + 62, o.dy - 3, const Radius.circular(1.5)), Paint()..color = const Color(0xFFFFF1C8));
    for (final dx in [14.0, 48.0]) {
      c.drawCircle(o + Offset(dx, 4), 6.2, Paint()..color = const Color(0xFF151827));
      c.drawCircle(o + Offset(dx, 4), 2.8, Paint()..color = const Color(0xFFB8BFD3));
    }
  }

  @override
  bool shouldRepaint(DukkanPainter o) => true;
}

/// Başarıda ekranın üstünden süzülen ince kâğıt parçaları.
class KonfetiPainter extends CustomPainter {
  final double v; // 0..1
  KonfetiPainter(this.v);

  static const _renkler = [altin, yesil, ana, mor, Colors.white];

  @override
  void paint(Canvas c, Size s) {
    final r = Random(5);
    final saydam = (1 - v).clamp(0.0, 1.0);
    for (var i = 0; i < 80; i++) {
      final x = r.nextDouble() * s.width + sin(v * 6 + i) * 18;
      final y = -20 + (r.nextDouble() * 0.4 + v * (0.8 + r.nextDouble() * 0.6)) * s.height;
      c.save();
      c.translate(x, y);
      c.rotate(v * 8 * (r.nextDouble() - 0.5) + i);
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -1.5, 8, 3), const Radius.circular(1)),
          Paint()..color = _renkler[i % _renkler.length].withValues(alpha: saydam * 0.9));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(KonfetiPainter o) => o.v != v;
}
