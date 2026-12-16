// Türkiye haritası: gerçek kıyı ve sınır çizgisi, göller ve il bölgeleri.
//
// İl bölgeleri, il merkezlerinden hesaplanan bölgelerdir (her nokta en yakın
// il merkezine ait). Gerçek il sınırlarına yakın ama birebir aynı değildir.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'theme.dart';
import 'world_data.dart';

// (boylam, enlem) noktaları.
const _anadolu = <List<double>>[
  [29.12, 41.22], [29.6, 41.18], [30.2, 41.16], [30.65, 41.12], [31.2, 41.1], [31.42, 41.3], [31.8, 41.45],
  [32.3, 41.7], [32.7, 41.83], [33.3, 41.97], [33.8, 41.98], [34.4, 41.98], [34.9, 42.05], [35.15, 42.0],
  [35.2, 41.75], [35.5, 41.65], [35.95, 41.72], [36.15, 41.45], [36.35, 41.28], [36.65, 41.38], [37.0, 41.2],
  [37.3, 41.12], [37.75, 41.0], [38.2, 40.92], [38.8, 40.97], [39.4, 41.08], [39.8, 40.98], [40.3, 40.98],
  [40.6, 41.08], [41.0, 41.2], [41.4, 41.4], [41.55, 41.52], [42.0, 41.5], [42.5, 41.45], [42.85, 41.58],
  [43.2, 41.3], [43.47, 41.12], [43.65, 40.9], [43.72, 40.6], [43.6, 40.45], [43.9, 40.18], [44.35, 40.02],
  [44.6, 39.8], [44.8, 39.65], [44.4, 39.42], [44.05, 39.38], [44.25, 39.0], [44.2, 38.6], [44.35, 38.3],
  [44.25, 37.95], [44.6, 37.75], [44.8, 37.35], [44.65, 37.15], [44.2, 37.28], [43.6, 37.23], [42.95, 37.33],
  [42.36, 37.11], [41.6, 37.08], [41.2, 37.07], [40.6, 37.0], [40.03, 36.84], [39.5, 36.72], [38.95, 36.71],
  [38.4, 36.75], [38.0, 36.83], [37.5, 36.65], [37.0, 36.65], [36.65, 36.82], [36.55, 36.5], [36.66, 36.25],
  [36.38, 35.9], [35.95, 35.92], [35.88, 36.08], [35.95, 36.3], [36.12, 36.55], [36.2, 36.9], [35.95, 36.88],
  [35.78, 36.77], [35.38, 36.56], [35.0, 36.75], [34.63, 36.79], [34.25, 36.55], [33.95, 36.3], [33.6, 36.15],
  [33.1, 36.1], [32.83, 36.02], [32.4, 36.2], [32.0, 36.53], [31.5, 36.78], [31.0, 36.85], [30.7, 36.88],
  [30.55, 36.55], [30.4, 36.25], [30.0, 36.28], [29.64, 36.2], [29.3, 36.25], [29.1, 36.6], [28.8, 36.72],
  [28.3, 36.8], [27.9, 36.75], [27.4, 36.68], [27.5, 37.0], [27.25, 37.03], [27.4, 37.25], [27.25, 37.4],
  [27.2, 37.7], [27.25, 37.95], [26.95, 38.1], [26.6, 38.15], [26.25, 38.3], [26.4, 38.45], [26.5, 38.65],
  [26.85, 38.45], [26.95, 38.68], [26.85, 39.0], [26.85, 39.25], [26.65, 39.35], [27.0, 39.58], [26.6, 39.55],
  [26.1, 39.47], [26.15, 39.85], [26.25, 40.05], [26.45, 40.15], [26.7, 40.38], [27.3, 40.42], [27.8, 40.37],
  [28.0, 40.38], [28.6, 40.37], [28.95, 40.4], [29.1, 40.44], [29.25, 40.65], [29.9, 40.72], [29.95, 40.77],
  [29.4, 40.8], [29.25, 40.85], [29.05, 40.98], [29.05, 41.1],
];

const _trakya = <List<double>>[
  [26.04, 40.73], [26.18, 41.0], [26.33, 41.25], [26.6, 41.6], [26.36, 41.72], [26.62, 41.97], [27.0, 42.07],
  [27.55, 41.97], [28.03, 41.98], [28.1, 41.7], [28.4, 41.5], [28.75, 41.33], [29.05, 41.24], [29.0, 41.02],
  [28.6, 40.98], [28.2, 41.07], [27.5, 40.97], [27.2, 40.65], [26.67, 40.41], [26.4, 40.2], [26.18, 40.05],
  [26.35, 40.35], [26.75, 40.6], [26.4, 40.62],
];

