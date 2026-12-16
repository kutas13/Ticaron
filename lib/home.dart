// Ana oyun ekranı ve alt menüdeki sayfalar.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'charts.dart';
import 'dashboard.dart';
import 'player_news_ui.dart';
import 'overview.dart';
import 'countries.dart';
import 'data.dart';
import 'factory_ui.dart';
import 'finance_ui.dart';
import 'game.dart';
import 'jobs_ui.dart';
import 'logistics_ui.dart';
import 'market_ui.dart';
import 'nav.dart';
import 'marketing_ui.dart';
import 'onboarding.dart';
import 'online.dart';
import 'parts.dart';
import 'province_ui.dart';
import 'rivals_ui.dart';
import 'sound.dart';
import 'staff_ui.dart';
import 'stock_ui.dart';
import 'store_ui.dart';
import 'bayrak.dart';
import 'theme.dart';
import 'ulke.dart';
import 'ulke_ui.dart';

/// Konfeti ve büyük yazıyla kutlama yapar.
typedef Kutla = void Function(String yazi);

String _isaretli(double v) => isaretli(v, tl);

class AnaEkran extends StatefulWidget {
  final Oyun oyun;
  final VoidCallback onSifirla;

  /// Yeni şehirde baştan başlama (franchise yıldızı kazanma).
  final ValueChanged<Il>? onYeniSehir;
  const AnaEkran({super.key, required this.oyun, required this.onSifirla, this.onYeniSehir});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> with SingleTickerProviderStateMixin {
  int sayfa = 0;
  String _kutlama = '';
  late final AnimationController _konfeti = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));

  static const _basliklar = ['', 'İşletme', 'Harita', 'Görevler', 'Depo ve lojistik', 'Banka ve finans', 'Merkez', 'Üretim', 'Ticaret', 'Profil'];

  /// Geri tuşunun götüreceği sayfa: alt sayfalar kendi sekmesinin köküne, kökler ana ekrana döner.
  int _ustSayfa(int s) => switch (s) {
        Sayfa.dukkan || Sayfa.harita || Sayfa.gorevler => Sayfa.panel,
        Sayfa.depo || Sayfa.banka => Sayfa.merkez,
        _ => Sayfa.panel,
      };

  void _git(int i) => setState(() => sayfa = i);

  /// Görevden ilgili bölüme gider; bölüm henüz kilitliyse nedenini söyler.
  void _gorevGit(int i) {
    final o = widget.oyun;
    final kilit = switch (i) { Sayfa.depo || Sayfa.banka => o.kilitSeviyesi(3), _ => null };
    if (kilit != null) {
      bildir(context, 'Bu bölüm Seviye $kilit\'te açılır. Önce şirketini büyüt.', ikon: Icons.lock_outline_rounded, renk: altin);
      return;
    }
    _git(i);
  }

  Timer? _haberSaati;

  @override
  void initState() {
    super.initState();
    final o = widget.oyun;
    // Oyuncu haberleri: sunucu bağlıysa açılışta ve 3 dakikada bir yenilenir.
    if (Online.hazir) {
      HaberServisi.yenile();
      _haberSaati = Timer.periodic(const Duration(minutes: 3), (_) => HaberServisi.yenile());
    }
    o.ayBitti = (x) {
      if (!mounted) return;
      Ses.ayBitti();
      final ek = [
        if (widget.oyun.gecikenMaas > 0) 'Ödenmemiş maaş borcu: ${tl(widget.oyun.gecikenMaas)}.',
        if (x.geciken > 0) '${x.geciken} kredi taksiti gecikti!',
      ].join(' ');
      bildir(context, '30 dakikalık ödemeler yapıldı. Kira, maaş, fatura, vergi ve taksitler: ${tl(x.toplam)}. $ek',
          ikon: Icons.event_available_rounded, renk: widget.oyun.gecikenMaas > 0 || x.geciken > 0 ? kirmizi : altin);
    };
    o.olayBasladi = (x) {
      if (!mounted) return;
      bildir(context, '${x.tip.ikon}  ${x.haberMetni}', ikon: Icons.newspaper_rounded, renk: turuncu);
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
    o.haberVer = null;
    _haberSaati?.cancel();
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
    return PopScope(
      canPop: sayfa == Sayfa.panel,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti) _git(_ustSayfa(sayfa));
      },
      child: Scaffold(
      backgroundColor: zemin,
      bottomNavigationBar: ListenableBuilder(
        listenable: o,
        builder: (context, _) => AltCubuk(o: o, sayfa: sayfa, onSec: (e) => _git(e.kok)),
      ),
      body: Arkaplan(
        child: Stack(children: [
          SafeArea(
            top: false,
            bottom: false,
            child: ListenableBuilder(
              listenable: o,
              builder: (context, _) => Column(children: [
                _UstBar(o,
                    baslik: _basliklar[sayfa],
                    onGeri: o.gorunenSekmeler.any((e) => e.kok == sayfa) ? null : () => _git(_ustSayfa(sayfa))),
                Expanded(
                  child: IndexedStack(index: sayfa, children: [
                    Panel(o,
                        kutla: _kutla,
                        onGit: _git,
                        onYeniSehir: widget.onYeniSehir,
                        onDukkan: (s) {
                          o.subeSec(o.subeler.indexOf(s));
                          _git(Sayfa.dukkan);
                        }),
                    DukkanSayfasi(o, kutla: _kutla),
                    HaritaSayfasi(o, kutla: _kutla, onSubeyeGit: () => _git(Sayfa.dukkan)),
                    GorevlerSayfasi(o, kutla: _kutla, onGit: _gorevGit),
                    LojistikSayfasi(o),
                    FinansSayfasi(o),
                    MerkezSayfasi(o, onGit: _git),
                    UretimSayfasi(o),
                    TicaretMerkeziSayfasi(o),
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
    ));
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
        color: kart,
        boxShadow: const [BoxShadow(color: Color(0x660B1B33), blurRadius: 30, offset: Offset(0, 12))],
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

/// Lacivert üst çubuk: ana ekranda şirket adı, alt sayfalarda geri tuşu ve başlık; sağda nakit.
class _UstBar extends StatelessWidget {
  final Oyun o;
  final String baslik;
  final VoidCallback? onGeri;
  const _UstBar(this.o, {required this.baslik, this.onGeri});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Container(
          color: kontur,
          padding: EdgeInsets.fromLTRB(14, MediaQuery.paddingOf(context).top + 10, 14, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 40,
            child: Row(children: [
              if (onGeri == null)
                Amblem(o.logo, boyut: 40)
              else
                IconButton(
                  key: const ValueKey('anaEkran'),
                  onPressed: onGeri,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(onGeri == null ? o.sirketAdi : baslik,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  if (onGeri == null)
                    Text(o.ulke == 'TR' ? (UlkeKapsami.of(context)?.ana ?? o).unvan : '${pazarUlkesi(o.ulke).ad} şirketi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF9FB0CC), fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 8),
              if (onGeri == null) ...[const UlkeDugmesi(), const SizedBox(width: 10)],
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('NAKİT', style: TextStyle(color: Color(0xFF9FB0CC), fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                SayanYazi(o.para, bicim: tl, stil: TextStyle(color: o.para < 0 ? const Color(0xFFFF9AA8) : altinAcik, fontWeight: FontWeight.w800, fontSize: 17)),
              ]),
            ]),
          ),
          if (onGeri == null) ...[const SizedBox(height: 10), AyCubugu(o)],
        ]),
        ),
      );
}

/// Oyun ayını gösteren çizgi (30 dakikada dolar); maaş ve kira günleri işaretlidir.
class AyCubugu extends StatelessWidget {
  final Oyun o;
  const AyCubugu(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    const soluk = TextStyle(color: Color(0xFF9FB0CC), fontSize: 10.5, fontWeight: FontWeight.w700);
    final oran = (o.aydaGecen / aySuresi).clamp(0.0, 1.0);
    return Column(children: [
      SizedBox(
        height: 10,
        child: LayoutBuilder(
          builder: (context, c) => Stack(alignment: Alignment.centerLeft, children: [
            Container(height: 6, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3))),
            Container(height: 6, width: c.maxWidth * oran, decoration: BoxDecoration(color: altinAcik, borderRadius: BorderRadius.circular(3))),
            for (final g in {o.maasOdemeGunu, o.kiraOdemeGunu, malGunu})
              Positioned(left: c.maxWidth * (g - 1) / 30, child: Container(width: 3, height: 10, color: Colors.white)),
          ]),
        ),
      ),
      const SizedBox(height: 3),
      Row(children: [
        Text('Gün ${o.ayGunu}/30', style: soluk.copyWith(color: Colors.white)),
        const SizedBox(width: 8),
        Expanded(child: Text(o.sadeMod ? 'Tüm ödemeler ayın $malGunu\'inde' : 'Maaş $maasGunu • Kira $kiraGunu • Mal+Fatura $malGunu', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: soluk)),
      ]),
    ]);
  }
}

/// İşletme sayfasının başlığı: adı, yeri, puanı ve durumu.
class IsletmeOzeti extends StatelessWidget {
  final Oyun o;
  const IsletmeOzeti(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = o.sube;
    final stokVar = s.stok >= 1;
    final oran = s.stok / s.kapasite;
    final (durum, durumRenk) = s.yukseltmeKalan > 0
        ? ('Yükseltiliyor', const Color(0xFFF3C969))
        : !stokVar
            ? ('Stok bitti', const Color(0xFFFF9AA8))
            : oran < 0.25
                ? ('Stok azalıyor', const Color(0xFFF3C969))
                : ('Satış devam ediyor', const Color(0xFF6FE0AE));
    Widget bilgi(String ad, String deger) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad, style: const TextStyle(color: Color(0xFF9FB0CC), fontSize: 11, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(deger, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: rakam)),
            ),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: anaGecis, boxShadow: kartGolgesi),
      child: Column(children: [
        Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: altinAcik.withValues(alpha: 0.6))),
            child: Icon(meslekIkonu(s.meslek.ikon), color: altinAcik, size: 28),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              Text('${s.meslek.ad} • ${s.il.ad} • Seviye ${s.seviye}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF9FB0CC), fontSize: 12)),
              const SizedBox(height: 3),
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: durumRenk)),
                const SizedBox(width: 6),
                Flexible(child: Text(durum, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: durumRenk, fontSize: 12, fontWeight: FontWeight.w800))),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          bilgi('Ciro (bu ay)', tl(s.buAy.gelir)),
          bilgi('Brüt kâr (bu ay)', _isaretli(s.buAy.brutKar)),
          bilgi('Stok', '%${(oran * 100).clamp(0, 100).round()}'),
        ]),
      ]),
    );
  }
}

class GunlukOdulKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;
  const GunlukOdulKarti(this.o, this.kutla, {super.key});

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
                    color: i <= gun ? null : kontur.withValues(alpha: 0.08),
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

class HedefKarti extends StatelessWidget {
  final Oyun o;
  final Kutla kutla;

  /// Göreve dokununca ilgili sayfaya gider.
  final ValueChanged<int>? onGit;
  const HedefKarti(this.o, this.kutla, {super.key, this.onGit});

  /// Görevin yapılacağı sayfa (Sayfa numaraları).
  static int sayfaOf(Gorev g) => switch (g.ad) {
        'Satış fiyatını ayarla' || 'Bir kasiyer işe al' || 'Bir müdür işe al' => Sayfa.dukkan,
        'İlk deponu aç' || 'Depodan dükkana sevkiyat yap' => Sayfa.depo,
        'İkinci şubeni aç' || '3 şubeye ulaş' || '3 farklı ilde şube aç' => Sayfa.harita,
        'Mevduat aç ya da fon al' => Sayfa.banka,
        _ => Sayfa.panel,
      };

  @override
  Widget build(BuildContext context) {
    final g = o.gorev!;
    final durum = min(g.durum(o), g.hedef);
    final tamam = o.gorevTamam;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: tamam || onGit == null ? null : () => onGit!(sayfaOf(g)),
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
          color: secili ? ana.withValues(alpha: 0.16) : kontur.withValues(alpha: 0.03),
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
              onTap: o.para >= ucret && s.yukseltmeKalan <= 0 ? () => o.yukselt(s) : null,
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
    final olaylar = o.olaylar.where((x) => x.ilgili(s.meslek, s.plaka, o.aktif)).toList();
    return ListView(padding: sayfaBoslugu, children: [
      // Tek dükkanda zincir listesi ve "seçili şube" başlığı gereksiz.
      if (o.subeler.length > 1) ...[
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
      ],
      IsletmeOzeti(o),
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
      _DortIslem(o, s, kutla),
    ]);
  }
}

