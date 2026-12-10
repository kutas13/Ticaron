// Ana oyun ekranı ve alt menüdeki sayfalar.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'art.dart';
import 'charts.dart';
import 'chat_ui.dart';
import 'data.dart';
import 'factory_ui.dart';
import 'finance_ui.dart';
import 'game.dart';
import 'jobs_ui.dart';
import 'logistics_ui.dart';
import 'map.dart';
import 'market_ui.dart';
import 'onboarding.dart';
import 'online.dart';
import 'parts.dart';
import 'sound.dart';
import 'stock_ui.dart';
import 'store_ui.dart';
import 'theme.dart';
import 'upcoming.dart';

const _calisanIkonlari = {
  'kasiyer': Icons.point_of_sale_rounded,
  'pazarlamaci': Icons.campaign_rounded,
  'mudur': Icons.badge_rounded,
  'muhasebeci': Icons.calculate_rounded,
};
const _calisanRenkleri = {'kasiyer': mavi, 'pazarlamaci': turuncu, 'mudur': mor, 'muhasebeci': yesil};

/// Konfeti ve büyük yazıyla kutlama yapar.
typedef Kutla = void Function(String yazi);

String _isaretli(double v) => isaretli(v, tl);

class AnaEkran extends StatefulWidget {
  final Oyun oyun;
  final VoidCallback onSifirla;
  const AnaEkran({super.key, required this.oyun, required this.onSifirla});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> with SingleTickerProviderStateMixin {
  int sayfa = 0;
  String _kutlama = '';
  late final AnimationController _konfeti = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));

  static const _menu = [
    MenuOgesi(Icons.storefront_outlined, Icons.storefront_rounded, 'Dükkan'),
    MenuOgesi(Icons.local_shipping_outlined, Icons.local_shipping_rounded, 'Lojistik'),
    MenuOgesi(Icons.map_outlined, Icons.map_rounded, 'Harita'),
    MenuOgesi(Icons.account_balance_outlined, Icons.account_balance_rounded, 'Finans'),
    MenuOgesi(Icons.apartment_outlined, Icons.apartment_rounded, 'Holding'),
  ];

  @override
  void initState() {
    super.initState();
    final o = widget.oyun;
    o.ayBitti = (x) {
      if (!mounted) return;
      Ses.ayBitti();
      final ek = [
        if (x.ayrilan > 0) 'Maaşı ödenemeyen ${x.ayrilan} çalışan ayrıldı.',
        if (x.geciken > 0) '${x.geciken} kredi taksiti gecikti!',
      ].join(' ');
      bildir(context, '30 dakikalık ödemeler yapıldı. Kira, maaş, fatura, vergi ve taksitler: ${tl(x.toplam)}. $ek',
          ikon: Icons.event_available_rounded, renk: x.ayrilan > 0 || x.geciken > 0 ? kirmizi : altin);
    };
    o.olayBasladi = (x) {
      if (!mounted) return;
      bildir(context, '${x.tip.ikon}  ${x.baslik}: ${x.tip.aciklama}', ikon: Icons.newspaper_rounded, renk: turuncu);
    };
    o.basarimKazanildi = (b) {
      if (!mounted) return;
      Ses.odul();
      _kutla('${b.ikon} ${b.ad}\n+${tl(b.odul)}');
    };
  }

  @override
  void dispose() {
    final o = widget.oyun;
    o.ayBitti = null;
    o.olayBasladi = null;
    o.basarimKazanildi = null;
    _konfeti.dispose();
    super.dispose();
  }

  void _kutla(String yazi) {
    setState(() => _kutlama = yazi);
    _konfeti.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.oyun;
    return Scaffold(
      backgroundColor: zemin,
      extendBody: true,
      body: Arkaplan(
        child: Stack(children: [
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: o,
              builder: (context, _) => Column(children: [
                _UstBar(o),
                _HizliButonlar(o),
                Expanded(
                  child: IndexedStack(index: sayfa, children: [
                    DukkanSayfasi(o, kutla: _kutla),
                    LojistikSayfasi(o),
                    HaritaSayfasi(o, kutla: _kutla, onSubeyeGit: () => setState(() => sayfa = 0)),
                    FinansSayfasi(o),
                    HoldingSayfasi(o, onSifirla: widget.onSifirla, kutla: _kutla),
                  ]),
                ),
              ]),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _konfeti,
                builder: (_, _) {
                  final v = _konfeti.value;
                  if (v <= 0 || v >= 1) return const SizedBox();
                  final gorun = (v < 0.75 ? 1.0 : (1 - v) * 4).clamp(0.0, 1.0);
                  return Stack(children: [
                    Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.35 * gorun))),
                    Positioned.fill(child: CustomPaint(painter: KonfetiPainter(v))),
                    Align(
                      alignment: const Alignment(0, -0.15),
                      child: Opacity(
                        opacity: gorun,
                        child: Transform.scale(
                          scale: 0.85 + 0.15 * Curves.easeOutBack.transform(min(1.0, v * 5)),
                          child: _KutlamaKarti(_kutlama),
                        ),
                      ),
                    ),
                  ]);
                },
              ),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: AltMenu(ogeler: _menu, secili: sayfa, onSec: (i) => setState(() => sayfa = i)),
    );
  }
}

class _KutlamaKarti extends StatelessWidget {
  final String yazi;
  const _KutlamaKarti(this.yazi);

  @override
  Widget build(BuildContext context) {
    final satirlar = yazi.split('\n');
    return Container(
      margin: const EdgeInsets.all(32),
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1E2858), Color(0xFF141A3A)]),
        border: Border.all(color: altin.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(color: altin.withValues(alpha: 0.25), blurRadius: 40),
          const BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 14)),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: altinGecis),
          child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF3A2200), size: 30),
        ),
        const SizedBox(height: 12),
        Text(satirlar.first, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
        if (satirlar.length > 1) ...[
          const SizedBox(height: 4),
          Text(satirlar.sublist(1).join('\n'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: satirlar[1].startsWith('+') ? 26 : 14,
                  fontWeight: FontWeight.w800,
                  color: satirlar[1].startsWith('+') ? altin : soluk,
                  fontFeatures: rakam)),
        ],
      ]),
    );
  }
}

class _UstBar extends StatelessWidget {
  final Oyun o;
  const _UstBar(this.o);

  @override
  Widget build(BuildContext context) {
    final kar = o.aylikKar;
    final t = o.tarih;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Column(children: [
        Row(children: [
          Amblem(o.logo, boyut: 42),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.sirketAdi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -0.2)),
              const SizedBox(height: 2),
              Row(children: [
                Icon(o.gece ? Icons.nightlight_round : Icons.wb_sunny_rounded, size: 12, color: soluk),
                const SizedBox(width: 4),
                Flexible(
                  child: Text('${t.mevsimAdi} • ödeme ${sureYazi(aySuresi - o.aydaGecen)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: soluk, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              ]),
            ]),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: (o.para < 0 ? kirmizi : altin).withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: altinGecis),
                child: const Center(child: Text('₺', style: TextStyle(color: Color(0xFF4A2C00), fontWeight: FontWeight.w800, fontSize: 15))),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                SayanYazi(o.para,
                    bicim: tl, stil: TextStyle(color: o.para < 0 ? kirmizi : Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                Text('${_isaretli(kar)}/30 dk',
                    style: TextStyle(color: kar >= 0 ? yesil : kirmizi, fontSize: 10.5, fontWeight: FontWeight.w700, fontFeatures: rakam)),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Ilerleme(o.aydaGecen / aySuresi, renk: ana, kalinlik: 3),
      ]),
    );
  }
}

/// Her sekmede görünen sohbet, mağaza ve ödüllü reklam kısayolları.
class _HizliButonlar extends StatelessWidget {
  final Oyun o;
  const _HizliButonlar(this.o);

  Widget _buton(IconData ikon, String yazi, Color renk, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: renk.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: renk.withValues(alpha: 0.35))),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: SizedBox(
                height: 34,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(ikon, size: 16, color: renk),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(yazi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  void _ac(BuildContext context, Widget sayfa) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => sayfa));

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(11, 4, 11, 2),
        child: Row(children: [
          _buton(Icons.forum_rounded, 'Sohbet', mavi, () => _ac(context, SohbetSayfasi(o))),
          _buton(Icons.shopping_bag_rounded, 'Mağaza', yesil, () => _ac(context, MagazaSayfasi(o))),
          _buton(Icons.smart_display_rounded, 'İzle +${tl(o.reklamOdulu)}', altin, () => paraReklami(context, o)),
        ]),
      );
}

