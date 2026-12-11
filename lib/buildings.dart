// Meslek türüne göre bina çizimleri. Sahne 360x300 birim, zemin y = 244.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'draw.dart';
import 'theme.dart';

class BinaCizici {
  final Canvas c;
  final double t;
  final Meslek meslek;
  final String ad;
  final int seviye;
  final bool stokVar;

  /// 0 gündüz, 1 gece. Gece yanan pencereler [isiklar] listesine yazılır.
  final double gece;
  final List<Rect> isiklar = [];

  /// Tabelanın yeri; gece ayrıca parlak çizilir.
  Rect? tabelaAlani;
  Color? _tabelaZemini;
  Color _tabelaCercevesi = altin;

  BinaCizici(this.c,
      {required this.t, required this.meslek, required this.ad, required this.seviye, required this.stokVar, this.gece = 0});

  /// Her 3 seviyede bina bir kademe büyür (en fazla 3).
  int get buyume => min((seviye - 1) ~/ 3, 3);
  Color get renk => meslek.sektor.renk;
  String get ikon => meslek.ikon;

  void ciz() {
    switch (meslek.yapi) {
      case Yapi.dukkan:
        _dukkan();
      case Yapi.lokanta:
        _lokanta();
      case Yapi.firin:
        _firin();
      case Yapi.ciftlik:
        _ciftlik();
      case Yapi.salon:
        _salon();
      case Yapi.garaj:
        _garaj();
      case Yapi.atolye:
        _atolye();
      case Yapi.ofis:
        _ofis();
      case Yapi.klinik:
        _klinik();
      case Yapi.otel:
        _otel();
      case Yapi.okul:
        _okul();
      case Yapi.istasyon:
        _istasyon();
      case Yapi.eglence:
        _eglence();
    }
  }

  // --- Ortak parçalar ---

  void _kutu(double l, double u, double r, double a, Color rengi, [double yuvarlak = 0]) =>
      c.drawRRect(RRect.fromLTRBR(l, u, r, a, Radius.circular(yuvarlak)), Paint()..color = rengi);

  void _cokgen(List<Offset> n, Color rengi) => c.drawPath(Path()..addPolygon(n, true), Paint()..color = rengi);

  void _daire(double x, double y, double r, Color rengi) => c.drawCircle(Offset(x, y), r, Paint()..color = rengi);

