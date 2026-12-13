// Ana ekran: şirketin yönetim paneli.
import 'dart:math';

import 'package:flutter/material.dart';

import 'chat_ui.dart';
import 'board_ui.dart';
import 'data.dart';
import 'game.dart';
import 'home.dart';
import 'notifications.dart';
import 'player_news_ui.dart';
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
  final ValueChanged<Il>? onYeniSehir;
  const Panel(this.o, {super.key, required this.kutla, required this.onGit, required this.onDukkan, this.onYeniSehir});

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now();
    final odulVar = o.odulHazir(simdi) || o.sandikHazir(simdi) || o.seviyeOduluVar || o.gorevTamam;
    void ac(Widget sayfa) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => sayfa));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
      _DegerKarti(o),
      const SizedBox(height: 12),
      if (!o.sadeMod) ...[_KasaKarti(o, kutla), const SizedBox(height: 12)],
      _OdemeKarti(o),
      _HedefKarti(o, () => onGit(Sayfa.harita)),
      if (onYeniSehir != null && o.yildizHakki >= 1) ...[
        const SizedBox(height: 12),
        _YildizKarti(o, onYeniSehir!),
      ],
      FirsatKarti(o),
      BildirimKarti(o),
      const SizedBox(height: 12),
      HaberSeridi(onAc: () => ac(const HaberSayfasi())),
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
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.25,
        children: [
          _Kisayol(Icons.task_alt_rounded, 'Görevler', () => onGit(Sayfa.gorevler), isaret: odulVar),
          _Kisayol(Icons.map_outlined, 'Harita', () => onGit(Sayfa.harita)),
          _Kisayol(Icons.warehouse_outlined, 'Depo', () => onGit(Sayfa.depo), kilit: o.kilitSeviyesi(3)),
          _Kisayol(Icons.account_balance_outlined, 'Banka', () => onGit(Sayfa.banka), kilit: o.kilitSeviyesi(3)),
          _Kisayol(Icons.domain_outlined, 'Merkez', () => onGit(Sayfa.merkez)),
          _Kisayol(Icons.groups_2_outlined, 'Yönetim', () => ac(YonetimKuruluSayfasi(o))),
          _Kisayol(Icons.newspaper_outlined, 'Haberler', () => ac(const HaberSayfasi())),
          ValueListenableBuilder(
            valueListenable: SohbetBildirimi.okunmamis,
            builder: (_, sayi, _) {
              if (o.kilitSeviyesi(2) == null) SohbetBildirimi.baslat(o.subeler.first.plaka);
              return _Kisayol(Icons.forum_outlined, 'Sohbet', () => ac(SohbetSayfasi(o)), kilit: o.kilitSeviyesi(2), sayi: sayi);
            },
          ),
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
        child: Padding(padding: const EdgeInsets.only(right: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ad, style: const TextStyle(color: _acik, fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(deger, style: TextStyle(color: renk, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          ),
        ])),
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
          if (o.yildiz > 0) _gosterge('Yıldız', '★ ${o.yildiz}', altinAcik),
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
    final az = !o.sadeMod && !yolda && oran < 0.25;
    final yukseliyor = s.yukseltmeKalan > 0;
    final durum = yukseliyor
        ? 'Seviye ${s.seviye + 1}\'e yükseliyor • ${sureYazi(s.yukseltmeKalan)}'
        : o.sadeMod
        ? 'Dakikada ${tl(o.subeAylikKar(s) / 30)} kâr'
        : s.stok < 1 ? (yolda ? 'Mal yolda' : 'Stok tükendi') : 'Stok ${sureYazi(o.stokSuresi(s))} yeter';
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
          if (yukseliyor)
            SizedBox(
              width: 104,
              child: OyunButonu(
                yukseklik: 40,
                renk: altin,
                onTap: () => hizlandirReklami(context, o, sube: s),
                child: const Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('HIZLANDIR', style: TextStyle(fontSize: 12)),
                  Text('reklam izle', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            )
          else if (o.sadeMod)
            SizedBox(
              width: 104,
              child: OyunButonu(
                yukseklik: 40,
                renk: yesil,
                onTap: o.para < o.yukseltmeUcreti(s)
                    ? null
                    : () {
                        if (o.yukselt(s)) {
                          Ses.odul();
                          bildir(context, '${s.ad} yükseltiliyor: ${sureYazi(s.yukseltmeKalan)} sürecek.', ikon: Icons.trending_up_rounded, renk: yesil);
                        }
                      },
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('YÜKSELT', style: TextStyle(fontSize: 12)),
                  Text('${_kisa(o.yukseltmeUcreti(s))} • ${sureYazi(o.yukseltmeSuresi(s))}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            )
          else if (az)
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

  /// Kilitliyse açılacağı seviye (açıksa null).
  final int? kilit;
  /// Okunmamış sayısı; sıfırdan büyükse köşede rozet çıkar.
  final int sayi;
  const _Kisayol(this.ikon, this.ad, this.onTap, {this.isaret = false, this.kilit, this.sayi = 0});

  @override
  Widget build(BuildContext context) => Material(
        color: kart,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: cizgi)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: kilit != null ? () => bildir(context, '$ad, Seviye $kilit\'te açılır. Şirketini büyüterek seviye atla.', ikon: Icons.lock_outline_rounded, renk: altin) : onTap,
          child: Stack(children: [
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(kilit != null ? Icons.lock_outline_rounded : ikon, size: 26, color: kilit != null ? soluk.withValues(alpha: 0.6) : kontur),
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                      child: Column(children: [
                        Text(ad, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kilit != null ? soluk : null)),
                        if (kilit != null) Text('Seviye $kilit', style: const TextStyle(fontSize: 10, color: soluk)),
                      ])),
                ),
              ]),
            ),
            if (sayi > 0 && kilit == null)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: kirmizi, borderRadius: BorderRadius.circular(10)),
                  child: Text(sayi > 99 ? '99+ yeni' : '$sayi yeni',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                ),
              ),
            if (isaret)
              const Positioned(top: 8, right: 8, child: CircleAvatar(radius: 5, backgroundColor: kirmizi)),
          ]),
        ),
      );
}

