// Sayfalarda ortak kullanılan küçük parçalar.
import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

const baslikStili = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);
const bilgiStili = TextStyle(color: soluk, fontSize: 12.5);
const sayfaBoslugu = EdgeInsets.fromLTRB(16, 14, 16, 110);

String isaretli(double v, String Function(double) bicim) => '${v >= 0 ? '+' : '-'}${bicim(v.abs())}';

/// Ad solda, değer sağda bir satır.
class Satir extends StatelessWidget {
  final String ad, deger;
  final Color renk;
  final bool kalin;
  final String? alt;
  const Satir(this.ad, this.deger, {super.key, this.renk = Colors.white, this.kalin = false, this.alt});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, style: TextStyle(color: kalin ? Colors.white : soluk, fontSize: 13.5, fontWeight: kalin ? FontWeight.w700 : FontWeight.w500)),
              if (alt != null) Text(alt!, style: const TextStyle(color: soluk, fontSize: 11)),
            ]),
          ),
          Text(deger, style: TextStyle(color: renk, fontWeight: FontWeight.w800, fontSize: kalin ? 16 : 14, fontFeatures: rakam)),
        ]),
      );
}

/// Küçük gösterge kutusu (başlık ve değer).
class Gosterge extends StatelessWidget {
  final String ad, deger;
  final IconData ikon;
  final Color renk;
  final String? alt;
  const Gosterge(this.ad, this.deger, this.ikon, this.renk, {super.key, this.alt});

  @override
  Widget build(BuildContext context) => Kutu(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ikon, size: 15, color: renk),
            const SizedBox(width: 5),
            Expanded(
                child: Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 6),
          FittedBox(child: Text(deger, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: renk, fontFeatures: rakam))),
          if (alt != null) Text(alt!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: soluk, fontSize: 10.5)),
        ]),
      );
}

/// Beş yıldız; yarım yıldızlar da gösterilir.
class Yildizlar extends StatelessWidget {
  final double deger;
  final double boyut;
  const Yildizlar(this.deger, {super.key, this.boyut = 16});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            deger >= i - 0.25 ? Icons.star_rounded : (deger >= i - 0.75 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: boyut,
            color: altin,
          ),
      ]);
}

/// Seçilebilir küçük düğme (sekme, vade, araç).
class SecimCipi extends StatelessWidget {
  final String yazi;
  final bool secili;
  final VoidCallback onTap;
  final Color renk;
  final String? alt;
  const SecimCipi(this.yazi, {super.key, required this.secili, required this.onTap, this.renk = ana, this.alt});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: secili ? renk.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: secili ? renk.withValues(alpha: 0.7) : cizgi),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(yazi, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: secili ? Colors.white : soluk)),
            if (alt != null) Text(alt!, style: const TextStyle(color: soluk, fontSize: 10.5)),
          ]),
        ),
      );
}

/// Miktar seçici: kaydırıcı ve hızlı düğmeler (çeyrek, yarım, tamamı).
class MiktarSecici extends StatelessWidget {
  final double deger, enCok;
  final ValueChanged<double> onChanged;
  final String Function(double) etiket;
  const MiktarSecici({super.key, required this.deger, required this.enCok, required this.onChanged, required this.etiket});

  @override
  Widget build(BuildContext context) {
    final ust = max(1.0, enCok);
    return Column(children: [
      Row(children: [
        Expanded(child: Text(etiket(deger), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, fontFeatures: rakam))),
        for (final (ad, oran) in const [('¼', 0.25), ('½', 0.5), ('Tamamı', 1.0)])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: SecimCipi(ad, secili: enCok > 0 && (deger - (enCok * oran).floorToDouble()).abs() < 1, onTap: () => onChanged((enCok * oran).floorToDouble())),
          ),
      ]),
      Slider(value: deger.clamp(0, ust), min: 0, max: ust, onChanged: enCok <= 0 ? null : (v) => onChanged(v.floorToDouble())),
    ]);
  }
}

/// Alttan açılan, kaydırılabilir sayfa.
Future<T?> alttanAc<T>(BuildContext context, Widget Function(BuildContext) icerik) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: zemin2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.92),
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: icerik(c),
        ),
      ),
    );

/// Alttan açılan sayfanın başlığı.
class SayfaBasligi extends StatelessWidget {
  final String baslik;
  final String? alt;
  final Widget? sol;
  const SayfaBasligi(this.baslik, {super.key, this.alt, this.sol});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
        child: Column(children: [
          const Tutamac(),
          const SizedBox(height: 12),
          Row(children: [
            if (sol != null) ...[sol!, const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(baslik, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                if (alt != null) Text(alt!, style: bilgiStili),
              ]),
            ),
            IconButton(tooltip: 'Kapat', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
          ]),
        ]),
      );
}

void bildir(BuildContext context, String yazi, {IconData ikon = Icons.info_rounded, Color renk = ana}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Row(children: [
      Icon(ikon, color: renk, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(yazi)),
    ])));
}

/// İleri bölümlerin henüz gizli olduğunu söyleyen kart.
class SonraAcilir extends StatelessWidget {
  final String neler;
  const SonraAcilir(this.neler, {super.key});

  @override
  Widget build(BuildContext context) => Kutu(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const Icon(Icons.lock_rounded, color: soluk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('İkinci şubeni açınca', style: baslikStili.copyWith(fontSize: 14)),
              Text('$neler açılır.', style: bilgiStili.copyWith(fontSize: 12)),
            ]),
          ),
        ]),
      );
}