/// Hareketli dükkan sahnesi ve satış yazıları.
class DukkanSahnesi extends StatefulWidget {
  final Oyun o;
  const DukkanSahnesi(this.o, {super.key});

  @override
  State<DukkanSahnesi> createState() => _DukkanSahnesiState();
}

class _DukkanSahnesiState extends State<DukkanSahnesi> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _zaman = ValueNotifier<double>(0);
  final List<({double zaman, String yazi, double x})> _yazilar = [];
  final _r = Random();
  double _son = -10;

  /// Bir müşterinin sepeti: raftan bir iki ürün.
  String _sepet() {
    final o = widget.o;
    final s = o.sube;
    final raf = [...s.raftakiler]..shuffle(_r);
    final kac = s.meslek.sektor.ad == 'Perakende' ? 1 + _r.nextInt(min(3, raf.length)) : 1;
    final secilen = raf.take(kac).toList();
    final alinan = [for (final i in secilen) urunleri(s.meslek)[i]];
    final tutar = secilen.fold(0.0, (t, i) => t + o.urunFiyati(s, i));
    final ne = alinan.length == 1 ? '${alinan.first.ikon} ${alinan.first.ad}' : alinan.map((u) => u.ikon).join();
    return '$ne  +${tl(tutar)}';
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _zaman.value = d.inMicroseconds / 1e6;
      _yazilar.removeWhere((y) => _zaman.value - y.zaman > 2.4);
    })
      ..start();
    widget.o.satisOldu = (_) {
      // Müşteriler tek tek görünsün: birkaç saniyede bir sepet.
      if (_zaman.value - _son < 3) return;
      _son = _zaman.value;
      _yazilar.add((zaman: _zaman.value, yazi: _sepet(), x: _r.nextDouble() * 0.8 - 0.4));
    };
  }

  @override
  void dispose() {
    widget.o.satisOldu = null;
    _ticker.dispose();
    _zaman.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final s = o.sube;
    return Semantics(
      label: '${s.ad}, ${s.il.ad}',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 30, offset: Offset(0, 14))],
          border: Border.all(color: cizgi),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: AspectRatio(
            aspectRatio: 1.08,
            child: ValueListenableBuilder<double>(
              valueListenable: _zaman,
              builder: (_, t, _) => Stack(children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: DukkanPainter(
                      t: t,
                      meslek: s.meslek,
                      tabela: s.ad,
                      seviye: s.seviye,
                      stokVar: s.stok >= 1,
                      yogunluk: o.satisHizi(s) / s.temelAdet,
                      saat: o.saat,
                    ),
                  ),
                ),
                for (final y in _yazilar)
                  Align(
                    alignment: Alignment(y.x, 0.15 - (t - y.zaman) * 0.25),
                    child: Opacity(
                      opacity: (2.4 - (t - y.zaman)).clamp(0.0, 1.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xEE0B3D2C),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: yesil.withValues(alpha: 0.6)),
                        ),
                        child: Text(y.yazi, style: const TextStyle(color: yesil, fontSize: 14, fontWeight: FontWeight.w800, fontFeatures: rakam)),
                      ),
                    ),
                  ),
                Positioned(left: 12, top: 12, child: _CamRozet(ikon: Icons.place_rounded, yazi: '${s.meslek.ad} • ${s.il.ad}')),
                Positioned(right: 12, top: 12, child: _CamRozet(ikon: Icons.star_rounded, yazi: s.memnuniyet.toStringAsFixed(1).replaceAll('.', ','), renk: altin)),
                Positioned(left: 0, right: 0, bottom: 0, child: _SahneAlti(o, s)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SahneAlti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _SahneAlti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final stokVar = s.stok >= 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 26, 14, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00070B18), Color(0xE6070B18)]),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.ad,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.3, shadows: [Shadow(blurRadius: 8)])),
            Text(s.stok < 1 ? 'Sv. ${s.seviye} • mal bekliyor' : 'Sv. ${s.seviye} • mal ${sureYazi(o.stokSuresi(s))} sonra biter',
                style: const TextStyle(color: Color(0xFFC9D0EC), fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
        Cip(stokVar ? 'Açık' : 'Raf boş', renk: stokVar ? yesil : kirmizi, ikon: stokVar ? Icons.circle : Icons.error_rounded),
      ]),
    );
  }
}

class _CamRozet extends StatelessWidget {
  final IconData ikon;
  final String yazi;
  final Color renk;
  const _CamRozet({required this.ikon, required this.yazi, this.renk = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xB3070B18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ikon, size: 13, color: renk),
          const SizedBox(width: 4),
          Text(yazi, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _GunlukOdul extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  const _GunlukOdul(this.o, this.kutla);

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now();
    final gun = o.siradakiSeri(simdi);
    final odul = gunlukOduller[min(gun, gunlukOduller.length) - 1];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kutu(
        kenar: altin,
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(children: [
            const Simge(Icons.card_giftcard_rounded, renk: altin, boyut: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Günlük ödül', style: baslikStili),
                Text('$gun. gün serisi • Her gün gel, ödül büyüsün', style: bilgiStili),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 1; i <= gunlukOduller.length; i++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: i <= gun ? altinGecis : null,
                    color: i <= gun ? null : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OyunButonu(
              renk: altin,
              yukseklik: 48,
              ikon: Icons.redeem_rounded,
              onTap: () {
                final alinan = o.gunlukOdulAl(DateTime.now());
                if (alinan > 0) {
                  Ses.odul();
                  kutla('Günlük ödül\n+${tl(alinan)}');
                }
              },
              child: Text('ÖDÜLÜ AL  ${tl(odul)}'),
            ),
          ),
        ]),
      ),
    );
  }
}

