// G15: Ortaklık, holding ve borsa ekranları. Finans sekmesindeki tek karttan açılır; 25 Mn değer + 3 şubeden (ya da
// bir ortaklık ilişkisinden) önce görünmez. Karşı taraflar GERÇEK oyunculardır (sunucu: supabase/ortaklik.sql).
import 'dart:math';

import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'game.dart';
import 'logistics_ui.dart' show tlKurus;
import 'ownership.dart';
import 'parts.dart';
import 'theme.dart';

String _yuzde(double x) => '%${(x * 100).toStringAsFixed(x >= 0.1 ? 0 : 1).replaceAll('.', ',')}';

/// Finans sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class OrtaklikGirisi extends StatelessWidget {
  final Oyun o;
  const OrtaklikGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.ortaklikAcik) return const SizedBox.shrink();
    final y = o.ortaklikYerel;
    final yeni = !y.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrtaklikSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(14),
          kenar: yeni || y.bekleyenTeklif > 0 ? altin : null,
          child: Row(children: [
            const Icon(Icons.account_tree_rounded, color: altin),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ortaklık, holding ve borsa', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  yeni
                      ? 'Yeni: gerçek oyuncuların şirketlerine ortak ol, satın al, halka arz et'
                      : '${y.paylar.length} şirkette pay • ${tl(o.ortaklikVarligi)} • temettü ${tl(y.temettuGeliri)}',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (y.bekleyenTeklif > 0) Cip('${y.bekleyenTeklif} teklif', renk: kirmizi) else if (yeni) const Cip('Yeni', renk: altin),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class OrtaklikSayfasi extends StatefulWidget {
  final Oyun o;
  const OrtaklikSayfasi(this.o, {super.key});

  @override
  State<OrtaklikSayfasi> createState() => _OrtaklikSayfasiState();
}

class _OrtaklikSayfasiState extends State<OrtaklikSayfasi> {
  int sekme = 0;
  List<OrtSirket>? sirketler, borsa;
  String? hata;
  String arama = '';
  bool yukleniyor = false;

  @override
  void initState() {
    super.initState();
    _yenile();
  }

  Future<void> _yenile() async {
    if (!OrtaklikServisi.acik) return;
    setState(() => yukleniyor = true);
    await OrtaklikServisi.calis(widget.o, zorla: true);
    String? e;
    if (sekme == 1) {
      final (l, h) = await OrtaklikServisi.sirketler(arama: arama);
      sirketler = l ?? sirketler;
      e = h;
    } else if (sekme == 2) {
      final (l, h) = await OrtaklikServisi.sirketler(borsa: true);
      borsa = l ?? borsa;
      e = h;
    }
    if (!mounted) return;
    setState(() {
      hata = e;
      yukleniyor = false;
    });
  }

  Future<void> _sonuc(Future<String?> f, String tamam) async {
    final e = await f;
    if (!mounted) return;
    bildir(context, e ?? tamam, ikon: e == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: e == null ? yesil : kirmizi);
    await _yenile();
  }

  void _detay(OrtSirket s) => alttanAc(context, (_) => _SirketDetayi(widget.o, s.id, onIslem: _sonuc));

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([o, OrtaklikServisi.veri, OrtaklikServisi.baglanti]),
            builder: (context, _) {
              final d = OrtaklikServisi.veri.value;
              final hazir = OrtaklikServisi.baglanti.value == OrtBaglanti.hazir || d != null;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Ortaklık ve borsa', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Gerçek oyuncuların şirketleri', style: bilgiStili),
                    ]),
                  ),
                  if (yukleniyor) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ]),
                if (!o.ortaklikYerel.tanitildi) ...[
                  const SizedBox(height: 8),
                  Kutu(
                    kenar: altin,
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Ortaklık nasıl işler?', style: baslikStili),
                      const SizedBox(height: 6),
                      const Text(
                        'Başka oyuncuların şirketlerinden pay alırsın; satıcı teklifini onaylamadan hiçbir şey olmaz. '
                        'Ortağı olduğun şirketin sahibi oynamaya devam eder, her oyun ayı kârından temettü öder; para ticaret hesabına gelir. '
                        '%20 pay iştirak, %50\'den fazlası bağlı ortaklıktır: temettü oranını sen belirler, holdingine bağlarsın. '
                        'Büyüyünce şirketini halka arz edebilirsin.',
                        style: bilgiStili,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: () => setState(() => o.ortaklikYerel.tanitildi = true), child: const Text('Anladım')),
                      ),
                    ]),
                  ),
                ],
                const SizedBox(height: 10),
                ..._baglanti(),
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final (i, ad) in [(0, 'Holdingim'), (1, 'Şirketler'), (2, 'Borsa'), (3, 'Teklifler'), (4, 'Şirketim')])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: SecimCipi(i == 3 && (d?.yanitBekleyen ?? 0) > 0 ? '$ad (${d!.yanitBekleyen})' : ad, secili: sekme == i, renk: altin, onTap: () {
                          setState(() => sekme = i);
                          if ((i == 1 && sirketler == null) || (i == 2 && borsa == null)) _yenile();
                        }),
                      ),
                  ]),
                ),
                const SizedBox(height: 10),
                if (hazir)
                  ...switch (sekme) {
                    0 => _holding(d),
                    1 => _sirketler(),
                    2 => _borsa(),
                    3 => _teklifler(d),
                    _ => _sirketim(d),
                  },
              ]);
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _baglanti() {
    if (!OrtaklikServisi.acik) {
      return [const Kutu(child: Text('Ortaklık çok oyunculudur: giriş yapınca açılır. Misafir modda kendi şirketin normal çalışır.', style: bilgiStili))];
    }
    final b = OrtaklikServisi.baglanti.value;
    if (b == OrtBaglanti.kurulumYok) {
      return [
        const Kutu(
            kenar: altin,
            child: Text('Sunucu kurulumu gerekli: supabase/ortaklik.sql (ticaret.sql ve franchise.sql\'den sonra) Supabase SQL Editor\'de çalıştırılmalı.',
                style: bilgiStili))
      ];
    }
    if (b == OrtBaglanti.hata || hata != null) return [Kutu(child: Text(hata ?? 'Bağlantı kurulamadı; tekrar dene.', style: bilgiStili))];
    return const [];
  }

  // --- Holdingim: tek merkezden yönetim ---

  List<Widget> _holding(OrtaklikDurumu? d) {
    final o = widget.o, y = o.ortaklikYerel;
    final dag = o.holdingDagilimi.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final toplam = dag.fold(0.0, (t, e) => t + e.value);
    final paylar = d?.paylarim ?? const <OrtSirket>[];
    return [
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Satir('Kendi işletmen', tl(o.deger - o.ortaklikVarligi + o.disOrtakPayi)),
          Satir('Pay portföyü (özkaynak yöntemi)', tl(o.ortaklikVarligi)),
          if (y.disOrtakVar) Satir('Dış ortakların payı', '-${tl(o.disOrtakPayi)}', renk: kirmizi, alt: 'Şirketinin ${_yuzde(1 - y.kendiPay)}\'i başkalarında'),
          Satir('Şirket değeri', tl(o.deger), kalin: true),
          Satir('Alınan temettü (toplam)', tl(y.temettuGeliri), renk: yesil, alt: 'Gelir tablosunda finans kalemi'),
          if (y.dagitilan > 0) Satir('Dağıtılan temettü (toplam)', tl(y.dagitilan)),
          Satir('Ticaret hesabı', tl(o.ticaretYerel.bakiye), alt: 'Alım, satış ve temettü buradan'),
        ]),
      ),
      const Bolum('Sektörler ve şirketler', alt: 'Bütün holding tek bakışta'),
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          for (final e in dag.take(12))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                  Text(tl(e.value), style: const TextStyle(fontSize: 12.5, fontFeatures: rakam)),
                ]),
                const SizedBox(height: 3),
                Ilerleme(toplam <= 0 ? 0 : e.value / toplam, renk: e.key.contains(':') ? altin : ana, kalinlik: 5),
              ]),
            ),
        ]),
      ),
      const Bolum('Bağlı ortaklıklar ve iştirakler'),
      if (paylar.isEmpty)
        const Kutu(child: Text('Henüz başka bir şirkette payın yok. "Şirketler"den bir oyuncunun şirketine teklif ver ya da borsadan hisse al.', style: bilgiStili)),
      for (final s in paylar) _payKarti(s),
    ];
  }

  Widget _payKarti(OrtSirket s) {
    final o = widget.o;
    final ben = OrtaklikServisi.veri.value?.sirketim?.id ?? '';
    final kontrol = s.kontrol == ben && ben.isNotEmpty;
    final holding = s.holding == ben && ben.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Kutu(
        padding: const EdgeInsets.all(12),
        kenar: kontrol ? altin : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
            onTap: () => _detay(s),
            child: Baslik(kontrol ? Icons.account_tree_rounded : Icons.pie_chart_rounded, s.ad,
                renk: kontrol ? altin : ana,
                alt: '${ortaklikTuru(s.benimPay)} • ${_yuzde(s.benimPay)} • ${ilBul(s.il.clamp(1, 81)).ad}${holding ? ' • holdingde' : ''}',
                sag: Cip(tl(s.benimPay * s.deger), renk: yesil)),
          ),
          const SizedBox(height: 6),
          Satir('Şirket değeri / aylık kâr', '${tl(s.deger)} / ${tl(s.kar)}'),
          Satir('Temettü oranı • son 30 gün', '${_yuzde(s.temettuOrani)} • ${tl(s.temettu30)}'),
          if (s.halkaAcik) Satir('Hisse fiyatı', '${tlKurus(s.fiyat)} (${s.degisim >= 0 ? '+' : ''}${(s.degisim * 100).toStringAsFixed(1).replaceAll('.', ',')}%)'),
          Wrap(spacing: 4, children: [
            if (kontrol)
              TextButton(
                  onPressed: () => alttanAc(context, (_) => _OranFormu(s, onKaydet: (x) => _sonuc(OrtaklikServisi.temettuOrani(o, s.id, x), 'Temettü oranı güncellendi.'))),
                  child: const Text('Temettü oranı')),
            if (kontrol && !holding)
              TextButton(onPressed: () => _sonuc(OrtaklikServisi.holdingeEkle(o, s.id), '${s.ad} holdingine bağlandı.'), child: const Text('Holdinge ekle')),
            if (holding)
              TextButton(onPressed: () => _sonuc(OrtaklikServisi.holdingdenCikar(o, s.id), '${s.ad} holdingden çıkarıldı.'), child: const Text('Holdingden çıkar')),
            TextButton(onPressed: () => _detay(s), child: const Text('Değerleme')),
          ]),
        ]),
      ),
    );
  }

  // --- Şirketler (değerleme + teklif) ---

  List<Widget> _sirketler() {
    final l = sirketler ?? const <OrtSirket>[];
    return [
      TextField(
        decoration: const InputDecoration(hintText: 'Şirket ara', prefixIcon: Icon(Icons.search_rounded), isDense: true),
        onSubmitted: (v) {
          arama = v.trim();
          _yenile();
        },
      ),
      const SizedBox(height: 8),
      if (l.isEmpty) const Kutu(child: Text('Gösterilecek oyuncu şirketi yok. Oyuncular büyüdükçe burada görünür.', style: bilgiStili)),
      for (final s in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => _detay(s),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Baslik(Icons.business_rounded, s.ad,
                  renk: s.uygun ? ana : soluk,
                  alt: '${ilBul(s.il.clamp(1, 81)).ad} • ${s.sube} şube • değer ${tl(s.deger)} • değerleme ${tl(s.bilesik)}',
                  sag: s.halkaAcik ? const Cip('Borsada', renk: altin) : (s.kontrol != s.id ? Cip(s.kontrolAd, renk: mor) : null)),
            ),
          ),
        ),
    ];
  }

  // --- Borsa ---

  List<Widget> _borsa() {
    final l = borsa ?? const <OrtSirket>[];
    if (l.isEmpty) return [const Kutu(child: Text('Borsada henüz şirket yok. 100 Mn değere ulaşan oyuncular şirketlerini halka arz edebilir.', style: bilgiStili))];
    return [
      for (final s in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => _detay(s),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.ad, style: baslikStili.copyWith(fontSize: 14)),
                    Text('Piyasa değeri ${tl(s.piyasaDegeri)} • adil ${tlKurus(s.adil)} • satışta ${s.satista}', style: bilgiStili.copyWith(fontSize: 11.5)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(tlKurus(s.fiyat), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
                  Text('${s.degisim >= 0 ? '+' : ''}${(s.degisim * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
                      style: TextStyle(color: s.degisim >= 0 ? yesil : kirmizi, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ),
        ),
    ];
  }

  // --- Teklifler ---

  List<Widget> _teklifler(OrtaklikDurumu? d) {
    final o = widget.o;
    final l = d?.teklifler ?? const <OrtTeklif>[];
    if (l.isEmpty) return [const Kutu(child: Text('Açık teklif yok.', style: bilgiStili))];
    return [
      for (final t in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            kenar: t.acik && t.yanitBekliyor ? altin : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Baslik(t.birlesme ? Icons.merge_type_rounded : Icons.handshake_rounded,
                  t.birlesme ? 'Birleşme: ${t.aliciAd} ← ${t.sirketAd}' : '${t.sirketAd} • ${_yuzde(t.pay)} pay',
                  renk: t.acik ? altin : soluk,
                  alt: t.gelen ? 'Gelen: ${t.aliciAd}' : 'Giden: ${t.saticiAd}',
                  sag: Cip(_durumAdi(t.durum), renk: t.acik ? ana : soluk)),
              const SizedBox(height: 6),
              if (t.birlesme)
                Satir('Prim', _yuzde(t.prim), alt: 'Karşılığında ${t.aliciAd} şirketinden yeni hisse')
              else ...[
                Satir('Hisse başı', tlKurus(t.fiyat), alt: '${t.adet} hisse • toplam ${tl(t.adet * t.fiyat)}'),
                if (t.karsiFiyat != null) Satir('Karşı teklif', tlKurus(t.karsiFiyat!), alt: 'Toplam ${tl(t.adet * t.karsiFiyat!)}'),
              ],
              if (t.mesaj.isNotEmpty) Text('“${t.mesaj}”', style: bilgiStili),
              if (t.acik)
                Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
                  if (t.yanitBekliyor)
                    TextButton(
                        onPressed: () => _onayla(
                            t.birlesme ? 'Birleşmeyi kabul et?' : 'Teklifi kabul et?',
                            t.birlesme
                                ? 'Şirketinin bütün hisseleri ${t.aliciAd} şirketine geçer, sen onun ortağı olursun. Oyununu yönetmeye devam edersin; kârından temettü ödersin.'
                                : 'Hisseler ve para aynı anda el değiştirir.',
                            () => _sonuc(OrtaklikServisi.kabul(o, t), 'İşlem tamamlandı.')),
                        child: const Text('Kabul et', style: TextStyle(color: yesil))),
                  if (t.gelen && t.durum == 'bekliyor' && !t.birlesme)
                    TextButton(
                        onPressed: () => alttanAc(context, (_) => _KarsiFormu(t, onGonder: (f) => _sonuc(OrtaklikServisi.karsiTeklif(o, t, f), 'Karşı teklif gönderildi.'))),
                        child: const Text('Karşı teklif')),
                  TextButton(
                      onPressed: () => _sonuc(OrtaklikServisi.reddet(o, t), t.gelen ? 'Teklif reddedildi.' : 'Teklif geri çekildi.'),
                      child: Text(t.gelen ? 'Reddet' : 'Geri çek', style: const TextStyle(color: kirmizi))),
                ]),
            ]),
          ),
        ),
    ];
  }

  // --- Şirketim ---

  List<Widget> _sirketim(OrtaklikDurumu? d) {
    final o = widget.o, y = o.ortaklikYerel;
    final s = d?.sirketim;
    if (s == null) return [const Kutu(child: Text('Şirketin henüz sunucuda değerlenmedi; birkaç dakika içinde görünür.', style: bilgiStili))];
    final benKontrol = s.kontrol == s.id;
    return [
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Satir('Doğrulanmış değer', tl(s.deger), alt: 'Sunucunun kabul ettiği işletme değeri'),
          Satir('Değerleme', tl(s.bilesik), alt: 'Net değer + kâr çarpanı + payların'),
          Satir('Hisse', '${s.toplamAdet} adet • adil ${tlKurus(s.adil)}'),
          Satir('Senin payın', _yuzde(s.kurucuPay), kalin: true),
          if (!benKontrol) Satir('Kontrol', s.kontrolAd, renk: altin, alt: 'Çoğunluk ortağı temettü oranını belirler'),
          if (s.holdingAd.isNotEmpty) Satir('Holding', s.holdingAd),
          Satir('Temettü oranı', _yuzde(s.temettuOrani), alt: 'Her ay net kârın bu kadarı ortaklara pay oranıyla'),
          if (s.temettuBorcu > 0) Satir('Ödenmemiş temettü', tl(s.temettuBorcu), renk: kirmizi),
          if (s.halkaAcik) Satir('Hisse fiyatı', tlKurus(s.fiyat)),
          if (benKontrol)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: () => alttanAc(context, (_) => _OranFormu(s, onKaydet: (x) => _sonuc(OrtaklikServisi.temettuOrani(o, s.id, x), 'Temettü oranı güncellendi.'))),
                  child: const Text('Temettü oranını değiştir')),
            ),
        ]),
      ),
      const Bolum('Ortaklar'),
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          for (final p in s.ortaklar) Satir(p.id == s.id ? '${p.ad} (sen)' : p.ad, _yuzde(p.adet / s.toplamAdet), alt: '${p.adet} hisse'),
        ]),
      ),
      if ((d?.emirlerim ?? const []).isNotEmpty) ...[
        const Bolum('Satış emirlerim'),
        for (final e in d!.emirlerim)
          Kutu(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(child: Text('${e.sirketAd}: ${e.adet} hisse × ${tlKurus(e.fiyat)}${e.arz ? ' (halka arz)' : ''}', style: const TextStyle(fontSize: 12.5))),
              TextButton(onPressed: () => _sonuc(OrtaklikServisi.emirIptal(o, e.id), 'Emir geri çekildi.'), child: const Text('Geri çek')),
            ]),
          ),
      ],
      const SizedBox(height: 8),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Gelişmiş: halka arz', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          children: [_HalkaArzFormu(o, s, onArz: (oran, carpan) => _sonuc(OrtaklikServisi.halkaArz(o, oran, carpan), 'Şirketin borsada!'))],
        ),
      ),
      if (y.bekleyen.isNotEmpty) Text('Gönderilmeyi bekleyen ay sonu temettüsü: ${y.bekleyen.length}', style: bilgiStili),
    ];
  }

  void _onayla(String baslik, String metin, VoidCallback evet) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kartAcik,
        title: Text(baslik),
        content: Text(metin),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Vazgeç')),
          TextButton(
              onPressed: () {
                Navigator.of(c).pop();
                evet();
              },
              child: const Text('Evet')),
        ],
      ),
    );
  }
}