const _goller = <List<List<double>>>[
  // Van Gölü
  [[42.3, 38.75], [42.55, 38.95], [43.0, 38.95], [43.35, 38.78], [43.4, 38.55], [43.05, 38.42], [42.75, 38.52], [42.45, 38.45], [42.3, 38.6]],
  // Tuz Gölü
  [[33.3, 39.0], [33.45, 39.05], [33.55, 38.85], [33.5, 38.6], [33.35, 38.62], [33.25, 38.8]],
  // Beyşehir Gölü
  [[31.45, 37.85], [31.6, 37.85], [31.55, 37.6], [31.4, 37.65]],
];

/// Trakya'da da toprağı olan iller.
const _trakyaIlleri = {22, 39, 59, 34, 17};
const _yalnizTrakya = {22, 39, 59};

const _bati = 25.9, _kuzey = 42.2, _dogu = 45.0, _guney = 35.7;
const _enlemKati = 0.777; // cos(39°): boylamları gerçek oranında daraltır

const haritaOrani = (_dogu - _bati) * _enlemKati / (_kuzey - _guney);

Offset _duz(List<double> p) => Offset((p[0] - _bati) * _enlemKati, _kuzey - p[1]);

/// Bir çokgeni "a noktasına b'den daha yakın olan yarı düzlem" ile kırpar.
List<Offset> _kirp(List<Offset> cokgen, Offset a, Offset b) {
  final n = b - a;
  final esik = (b.distanceSquared - a.distanceSquared) / 2;
  double d(Offset p) => n.dx * p.dx + n.dy * p.dy - esik;
  final sonuc = <Offset>[];
  for (var i = 0; i < cokgen.length; i++) {
    final p = cokgen[i], q = cokgen[(i + 1) % cokgen.length];
    final dp = d(p), dq = d(q);
    if (dp <= 0) sonuc.add(p);
    if ((dp <= 0) != (dq <= 0)) sonuc.add(Offset.lerp(p, q, dp / (dp - dq))!);
  }
  return sonuc;
}

/// İl plakası → o ilin bölgesi (harita biriminde bir ya da iki çokgen).
final Map<int, List<List<Offset>>> _bolgeler = () {
  final merkez = {for (final il in iller) il.plaka: _duz([il.boylam, il.enlem])};
  final anadolu = _anadolu.map(_duz).toList();
  final trakya = _trakya.map(_duz).toList();
  final sonuc = <int, List<List<Offset>>>{};
  for (final il in iller) {
    final parcalar = <List<Offset>>[];
    for (final (kara, uyeler) in [
      (anadolu, iller.map((x) => x.plaka).where((p) => !_yalnizTrakya.contains(p))),
      (trakya, _trakyaIlleri),
    ]) {
      if (!uyeler.contains(il.plaka)) continue;
      var c = kara;
      for (final diger in uyeler) {
        if (diger == il.plaka || c.isEmpty) continue;
        c = _kirp(c, merkez[il.plaka]!, merkez[diger]!);
      }
      if (c.length >= 3) parcalar.add(c);
    }
    sonuc[il.plaka] = parcalar;
  }
  return sonuc;
}();

/// Türkiye çerçevesine giren komşu ülkelerin kara parçaları (Türkiye hariç).
final List<List<Offset>> _komsular = [
  for (final u in dunyaUlkeleri)
    if (u.iso != '792')
      for (final h in u.halkalar)
        if (() {
          var a = false;
          for (var i = 0; i + 1 < h.length; i += 2) {
            if (h[i] > _bati - 3 && h[i] < _dogu + 3 && h[i + 1] > _guney - 3 && h[i + 1] < _kuzey + 3) a = true;
          }
          return a;
        }())
          [for (var i = 0; i + 1 < h.length; i += 2) _duz([h[i], h[i + 1]])],
];

/// Deniz ve komşu ülke adları (boylam, enlem).
const _denizler = [('KARADENİZ', 33.0, 41.85), ('AKDENİZ', 31.2, 35.95), ('EGE', 26.15, 37.6)];
const _komsuAdlari = [('SURİYE', 38.6, 36.05), ('IRAK', 43.6, 36.5), ('GÜRCİSTAN', 42.9, 41.95)];

