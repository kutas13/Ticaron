// Ülke haritası: gerçek il (Türkiye) sınırları ve Almanya şehir bölgeleri, komşu ülkeler, denizler.
//
// Sınırlar lib/sinir_verisi.dart'tan gelir (Natural Earth, kamu malı). Hangi ülkenin çizileceğini
// [ulkeBaglami] belirler; aynı çizici Türkiye ve Almanya için çalışır.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'sinir_verisi.dart';
import 'theme.dart';
import 'ulke.dart';

/// Bir ülke haritasının hazırlanmış verisi (harita biriminde: x = boylam·enlemKatı, y = kuzeyden uzaklık).
class _Harita {
  final double bati, kuzey, dogu, guney, enlemKati;
  final Map<int, List<List<Offset>>> bolgeler = {};
  final Map<int, Offset> etiket = {};
  late final List<List<Offset>> sinir, komsular, goller;

  /// Çizim sırası: büyük bölgeler önce, küçükler (Berlin, Bremen...) üstte kalsın.
  late final List<int> sira;
  final List<(String, double, double)> denizler, komsuAdlari;

  /// Bölge adlarının görüneceği en düşük yakınlaştırma.
  final double adYakinligi;

  _Harita(this.bati, this.kuzey, this.dogu, this.guney, Map<int, (List<List<double>>, double, double)> veri, List<List<double>> dis,
      List<List<double>> komsu,
      {required this.denizler, required this.komsuAdlari, required this.adYakinligi, List<List<List<double>>> goller = const []})
      : enlemKati = cos((kuzey + guney) / 2 * pi / 180) {
    List<Offset> halka(List<double> h) => [for (var i = 0; i + 1 < h.length; i += 2) duz(h[i], h[i + 1])];
    final alan = <int, double>{};
    for (final e in veri.entries) {
      bolgeler[e.key] = [for (final h in e.value.$1) halka(h)];
      etiket[e.key] = duz(e.value.$2, e.value.$3);
      var a = 0.0;
      for (final p in bolgeler[e.key]!) {
        final r = _sinirKutusu(p);
        a += r.width * r.height;
      }
      alan[e.key] = a;
    }
    sinir = [for (final h in dis) halka(h)];
    komsular = [for (final h in komsu) halka(h)];
    this.goller = [for (final g in goller) g.map((p) => duz(p[0], p[1])).toList()];
    sira = alan.keys.toList()..sort((a, b) => alan[b]!.compareTo(alan[a]!));
  }

  double get oran => (dogu - bati) * enlemKati / (kuzey - guney);
  Offset duz(double boylam, double enlem) => Offset((boylam - bati) * enlemKati, kuzey - enlem);
}

Rect _sinirKutusu(List<Offset> p) {
  var (l, t, r, b) = (double.infinity, double.infinity, -double.infinity, -double.infinity);
  for (final o in p) {
    l = min(l, o.dx);
    t = min(t, o.dy);
    r = max(r, o.dx);
    b = max(b, o.dy);
  }
  return Rect.fromLTRB(l, t, r, b);
}

final _turkiye = _Harita(25.5, 42.55, 45.0, 35.75, turkiyeBolgeleri, turkiyeSiniri, turkiyeKomsulari,
    denizler: const [('KARADENİZ', 34.5, 42.3), ('AKDENİZ', 31.4, 35.95), ('EGE', 25.95, 38.6)],
    komsuAdlari: const [('SURİYE', 38.6, 36.15), ('IRAK', 43.7, 36.75), ('GÜRCİSTAN', 43.0, 41.95), ('BULGARİSTAN', 27.0, 42.25), ('YUNANİSTAN', 26.25, 41.45)],
    adYakinligi: 3.2,
    goller: const [
      [[42.3, 38.75], [42.55, 38.95], [43.0, 38.95], [43.35, 38.78], [43.4, 38.55], [43.05, 38.42], [42.75, 38.52], [42.45, 38.45], [42.3, 38.6]],
      [[33.3, 39.0], [33.45, 39.05], [33.55, 38.85], [33.5, 38.6], [33.35, 38.62], [33.25, 38.8]],
      [[31.45, 37.85], [31.6, 37.85], [31.55, 37.6], [31.4, 37.65]],
    ]);