String _kisa(double v) => v >= 1e6 ? '₺${(v / 1e6).toStringAsFixed(1).replaceAll('.', ',')} Mn' : '₺${(v / 1000).round()} bin';

/// Yaklaşan ödemeler: ne, ne kadar, kaç dakika sonra.
class _OdemeKarti extends StatelessWidget {
  final Oyun o;
  const _OdemeKarti(this.o);

  @override
  Widget build(BuildContext context) {
    final l = o.yaklasanOdemeler();
    if (l.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Baslik(Icons.event_rounded, 'Yaklaşan ödemeler', renk: turuncu),
          const SizedBox(height: 4),
          for (final x in l)
            Satir(x.ad, tl(x.tutar), alt: x.kalan <= 0 ? 'Para gelince ödenecek' : '${x.kalan} dk sonra'),
          if (o.sadeMod) ...[
            const Divider(),
            Satir('Ayın $malGunu\'inde toplam', tl(l.where((x) => x.kalan <= l.first.kalan).fold(0.0, (t, x) => t + x.tutar))),
          ],
        ]),
      ),
    );
  }
}

/// Oyuncuya her zaman tek bir sıradaki adım gösterir.
class _HedefKarti extends StatelessWidget {
  final Oyun o;
  final VoidCallback onHarita;
  const _HedefKarti(this.o, this.onHarita);

  @override
  Widget build(BuildContext context) {
    final maliyet = o.subeUcreti(o.sube.il, o.sube.meslek);
    final hazir = o.para >= maliyet;
    return Kutu(
      kenar: hazir ? yesil : null,
      child: Row(children: [
        Simge(hazir ? Icons.rocket_launch_outlined : Icons.flag_outlined, renk: hazir ? yesil : ana, boyut: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('SIRADAKİ HEDEF', style: TextStyle(color: soluk, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            const SizedBox(height: 2),
            Text(hazir ? 'Yeni işletme açabilirsin!' : 'Yeni işletme için ${_kisa(maliyet)} biriktir', style: baslikStili.copyWith(fontSize: 14.5)),
            const SizedBox(height: 7),
            Ilerleme((o.para / maliyet).clamp(0.0, 1.0), renk: hazir ? yesil : ana, kalinlik: 6),
          ]),
        ),
        if (hazir) ...[
          const SizedBox(width: 10),
          SizedBox(width: 78, child: OyunButonu(yukseklik: 38, renk: yesil, onTap: onHarita, child: const Text('AÇ'))),
        ],
      ]),
    );
  }
}

/// Franchise yıldızı: sıfırdan başlayıp kalıcı gelir bonusu kazan.
class _YildizKarti extends StatelessWidget {
  final Oyun o;
  final ValueChanged<Il> onYeni;
  const _YildizKarti(this.o, this.onYeni);

