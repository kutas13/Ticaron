// Ürün stoğu, stok kuralları, raporlar, toplu yönetim, tedarikçiler, anlaşmalar, ticari borçlar ve transfer ekranları.
// Dükkan sayfasındaki stok kartından ve Lojistik sekmesinden açılır.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'logistics_ui.dart';
import 'parts.dart';
import 'theme.dart';

String adetYazi(double a) => tl(a).substring(1);

const _etiket = TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1);

Widget _baslikEtiketi(String yazi) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(yazi, style: _etiket));

Color kaliteRengi(double k) => k < 0.5 ? turuncu : (k > 1.5 ? altin : mavi);

/// Kalan ömür (gün) dükkandaki ya da depodaki koşula göre.
double kalanGun(Omur o, double tazelik, double carpan) => o.gun == null ? double.infinity : tazelik * o.gun! * carpan;

/// Ürünün küçük etiketleri: kalite, soğuk zincir, raf ömrü.
class UrunCipleri extends StatelessWidget {
  final Meslek m;
  final int urun;
  final double? kalite;
  const UrunCipleri(this.m, this.urun, {super.key, this.kalite});

  @override
  Widget build(BuildContext context) {
    final o = urunOmru(m, urun);
    return Wrap(spacing: 6, runSpacing: 4, children: [
      if (kalite != null) Cip(kaliteAdi(kalite!), renk: kaliteRengi(kalite!)),
      if (o.soguk) const Cip('Soğuk zincir', renk: mavi, ikon: Icons.ac_unit_rounded),
      if (o.bozulur) Cip('Rafta ${(o.gun! * dukkanOmurKati).round()} dk dayanır', renk: turuncu, ikon: Icons.timer_outlined),
    ]);
  }
}

// --- Ürün stoğu (dükkan) ---

class UrunStoguSayfasi extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const UrunStoguSayfasi(this.o, this.s, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final m = s.meslek;
    final liste = [
      ...s.raftakiler,
      for (var i = 0; i < urunSayisi; i++)
        if (!s.raftakiler.contains(i) && (s.urunStok.miktar(i) >= 0.5 || o.yoldaUrun(s, i) > 0)) i,
    ];
    final fire = s.istatistik.values.fold(0.0, (t, x) => t + x.fire);
    var yas = 0.0;
    for (final i in s.urunStok.urunler) {
      yas += s.urunStok.miktar(i) * s.urunStok.yas(i, o.bugun);
    }
    yas = s.stok <= 0 ? 0 : yas / s.stok;
    return Column(children: [
      SayfaBasligi('Ürün stoğu', alt: '${s.ad} • ${s.il.ad}', sol: EmojiSimge(m.ikon, renk: m.sektor.renk)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Row(children: [
            Expanded(child: Gosterge('Stok', '${s.stok.floor()}/${s.kapasite}', Icons.inventory_2_rounded, mavi, alt: m.sektor.urun)),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Bekleme', '${yas.toStringAsFixed(1).replaceAll('.', ',')} dk', Icons.hourglass_bottom_rounded, mor, alt: 'ortalama')),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Fire', adetYazi(fire), Icons.delete_sweep_rounded, fire > 0 ? kirmizi : soluk, alt: 'bu 30 dk')),
          ]),
          const SizedBox(height: 10),
          Kutu(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Row(children: [
              const Icon(Icons.smart_toy_rounded, color: mor, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Otomatik sipariş', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    s.var_('mudur')
                        ? 'Müdür ürün kurallarına göre sipariş verir; kural yoksa raf azalınca karışık alır.'
                        : 'Çalışması için bu dükkana müdür al.',
                    style: bilgiStili.copyWith(fontSize: 11.5),
                  ),
                ]),
              ),
              Switch(
                  value: s.otoSiparis,
                  onChanged: (v) => o.otoSiparisAyarla(s, v)),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OyunButonu(
                yukseklik: 44,
                renk: altin,
                ikon: Icons.leaderboard_rounded,
                onTap: () => alttanAc(context, (_) => UrunRaporuSayfasi(o, sube: s)),
                child: const Text('RAPOR'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OyunButonu(
                yukseklik: 44,
                renk: mavi,
                ikon: Icons.swap_horiz_rounded,
                onTap: s.stok >= 1 ? () => alttanAc(context, (_) => TransferFormu(o, kaynak: Hedef.sube(s))) : null,
                child: const Text('TRANSFER'),
              ),
            ),
          ]),
          for (final i in liste) Padding(padding: const EdgeInsets.only(top: 10), child: _UrunSatiri(o, s, i)),
          const SizedBox(height: 10),
          const Text(
            'Stok, satılan birimle (ör. ürün, porsiyon) tutulur. Bozulabilir ürünler son kullanma gününde fire olur; '
            'en eski parti önce satılır. Premium mal pahalıdır ama müşteri aynı fiyatta daha çok alır ve memnun kalır.',
            style: bilgiStili,
          ),
        ]),
      ),
    ]);
  }
}

class _UrunSatiri extends StatelessWidget {
  final Oyun o;
  final Sube s;
  final int i;
  const _UrunSatiri(this.o, this.s, this.i);

