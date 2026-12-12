// Görevler sayfası: seviye, günlük ödül, hedef ve günün görevleri.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'home.dart';
import 'parts.dart';
import 'sound.dart';
import 'theme.dart';

class GorevlerSayfasi extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;

  /// Göreve dokununca ilgili bölüme gider.
  final ValueChanged<int>? onGit;
  const GorevlerSayfasi(this.o, {super.key, required this.kutla, this.onGit});

  @override
  Widget build(BuildContext context) => ListView(padding: sayfaBoslugu, children: [
        _SirketKarti(o, kutla),
        const SizedBox(height: 16),
        if (o.odulHazir(DateTime.now())) GunlukOdulKarti(o, kutla),
        if (o.gorev != null) HedefKarti(o, kutla, onGit: onGit),
        const SizedBox(height: 4),
        const _AraBaslik('Bugünün görevleri'),
        _GunlukGorevKarti(o, kutla, onGit),
      ]);
}

class _AraBaslik extends StatelessWidget {
  final String yazi;
  const _AraBaslik(this.yazi);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Text(yazi, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );
}

/// Şirketin değeri ve patron seviyesi.
class _SirketKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  const _SirketKarti(this.o, this.kutla);

  @override
  Widget build(BuildContext context) {
    final sv = o.patronSeviyesi;
    final alt = GunlukSistem.seviyeEsigi(sv), ust = GunlukSistem.seviyeEsigi(sv + 1);
    return Kutu(
      kenar: ana,
      child: Column(children: [
        Row(children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: anaGecis),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$sv', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1)),
              const Text('SEVİYE', style: TextStyle(color: altinAcik, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Şirket değeri', style: bilgiStili),
              FittedBox(
                child: SayanYazi(o.deger, bicim: tl, stil: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: altin)),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Ilerleme((o.xp - alt) / (ust - alt), renk: ana, kalinlik: 8),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: Text('${sv + 1}. seviyeye ${max(0, ust - o.xp)} puan', style: bilgiStili.copyWith(fontSize: 11)),
        ),
        if (o.seviyeOduluVar) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OyunButonu(
              renk: altin,
              yukseklik: 44,
              ikon: Icons.military_tech_rounded,
              onTap: () {
                final odul = o.seviyeOduluAl();
                if (odul > 0) {
                  Ses.odul();
                  kutla('Seviye atladın!\n+${tl(odul)}');
                }
              },
              child: FittedBox(child: Text('SEVİYE ÖDÜLÜ  ${tl(o.seviyeOdulu)}')),
            ),
          ),
        ],
      ]),
    );
  }
}

class _GunlukGorevKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  final ValueChanged<int>? onGit;
  const _GunlukGorevKarti(this.o, this.kutla, this.onGit);

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now();
    final gorevler = o.gunlukGorevler(simdi);
    final alindi = o.sandikAlindi(simdi);
    final hazir = o.sandikHazir(simdi);
    return Kutu(
      kenar: hazir ? yesil : null,
      child: Column(children: [
        for (final g in gorevler)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: onGit == null || g.tamam || alindi ? null : () => onGit!(0),
              child: Row(children: [
              Icon(g.tamam || alindi ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 22, color: g.tamam || alindi ? yesil : soluk),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 5),
                  Ilerleme(alindi ? 1 : (g.durum / g.hedef).clamp(0.0, 1.0), renk: g.tamam || alindi ? yesil : ana, kalinlik: 6),
                ]),
              ),
            ]),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: OyunButonu(
            renk: yesil,
            yukseklik: 48,
            ikon: Icons.redeem_rounded,
            onTap: hazir
                ? () {
                    final odul = o.sandikAc(DateTime.now());
                    if (odul > 0) {
                      Ses.odul();
                      kutla('Günlük sandık\n+${tl(odul)}');
                    }
                  }
                : null,
            child: FittedBox(child: Text(alindi ? 'YARIN YENİ GÖREVLER' : 'SANDIK  ${tl(o.sandikOdulu)}')),
          ),
        ),
      ]),
    );
  }
}