class _GorevKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  const _GorevKarti(this.o, this.kutla);

  @override
  Widget build(BuildContext context) {
    final g = o.gorev!;
    final durum = min(g.durum(o), g.hedef);
    final tamam = o.gorevTamam;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kutu(
        kenar: tamam ? yesil : null,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Simge(tamam ? Icons.task_alt_rounded : Icons.flag_rounded, renk: tamam ? yesil : ana, boyut: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('GÖREV ${o.gorevNo + 1}/${gorevler.length}', style: const TextStyle(color: ana, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const SizedBox(height: 2),
              Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              Text(tamam ? 'Tamamlandı! Ödülünü al.' : g.ipucu, style: bilgiStili),
              const SizedBox(height: 8),
              Ilerleme(durum / g.hedef, renk: tamam ? yesil : ana, kalinlik: 6),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: OyunButonu(
              yukseklik: 42,
              renk: yesil,
              onTap: tamam
                  ? () {
                      final odul = g.odul;
                      if (o.gorevOdulunuAl()) {
                        Ses.odul();
                        kutla('Görev tamamlandı\n+${tl(odul)}');
                      }
                    }
                  : null,
              child: FittedBox(child: Text(tamam ? 'AL' : tl(g.odul))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Bir zincirin özeti: tek satırda toplamlar, basınca şubeleri açılır.
class _ZincirKarti extends StatelessWidget {
  final Oyun o;
  final Zincir z;
  final bool acik;
  final VoidCallback onTap;
  const _ZincirKarti(this.o, this.z, this.acik, this.onTap);

  @override
  Widget build(BuildContext context) {
    final ciro = z.subeler.fold(0.0, (t, s) => t + s.buAy.gelir);
    final kar = z.subeler.fold(0.0, (t, s) => t + o.subeAylikKar(s));
    final bos = z.subeler.where((s) => s.stok < 1).length;
    final secili = z.subeler.contains(o.sube);
    final iller = z.subeler.map((s) => s.plaka).toSet().length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kutu(
        padding: EdgeInsets.zero,
        kenar: secili ? ana : null,
        child: Column(children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                EmojiSimge(z.meslek.ikon, renk: z.meslek.sektor.renk, boyut: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(z.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 15.5)),
                    const SizedBox(height: 2),
                    Text('${z.meslek.ad} • ${z.subeler.length} şube • $iller il', style: bilgiStili.copyWith(fontSize: 12)),
                    if (bos > 0) ...[
                      const SizedBox(height: 4),
                      Cip('$bos şubede raf boş', renk: kirmizi, ikon: Icons.error_rounded),
                    ],
                  ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(tl(ciro), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, fontFeatures: rakam)),
                  const Text('ciro (30 dk)', style: TextStyle(color: soluk, fontSize: 10.5)),
                  const SizedBox(height: 2),
                  Text('${_isaretli(kar)}/30 dk', style: TextStyle(color: kar >= 0 ? yesil : kirmizi, fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: rakam)),
                ]),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: acik ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded, color: soluk),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: !acik
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(children: [
                      const Divider(height: 1),
                      const SizedBox(height: 6),
                      for (final s in z.subeler) _SubeSatiri(o, s),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _SubeSatiri extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _SubeSatiri(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final secili = s == o.sube;
    final ucret = o.yukseltmeUcreti(s);
    return GestureDetector(
      onTap: () => o.subeSec(o.subeler.indexOf(s)),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
        decoration: BoxDecoration(
          color: secili ? ana.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: secili ? ana.withValues(alpha: 0.55) : cizgi),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(s.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                if (secili) ...[const SizedBox(width: 6), const Icon(Icons.visibility_rounded, size: 14, color: ana)],
              ]),
              Text('${s.il.ad} • Sv. ${s.seviye} • ${tl(s.buAy.gelir)} ciro', style: bilgiStili.copyWith(fontSize: 11.5)),
              const SizedBox(height: 5),
              SizedBox(width: 120, child: Ilerleme(s.stok / s.kapasite, renk: s.stok < 1 ? kirmizi : mavi, kalinlik: 4)),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 36,
            child: OyunButonu(
              yukseklik: 36,
              renk: turuncu,
              onTap: o.para >= ucret ? () => o.yukselt(s) : null,
              child: FittedBox(child: Text('Sv.${s.seviye + 1} • ${tl(ucret)}', style: const TextStyle(fontSize: 12))),
            ),
          ),
        ]),
      ),
    );
  }
}

class DukkanSayfasi extends StatefulWidget {
  final Oyun o;
  final Kutla kutla;
  const DukkanSayfasi(this.o, {super.key, required this.kutla});

  @override
  State<DukkanSayfasi> createState() => _DukkanSayfasiState();
}

class _DukkanSayfasiState extends State<DukkanSayfasi> {
  final Set<String> _acik = {};

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final kutla = widget.kutla;
    final s = o.sube;
    final zincirler = o.zincirler;
    final h = s.buAy;
    final olaylar = o.olaylar.where((x) => x.ilgili(s.meslek, s.plaka, o.aktif)).toList();
    return ListView(padding: sayfaBoslugu, children: [
      if (o.odulHazir(DateTime.now())) _GunlukOdul(o, kutla),
      if (o.gorev != null) _GorevKarti(o, kutla),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: Row(children: [
          const Expanded(child: Text('İşletmelerim', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3))),
          Text('${o.subeler.length} şube • ${zincirler.length} zincir', style: bilgiStili),
        ]),
      ),
      for (final z in zincirler)
        _ZincirKarti(o, z, _acik.contains(z.meslek.ad), () => setState(() => _acik.contains(z.meslek.ad) ? _acik.remove(z.meslek.ad) : _acik.add(z.meslek.ad))),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
        child: Row(children: [
          const Icon(Icons.visibility_rounded, size: 16, color: ana),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Seçili şube: ${s.ad}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          Text(s.il.ad, style: bilgiStili),
        ]),
      ),
      DukkanSahnesi(o),
      for (final x in olaylar)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Kutu(
            kenar: turuncu,
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Text(x.tip.ikon, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.baslik, style: baslikStili.copyWith(fontSize: 14)),
                  Text(x.tip.aciklama, style: bilgiStili.copyWith(fontSize: 12)),
                ]),
              ),
              Cip('${max(0, x.bitis - o.bugun)} dk', renk: turuncu),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: Gosterge('Ciro', tl(h.gelir), Icons.trending_up_rounded, yesil, alt: 'bu 30 dk')),
        const SizedBox(width: 10),
        Expanded(child: Gosterge('Brüt kâr', tl(h.brutKar), Icons.account_balance_wallet_rounded, h.brutKar >= 0 ? yesil : kirmizi, alt: 'satış - mal')),
        const SizedBox(width: 10),
        Expanded(child: Gosterge('Tahmini net', _isaretli(o.subeAylikKar(s)), Icons.insights_rounded, o.subeAylikKar(s) >= 0 ? altin : kirmizi, alt: '30 dakikada')),
      ]),
      const SizedBox(height: 12),
      _StokKarti(o, s),
      const SizedBox(height: 12),
      MeslekKarti(o, s),
      const SizedBox(height: 12),
      _RafKarti(o, s),
      const SizedBox(height: 12),
      _FiyatKarti(o, s),
      const SizedBox(height: 12),
      _MemnuniyetKarti(o, s),
      const SizedBox(height: 12),
      _ReklamKarti(o, s),
      const SizedBox(height: 12),
      _BuyutKarti(o, s, kutla),
      const SizedBox(height: 12),
      _MulkKarti(o, s, kutla),
      const SizedBox(height: 12),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.bar_chart_rounded, 'Gelir ve gider',
              renk: yesil,
              sag: Row(children: [
                _Anahtar(yesil, 'Gelir'),
                SizedBox(width: 10),
                _Anahtar(kirmizi, 'Gider'),
              ])),
          const SizedBox(height: 14),
          GelirGiderGrafigi(s.hesaplar),
          const SizedBox(height: 10),
          const Divider(height: 18),
          Satir('Net satış (KDV hariç)', tl(h.gelir), renk: yesil),
          Satir('Satılan malın maliyeti', '-${tl(h.smm)}', renk: kirmizi, alt: 'Alış + nakliye'),
          Satir('Reklam', '-${tl(h.reklam)}', renk: kirmizi),
          Satir('Kira', '-${tl(o.aylikKira(s))}', renk: kirmizi, alt: s.mulk ? 'Bina senin, kira yok' : null),
          Satir('Fatura', '-${tl(o.aylikFatura(s))}', renk: kirmizi, alt: 'Elektrik, su, doğalgaz, internet'),
          Satir('Maaşlar', '-${tl(o.aylikMaas(s))}', renk: kirmizi),
          const Divider(height: 18),
          Satir('30 dakikada tahmini net', _isaretli(o.subeAylikKar(s)), renk: o.subeAylikKar(s) >= 0 ? yesil : kirmizi, kalin: true, alt: 'Vergi öncesi'),
        ]),
      ),
      const Bolum('Çalışanlar', alt: 'İşe alım ücretsiz. Maaşlar 30 dakikada bir ödenir.'),
      GridView.count(
        padding: EdgeInsets.zero,
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
        children: [for (final c in calisanlar) _CalisanKarti(o, s, c)],
      ),
    ]);
  }
}