  @override
  Widget build(BuildContext context) {
    final m = s.meslek;
    final u = urunleri(m)[i];
    final st = s.urunStok;
    final q = st.miktar(i);
    final rafta = s.raftakiler.contains(i);
    final omur = urunOmru(m, i);
    final sinir = o.stokSiniri(s, i);
    final kaynak = o.kuralKaynagi(s, i);
    final gunluk = rafta ? o.urunGunlukTahmin(s, i) : 0.0;
    final yolda = o.yoldaUrun(s, i);
    final kalan = kalanGun(omur, st.tazelik(i), dukkanOmurKati);
    final ist = s.istatistik[i];
    return Kutu(
      padding: const EdgeInsets.all(12),
      kenar: q < 1 && rafta ? kirmizi : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(u.ikon, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili),
              Text(rafta ? 'Rafta • dakikada ~${adetYazi(gunluk)} satılır' : 'Rafta değil, satılmıyor', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(adetYazi(q), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: q < 1 ? kirmizi : Colors.white, fontFeatures: rakam)),
            if (yolda > 0) Text('+${adetYazi(yolda)} yolda', style: const TextStyle(color: mavi, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ]),
        const SizedBox(height: 8),
        UrunCipleri(m, i, kalite: q >= 0.5 ? st.kalite(i) : null),
        const SizedBox(height: 8),
        if (omur.bozulur && q >= 0.5) ...[
          Row(children: [
            Expanded(child: Ilerleme(st.tazelik(i), renk: st.tazelik(i) < 0.25 ? kirmizi : yesil, kalinlik: 6)),
            const SizedBox(width: 8),
            Text('SKT: ${kalan < 1 ? 'bugün' : '${kalan.floor()} dk'}', style: TextStyle(color: kalan < 1 ? kirmizi : soluk, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 6),
        ],
        Row(children: [
          Expanded(child: _Mini('Maliyet', q >= 0.5 ? tlKurus(st.maliyet(i)) : '-')),
          Expanded(child: _Mini('Bekleme', q >= 0.5 ? '${st.yas(i, o.bugun).toStringAsFixed(1).replaceAll('.', ',')} dk' : '-')),
          Expanded(child: _Mini('30 dk kâr', ist == null ? '-' : tl(ist.son30(ist.kar, ist.gKar, o.aydaGecen / aySuresi)))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.rule_rounded, size: 15, color: mor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              sinir == null ? 'Kural yok (müdür karışık alır)' : 'En az ${adetYazi(sinir.$1)} • en çok ${adetYazi(sinir.$2)} ($kaynak kuralı)',
              maxLines: 2,
              style: bilgiStili.copyWith(fontSize: 11.5),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OyunButonu(
              yukseklik: 38,
              renk: mor,
              onTap: () => alttanAc(context, (_) => StokAyarFormu(o, s, i)),
              child: const FittedBox(child: Text('KURAL')),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OyunButonu(
              yukseklik: 38,
              onTap: () => alttanAc(context, (_) => SiparisFormu(o, hedef: Hedef.sube(s), urun: i)),
              child: const FittedBox(child: Text('SİPARİŞ')),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OyunButonu(
              yukseklik: 38,
              renk: mavi,
              onTap: q >= 1 ? () => alttanAc(context, (_) => TransferFormu(o, kaynak: Hedef.sube(s), urun: i)) : null,
              child: const FittedBox(child: Text('TRANSFER')),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  final String ad, deger;
  const _Mini(this.ad, this.deger);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ad, style: const TextStyle(color: soluk, fontSize: 10.5)),
        FittedBox(child: Text(deger, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, fontFeatures: rakam))),
      ]);
}

/// Tedarikçi seçimi çipleri: en ucuz (null) ya da ürünü satan firmalar.
class _FirmaSecici extends StatelessWidget {
  final Meslek m;
  final int? urun;
  final String? secili;
  final ValueChanged<String?> onSec;
  const _FirmaSecici(this.m, this.urun, this.secili, this.onSec);

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        SecimCipi('En ucuz toptancı', secili: secili == null, onTap: () => onSec(null)),
        for (final f in tedarikcileri(m).where((f) => f.satar(urun)))
          SecimCipi(f.ad, alt: '${kaliteAdlari[f.kalite]} • ${f.il.ad}', secili: secili == f.id, renk: kaliteRengi(f.kalite.toDouble()), onTap: () => onSec(f.id)),
      ]);
}

class _VadeSecici extends StatelessWidget {
  final int enCok, secili;
  final ValueChanged<int> onSec;
  const _VadeSecici(this.enCok, this.secili, this.onSec);

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final v in vadeler)
          if (v <= enCok) SecimCipi(vadeAdi(v), secili: secili == v, renk: v == 0 ? yesil : turuncu, onTap: () => onSec(v)),
      ]);
}

/// Bir dükkanda bir ürünün en az / en çok stoğu, tedarikçisi ve vadesi.
class StokAyarFormu extends StatefulWidget {
  final Oyun o;
  final Sube s;
  final int urun;
  const StokAyarFormu(this.o, this.s, this.urun, {super.key});

  @override
  State<StokAyarFormu> createState() => _StokAyarFormuState();
}

class _StokAyarFormuState extends State<StokAyarFormu> {
  late final StokAyari? mevcut = widget.s.stokAyarlari[widget.urun];
  late double enAz = mevcut?.min ?? (widget.o.stokSiniri(widget.s, widget.urun)?.$1 ?? (widget.o.urunGunlukTahmin(widget.s, widget.urun) * 1).floorToDouble());
  late double enCok = mevcut?.max ?? (widget.o.stokSiniri(widget.s, widget.urun)?.$2 ?? (widget.o.urunGunlukTahmin(widget.s, widget.urun) * 3).floorToDouble());
  late String? firma = mevcut?.firma ?? widget.o.siparisTercihi(widget.s, widget.urun).$1;
  late int vade = mevcut?.vade ?? widget.o.siparisTercihi(widget.s, widget.urun).$2;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, s = widget.s, i = widget.urun;
    final m = s.meslek;
    final kap = s.kapasite.toDouble();
    enCok = enCok.clamp(0, kap);
    enAz = enAz.clamp(0, enCok);
    final f = tedarikciBul(firma);
    final enUzun = f?.enUzunVade ?? 0;
    if (vade > enUzun) vade = enUzun;
    final gunluk = max(1.0, o.urunGunlukTahmin(s, i));
    final omur = urunOmru(m, i);
    final uyari = omur.bozulur && enCok > gunluk * omur.gun! * dukkanOmurKati ? 'Bu kadar stok ömrü içinde satılamaz; fire olur.' : null;
    return Column(children: [
      SayfaBasligi('${urunleri(m)[i].ad} kuralı', alt: '${s.ad} • dakikada ~${adetYazi(gunluk)} satılır', sol: Text(urunleri(m)[i].ikon, style: const TextStyle(fontSize: 30))),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          UrunCipleri(m, i),
          _baslikEtiketi('EN ÇOK STOK (ÜRÜN KAPASİTESİ)'),
          MiktarSecici(deger: enCok, enCok: kap, onChanged: (v) => setState(() => enCok = v), etiket: (v) => '${adetYazi(v)} • ${(v / gunluk).toStringAsFixed(1).replaceAll('.', ',')} dk'),
          _baslikEtiketi('EN AZ STOK (ALTINA DÜŞÜNCE SİPARİŞ)'),
          MiktarSecici(deger: enAz, enCok: enCok, onChanged: (v) => setState(() => enAz = v), etiket: (v) => '${adetYazi(v)} • ${(v / gunluk).toStringAsFixed(1).replaceAll('.', ',')} dk'),
          if (uyari != null) Text(uyari, style: const TextStyle(color: kirmizi, fontSize: 12.5)),
          _baslikEtiketi('TEDARİKÇİ'),
          _FirmaSecici(m, i, firma, (v) => setState(() => firma = v)),
          _baslikEtiketi('ÖDEME'),
          _VadeSecici(enUzun, vade, (v) => setState(() => vade = v)),
          const SizedBox(height: 8),
          Text(
            'Müdür önce depodan sevk ister, sonra seçtiğin firmadan alır; firma olmazsa (en az sipariş, kapasite, borç) en ucuz toptancıya gider.',
            style: bilgiStili.copyWith(fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            ikon: Icons.save_rounded,
            onTap: () {
              o.urunAyariYap(s, i, StokAyari(enAz, enCok, firma: firma, vade: vade));
              Navigator.of(context).pop();
              bildir(context, 'Kural kaydedildi.', ikon: Icons.rule_rounded, renk: yesil);
            },
            child: const Text('KAYDET'),
          ),
          if (mevcut != null) ...[
            const SizedBox(height: 8),
            OyunButonu(
              renk: kirmizi,
              yukseklik: 44,
              onTap: () {
                o.urunAyariYap(s, i, null);
                Navigator.of(context).pop();
              },
              child: const Text('ŞUBE KURALINI KALDIR'),
            ),
          ],
        ]),
      ),
    ]);
  }
}

