// Tasarım sistemi: renkler, yazı, cam kartlar, butonlar, logo ve ortak parçalar.
import 'dart:math';

import 'package:flutter/material.dart';

const yaziTipi = 'Jakarta';

// --- Renkler ---
const zemin = Color(0xFF070B18);
const zemin2 = Color(0xFF0C1229);
const kart = Color(0xFF111832);
const kartAcik = Color(0xFF1A2342);
const cizgi = Color(0x1AFFFFFF);
const ana = Color(0xFF6C7CFF);
const mor = Color(0xFF9466FF);
const mavi = Color(0xFF38BDF8);
const altin = Color(0xFFFFC857);
const turuncu = Color(0xFFFF8A3D);
const yesil = Color(0xFF2FE0A0);
const kirmizi = Color(0xFFFF5D73);
const soluk = Color(0xFF8E98BE);
const yazi1 = Color(0xFFF4F6FF);

const anaGecis = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7C8DFF), Color(0xFF7B55F5)]);
const altinGecis = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFDE8A), Color(0xFFFFA63D)]);

/// Rakamların sabit genişlikte durması için (sayaçlar titremesin).
const rakam = [FontFeature.tabularFigures()];

const zeminGecisi = BoxDecoration(color: zemin);

// --- Arka plan ---

/// Koyu zemin üzerinde yumuşak renk parıltıları.
class Arkaplan extends StatelessWidget {
  final Widget child;
  const Arkaplan({super.key, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _AuroraPainter(), child: child);
}

class _AuroraPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [zemin2, zemin])
              .createShader(Offset.zero & s));
    void isik(Offset m, double r, Color renk) => c.drawCircle(
        m,
        r,
        Paint()
          ..shader = RadialGradient(colors: [renk, renk.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: m, radius: r)));
    isik(Offset(s.width * 0.05, -s.height * 0.02), s.width * 0.9, ana.withValues(alpha: 0.22));
    isik(Offset(s.width * 1.0, s.height * 0.18), s.width * 0.7, mor.withValues(alpha: 0.16));
    isik(Offset(s.width * 0.2, s.height * 1.02), s.width * 0.9, const Color(0xFF14B8A6).withValues(alpha: 0.10));
  }

  @override
  bool shouldRepaint(_AuroraPainter o) => false;
}

// --- Şirket amblemi ---

const logoIkonlari = [
  Icons.rocket_launch_rounded,
  Icons.diamond_rounded,
  Icons.bolt_rounded,
  Icons.apartment_rounded,
  Icons.star_rounded,
  Icons.local_fire_department_rounded,
  Icons.public_rounded,
  Icons.eco_rounded,
];

const logoRenkleri = [
  [Color(0xFFFFD66B), Color(0xFFFF7A2F)],
  [Color(0xFF5FD8FF), Color(0xFF3B5BF6)],
  [Color(0xFFFF8CC0), Color(0xFFD6247A)],
  [Color(0xFF7CF0B5), Color(0xFF0E9F6E)],
  [Color(0xFFC2A8FF), Color(0xFF6D3BEB)],
  [Color(0xFFFF9C8A), Color(0xFFE02D3C)],
  [Color(0xFF7AF5E5), Color(0xFF0E8FA8)],
  [Color(0xFFE2F57A), Color(0xFF4F9A12)],
];

/// Şirket amblemi. logo = ikon + 8 * renk.
class Amblem extends StatelessWidget {
  final int logo;
  final double boyut;
  const Amblem(this.logo, {super.key, this.boyut = 48});

  @override
  Widget build(BuildContext context) {
    final renk = logoRenkleri[(logo ~/ 8) % logoRenkleri.length];
    final r = BorderRadius.circular(boyut * 0.3);
    return Container(
      width: boyut,
      height: boyut,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renk),
        boxShadow: [BoxShadow(color: renk[1].withValues(alpha: 0.45), blurRadius: boyut * 0.35, offset: Offset(0, boyut * 0.12))],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: max(1, boyut * 0.02)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0), Colors.black.withValues(alpha: 0.12)],
          stops: const [0, 0.5, 1],
        ),
      ),
      child: Icon(logoIkonlari[logo % 8],
          color: Colors.white,
          size: boyut * 0.54,
          shadows: [Shadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: boyut * 0.08, offset: Offset(0, boyut * 0.03))]),
    );
  }
}

// --- Ticaron logosu ---

/// Ticaron marka işareti: yükselen sütunlar ve ok.
class TicaronLogo extends StatelessWidget {
  final double boyut;
  const TicaronLogo({super.key, this.boyut = 96});

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: boyut, height: boyut, child: CustomPaint(painter: TicaronLogoPainter()));
}

class TicaronLogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.width;
    final kutu = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(k * 0.28));
    c.drawRRect(
        kutu.shift(Offset(0, k * 0.08)),
        Paint()
          ..color = const Color(0xFFFF8A3D).withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, k * 0.12));
    c.drawRRect(
        kutu,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFDB7A), Color(0xFFFF9440), Color(0xFFF2506E)],
            stops: [0, 0.55, 1],
          ).createShader(Offset.zero & s));
    // Üst parlaklık
    c.save();
    c.clipRRect(kutu);
    c.drawOval(
        Rect.fromLTWH(-k * 0.3, -k * 0.62, k * 1.6, k * 1.05),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, k, k * 0.45)));
    c.restore();

    // T harfi: yatay çubuk ve yükselen sütunlar
    final beyaz = Paint()..color = Colors.white;
    final golge = Paint()
      ..color = const Color(0xFF8A2A1A).withValues(alpha: 0.28)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, k * 0.02);
    void cubuk(Rect r, Paint p) => c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(k * 0.045)), p);
    final parcalar = [
      Rect.fromLTWH(k * 0.22, k * 0.24, k * 0.56, k * 0.13), // T'nin üstü
      Rect.fromLTWH(k * 0.435, k * 0.40, k * 0.13, k * 0.38), // T'nin gövdesi
      Rect.fromLTWH(k * 0.255, k * 0.60, k * 0.11, k * 0.18), // sol sütun
      Rect.fromLTWH(k * 0.635, k * 0.50, k * 0.11, k * 0.28), // sağ sütun
    ];
    for (final r in parcalar) {
      cubuk(r.shift(Offset(0, k * 0.025)), golge);
    }
    for (final r in parcalar) {
      cubuk(r, beyaz);
    }
  }

  @override
  bool shouldRepaint(TicaronLogoPainter o) => false;
}

/// "TİCARON" yazısı.
class TicaronYazisi extends StatelessWidget {
  final double boyut;
  const TicaronYazisi({super.key, this.boyut = 44});

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFFFE2A8)],
        ).createShader(r),
        child: Text('TİCARON',
            style: TextStyle(
                fontFamily: yaziTipi,
                fontSize: boyut,
                fontWeight: FontWeight.w800,
                letterSpacing: boyut * 0.16,
                color: Colors.white,
                height: 1)),
      );
}

// --- Butonlar ---

/// Ana eylem butonu: parlak geçişli, basınca hafifçe küçülür.
class OyunButonu extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color renk;
  final double yukseklik;
  final IconData? ikon;
  const OyunButonu({super.key, required this.child, required this.onTap, this.renk = ana, this.yukseklik = 54, this.ikon});

  @override
  State<OyunButonu> createState() => _OyunButonuState();
}

class _OyunButonuState extends State<OyunButonu> {
  bool basili = false;

  @override
  Widget build(BuildContext context) {
    final acik = widget.onTap != null;
    final renk = widget.renk;
    final r = BorderRadius.circular(min(16, widget.yukseklik * 0.32));
    final altinMi = renk == altin;
    final yaziRengi = !acik ? soluk : (altinMi ? const Color(0xFF3A2200) : Colors.white);
    return Semantics(
      button: true,
      enabled: acik,
      child: GestureDetector(
        onTapDown: (_) => setState(() => basili = true),
        onTapCancel: () => setState(() => basili = false),
        onTapUp: (_) => setState(() => basili = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: basili && acik ? 0.96 : 1,
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: widget.yukseklik,
            decoration: BoxDecoration(
              borderRadius: r,
              color: acik ? null : Colors.white.withValues(alpha: 0.05),
              gradient: !acik
                  ? null
                  : renk == ana
                      ? anaGecis
                      : altinMi
                          ? altinGecis
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color.lerp(renk, Colors.white, 0.18)!, Color.lerp(renk, Colors.black, 0.12)!],
                            ),
              border: Border.all(color: Colors.white.withValues(alpha: acik ? 0.0 : 0.06)),
              boxShadow: acik
                  ? [
                      BoxShadow(
                          color: (renk == ana ? const Color(0xFF6A5CFF) : renk).withValues(alpha: basili ? 0.3 : 0.42),
                          blurRadius: basili ? 10 : 20,
                          offset: Offset(0, basili ? 3 : 7)),
                    ]
                  : null,
            ),
            foregroundDecoration: acik
                ? BoxDecoration(
                    borderRadius: r,
                    border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.35))),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)],
                      stops: const [0, 0.55],
                    ),
                  )
                : null,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontFamily: yaziTipi,
                color: yaziRengi,
                fontWeight: FontWeight.w800,
                fontSize: widget.yukseklik < 46 ? 13.5 : 15,
                letterSpacing: 0.3,
                fontFeatures: rakam,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.ikon != null) ...[
                    Icon(widget.ikon, size: 19, color: yaziRengi),
                    const SizedBox(width: 8),
                  ],
                  widget.child,
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- Kartlar ---