String _durumAdi(String d) => switch (d) {
      'bekliyor' => 'Bekliyor',
      'karsi' => 'Karşı teklif',
      'kabul' => 'Kabul',
      'ret' => 'Reddedildi',
      'geri' => 'Geri çekildi',
      'sure' => 'Süre doldu',
      _ => 'Düştü',
    };

/// Bir şirketin değerleme ayrıntısı ve işlemleri (pay teklifi, birleşme, borsa alış/satış).
class _SirketDetayi extends StatefulWidget {
  final Oyun o;
  final String id;
  final Future<void> Function(Future<String?>, String) onIslem;
  const _SirketDetayi(this.o, this.id, {required this.onIslem});

  @override
  State<_SirketDetayi> createState() => _SirketDetayiState();
}

class _SirketDetayiState extends State<_SirketDetayi> {
  OrtSirket? s;
  String? hata;
  int islem = 0; // 0 yok, 1 teklif, 2 birleşme, 3 borsa al, 4 borsa sat
  String? satici;
  double oran = 0.1, carpan = 1.1, prim = 0.1;
  int adet = 1000;

  @override
  void initState() {
    super.initState();
    OrtaklikServisi.degerleme(widget.id).then((r) {
      if (!mounted) return;
      setState(() {
        s = r.$1;
        hata = r.$2;
      });
    });
  }