// --- Raporlar ---

class UrunRaporuSayfasi extends StatefulWidget {
  final Oyun o;
  final Sube? sube;
  const UrunRaporuSayfasi(this.o, {super.key, this.sube});

  @override
  State<UrunRaporuSayfasi> createState() => _UrunRaporuSayfasiState();
}

class _UrunRaporuSayfasiState extends State<UrunRaporuSayfasi> {
  String? meslek;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final zincirler = o.zincirler;
    final r = o.urunRaporlari(sube: widget.sube, meslek: widget.sube == null ? meslek : null);
    List<UrunRaporu> sirala(double Function(UrunRaporu) f, {bool Function(UrunRaporu)? filtre}) =>
        (r.where(filtre ?? ((UrunRaporu x) => f(x) > 0)).toList()..sort((a, b) => f(b).compareTo(f(a)))).take(6).toList();
    final satan = sirala((x) => x.adet);
    final karli = sirala((x) => x.kar);
    final satilmayan = sirala((x) => x.stokDegeri, filtre: o.satilmiyor);
    final fire = sirala((x) => x.fire);
    final bekleyen = sirala((x) => x.ortYas, filtre: (x) => x.stok >= 1);
    return Column(children: [
      SayfaBasligi('Ürün raporu', alt: widget.sube?.ad ?? 'Bütün şubeler • son 30 dakika', sol: const Simge(Icons.leaderboard_rounded, renk: altin, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (widget.sube == null && zincirler.length > 1)
            Wrap(spacing: 8, runSpacing: 8, children: [
              SecimCipi('Hepsi', secili: meslek == null, onTap: () => setState(() => meslek = null)),
              for (final z in zincirler) SecimCipi('${z.meslek.ikon} ${z.ad}', secili: meslek == z.meslek.ad, onTap: () => setState(() => meslek = z.meslek.ad)),
            ]),
          _RaporBolumu('En çok satan', Icons.trending_up_rounded, yesil, satan, (x) => '${adetYazi(x.adet)} ad.', alt: (x) => 'Ciro ${tl(x.ciro)}'),
          _RaporBolumu('En çok kâr ettiren', Icons.paid_rounded, altin, karli, (x) => tl(x.kar), alt: (x) => 'Marj ${yuzde(x.marj, basamak: 0)}'),
          _RaporBolumu('Satılmayan ürünler', Icons.block_rounded, kirmizi, satilmayan, (x) => tl(x.stokDegeri),
              alt: (x) => '${adetYazi(x.stok)} stokta • ${x.sonSatis < 0 ? 'hiç satılmadı' : '${o.bugun - x.sonSatis} gündür satış yok'}',
              bos: 'Stokta bekleyip satılmayan ürün yok.'),
          _RaporBolumu('En uzun bekleyen stok', Icons.hourglass_bottom_rounded, mor, bekleyen, (x) => '${x.ortYas.toStringAsFixed(1).replaceAll('.', ',')} dk',
              alt: (x) => '${adetYazi(x.stok)} stokta • ${tl(x.stokDegeri)}'),
          _RaporBolumu('Fire ve bozulma', Icons.delete_sweep_rounded, turuncu, fire, (x) => '${adetYazi(x.fire)} ad.', bos: 'Fire yok.'),
        ]),
      ),
    ]);
  }
}