/// Cam görünümlü kart. kenar verilirse o renkte ince çerçeve ve hafif parıltı olur.
class Kutu extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? renk;
  final Color? kenar;
  const Kutu({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.renk, this.kenar});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(22);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        color: renk,
        gradient: renk != null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(kart, kenar ?? Colors.white, kenar == null ? 0.035 : 0.10)!,
                  kart.withValues(alpha: 0.92),
                ],
              ),
        boxShadow: [
          if (kenar != null) BoxShadow(color: kenar!.withValues(alpha: 0.18), blurRadius: 24, spreadRadius: -4),
          const BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: kenar?.withValues(alpha: 0.55) ?? cizgi),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Renkli, yuvarlak köşeli kare içinde ikon.
class Simge extends StatelessWidget {
  final IconData ikon;
  final Color renk;
  final double boyut;
  const Simge(this.ikon, {super.key, this.renk = ana, this.boyut = 40});

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(boyut * 0.32),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [renk.withValues(alpha: 0.30), renk.withValues(alpha: 0.10)],
          ),
          border: Border.all(color: renk.withValues(alpha: 0.30)),
        ),
        child: Icon(ikon, color: Color.lerp(renk, Colors.white, 0.15), size: boyut * 0.52),
      );
}

/// Emoji ikonu renkli kare içinde gösterir (meslekler, sektörler).
class EmojiSimge extends StatelessWidget {
  final String emoji;
  final Color renk;
  final double boyut;
  const EmojiSimge(this.emoji, {super.key, this.renk = ana, this.boyut = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(boyut * 0.32),
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.4),
            radius: 1.1,
            colors: [renk.withValues(alpha: 0.38), renk.withValues(alpha: 0.10)],
          ),
          border: Border.all(color: renk.withValues(alpha: 0.32)),
        ),
        child: Text(emoji, style: TextStyle(fontSize: boyut * 0.5, height: 1.1)),
      );
}

/// İkonlu kart başlığı.
class Baslik extends StatelessWidget {
  final IconData ikon;
  final String yazi;
  final String? alt;
  final Color renk;
  final Widget? sag;
  const Baslik(this.ikon, this.yazi, {super.key, this.renk = ana, this.sag, this.alt});

  @override
  Widget build(BuildContext context) => Row(children: [
        Simge(ikon, renk: renk, boyut: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(yazi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, letterSpacing: -0.1)),
            if (alt != null) Text(alt!, style: const TextStyle(color: soluk, fontSize: 12)),
          ]),
        ),
        ?sag,
      ]);
}

/// Bölüm başlığı (kartların üstünde).
class Bolum extends StatelessWidget {
  final String yazi;
  final String? alt;
  final Widget? sag;
  const Bolum(this.yazi, {super.key, this.alt, this.sag});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(yazi, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
              if (alt != null) ...[
                const SizedBox(height: 2),
                Text(alt!, style: const TextStyle(color: soluk, fontSize: 12.5)),
              ],
            ]),
          ),
          ?sag,
        ]),
      );
}

/// Küçük renkli etiket.
class Cip extends StatelessWidget {
  final String yazi;
  final Color renk;
  final IconData? ikon;
  const Cip(this.yazi, {super.key, this.renk = ana, this.ikon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: renk.withValues(alpha: 0.25)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (ikon != null) ...[Icon(ikon, size: 13, color: renk), const SizedBox(width: 4)],
          Flexible(
            child: Text(yazi,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Color.lerp(renk, Colors.white, 0.2), fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: rakam)),
          ),
        ]),
      );
}

/// Parlayan geçişli ilerleme çubuğu.
class Ilerleme extends StatelessWidget {
  final double oran;
  final Color renk;
  final double kalinlik;
  const Ilerleme(this.oran, {super.key, this.renk = ana, this.kalinlik = 8});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, b) {
          final o = oran.clamp(0.0, 1.0);
          return Container(
            height: kalinlik,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(kalinlik)),
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              width: b.maxWidth * o,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(kalinlik),
                gradient: LinearGradient(colors: [Color.lerp(renk, Colors.white, 0.1)!, Color.lerp(renk, Colors.white, 0.35)!]),
                boxShadow: [if (o > 0.02) BoxShadow(color: renk.withValues(alpha: 0.5), blurRadius: 8)],
              ),
            ),
          );
        },
      );
}

