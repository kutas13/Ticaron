// Fabrika çizimleri: her tür kendi silüetiyle (tarla, ahır, değirmen, rafineri...). Sahne 360x210 birim, zemin y = 178.
// Seviye binayı büyütür, makine hatları baca/silo/bant sayısını, otomasyon robot kollarını artırır.
// Çalışırken duman tüter, bant akar, robot kolu döner.
import 'dart:math';

import 'package:flutter/material.dart';

import 'draw.dart';
import 'factory.dart';
import 'theme.dart';

const _zemin = 178.0;

class FabrikaPainter extends CustomPainter {
  final FabrikaTuru turu;
  final int seviye, hat, otomasyon;
  final bool calisiyor;

  /// Saniye cinsinden sahne zamanı.
  final double zaman;

  /// Gökyüzü ve zemin çizilsin mi (küçük simgede yalnızca bina).
  final bool sahne;
  FabrikaPainter(this.turu, {this.seviye = 1, this.hat = 1, this.otomasyon = 0, this.calisiyor = true, this.zaman = 0, this.sahne = true});

  late Canvas c;
  double get t => calisiyor ? zaman : 0;
  Color get renk => turu.renk;
  int get buyume => min(seviye - 1, 4);

  @override
  void paint(Canvas canvas, Size s) {
    c = canvas;
    final k = min(s.width / 360, s.height / 210);
    c.save();
    c.translate((s.width - 360 * k) / 2, (s.height - 210 * k) / 2);
    c.scale(k);
    if (sahne) _arkaPlan();
    switch (turu.cizim) {
      case FabrikaCizim.tarla:
        _tarla();
      case FabrikaCizim.ahir:
        _ahir();
      case FabrikaCizim.degirmen:
        _degirmen();
      case FabrikaCizim.firin:
        _firin();
      case FabrikaCizim.rafineri:
        _rafineri();
      case FabrikaCizim.mandira:
        _mandira();
      case FabrikaCizim.sise:
        _sise();
      case FabrikaCizim.dokuma:
        _dokuma();
      case FabrikaCizim.atolye:
        _atolye();
      case FabrikaCizim.silo:
        _siloTesisi();
      case FabrikaCizim.elektronik:
        _elektronik();
      case FabrikaCizim.montaj:
        _montaj();
    }
    if (!calisiyor && sahne) _durduLevhasi();
    c.restore();
  }

  @override
  bool shouldRepaint(FabrikaPainter o) =>
      o.zaman != zaman || o.calisiyor != calisiyor || o.seviye != seviye || o.hat != hat || o.otomasyon != otomasyon || o.turu != turu;

  // --- Ortak parçalar ---

  void _kutu(double l, double u, double r, double a, Color rengi, [double yuvarlak = 0]) =>
      c.drawRRect(RRect.fromLTRBR(l, u, r, a, Radius.circular(yuvarlak)), Paint()..color = rengi);

  void _cokgen(List<Offset> n, Color rengi) => c.drawPath(Path()..addPolygon(n, true), Paint()..color = rengi);
  void _daire(double x, double y, double r, Color rengi) => c.drawCircle(Offset(x, y), r, Paint()..color = rengi);

