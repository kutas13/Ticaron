// Alt gezinme: İşletmeler, Üretim, Merkez, Ticaret, Profil. Sekmeler oyuncu geliştikçe belirir.
import 'package:flutter/material.dart';

import 'board_ui.dart';
import 'chat_ui.dart';
import 'ecommerce_ui.dart';
import 'factory_ui.dart';
import 'data.dart';
import 'game.dart';
import 'market_ui.dart';
import 'overview.dart';
import 'parts.dart';
import 'player_news_ui.dart';
import 'rivals_ui.dart';
import 'staff_ui.dart';
import 'store_ui.dart';
import 'tender_ui.dart';
import 'servet_ui.dart';
import 'theme.dart';
import 'ulke.dart';
import 'ulke_ui.dart';
import 'trade_intl_ui.dart';
import 'trade_ui.dart';

/// Alt çubuktaki ana bölümler.
enum Sekme {
  isletmeler('İşletmeler', Icons.storefront_outlined, Icons.storefront_rounded),
  uretim('Üretim', Icons.factory_outlined, Icons.factory_rounded),
  merkez('Merkez', Icons.domain_outlined, Icons.domain_rounded),
  ticaret('Ticaret', Icons.swap_horiz_rounded, Icons.swap_horiz_rounded),
  profil('Profil', Icons.person_outline_rounded, Icons.person_rounded);

  final String ad;
  final IconData ikon, doluIkon;
  const Sekme(this.ad, this.ikon, this.doluIkon);

  /// Bu sekmenin ilk (kök) sayfası.
  int get kok => switch (this) {
        isletmeler => Sayfa.panel,
        uretim => Sayfa.uretim,
        merkez => Sayfa.merkez,
        ticaret => Sayfa.ticaret,
        profil => Sayfa.profil,
      };
}

extension SekmeAcilisi on Oyun {
  /// Yabancı ülke şirketinde yalnız işletmeler ve profil var (üretim, merkez ve ticaret Türkiye'de).
  bool get _yabanci => ulke != 'TR';
  bool get uretimSekmesiAcik => !_yabanci && (fabrikalar.isNotEmpty || enYuksekDeger >= 750000);
  bool get merkezSekmesiAcik => !_yabanci && kilitSeviyesi(3) == null;
  bool get ticaretSekmesiAcik => !_yabanci && (kilitSeviyesi(4) == null || ticaretAcik || ihaleAcik || disTicaretAcik || eticaretAcik);

  /// Şu an görünen sekmeler. Kilitli olanlar hiç gösterilmez.
  List<Sekme> get gorunenSekmeler => [
        Sekme.isletmeler,
        if (uretimSekmesiAcik) Sekme.uretim,
        if (merkezSekmesiAcik) Sekme.merkez,
        if (ticaretSekmesiAcik) Sekme.ticaret,
        Sekme.profil,
      ];

  /// Bir sayfanın bağlı olduğu sekme.
  Sekme sekmeOf(int sayfa) => switch (sayfa) {
        Sayfa.depo || Sayfa.banka || Sayfa.merkez => Sekme.merkez,
        Sayfa.uretim => Sekme.uretim,
        Sayfa.ticaret => Sekme.ticaret,
        Sayfa.profil => Sekme.profil,
        _ => Sekme.isletmeler,
      };

  /// Sıradaki açılacak sekme için kısa ipucu (yoksa null).
  String? get siradakiSekmeIpucu {
    if (_yabanci) return null;
    if (!merkezSekmesiAcik) return 'Seviye 3: Merkez (banka, depo, personel)';
    if (!uretimSekmesiAcik) return 'Şirket değeri ₺750.000: Üretim';
    if (!ticaretSekmesiAcik) return 'Seviye 4: Ticaret';
    return null;
  }
}

/// Alt çubuk.
class AltCubuk extends StatelessWidget {
  final Oyun o;
  final int sayfa;
  final ValueChanged<Sekme> onSec;
  const AltCubuk({super.key, required this.o, required this.sayfa, required this.onSec});