  void _yap(Future<String?> f, String tamam) {
    Navigator.of(context).pop();
    widget.onIslem(f, tamam);
  }

  @override
  Widget build(BuildContext context) {
    final s = this.s;
    if (s == null) {
      return Padding(
          padding: const EdgeInsets.all(24),
          child: hata == null ? const Center(child: CircularProgressIndicator()) : Text(hata!, style: bilgiStili));
    }
    final o = widget.o;
    final ben = OrtaklikServisi.veri.value?.sirketim;
    final digerleri = [for (final p in s.ortaklar) if (p.id != ben?.id) p];
    satici ??= digerleri.isEmpty ? null : digerleri.first.id;
    final secili = digerleri.where((p) => p.id == satici).firstOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(s.ad, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          if (s.gecmis.length > 1) MiniGrafik(s.gecmis, genislik: 90, yukseklik: 32),
        ]),
        Text('${ilBul(s.il.clamp(1, 81)).ad} • ${s.sube} şube • ${s.sektor} sektör • ${s.yasGun.floor()} gündür sunucuda', style: bilgiStili),
        const SizedBox(height: 8),
        Satir('Doğrulanmış değer', tl(s.deger), alt: 'Sunucu, oyundaki değeri günde en çok %25 artırarak kabul eder'),
        Satir('Aylık ciro / kâr', '${tl(s.ciro)} / ${tl(s.kar)}'),
        Satir('Borç', tl(s.borc)),
        Satir('Değerleme', tl(s.bilesik), alt: 'Net değer + min(kâr x 24, değer x 1,5) + payları'),
        Satir('Adil hisse fiyatı', tlKurus(s.adil), alt: '${s.toplamAdet} hisse'),
        if (s.halkaAcik) Satir('Borsa fiyatı', tlKurus(s.fiyat), renk: altin, alt: s.enUcuz == null ? 'Satışta hisse yok' : 'En ucuz satış ${tlKurus(s.enUcuz!)} • ${s.satista} adet'),
        Satir('Temettü oranı / son 30 gün', '${_yuzde(s.temettuOrani)} / ${tl(s.temettu30)}'),
        if (s.kontrol != s.id) Satir('Kontrol', s.kontrolAd, renk: mor),
        if (s.benimAdet > 0) Satir('Senin payın', '${_yuzde(s.benimPay)} • ${ortaklikTuru(s.benimPay)}', renk: yesil, alt: s.kilit != null ? 'Yeni alınan hisseler 24 saat satılamaz' : null),
        const SizedBox(height: 6),
        const Text('Ortaklar', style: baslikStili),
        for (final p in s.ortaklar.take(6)) Satir(p.ad, _yuzde(p.adet / s.toplamAdet)),
        if (!s.uygun)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                [
                  'Bu şirket henüz alım için uygun değil:',
                  if (s.yasGun < 3) 'sunucuda 3 gün dolmadı (${((3 - s.yasGun) * 24).ceil()} saat kaldı)',
                  if (s.deger < 5000000) 'doğrulanmış değer ₺5 Mn altında',
                ].join(' '),
                style: const TextStyle(color: kirmizi, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (s.uygun && digerleri.isNotEmpty) SecimCipi('Pay teklifi', secili: islem == 1, renk: altin, onTap: () => setState(() => islem = 1)),
          if (s.uygun && s.ortaklar.every((p) => p.id == s.id || p.id == ben?.id) && s.satista == 0)
            SecimCipi('Birleşme öner', secili: islem == 2, renk: mor, onTap: () => setState(() => islem = 2)),
          if (s.halkaAcik) SecimCipi('Borsadan al', secili: islem == 3, renk: yesil, onTap: () => setState(() => islem = 3)),
          if (s.halkaAcik && s.benimAdet > 0) SecimCipi('Borsada sat', secili: islem == 4, renk: kirmizi, onTap: () => setState(() => islem = 4)),
        ]),
        const SizedBox(height: 8),
        if (islem == 1 && secili != null) ..._teklifFormu(o, s, digerleri, secili),
        if (islem == 2) ..._birlesmeFormu(o, s, ben),
        if (islem == 3) ..._alFormu(o, s),
        if (islem == 4) ..._satFormu(o, s),
      ]),
    );
  }

  List<Widget> _teklifFormu(Oyun o, OrtSirket s, List<OrtOrtak> digerleri, OrtOrtak secili) {
    final enCok = secili.adet / s.toplamAdet, enAz = min(0.001, enCok);
    oran = oran.clamp(enAz, enCok);
    final n = max(1, (oran * s.toplamAdet).floor());
    final fiyat = (s.adil * carpan * 100).roundToDouble() / 100;
    final sonra = (s.benimAdet + n) / s.toplamAdet;
    final engel = o.ortaklikAlimEngeli(s, n, fiyat);
    return [
      Row(children: [
        const Text('Satıcı', style: TextStyle(fontSize: 13)),
        const Spacer(),
        DropdownButton<String>(
          value: satici,
          dropdownColor: kartAcik,
          items: [for (final p in digerleri) DropdownMenuItem(value: p.id, child: Text('${p.ad} (${_yuzde(p.adet / s.toplamAdet)})'))],
          onChanged: (v) => setState(() => satici = v),
        ),
      ]),
      Text('Pay: ${_yuzde(oran)} ($n hisse) • sonra ${_yuzde(sonra)} ${ortaklikTuru(sonra)}', style: const TextStyle(fontSize: 13)),
      Slider(value: oran, min: enAz, max: max(enAz + 1e-6, enCok), onChanged: (v) => setState(() => oran = v)),
      Text('Hisse başı: ${tlKurus(fiyat)} (adilin ${_yuzde(carpan)}) • toplam ${tl(n * fiyat)}', style: const TextStyle(fontSize: 13)),
      Slider(value: carpan, min: 0.5, max: 3, divisions: 50, onChanged: (v) => setState(() => carpan = v)),
      const Text('Tutar ticaret hesabından emanete alınır; satıcı 48 saat içinde kabul etmezse geri döner.', style: bilgiStili),
      if (engel != null) Text(engel, style: const TextStyle(color: kirmizi, fontSize: 12.5)),
      const SizedBox(height: 6),
      OyunButonu(
          renk: altin,
          yukseklik: 44,
          onTap: engel != null ? null : () => _yap(OrtaklikServisi.payTeklifi(o, s, secili.id, n, fiyat), 'Teklif gönderildi; satıcının onayı bekleniyor.'),
          child: const Text('TEKLİF VER')),
    ];
  }

  List<Widget> _birlesmeFormu(Oyun o, OrtSirket s, OrtSirket? ben) {
    final b = ben;
    final yeni = b == null ? 0 : ortBirlesmeAdedi(b.toplamAdet, b.bilesik, s.bilesik, prim, s.kurucuPay);
    final engel = b == null ? 'Şirketin henüz değerlenmedi.' : (o.enYuksekDeger < ortAlimDegeri ? 'Birleşme için şirket değerin en az ${tl(ortAlimDegeri)} olmalı.' : null);
    return [
      Text('Prim: ${_yuzde(prim)}', style: const TextStyle(fontSize: 13)),
      Slider(value: prim, min: 0, max: 0.3, divisions: 30, onChanged: (v) => setState(() => prim = v)),
      Text(
          '${s.ad} şirketinin bütün hisseleri sana geçer (bağlı ortaklık, holdingine eklenir). Kurucusuna karşılığında yaklaşık $yeni yeni hissen verilir '
          '(${b == null ? '' : _yuzde(yeni / (b.toplamAdet + yeni))} payın). Kurucu oynamaya devam eder ve onay vermelidir.',
          style: bilgiStili),
      if (engel != null) Text(engel, style: const TextStyle(color: kirmizi, fontSize: 12.5)),
      const SizedBox(height: 6),
      OyunButonu(
          renk: mor,
          yukseklik: 44,
          onTap: engel != null ? null : () => _yap(OrtaklikServisi.birlesmeTeklifi(o, s, prim), 'Birleşme önerildi; kurucunun onayı bekleniyor.'),
          child: const Text('BİRLEŞME ÖNER')),
    ];
  }

  List<Widget> _alFormu(Oyun o, OrtSirket s) {
    final enUcuz = s.enUcuz ?? s.fiyat;
    final azami = (enUcuz * 1.05 * 100).ceilToDouble() / 100;
    final enCok = max(1, s.satista);
    adet = adet.clamp(1, enCok);
    return [
      Text('Adet: $adet (en ucuz emirlerden) • en çok ${tl(adet * azami)}', style: const TextStyle(fontSize: 13)),
      Slider(value: adet.toDouble(), min: 1, max: max(2, enCok).toDouble(), onChanged: (v) => setState(() => adet = v.round())),
      Text('Azami fiyat ${tlKurus(azami)}. Her alış fiyatı yükseltir.', style: bilgiStili),
      const SizedBox(height: 6),
      OyunButonu(
          renk: yesil,
          yukseklik: 44,
          onTap: s.satista <= 0 ? null : () => _yap(OrtaklikServisi.borsaAl(o, s, adet, azami), 'Hisse alındı.'),
          child: const Text('AL')),
    ];
  }

  List<Widget> _satFormu(Oyun o, OrtSirket s) {
    adet = adet.clamp(1, max(1, s.benimAdet));
    final fiyat = (s.fiyat * carpan.clamp(0.5, 2.0) * 100).roundToDouble() / 100;
    return [
      Text('Adet: $adet / ${s.benimAdet}', style: const TextStyle(fontSize: 13)),
      Slider(value: adet.toDouble(), min: 1, max: max(2, s.benimAdet).toDouble(), onChanged: (v) => setState(() => adet = v.round())),
      Text('Satış fiyatı: ${tlKurus(fiyat)} (borsa fiyatının ${_yuzde(carpan.clamp(0.5, 2.0))})', style: const TextStyle(fontSize: 13)),
      Slider(value: carpan.clamp(0.5, 2.0), min: 0.5, max: 2, divisions: 30, onChanged: (v) => setState(() => carpan = v)),
      const Text('Hisseler satılana kadar emirde bekler; geri çekebilirsin. Satış emri fiyatı biraz düşürür.', style: bilgiStili),
      const SizedBox(height: 6),
      OyunButonu(renk: kirmizi, yukseklik: 44, onTap: () => _yap(OrtaklikServisi.borsaSat(o, s, adet, fiyat), 'Satış emri verildi.'), child: const Text('SATIŞA ÇIKAR')),
    ];
  }
}