class _RaporBolumu extends StatelessWidget {
  final String baslik, bos;
  final IconData ikon;
  final Color renk;
  final List<UrunRaporu> l;
  final String Function(UrunRaporu) deger;
  final String Function(UrunRaporu)? alt;
  const _RaporBolumu(this.baslik, this.ikon, this.renk, this.l, this.deger, {this.alt, this.bos = 'Henüz veri yok.'});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Kutu(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Baslik(ikon, baslik, renk: renk),
            const SizedBox(height: 6),
            if (l.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(bos, style: bilgiStili)),
            for (final x in l)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Text(x.bilgi.ikon, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x.bilgi.ad} • ${x.meslek.ad}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      if (alt != null) Text(alt!(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text(deger(x), style: TextStyle(color: renk, fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam)),
                ]),
              ),
          ]),
        ),
      );
}

// --- Toplu yönetim (zincir) ---

class TopluYonetimSayfasi extends StatefulWidget {
  final Oyun o;
  const TopluYonetimSayfasi(this.o, {super.key});

  @override
  State<TopluYonetimSayfasi> createState() => _TopluYonetimSayfasiState();
}

class _TopluYonetimSayfasiState extends State<TopluYonetimSayfasi> {
  String? secili;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final zincirler = o.zincirler;
    final z = zincirler.firstWhere((x) => x.meslek.ad == secili, orElse: () => zincirler.first);
    final m = z.meslek;
    final mudurlu = z.subeler.where((s) => s.var_('mudur')).length;
    final otomatik = z.subeler.where((s) => s.otoSiparis).length;
    final ayar = o.zincirAyarlari[m.ad];
    final ozel = z.subeler.where((s) => s.stokAyarlari.isNotEmpty).length;
    return Column(children: [
      const SayfaBasligi('Toplu yönetim', alt: 'Bütün şubelere tek seferde uygula', sol: Simge(Icons.hub_rounded, renk: mor, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (zincirler.length > 1) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in zincirler) SecimCipi('${x.meslek.ikon} ${x.ad}', alt: '${x.subeler.length} şube', secili: x.meslek.ad == m.ad, onTap: () => setState(() => secili = x.meslek.ad)),
            ]),
            const SizedBox(height: 12),
          ],
          Row(children: [
            Expanded(child: Gosterge('Şube', '${z.subeler.length}', Icons.store_rounded, ana)),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Müdürlü', '$mudurlu', Icons.badge_rounded, mor)),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Otomatik', '$otomatik', Icons.smart_toy_rounded, yesil)),
          ]),
          const SizedBox(height: 10),
          Kutu(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Baslik(Icons.smart_toy_rounded, 'Otomatik sipariş', renk: yesil, alt: 'Müdürler kurallara göre kendisi alır'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OyunButonu(
                    yukseklik: 42,
                    renk: yesil,
                    onTap: otomatik == z.subeler.length ? null : () => o.zincirOtomasyon(m, true),
                    child: const FittedBox(child: Text('HEPSİNDE AÇ')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OyunButonu(
                    yukseklik: 42,
                    renk: kirmizi,
                    onTap: otomatik == 0 ? null : () => o.zincirOtomasyon(m, false),
                    child: const FittedBox(child: Text('HEPSİNDE KAPAT')),
                  ),
                ),
              ]),
              if (mudurlu < z.subeler.length) ...[
                const SizedBox(height: 8),
                OyunButonu(
                  yukseklik: 42,
                  renk: mor,
                  ikon: Icons.person_add_rounded,
                  onTap: () {
                    final n = o.zincirOtomasyon(m, true, mudurAta: true);
                    bildir(context, '$n şubeye müdür alındı. Maaşları 30 dakikada bir ödenir.', ikon: Icons.badge_rounded, renk: mor);
                  },
                  child: FittedBox(child: Text('${z.subeler.length - mudurlu} ŞUBEYE MÜDÜR AL • ${tl(o.maas(calisanlar.firstWhere((c) => c.id == 'mudur')))} / 30 dk')),
                ),
              ],
            ]),
          ),
          Bolum('Ürün kuralları', alt: 'Dakikalık satışa göre en az / en çok stok. Her şube kendi satışına göre hesaplar.'),
          if (ozel > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('$ozel şubede şubeye özel kural var; zincir kuralı uygulanınca o ürünün özel kuralı silinir.', style: bilgiStili.copyWith(fontSize: 11.5)),
            ),
          for (var i = 0; i < urunSayisi; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => alttanAc(context, (_) => ZincirKuralFormu(o, m, i)),
                child: Kutu(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Text(urunleri(m)[i].ikon, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(urunleri(m)[i].ad, style: baslikStili.copyWith(fontSize: 14)),
                        Text(
                          ayar?.urunler[i] == null
                              ? 'Kural yok'
                              : () {
                                  final k = ayar!.urunler[i]!;
                                  return '${_gun(k.minGun)} - ${_gun(k.maxGun)} dakikalık satış • ${tedarikciBul(k.firma)?.ad ?? 'en ucuz'} • ${vadeAdi(k.vade)}';
                                }(),
                          maxLines: 2,
                          style: bilgiStili.copyWith(fontSize: 11.5),
                        ),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: soluk),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

String _gun(double g) => g.toStringAsFixed(g == g.roundToDouble() ? 0 : 1).replaceAll('.', ',');

/// Zincirin bir ürünü için kural ve toplu fiyat.
class ZincirKuralFormu extends StatefulWidget {
  final Oyun o;
  final Meslek m;
  final int urun;
  const ZincirKuralFormu(this.o, this.m, this.urun, {super.key});

  @override
  State<ZincirKuralFormu> createState() => _ZincirKuralFormuState();
}

class _ZincirKuralFormuState extends State<ZincirKuralFormu> {
  late final UrunKurali? mevcut = widget.o.zincirAyarlari[widget.m.ad]?.urunler[widget.urun];
  late double enAz = mevcut?.minGun ?? 1, enCok = mevcut?.maxGun ?? 3;
  late String? firma = mevcut?.firma;
  late int vade = mevcut?.vade ?? 0;
  double fiyat = 1;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, m = widget.m, i = widget.urun;
    final f = tedarikciBul(firma);
    final enUzun = f?.enUzunVade ?? 0;
    if (vade > enUzun) vade = enUzun;
    enCok = enCok.clamp(0.5, 10);
    enAz = enAz.clamp(0, enCok);
    final omur = urunOmru(m, i);
    final subeSayisi = o.subeler.where((s) => s.meslekAdi == m.ad).length;
    return Column(children: [
      SayfaBasligi('${urunleri(m)[i].ad} • zincir', alt: '$subeSayisi şubeye uygulanır', sol: Text(urunleri(m)[i].ikon, style: const TextStyle(fontSize: 30))),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          UrunCipleri(m, i),
          _baslikEtiketi('EN ÇOK STOK: ${_gun(enCok)} GÜNLÜK SATIŞ'),
          Slider(value: enCok, min: 0.5, max: 10, divisions: 19, onChanged: (v) => setState(() => enCok = max(v, enAz))),
          _baslikEtiketi('EN AZ STOK: ${_gun(enAz)} GÜNLÜK SATIŞ'),
          Slider(value: enAz, min: 0, max: 10, divisions: 20, onChanged: (v) => setState(() => enAz = min(v, enCok))),
          if (omur.bozulur && enCok > omur.gun! * dukkanOmurKati * 0.7)
            Text('Bozulabilir ürün: en çok stok ömrün %70\'iyle (${_gun(omur.gun! * dukkanOmurKati * 0.7)} dk) sınırlanır.', style: const TextStyle(color: turuncu, fontSize: 12)),
          _baslikEtiketi('TEDARİKÇİ'),
          _FirmaSecici(m, i, firma, (v) => setState(() => firma = v)),
          _baslikEtiketi('ÖDEME'),
          _VadeSecici(enUzun, vade, (v) => setState(() => vade = v)),
          const SizedBox(height: 14),
          OyunButonu(
            ikon: Icons.done_all_rounded,
            onTap: () {
              final n = o.zincirKuraliUygula(m, i, UrunKurali(enAz, enCok, firma: firma, vade: vade));
              Navigator.of(context).pop();
              bildir(context, '$n şubeye uygulandı.', ikon: Icons.done_all_rounded, renk: yesil);
            },
            child: Text('$subeSayisi ŞUBEYE UYGULA'),
          ),
          if (mevcut != null) ...[
            const SizedBox(height: 8),
            OyunButonu(
              renk: kirmizi,
              yukseklik: 44,
              onTap: () {
                o.zincirKuraliUygula(m, i, null, subeAyarlariniSil: false);
                Navigator.of(context).pop();
              },
              child: const Text('ZİNCİR KURALINI KALDIR'),
            ),
          ],
          _baslikEtiketi('TOPLU FİYAT: PİYASANIN ${yuzde(fiyat, basamak: 0)}'),
          Slider(value: fiyat, min: enDusukCarpan, max: tavanCarpan, divisions: 16, onChanged: (v) => setState(() => fiyat = v)),
          OyunButonu(
            renk: altin,
            yukseklik: 44,
            ikon: Icons.sell_rounded,
            onTap: () {
              final n = o.zincirFiyatUygula(m, i, fiyat);
              bildir(context, '${urunleri(m)[i].ad} fiyatı $n şubede güncellendi.', ikon: Icons.sell_rounded, renk: altin);
            },
            child: const Text('FİYATI HEPSİNE UYGULA'),
          ),
        ]),
      ),
    ]);
  }
}