/// İşletme sayfasının dört temel işlemi: ürün al, satışa çıkar, yükselt, yönet.
class _DortIslem extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final Kutla kutla;
  const _DortIslem(this.o, this.s, this.kutla);

  /// Kartı alttan açılan, oyunla birlikte yenilenen bir sayfada gösterir.
  void _sayfa(BuildContext context, Widget Function(BuildContext) kart) => alttanAc(
        context,
        (c) => ListenableBuilder(
          listenable: o,
          builder: (_, _) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: kart(c)),
        ),
      );

  Widget _kutu(String ad, String alt, IconData ikon, Color renk, VoidCallback onTap, {Key? key}) => Expanded(
        child: GestureDetector(
          key: key,
          onTap: onTap,
          child: Kutu(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            child: Column(children: [
              Simge(ikon, renk: renk, boyut: 44),
              const SizedBox(height: 8),
              Text(ad, textAlign: TextAlign.center, style: baslikStili.copyWith(fontSize: 14)),
              const SizedBox(height: 2),
              Text(alt, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final yukseliyor = s.yukseltmeKalan > 0;
    final kar = o.netFiyat(s) - o.tahminiMaliyet(s);
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _kutu('Ürün al', s.stok < 1 ? 'Raf boş' : 'Raf %${(s.stok / s.kapasite * 100).round()} dolu', Icons.add_shopping_cart_rounded, yesil,
            () => _sayfa(context, (_) => _StokKarti(o, s)),
            key: const ValueKey('urunAl')),
        const SizedBox(width: 10),
        _kutu('Satışa çıkar', 'Marj %${(kar / o.netFiyat(s) * 100).round()}', Icons.sell_rounded, altin, () => _sayfa(context, (_) => _FiyatKarti(o, s)),
            key: const ValueKey('satisaCikar')),
      ]),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _kutu('Yükselt', yukseliyor ? '${sureYazi(s.yukseltmeKalan)} kaldı' : tl(o.yukseltmeUcreti(s)), Icons.upgrade_rounded, turuncu,
            () => _sayfa(context, (c) => _BuyutKarti(o, s, (y) {
                  Navigator.of(c).pop();
                  kutla(y);
                })),
            key: const ValueKey('yukselt')),
        const SizedBox(width: 10),
        _kutu('Yönet', 'Personel, reklam, hesaplar', Icons.tune_rounded, mavi,
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AltSayfa('${s.ad} • Yönet', _YonetSayfasi(o, s, kutla)))),
            key: const ValueKey('yonet')),
      ]),
    ]);
  }
}