class _KarsiFormu extends StatefulWidget {
  final OrtTeklif t;
  final void Function(double fiyat) onGonder;
  const _KarsiFormu(this.t, {required this.onGonder});

  @override
  State<_KarsiFormu> createState() => _KarsiFormuState();
}

class _KarsiFormuState extends State<_KarsiFormu> {
  double carpan = 1.15;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final f = (t.fiyat * carpan * 100).roundToDouble() / 100;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Karşı teklif: ${t.sirketAd}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text('Teklif ${tlKurus(t.fiyat)} • senin fiyatın ${tlKurus(f)} • toplam ${tl(t.adet * f)}', style: bilgiStili),
        Slider(value: carpan, min: 0.7, max: 2, divisions: 26, onChanged: (v) => setState(() => carpan = v)),
        OyunButonu(
            yukseklik: 44,
            renk: altin,
            onTap: () {
              Navigator.of(context).pop();
              widget.onGonder(f);
            },
            child: const Text('GÖNDER')),
      ]),
    );
  }
}

class _OranFormu extends StatefulWidget {
  final OrtSirket s;
  final void Function(double oran) onKaydet;
  const _OranFormu(this.s, {required this.onKaydet});

  @override
  State<_OranFormu> createState() => _OranFormuState();
}

class _OranFormuState extends State<_OranFormu> {
  late double oran = widget.s.temettuOrani;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${widget.s.ad}: temettü oranı ${_yuzde(oran)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Text('Her oyun ayı net kârın bu kadarı ortaklara pay oranıyla dağıtılır (en çok %60; şirketin büyümesi için kalan kasada kalır).', style: bilgiStili),
          Slider(value: oran, min: 0, max: ortEnCokTemettu, divisions: 12, onChanged: (v) => setState(() => oran = (v * 20).round() / 20)),
          OyunButonu(
              yukseklik: 44,
              renk: altin,
              onTap: () {
                Navigator.of(context).pop();
                widget.onKaydet(oran);
              },
              child: const Text('KAYDET')),
        ]),
      );
}