class _StokKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _StokKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final doluluk = s.stok / s.kapasite;
    final yolda = o.yoldaSube(s);
    final depoda = o.depolar.any((d) => d.adet(s.meslekAdi) >= 1);
    return Kutu(
      child: Column(children: [
        Baslik(Icons.inventory_2_rounded, 'Raf ve arka depo',
            renk: mavi,
            alt: 'Tedarik: ${tedarikciAdi(s.meslek)} • ${s.stok < 1 ? 'raf boş' : '${sureYazi(o.stokSuresi(s))} sonra biter'}',
            sag: Text('${s.stok.floor()} / ${s.kapasite}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, fontFeatures: rakam))),
        const SizedBox(height: 14),
        Ilerleme(doluluk, renk: doluluk > 0.25 ? mavi : kirmizi, kalinlik: 10),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.price_change_rounded, size: 16, color: altin),
          const SizedBox(width: 6),
          Expanded(child: Text('Raftaki malın birim maliyeti', style: bilgiStili.copyWith(fontSize: 12.5))),
          Text(s.birimMaliyet > 0 ? tlKurus(s.birimMaliyet) : '-', style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontFeatures: rakam)),
        ]),
        if (yolda > 0) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.local_shipping_rounded, size: 16, color: mavi),
            const SizedBox(width: 6),
            Expanded(child: Text('Yolda gelen mal', style: bilgiStili.copyWith(fontSize: 12.5))),
            Text('${yolda.round()} ${s.meslek.sektor.urun}', style: const TextStyle(color: mavi, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          ]),
        ],
        if (s.raftakiler.any((i) => !o.stokta(s, i)) && s.stok >= 1) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.warning_amber_rounded, size: 16, color: turuncu),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Biten ürün: ${s.raftakiler.where((i) => !o.stokta(s, i)).map((i) => urunleri(s.meslek)[i].ad).join(', ')}',
                  maxLines: 2, style: bilgiStili.copyWith(fontSize: 12.5, color: turuncu)),
            ),
          ]),
        ],
        if (s.var_('mudur')) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.badge_rounded, size: 16, color: mor),
            const SizedBox(width: 6),
            Expanded(child: Text('Müdür stok azalınca kendisi sipariş verir.', style: bilgiStili.copyWith(fontSize: 12.5))),
          ]),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: OyunButonu(
              ikon: Icons.shopping_cart_checkout_rounded,
              onTap: () => alttanAc(context, (_) => SiparisFormu(o, hedef: Hedef.sube(s))),
              child: const Text('SİPARİŞ VER'),
            ),
          ),
          if (depoda) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OyunButonu(
                renk: mavi,
                ikon: Icons.warehouse_rounded,
                onTap: () => alttanAc(context, (_) => SevkFormu(o, sube: s)),
                child: const Text('DEPODAN'),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 10),
        OyunButonu(
          renk: mor,
          yukseklik: 44,
          ikon: Icons.view_list_rounded,
          onTap: () => alttanAc(context, (_) => UrunStoguSayfasi(o, s)),
          child: const FittedBox(child: Text('ÜRÜN STOĞU, KURALLAR, RAPOR')),
        ),
      ]),
    );
  }
}

/// Rafta (menüde) hangi ürünlerin duracağı seçilir.
class _RafKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _RafKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final (baslik, tekil) = rafSozu(s.meslek.sektor);
    final urunListesi = urunleri(s.meslek);
    final dolu = s.raftakiler.length;
    final yer = rafSayisi(s.seviye);
    final etki = ((o.rafEtkisi(s) - 1) * 100).round();
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Baslik(Icons.grid_view_rounded, baslik,
            renk: mor,
            alt: '$dolu / $yer $tekil dolu${yer < urunSayisi ? ' • Büyüttükçe yeni $tekil açılır' : ''}',
            sag: etki == 0 ? null : Cip('${etki > 0 ? '+' : '-'}%${etki.abs()} müşteri', renk: etki > 0 ? yesil : kirmizi)),
        const SizedBox(height: 12),
        for (var i = 0; i < urunListesi.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(child: _urun(context, i, tekil)),
              const SizedBox(width: 8),
              Expanded(child: _urun(context, i + 1, tekil)),
            ]),
          ),
        Text(dolu < yer ? 'Boş yerin var: bir ürüne dokunup ekle.' : 'Değiştirmek için seçili birine dokunup çıkar, yenisini ekle.',
            style: bilgiStili.copyWith(fontSize: 11.5)),
      ]),
    );
  }

  Widget _urun(BuildContext context, int i, String tekil) {
    final u = urunleri(s.meslek)[i];
    final secili = s.raftakiler.contains(i);
    final mevsimi = u.mevsim == null ? null : const ['Kışın', 'İlkbaharda', 'Yazın', 'Sonbaharda'][u.mevsim!];
    final simdi = u.mevsim == o.tarih.mevsim;
    return Material(
      color: secili ? mor.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.03),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: secili ? mor : cizgi)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (!o.rafDegistir(s, i)) {
            bildir(context, secili ? 'En az bir ürün kalmalı.' : 'Yer kalmadı. Önce birini çıkar ya da dükkanı büyüt.');
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(children: [
            Text(u.ikon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 7),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.ad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: secili ? Colors.white : soluk)),
                Text(mevsimi == null ? tl(o.urunFiyati(s, i)) : '${tl(o.urunFiyati(s, i))} • $mevsimi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: simdi ? yesil : soluk, fontWeight: simdi ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
            Icon(secili ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded, size: 16, color: secili ? mor : soluk),
          ]),
        ),
      ),
    );
  }
}

/// Raftaki her ürünün fiyatı ayrı ayarlanır; pahalı ürün yavaş satar.
class _FiyatKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _FiyatKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final kar = o.netFiyat(s) - o.tahminiMaliyet(s);
    final dakikada = o.satisHizi(s) * 60 * kar;
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Baslik(Icons.sell_rounded, 'Fiyatlar', renk: altin, alt: 'Pahalı satarsan mal geç biter, ucuz satarsan çabuk'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _MiniBilgi('Mal biter', s.stok < 1 ? 'Raf boş' : sureYazi(o.stokSuresi(s)), renk: s.stok < 1 ? kirmizi : Colors.white)),
          Expanded(child: _MiniBilgi('Dakikada kâr', tl(dakikada), renk: dakikada >= 0 ? yesil : kirmizi)),
          Expanded(child: _MiniBilgi('Ürün başı marj', yuzde(kar / o.netFiyat(s), basamak: 0), renk: kar >= 0 ? yesil : kirmizi)),
        ]),
        const SizedBox(height: 12),
        OyunButonu(
          renk: mavi,
          ikon: Icons.query_stats_rounded,
          onTap: () => alttanAc(context, (_) => UrunPiyasaSayfasi(o, s)),
          child: const Text('PİYASA ANALİZİ'),
        ),
        for (final i in s.raftakiler) _urun(i),
      ]),
    );
  }

  Widget _urun(int i) {
    final u = urunleri(s.meslek)[i];
    final c = s.carpan(i);
    final (hiz, renk) = c <= 0.9
        ? ('Çok hızlı satar', yesil)
        : c <= 1.04
            ? ('Normal satar', mavi)
            : c <= 1.2
                ? ('Yavaş satar', altin)
                : c <= 1.35
                    ? ('Çok yavaş satar', turuncu)
                    : ('Neredeyse satmaz', kirmizi);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(height: 22),
      Row(children: [
        Text(u.ikon, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 8),
        Expanded(child: Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili)),
        Text(tl(o.urunFiyati(s, i)), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 17, fontFeatures: rakam)),
      ]),
      Slider(
        key: ValueKey('fiyat$i'),
        value: c.clamp(enDusukCarpan, tavanCarpan),
        min: enDusukCarpan,
        max: tavanCarpan,
        divisions: 16,
        onChanged: (v) => o.urunFiyatAyarla(s, i, v),
      ),
      Row(children: [
        Expanded(
          child: Text('Piyasa ${tl(o.urunPiyasaFiyati(s, i))} • Tavan ${tl(o.urunTavanFiyati(s, i))}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5)),
        ),
        const SizedBox(width: 8),
        Text(hiz, style: TextStyle(color: renk, fontSize: 11.5, fontWeight: FontWeight.w800)),
      ]),
    ]);
  }
}