final _almanya = _Harita(5.5, 55.15, 15.5, 47.15, almanyaBolgeleri, almanyaSiniri, almanyaKomsulari,
    denizler: const [('KUZEY DENİZİ', 7.0, 54.75), ('BALTIK', 12.6, 54.85)],
    komsuAdlari: const [('DANİMARKA', 9.6, 55.05), ('HOLLANDA', 5.95, 52.6), ('BELÇİKA', 5.85, 50.45), ('FRANSA', 6.6, 48.3), ('İSVİÇRE', 8.3, 47.35), ('AVUSTURYA', 13.4, 47.5), ('ÇEKYA', 14.3, 49.8), ('POLONYA', 15.25, 52.3)],
    adYakinligi: 1.6);

_Harita get _aktif => ulkeBaglami == 'DE' ? _almanya : _turkiye;

/// İşlenen ülkenin haritasının en/boy oranı.
double get haritaOrani => _aktif.oran;

class _Olcek {
  final _Harita h;
  final double k;
  _Olcek(Size s, this.h) : k = min(s.width / ((h.dogu - h.bati) * h.enlemKati), s.height / (h.kuzey - h.guney));
  Offset uygula(Offset p) => p * k;
  Offset cografi(double boylam, double enlem) => uygula(h.duz(boylam, enlem));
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
      : _ulke = ulkeBaglami,
        super(repaint: donusum);

  final String _ulke;

  double get _yakin => max(1.0, donusum?.value.getMaxScaleOnAxis() ?? 1.0);

  /// [f]'yi [m] noktasında, yakınlaştırmadan etkilenmeyen boyutta çizer.
  void _sabit(Canvas c, Offset m, void Function(Offset) f) {
    c.save();
    c.translate(m.dx, m.dy);
    c.scale(1 / _yakin);
    f(Offset.zero);
    c.restore();
  }

