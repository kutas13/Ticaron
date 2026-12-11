// Tasarım sistemi: renkler, yazı, cam kartlar, butonlar, logo ve ortak parçalar.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';

const yaziTipi = 'Jakarta';

// --- Renkler: kurumsal lacivert ve altın ---
const zemin = Color(0xFFF3F5F8);
const zemin2 = Color(0xFFF3F5F8);
const kart = Color(0xFFFFFFFF);
const kartAcik = Color(0xFFEDF0F5);
const cizgi = Color(0x1A0B1B33);
/// Markanın koyu laciverti: üst çubuk, ana butonlar ve vurgulu kartlar.
const kontur = Color(0xFF0B1B33);
const ana = Color(0xFF1F4B8F);
const mor = Color(0xFF33466B);
const mavi = Color(0xFF2A5E86);
const altin = Color(0xFFA67C1E);
/// Lacivert zemin üzerindeki açık altın.
const altinAcik = Color(0xFFE3C374);
const turuncu = Color(0xFFB4631A);
const yesil = Color(0xFF12774F);
const kirmizi = Color(0xFFB83246);
const soluk = Color(0xFF687385);
const yazi1 = Color(0xFF101828);
const yazi2 = Color(0xFF3B475A);
/// İkinci dereceden butonların rengi.
const ikincil = Color(0xFF546378);

const anaGecis = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF17345F), Color(0xFF0B1B33)]);
const altinGecis = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE7C978), Color(0xFFCDA445)]);

/// Kartların altındaki yumuşak gölge.
const kartGolgesi = [BoxShadow(color: Color(0x0F0B1B33), blurRadius: 16, offset: Offset(0, 6))];

/// Rakamların sabit genişlikte durması için (sayaçlar titremesin).
const rakam = [FontFeature.tabularFigures()];

const zeminGecisi = BoxDecoration(color: zemin);

// --- Arka plan ---