  void _arkaPlan() {
    final gok = Rect.fromLTWH(0, 0, 360, _zemin);
    c.drawRect(
        gok,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B2A5C), Color(0xFF34407A), Color(0xFF5B5F95)],
          ).createShader(gok));
    // Uzak tepeler
    final tepe = Path()..moveTo(0, 150);
    for (var x = 0.0; x <= 360; x += 30) {
      tepe.lineTo(x, 142 - 10 * sin(x / 47) - 6 * cos(x / 23));
    }
    tepe
      ..lineTo(360, _zemin)
      ..lineTo(0, _zemin)
      ..close();
    c.drawPath(tepe, Paint()..color = const Color(0xFF2A3566));
    c.drawRect(const Rect.fromLTWH(0, _zemin, 360, 32), Paint()..color = const Color(0xFF1E2A4A));
    c.drawRect(const Rect.fromLTWH(0, _zemin, 360, 3), Paint()..color = const Color(0xFF3B4A78));
  }

  void _golge(double l, double r) => c.drawOval(
      Rect.fromLTRB(l - 10, _zemin - 6, r + 26, _zemin + 10),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

  /// Gövde: ışık soldan gelir, sağ kenar koyu.
  void _govde(double l, double u, double r, Color duvar) {
    _golge(l, r);
    final rect = Rect.fromLTRB(l, u, r, _zemin);
    c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(colors: [acik(duvar, 0.08), duvar, koyu(duvar, 0.18)], stops: const [0, 0.6, 1]).createShader(rect));
    _kutu(l, _zemin - 6, r, _zemin, koyu(duvar, 0.35));
  }

  void _pencereler(double l, double r, double u, double a, {int sutun = 4, Color cerceve = Colors.white}) {
    final sira = max(1, ((a - u) / 26).floor());
    final g = (r - l) / sutun;
    for (var k = 0; k < sira; k++) {
      for (var i = 0; i < sutun; i++) {
        final x = l + i * g + g * 0.2, y = u + k * 26 + 4;
        final isik = calisiyor && (i + k * 3 + (t * 0.5).floor()) % 5 != 0;
        _kutu(x, y, x + g * 0.6, y + 15, isik ? const Color(0xFFFFE29A) : const Color(0xFF7FA6D6), 2);
        _kutu(x + g * 0.3 - 0.6, y, x + g * 0.3 + 0.6, y + 15, cerceve.withValues(alpha: 0.6));
      }
    }
  }

  void _duman(double x, double y, {Color renk = Colors.white, double boyut = 1}) {
    if (!calisiyor) return;
    for (var i = 0; i < 4; i++) {
      final f = (t * 0.35 + i / 4) % 1.0;
      _daire(x + sin(f * 6 + x) * 5 + f * 16, y - f * 46, (4 + f * 9) * boyut, renk.withValues(alpha: 0.7 * (1 - f)));
    }
  }

  void _baca(double x, double tepe, {double yukseklik = 40}) {
    final r = Rect.fromLTRB(x - 7, tepe - yukseklik, x + 7, tepe);
    c.drawRect(r, Paint()..shader = const LinearGradient(colors: [Color(0xFFB86A50), Color(0xFF7A3A28)]).createShader(r));
    for (var y = tepe - yukseklik + 8; y < tepe; y += 10) {
      _kutu(x - 7, y, x + 7, y + 1.5, const Color(0x33FFFFFF));
    }
    _kutu(x - 9, tepe - yukseklik - 4, x + 9, tepe - yukseklik + 2, const Color(0xFF5A2A1C), 1.5);
    _duman(x, tepe - yukseklik - 8);
  }

  void _silo(double x, double u, double g, Color renk) {
    final r = Rect.fromLTRB(x, u, x + g, _zemin);
    c.drawRect(r, Paint()..shader = LinearGradient(colors: [acik(renk, 0.25), renk, koyu(renk, 0.3)], stops: const [0, 0.45, 1]).createShader(r));
    c.drawArc(Rect.fromLTRB(x, u - g * 0.35, x + g, u + g * 0.35), pi, pi, true, Paint()..color = koyu(renk, 0.1));
    for (var y = u + 14; y < _zemin - 4; y += 16) {
      _kutu(x, y, x + g, y + 1.2, Colors.black.withValues(alpha: 0.12));
    }
  }

  void _tank(double cx, double u, double g, double h, Color renk) {
    final r = Rect.fromLTWH(cx - g / 2, u, g, h);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(g * 0.3)),
        Paint()..shader = LinearGradient(colors: [acik(renk, 0.35), renk, koyu(renk, 0.35)], stops: const [0, 0.4, 1]).createShader(r));
    _kutu(cx - g / 2 - 2, u + h * 0.3, cx + g / 2 + 2, u + h * 0.3 + 2, koyu(renk, 0.4));
    _kutu(cx - g / 2 - 2, u + h * 0.7, cx + g / 2 + 2, u + h * 0.7 + 2, koyu(renk, 0.4));
  }

  /// Taşıma bandı; [yuk] her birimi çizer (x, y).
  void _bant(double l, double r, double y, void Function(double x, double y) yuk, {double aralik = 30}) {
    _kutu(l, y, r, y + 6, const Color(0xFF2B2F3A), 3);
    for (var x = l + 4; x < r; x += 10) {
      _daire(x, y + 3, 2.2, const Color(0xFF8B93A7));
    }
    for (final x in [l + 6, r - 6]) {
      _kutu(x - 1.5, y + 6, x + 1.5, _zemin, const Color(0xFF3B4257));
    }
    final kayma = (t * 18) % aralik;
    c.save();
    c.clipRect(Rect.fromLTRB(l, y - 40, r, y));
    for (var x = l - aralik + kayma; x < r; x += aralik) {
      yuk(x, y);
    }
    c.restore();
  }

  void _kolli(double x, double y) {
    _kutu(x, y - 11, x + 13, y, const Color(0xFFC68B4E), 1.5);
    _kutu(x, y - 7, x + 13, y - 5.5, const Color(0xFF8E5D2D));
  }

  /// Otomasyon kolu: taban, iki eklem, kıskaç.
  void _robot(double x, double faz) {
    final a = calisiyor ? sin(t * 2 + faz) * 0.6 : 0.2;
    final p = Paint()
      ..color = altin
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    _kutu(x - 7, _zemin - 8, x + 7, _zemin, const Color(0xFF4A4F63), 2);
    final o1 = Offset(x, _zemin - 8);
    final o2 = o1 + Offset(sin(a) * 22, -cos(a) * 22);
    final o3 = o2 + Offset(cos(a) * 18, sin(a) * 6 + 4);
    c.drawLine(o1, o2, p);
    c.drawLine(o2, o3, p..color = const Color(0xFFFFD98A));
    _daire(o2.dx, o2.dy, 3.2, const Color(0xFF2B2F3A));
    _kutu(o3.dx - 3, o3.dy, o3.dx + 3, o3.dy + 5, const Color(0xFF2B2F3A));
  }

  void _robotlar(double l, double r) {
    for (var i = 0; i < otomasyon; i++) {
      _robot(l + (r - l) * (i + 1) / (otomasyon + 1), i * 1.7);
    }
  }

  void _tabela(double x, double y, double g, Color zemin) {
    _kutu(x - g / 2, y, x + g / 2, y + 12, zemin, 3);
    _kutu(x - g / 2 + 4, y + 5, x + g / 2 - 4, y + 7, Colors.white.withValues(alpha: 0.75), 1);
  }

  void _testereCati(double l, double r, double u, int dis, Color renk) {
    final g = (r - l) / dis;
    for (var i = 0; i < dis; i++) {
      final x = l + i * g;
      _cokgen([Offset(x, u), Offset(x + g, u), Offset(x + g, u - 22)], koyu(renk, 0.1));
      _cokgen([Offset(x + g - 5, u - 4), Offset(x + g - 2, u - 4), Offset(x + g - 2, u - 18), Offset(x + g - 5, u - 16)], const Color(0xFFBDE7FF));
    }
  }

  void _durduLevhasi() {
    c.drawRect(const Rect.fromLTWH(0, 0, 360, 210), Paint()..color = const Color(0x55000000));
    _kutu(130, 18, 230, 40, kirmizi.withValues(alpha: 0.9), 8);
    yazi(c, 'DURDU', const Offset(180, 29), 13);
  }

  // --- Türler ---

  void _tarla() {
    // Ekin sıraları: yazın altın, ilkbaharda yeşil tonları.
    final ekin = Color.lerp(const Color(0xFF7BAA2E), const Color(0xFFE0B84A), (sin(zaman * 0.05) + 1) / 2 * 0.5)!;
    for (var i = 0; i < 6; i++) {
      final y = 150.0 + i * 5;
      final egim = (i - 2.5) * 4;
      _cokgen([Offset(10 + egim, y), Offset(230 + egim * 2, y), Offset(232 + egim * 2, y + 3.5), Offset(8 + egim, y + 3.5)], i.isEven ? ekin : koyu(ekin, 0.2));
    }
    // Ambar ve silolar
    final tepe = 118.0 - buyume * 6;
    _govde(240, tepe, 330, const Color(0xFFB4463A));
    _cokgen([Offset(234, tepe), Offset(285, tepe - 30), Offset(336, tepe)], const Color(0xFF5B2B22));
    _kutu(270, 145, 300, _zemin - 6, const Color(0xFF6E2F25), 2);
    c.drawLine(const Offset(270, 145), const Offset(300, _zemin - 6), Paint()..color = Colors.white70..strokeWidth = 2);
    c.drawLine(const Offset(300, 145), const Offset(270, _zemin - 6), Paint()..color = Colors.white70..strokeWidth = 2);
    for (var i = 0; i < min(hat, 4); i++) {
      _silo(212.0 - i * 26, 96 - buyume * 5, 22, const Color(0xFFC9CED8));
    }
    // Traktör sıralarda gidip gelir.
    final x = 30 + ((sin(t * 0.4) + 1) / 2) * 150;
    _kutu(x, 140, x + 30, 152, const Color(0xFF2E9E4F), 3);
    _kutu(x + 16, 128, x + 30, 141, const Color(0xFF237A3C), 2);
    _kutu(x + 19, 131, x + 28, 138, const Color(0xFFBDE7FF), 1);
    _daire(x + 6, 154, 7, const Color(0xFF1F2433));
    _daire(x + 25, 156, 5, const Color(0xFF1F2433));
    _daire(x + 6, 154, 3, const Color(0xFFE0B84A));
    if (calisiyor) _duman(x + 4, 136, renk: const Color(0xFFD8C9A8), boyut: 0.5);
  }

  void _ahir() {
    final tepe = 112.0 - buyume * 7;
    _govde(70, tepe, 270, const Color(0xFFB4463A));
    // Kırma (gambrel) çatı
    _cokgen([Offset(62, tepe), Offset(92, tepe - 28), Offset(170, tepe - 44), Offset(248, tepe - 28), Offset(278, tepe)], const Color(0xFF4A2A22));
    for (final x in [100.0, 150.0, 200.0]) {
      _kutu(x, tepe + 14, x + 26, tepe + 34, const Color(0xFFF5F0E6), 2);
      _kutu(x + 3, tepe + 17, x + 23, tepe + 31, const Color(0xFF6E2F25), 1);
    }
    _kutu(152, 140, 188, _zemin - 6, const Color(0xFF6E2F25), 2);
    for (var i = 0; i < min(hat, 3); i++) {
      _silo(280.0 + i * 24, 84 - buyume * 5, 20, const Color(0xFFC9CED8));
    }
    // Çit ve inekler
    for (var x = 8.0; x < 66; x += 12) {
      _kutu(x, 156, x + 3, _zemin, const Color(0xFFDCC7A1));
    }
    _kutu(6, 160, 66, 163, const Color(0xFFDCC7A1));
    for (var i = 0; i < 2; i++) {
      final x = 18.0 + i * 26, y = 166 + sin(t * 1.5 + i) * 1.2;
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 22, height: 12), Paint()..color = Colors.white);
      _daire(x - 3, y - 1, 3, const Color(0xFF1F2433));
      _daire(x + 11, y - 4, 4.5, Colors.white);
      _kutu(x - 8, y + 5, x - 6, y + 10, const Color(0xFF1F2433));
      _kutu(x + 5, y + 5, x + 7, y + 10, const Color(0xFF1F2433));
    }
    _robotlar(90, 250);
  }

  void _degirmen() {
    final tepe = 70.0 - buyume * 8;
    _govde(60, tepe, 160, const Color(0xFFE8DCC0));
    _cokgen([Offset(56, tepe), Offset(110, tepe - 22), Offset(164, tepe)], const Color(0xFF7A5C3A));
    _pencereler(68, 152, tepe + 10, 150, sutun: 3);
    _kutu(98, 150, 122, _zemin - 6, const Color(0xFF7A5C3A), 2);
    for (var i = 0; i <= min(hat, 4); i++) {
      _silo(172.0 + i * 34, 82 - buyume * 6, 30, const Color(0xFFD9DEE6));
    }
    // Silolara giden eğik bant
    final p = Paint()
      ..color = const Color(0xFF3B4257)
      ..strokeWidth = 5;
    c.drawLine(Offset(160, tepe + 24), Offset(186, 74 - buyume * 6.0), p);
    _duman(110, tepe - 24, renk: const Color(0xFFF2E6C8), boyut: 0.8);
    _bant(170, 340, 160, _kolli, aralik: 26);
    _robotlar(20, 60);
  }

  void _firin() {
    final tepe = 96.0 - buyume * 7;
    _govde(40, tepe, 250, const Color(0xFFE9C9A0));
    _kutu(36, tepe - 6, 254, tepe + 4, const Color(0xFF8E4A2B), 2);
    _tabela(145, tepe + 10, 90, renk);
    _pencereler(54, 236, tepe + 28, 140, sutun: 5);
    for (var i = 0; i < min(hat, 4); i++) {
      _baca(210.0 - i * 26, tepe - 6, yukseklik: 34);
    }
    _bant(200, 350, 156, (x, y) {
      c.drawOval(Rect.fromLTWH(x, y - 9, 20, 9), Paint()..color = const Color(0xFFC98A3E));
      _kutu(x + 4, y - 7, x + 16, y - 6, const Color(0xFFE8B66A));
    }, aralik: 28);
    _robotlar(262, 340);
  }

  void _rafineri() {
    final tepe = 104.0 - buyume * 5;
    _govde(30, tepe, 160, const Color(0xFFD1D5DB));
    _pencereler(40, 150, tepe + 10, 150, sutun: 4);
    // Buhar kulesi
    final kule = Path()
      ..moveTo(176, _zemin)
      ..quadraticBezierTo(190, 110, 180, 44 - buyume * 6.0)
      ..lineTo(230, 44 - buyume * 6.0)
      ..quadraticBezierTo(220, 110, 234, _zemin)
      ..close();
    c.drawPath(kule, Paint()..color = const Color(0xFFB9C0CC));
    _duman(205, 36 - buyume * 6.0, boyut: 1.4);
    for (var i = 0; i < min(hat + 1, 3); i++) {
      _tank(256.0 + i * 34, 116.0 - buyume * 4, 30, 60, const Color(0xFFE5E7EB));
    }
    final boru = Paint()
      ..color = const Color(0xFF8B93A7)
      ..strokeWidth = 4;
    c.drawLine(const Offset(160, 130), const Offset(260, 130), boru);
    _robotlar(40, 150);
  }

  void _mandira() {
    final tepe = 100.0 - buyume * 6;
    _govde(40, tepe, 210, Colors.white);
    _kutu(40, tepe + 18, 210, tepe + 26, const Color(0xFF2F80D1));
    _cokgen([Offset(34, tepe), Offset(125, tepe - 20), Offset(216, tepe)], const Color(0xFF2F80D1));
    _pencereler(52, 198, tepe + 32, 150, sutun: 4);
    for (var i = 0; i <= min(hat, 3); i++) {
      _tank(236.0 + i * 34, 92 - buyume * 5, 28, 80, const Color(0xFFD8DEE8));
    }
    _bant(60, 210, 160, (x, y) {
      _kutu(x, y - 14, x + 8, y, Colors.white, 2);
      _kutu(x + 1, y - 9, x + 7, y - 5, const Color(0xFF2F80D1));
    }, aralik: 18);
    _robotlar(10, 40);
  }

  void _sise() {
    final tepe = 92.0 - buyume * 7;
    _govde(30, tepe, 230, const Color(0xFF1E5F74));
    final cam = Rect.fromLTRB(42, tepe + 12, 218, 146);
    c.drawRect(cam, Paint()..shader = const LinearGradient(colors: [Color(0xFF8FE3F5), Color(0xFF3AA6C4)]).createShader(cam));
    for (var x = 42.0; x < 218; x += 22) {
      _kutu(x, tepe + 12, x + 1.5, 146, const Color(0xFF1E5F74));
    }
    _tabela(130, tepe - 2, 110, renk);
    for (var i = 0; i < min(hat, 3); i++) {
      _tank(254.0 + i * 30, 100 - buyume * 5, 24, 74, const Color(0xFFB9E9F2));
    }
    _bant(40, 350, 158, (x, y) {
      final p = Path()
        ..moveTo(x + 2, y)
        ..lineTo(x + 2, y - 10)
        ..lineTo(x + 4, y - 14)
        ..lineTo(x + 4, y - 17)
        ..lineTo(x + 7, y - 17)
        ..lineTo(x + 7, y - 14)
        ..lineTo(x + 9, y - 10)
        ..lineTo(x + 9, y)
        ..close();
      c.drawPath(p, Paint()..color = const Color(0xFF22D3EE).withValues(alpha: 0.85));
      _kutu(x + 2, y - 8, x + 9, y - 5, Colors.white);
    }, aralik: 16);
    _robotlar(240, 340);
  }

  void _dokuma() {
    final tepe = 112.0 - buyume * 6;
    _govde(24, tepe, 300, const Color(0xFFE8D6DE));
    _testereCati(24, 300, tepe, 4 + min(2, hat - 1), const Color(0xFF7D4B63));
    _pencereler(36, 288, tepe + 10, 150, sutun: 7);
    for (var i = 0; i < min(hat, 2); i++) {
      _baca(316.0 + i * 24, _zemin, yukseklik: 100 + buyume * 8.0);
    }
    _bant(40, 290, 160, (x, y) {
      c.drawOval(Rect.fromLTWH(x, y - 11, 20, 11), Paint()..color = const Color(0xFFEC4899));
      c.drawOval(Rect.fromLTWH(x + 14, y - 11, 6, 11), Paint()..color = const Color(0xFFF9A8D4));
    }, aralik: 30);
    _robotlar(40, 290);
  }

  void _atolye() {
    final tepe = 108.0 - buyume * 6;
    _govde(40, tepe, 270, const Color(0xFFD9C7AE));
    _testereCati(40, 270, tepe, 4, const Color(0xFF6B5A4A));
    _pencereler(52, 258, tepe + 10, 140, sutun: 5);
    _kutu(140, 146, 172, _zemin - 6, const Color(0xFF6B5A4A), 2);
    for (var i = 0; i < min(hat, 4); i++) {
      _baca(250.0 - i * 26, tepe - 22, yukseklik: 30);
    }
    // Kereste yığınları
    for (var i = 0; i < 3 + buyume; i++) {
      final y = _zemin - 6 - i * 6.0;
      _kutu(282, y - 5, 346, y, i.isEven ? const Color(0xFFB07A44) : const Color(0xFF8B5A2B), 1);
      _daire(284, y - 2.5, 2.5, const Color(0xFFE0B884));
    }
    _robotlar(52, 140);
  }

  void _siloTesisi() {
    final tepe = 96.0 - buyume * 6;
    for (var i = 0; i <= min(hat + 1, 4); i++) {
      _silo(20.0 + i * 30, 50 - buyume * 6, 26, const Color(0xFFBFC4CC));
    }
    final l = 30.0 + (min(hat + 1, 4) + 1) * 30;
    _govde(l, tepe, l + 110, const Color(0xFFA8A29E));
    _pencereler(l + 10, l + 100, tepe + 10, 150, sutun: 3);
    // Döner fırın
    final r = Rect.fromLTRB(l + 116, 130, 352, 148);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE07A3E), Color(0xFF8A3A1A)]).createShader(r));
    for (var x = l + 122 + (t * 12) % 14; x < 350; x += 14) {
      _kutu(x, 130, x + 2, 148, Colors.black.withValues(alpha: 0.2));
    }
    _kutu(l + 130, 148, l + 136, _zemin, const Color(0xFF4A4F63));
    _kutu(336, 148, 342, _zemin, const Color(0xFF4A4F63));
    _baca(l + 92, tepe, yukseklik: 54);
    _duman(60, 40 - buyume * 6.0, renk: const Color(0xFFD6D3D1), boyut: 0.8);
  }

  void _elektronik() {
    final tepe = 66.0 - buyume * 8;
    _govde(50, tepe, 270, const Color(0xFF2A2F4A));
    final cam = Rect.fromLTRB(60, tepe + 10, 260, 150);
    c.drawRect(cam, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7C8DFF), Color(0xFF2F2A6A)]).createShader(cam));
    for (var y = tepe + 10; y < 150; y += 14) {
      _kutu(60, y, 260, y + 1, Colors.white.withValues(alpha: 0.18));
    }
    for (var x = 60.0; x < 260; x += 25) {
      _kutu(x, tepe + 10, x + 1, 150, Colors.white.withValues(alpha: 0.18));
    }
    _kutu(50, tepe - 4, 270, tepe + 2, renk, 2);
    for (var i = 0; i < min(hat, 4); i++) {
      _kutu(70.0 + i * 46, tepe - 16, 106.0 + i * 46, tepe - 4, const Color(0xFF4A4F63), 2);
      final yanip = calisiyor && ((t * 2 + i).floor() % 2 == 0);
      _daire(100.0 + i * 46, tepe - 10, 2, yanip ? yesil : const Color(0xFF2B2F3A));
    }
    _bant(200, 350, 160, (x, y) {
      _kutu(x, y - 7, x + 14, y, const Color(0xFF1F2433), 1.5);
      _kutu(x + 2, y - 5, x + 12, y - 2, const Color(0xFF6EE7B7));
    }, aralik: 22);
    _robotlar(276, 350);
  }

  void _montaj() {
    final tepe = 84.0 - buyume * 6;
    _govde(16, tepe, 344, const Color(0xFFCBD5E1));
    // Kemerli çatı
    final cati = Path()
      ..moveTo(10, tepe)
      ..quadraticBezierTo(180, tepe - 40, 350, tepe)
      ..close();
    c.drawPath(cati, Paint()..color = const Color(0xFF475569));
    _kutu(16, tepe + 6, 344, tepe + 16, renk);
    _pencereler(30, 330, tepe + 22, 120, sutun: 9);
    // Montaj hattında araba
    _kutu(16, 128, 344, 160, const Color(0xFF1F2433));
    final kayma = (t * 14) % 120;
    c.save();
    c.clipRect(const Rect.fromLTRB(16, 120, 344, 162));
    for (var x = -120 + kayma; x < 344; x += 120) {
      final p = Path()
        ..moveTo(x + 10, 152)
        ..lineTo(x + 14, 142)
        ..lineTo(x + 32, 138)
        ..lineTo(x + 44, 130)
        ..lineTo(x + 70, 130)
        ..lineTo(x + 82, 140)
        ..lineTo(x + 96, 142)
        ..lineTo(x + 98, 152)
        ..close();
      c.drawPath(p, Paint()..color = const Color(0xFF3B82F6));
      _kutu(x + 46, 133, x + 68, 140, const Color(0xFFBDE7FF), 2);
      _daire(x + 28, 153, 6, const Color(0xFF0B0F1A));
      _daire(x + 80, 153, 6, const Color(0xFF0B0F1A));
    }
    c.restore();
    _kutu(16, 160, 344, 164, const Color(0xFF8B93A7));
    for (var i = 0; i < min(hat, 5); i++) {
      _baca(300.0 - i * 24, tepe - 6, yukseklik: 26);
    }
    _robotlar(40, 320);
  }
}