class _MiniBilgi extends StatelessWidget {
  final String ad, deger;
  final Color renk;
  const _MiniBilgi(this.ad, this.deger, {this.renk = Colors.white});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(ad, style: const TextStyle(color: soluk, fontSize: 11)),
        const SizedBox(height: 2),
        Text(deger, textAlign: TextAlign.center, style: TextStyle(color: renk, fontWeight: FontWeight.w800, fontSize: 13.5, fontFeatures: rakam)),
      ]);
}

class _MemnuniyetKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _MemnuniyetKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) => Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.reviews_rounded, 'Müşteri memnuniyeti',
              renk: altin,
              alt: 'Memnun müşteri tekrar gelir. Talebe etkisi: ${s.memnuniyet >= 2.5 ? '+' : '-'}${yuzde((0.1 * s.memnuniyet - 0.25).abs(), basamak: 0)}',
              sag: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(s.memnuniyet.toStringAsFixed(1).replaceAll('.', ','), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Yildizlar(s.memnuniyet, boyut: 14),
              ])),
          const SizedBox(height: 10),
          for (final (y, iyi) in o.yorumlar(s))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(iyi ? Icons.thumb_up_alt_rounded : Icons.thumb_down_alt_rounded, size: 15, color: iyi ? yesil : kirmizi),
                const SizedBox(width: 8),
                Expanded(child: Text('"$y"', style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: Color(0xFFC9D0EC)))),
              ]),
            ),
        ]),
      );
}

class _ReklamKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _ReklamKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final etki = o.reklamEtkisi(s);
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Baslik(Icons.campaign_rounded, 'Reklam',
            renk: turuncu,
            alt: etki > 0 ? '${s.reklam} yayında • ${s.reklamBitis - o.bugun} dk kaldı' : 'Kampanya süresince müşteri artar',
            sag: etki > 0 ? Cip('+${(etki * 100).round()}% müşteri', renk: yesil) : null),
        if (etki <= 0) ...[
          const SizedBox(height: 10),
          for (final r in reklamlar)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Text(r.ikon, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text('${r.gun} dk • +%${(r.etki * 100).round()} müşteri', style: bilgiStili.copyWith(fontSize: 11.5)),
                  ]),
                ),
                SizedBox(
                  width: 110,
                  child: OyunButonu(
                    yukseklik: 36,
                    renk: turuncu,
                    onTap: o.para >= o.reklamUcreti(s, r) ? () => o.reklamVer(s, r) : null,
                    child: FittedBox(child: Text(tl(o.reklamUcreti(s, r)), style: const TextStyle(fontSize: 12.5))),
                  ),
                ),
              ]),
            ),
        ],
      ]),
    );
  }
}

class _BuyutKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final Kutla kutla;
  const _BuyutKarti(this.o, this.s, this.kutla);

  @override
  Widget build(BuildContext context) {
    final u = o.yukseltmeUcreti(s);
    return Kutu(
      child: Column(children: [
        Row(children: [
          const Simge(Icons.upgrade_rounded, renk: turuncu, boyut: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dükkanı büyüt', style: baslikStili.copyWith(fontSize: 15.5)),
              Text('Seviye ${s.seviye} → ${s.seviye + 1} • +%30 kapasite, +%40 depo, +%20 müşteri${s.seviye < urunSayisi - enAzRaf + 1 ? ', +1 ${rafSozu(s.meslek.sektor).$2}' : ''}. Kira ve fatura biraz artar.', style: bilgiStili),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 1; i <= 12; i++)
            Expanded(
              child: Container(
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: i <= s.seviye ? turuncu : Colors.white.withValues(alpha: 0.08),
                  boxShadow: [if (i == s.seviye) BoxShadow(color: turuncu.withValues(alpha: 0.7), blurRadius: 6)],
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        OyunButonu(
          renk: turuncu,
          ikon: Icons.arrow_upward_rounded,
          onTap: o.para >= u
              ? () {
                  if (o.yukselt(s)) {
                    Ses.seviye();
                    kutla('Seviye ${s.seviye}\nDükkan büyüdü');
                  }
                }
              : null,
          child: Text('BÜYÜT  •  ${tl(u)}'),
        ),
      ]),
    );
  }
}

class _MulkKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final Kutla kutla;
  const _MulkKarti(this.o, this.s, this.kutla);

  @override
  Widget build(BuildContext context) {
    final fiyat = o.mulkFiyati(s);
    final kira = o.kiraBrut(s);
    return Kutu(
      kenar: s.mulk ? yesil : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Baslik(Icons.home_work_rounded, s.mulk ? 'Bina senin' : 'Binayı satın al',
            renk: yesil,
            alt: s.mulk
                ? 'Değeri ${tl(s.mulkDegeri)} • enflasyonla birlikte artıyor'
                : '30 dakikada bir ödediğin ${tl(kira)} kira biter • fiyat yıllık kiranın ${mulkKiraCarpani.round()} katı'),
        const SizedBox(height: 12),
        if (s.mulk)
          OyunButonu(
            renk: const Color(0xFF2B3463),
            onTap: () async {
              final evet = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Binayı sat?'),
                  content: Text('${tl(o.mulkSatisTutari(s))} eline geçer (%3 masraf). Sonrasında 30 dakikada bir ${tl(kira)} kira ödersin.',
                      style: const TextStyle(color: soluk)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sat')),
                  ],
                ),
              );
              if (evet == true) o.mulkSat(s);
            },
            child: Text('BİNAYI SAT  •  ${tl(o.mulkSatisTutari(s))}'),
          )
        else
          OyunButonu(
            renk: yesil,
            ikon: Icons.key_rounded,
            onTap: o.para >= fiyat
                ? () {
                    if (o.mulkAl(s)) kutla('Tapu senin!\n${s.ad} binası');
                  }
                : null,
            child: Text('SATIN AL  •  ${tl(fiyat)}'),
          ),
      ]),
    );
  }
}

class _CalisanKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final Calisan c;
  const _CalisanKarti(this.o, this.s, this.c);

  @override
  Widget build(BuildContext context) {
    final var_ = s.var_(c.id);
    final renk = _calisanRenkleri[c.id] ?? ana;
    return Kutu(
      kenar: var_ ? renk : null,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Simge(_calisanIkonlari[c.id] ?? Icons.person_rounded, renk: renk, boyut: 40),
          const Spacer(),
          if (var_) const Icon(Icons.verified_rounded, color: yesil, size: 20),
        ]),
        const SizedBox(height: 8),
        Text(c.ad, style: baslikStili),
        const SizedBox(height: 2),
        Expanded(child: Text(c.bilgi, maxLines: 4, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5, height: 1.3))),
        Text('${tl(o.maas(c))} / ay', style: const TextStyle(color: altin, fontSize: 12.5, fontWeight: FontWeight.w800, fontFeatures: rakam)),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: var_
              ? OyunButonu(yukseklik: 38, renk: const Color(0xFF4A2236), onTap: () => o.istenCikar(s, c), child: const Text('İŞTEN ÇIKAR'))
              : OyunButonu(
                  yukseklik: 38,
                  onTap: () {
                    if (o.iseAl(s, c)) Ses.al();
                  },
                  child: const Text('İŞE AL'),
                ),
        ),
      ]),
    );
  }
}