class _Olcek {
  final double k, x0, y0;
  _Olcek(Size s)
      : k = min(s.width / ((_dogu - _bati) * _enlemKati), s.height / (_kuzey - _guney)),
        x0 = 0,
        y0 = 0;
  Offset uygula(Offset p) => Offset(x0 + p.dx * k, y0 + p.dy * k);
  Path yol(List<Offset> noktalar) => Path()..addPolygon(noktalar.map(uygula).toList(), true);
}

/// Haritaya eklenebilen ek katman işareti (G06). Depo, lojistik merkezi ve G07'de rakip şirketler buradan çizilir.
class HaritaIsareti {
  /// 0: kare (depo), 1: baklava (lojistik), 2: daire (rakip vb.).
  final int sekil;
  final Color renk;
  final Set<int> iller;
  const HaritaIsareti(this.iller, this.renk, {this.sekil = 0});
}

/// Açılmış ama henüz şube olmayan il.
const acikIlRengi = Color(0xFF2E86D1);

class HaritaPainter extends CustomPainter {
  final int? secili;
  final Set<int> subeli;

  /// Fabrikası olan iller (turuncu fabrika işareti).
  final Set<int> fabrikali;

  /// Ek işaretler (depo, lojistik merkezi, ileride rakipler).
  final List<HaritaIsareti> ekler;

  /// Doluysa iller 0-100 fırsat skoruna göre kırmızıdan yeşile boyanır.
  final Map<int, double>? firsat;

  /// Oyuncunun açtığı iller (ayrı renkte).
  final Set<int> acikIller;

  /// Yakınlaştırma durumu: işaretler ve yazılar ekranda hep aynı boyutta kalır.
  final TransformationController? donusum;
  HaritaPainter(
      {this.acikIller = const {}, this.secili, this.subeli = const {}, this.fabrikali = const {}, this.ekler = const [], this.firsat, this.donusum})
      : super(repaint: donusum);

  double get _yakin => max(1.0, donusum?.value.getMaxScaleOnAxis() ?? 1.0);

  /// [f]'yi [m] noktasında, yakınlaştırmadan etkilenmeyen boyutta çizer.
  void _sabit(Canvas c, Offset m, void Function(Offset) f) {
    c.save();
    c.translate(m.dx, m.dy);
    c.scale(1 / _yakin);
    f(Offset.zero);
    c.restore();
  }