  @override
  Widget build(BuildContext context) {
    final secili = o.sekmeOf(sayfa);
    return Container(
      decoration: const BoxDecoration(color: kart, border: Border(top: BorderSide(color: cizgi))),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: SizedBox(
        height: 68,
        child: Row(children: [
          for (final s in o.gorunenSekmeler)
            Expanded(
              child: InkWell(
                key: ValueKey('sekme_${s.name}'),
                onTap: () => onSec(s),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(s == secili ? s.doluIkon : s.ikon, size: 24, color: s == secili ? kontur : soluk),
                  const SizedBox(height: 3),
                  Text(s.ad, style: TextStyle(fontSize: 11, fontWeight: s == secili ? FontWeight.w800 : FontWeight.w600, color: s == secili ? kontur : soluk)),
                  const SizedBox(height: 2),
                  Container(width: 18, height: 3, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: s == secili ? altin : Colors.transparent)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Bir sayfaya gidilen tek satır: simge, başlık, açıklama, ok.
class GitSatiri extends StatelessWidget {
  final IconData ikon;
  final String baslik, alt;
  final VoidCallback? onTap;
  final Color renk;
  final bool isaret;

  /// Doluysa satır kilitlidir ve bu seviyede açılır.
  final int? kilit;
  const GitSatiri(this.ikon, this.baslik, this.alt, this.onTap, {super.key, this.renk = ana, this.isaret = false, this.kilit});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: kilit != null ? null : onTap,
          child: Kutu(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Simge(kilit != null ? Icons.lock_outline_rounded : ikon, renk: kilit != null ? soluk : renk, boyut: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(baslik, style: baslikStili.copyWith(fontSize: 15, color: kilit != null ? soluk : null)),
                  Text(kilit != null ? 'Seviye $kilit\'te açılır' : alt, style: bilgiStili.copyWith(fontSize: 12)),
                ]),
              ),
              if (isaret) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.circle, size: 10, color: kirmizi)),
              if (kilit == null) const Icon(Icons.chevron_right_rounded, color: soluk),
            ]),
          ),
        ),
      );
}

/// Üstte başlık çubuğu olan, alttan sayfa gibi açılan tam ekran.
class AltSayfa extends StatelessWidget {
  final String baslik;
  final Widget child;
  const AltSayfa(this.baslik, this.child, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: zemin,
        appBar: AppBar(
          backgroundColor: kontur,
          foregroundColor: Colors.white,
          title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        ),
        body: Arkaplan(child: SafeArea(top: false, child: child)),
      );
}

void _ac(BuildContext context, String baslik, Widget sayfa) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AltSayfa(baslik, sayfa)));

/// Üretim sekmesi: fabrikalar. Kilitliyken tek bir ipucu gösterir.
class UretimSayfasi extends StatelessWidget {
  final Oyun o;
  const UretimSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: sayfaBoslugu, children: [
        const Text('Üretim', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        const Text('Kendi malını üret, dükkanlarına gönder.', style: bilgiStili),
        const SizedBox(height: 12),
        FabrikalarBolumu(o),
      ]);
}

/// Merkez sekmesi: banka, depo ve personel tek yerde.
class MerkezSayfasi extends StatelessWidget {
  final Oyun o;
  final ValueChanged<int> onGit;
  const MerkezSayfasi(this.o, {super.key, required this.onGit});