// --- Tedarikçiler, anlaşmalar, ticari borçlar ---

class TedarikcilerSayfasi extends StatefulWidget {
  final Oyun o;
  const TedarikcilerSayfasi(this.o, {super.key});

  @override
  State<TedarikcilerSayfasi> createState() => _TedarikcilerSayfasiState();
}

class _TedarikcilerSayfasiState extends State<TedarikcilerSayfasi> {
  String? secili;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final meslekler = o.zincirler.map((z) => z.meslek).toList();
    final m = meslekler.firstWhere((x) => x.ad == secili, orElse: () => meslekler.first);
    return Column(children: [
      SayfaBasligi('Tedarikçiler', alt: '${tedarikciAdi(m)} firmaları, anlaşmalar ve borçlar', sol: const Simge(Icons.handshake_rounded, renk: yesil, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (meslekler.length > 1)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in meslekler) SecimCipi('${x.ikon} ${x.ad}', secili: x.ad == m.ad, onTap: () => setState(() => secili = x.ad)),
            ]),
          Row(children: [
            Expanded(child: Gosterge('Ticari borç', tl(o.ticariBorcToplam), Icons.receipt_long_rounded, o.ticariBorcToplam > 0 ? turuncu : soluk, alt: 'limit ${tl(o.ticariBorcLimiti)}')),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Anlaşma', '${o.anlasmalar.length}', Icons.handshake_rounded, yesil, alt: 'düzenli sipariş')),
          ]),
          if (o.ticariBorclar.isNotEmpty) ...[
            const Bolum('Ticari borçlar', alt: 'Vadesi gelince kasadan otomatik ödenir. Ödenmezse faiz, sonra icra.'),
            Kutu(
              padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              child: Column(children: [
                for (final b in [...o.ticariBorclar]..sort((a, b) => a.vadeGunu.compareTo(b.vadeGunu))) _BorcSatiri(o, b),
              ]),
            ),
          ],
          if (o.anlasmalar.isNotEmpty) ...[
            const Bolum('Anlaşmalarım', alt: 'Sabit fiyatla düzenli teslimat. Erken bitirmenin cezası var.'),
            for (final a in o.anlasmalar) Padding(padding: const EdgeInsets.only(bottom: 8), child: _AnlasmaKarti(o, a)),
          ],
          Bolum('${m.ad} tedarikçileri', alt: 'Toptancılar peşin satar; firmalar kalite, vade ve sadakat indirimi sunar.'),
          for (final f in tedarikcileri(m)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _FirmaKarti(o, f)),
        ]),
      ),
    ]);
  }
}