  void _yaz(Canvas c, String metin, Offset orta, double boy, Color renk, {FontWeight agirlik = FontWeight.w700, double aralik = 0}) {
    final tp = TextPainter(
      text: TextSpan(
          text: metin,
          style: TextStyle(
              fontFamily: yaziTipi,
              color: renk,
              fontSize: boy,
              fontWeight: agirlik,
              letterSpacing: aralik,
              shadows: const [Shadow(color: Colors.black87, blurRadius: 3)])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, orta - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  /// Bölgenin ekrandaki işaret noktası (bölgenin içinde kalan etiket noktası).
  static Offset konum(Il il, Size s) {
    final h = _aktif, o = _Olcek(s, h);
    final e = h.etiket[il.plaka];
    return e != null ? o.uygula(e) : o.cografi(il.boylam, il.enlem);
  }

  /// Dokunulan noktadaki bölge (denizdeyse en yakını).
  static Il ilBul(Offset nokta, Size s) {
    final h = _aktif, o = _Olcek(s, h);
    for (final p in h.sira.reversed) {
      for (final c in h.bolgeler[p]!) {
        if (o.yol(c).contains(nokta)) return ilBul_(p);
      }
    }
    return iller.reduce((a, b) => (konum(a, s) - nokta).distance < (konum(b, s) - nokta).distance ? a : b);
  }

  /// Bölgenin temel rengi: koyu lacivert, bölge koduna göre hafif ton farkı (harita düz görünmesin).
  static Color _ton(int p) {
    final t = ((p * 2654435761) % 1000) / 1000;
    return Color.lerp(const Color(0xFF2A3A72), const Color(0xFF34407F), t)!;
  }

  @override
  void paint(Canvas c, Size s) {
    final h = _aktif, o = _Olcek(s, h);
    final kara = Path();
    for (final p in h.sinir) {
      kara.addPath(o.yol(p), Offset.zero);
    }

    // Deniz: ince enlem ve boylam ızgarası
    final izgara = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5 / _yakin
      ..color = const Color(0xFF8FB2FF).withValues(alpha: 0.06);
    for (var boylam = h.bati.ceilToDouble(); boylam <= h.dogu; boylam += 1) {
      c.drawLine(o.cografi(boylam, h.kuzey), o.cografi(boylam, h.guney), izgara);
    }
    for (var enlem = h.guney.ceilToDouble(); enlem <= h.kuzey; enlem += 1) {
      c.drawLine(o.cografi(h.bati, enlem), o.cografi(h.dogu, enlem), izgara);
    }

    // Komşu ülkeler: soluk kara, asıl ülke öne çıksın
    final komsuDolgu = Paint()..color = const Color(0xFF151D42);
    final komsuSinir = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7 / _yakin
      ..color = const Color(0xFF29346A);
    for (final k in h.komsular) {
      final y = o.yol(k);
      c.drawPath(y, komsuDolgu);
      c.drawPath(y, komsuSinir);
    }
    for (final (ad, b, e) in h.denizler) {
      _sabit(c, o.cografi(b, e), (m) => _yaz(c, ad, m, 9, const Color(0x668FB2FF), agirlik: FontWeight.w600, aralik: 2));
    }
    for (final (ad, b, e) in h.komsuAdlari) {
      _sabit(c, o.cografi(b, e), (m) => _yaz(c, ad, m, 7.5, const Color(0x4DFFFFFF), agirlik: FontWeight.w700, aralik: 1));
    }

    // Ülke gölgesi ve kıyı parıltısı: harita kâğıttan kalkmış gibi dursun
    c.drawPath(
        kara.shift(const Offset(0, 5)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawPath(
        kara,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = mavi.withValues(alpha: 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));

    // Bölgeler
    final sinir = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7 / _yakin
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFB9CCFF).withValues(alpha: 0.22);
    final r = kara.getBounds();
    Path? secYolu;
    for (final p in h.sira) {
      final bende = subeli.contains(p);
      final skor = firsat?[p];
      final renk = skor != null
          ? _firsatRengi(skor)
          : bende
              ? const Color(0xFF1E9C72)
              : acikIller.contains(p)
                  ? acikIlRengi
                  : _ton(p);
      final yol = Path();
      for (final parca in h.bolgeler[p]!) {
        yol.addPath(o.yol(parca), Offset.zero);
      }
      if (p == secili) secYolu = yol;
      c.drawPath(yol, Paint()..color = renk);
      c.drawPath(yol, sinir);
    }

    // Üstten gelen yumuşak ışık
    c.save();
    c.clipPath(kara);
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white.withValues(alpha: 0.12), Colors.transparent, Colors.black.withValues(alpha: 0.2)],
          ).createShader(r));
    c.restore();

    // Göller
    for (final g in h.goller) {
      c.drawPath(o.yol(g), Paint()..color = const Color(0xFF13234B));
    }

    // Seçili bölge: altın dolgu, parıltı ve kalın kenar; komşularının üstünde durur
    if (secYolu != null) {
      c.drawPath(
          secYolu.shift(Offset(0, 2 / _yakin)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      c.drawPath(
          secYolu,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD873), Color(0xFFE0A526)])
                .createShader(secYolu.getBounds()));
      c.drawPath(
          secYolu,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 / _yakin
            ..color = Colors.white);
    }

    // Kıyı ve kara sınırı çizgisi
    c.drawPath(
        kara,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / _yakin
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFFBFD3FF).withValues(alpha: 0.6));

    // Bölge adları: yakınlaştıkça önce kod (Türkiye'de plaka), sonra ad görünür
    final tr = ulkeBaglami != 'DE';
    if (_yakin >= (tr ? 2.2 : 1.0)) {
      for (final p in h.sira) {
        if (p == secili) continue;
        final il = ilBul_(p);
        final adli = _yakin >= h.adYakinligi;
        if (!tr && !adli && il.ad.length > 9) continue;
        _sabit(c, konum(il, s), (_) => _yaz(c, adli || !tr ? il.ad : '$p', Offset.zero, tr ? 9 : 8.5, Colors.white.withValues(alpha: 0.85)));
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
            text: il.ad, style: const TextStyle(fontFamily: yaziTipi, color: Color(0xFF0B1230), fontSize: 11, fontWeight: FontWeight.w800)),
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
      o._ulke != _ulke ||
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
                label: ulkeBaglami == 'DE' ? 'Almanya haritası. Bir şehre dokun.' : 'Türkiye haritası. Bir ile dokun.',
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