class _Anahtar extends StatelessWidget {
  final Color renk;
  final String ad;
  const _Anahtar(this.renk, this.ad);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(ad, style: bilgiStili.copyWith(fontSize: 11.5)),
      ]);
}

class _Yakinda extends StatelessWidget {
  final IconData ikon;
  final String ad, bilgi;
  final Color renk;
  const _Yakinda(this.ikon, this.ad, this.bilgi, this.renk);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 200,
        child: Kutu(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Simge(ikon, renk: renk, boyut: 38),
              const Spacer(),
              const Icon(Icons.lock_clock_rounded, size: 18, color: soluk),
            ]),
            const SizedBox(height: 10),
            Text(ad, style: baslikStili),
            const SizedBox(height: 3),
            Expanded(child: Text(bilgi, style: bilgiStili.copyWith(fontSize: 11.5, height: 1.3))),
            const Cip('Güncelleme ile gelecek', renk: ana),
          ]),
        ),
      );
}

class HaritaSayfasi extends StatefulWidget {
  final Oyun o;
  final Kutla kutla;
  final VoidCallback onSubeyeGit;
  const HaritaSayfasi(this.o, {super.key, required this.kutla, required this.onSubeyeGit});

  @override
  State<HaritaSayfasi> createState() => _HaritaSayfasiState();
}

class _HaritaSayfasiState extends State<HaritaSayfasi> {
  late int secili = widget.o.sube.plaka;

  Future<void> _subeAc(Il il) async {
    final o = widget.o;
    final m = await Navigator.of(context).push<Meslek>(MaterialPageRoute(builder: (_) => _YeniSube(o, il)));
    if (m == null || !mounted) return;
    String? yeni;
    if (o.zincirAdi(m) == null) {
      if (o.para < o.subeUcreti(il, m)) {
        bildir(context, '${m.ad} için ${tl(o.subeUcreti(il, m))} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
        return;
      }
      yeni = await zincirAdiSor(context, m, hata: o.zincirAdiHatasi);
      if (yeni == null || !mounted) return;
    }
    if (o.subeAc(m, il, yeniZincir: yeni)) {
      Ses.seviye();
      widget.onSubeyeGit();
      widget.kutla('Yeni şube açıldı\n${o.sube.ad} • ${il.ad}');
    } else {
      bildir(context, '${m.ad} için ${tl(o.subeUcreti(il, m))} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
    }
  }

  String _kat(double x) => '×${x.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ',')}';

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final il = ilBul(secili);
    final enUcuz = o.subeUcreti(il, tumMeslekler.firstWhere((m) => m.kademe == 0));
    final burada = o.subeler.where((s) => s.plaka == il.plaka).length;
    final depo = o.depolar.any((d) => d.plaka == il.plaka);
    return ListView(padding: sayfaBoslugu, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Türkiye', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            Text('${o.ilSayisi} ilde ${o.subeler.length} şube • ${o.depolar.length} depo • ${o.fabrikalar.length} fabrika', style: bilgiStili),
          ]),
        ),
        Cip('${81 - o.ilSayisi} il seni bekliyor', renk: ana, ikon: Icons.explore_rounded),
      ]),
      const SizedBox(height: 12),
      TurkiyeHaritasi(
          secili: secili,
          subeli: o.subeler.map((s) => s.plaka).toSet(),
          fabrikali: o.fabrikalar.map((f) => f.plaka).toSet(),
          onSec: (x) => setState(() => secili = x.plaka)),
      const SizedBox(height: 12),
      Kutu(
        child: Column(children: [
          Row(children: [
            Plaka(il.plaka),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(il.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text('${il.bolge} • ${il.ozet}', style: bilgiStili),
              ]),
            ),
            if (depo) const Cip('Depon var', renk: mavi, ikon: Icons.warehouse_rounded),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _IlBilgi('Müşteri', _kat(il.talep), Icons.groups_rounded, yesil)),
            const SizedBox(width: 8),
            Expanded(child: _IlBilgi('Kira', tl(temelKira * il.kira * o.endeks), Icons.home_work_rounded, turuncu)),
            const SizedBox(width: 8),
            Expanded(child: _IlBilgi('Şuben', '$burada', Icons.storefront_rounded, ana)),
          ]),
          const SizedBox(height: 14),
          OyunButonu(
            ikon: Icons.add_business_rounded,
            onTap: o.para >= enUcuz ? () => _subeAc(il) : null,
            child: Text(o.para >= enUcuz ? 'BURAYA ŞUBE AÇ' : 'ŞUBE İÇİN EN AZ ${tl(enUcuz)}'),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      FabrikaIlKarti(o, il),
      const Bolum('Şubelerim', alt: 'Basınca Dükkan sekmesinde açılır.'),
      for (var i = 0; i < o.subeler.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            onTap: () {
              o.subeSec(i);
              widget.onSubeyeGit();
            },
            child: Kutu(
              padding: const EdgeInsets.all(12),
              kenar: i == o.aktif ? ana : null,
              child: Row(children: [
                EmojiSimge(o.subeler[i].meslek.ikon, renk: o.subeler[i].meslek.sektor.renk),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.subeler[i].ad, style: baslikStili),
                    Text('${o.subeler[i].meslek.ad} • ${o.subeler[i].il.ad}', style: bilgiStili),
                    const SizedBox(height: 6),
                    Row(children: [
                      Cip('Sv. ${o.subeler[i].seviye}', renk: altin, ikon: Icons.star_rounded),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Cip('${o.subeler[i].stok.floor()}/${o.subeler[i].kapasite}',
                            renk: o.subeler[i].stok < 1 ? kirmizi : mavi, ikon: Icons.inventory_2_rounded),
                      ),
                    ]),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: soluk),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _IlBilgi extends StatelessWidget {
  final String ad, deger;
  final IconData ikon;
  final Color renk;
  const _IlBilgi(this.ad, this.deger, this.ikon, this.renk);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: renk.withValues(alpha: 0.2)),
        ),
        child: Row(children: [
          Icon(ikon, size: 18, color: renk),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, style: const TextStyle(color: soluk, fontSize: 10.5, fontWeight: FontWeight.w600)),
              FittedBox(child: Text(deger, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: rakam))),
            ]),
          ),
        ]),
      );
}