/// Düz, açık gri zemin.
class Arkaplan extends StatelessWidget {
  final Widget child;
  const Arkaplan({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Material(color: zemin, child: child);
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

/// Ticaron logosu.
class TicaronLogo extends StatelessWidget {
  final double boyut;
  const TicaronLogo({super.key, this.boyut = 96});

  @override
  Widget build(BuildContext context) => Image.asset('assets/logo.png', width: boyut, height: boyut, filterQuality: FilterQuality.medium);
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
    final sari = renk == altin;
    final yaziRengi = !acik ? const Color(0xFF98A2B3) : (sari ? kontur : Colors.white);
    return Semantics(
      button: true,
      enabled: acik,
      child: GestureDetector(
        onTapDown: (_) => setState(() => basili = true),
        onTapCancel: () => setState(() => basili = false),
        onTapUp: (_) => setState(() => basili = false),
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 80),
          opacity: basili && acik ? 0.82 : 1,
          child: Container(
            height: widget.yukseklik,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: !acik ? const Color(0xFFE6E9EF) : (renk == ana ? kontur : renk),
              gradient: acik && sari ? altinGecis : null,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontFamily: yaziTipi,
                color: yaziRengi,
                fontWeight: FontWeight.w700,
                fontSize: widget.yukseklik < 46 ? 13 : 14,
                letterSpacing: 0.5,
                fontFeatures: rakam,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.ikon != null) ...[
                    Icon(widget.ikon, size: 18, color: yaziRengi),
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

/// İnce çerçeveli beyaz kart. kenar verilirse çerçeve o renge döner.
class Kutu extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? renk;
  final Color? kenar;
  const Kutu({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.renk, this.kenar});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: renk ?? kart,
          border: Border.all(color: kenar?.withValues(alpha: 0.55) ?? cizgi, width: kenar == null ? 1 : 1.4),
          boxShadow: kartGolgesi,
        ),
        padding: padding,
        // İçteki liste satırlarının dokunma efekti kartın üstünde görünsün.
        child: Material(type: MaterialType.transparency, child: child),
      );
}

/// Açık renkli kare içinde ikon.
class Simge extends StatelessWidget {
  final IconData ikon;
  final Color renk;
  final double boyut;
  const Simge(this.ikon, {super.key, this.renk = ana, this.boyut = 40});

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(boyut * 0.24), color: renk.withValues(alpha: 0.10)),
        child: Icon(ikon, color: renk, size: boyut * 0.52),
      );
}

/// Meslek ikonu: lacivert kare içinde altın çizgi ikon. (Parametre mesleğin emojisidir.)
class EmojiSimge extends StatelessWidget {
  final String emoji;
  final Color renk;
  final double boyut;
  const EmojiSimge(this.emoji, {super.key, this.renk = ana, this.boyut = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(boyut * 0.24),
          // Kilitli meslekler gri görünür.
          color: renk == soluk ? const Color(0xFF9AA4B2) : kontur,
        ),
        child: Icon(meslekIkonu(emoji), color: renk == soluk ? Colors.white : altinAcik, size: boyut * 0.54),
      );
}

const _sektorIkonlari = {
  'Perakende': Icons.storefront_outlined,
  'Yeme içme': Icons.restaurant_outlined,
  'Tarım ve hayvancılık': Icons.agriculture_outlined,
  'Hizmet': Icons.handshake_outlined,
  'Sanayi ve zanaat': Icons.precision_manufacturing_outlined,
  'Otomotiv ve ulaşım': Icons.local_shipping_outlined,
  'İnşaat ve emlak': Icons.apartment_outlined,
  'Teknoloji': Icons.memory_outlined,
  'Sağlık': Icons.medical_services_outlined,
  'Turizm': Icons.hotel_outlined,
  'Eğitim': Icons.school_outlined,
  'Finans': Icons.account_balance_outlined,
  'Medya ve eğlence': Icons.movie_outlined,
  'Enerji ve maden': Icons.bolt_outlined,
};

const _meslekIkonlari = {
  'Bakkal': Icons.storefront_outlined,
  'Market': Icons.shopping_cart_outlined,
  'Manav': Icons.eco_outlined,
  'Fırın': Icons.bakery_dining_outlined,
  'Kafe': Icons.local_cafe_outlined,
  'Büfe': Icons.fastfood_outlined,
  'Berber': Icons.content_cut_outlined,
  'Kuaför': Icons.content_cut_outlined,
  'Eczane': Icons.local_pharmacy_outlined,
  'Akaryakıt istasyonu': Icons.local_gas_station_outlined,
};

/// Mesleğin (emojisinden bulunan) çizgi ikonu.
IconData meslekIkonu(String emoji) {
  for (final m in tumMeslekler) {
    if (m.ikon == emoji) return _meslekIkonlari[m.ad] ?? _sektorIkonlari[m.sektor.ad] ?? Icons.business_center_outlined;
  }
  return Icons.business_center_outlined;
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
          color: renk.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (ikon != null) ...[Icon(ikon, size: 13, color: renk), const SizedBox(width: 4)],
          Flexible(
            child: Text(yazi,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: renk, fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: rakam)),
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
            height: kalinlik * 0.8,
            decoration: BoxDecoration(color: const Color(0xFFE3E7EE), borderRadius: BorderRadius.circular(kalinlik)),
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              width: b.maxWidth * o,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(kalinlik), color: renk),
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
  final temel = ThemeData(brightness: Brightness.light, fontFamily: yaziTipi, useMaterial3: true);
  return temel.copyWith(
    colorScheme: ColorScheme.fromSeed(seedColor: ana, brightness: Brightness.light, primary: ana, surface: kart),
    scaffoldBackgroundColor: zemin,
    textTheme: temel.textTheme.apply(bodyColor: yazi1, displayColor: yazi1, fontFamily: yaziTipi),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: kontur,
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
      inactiveTrackColor: const Color(0xFFE3E7EE),
      thumbColor: ana,
      overlayColor: ana.withValues(alpha: 0.18),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 4),
      tickMarkShape: SliderTickMarkShape.noTickMark,
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ana : const Color(0xFFC5CCD8)),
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
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: soluk, fontSize: 14, fontWeight: FontWeight.w500),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: cizgi)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: cizgi)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: ana, width: 1.5)),
    ),
  );
}