class _BorcSatiri extends StatelessWidget {
  final Oyun o;
  final TicariBorc b;
  const _BorcSatiri(this.o, this.b);

  @override
  Widget build(BuildContext context) {
    final kalan = b.vadeGunu - o.bugun;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(b.gecikenGun > 0 ? Icons.warning_rounded : Icons.event_rounded, size: 18, color: b.gecikenGun > 0 ? kirmizi : turuncu),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.firmaAdi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            Text(b.gecikenGun > 0 ? '${b.gecikenGun} dk gecikti • ${icraGunu - b.gecikenGun} dk sonra icra' : 'Vade: $kalan dk sonra',
                style: TextStyle(color: b.gecikenGun > 0 ? kirmizi : soluk, fontSize: 11)),
          ]),
        ),
        Text(tl(b.tutar), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam)),
        TextButton(
          onPressed: o.para >= b.tutar
              ? () {
                  if (o.borcOde(b)) bildir(context, 'Borç ödendi.', ikon: Icons.check_circle_rounded, renk: yesil);
                }
              : null,
          child: const Text('Öde'),
        ),
      ]),
    );
  }
}

class _AnlasmaKarti extends StatelessWidget {
  final Oyun o;
  final Anlasma a;
  const _AnlasmaKarti(this.o, this.a);

  @override
  Widget build(BuildContext context) {
    final m = a.meslek;
    final h = o.anlasmaHedefi(a);
    final ceza = o.anlasmaCezasiTutar(a);
    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.handshake_rounded, color: yesil, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(a.tedarikci?.ad ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 14))),
          Cip('${max(0, a.bitis - o.bugun)} dk kaldı', renk: yesil),
        ]),
        const SizedBox(height: 6),
        Text(
          '${a.periyot} dakikada bir ${adetYazi(a.adet)} ${a.urun == null ? m.sektor.urun : urunleri(m)[a.urun!].ad} → ${h?.ad ?? '-'} • ${vadeAdi(a.vade)}',
          style: bilgiStili.copyWith(fontSize: 12),
        ),
        Text('Birim ${tlKurus(a.birimAlis * o.endeks / a.endeks)} (sabit) • ${a.teslim} teslim${a.aksama > 0 ? ' • ${a.aksama} aksama' : ''}',
            style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: o.para >= ceza
                ? () async {
                    final evet = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Anlaşmayı bitir'),
                        content: Text(ceza > 0 ? 'Erken bitirme cezası ${tl(ceza)}.' : 'Anlaşma sona erecek.', style: const TextStyle(color: soluk)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bitir')),
                        ],
                      ),
                    );
                    if (evet == true) o.anlasmaIptal(a);
                  }
                : null,
            icon: const Icon(Icons.cancel_rounded, size: 16),
            label: Text(ceza > 0 ? 'Bitir (ceza ${tl(ceza)})' : 'Bitir'),
          ),
        ),
      ]),
    );
  }
}

class _FirmaKarti extends StatelessWidget {
  final Oyun o;
  final Tedarikci f;
  const _FirmaKarti(this.o, this.f);