class _YeniSube extends StatelessWidget {
  final Oyun o;
  final Il il;
  const _YeniSube(this.o, this.il);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: zemin,
        body: Arkaplan(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                    child: Row(children: [
                      IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${il.ad} şubesi', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                          const Text('Ne açacaksın? Var olan zincirler numarayla açılır.', style: bilgiStili),
                        ]),
                      ),
                      Plaka(il.plaka),
                    ]),
                  ),
                  Expanded(
                    child: MeslekSecici(
                      deger: o.enYuksekDeger,
                      ucret: (m) => o.subeUcreti(il, m),
                      zincir: (m) {
                        final z = o.zincirAdi(m);
                        if (z == null) return null;
                        return '$z ${o.subeler.where((s) => s.meslekAdi == m.ad).length + 1}';
                      },
                      onSec: (m) => Navigator.of(context).pop(m),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class SiralamaSayfasi extends StatefulWidget {
  final Oyun o;
  const SiralamaSayfasi(this.o, {super.key});

  @override
  State<SiralamaSayfasi> createState() => _SiralamaSayfasiState();
}

class _SiralamaSayfasiState extends State<SiralamaSayfasi> {
  bool ilBazli = false;
  Future<List<Skor>>? _gercek;

  static const _rakipler = [
    'Yıldız Ticaret', 'Anadolu Grup', 'Boğaz Holding', 'Kardeşler Gıda', 'Toros AŞ', 'Ege Pazarlama',
    'Usta Eller', 'Karadeniz Lojistik', 'Başkent Yapı', 'Güneş Tarım', 'Çınar Mağazaları', 'Mavi Deniz Turizm',
  ];

  @override
  void initState() {
    super.initState();
    _getir();
  }

  void _getir() {
    if (!Online.girisYapildi) return;
    final plaka = ilBazli ? widget.o.subeler.first.plaka : null;
    _gercek = Online.gonder(widget.o).then((_) => Online.siralama(plaka: plaka));
  }

  List<Skor> _ornek() {
    final o = widget.o;
    final r = Random(ilBazli ? o.subeler.first.plaka : 99);
    final tavan = ilBazli ? 5e7 : 5e9;
    return [
      for (final ad in _rakipler) Skor(ad, r.nextInt(64), 400000 * pow(tavan / 400000, r.nextDouble()).toDouble(), false),
      Skor(o.sirketAdi, o.logo, o.deger, true),
    ]..sort((a, b) => b.deger.compareTo(a.deger));
  }

  Widget _liste(List<Skor> l) {
    final ben = l.indexWhere((s) => s.ben);
    final kursu = l.length >= 3;
    return Column(children: [
      if (kursu) _Kursu(l.take(3).toList()),
      if (ben >= 3) Padding(padding: const EdgeInsets.only(bottom: 10), child: Cip('Sen ${ben + 1}. sıradasın', renk: ana, ikon: Icons.person_pin_circle_rounded)),
      for (final (i, s) in l.indexed)
        if (!kursu || i >= 3) _satir(i, s),
    ]);
  }

  Widget _satir(int i, Skor s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Kutu(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          kenar: s.ben ? ana : null,
          child: Row(children: [
            SizedBox(
              width: 30,
              child: Text('${i + 1}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: soluk, fontFeatures: rakam)),
            ),
            const SizedBox(width: 6),
            Amblem(s.logo, boyut: 34),
            const SizedBox(width: 10),
            Expanded(child: Text(s.ben ? '${s.ad} (sen)' : s.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text(tl(s.deger), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final il = widget.o.subeler.first.il;
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            Row(children: [
              IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
              const SizedBox(width: 4),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Sıralama', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                  Text('Şirket değerine göre en büyükler', style: bilgiStili),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(value: false, label: Text('Türkiye'), icon: Icon(Icons.public_rounded)),
                ButtonSegment(value: true, label: Text(il.ad), icon: const Icon(Icons.place_rounded)),
              ],
              selected: {ilBazli},
              onSelectionChanged: (v) => setState(() {
                ilBazli = v.first;
                _getir();
              }),
            ),
            const SizedBox(height: 14),
            if (!Online.girisYapildi) ...[
              Kutu(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded, color: soluk, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Online.hazir ? 'Gerçek sıralama için Holding sekmesinden giriş yap. Aşağıdakiler örnektir.' : 'Online sunucu bağlı değil; rakipler örnektir.',
                      style: bilgiStili,
                    ),
                  ),
                ]),
              ),
              _liste(_ornek()),
            ] else
              FutureBuilder<List<Skor>>(
                future: _gercek,
                builder: (_, a) {
                  if (a.hasError) {
                    return Column(children: [
                      const Padding(padding: EdgeInsets.all(16), child: Text('Sıralama alınamadı. İnternetini kontrol et.')),
                      OyunButonu(onTap: () => setState(_getir), child: const Text('TEKRAR DENE')),
                    ]);
                  }
                  if (!a.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
                  return _liste(a.data!);
                },
              ),
          ]),
        ),
      ),
    );
  }
}

/// İlk üç için kürsü.
class _Kursu extends StatelessWidget {
  final List<Skor> ilk;
  const _Kursu(this.ilk);

  static const _renkler = [Color(0xFFFFD25E), Color(0xFFCFD8E8), Color(0xFFE0A170)];

  Widget _basamak(int sira, double yukseklik) {
    final s = ilk[sira];
    final renk = _renkler[sira];
    return Expanded(
      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (sira == 0) const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD25E), size: 26),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: renk, width: 2),
            boxShadow: [BoxShadow(color: renk.withValues(alpha: 0.4), blurRadius: 16)],
          ),
          child: Amblem(s.logo, boyut: sira == 0 ? 54 : 44),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(s.ben ? 'Sen' : s.ad,
              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
        FittedBox(child: Text(tl(s.deger), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 12.5, fontFeatures: rakam))),
        const SizedBox(height: 8),
        Container(
          height: yukseklik,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [renk.withValues(alpha: 0.4), renk.withValues(alpha: 0.03)]),
            border: Border(top: BorderSide(color: renk, width: 2)),
          ),
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 8),
          child: Text('${sira + 1}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: renk)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16, top: 18),
        child: SizedBox(height: 250, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [_basamak(1, 70), _basamak(0, 100), _basamak(2, 50)])),
      );
}

class HoldingSayfasi extends StatelessWidget {
  final Oyun o;
  final VoidCallback onSifirla;
  final Kutla kutla;
  const HoldingSayfasi(this.o, {super.key, required this.onSifirla, required this.kutla});