  void _golge(double l, double r) => c.drawOval(
      Rect.fromLTRB(l - 14, 236, r + 40, 256),
      Paint()
        ..color = const Color(0x4D000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

  /// Ön yüz, yan yüz ve düz çatıdan oluşan gövde.
  void _govde(double l, double u, double r, Color duvar, Color cati) {
    _golge(l, r);
    final yan = Path()..addPolygon([Offset(r, u), Offset(r + 26, u - 15), Offset(r + 26, 232), Offset(r, 244)], true);
    c.drawPath(
        yan,
        Paint()
          ..shader = LinearGradient(colors: [koyu(duvar, 0.34), koyu(duvar, 0.22)]).createShader(yan.getBounds()));
    _cokgen([Offset(l, u), Offset(l + 26, u - 15), Offset(r + 26, u - 15), Offset(r, u)], koyu(cati, 0.1));
    final on = Rect.fromLTRB(l, u, r, 244);
    c.drawRect(
        on,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [acik(duvar, 0.28), duvar, koyu(duvar, 0.08)],
            stops: const [0, 0.7, 1],
          ).createShader(on));
    // Cephe dokusu: ince yatay derzler
    final derz = Paint()
      ..color = koyu(duvar, 0.06)
      ..strokeWidth = 0.6;
    for (var y = u + 12; y < 240; y += 9) {
      c.drawLine(Offset(l + 1, y), Offset(r - 1, y), derz);
    }
    // Zemin kaidesi
    _kutu(l - 2, 236, r + 2, 245, koyu(duvar, 0.35), 2);
    // Çatı saçağı ve parlak kenar
    _kutu(l - 5, u - 6, r + 5, u + 5, cati, 4);
    c.drawLine(Offset(l - 3, u - 5), Offset(r + 3, u - 5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1);
    // Saçağın duvara düşen gölgesi
    final sacakGolge = Rect.fromLTRB(l, u + 5, r, u + 14);
    c.drawRect(
        sacakGolge,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x33000000), Color(0x00000000)])
              .createShader(sacakGolge));
  }

  void _pencere(double x, double y, double g, double h, {bool isik = false, Color cerceve = Colors.white}) {
    _kutu(x - 3, y - 1, x + g + 3, y + h + 5, const Color(0x22000000), 5);
    _kutu(x - 3, y - 3, x + g + 3, y + h + 3, cerceve, 5);
    _kutu(x - 5, y + h + 2, x + g + 5, y + h + 5, koyu(cerceve, 0.12), 1.5);
    final cam = Rect.fromLTWH(x, y, g, h);
    // Gece pencerelerin çoğu yanar.
    if (gece > 0 && (isik || ((x * 7 + y * 13).round() % 3 != 0))) isiklar.add(cam);
    c.drawRRect(
        RRect.fromRectAndRadius(cam, const Radius.circular(3)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isik ? const [Color(0xFFFFF3C4), Color(0xFFFFC866)] : const [Color(0xFFBDE7FF), Color(0xFF5AAEE8)],
          ).createShader(cam));
    c.drawLine(
        Offset(x + g * 0.2, y + h - 3),
        Offset(x + g * 0.55, y + 3),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = 3);
  }

  void _tabela(double x, double y, double g, {Color? zeminRengi, Color cerceve = altin}) {
    tabelaAlani = Rect.fromCenter(center: Offset(x, y), width: g, height: 28);
    _tabelaZemini = zeminRengi;
    _tabelaCercevesi = cerceve;
    final r = RRect.fromRectAndRadius(tabelaAlani!, const Radius.circular(9));
    c.drawRRect(
        r.shift(const Offset(0, 4)),
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    _tabelaCiz();
  }

  void _tabelaCiz() {
    final alan = tabelaAlani!;
    final r = RRect.fromRectAndRadius(alan, const Radius.circular(9));
    final zeminRengi = _tabelaZemini ?? koyu(renk, 0.45);
    c.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [acik(zeminRengi, 0.12), koyu(zeminRengi, 0.15)],
          ).createShader(alan));
    c.drawRRect(
        r.deflate(2.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _tabelaCercevesi);
    yazi(c, ad, alan.center, 14, enFazla: alan.width - 16, kalinlik: FontWeight.w800);
  }

  /// Gece tabelayı ışıklı olarak yeniden çizer.
  void tabelaYaz(double gece) {
    if (tabelaAlani == null) return;
    c.saveLayer(tabelaAlani!.inflate(2), Paint()..color = Colors.white.withValues(alpha: gece.clamp(0.0, 1.0)));
    _tabelaCiz();
    c.restore();
  }

  /// Binanın üstünde hafifçe sallanan meslek simgesi.
  void _simge(double x, double tepe) {
    // Yüksek binalarda simge ekranın üstünden taşmasın.
    final y = max(28.0, tepe - 30) + sin(t * 2) * 2;
    if (y + 12 < tepe - 2) _kutu(x - 2, y + 12, x + 2, tepe - 2, const Color(0xFF4A5068));
    _daire(x, y, 22, altin);
    _daire(x, y, 18, Colors.white);
    yazi(c, ikon, Offset(x, y), 21);
  }

  void _kapi(double x, double g, double u, Color cerceve) {
    c.drawRRect(
        RRect.fromLTRBAndCorners(x - g / 2, u, x + g / 2, 244, topLeft: const Radius.circular(10), topRight: const Radius.circular(10)),
        Paint()..color = cerceve);
    c.drawRRect(
        RRect.fromLTRBAndCorners(x - g / 2 + 4, u + 4, x + g / 2 - 4, 244,
            topLeft: const Radius.circular(7), topRight: const Radius.circular(7)),
        Paint()..color = const Color(0xFFAEE0FF));
    _kutu(x - 1, u + 4, x + 1, 244, cerceve);
    _kutu(x - 17, u + 16, x + 17, u + 29, stokVar ? yesil : kirmizi, 4);
    yazi(c, stokVar ? 'AÇIK' : 'BOŞ', Offset(x, u + 22.5), 9);
  }

  void _tente(double l, double r, double y, Color a, Color b) {
    // Tentenin duvara düşen gölgesi
    final golge = Rect.fromLTRB(l, y + 13, r, y + 30);
    c.drawRect(
        golge,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x40000000), Color(0x00000000)])
              .createShader(golge));
    const dilim = 11;
    final g = (r - l) / dilim;
    for (var i = 0; i < dilim; i++) {
      final x = l + i * g;
      final p = Paint()..color = i.isEven ? a : b;
      c.drawPath(Path()..addPolygon([Offset(x + 3, y), Offset(x + g - 3, y), Offset(x + g, y + 13), Offset(x, y + 13)], true), p);
      c.drawArc(Rect.fromLTWH(x, y + 6, g, 14), 0, pi, true, p);
    }
  }

  void _duman(double x, double y) {
    for (var i = 0; i < 4; i++) {
      final f = (t * 0.35 + i / 4) % 1.0;
      _daire(x + sin(f * 6) * 6 + f * 14, y - f * 55, 5 + f * 9, Colors.white.withValues(alpha: 0.75 * (1 - f)));
    }
  }

  void _baca(double x, double tepe) {
    _kutu(x - 8, tepe - 34, x + 8, tepe, const Color(0xFF9A4A35));
    _kutu(x - 11, tepe - 38, x + 11, tepe - 31, const Color(0xFF6E3223), 2);
    _duman(x, tepe - 44);
  }

  /// Üst katlar: büyüdükçe eklenen pencere sıraları.
  void _katlar(double l, double r, double tepe, int kat) {
    final aralik = (r - l - 20) / 4;
    for (var k = 0; k < kat; k++) {
      for (var i = 0; i < 4; i++) {
        _pencere(l + 10 + i * aralik + (aralik - 26) / 2, tepe + 13 + k * 30, 26, 17, isik: (i + k) % 3 == 0);
      }
    }
  }

  void _vitrin(double x, double u, double g) {
    _kutu(x - 4, u - 4, x + g + 4, 236, koyu(renk, 0.35), 7);
    _pencere(x, u, g, 232 - u, isik: true, cerceve: koyu(renk, 0.35));
    _kutu(x, 222, x + g, 225, const Color(0xFFB5793F));
    if (stokVar) {
      yazi(c, ikon, Offset(x + g * 0.32, 212), 19);
      yazi(c, ikon, Offset(x + g * 0.73, 215), 14);
    }
  }

  // --- Bina türleri ---

  void _dukkan() {
    final tepe = 134.0 - buyume * 30;
    _govde(72, tepe, 270, acik(renk, 0.76), koyu(renk, 0.25));
    _katlar(72, 270, tepe, buyume);
    _tabela(171, 155, 170);
    _vitrin(84, 191, 56);
    _vitrin(202, 191, 56);
    _kapi(171, 48, 189, koyu(renk, 0.35));
    _tente(68, 274, 173, renk, Colors.white);
    yazi(c, '🪴', const Offset(68, 236), 18);
    yazi(c, '🪴', const Offset(276, 236), 18);
    _simge(171, tepe);
  }

  void _lokanta() {
    final tepe = 134.0 - buyume * 30;
    _baca(240, tepe - 8);
    _govde(78, tepe, 264, const Color(0xFFFFE1B5), const Color(0xFF8C2F1B));
    _katlar(78, 264, tepe, buyume);
    _tabela(171, 155, 160, zeminRengi: const Color(0xFF8C2F1B));
    _vitrin(90, 191, 54);
    _vitrin(198, 191, 54);
    _kapi(171, 44, 189, const Color(0xFF8C2F1B));
    _tente(74, 268, 173, const Color(0xFFE23D28), const Color(0xFFFFF1D6));
    // Bahçe masaları ve şemsiyeler
    for (final x in [48.0, 306.0]) {
      _kutu(x - 1.5, 204, x + 1.5, 252, const Color(0xFF6B4A33));
      c.drawArc(Rect.fromLTRB(x - 27, 194, x + 27, 226), pi, pi, true, Paint()..color = renk);
      c.drawArc(Rect.fromLTRB(x - 10, 194, x + 10, 226), pi, pi, true, Paint()..color = Colors.white);
      _kutu(x - 17, 233, x + 17, 237, const Color(0xFF8B5E3C), 2);
      yazi(c, ikon, Offset(x - 8, 228), 11);
      yazi(c, '🥤', Offset(x + 8, 228), 11);
    }
    _simge(150, tepe);
  }

  void _firin() {
    final tepe = 138.0 - buyume * 30;
    _baca(104, tepe - 28);
    _govde(76, tepe, 266, const Color(0xFFC8683F), const Color(0xFF7A3520));
    // Tuğla derzleri
    final derz = Paint()
      ..color = const Color(0x55FFE3CC)
      ..strokeWidth = 1;
    var sira = 0;
    for (var y = tepe + 12; y < 244; y += 10) {
      c.drawLine(Offset(76, y), Offset(266, y), derz);
      for (var x = 76.0 + (sira.isEven ? 0 : 11); x < 266; x += 22) {
        c.drawLine(Offset(x, y - 10), Offset(x, y), derz);
      }
      sira++;
    }
    // Üçgen çatı
    _cokgen([Offset(66, tepe + 2), Offset(171, tepe - 40), Offset(276, tepe + 2)], const Color(0xFF8E3B22));
    _cokgen([Offset(90, tepe - 4), Offset(171, tepe - 34), Offset(252, tepe - 4)], const Color(0xFFFFE0B0));
    yazi(c, ikon, Offset(171, tepe - 16), 22);
    _katlar(76, 266, tepe, buyume);
    _tabela(171, 160, 156, zeminRengi: const Color(0xFF5E2815));
    // Kemerli taş fırın
    c.drawRRect(
        RRect.fromLTRBAndCorners(88, 182, 146, 236, topLeft: const Radius.circular(29), topRight: const Radius.circular(29)),
        Paint()..color = const Color(0xFF5E2815));
    c.drawRRect(
        RRect.fromLTRBAndCorners(94, 188, 140, 232, topLeft: const Radius.circular(23), topRight: const Radius.circular(23)),
        Paint()..color = const Color(0xFF2B130A));
    final alev = 0.7 + 0.3 * sin(t * 9);
    _daire(117, 226, 17 * alev, const Color(0x99FF7A1A));
    _daire(117, 229, 10 * alev, const Color(0xFFFFC53D));
    if (stokVar) yazi(c, '🥖', const Offset(117, 206), 20);
    _kapi(184, 40, 188, const Color(0xFF5E2815));
    _vitrin(218, 193, 36);
    _tente(206, 266, 177, const Color(0xFFFFC53D), Colors.white);
    yazi(c, '🧺', const Offset(284, 234), 22);
    yazi(c, '🥨', const Offset(284, 225), 13);
  }

  void _ciftlik() {
    // Tarla
    _kutu(-40, 226, 400, 246, const Color(0xFF8A5A36));
    for (var x = -30.0; x < 400; x += 24) {
      yazi(c, '🌱', Offset(x, 232 + sin(x) * 2), 12);
    }
    // Silolar
    for (var i = 0; i <= min(buyume, 1); i++) {
      final x = 262.0 + i * 38;
      final u = 128.0 + i * 22;
      _kutu(x, u, x + 34, 238, const Color(0xFFC9D2DC), 3);
      c.drawArc(Rect.fromLTRB(x, u - 17, x + 34, u + 17), pi, pi, true, Paint()..color = const Color(0xFF9AA7B5));
      for (var y = u + 16; y < 236; y += 18) {
        _kutu(x, y, x + 34, y + 2.5, const Color(0xFF9AA7B5));
      }
    }
    // Ahır
    final h = buyume * 12.0;
    _golge(82, 232);
    _cokgen([const Offset(82, 238), Offset(82, 160 - h), Offset(104, 126 - h), Offset(157, 106 - h), Offset(210, 126 - h),
        Offset(232, 160 - h), const Offset(232, 238)], const Color(0xFFD33B30));
    final cati = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF5B2620);
    c.drawPath(
        Path()
          ..moveTo(74, 164 - h)
          ..lineTo(102, 124 - h)
          ..lineTo(157, 103 - h)
          ..lineTo(212, 124 - h)
          ..lineTo(240, 164 - h),
        cati);
    _daire(157, 132 - h, 13, Colors.white);
    yazi(c, ikon, Offset(157, 132 - h), 17);
    _tabela(157, 164 - h * 0.5, 130, zeminRengi: const Color(0xFF7A231C));
    // Ahır kapısı
    _kutu(126, 184, 188, 238, Colors.white, 3);
    _kutu(130, 188, 184, 238, const Color(0xFF8E2A22));
    final capraz = Paint()
      ..color = Colors.white
      ..strokeWidth = 3;
    c.drawLine(const Offset(130, 188), const Offset(157, 238), capraz);
    c.drawLine(const Offset(157, 188), const Offset(130, 238), capraz);
    c.drawLine(const Offset(157, 188), const Offset(184, 238), capraz);
    c.drawLine(const Offset(184, 188), const Offset(157, 238), capraz);
    c.drawLine(const Offset(157, 188), const Offset(157, 238), capraz);
    if (stokVar) {
      yazi(c, '📦', const Offset(104, 226), 20);
      yazi(c, ikon, const Offset(104, 210), 17);
      yazi(c, '🌾', const Offset(210, 224), 22);
    }
    // Çit
    for (var x = -30.0; x < 400; x += 22) {
      if (x > 112 && x < 196) continue;
      _kutu(x, 236, x + 5, 256, const Color(0xFFF1E3C8), 2);
    }
    _kutu(-40, 241, 112, 244, const Color(0xFFF1E3C8));
    _kutu(198, 241, 400, 244, const Color(0xFFF1E3C8));
    yazi(c, '🐓', Offset(48 + sin(t) * 8, 228), 18);
    yazi(c, '🐄', Offset(54 + sin(t * 0.5) * 5, 200), 26);
  }

  void _salon() {
    final tepe = 134.0 - buyume * 30;
    _govde(80, tepe, 262, acik(renk, 0.82), koyu(renk, 0.15));
    _katlar(80, 262, tepe, buyume);
    _tabela(171, 155, 154);
    // Büyük vitrin
    _kutu(90, 176, 192, 236, koyu(renk, 0.3), 10);
    _pencere(96, 182, 90, 48, isik: true, cerceve: koyu(renk, 0.3));
    yazi(c, ikon, const Offset(120, 210), 25);
    yazi(c, '🪞', const Offset(158, 208), 25);
    _kapi(222, 44, 182, koyu(renk, 0.3));
    // Dönen berber direği
    c.save();
    c.clipRRect(RRect.fromLTRBR(270, 176, 282, 232, const Radius.circular(6)));
    _kutu(270, 176, 282, 232, Colors.white);
    for (var i = -2; i < 8; i++) {
      final y = 176 + i * 12 + (t * 18) % 12;
      _cokgen([Offset(270, y), Offset(282, y - 8), Offset(282, y - 3), Offset(270, y + 5)],
          i.isEven ? const Color(0xFFE23D28) : const Color(0xFF2563EB));
    }
    c.restore();
    _daire(276, 174, 7, altin);
    _daire(276, 234, 7, altin);
    _tente(88, 194, 170, renk, Colors.white);
    _simge(171, tepe);
  }

  void _garaj() {
    final tepe = 138.0 - buyume * 24;
    _govde(58, tepe, 278, const Color(0xFFB9C4D6), koyu(renk, 0.2));
    for (var x = 66.0; x < 276; x += 12) {
      _kutu(x, tepe + 6, x + 2, 244, const Color(0x22000000));
    }
    _kutu(58, tepe + 8, 278, tepe + 18, renk);
    _katlar(58, 278, tepe + 8, max(0, buyume - 1));
    _tabela(168, 156, 168);
    // Açık garaj kapısı ve lift üstünde araba
    _kutu(72, 176, 196, 244, const Color(0xFF3A4056), 6);
    for (var i = 0; i < 3; i++) {
      _kutu(72, 176 + i * 5.0, 196, 179 + i * 5.0, const Color(0xFF8B94AC));
    }
    final lift = 214 + sin(t * 1.4) * 5;
    _kutu(100, lift, 104, 244, altin);
    _kutu(164, lift, 168, 244, altin);
    _kutu(92, lift, 176, lift + 4, altin, 2);
    _kutu(112, lift - 24, 152, lift - 10, koyu(renk, 0.1), 7);
    _kutu(119, lift - 21, 145, lift - 13, const Color(0xFFCDEBFF), 3);
    _kutu(98, lift - 13, 170, lift - 1, renk, 5);
    _daire(113, lift, 5.5, const Color(0xFF15182A));
    _daire(155, lift, 5.5, const Color(0xFF15182A));
    _kapi(236, 42, 190, koyu(renk, 0.35));
    // Lastik yığını
    for (var i = 0; i < 3; i++) {
      _kutu(286, 232 - i * 11.0, 316, 242 - i * 11.0, const Color(0xFF1F2335), 5);
      _kutu(295, 235 - i * 11.0, 307, 239 - i * 11.0, const Color(0xFF8B94AC), 2);
    }
    if (stokVar) yazi(c, '🧰', const Offset(48, 232), 22);
    _simge(168, tepe);
  }

  void _atolye() {
    final tepe = 152.0 - buyume * 24;
    for (var i = 0; i <= min(buyume, 1); i++) {
      _baca(236 + i * 32.0, tepe - 14);
    }
    _govde(62, tepe, 278, const Color(0xFFD9C7AE), const Color(0xFF6B5A4A));
    // Testere dişi çatı
    for (var i = 0; i < 3; i++) {
      final x = 62.0 + i * 56;
      _cokgen([Offset(x, tepe - 5), Offset(x + 56, tepe - 5), Offset(x + 56, tepe - 32)], koyu(renk, 0.15));
      _cokgen([Offset(x + 50, tepe - 9), Offset(x + 53, tepe - 9), Offset(x + 53, tepe - 25), Offset(x + 50, tepe - 23)],
          const Color(0xFFBDE7FF));
    }
    _katlar(62, 278, tepe, buyume);
    _tabela(170, 168, 164);
    for (final x in [76.0, 112.0]) {
      _pencere(x, 194, 26, 30, isik: true, cerceve: const Color(0xFF6B5A4A));
    }
    _kapi(176, 52, 190, const Color(0xFF6B5A4A));
    _pencere(218, 194, 44, 30, isik: true, cerceve: const Color(0xFF6B5A4A));
    yazi(c, ikon, const Offset(240, 209), 22);
    if (stokVar) {
      for (final o in const [Offset(40, 224), Offset(40, 206), Offset(300, 224)]) {
        _kutu(o.dx, o.dy, o.dx + 20, o.dy + 19, const Color(0xFFC68B4E), 2);
        _kutu(o.dx, o.dy + 8, o.dx + 20, o.dy + 11, const Color(0xFF8E5D2D));
      }
    }
  }

  void _ofis() {
    final tepe = 106.0 - buyume * 22;
    _govde(94, tepe, 244, const Color(0xFF3E6DB5), koyu(renk, 0.25));
    // Cam cephe
    for (var y = tepe + 12; y < 162; y += 19) {
      for (var i = 0; i < 5; i++) {
        final x = 100.0 + i * 29;
        final parlak = sin(t * 0.8 + i + y / 20) > 0.7;
        _kutu(x, y, x + 25, y + 15, parlak ? const Color(0xFFD9F2FF) : const Color(0xFF8FCBF5), 2);
      }
    }
    _kutu(94, 168, 244, 244, acik(renk, 0.75));
    _tabela(169, 180, 146);
    _pencere(104, 201, 34, 30, isik: true);
    _pencere(200, 201, 34, 30, isik: true);
    _kapi(169, 44, 199, koyu(renk, 0.35));
    yazi(c, '💼', const Offset(121, 217), 17);
    yazi(c, ikon, const Offset(217, 217), 17);
    yazi(c, '🪴', const Offset(84, 234), 20);
    yazi(c, '🪴', const Offset(256, 234), 20);
    _simge(169, tepe);
  }

  void _klinik() {
    final tepe = 132.0 - buyume * 30;
    _govde(72, tepe, 270, const Color(0xFFF4FAFC), renk);
    _katlar(72, 270, tepe, buyume);
    _tabela(171, 155, 168, zeminRengi: koyu(renk, 0.25), cerceve: Colors.white);
    _kutu(72, 172, 270, 178, renk);
    _vitrin(84, 191, 56);
    _vitrin(202, 191, 56);
    _kapi(171, 48, 189, renk);
    // Artı tabelası
    final y = tepe - 28;
    final nabiz = 1 + 0.06 * sin(t * 3);
    _daire(171, y, 22 * nabiz, Colors.white);
    final arti = meslek.ad == 'Eczane' ? const Color(0xFFE23D28) : renk;
    _kutu(165, y - 15 * nabiz, 177, y + 15 * nabiz, arti, 3);
    _kutu(171 - 15 * nabiz, y - 6, 171 + 15 * nabiz, y + 6, arti, 3);
    yazi(c, ikon, const Offset(288, 228), 24);
  }

  void _otel() {
    final tepe = 112.0 - buyume * 22;
    _govde(90, tepe, 250, const Color(0xFFFFE7C2), koyu(renk, 0.2));
    for (var y = tepe + 13; y < 160; y += 27) {
      for (var i = 0; i < 4; i++) {
        final x = 101.0 + i * 37;
        _pencere(x, y, 23, 15, isik: (i * 7 + y ~/ 27) % 3 == 0);
        _kutu(x - 5, y + 18, x + 28, y + 21, koyu(renk, 0.1), 1);
      }
    }
    _tabela(170, 174, 150);
    yazi(c, '★ ★ ★', const Offset(170, 196), 12, renk: const Color(0xFFD98E04));
    _kapi(170, 52, 204, koyu(renk, 0.3));
    _tente(140, 200, 194, renk, Colors.white);
    _pencere(102, 208, 24, 24, isik: true);
    _pencere(214, 208, 24, 24, isik: true);
    yazi(c, '🌴', const Offset(62, 212), 48);
    yazi(c, meslek.ad == 'Kamp alanı' ? '⛺' : '🧳', const Offset(290, 226), 30);
    _simge(170, tepe);
  }

  void _okul() {
    final tepe = 140.0 - buyume * 24;
    _govde(66, tepe, 274, const Color(0xFFFFD66B), const Color(0xFFB4532A));
    _katlar(66, 274, tepe, buyume);
    // Alınlık ve saat
    _cokgen([Offset(120, tepe - 2), Offset(170, tepe - 36), Offset(220, tepe - 2)], const Color(0xFFB4532A));
    _daire(170, tepe - 14, 11, Colors.white);
    final kol = Paint()
      ..color = const Color(0xFF070B18)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(170, tepe - 14), Offset(170 + sin(t) * 7, tepe - 14 - cos(t) * 7), kol);
    c.drawLine(Offset(170, tepe - 14), Offset(175, tepe - 14), kol);
    // Bayrak
    _kutu(169, tepe - 70, 171.5, tepe - 34, const Color(0xFF4A5068));
    _cokgen([
      Offset(171.5, tepe - 70),
      Offset(197, tepe - 67 + sin(t * 4) * 2),
      Offset(196, tepe - 53 + sin(t * 4 + 1) * 2),
      Offset(171.5, tepe - 55),
    ], const Color(0xFFE30A17));
    yazi(c, '☪', Offset(183, tepe - 61), 10);
    _tabela(170, 161, 166, zeminRengi: const Color(0xFF7A3219));
    for (final x in [80.0, 112.0, 206.0, 238.0]) {
      _pencere(x, 189, 22, 34, isik: true);
    }
    _kapi(170, 48, 188, const Color(0xFF7A3219));
    yazi(c, ikon, const Offset(48, 230), 24);
    yazi(c, '🎒', const Offset(294, 230), 22);
  }

  void _istasyon() {
    // Market
    final tepe = 164.0 - buyume * 20;
    _govde(196, tepe, 290, const Color(0xFFF2F4F8), koyu(renk, 0.1));
    _pencere(206, 200, 32, 30, isik: true);
    _kapi(264, 32, 196, koyu(renk, 0.3));
    yazi(c, ikon, const Offset(222, 216), 18);
    // Sundurma ve pompalar
    _kutu(66, 166, 72, 244, const Color(0xFF8B94AC));
    _kutu(172, 166, 178, 244, const Color(0xFF8B94AC));
    _kutu(40, 146, 200, 170, renk, 6);
    _kutu(40, 164, 200, 170, Colors.white);
    _tabela(120, 154, 140);
    for (final x in [92.0, 140.0]) {
      _kutu(x - 12, 202, x + 12, 242, const Color(0xFFE23D28), 5);
      _kutu(x - 8, 207, x + 8, 219, const Color(0xFFCDEBFF), 2);
      yazi(c, '⛽', Offset(x, 230), 12);
    }
    _kutu(52, 240, 192, 246, const Color(0xFF6B7288), 3);
    _simge(243, tepe);
  }

  void _eglence() {
    final tepe = 120.0 - buyume * 22;
    _govde(70, tepe, 272, const Color(0xFF3B2A6B), renk);
    _tabela(171, 154, 170, zeminRengi: const Color(0xFF1C1240));
    // Yanıp sönen ampuller
    for (var i = 0; i <= 16; i++) {
      final yanik = (i + (t * 5).floor()) % 3 == 0;
      _daire(76 + i * 11.9, 134, 3.2, yanik ? altin : const Color(0xFF8E7BC4));
      _daire(76 + i * 11.9, 174, 3.2, yanik ? const Color(0xFF8E7BC4) : altin);
    }
    for (var k = 0; k < buyume; k++) {
      for (var i = 0; i < 5; i++) {
        yazi(c, '★', Offset(94 + i * 38, tepe + 16 + k * 22), 15,
            renk: (i + k + (t * 3).floor()).isEven ? altin : const Color(0xFFFF7AB6));
      }
    }
    for (final x in [82.0, 216.0]) {
      _kutu(x, 186, x + 44, 232, altin, 5);
      _kutu(x + 3, 189, x + 41, 229, const Color(0xFF1C1240), 3);
      yazi(c, ikon, Offset(x + 22, 209), 24);
    }
    _kapi(171, 52, 188, renk);
    yazi(c, '🎈', Offset(52, 200 + sin(t * 2) * 5), 26);
    yazi(c, '🎈', Offset(310, 204 + sin(t * 2 + 2) * 5), 22);
    _simge(171, tepe);
  }
}