  @override
  Widget build(BuildContext context) {
    final m = f.meslek;
    final il = o.tedarikIliskileri[f.id];
    final alim = il?.alim ?? 0;
    final sonraki = sonrakiKademe(alim);
    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili),
              Text('${f.il.ad} • ${bolgeNotu(m, f.plaka)}', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          Cip(kaliteAdlari[f.kalite], renk: kaliteRengi(f.kalite.toDouble())),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          Cip('Güven ${yuzde(f.guvenilirlik, basamak: 0)}', renk: f.guvenilirlik >= 0.9 ? yesil : (f.guvenilirlik >= 0.82 ? altin : kirmizi), ikon: Icons.verified_rounded),
          Cip('Hazırlık ${(f.hazirlik / 24).toStringAsFixed(1).replaceAll('.', ',')} dk', renk: mavi, ikon: Icons.schedule_rounded),
          Cip('${_gun(f.minPalet)}-${f.maksPalet.round()} palet', renk: mor, ikon: Icons.view_in_ar_rounded),
          Cip(f.enUzunVade == 0 ? 'Yalnız peşin' : '${f.enUzunVade} dakikaya kadar vade', renk: turuncu, ikon: Icons.event_rounded),
          if (sogukUrunVar(m)) Cip(f.soguk ? 'Soğutmalı araç' : 'Soğutması yok', renk: f.soguk ? mavi : kirmizi, ikon: Icons.ac_unit_rounded),
          Cip('Toplu indirim x${f.topluCarpan.toStringAsFixed(1).replaceAll('.', ',')}', renk: yesil),
        ]),
        const SizedBox(height: 8),
        Text('Ürünler: ${f.urunler.map((u) => urunleri(m)[u].ad).join(', ')}', style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 4),
        Text(
          il == null
              ? 'Henüz alışveriş yok. Düzenli alımda %2-8 sadakat indirimi.'
              : 'Sadakat indirimi ${yuzde(il.indirim, basamak: 0)} • ${il.siparis} sipariş'
                  '${il.gecikme > 0 ? ' • ${il.gecikme} gecikme' : ''}${il.eksik > 0 ? ' • ${il.eksik} eksik' : ''}'
                  '${sonraki != null ? ' • sonraki kademeye ${tl(sonraki * o.endeks)}' : ''}',
          style: TextStyle(color: il != null && il.geciken > 0 ? kirmizi : soluk, fontSize: 11.5),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OyunButonu(
              yukseklik: 40,
              onTap: () => alttanAc(context, (_) => SiparisFormu(o, meslek: m, firma: f.id)),
              child: const FittedBox(child: Text('SİPARİŞ')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OyunButonu(
              yukseklik: 40,
              renk: yesil,
              onTap: () => alttanAc(context, (_) => AnlasmaFormu(o, f)),
              child: const FittedBox(child: Text('ANLAŞMA YAP')),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Uzun vadeli anlaşma formu.
class AnlasmaFormu extends StatefulWidget {
  final Oyun o;
  final Tedarikci f;
  const AnlasmaFormu(this.o, this.f, {super.key});

  @override
  State<AnlasmaFormu> createState() => _AnlasmaFormuState();
}

class _AnlasmaFormuState extends State<AnlasmaFormu> {
  late Hedef h = widget.o.hedeflerFor(widget.f.meslek).first;
  int? urun;
  late double adet = widget.f.minAdet(widget.f.meslek);
  int periyot = 3, sure = 3, vade = 0;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, f = widget.f, m = f.meslek;
    final mn = f.minAdet(m), mx = f.maksAdet(m);
    adet = adet.clamp(mn, mx);
    final t = o.firmaTeklifi(f, m, urun: urun, hedefPlaka: h.plaka, adet: adet, vade: vade);
    final birim = t.birimAlis * (1 - anlasmaIndirimi);
    final teslimSayisi = (sure * 30 / periyot).ceil();
    final sorun = o.anlasmaSorunu(f, m, urun, adet, vade, h);
    return Column(children: [
      SayfaBasligi('Anlaşma yap', alt: f.ad, sol: const Simge(Icons.handshake_rounded, renk: yesil, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          const Text('Fiyat imza günündeki fiyattan %4 indirimli sabitlenir; yalnızca enflasyonla güncellenir. '
              'Piyasa yükselse de etkilenmezsin. Teslimat günü yer ya da para yoksa aksar; üç aksamada firma anlaşmayı bozar.', style: bilgiStili),
          _baslikEtiketi('NEREYE'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in o.hedeflerFor(m)) SecimCipi(x.ad, secili: x == h, renk: x.depo != null ? mavi : ana, onTap: () => setState(() => h = x)),
          ]),
          _baslikEtiketi('ÜRÜN'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SecimCipi('Karışık', secili: urun == null, onTap: () => setState(() => urun = null)),
            for (final u in f.urunler) SecimCipi('${urunleri(m)[u].ikon} ${urunleri(m)[u].ad}', secili: urun == u, onTap: () => setState(() => urun = u)),
          ]),
          _baslikEtiketi('TESLİMAT BAŞINA MİKTAR'),
          MiktarSecici(
            deger: adet,
            enCok: mx,
            onChanged: (v) => setState(() => adet = max(mn, v)),
            etiket: (v) => '${adetYazi(v)} ${m.sektor.urun}',
          ),
          _baslikEtiketi('SIKLIK'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in const [1, 2, 3, 5, 7, 10]) SecimCipi('$p dakikada bir', secili: periyot == p, onTap: () => setState(() => periyot = p)),
          ]),
          _baslikEtiketi('SÜRE'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in const [1, 3, 6, 12]) SecimCipi('$a ay', secili: sure == a, onTap: () => setState(() => sure = a)),
          ]),
          _baslikEtiketi('ÖDEME'),
          _VadeSecici(f.enUzunVade, vade, (v) => setState(() => vade = v)),
          const SizedBox(height: 12),
          Kutu(
            child: Column(children: [
              Satir('Sabit birim fiyat', tlKurus(birim), alt: 'KDV hariç, nakliye ayrı'),
              Satir('Teslimat başına (KDV dahil)', tl(adet * birim * (1 + m.sektor.kdv) + t.nakliye.ucret * (1 + nakliyeKdv))),
              if (vade > 0) Satir('Vade farkı', yuzde(t.vadeOrani), alt: 'her teslimatta borç olarak yazılır'),
              Satir('Teslimat sayısı', '$teslimSayisi', kalin: true),
            ]),
          ),
          if (sorun != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
          const SizedBox(height: 14),
          OyunButonu(
            renk: yesil,
            ikon: Icons.draw_rounded,
            onTap: sorun == null
                ? () {
                    if (o.anlasmaYap(f, m, urun: urun, adet: adet, periyot: periyot, sureAy: sure, h: h, vade: vade)) {
                      Navigator.of(context).pop();
                      bildir(context, 'Anlaşma imzalandı. İlk teslimat yarın yola çıkar.', ikon: Icons.handshake_rounded, renk: yesil);
                    }
                  }
                : null,
            child: const Text('İMZALA'),
          ),
        ]),
      ),
    ]);
  }
}

// --- Transfer ---

/// Depo, dükkan arasında mal gönderme: depodan depoya, depodan dükkana, dükkandan dükkana ya da depoya.
class TransferFormu extends StatefulWidget {
  final Oyun o;
  final Hedef? kaynak;
  final int? urun;
  const TransferFormu(this.o, {super.key, this.kaynak, this.urun});

  @override
  State<TransferFormu> createState() => _TransferFormuState();
}

class _TransferFormuState extends State<TransferFormu> {
  late Meslek m = widget.kaynak?.sube?.meslek ?? _meslekler().firstOrNull ?? widget.o.zincirler.first.meslek;
  late Hedef? k = widget.kaynak;
  Hedef? h;
  late int? urun = widget.urun;
  double? adet;
  bool? soguk;