  Future<void> _sor(BuildContext context) async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hesabı sıfırla?'),
        content: const Text(
            'Şirketin, paran, şubelerin ve sohbet mesajların silinir. Oyuncu ID\'n de silinir, sana yeni bir ID verilir ve baştan başlarsın.\n\n'
            'Satın aldığın paralar geri gelmez; reklamsız paketin kalır. Bu işlem geri alınamaz.',
            style: TextStyle(color: soluk)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sıfırla', style: TextStyle(color: kirmizi))),
        ],
      ),
    );
    if (evet == true) onSifirla();
  }

  @override
  Widget build(BuildContext context) {
    final a = o.asama;
    final ilk = o.degerGecmisi.first;
    final degisim = o.deger - ilk;
    return ListView(padding: sayfaBoslugu, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A2F7A), Color(0xFF1A1E52), Color(0xFF121638)]),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [BoxShadow(color: mor.withValues(alpha: 0.25), blurRadius: 40, offset: const Offset(0, 10))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Amblem(o.logo, boyut: 60),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.sirketAdi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                const SizedBox(height: 4),
                Cip('${asamalar[a].ikon} ${asamalar[a].ad}', renk: altin),
              ]),
            ),
          ]),
          const SizedBox(height: 20),
          const Text('ŞİRKET DEĞERİ (NET VARLIK)', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Flexible(
              child: FittedBox(
                child: SayanYazi(o.deger, bicim: tl, stil: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
              ),
            ),
            const SizedBox(width: 10),
            Padding(padding: const EdgeInsets.only(bottom: 7), child: Cip('${degisim >= 0 ? '▲' : '▼'} ${tl(degisim.abs())}', renk: degisim >= 0 ? yesil : kirmizi)),
          ]),
          const SizedBox(height: 14),
          DegerGrafigi([...o.degerGecmisi, o.deger]),
        ]),
      ),
      const SizedBox(height: 12),
      GridView.count(
        padding: EdgeInsets.zero,
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.9,
        children: [
          _Istatistik('Kasadaki para', tl(o.para), Icons.account_balance_wallet_rounded, altin),
          _Istatistik('Kâr / 30 dk', _isaretli(o.aylikKar), o.aylikKar >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, o.aylikKar >= 0 ? yesil : kirmizi),
          _Istatistik('Şubeler', '${o.subeler.length} şube • ${o.ilSayisi} il', Icons.storefront_rounded, ana),
          _Istatistik('Toplam ciro', tl(o.toplamSatis), Icons.receipt_long_rounded, mavi),
        ],
      ),
      const SizedBox(height: 12),
      GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SiralamaSayfasi(o))),
        child: Kutu(
          kenar: altin,
          padding: const EdgeInsets.all(14),
          child: const Row(children: [
            Simge(Icons.emoji_events_rounded, renk: altin, boyut: 44),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sıralama', style: baslikStili),
                Text('Türkiye ve il sıralamasında yerini gör', style: bilgiStili),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
      const Bolum('Hedefler', alt: '30 dakikada bir yenilenir; tamamlayınca ödülünü al.'),
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Column(children: [
          for (final (i, h) in o.hedefler.indexed) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Text(h.ikon, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(h.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const SizedBox(height: 6),
                    Ilerleme(h.hedef <= 0 ? 1 : (h.durum(o) / h.hedef).clamp(0.0, 1.0), renk: h.tamam(o) ? yesil : ana, kalinlik: 5),
                  ]),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 92,
                  child: h.alindi
                      ? const Center(child: Icon(Icons.check_circle_rounded, color: yesil))
                      : OyunButonu(
                          yukseklik: 38,
                          renk: yesil,
                          onTap: h.tamam(o)
                              ? () {
                                  if (o.hedefOdulunuAl(h)) {
                                    Ses.odul();
                                    kutla('Hedef tamam\n+${tl(h.odul)}');
                                  }
                                }
                              : null,
                          child: FittedBox(child: Text(h.tamam(o) ? 'AL' : tl(h.odul))),
                        ),
                ),
              ]),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      GelirTablosu(o),
      Bolum('Başarımlar', alt: '${o.kazanilan.length}/${basarimlar.length} kazanıldı'),
      GridView.count(
        padding: EdgeInsets.zero,
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
        children: [
          for (final b in basarimlar)
            Tooltip(
              message: '${b.aciklama} (${tl(b.odul)})',
              triggerMode: TooltipTriggerMode.tap,
              child: _Rozet(b, o.kazanilan.contains(b.id)),
            ),
        ],
      ),
      const Bolum('Holdinge giden yol', alt: 'Her aşama yeni bir unvan getirir.'),
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
        child: Column(children: [
          for (var i = 0; i < asamalar.length; i++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: i <= a ? altinGecis : null,
                      color: i <= a ? null : Colors.white.withValues(alpha: 0.06),
                      border: Border.all(color: i == a ? Colors.white : cizgi, width: i == a ? 2 : 1),
                      boxShadow: [if (i == a) BoxShadow(color: altin.withValues(alpha: 0.6), blurRadius: 12)],
                    ),
                    child: Center(
                      child: i < a ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF3A2200)) : Text(asamalar[i].ikon, style: const TextStyle(fontSize: 15)),
                    ),
                  ),
                  if (i < asamalar.length - 1)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        color: i < a ? altin.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5, bottom: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(asamalar[i].ad, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: i <= a ? Colors.white : soluk)),
                        if (i == a) ...[const SizedBox(width: 8), const Cip('Şu an', renk: altin)],
                      ]),
                      Text(i == 0 ? 'Başlangıç' : '${asamalar[i].sube} şube • ${asamalar[i].il} il • ${tl(asamalar[i].deger)} değer', style: bilgiStili),
                    ]),
                  ),
                ),
              ]),
            ),
        ]),
      ),
      const Bolum('Meslek kilitleri', alt: 'Şirket değerin arttıkça yeni meslekler açılır.'),
      for (var k = 0; k < kademeler.length; k++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Builder(builder: (_) {
            final acik = o.enYuksekDeger >= kademeler[k].gerekenDeger;
            final meslekler = tumMeslekler.where((m) => m.kademe == k).toList();
            return Kutu(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Simge(acik ? Icons.lock_open_rounded : Icons.lock_rounded, renk: acik ? yesil : soluk, boyut: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(kademeler[k].ad, style: baslikStili),
                      Text(k == 0 ? 'Baştan açık • ${meslekler.length} meslek' : '${tl(kademeler[k].gerekenDeger)} değerde • ${meslekler.length} meslek', style: bilgiStili),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                Opacity(
                  opacity: acik ? 1 : 0.45,
                  child: Text(meslekler.map((m) => m.ikon).join('  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18)),
                ),
                if (!acik) ...[
                  const SizedBox(height: 10),
                  Ilerleme(o.enYuksekDeger / kademeler[k].gerekenDeger, renk: ana, kalinlik: 6),
                ],
              ]),
            );
          }),
        ),
      const Bolum('Yakında', alt: 'Oyuncular arası özellikler güncellemeyle açılacak.'),
      SizedBox(
        height: 190,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          if (!Ozellikler.ticaret) const _Yakinda(Icons.swap_horiz_rounded, 'Ticaret', 'Çiftçi fırına buğday, besici kasaba et satacak.', mavi),
          const SizedBox(width: 10),
          if (!Ozellikler.ortaklik) const _Yakinda(Icons.handshake_rounded, 'Ortaklıklar', 'Diğer patronlarla dev projeler kur.', mor),
          const SizedBox(width: 10),
          if (!Ozellikler.ihale) const _Yakinda(Icons.gavel_rounded, 'İhaleler', 'Büyük işleri almak için teklif yarışı.', turuncu),
        ]),
      ),
      const Bolum('Hesap ve ayarlar'),
      Kutu(
        child: Column(children: [
          if (Online.girisYapildi)
            Row(children: [
              const Simge(Icons.cloud_done_rounded, renk: yesil, boyut: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Bulut kaydı açık', style: baslikStili),
                  Text(Online.kullanici!.email ?? 'hesabın', style: bilgiStili),
                ]),
              ),
              TextButton(onPressed: Online.cikis, child: const Text('Çıkış')),
            ])
          else ...[
            const Row(children: [
              Simge(Icons.cloud_off_rounded, renk: soluk, boyut: 38),
              SizedBox(width: 12),
              Expanded(child: Text('Giriş yaparsan ilerlemen bulutta saklanır ve gerçek sıralamaya girersin.', style: bilgiStili)),
            ]),
            const SizedBox(height: 14),
            const GirisButonlari(),
          ],
          const Divider(height: 20),
          const HesapKarti(),
          const Divider(height: 20),
          Row(children: [
            const Simge(Icons.volume_up_rounded, renk: ana, boyut: 38),
            const SizedBox(width: 12),
            const Expanded(child: Text('Ses efektleri', style: baslikStili)),
            Switch(value: o.sesAcik, onChanged: o.sesAyarla),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: () => _sor(context),
          icon: const Icon(Icons.restart_alt_rounded, color: kirmizi, size: 18),
          label: const Text('Hesabı sıfırla', style: TextStyle(color: kirmizi)),
        ),
      ),
    ]);
  }
}

class _Rozet extends StatelessWidget {
  final Basarim b;
  final bool kazanildi;
  const _Rozet(this.b, this.kazanildi);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: kazanildi
              ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [altin.withValues(alpha: 0.28), altin.withValues(alpha: 0.06)])
              : null,
          color: kazanildi ? null : Colors.white.withValues(alpha: 0.03),
          border: Border.all(color: kazanildi ? altin.withValues(alpha: 0.6) : cizgi),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Opacity(opacity: kazanildi ? 1 : 0.3, child: Text(b.ikon, style: const TextStyle(fontSize: 26))),
          const SizedBox(height: 6),
          Text(b.ad,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: kazanildi ? Colors.white : soluk, height: 1.15)),
        ]),
      );
}

class _Istatistik extends StatelessWidget {
  final String ad, deger;
  final IconData ikon;
  final Color renk;
  const _Istatistik(this.ad, this.deger, this.ikon, this.renk);

  @override
  Widget build(BuildContext context) => Kutu(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Simge(ikon, renk: renk, boyut: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              FittedBox(
                child: Text(deger, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: renk == ana || renk == mavi ? Colors.white : renk, fontFeatures: rakam)),
              ),
            ]),
          ),
        ]),
      );
}