  void _yaz(Canvas c, String metin, Offset orta, double boy, Color renk, {FontWeight agirlik = FontWeight.w700}) {
    final tp = TextPainter(
      text: TextSpan(text: metin, style: TextStyle(fontFamily: yaziTipi, color: renk, fontSize: boy, fontWeight: agirlik, shadows: const [Shadow(color: Colors.black54, blurRadius: 2)])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, orta - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  static Offset konum(Il il, Size s) => _Olcek(s).uygula(_duz([il.boylam, il.enlem]));

  /// Dokunulan noktadaki il (denizdeyse en yakını).
  static Il ilBul(Offset nokta, Size s) {
    final o = _Olcek(s);
    for (final il in iller) {
      for (final p in _bolgeler[il.plaka]!) {
        if (o.yol(p).contains(nokta)) return il;
      }
    }
    return iller.reduce((a, b) => (konum(a, s) - nokta).distance < (konum(b, s) - nokta).distance ? a : b);
  }

  @override
  void paint(Canvas c, Size s) {
    final o = _Olcek(s);
    final kara = Path()
      ..addPath(o.yol(_anadolu.map(_duz).toList()), Offset.zero)
      ..addPath(o.yol(_trakya.map(_duz).toList()), Offset.zero);

    // Deniz: ince enlem ve boylam ızgarası
    final izgara = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5 / _yakin
      ..color = const Color(0xFF8FB2FF).withValues(alpha: 0.07);
    for (var boylam = 26.0; boylam <= 45.0; boylam += 2) {
      c.drawLine(o.uygula(_duz([boylam, _kuzey])), o.uygula(_duz([boylam, _guney])), izgara);
    }
    for (var enlem = 36.0; enlem <= 42.0; enlem += 1) {
      c.drawLine(o.uygula(_duz([_bati, enlem])), o.uygula(_duz([_dogu, enlem])), izgara);
    }

    // Komşu ülkeler: soluk kara, Türkiye öne çıksın
    final komsuDolgu = Paint()..color = const Color(0xFF18214A);
    final komsuSinir = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6 / _yakin
      ..color = const Color(0xFF2C3870);
    for (final k in _komsular) {
      final y = o.yol(k);
      c.drawPath(y, komsuDolgu);
      c.drawPath(y, komsuSinir);
    }
    for (final (ad, b, e) in _denizler) {
      _sabit(c, o.uygula(_duz([b, e])), (m) => _yaz(c, ad, m, 9, const Color(0x668FB2FF), agirlik: FontWeight.w600));
    }
    for (final (ad, b, e) in _komsuAdlari) {
      _sabit(c, o.uygula(_duz([b, e])), (m) => _yaz(c, ad, m, 7.5, const Color(0x55FFFFFF), agirlik: FontWeight.w700));
    }

    // Kıyı parıltısı ve gölge
    c.drawPath(
        kara.shift(const Offset(0, 6)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c.drawPath(
        kara,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = mavi.withValues(alpha: 0.10)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));

    // İller
    final sinir = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0xFF0B1230).withValues(alpha: 0.9);
    final r = kara.getBounds();
    for (final il in iller) {
      final bende = subeli.contains(il.plaka);
      final sec = il.plaka == secili;
      final m = konum(il, s);
      // Doğuya ve güneye gittikçe hafifçe değişen ton: kabartma hissi
      final ton = Color.lerp(const Color(0xFF2C3D76), const Color(0xFF3A3F7E), ((m.dx - r.left) / r.width).clamp(0.0, 1.0))!;
      final skor = firsat?[il.plaka];
      final renk = skor != null
          ? _firsatRengi(skor)
          : bende
              ? Color.lerp(yesil, const Color(0xFF1C8F6A), 0.35)!
              : Color.lerp(acikIller.contains(il.plaka) ? acikIlRengi : ton, Colors.white, (il.plaka * 37 % 10) / 160)!;
      for (final p in _bolgeler[il.plaka]!) {
        final yol = o.yol(p);
        if (sec) {
          c.drawPath(
              yol,
              Paint()
                ..color = altin.withValues(alpha: 0.7)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
        }
        c.drawPath(yol, Paint()..color = sec ? altin : renk);
        c.drawPath(yol, sinir);
      }
    }

    // Soldan üstten gelen ışık
    c.save();
    c.clipPath(kara);
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent, Colors.black.withValues(alpha: 0.18)],
          ).createShader(r));
    c.restore();

    // Göller
    for (final g in _goller) {
      c.drawPath(o.yol(g.map(_duz).toList()), Paint()..color = const Color(0xFF14244C));
    }

    // Kıyı çizgisi
    c.drawPath(
        kara,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = const Color(0xFFA9C4FF).withValues(alpha: 0.5));

    // İl adları: yakınlaştıkça önce plaka, sonra ad görünür
    if (_yakin >= 2.2) {
      for (final il in iller) {
        final m = konum(il, s);
        if (il.plaka == secili) continue;
        _sabit(c, m, (_) => _yaz(c, _yakin >= 3.6 ? il.ad : '${il.plaka}', Offset.zero, _yakin >= 3.6 ? 9.5 : 9, Colors.white.withValues(alpha: 0.82)));
      }
    }

    // Fabrika işaretleri: testere dişi çatılı küçük bina
    for (final p in fabrikali) {
      final m = konum(ilBul_(p), s);
      _sabit(c, m + (subeli.contains(p) ? Offset(9 / _yakin, 2 / _yakin) : Offset.zero), (z) => _fabrikaIsareti(c, z));
    }

    // Ek katmanlar: depo, lojistik merkezi, rakipler
    for (final k in ekler) {
      for (final p in k.iller) {
        final a = k.sekil == 0 ? const Offset(-9, 5) : (k.sekil == 1 ? const Offset(9, 5) : const Offset(0, 10));
        _sabit(c, konum(ilBul_(p), s) + a / _yakin, (z) => _kucukIsaret(c, z, k.renk, k.sekil));
      }
    }

    // Şube iğneleri
    for (final p in subeli) {
      if (p == secili) continue;
      _sabit(c, konum(ilBul_(p), s), (z) => _igne(c, z, yesil));
    }

    if (secili != null) {
      final il = ilBul_(secili!);
      final m = konum(il, s);
      _sabit(c, m, (z) => _igne(c, z, altin));
      final tp = TextPainter(
        text: TextSpan(
            text: il.ad, style: const TextStyle(fontFamily: yaziTipi, color: yazi1, fontSize: 11, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      // Kutu ekran ölçüsünde çizilir; yatayda haritanın dışına taşmaz.
      final yarim = (tp.width / 2 + 10) / _yakin;
      final x = (m.dx.clamp(yarim, max(yarim, s.width - yarim)) - m.dx) * _yakin;
      final asagi = m.dy < 44 / _yakin;
      c.save();
      c.translate(m.dx, m.dy);
      c.scale(1 / _yakin);
      final y = asagi ? 16.0 : -32.0;
      final kutu = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: tp.width + 16, height: tp.height + 8), const Radius.circular(8));
      c.drawRRect(
          kutu.shift(const Offset(0, 2)),
          Paint()
            ..color = Colors.black54
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      c.drawRRect(kutu, Paint()..color = Colors.white);
      tp.paint(c, Offset(x - tp.width / 2, y - tp.height / 2));
      c.restore();
      tp.dispose();
    }
  }

  /// Fırsat skoru renkleri: zayıf kırmızı, orta sarı, kârlı yeşil.
  static Color _firsatRengi(double skor) {
    final t = ((skor - 20) / 70).clamp(0.0, 1.0);
    return t < 0.5 ? Color.lerp(const Color(0xFFB4413C), const Color(0xFFC9A227), t * 2)! : Color.lerp(const Color(0xFFC9A227), const Color(0xFF1F9D6B), (t - 0.5) * 2)!;
  }

  static Color firsatRengi(double skor) => _firsatRengi(skor);

  void _kucukIsaret(Canvas c, Offset m, Color renk, int sekil) {
    final dolgu = Paint()..color = renk;
    final cerceve = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white;
    switch (sekil) {
      case 0:
        final r = Rect.fromCenter(center: m, width: 8, height: 8);
        c.drawRect(r, dolgu);
        c.drawRect(r, cerceve);
      case 1:
        final y = Path()
          ..moveTo(m.dx, m.dy - 5)
          ..lineTo(m.dx + 5, m.dy)
          ..lineTo(m.dx, m.dy + 5)
          ..lineTo(m.dx - 5, m.dy)
          ..close();
        c.drawPath(y, dolgu);
        c.drawPath(y, cerceve);
      default:
        c.drawCircle(m, 4, dolgu);
        c.drawCircle(m, 4, cerceve);
    }
  }

  void _fabrikaIsareti(Canvas c, Offset m) {
    final g = Rect.fromCenter(center: m - const Offset(0, 4), width: 13, height: 8);
    c.drawRRect(RRect.fromRectAndRadius(g.inflate(1.6).shift(const Offset(0, 1.5)), const Radius.circular(2)), Paint()..color = Colors.black54);
    final cati = Path()
      ..moveTo(g.left, g.top)
      ..lineTo(g.left, g.top - 3)
      ..lineTo(g.left + 4.3, g.top)
      ..lineTo(g.left + 4.3, g.top - 3)
      ..lineTo(g.left + 8.6, g.top)
      ..lineTo(g.right, g.top - 3)
      ..lineTo(g.right, g.top)
      ..close();
    c.drawPath(cati, Paint()..color = turuncu);
    c.drawRect(g, Paint()..color = turuncu);
    c.drawRect(Rect.fromLTWH(g.right - 3, g.top - 7, 2, 5), Paint()..color = turuncu);
    c.drawRect(g, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white);
  }

  /// Damla biçiminde konum iğnesi; ucu [m] noktasında.
  void _igne(Canvas c, Offset m, Color renk) {
    c.drawOval(Rect.fromCenter(center: m, width: 8, height: 3), Paint()..color = Colors.black45);
    final bas = m - const Offset(0, 13);
    final yol = Path()
      ..moveTo(m.dx, m.dy)
      ..quadraticBezierTo(m.dx - 7, bas.dy + 4, m.dx - 6.5, bas.dy)
      ..arcToPoint(Offset(m.dx + 6.5, bas.dy), radius: const Radius.circular(6.5))
      ..quadraticBezierTo(m.dx + 7, bas.dy + 4, m.dx, m.dy)
      ..close();
    c.drawPath(
        yol.shift(const Offset(0, 1.5)),
        Paint()
          ..color = Colors.black54
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    c.drawPath(yol, Paint()..color = renk);
    c.drawPath(
        yol,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white);
    c.drawCircle(bas, 2.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(HaritaPainter o) =>
      o.secili != secili ||
      o.subeli.length != subeli.length ||
      o.fabrikali.length != fabrikali.length ||
      !identical(o.firsat, firsat) ||
      !identical(o.donusum, donusum) ||
      o.acikIller.length != acikIller.length ||
      o.ekler.length != ekler.length ||
      [for (final k in o.ekler) k.iller.length].toString() != [for (final k in ekler) k.iller.length].toString();
}

Il ilBul_(int plaka) => ilBul(plaka);

/// Dokunulan ili seçen Türkiye haritası.
class TurkiyeHaritasi extends StatefulWidget {
  final int? secili;
  final Set<int> subeli, fabrikali;
  final List<HaritaIsareti> ekler;
  final Map<int, double>? firsat;
  final ValueChanged<Il> onSec;
  final Set<int> acikIller;
  const TurkiyeHaritasi(
      {super.key, this.acikIller = const {}, this.secili, this.subeli = const {}, this.fabrikali = const {}, this.ekler = const [], this.firsat, required this.onSec});

  @override
  State<TurkiyeHaritasi> createState() => _TurkiyeHaritasiState();
}

class _TurkiyeHaritasiState extends State<TurkiyeHaritasi> {
  static const _enCok = 6.0;
  final _donusum = TransformationController();
  Size _boyut = Size.zero;

  double get _olcek => _donusum.value.getMaxScaleOnAxis();

  @override
  void dispose() {
    _donusum.dispose();
    super.dispose();
  }

  /// Haritanın ortasını koruyarak yakınlaştırır ya da uzaklaştırır.
  void _yakinlas(double kat) {
    final yeni = (_olcek * kat).clamp(1.0, _enCok);
    final orta = _boyut.center(Offset.zero);
    final nokta = _donusum.toScene(orta);
    double sinirla(double v, double boy) => v.clamp(boy * (1 - yeni), 0.0);
    setState(() => _donusum.value = Matrix4.identity()
      ..setEntry(0, 0, yeni)
      ..setEntry(1, 1, yeni)
      ..setEntry(0, 3, sinirla(orta.dx - nokta.dx * yeni, _boyut.width))
      ..setEntry(1, 3, sinirla(orta.dy - nokta.dy * yeni, _boyut.height)));
  }

  Widget _dugme(IconData ikon, String ad, double kat) => IconButton.filledTonal(
        visualDensity: VisualDensity.compact,
        tooltip: ad,
        onPressed: () => _yakinlas(kat),
        icon: Icon(ikon),
      );

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const RadialGradient(
            center: Alignment(-0.2, -0.4),
            radius: 1.3,
            colors: [Color(0xFF13285A), Color(0xFF0A1330), Color(0xFF070D22)],
          ),
          border: Border.all(color: cizgi),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 8))],
        ),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Column(children: [
          AspectRatio(
            aspectRatio: haritaOrani,
            child: LayoutBuilder(builder: (context, b) {
              final s = _boyut = Size(b.maxWidth, b.maxHeight);
              return Semantics(
                label: 'Türkiye haritası. Bir ile dokun.',
                child: ClipRect(
                  child: InteractiveViewer(
                    transformationController: _donusum,
                    maxScale: _enCok,
                    // Yakınlaştırılmamışken sayfa kaydırması haritaya takılmasın.
                    panEnabled: _olcek > 1.01,
                    onInteractionEnd: (_) => setState(() {}),
                    child: GestureDetector(
                      onTapUp: (d) => widget.onSec(HaritaPainter.ilBul(d.localPosition, s)),
                      child: CustomPaint(
                          size: s,
                          painter: HaritaPainter(donusum: _donusum, acikIller: widget.acikIller, secili: widget.secili, subeli: widget.subeli, fabrikali: widget.fabrikali, ekler: widget.ekler, firsat: widget.firsat)),
                    ),
                  ),
                ),
              );
            }),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _dugme(Icons.remove_rounded, 'Uzaklaştır', 1 / 1.6),
            const SizedBox(width: 8),
            _dugme(Icons.add_rounded, 'Yakınlaştır', 1.6),
          ]),
        ]),
      );
}