class _HalkaArzFormu extends StatefulWidget {
  final Oyun o;
  final OrtSirket s;
  final void Function(double oran, double carpan) onArz;
  const _HalkaArzFormu(this.o, this.s, {required this.onArz});

  @override
  State<_HalkaArzFormu> createState() => _HalkaArzFormuState();
}

class _HalkaArzFormuState extends State<_HalkaArzFormu> {
  double oran = 0.25, carpan = 1;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, s = widget.s;
    final engel = o.halkaArzEngeli;
    if (engel != null) return Align(alignment: Alignment.centerLeft, child: Text(engel, style: bilgiStili));
    final fiyat = s.adil * carpan;
    final adet = (s.toplamAdet * oran).floor();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Arz oranı: ${_yuzde(oran)} ($adet hisse) • kontrol sende kalır', style: const TextStyle(fontSize: 13)),
      Slider(value: oran, min: 0.1, max: 0.49, divisions: 39, onChanged: (v) => setState(() => oran = v)),
      Text('Arz fiyatı: ${tlKurus(fiyat)} (adilin ${_yuzde(carpan)}) • en çok ${tl(adet * fiyat)} gelir', style: const TextStyle(fontSize: 13)),
      Slider(value: carpan, min: 0.8, max: 1.2, divisions: 8, onChanged: (v) => setState(() => carpan = v)),
      const Text('Hisseler borsada satışa çıkar; satılan her hisse parası ticaret hesabına gelir. Fiyat talebe ve şirket performansına göre değişir. '
          'Ortakların olunca her ay net kârından temettü ödersin.', style: bilgiStili),
      const SizedBox(height: 6),
      OyunButonu(yukseklik: 44, renk: altin, onTap: () => widget.onArz(oran, carpan), child: const Text('HALKA ARZ ET')),
    ]);
  }
}