/// Fabrikanın animasyonlu sahnesi: çalışırken duman, bant ve robotlar hareket eder.
class FabrikaSahnesi extends StatefulWidget {
  final FabrikaTuru turu;
  final int seviye, hat, otomasyon;
  final bool calisiyor;
  const FabrikaSahnesi(this.turu, {super.key, this.seviye = 1, this.hat = 1, this.otomasyon = 0, this.calisiyor = true});

  @override
  State<FabrikaSahnesi> createState() => _FabrikaSahnesiState();
}

class _FabrikaSahnesiState extends State<FabrikaSahnesi> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    if (widget.calisiyor) _a.repeat();
  }

  @override
  void didUpdateWidget(FabrikaSahnesi eski) {
    super.didUpdateWidget(eski);
    if (widget.calisiyor && !_a.isAnimating) _a.repeat();
    if (!widget.calisiyor && _a.isAnimating) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AspectRatio(
          aspectRatio: 360 / 210,
          child: AnimatedBuilder(
            animation: _a,
            builder: (_, _) => CustomPaint(
              painter: FabrikaPainter(widget.turu,
                  seviye: widget.seviye, hat: widget.hat, otomasyon: widget.otomasyon, calisiyor: widget.calisiyor, zaman: _a.value * 60),
            ),
          ),
        ),
      );
}

/// Listelerde küçük, durağan fabrika simgesi.
class FabrikaSimgesi extends StatelessWidget {
  final FabrikaTuru turu;
  final int seviye, hat;
  final double boyut;
  const FabrikaSimgesi(this.turu, {super.key, this.seviye = 1, this.hat = 1, this.boyut = 56});

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(boyut * 0.28),
          gradient: RadialGradient(center: const Alignment(-0.3, -0.5), radius: 1.2, colors: [turu.renk.withValues(alpha: 0.35), turu.renk.withValues(alpha: 0.08)]),
          border: Border.all(color: turu.renk.withValues(alpha: 0.35)),
        ),
        padding: EdgeInsets.all(boyut * 0.06),
        child: CustomPaint(painter: FabrikaPainter(turu, seviye: seviye, hat: hat, calisiyor: false, sahne: false)),
      );
}