  List<Meslek> _meslekler() => [
        for (final z in widget.o.zincirler)
          if (_kaynaklar(z.meslek).isNotEmpty) z.meslek,
      ];

  List<Hedef> _kaynaklar(Meslek x) => [
        for (final d in widget.o.depolar)
          if (d.adet(x.ad) >= 1) Hedef.depo(d),
        for (final s in widget.o.subeler)
          if (s.meslekAdi == x.ad && s.stok >= 1) Hedef.sube(s),
      ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final kaynaklar = _kaynaklar(m);
    if (k == null || !kaynaklar.contains(k)) k = kaynaklar.firstOrNull;
    final hedefler = o.hedeflerFor(m).where((x) => x != k).toList();
    if (h == null || !hedefler.contains(h)) h = hedefler.firstOrNull;
    final k0 = k, h0 = h;
    if (k0 == null || h0 == null) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        const SayfaBasligi('Transfer'),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 40),
          child: Text('Transfer için malı olan bir yer ve ikinci bir şube ya da depo gerekiyor.', style: bilgiStili),
        ),
      ]);
    }
    final st = k0.sube?.urunStok ?? k0.depo!.urunStok[m.ad];
    final urunler = st?.urunler.toList() ?? <int>[];
    urunler.sort();
    if (urun != null && !urunler.contains(urun)) urun = null;
    var enCok = min(o.transferEdilebilir(k0, m, urun: urun), urun != null && h0.sube != null ? o.urunBosYer(h0.sube!, urun!) : o.bosYer(h0, m)).floorToDouble();
    enCok = max(0, enCok);
    final a = (adet ?? enCok).clamp(0.0, enCok);
    final gerekli = o.transferSogukMu(k0, m, urun: urun);
    final sg = soguk ?? gerekli;
    final n = o.transferNakliyesi(k0.plaka, h0.plaka, max(1, a), m, soguk: sg);
    final tutar = n.ucret * (1 + nakliyeKdv);
    return Column(children: [
      const SayfaBasligi('Transfer', alt: 'Kendi aracınla depo ve şubeler arasında', sol: Simge(Icons.swap_horiz_rounded, renk: mavi, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (widget.kaynak == null && _meslekler().length > 1) ...[
            const Text('MAL', style: _etiket),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in _meslekler())
                SecimCipi('${x.ikon} ${x.ad}',
                    secili: x.ad == m.ad,
                    onTap: () => setState(() {
                          m = x;
                          k = null;
                          h = null;
                          urun = null;
                          adet = null;
                        })),
            ]),
          ],
          _baslikEtiketi('NEREDEN'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in kaynaklar)
              SecimCipi(x.ad,
                  alt: adetYazi(x.sube?.stok ?? x.depo!.adet(m.ad)),
                  secili: x == k0,
                  renk: x.depo != null ? mavi : ana,
                  onTap: () => setState(() {
                        k = x;
                        adet = null;
                      })),
          ]),
          _baslikEtiketi('NEREYE'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in hedefler)
              SecimCipi(x.ad,
                  alt: 'boş ${adetYazi(o.bosYer(x, m))}',
                  secili: x == h0,
                  renk: x.depo != null ? mavi : ana,
                  onTap: () => setState(() {
                        h = x;
                        adet = null;
                      })),
          ]),
          _baslikEtiketi('ÜRÜN'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SecimCipi('Karışık', secili: urun == null, onTap: () => setState(() => urun = null)),
            for (final u in urunler)
              SecimCipi('${urunleri(m)[u].ikon} ${urunleri(m)[u].ad}',
                  alt: adetYazi(st!.miktar(u)),
                  secili: urun == u,
                  onTap: () => setState(() {
                        urun = u;
                        adet = null;
                      })),
          ]),
          _baslikEtiketi('MİKTAR'),
          MiktarSecici(deger: a, enCok: enCok, onChanged: (v) => setState(() => adet = v), etiket: (v) => '${adetYazi(v)} ${m.sektor.urun}'),
          if (gerekli || soguk != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: sg,
              onChanged: (v) => setState(() => soguk = v),
              title: const Text('Soğutmalı araç', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(sg ? 'Nakliye %${(frigorifikFarki * 100).round()} pahalı, mal bozulmaz.' : 'Soğuk ürünün yolda saatte %${(sogutmasizFireSaat * 100).toStringAsFixed(1).replaceAll('.', ',')}\'i bozulur.',
                  style: bilgiStili.copyWith(fontSize: 11.5)),
            ),
          Kutu(
            child: Column(children: [
              Satir('Nakliye', tl(n.ucret), alt: '${n.araclar.isEmpty ? '-' : n.araclar}, ${n.km.round()} km, ${sureYazi(n.sure)}'),
              Satir('Birim başına', a >= 1 ? tlKurus(n.ucret / a) : '-', renk: altin, alt: 'maliyete eklenir'),
              const Divider(height: 16),
              Satir('Ödenecek (KDV dahil)', tl(tutar), kalin: true, renk: o.para >= tutar ? Colors.white : kirmizi),
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: mavi,
            ikon: Icons.local_shipping_rounded,
            onTap: a >= 1 && o.para >= tutar
                ? () {
                    if (o.transferEt(k0, h0, m, a, urun: urun, soguk: sg)) {
                      Navigator.of(context).pop();
                      bildir(context, '${adetYazi(a)} ${m.sektor.urun} ${h0.ad} için yola çıktı.', ikon: Icons.local_shipping_rounded, renk: mavi);
                    }
                  }
                : null,
            child: Text(a < 1 ? 'MİKTAR SEÇ' : 'GÖNDER  •  ${tl(tutar)}'),
          ),
        ]),
      ),
    ]);
  }
}