/// Para değişince yumuşakça sayan yazı.
class SayanYazi extends StatefulWidget {
  final double deger;
  final String Function(double) bicim;
  final TextStyle stil;
  const SayanYazi(this.deger, {super.key, required this.bicim, required this.stil});

  @override
  State<SayanYazi> createState() => _SayanYaziState();
}

class _SayanYaziState extends State<SayanYazi> {
  late double _eski = widget.deger;

  @override
  void didUpdateWidget(SayanYazi o) {
    super.didUpdateWidget(o);
    _eski = o.deger;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: _eski, end: widget.deger),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(widget.bicim(v), style: widget.stil.copyWith(fontFeatures: rakam)),
      );
}

// --- Alt menü ---

class MenuOgesi {
  final IconData ikon, secikIkon;
  final String ad;
  const MenuOgesi(this.ikon, this.secikIkon, this.ad);
}

/// Yüzen cam alt menü; seçili sekmenin arkasında kayan ışıklı hap.
class AltMenu extends StatelessWidget {
  final List<MenuOgesi> ogeler;
  final int secili;
  final ValueChanged<int> onSec;
  const AltMenu({super.key, required this.ogeler, required this.secili, required this.onSec});

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          height: 68,
          decoration: BoxDecoration(
            color: const Color(0xF0111832),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cizgi),
            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 30, offset: Offset(0, 10))],
          ),
          child: LayoutBuilder(builder: (_, b) {
            final g = b.maxWidth / ogeler.length;
            return Stack(children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                left: g * secili + 6,
                top: 6,
                width: g - 12,
                height: 56,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [ana.withValues(alpha: 0.30), mor.withValues(alpha: 0.16)],
                    ),
                    border: Border.all(color: ana.withValues(alpha: 0.35)),
                  ),
                ),
              ),
              Row(children: [
                for (var i = 0; i < ogeler.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == secili,
                      label: ogeler[i].ad,
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSec(i),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(i == secili ? ogeler[i].secikIkon : ogeler[i].ikon,
                              size: 23, color: i == secili ? Colors.white : soluk),
                          const SizedBox(height: 3),
                          Text(ogeler[i].ad,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: i == secili ? FontWeight.w700 : FontWeight.w600,
                                  color: i == secili ? Colors.white : soluk)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ]);
          }),
        ),
      );
}

/// Alttan açılan sayfaların tutamacı.
class Tutamac extends StatelessWidget {
  const Tutamac({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
            width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
      );
}

/// Uygulamanın genel teması.
ThemeData ticaronTemasi() {
  final temel = ThemeData(brightness: Brightness.dark, fontFamily: yaziTipi, useMaterial3: true);
  return temel.copyWith(
    colorScheme: ColorScheme.fromSeed(seedColor: ana, brightness: Brightness.dark, primary: ana, surface: kart),
    scaffoldBackgroundColor: zemin,
    textTheme: temel.textTheme.apply(bodyColor: yazi1, displayColor: yazi1, fontFamily: yaziTipi),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: kartAcik,
      contentTextStyle: const TextStyle(fontFamily: yaziTipi, color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: cizgi)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: kart,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: cizgi)),
      titleTextStyle: const TextStyle(fontFamily: yaziTipi, fontSize: 19, fontWeight: FontWeight.w800, color: yazi1),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kart, surfaceTintColor: Colors.transparent),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(fontFamily: yaziTipi, fontSize: 18, fontWeight: FontWeight.w800, color: yazi1),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      activeTrackColor: ana,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.08),
      thumbColor: Colors.white,
      overlayColor: ana.withValues(alpha: 0.18),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 4),
      tickMarkShape: SliderTickMarkShape.noTickMark,
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ana : Colors.white12),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ana.withValues(alpha: 0.25) : kart),
        foregroundColor: const WidgetStatePropertyAll(yazi1),
        side: const WidgetStatePropertyAll(BorderSide(color: cizgi)),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: yaziTipi, fontWeight: FontWeight.w700)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: soluk, textStyle: const TextStyle(fontFamily: yaziTipi, fontWeight: FontWeight.w600)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: ana),
    dividerTheme: const DividerThemeData(color: cizgi),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      hintStyle: const TextStyle(color: soluk, fontSize: 14, fontWeight: FontWeight.w500),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: cizgi)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: cizgi)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: ana, width: 1.5)),
    ),
  );
}
