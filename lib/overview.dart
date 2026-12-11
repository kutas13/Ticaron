// Ana ekran: şirketin yönetim paneli.
import 'dart:math';

import 'package:flutter/material.dart';

import 'chat_ui.dart';
import 'data.dart';
import 'game.dart';
import 'home.dart';
import 'parts.dart';
import 'sound.dart';
import 'store_ui.dart';
import 'theme.dart';

/// Ana ekrandan açılan sayfaların sıra numaraları.
abstract final class Sayfa {
  static const panel = 0, dukkan = 1, harita = 2, gorevler = 3, depo = 4, banka = 5, merkez = 6;
}

class Panel extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  final ValueChanged<int> onGit;

  /// Bir işletmenin ayrıntı sayfasını açar.
  final ValueChanged<Sube> onDukkan;
  const Panel(this.o, {super.key, required this.kutla, required this.onGit, required this.onDukkan});

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now();
    final odulVar = o.odulHazir(simdi) || o.sandikHazir(simdi) || o.seviyeOduluVar || o.gorevTamam;
    void ac(Widget sayfa) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => sayfa));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
      _DegerKarti(o),
      const SizedBox(height: 12),
      _KasaKarti(o, kutla),
      const _Bolum('İŞLETMELERİM'),
      Kutu(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final s in o.subeler) ...[_IsletmeSatiri(o, s, () => onDukkan(s)), const Divider(height: 1)],
          ListTile(
            onTap: () => onGit(Sayfa.harita),
            leading: const Simge(Icons.add_rounded, renk: ana, boyut: 44),
            title: const Text('Yeni işletme aç', style: baslikStili),
            subtitle: Text('Yatırım: ${tl(o.subeUcreti(o.sube.il, o.sube.meslek))}', style: bilgiStili),
            trailing: const Icon(Icons.chevron_right_rounded, color: soluk),
          ),
        ]),
      ),
      const _Bolum('YÖNETİM'),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
        children: [
          _Kisayol(Icons.task_alt_rounded, 'Görevler', () => onGit(Sayfa.gorevler), isaret: odulVar),
          _Kisayol(Icons.map_outlined, 'Harita', () => onGit(Sayfa.harita)),
          _Kisayol(Icons.warehouse_outlined, 'Depo', () => onGit(Sayfa.depo)),
          _Kisayol(Icons.account_balance_outlined, 'Banka', () => onGit(Sayfa.banka)),
          _Kisayol(Icons.domain_outlined, 'Merkez', () => onGit(Sayfa.merkez)),
          _Kisayol(Icons.forum_outlined, 'Sohbet', () => ac(SohbetSayfasi(o))),
          _Kisayol(Icons.shopping_bag_outlined, 'Mağaza', () => ac(MagazaSayfasi(o))),
          _Kisayol(Icons.play_circle_outline_rounded, 'Sponsor', () => paraReklami(context, o)),
        ],
      ),
    ]);
  }
}

class _Bolum extends StatelessWidget {
  final String yazi;
  const _Bolum(this.yazi);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
        child: Text(yazi, style: const TextStyle(color: soluk, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
      );
}

/// Şirket değeri, temel göstergeler ve seviye.
class _DegerKarti extends StatelessWidget {
  final Oyun o;
  const _DegerKarti(this.o);

  static const _acik = Color(0xFF9FB0CC);

  Widget _gosterge(String ad, String deger, [Color renk = Colors.white]) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ad, style: const TextStyle(color: _acik, fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(deger, style: TextStyle(color: renk, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final sv = o.patronSeviyesi;
    final alt = GunlukSistem.seviyeEsigi(sv), ust = GunlukSistem.seviyeEsigi(sv + 1);
    final kar = o.aylikKar;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: anaGecis, boxShadow: kartGolgesi),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ŞİRKET DEĞERİ', style: TextStyle(color: _acik, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SayanYazi(o.deger, bicim: tl, stil: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _gosterge('Kâr (30 dk)', isaretli(kar, tl), kar >= 0 ? const Color(0xFF6FE0AE) : const Color(0xFFFF9AA8)),
          _gosterge('İşletme', '${o.subeler.length}'),
          _gosterge('İl', '${o.ilSayisi}'),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Text('Seviye $sv', style: const TextStyle(color: altinAcik, fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Sonraki seviyeye ${max(0, ust - o.xp)} puan',
                textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _acik, fontSize: 11)),
          ),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: ((o.xp - alt) / (ust - alt)).clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: Colors.white.withValues(alpha: 0.14),
            color: altinAcik,
          ),
        ),
      ]),
    );
  }
}