  @override
  Widget build(BuildContext context) => ListView(padding: sayfaBoslugu, children: [
        const Text('Merkez', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        const Text('Para, depo ve çalışanlar.', style: bilgiStili),
        const SizedBox(height: 12),
        Kutu(
          child: Row(children: [
            Expanded(child: _Rakam('Nakit', tl(o.para), o.para >= 0 ? yesil : kirmizi)),
            Expanded(child: _Rakam('Kredi borcu', tl(o.banka.toplamBorc), o.banka.toplamBorc > 0 ? kirmizi : soluk)),
            Expanded(child: _Rakam('Şirket değeri', tl(o.deger), altin)),
          ]),
        ),
        const SizedBox(height: 12),
        GitSatiri(Icons.account_balance_outlined, 'Banka ve finans', 'Kredi, mevduat, borsa. Taksidini buradan öde.', () => onGit(Sayfa.banka)),
        GitSatiri(Icons.warehouse_outlined, 'Depo ve lojistik', 'Depolar, sevkiyatlar, toplu yönetim.', () => onGit(Sayfa.depo)),
        GitSatiri(Icons.groups_2_outlined, 'Yönetim kurulu', 'Müdürler ve yetkiler.', () => _ac(context, 'Yönetim kurulu', YonetimKuruluSayfasi(o))),
        GitSatiri(Icons.groups_outlined, 'Personel', '${o.ikToplamKisi} kişi çalışıyor. İşe al, yönet.', () => _ac(context, 'Personel', PersonelMerkeziSayfasi(o))),
      ]);
}

class _Rakam extends StatelessWidget {
  final String ad, deger;
  final Color renk;
  const _Rakam(this.ad, this.deger, this.renk);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ad, style: bilgiStili.copyWith(fontSize: 11)),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, child: Text(deger, style: TextStyle(color: renk, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: rakam))),
      ]);
}

/// Ticaret sekmesi: piyasa, ticaret pazarı, ihale, dış ticaret ve rakipler. Kilitli olanlar görünmez.
class TicaretMerkeziSayfasi extends StatelessWidget {
  final Oyun o;
  const TicaretMerkeziSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: sayfaBoslugu, children: [
        const Text('Ticaret', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        const Text('Piyasayı izle, toptan sat, ihalelere gir.', style: bilgiStili),
        const SizedBox(height: 12),
        GitSatiri(Icons.show_chart_rounded, 'Ürün piyasası', 'Fiyatlar, talep ve satış hızı.', () => _ac(context, 'Ürün piyasası', UrunPiyasaSayfasi(o, o.sube))),
        GitSatiri(Icons.groups_2_outlined, 'Rakipler', 'Şehirlerdeki rekabet ve pazar payı.', () => _ac(context, 'Rakipler', PazarSayfasi(o))),
        TicaretGirisi(o),
        IhaleGirisi(o),
        DisTicaretGirisi(o),
        EticaretGirisi(o),
      ]);
}

/// Profil sekmesinin üstündeki kısayollar: sohbet, haberler, mağaza ve sponsor.
class ProfilKisayollari extends StatelessWidget {
  final Oyun o;
  const ProfilKisayollari(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    // Yabancı ülke ekranında da sohbet, mağaza ve servet ana şirketle çalışır.
    final o = UlkeKapsami.of(context)?.ana ?? this.o;
    return Column(children: [
        GitSatiri(Icons.diamond_outlined, 'Kişisel servet', o.servet.isEmpty ? 'Ev, araba, yat ve uçak al.' : '${o.servet.length} varlık • ${ulkedeCalis('TR', () => tl(o.servetDegeri))}',
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServetSayfasi(o)))),
        ValueListenableBuilder<int>(
          valueListenable: SohbetBildirimi.okunmamis,
          builder: (_, sayi, _) {
            if (o.kilitSeviyesi(2) == null) SohbetBildirimi.baslat(o.subeler.first.plaka);
            return GitSatiri(Icons.forum_outlined, 'Sohbet', sayi > 0 ? '$sayi okunmamış mesaj' : 'Diğer oyuncularla konuş.',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SohbetSayfasi(o))),
                kilit: o.kilitSeviyesi(2), isaret: sayi > 0);
          },
        ),
        GitSatiri(Icons.newspaper_outlined, 'Oyuncu haberleri', 'Kim ne açtı, kim büyüdü.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HaberSayfasi()))),
        GitSatiri(Icons.shopping_bag_outlined, 'Ödüller', 'Reklam izleyip ücretsiz sermaye kazan.', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MagazaSayfasi(o)))),
        GitSatiri(Icons.play_circle_outline_rounded, 'Sponsor', 'Reklam izle, nakit kazan.', () => paraReklami(context, o)),
      ]);
  }
}