  Future<void> _sor(BuildContext context) async {
    final n = o.yildizHakki;
    var plaka = o.subeler.first.plaka;
    final toplam = o.yildiz + n;
    final il = await showDialog<Il>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text('Yeni şehirde başla (+$n yıldız)'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('KAYBOLANLAR', style: TextStyle(color: kirmizi, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const Text('Paran, bütün işletmelerin, depolar, fabrikalar, krediler ve açtığın iller sıfırlanır.', style: TextStyle(height: 1.4)),
              const SizedBox(height: 12),
              const Text('KALANLAR', style: TextStyle(color: yesil, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
              Text('Seviyen ve açılmış bölümler, şirket adın ve amblemin, sıralamadaki hesabın.\n'
                  'Yıldızların: toplam $toplam ★, her satışa %${toplam * 15} bonus.', style: const TextStyle(height: 1.4)),
              const SizedBox(height: 12),
              const Text('YENİ BAŞLANGIÇ', style: TextStyle(color: altin, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
              Text('Yıldız başına bonus para: başlangıç kasana +${tl(GunlukSistem.yildizBasiPara * toplam * o.endeks)} eklenir.', style: const TextStyle(height: 1.4)),
              const SizedBox(height: 10),
              const Text('Başlayacağın il', style: TextStyle(color: soluk, fontSize: 12)),
              DropdownButton<int>(
                isExpanded: true,
                value: plaka,
                items: [for (final x in iller) DropdownMenuItem(value: x.plaka, child: Text('${x.plaka} ${x.ad}'))],
                onChanged: (v) => set(() => plaka = v ?? plaka),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            TextButton(onPressed: () => Navigator.pop(c, ilBul(plaka)), child: const Text('Başla', style: TextStyle(color: kirmizi))),
          ],
        ),
      ),
    );
    if (il != null) onYeni(il);
  }

  @override
  Widget build(BuildContext context) => Kutu(
        kenar: altin,
        child: Row(children: [
          const Simge(Icons.star_rounded, renk: altin, boyut: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('+${o.yildizHakki} franchise yıldızı hazır', style: baslikStili.copyWith(fontSize: 14.5)),
              Text('Yeni şehirde baştan başla, kalıcı gelir bonusu kazan.', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 84, child: OyunButonu(yukseklik: 38, renk: altin, onTap: () => _sor(context), child: const Text('BAŞLA'))),
        ]),
      );
}

/// Süreli fırsat: açıksa geri sayım, değilse sıradaki pencere.
class FirsatKarti extends StatelessWidget {
  final Oyun o;
  const FirsatKarti(this.o, {super.key});

  static String _saat(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (!o.canliEtkinlik) return const SizedBox.shrink();
    final simdi = o.saatKaynagi();
    final (tur, bas, bit) = o.siradakiFirsat(simdi);
    final acik = o.firsatTuru(simdi) != 0;
    final ad = tur == 1 ? 'Yükseltmeler %30 indirimli' : 'İl açmak %30 indirimli';
    final kalan = bit.difference(simdi);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Kutu(
        kenar: acik ? altin : null,
        child: Row(children: [
          Simge(acik ? Icons.bolt_rounded : Icons.schedule_rounded, renk: acik ? altin : soluk, boyut: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(acik ? 'FIRSAT ŞİMDİ' : 'SIRADAKİ FIRSAT', style: TextStyle(color: acik ? altin : soluk, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              Text(ad, style: baslikStili.copyWith(fontSize: 14.5)),
              Text(acik ? '${sureYazi(kalan.inSeconds.toDouble())} kaldı' : '${_saat(bas)} - ${_saat(bit)}', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Bildirim izni: ikinci seviyeden sonra bir kez sorulur.
class BildirimKarti extends StatefulWidget {
  final Oyun o;
  const BildirimKarti(this.o, {super.key});

  @override
  State<BildirimKarti> createState() => _BildirimKartiState();
}

class _BildirimKartiState extends State<BildirimKarti> {
  bool _sonra = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Bildirim.karar,
        builder: (context, karar, _) {
          if (karar || _sonra || !Bildirim.destekli || widget.o.patronSeviyesi < 2) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Kutu(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Simge(Icons.notifications_active_outlined, renk: ana, boyut: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Bildirimleri açalım mı?', style: baslikStili.copyWith(fontSize: 14.5)),
                      Text('Yükseltmen bitince, fırsatlar başlayınca ve günlük ödülün hazır olunca haber verelim.', style: bilgiStili.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OyunButonu(yukseklik: 40, renk: yesil, onTap: Bildirim.izinIste, child: const Text('EVET, AÇ'))),
                  const SizedBox(width: 10),
                  TextButton(onPressed: () => setState(() => _sonra = true), child: const Text('Şimdi değil')),
                ]),
              ]),
            ),
          );
        },
      );
}