/// Ayrıntılar: personel, reklam, gelir-gider ve diğer yönetim kartları.
class _YonetSayfasi extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final Kutla kutla;
  const _YonetSayfasi(this.o, this.s, this.kutla);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: o,
        builder: (context, _) {
          final h = s.buAy;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: Gosterge('Ciro', tl(h.gelir), Icons.trending_up_rounded, yesil, alt: 'bu 30 dk')),
        const SizedBox(width: 10),
        Expanded(child: Gosterge('Brüt kâr', tl(h.brutKar), Icons.account_balance_wallet_rounded, h.brutKar >= 0 ? yesil : kirmizi, alt: 'satış - mal')),
        const SizedBox(width: 10),
        Expanded(child: Gosterge('Tahmini net', _isaretli(o.subeAylikKar(s)), Icons.insights_rounded, o.subeAylikKar(s) >= 0 ? altin : kirmizi, alt: '30 dakikada')),
      ]),
      const SizedBox(height: 12),
      MeslekKarti(o, s),
      const SizedBox(height: 12),
      _RafKarti(o, s),
      const SizedBox(height: 12),
      _MemnuniyetKarti(o, s),
      const SizedBox(height: 12),
      _ReklamKarti(o, s),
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
      KadroBolumu(o, s),
            if (o.devirSorunu(s) == null) ...[
              const SizedBox(height: 14),
              OyunButonu(
                renk: kirmizi,
                yukseklik: 44,
                ikon: Icons.storefront_outlined,
                onTap: () => _devirSor(context, o, s),
                child: const FittedBox(child: Text('DÜKKANI SAT VE KAPAT')),
              ),
            ],
          ]);
        },
      );
}

Future<void> _devirSor(BuildContext context, Oyun o, Sube s) async {
  final h = o.devirHesabi(s);
  final evet = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('${s.ad} satılsın mı?'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Satir('Devir bedeli', tl(h.bedel), alt: 'Yatırımın %${(devirOrani * 100).round()}\'ı'),
          if (h.stok > 0) Satir('Kalan mal', tl(h.stok), alt: 'Yarı fiyatına'),
          if (h.bina > 0) Satir('Bina satışı', tl(h.bina)),
          if (h.tazminat > 0) Satir('Çalışan tazminatı', '-${tl(h.tazminat)}', renk: kirmizi),
          if (h.kira > 0) Satir('Bu ayın kirası', '-${tl(h.kira)}', renk: kirmizi),
          if (h.maas > 0) Satir('Bu ayın maaşı', '-${tl(h.maas)}', renk: kirmizi),
          const Divider(),
          Satir('Eline geçecek', '${h.net < 0 ? '-' : ''}${tl(h.net.abs())}', kalin: true, renk: h.net < 0 ? kirmizi : yesil),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Vazgeç')),
        TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Sat ve kapat')),
      ],
    ),
  );
  if (evet != true || !context.mounted) return;
  final ad = s.ad;
  if (o.subeDevret(s)) bildir(context, '$ad satıldı.', ikon: Icons.check_circle_rounded, renk: yesil);
}