/// Zamanla dolan kasa: oyuna geri dönmenin ana sebebi.
class _KasaKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  const _KasaKarti(this.o, this.kutla);

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now();
    final birikim = o.kasaBirikimi(simdi);
    final oran = o.kasaDoluluk(simdi);
    final dolu = oran >= 1;
    return Kutu(
      kenar: dolu ? altin : null,
      child: Column(children: [
        Row(children: [
          const Simge(Icons.savings_outlined, renk: altin, boyut: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kasa', style: baslikStili),
              Text(dolu ? 'Doldu, toplamazsan birikmez' : 'Saatte ${tl(o.kasaHizi)} • ${_uzunSure(o.kasaKalan(simdi))} sonra dolar',
                  style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(tl(birikim), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, fontFeatures: rakam)),
        ]),
        const SizedBox(height: 12),
        Ilerleme(oran, renk: altin, kalinlik: 7),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OyunButonu(
            renk: altin,
            yukseklik: 46,
            onTap: birikim < 1000
                ? null
                : () {
                    final alinan = o.kasaTopla(DateTime.now());
                    if (alinan > 0) {
                      Ses.odul();
                      kutla('Kasa tahsil edildi\n+${tl(alinan)}');
                    }
                  },
            child: Text(birikim < 1000 ? 'BİRİKİYOR' : 'KASAYI TOPLA'),
          ),
        ),
      ]),
    );
  }
}

String _uzunSure(Duration d) => d.inHours >= 1 ? '${d.inHours} sa ${d.inMinutes % 60} dk' : '${max(1, d.inMinutes)} dk';

/// Listedeki bir işletme: stok durumu ve gerekiyorsa tek dokunuşla stok alma.
class _IsletmeSatiri extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final VoidCallback onAc;
  const _IsletmeSatiri(this.o, this.s, this.onAc);

  @override
  Widget build(BuildContext context) {
    final oran = s.stok / s.kapasite;
    final yolda = o.yoldaSube(s) > 0;
    final az = !yolda && oran < 0.25;
    final durum = s.stok < 1 ? (yolda ? 'Mal yolda' : 'Stok tükendi') : 'Stok ${sureYazi(o.stokSuresi(s))} yeter';
    return InkWell(
      onTap: onAc,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          EmojiSimge(s.meslek.ikon, boyut: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili),
              Text('${s.il.ad} • Seviye ${s.seviye}', style: bilgiStili.copyWith(fontSize: 12)),
              const SizedBox(height: 7),
              Ilerleme(oran, renk: az ? kirmizi : yesil, kalinlik: 6),
              const SizedBox(height: 4),
              Text(durum, style: TextStyle(color: az ? kirmizi : soluk, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 10),
          if (az)
            SizedBox(
              width: 92,
              child: OyunButonu(
                yukseklik: 38,
                onTap: () {
                  if (o.rafiDoldur(s)) {
                    bildir(context, 'Sipariş verildi, mal yolda.', ikon: Icons.local_shipping_outlined, renk: yesil);
                  } else {
                    onAc();
                  }
                },
                child: const Text('STOK AL'),
              ),
            )
          else
            const Icon(Icons.chevron_right_rounded, color: soluk),
        ]),
      ),
    );
  }
}

class _Kisayol extends StatelessWidget {
  final IconData ikon;
  final String ad;
  final VoidCallback onTap;

  /// Bekleyen bir ödül varsa köşede nokta gösterilir.
  final bool isaret;
  const _Kisayol(this.ikon, this.ad, this.onTap, {this.isaret = false});

  @override
  Widget build(BuildContext context) => Material(
        color: kart,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: cizgi)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Stack(children: [
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(ikon, size: 26, color: kontur),
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(child: Text(ad, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ),
              ]),
            ),
            if (isaret)
              const Positioned(top: 8, right: 8, child: CircleAvatar(radius: 5, backgroundColor: kirmizi)),
          ]),
        ),
      );
}