/// Rafı tek dokunuşla en ucuz tedarikçiden doldurur.
class DoldurButonu extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const DoldurButonu(this.o, this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final dolu = o.bosYer(Hedef.sube(s), s.meslek) < max(1.0, s.kapasite * 0.05);
    final t = dolu ? null : o.dolumTeklifi(s);
    return OyunButonu(
      yukseklik: 54,
      renk: yesil,
      ikon: dolu ? Icons.check_circle_rounded : Icons.bolt_rounded,
      onTap: t == null
          ? null
          : () {
              if (o.rafiDoldur(s)) {
                bildir(context, 'Sipariş yola çıktı, ${sureYazi(t.nakliye.sure)} içinde rafta.', ikon: Icons.local_shipping_rounded, renk: yesil);
              }
            },
      child: FittedBox(
        child: Text(t != null
            ? 'RAFI DOLDUR • ${tl(t.pesinOdeme)}'
            : dolu
                ? (o.yoldaSube(s) > 0 ? 'MAL YOLDA' : 'RAF DOLU')
                : 'PARA YETMİYOR'),
      ),
    );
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
        if (o.mudurVar(s)) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.badge_rounded, size: 16, color: mor),
            const SizedBox(width: 6),
            Expanded(child: Text('Müdür stok azalınca kendisi sipariş verir.', style: bilgiStili.copyWith(fontSize: 12.5))),
          ]),
        ],
        const SizedBox(height: 14),
        if (!o.mkTedarikGerekmez(s)) ...[
          DoldurButonu(o, s),
          const SizedBox(height: 10),
        ],
        Row(children: [
          Expanded(
            child: OyunButonu(
              renk: ikincil,
              yukseklik: 44,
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
        if (!o.sadeMod && !s.var_('mudur') && !o.magazaMudurlu(s) && !o.mkTedarikGerekmez(s)) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () {
              final c = calisanlar.firstWhere((c) => c.id == 'mudur');
              if (o.iseAl(s, c)) {
                bildir(context, 'Müdür işe başladı: raf azalınca siparişi o verecek.', ikon: Icons.badge_rounded, renk: mor);
              }
            },
            icon: const Icon(Icons.badge_rounded, size: 18),
            label: Text('Müdür al, siparişi o versin • ${tl(o.maas(calisanlar.firstWhere((c) => c.id == 'mudur')))} / 30 dk',
                maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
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
      color: secili ? mor.withValues(alpha: 0.16) : kontur.withValues(alpha: 0.03),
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
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.ad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: secili ? yazi1 : soluk)),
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
          Expanded(child: _MiniBilgi('Mal biter', s.stok < 1 ? 'Raf boş' : sureYazi(o.stokSuresi(s)), renk: s.stok < 1 ? kirmizi : yazi1)),
          Expanded(child: _MiniBilgi('Dakikada kâr', tl(dakikada), renk: dakikada >= 0 ? yesil : kirmizi)),
          Expanded(child: _MiniBilgi('Ürün başı marj', yuzde(kar / o.netFiyat(s), basamak: 0), renk: kar >= 0 ? yesil : kirmizi)),
        ]),
        const SizedBox(height: 12),
        const Text('SATIŞ STRATEJİSİ', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        Row(children: [
          for (final (ad, c, ikon) in const [('Hızlı satış', 0.9, Icons.bolt_rounded), ('Dengeli', 1.0, Icons.balance_rounded), ('Yüksek kâr', 1.15, Icons.trending_up_rounded)]) ...[
            Expanded(child: _Strateji(o, s, ad, c, ikon)),
            if (c < 1.1) const SizedBox(width: 8),
          ],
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

/// Bütün raf ürünlerinin fiyatını tek dokunuşla bir stratejiye ayarlar; satış hızı ve kâr motor hesabından gelir.
class _Strateji extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final String ad;
  final double carpan;
  final IconData ikon;
  const _Strateji(this.o, this.s, this.ad, this.carpan, this.ikon);

  double get _hedef => carpan.clamp(enDusukCarpan, tavanCarpan);

  @override
  Widget build(BuildContext context) {
    final secili = s.raftakiler.isNotEmpty && s.raftakiler.every((i) => (s.carpan(i) - _hedef).abs() < 0.03);
    return GestureDetector(
      key: ValueKey('strateji_$ad'),
      onTap: () {
        for (final i in s.raftakiler) {
          o.urunFiyatAyarla(s, i, _hedef);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: secili ? kontur : zemin2,
          border: Border.all(color: secili ? kontur : cizgi),
        ),
        child: Column(children: [
          Icon(ikon, size: 20, color: secili ? altinAcik : soluk),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: secili ? Colors.white : yazi1))),
        ]),
      ),
    );
  }
}

class _MiniBilgi extends StatelessWidget {
  final String ad, deger;
  final Color renk;
  const _MiniBilgi(this.ad, this.deger, {this.renk = yazi1});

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
                const Icon(Icons.campaign_outlined, size: 20, color: ana),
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
        PazarlamaSatiri(o),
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
                  color: i <= s.seviye ? turuncu : kontur.withValues(alpha: 0.08),
                  boxShadow: [if (i == s.seviye) BoxShadow(color: turuncu.withValues(alpha: 0.7), blurRadius: 6)],
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        OyunButonu(
          renk: turuncu,
          ikon: Icons.arrow_upward_rounded,
          onTap: o.para >= u && s.yukseltmeKalan <= 0
              ? () {
                  if (o.yukselt(s)) {
                    Ses.seviye();
                    kutla(s.yukseltmeKalan > 0 ? 'Yükseltme başladı\n${sureYazi(s.yukseltmeKalan)} sürecek' : 'Seviye ${s.seviye}\nDükkan büyüdü');
                  }
                }
              : null,
          child: Text(s.yukseltmeKalan > 0 ? 'YÜKSELİYOR • ${sureYazi(s.yukseltmeKalan)}' : 'BÜYÜT  •  ${tl(u)}'),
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
            renk: ikincil,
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
    if (o.franchiseMeslegi(m)) {
      bildir(context, '${m.ad} şubelerin bir franchise markasına ait; yeni şubeyi Finans > Franchise ekranından alabilirsin.', ikon: Icons.error_rounded, renk: kirmizi);
      return;
    }
    final boyut = await alttanAc<int>(context, (_) => BoyutSecimi(o, il, m));
    if (boyut == null || !mounted) return;
    final gerekli = '${m.ad} (${dukkanBoylari[boyut].ad}) için ${tl(o.subeUcreti(il, m, boyut))} gerekiyor.';
    if (o.para < o.subeUcreti(il, m, boyut)) {
      bildir(context, gerekli, ikon: Icons.error_rounded, renk: kirmizi);
      return;
    }
    String? yeni;
    if (o.zincirAdi(m) == null) {
      yeni = await zincirAdiSor(context, m, hata: o.zincirAdiHatasi);
      if (yeni == null || !mounted) return;
    }
    if (o.subeAc(m, il, yeniZincir: yeni, boyut: boyut)) {
      Ses.seviye();
      widget.onSubeyeGit();
      widget.kutla('Yeni şube açıldı\n${o.sube.ad} • ${il.ad}');
    } else {
      bildir(context, gerekli, ikon: Icons.error_rounded, renk: kirmizi);
    }
  }

  String _kat(double x) => '×${x.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ',')}';

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final il = ilBul(secili);
    final enUcuz = tumMeslekler.where((m) => m.kademe == 0).map((m) => o.subeUcreti(il, m)).reduce(min);
    final burada = o.subeler.where((s) => s.plaka == il.plaka).length;
    final depo = o.depolar.any((d) => d.plaka == il.plaka);
    return ListView(padding: sayfaBoslugu, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pazarUlkesi(o.ulke).ad, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            Text(o.ulke == 'TR'
                ? '${o.ilSayisi} ilde ${o.subeler.length} şube • ${o.depolar.length} depo • ${o.fabrikalar.length} fabrika'
                : '${o.ilSayisi} şehirde ${o.subeler.length} işletme', style: bilgiStili),
          ]),
        ),
        Cip(o.sadeMod ? '${o.acikIller.length} / ${iller.length} ${o.ulke == 'TR' ? 'il' : 'şehir'} açık' : '${81 - o.ilSayisi} il seni bekliyor', renk: ana, ikon: Icons.explore_rounded),
      ]),
      const SizedBox(height: 12),
      HaritaKatmanliGorunum(o, secili: secili, onSec: (x) => setState(() => secili = x.plaka)),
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
            if (o.sadeMod && !o.ilAcik(il))
              Cip(o.ilAciliyorMu(il) ? 'Açılıyor' : 'Kilitli', renk: soluk, ikon: Icons.lock_outline_rounded)
            else if (depo)
              const Cip('Depon var', renk: mavi, ikon: Icons.warehouse_rounded),
          ]),
          const SizedBox(height: 12),
          if (!o.sadeMod)
            Row(children: [
              Expanded(child: _IlBilgi('Müşteri', _kat(il.talep), Icons.groups_rounded, yesil)),
              const SizedBox(width: 8),
              Expanded(child: _IlBilgi('Kira', tl(temelKira * il.kira * o.endeks), Icons.home_work_rounded, turuncu)),
              const SizedBox(width: 8),
              Expanded(child: _IlBilgi('Şuben', '$burada', Icons.storefront_rounded, ana)),
            ]),
          const SizedBox(height: 14),
          if (o.ilAciliyorMu(il))
            OyunButonu(
              ikon: Icons.timelapse_rounded,
              renk: altin,
              onTap: () => hizlandirReklami(context, o, il: il),
              child: Text('${il.ad.toUpperCase()} AÇILIYOR • ${sureYazi(o.ilAciliyor[il.plaka]!)} • HIZLANDIR'),
            )
          else if (!o.ilAcik(il))
            OyunButonu(
              ikon: Icons.lock_open_rounded,
              renk: altin,
              onTap: o.para >= o.ilAcmaUcreti(il)
                  ? () {
                      if (o.ilAc(il)) {
                        Ses.seviye();
                        bildir(context, '${il.ad} açılıyor: ${sureYazi(o.ilAciliyor[il.plaka] ?? 0)} sürecek.', ikon: Icons.timelapse_rounded, renk: yesil);
                      }
                    }
                  : null,
              child: Text('${il.ad.toUpperCase()} İLİNİ AÇ • ${tl(o.ilAcmaUcreti(il))} • ${sureYazi(o.ilAcmaSuresi())}'),
            )
          else
            OyunButonu(
              ikon: Icons.add_business_rounded,
              onTap: o.para >= enUcuz ? () => _subeAc(il) : null,
              child: Text(o.para >= enUcuz ? 'BURAYA ŞUBE AÇ' : 'ŞUBE İÇİN EN AZ ${tl(enUcuz)}'),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      if (o.sadeMod)
        const SizedBox.shrink()
      else if (o.ileriEkranlar) ...[
        FabrikaIlKarti(o, il),
        const SizedBox(height: 10),
        IlEkonomiKarti(o, il),
        const SizedBox(height: 10),
        RakipIlKarti(o, il),
      ] else
        const SonraAcilir('Fabrika kurma, il ekonomisi ve rakipler'),
      const Bolum('Şubelerim', alt: 'Basınca dükkanın içine girilir.'),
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
                    Text('${o.subeler[i].meslek.ad} (${o.subeler[i].boy.ad}) • ${o.subeler[i].il.ad}', style: bilgiStili),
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
      const AvrupaKarti(),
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

/// Meslek seçildikten sonra dükkan boyu: fiyatı, tahmini kazancı ve kirasıyla üç seçenek.
class BoyutSecimi extends StatelessWidget {
  final Oyun o;
  final Il il;
  final Meslek m;
  const BoyutSecimi(this.o, this.il, this.m, {super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${m.ikon} ${m.ad} • ${il.ad}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Dükkan boyunu seç. Kazanç tahminidir, vergi öncesidir.', style: bilgiStili),
          const SizedBox(height: 12),
          for (var b = 0; b < dukkanBoylari.length; b++) _secenek(context, b),
        ]),
      );

  Widget _secenek(BuildContext context, int b) {
    final ucret = o.subeUcreti(il, m, b);
    final t = o.subeTahmini(il, m, b);
    final yeter = o.para >= ucret;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        key: ValueKey('boyut$b'),
        onTap: () => Navigator.of(context).pop(b),
        child: Kutu(
          child: Column(children: [
            Satir(dukkanBoylari[b].ad, tl(ucret), kalin: true, renk: yeter ? yazi1 : kirmizi),
            Satir('Tahmini kazanç (30 dk)', '${t.kazanc < 0 ? '-' : '+'}${tl(t.kazanc.abs())}', renk: t.kazanc < 0 ? kirmizi : yesil),
            Satir('Kira (30 dk)', tl(t.kira), renk: soluk),
          ]),
        ),
      ),
    );
  }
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
  /// 'il', 'ulke' ya da 'dunya'.
  String kapsam = 'dunya';
  String ulke = 'TR';
  Future<List<Skor>>? _gercek;
  DateTime _alindi = DateTime.now();
  Timer? _yenile, _saniye;

  Oyun get _ana => widget.o;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _getir(gonder: true));
      // Liste kendini yeniler; aradaki her saniye değerler sunucudan gelen büyüme hızıyla canlı ilerler.
      _yenile = Timer.periodic(const Duration(seconds: 30), (_) => setState(_getir));
      _saniye = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    });
  }

  @override
  void dispose() {
    _yenile?.cancel();
    _saniye?.cancel();
    super.dispose();
  }

  void _getir({bool gonder = false}) {
    if (!Online.girisYapildi) return;
    final ana = _ana;
    final plaka = ana.subeler.first.plaka;
    Future<List<Skor>> al() => Online.siralama(kapsam: kapsam, plaka: plaka, ulke: ulke).then((l) {
          _alindi = DateTime.now();
          return l;
        });
    _gercek = gonder ? Online.gonder(ana).then((_) => al()) : al();
  }

  /// Listedeki tutarların para birimi: Almanya sıralamasında euro.
  String _para(double v) => ulkedeCalis(kapsam == 'ulke' ? ulke : 'TR', () => tl(v));

  /// Çevrimdışı/misafir: yalnızca oyuncunun kendisi (G07: sahte rakip gösterilmez).
  List<Skor> _yalnizSen() {
    final a = _ana;
    final v = kapsam == 'ulke' ? (a.ulkeSirketi(ulke)?.deger ?? 0) : a.toplamServet;
    return [Skor(a.sirketAdi, a.logo, v, true)];
  }

  Widget _liste(List<Skor> l) {
    final ben = l.indexWhere((s) => s.ben);
    final kursu = l.length >= 3;
    return Column(children: [
      if (kursu) _Kursu(l.take(3).toList(), (x) => _para(x.simdi(_alindi))),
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
            Text(_para(s.simdi(_alindi)), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ana = _ana;
    final il = ana.subeler.first.il;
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
                  Text('İl, ülke ve dünya sıralaması', style: bilgiStili),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'il', label: Text(il.ad, maxLines: 1, overflow: TextOverflow.ellipsis), icon: const Icon(Icons.place_rounded)),
                const ButtonSegment(value: 'ulke', label: Text('Ülke'), icon: Icon(Icons.flag_rounded)),
                const ButtonSegment(value: 'dunya', label: Text('Dünya'), icon: Icon(Icons.public_rounded)),
              ],
              selected: {kapsam},
              onSelectionChanged: (v) => setState(() {
                kapsam = v.first;
                _getir();
              }),
            ),
            if (kapsam == 'ulke') ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final u in pazarUlkeleri)
                  ChoiceChip(
                    key: ValueKey('siralamaUlke_${u.kod}'),
                    avatar: Bayrak(u.kod, en: 20),
                    label: Text(u.ad),
                    selected: ulke == u.kod,
                    onSelected: (_) => setState(() {
                      ulke = u.kod;
                      _getir();
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 6),
            Text(
                switch (kapsam) {
                  'il' => '${il.ad}\'daki şirketler, toplam servete göre',
                  'ulke' => '${pazarUlkesi(ulke).ad}\'da iş yapan şirketler, oradaki şirket değerine göre',
                  _ => 'Bütün oyuncular: şirketler ve kişisel servet toplamı',
                },
                style: bilgiStili.copyWith(fontSize: 11.5)),
            if (Online.girisYapildi)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.circle, color: yesil, size: 8),
                  SizedBox(width: 6),
                  Text('Canlı: oyuncular oyunda olmasa da değerler sürekli güncellenir', style: TextStyle(color: yesil, fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PazarSayfasi(widget.o))),
              child: const Kutu(
                kenar: kirmizi,
                padding: EdgeInsets.all(12),
                child: Row(children: [
                  Simge(Icons.pie_chart_rounded, renk: kirmizi, boyut: 38),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Pazar payları', style: baslikStili),
                      Text('İl ve sektör bazında rakip oyuncular, liderler', style: bilgiStili),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: soluk),
                ]),
              ),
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
                      Online.hazir
                          ? 'Çevrimiçi rakip verisi yok. Gerçek oyuncularla sıralama için Merkez binasından giriş yap.'
                          : 'Çevrimiçi rakip verisi yok: sunucuya bağlı değilsin. Sıralamada yalnızca sen görünüyorsun.',
                      style: bilgiStili,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              _liste(_yalnizSen()),
            ] else
              FutureBuilder<List<Skor>>(
                future: _gercek,
                builder: (_, a) {
                  if (a.hasError) {
                    return Column(children: [
                      const Padding(padding: EdgeInsets.all(16), child: Text('Sıralama alınamadı. İnternetini kontrol et.')),
                      OyunButonu(onTap: () => setState(() => _getir()), child: const Text('TEKRAR DENE')),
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
  final String Function(Skor) bicim;
  const _Kursu(this.ilk, this.bicim);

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
        FittedBox(child: Text(bicim(s), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 12.5, fontFeatures: rakam))),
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
          color: kart,
          border: Border.all(color: cizgi),
          boxShadow: kartGolgesi,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Amblem(o.logo, boyut: 60),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.sirketAdi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  Cip('${o.unvan} • Seviye ${o.patronSeviyesi}', renk: altin),
                  Cip('${asamalar[a].ikon} ${asamalar[a].ad}', renk: mavi),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 20),
          const Text('ŞİRKET DEĞERİ (NET VARLIK)', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Flexible(
              child: FittedBox(
                child: SayanYazi(o.deger, bicim: tl, stil: const TextStyle(color: yazi1, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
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
      ProfilKisayollari(o),
      GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SiralamaSayfasi(UlkeKapsami.of(context)?.ana ?? o))),
        child: Kutu(
          kenar: altin,
          padding: const EdgeInsets.all(14),
          child: const Row(children: [
            Simge(Icons.emoji_events_rounded, renk: altin, boyut: 44),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sıralama', style: baslikStili),
                Text('İl, ülke ve dünya sıralamasında yerini gör', style: bilgiStili),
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
                      color: i <= a ? null : kontur.withValues(alpha: 0.06),
                      border: Border.all(color: i == a ? kontur : cizgi, width: i == a ? 2 : 1),
                      boxShadow: [if (i == a) BoxShadow(color: altin.withValues(alpha: 0.6), blurRadius: 12)],
                    ),
                    child: Center(
                      child: i < a ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF3A2200)) : Text('${i + 1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: i == a ? kontur : soluk)),
                    ),
                  ),
                  if (i < asamalar.length - 1)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        color: i < a ? altin.withValues(alpha: 0.6) : kontur.withValues(alpha: 0.08),
                      ),
                    ),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5, bottom: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(asamalar[i].ad, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: i <= a ? yazi1 : soluk)),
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
                  child: Text(meslekler.map((m) => m.ad).join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili),
                ),
                if (!acik) ...[
                  const SizedBox(height: 10),
                  Ilerleme(o.enYuksekDeger / kademeler[k].gerekenDeger, renk: ana, kalinlik: 6),
                ],
              ]),
            );
          }),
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
          color: kazanildi ? null : kontur.withValues(alpha: 0.03),
          border: Border.all(color: kazanildi ? altin.withValues(alpha: 0.6) : cizgi),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.workspace_premium_outlined, size: 28, color: kazanildi ? altin : const Color(0xFFB6BDC9)),
          const SizedBox(height: 6),
          Text(b.ad,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: kazanildi ? yazi1 : soluk, height: 1.15)),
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
                child: Text(deger, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: renk == ana || renk == mavi ? yazi1 : renk, fontFeatures: rakam)),
              ),
            ]),
          ),
        ]),
      );
}
