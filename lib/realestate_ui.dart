// G11: Gayrimenkul ve inşaat ekranları. Finans sekmesindeki kart ve il detayındaki kısa satırdan açılır; şirket değeri 2,5 Mn'ye
// ulaşmayan oyuncuya görünmez (kademeli açılış). Türler şirket büyüdükçe açılır; inşaat sekmesi 10 Mn'de görünür.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'factory.dart' show malAdi;
import 'game.dart';
import 'parts.dart';
import 'realestate.dart';
import 'theme.dart';

String _sayi(num x) {
  final s = x.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

String _yuzde(double v, [int h = 1]) => '%${(v * 100).toStringAsFixed(h).replaceAll('.', ',')}';

IconData _ikon(MulkTuru t) => switch (t) {
      MulkTuru.arsa => Icons.landscape_rounded,
      MulkTuru.tarla => Icons.grass_rounded,
      MulkTuru.dukkan => Icons.storefront_rounded,
      MulkTuru.depo => Icons.warehouse_rounded,
      MulkTuru.fabrika => Icons.factory_rounded,
      MulkTuru.apartman => Icons.apartment_rounded,
      MulkTuru.villa => Icons.villa_rounded,
      MulkTuru.site => Icons.holiday_village_rounded,
      MulkTuru.avm => Icons.local_mall_rounded,
      MulkTuru.otel => Icons.hotel_rounded,
      MulkTuru.plaza => Icons.business_rounded,
      MulkTuru.isMerkezi => Icons.corporate_fare_rounded,
      MulkTuru.holding => Icons.domain_rounded,
    };

String _alan(double m2, int adet) => adet > 1 ? '$adet birim • ${_sayi(m2)} m²' : '${_sayi(m2)} m²';

/// Finans sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class GayrimenkulGirisi extends StatelessWidget {
  final Oyun o;
  const GayrimenkulGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.gayrimenkulAcik) return const SizedBox.shrink();
    final g = o.gayrimenkul;
    final yeni = !g.tanitildi;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Bolum('Gayrimenkul'),
      GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GayrimenkulSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(14),
          kenar: yeni ? altin : null,
          child: Row(children: [
            const Icon(Icons.location_city_rounded, color: altin),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Gayrimenkul ve inşaat', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  yeni
                      ? 'Yeni: kiracı olma, arsa ve bina satın al, inşaat yap'
                      : '${g.mulkler.length} gayrimenkul • ${tl(o.gmMulkDegeri)} • ${g.projeler.length} proje',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (yeni) const Cip('Yeni', renk: altin),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    ]);
  }
}

/// İl detayındaki kısa satır: o ilde gayrimenkul sayfasını açar.
class IlGayrimenkulSatiri extends StatelessWidget {
  final Oyun o;
  final Il il;
  const IlGayrimenkulSatiri(this.o, this.il, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.gayrimenkulAcik) return const SizedBox.shrink();
    final n = o.gayrimenkul.mulkler.where((m) => m.plaka == il.plaka).length;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: OyunButonu(
        renk: altin,
        yukseklik: 42,
        ikon: Icons.location_city_rounded,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GayrimenkulSayfasi(o, il: il))),
        child: Text(n > 0 ? 'GAYRİMENKUL ($n)' : 'GAYRİMENKUL AL'),
      ),
    );
  }
}

class GayrimenkulSayfasi extends StatefulWidget {
  final Oyun o;
  final Il? il;
  const GayrimenkulSayfasi(this.o, {super.key, this.il});

  @override
  State<GayrimenkulSayfasi> createState() => _GayrimenkulSayfasiState();
}

class _GayrimenkulSayfasiState extends State<GayrimenkulSayfasi> {
  int sekme = 0;
  late int plaka = widget.il?.plaka ?? widget.o.sube.plaka;
  MulkTuru tur = MulkTuru.arsa;

  @override
  void initState() {
    super.initState();
    if (widget.il != null && widget.o.gayrimenkul.mulkler.isEmpty) sekme = 1;
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: o,
            builder: (context, _) {
              final g = o.gayrimenkul;
              final adlar = ['Portföy', 'Satın al', if (o.insaatAcik) 'İnşaat'];
              if (sekme >= adlar.length) sekme = 0;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Gayrimenkul', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Kiracı olma: al, kirala, kullan, inşa et', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!g.tanitildi) ...[const SizedBox(height: 8), _tanitim(g)],
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Gosterge('Toplam değer', tl(o.gayrimenkulDegeri), Icons.account_balance_rounded, altin, alt: 'şirket değerine dahil')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Gosterge('30 dakikalık net', tl(o.gmAylikKira - o.gmAylikGider), Icons.payments_rounded, o.gmAylikKira - o.gmAylikGider >= 0 ? yesil : kirmizi,
                        alt: 'kira ${tl(o.gmAylikKira)}'),
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  for (final (i, ad) in adlar.indexed)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                        child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: altin),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                ...switch (sekme) {
                  0 => _portfoy(o),
                  1 => _satinAl(o),
                  _ => _insaat(o),
                },
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(GayrimenkulDurumu g) => Kutu(
        kenar: altin,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: altin),
          const SizedBox(height: 8),
          const Text(
            '1) İstediğin ilde arsa, dükkân, depo ve daha büyük binalar satın al. Değer ve kira, ilin ekonomisine ve haberlere göre değişir.\n'
            '2) Kiraya ver ya da aynı ildeki şubende, deponda, fabrikanda kullan: o işletme kira ödemez.\n'
            '3) Alış ve satışta %2 tapu harcı + %2 komisyon ödersin; bakım ve emlak vergisi her ay işlenir.\n'
            '4) Şirket büyüyünce inşaat açılır: arsadan proje başlat, malzemeyi stoğundan ya da piyasadan karşıla, daireleri ön satışa çıkar.',
            style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 12.5, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => setState(() => g.tanitildi = true), child: const Text('Anladım')),
          ),
        ]),
      );

  // --- Portföy ---

  List<Widget> _portfoy(Oyun o) {
    final g = o.gayrimenkul;
    if (g.mulkler.isEmpty) {
      return [
        const Kutu(child: Text('Henüz gayrimenkulün yok. "Satın al" sekmesinden bir arsa ya da dükkân alabilirsin.', style: bilgiStili)),
      ];
    }
    return [
      for (final m in g.mulkler)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => alttanAc(context, (_) => MulkSayfasi(o, m)),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Simge(_ikon(m.tur), renk: altin, boyut: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m.tur.ad} • ${ilBul(m.plaka).ad}', style: baslikStili.copyWith(fontSize: 14)),
                    Text(_alan(m.m2, m.adet), style: bilgiStili.copyWith(fontSize: 11.5)),
                    if (m.kullanan.isNotEmpty) Text('Kendi işletmende kullanılıyor (${m.kullanan.length})', style: const TextStyle(color: yesil, fontSize: 11)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(tl(o.mulkDegeri(m)), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: rakam)),
                  Builder(builder: (_) {
                    final k = o.mulkAylikKira(m);
                    return Text(k > 0 ? '+${tl(k)} / 30 dk' : 'kira yok', style: TextStyle(color: k > 0 ? yesil : soluk, fontSize: 11));
                  }),
                ]),
              ]),
            ),
          ),
        ),
    ];
  }

  // --- Satın al ---

  List<Widget> _satinAl(Oyun o) {
    final acik = [for (final t in MulkTuru.values) if (o.turAcik(t)) t];
    if (acik.isEmpty) return [const Kutu(child: Text('Gayrimenkul türleri şirket büyüdükçe açılır.', style: bilgiStili))];
    if (!acik.contains(tur)) tur = acik.first;
    final b = tur.bilgi;
    final il = ilBul(plaka);
    final kapaliVar = acik.length < MulkTuru.values.length;
    return [
      Kutu(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: DropdownButton<int>(
          value: plaka,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          dropdownColor: zemin2,
          items: [for (final i in iller) DropdownMenuItem(value: i.plaka, child: Text('${i.plaka.toString().padLeft(2, '0')} ${i.ad}'))],
          onChanged: (v) => setState(() => plaka = v ?? plaka),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in acik) SecimCipi(t.ad, secili: t == tur, onTap: () => setState(() => tur = t), renk: altin),
      ]),
      const SizedBox(height: 10),
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b.aciklama, style: bilgiStili),
          const SizedBox(height: 6),
          Satir('${il.ad} m² fiyatı', tl(o.mulkM2Fiyati(tur, plaka))),
          Satir('Yıllık kira getirisi', b.getiri <= 0.01 ? 'çok düşük' : _yuzde(o.kiraGetirisi(tur, plaka) * o.mulkDoluluk(tur, plaka)), alt: 'doluluk ve ilin talebi dahil'),
          Satir('Yıllık bakım + vergi', _yuzde(b.bakim + b.vergi), alt: 'değer üzerinden'),
        ]),
      ),
      const SizedBox(height: 8),
      for (final m2 in b.boyutlar)
        Builder(builder: (context) {
          final fiyat = o.mulkAlisFiyati(tur, plaka, m2), masraf = o.mulkAlisMasrafi(fiyat);
          final kalite = o.ilanKalitesiBu(tur, plaka, m2);
          final yetiyor = o.para >= fiyat + masraf;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_alan(m2, b.konut ? max(1, (m2 / b.birimM2).floor()) : 1), style: baslikStili.copyWith(fontSize: 14)),
                    Text(tl(fiyat), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: altin, fontFeatures: rakam)),
                    Text('+ ${tl(masraf)} harç ve komisyon • konum ${kalite >= 1.0 ? '+' : '-'}${((kalite - 1).abs() * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
                        style: bilgiStili.copyWith(fontSize: 11)),
                  ]),
                ),
                SizedBox(
                  width: 96,
                  child: OyunButonu(
                    renk: yetiyor ? altin : soluk,
                    yukseklik: 40,
                    onTap: () {
                      final h = o.mulkSatinAl(tur, plaka, m2);
                      bildir(context, h ?? 'Satın alındı: ${tur.ad} • ${il.ad}', ikon: h == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: h == null ? yesil : kirmizi);
                    },
                    child: const Text('AL'),
                  ),
                ),
              ]),
            ),
          );
        }),
      if (kapaliVar) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Daha büyük gayrimenkuller şirketin büyüdükçe açılır.', style: bilgiStili)),
    ];
  }

  // --- İnşaat ---

  MulkTuru insaTuru = MulkTuru.apartman;
  int kalite = 1;
  int? arsaId;

  List<Widget> _insaat(Oyun o) {
    final g = o.gayrimenkul;
    return [
      for (final p in g.projeler) _projeKarti(o, p),
      const Bolum('Yeni proje'),
      ..._yeniProje(o),
    ];
  }

  Widget _projeKarti(Oyun o, GmProje p) {
    final bitis = p.ruhsat > 0 ? 'Ruhsat: ${p.ruhsat} dk' : 'Kalan ≈ ${max(0, ((1 - p.ilerleme) * p.sure / max(0.1, o.gmInsaatHizi)).ceil())} dk';
    final onEnCok = o.onSatisEnCok(p);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kutu(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Simge(_ikon(p.tur), renk: turuncu, boyut: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${p.tur.ad} • ${ilBul(p.plaka).ad}', style: baslikStili.copyWith(fontSize: 14)),
                Text('${insaatKaliteAdlari[p.kalite]} • ${_alan(p.brut, p.adet)} • $bitis', style: bilgiStili.copyWith(fontSize: 11.5)),
              ]),
            ),
            Text(_yuzde(p.ilerleme, 0), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: turuncu)),
          ]),
          const SizedBox(height: 8),
          Ilerleme(p.ilerleme, renk: turuncu),
          const SizedBox(height: 6),
          Text(p.durum.isEmpty ? 'Bekliyor' : p.durum, style: TextStyle(color: p.durum.startsWith('Durdu') ? kirmizi : soluk, fontSize: 12)),
          Satir('Harcanan maliyet', tl(p.maliyet), alt: 'arsa, malzeme, işçilik'),
          if (p.malPlan.isNotEmpty && p.ruhsat <= 0)
            Text('Malzeme: ${[for (final e in p.malPlan.entries) '${malAdi(e.key)} ${_sayi(p.malTeslim[e.key] ?? 0)}/${_sayi(e.value)}'].join(' • ')}', style: bilgiStili.copyWith(fontSize: 11)),
          if (p.tur.bilgi.konut) ...[
            const Divider(color: cizgi, height: 18),
            Text(p.onAdet > 0 ? 'Ön satış: ${p.onAdet}/${p.adet} birim • tahsil ${tl(p.onTutar)} (teslimde gelir olur)' : 'Ön satış: inşaat bitmeden daireleri %8 indirimle sat, parayı şimdiden al.',
                style: bilgiStili.copyWith(fontSize: 12)),
            if (onEnCok > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OyunButonu(
                  renk: yesil,
                  yukseklik: 40,
                  onTap: () => alttanAc(context, (_) => _OnSatisSayfasi(o, p)),
                  child: Text('ÖN SATIŞ • birim ${tl(o.onSatisBirimFiyati(p))}'),
                ),
              ),
          ],
        ]),
      ),
    );
  }

  List<Widget> _yeniProje(Oyun o) {
    final g = o.gayrimenkul;
    final arsalar = g.mulkler.where((m) => m.tur == MulkTuru.arsa && m.kullanan.isEmpty).toList();
    if (arsalar.isEmpty) {
      return [
        const Kutu(child: Text('Proje için önce bir arsa gerekir. "Satın al" sekmesinden arsa al; tür büyüklüğüne göre en az 100-8000 m² arsa istenir.', style: bilgiStili)),
      ];
    }
    final arsa = arsalar.firstWhere((m) => m.id == arsaId, orElse: () => arsalar.first);
    arsaId = arsa.id;
    final turler = [for (final t in MulkTuru.values) if (t.bilgi.insa && o.turAcik(t)) t];
    if (turler.isEmpty) return [const Kutu(child: Text('İnşaat türleri şirket büyüdükçe açılır.', style: bilgiStili))];
    if (!turler.contains(insaTuru)) insaTuru = turler.first;
    final b = insaTuru.bilgi;
    final plan = o.insaatPlani(insaTuru, arsa.m2, arsa.plaka, kalite);
    final yetersiz = arsa.m2 < b.minArsa;
    final harc = o.insaatRuhsatHarci(plan);
    return [
      Kutu(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: DropdownButton<int>(
          value: arsa.id,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          dropdownColor: zemin2,
          items: [for (final a in arsalar) DropdownMenuItem(value: a.id, child: Text('Arsa • ${ilBul(a.plaka).ad} • ${_sayi(a.m2)} m²'))],
          onChanged: (v) => setState(() => arsaId = v),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in turler) SecimCipi(t.ad, secili: t == insaTuru, onTap: () => setState(() => insaTuru = t), renk: turuncu),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        for (final (i, ad) in insaatKaliteAdlari.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: SecimCipi(ad, secili: kalite == i, onTap: () => setState(() => kalite = i), renk: turuncu),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Satir('Brüt inşaat', _alan(plan.brut, plan.adet), alt: 'emsal ×${b.emsal.toString().replaceAll('.', ',')}'),
          Satir('Süre', '${plan.ruhsat} dk ruhsat + ${plan.sure} dk', alt: o.gmMuteahhitSayisi > 0 ? 'kendi müteahhit şuben hızlandırır' : 'müteahhit şuben yok: taşeronla daha yavaş ve pahalı'),
          Satir('Arsa değeri', tl(plan.arsaDegeri)),
          Satir('Malzeme (piyasa)', tl(plan.malzemeTutari), alt: [for (final e in plan.malzeme.entries) '${malAdi(e.key)} ${_sayi(e.value)}'].join(' • ')),
          Satir('İşçilik + diğer', tl(plan.iscilik + plan.diger)),
          Satir('Ruhsat harcı', tl(harc)),
          const Divider(color: cizgi, height: 14),
          Satir('Beklenen değer', tl(plan.beklenenDeger)),
          Satir('Tahmini kâr', isaretli(plan.beklenenKar, tl), renk: plan.beklenenKar >= 0 ? yesil : kirmizi, kalin: true),
        ]),
      ),
      const SizedBox(height: 8),
      OyunButonu(
        renk: yetersiz ? soluk : turuncu,
        ikon: Icons.construction_rounded,
        onTap: () {
          final h = o.insaatBaslat(arsa, insaTuru, kalite);
          bildir(context, h ?? 'Proje başladı.', ikon: h == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: h == null ? yesil : kirmizi);
        },
        child: Text(yetersiz ? 'ARSA EN AZ ${b.minArsa.round()} m² OLMALI' : 'PROJEYİ BAŞLAT'),
      ),
    ];
  }
}

class _OnSatisSayfasi extends StatefulWidget {
  final Oyun o;
  final GmProje p;
  const _OnSatisSayfasi(this.o, this.p);

  @override
  State<_OnSatisSayfasi> createState() => _OnSatisSayfasiState();
}

class _OnSatisSayfasiState extends State<_OnSatisSayfasi> {
  double adet = 1;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, p = widget.p;
    final enCok = o.onSatisEnCok(p).toDouble();
    final n = min(adet, enCok).floor();
    return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
      SayfaBasligi('Ön satış', alt: '${p.tur.ad} • ${ilBul(p.plaka).ad}'),
      Text('Birim fiyat ${tl(o.onSatisBirimFiyati(p))} (KDV dahil). Avans şimdi kasana girer, teslime kadar borç sayılır; proje 60 günden fazla gecikirse %4 tazminat ödersin.', style: bilgiStili),
      const SizedBox(height: 10),
      MiktarSecici(deger: min(adet, enCok), enCok: enCok, onChanged: (v) => setState(() => adet = v), etiket: (v) => '${v.floor()} birim'),
      const SizedBox(height: 8),
      Satir('Tahsilat', tl(o.onSatisBirimFiyati(p) * n), kalin: true),
      const SizedBox(height: 8),
      OyunButonu(
        renk: yesil,
        onTap: n < 1
            ? null
            : () {
                final h = o.onSatisYap(p, n);
                bildir(context, h ?? '$n birim ön satışa çıktı.', ikon: h == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: h == null ? yesil : kirmizi);
                if (h == null) Navigator.of(context).pop();
              },
        child: const Text('ÖN SATIŞA ÇIKAR'),
      ),
    ]);
  }
}

/// Bir gayrimenkulün ayrıntısı: kira, kullanım, satış.
class MulkSayfasi extends StatefulWidget {
  final Oyun o;
  final Mulk m;
  const MulkSayfasi(this.o, this.m, {super.key});

  @override
  State<MulkSayfasi> createState() => _MulkSayfasiState();
}

class _MulkSayfasiState extends State<MulkSayfasi> {
  double satAdet = 1;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, m = widget.m;
    return ListenableBuilder(
      listenable: o,
      builder: (context, _) {
        if (!o.gayrimenkul.mulkler.contains(m)) {
          return const Padding(padding: EdgeInsets.all(24), child: Text('Bu gayrimenkul artık portföyünde yok.', style: bilgiStili));
        }
        final b = m.bilgi;
        final deger = o.mulkDegeri(m);
        final kar = deger - m.maliyet;
        final kullanilabilir = o.kullanilabilirIsletmeler(m);
        final n = min(satAdet, m.adet.toDouble()).floor().clamp(1, m.adet);
        return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          SayfaBasligi('${m.tur.ad} • ${ilBul(m.plaka).ad}', alt: _alan(m.m2, m.adet)),
          Kutu(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Satir('Güncel değer', tl(deger), kalin: true),
              Satir('Defter maliyeti', tl(m.maliyet)),
              Satir('Değer farkı', isaretli(kar, tl), renk: kar >= 0 ? yesil : kirmizi, alt: 'enflasyon, il büyümesi ve haberler etkiler'),
              if (b.yapi) Satir('Bakım durumu', _yuzde(m.durum, 0), alt: '30 dakikalık bakım ödenirse yükselir; değeri ve kirayı etkiler'),
              const Divider(color: cizgi, height: 14),
              Satir('Yıllık kira getirisi', _yuzde(o.kiraGetirisi(m.tur, m.plaka) * o.mulkDoluluk(m.tur, m.plaka))),
              Satir('30 dakikalık kira geliri', tl(o.mulkAylikKira(m)), renk: yesil, alt: b.konut ? 'konut kirası KDV\'siz' : (b.yapi ? 'KDV hariç' : null)),
              Satir('30 dakikalık bakım + vergi', '-${tl(o.mulkAylikBakim(m) + o.mulkAylikVergi(m))}', renk: kirmizi),
            ]),
          ),
          const SizedBox(height: 10),
          if (m.adet > 1) ...[
            Text('Kiradaki birim: ${m.kiradaAdet}/${m.adet}', style: baslikStili.copyWith(fontSize: 13.5)),
            Slider(
              value: m.kiradaAdet.toDouble(),
              min: 0,
              max: m.adet.toDouble(),
              divisions: m.adet,
              label: '${m.kiradaAdet}',
              onChanged: (v) => o.mulkKiraAyarla(m, v.round()),
            ),
          ] else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kiraya ver'),
              subtitle: Text(m.kullanan.isNotEmpty ? 'Kendi işletmen kullandığı payda kira gelmez' : 'Kapalıysa boş durur', style: bilgiStili),
              value: m.kiradaAdet > 0,
              onChanged: (v) => o.mulkKiraAyarla(m, v ? 1 : 0),
            ),
          if (b.kullanim != MulkKullanim.yok) ...[
            const Divider(color: cizgi, height: 18),
            Text('Kendi işletmende kullan', style: baslikStili.copyWith(fontSize: 13.5)),
            const Text('Kullanılan işletme kira ödemez; o pay için kira geliri de gelmez.', style: bilgiStili),
            const SizedBox(height: 6),
            for (final a in m.kullanan)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_anahtarAdi(o, a)),
                trailing: TextButton(onPressed: () => o.mulkKullanimiBirak(m, a), child: const Text('Bırak')),
              ),
            for (final e in kullanilabilir)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(e.$2, style: const TextStyle(fontSize: 13)),
                trailing: TextButton(
                    onPressed: () => bildir(context, o.mulkKullan(m, e.$1) ? 'Kira gideri kalktı.' : 'Kullanılamadı.'),
                    child: const Text('Kullan')),
              ),
            if (m.kullanan.isEmpty && kullanilabilir.isEmpty) Text('Bu ilde kullanabileceğin ${b.kullanim == MulkKullanim.sube ? 'şube' : (b.kullanim == MulkKullanim.depo ? 'depo' : 'fabrika')} yok.', style: bilgiStili),
          ],
          const Divider(color: cizgi, height: 18),
          if (m.adet > 1) MiktarSecici(deger: min(satAdet, m.adet.toDouble()), enCok: m.adet.toDouble(), onChanged: (v) => setState(() => satAdet = max(1, v)), etiket: (v) => '${max(1, v.floor())} birim sat'),
          OyunButonu(
            renk: kirmizi,
            ikon: Icons.sell_rounded,
            onTap: () async {
              final net = o.mulkSatisNet(m, n);
              final evet = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Satılsın mı?'),
                  content: Text('${tl(net)} eline geçer (%${((tapuHarci + emlakKomisyonu) * 100).round()} harç ve komisyon düşüldü).'
                      '${m.kullanan.isNotEmpty ? ' Kullanan işletmeler yeniden kira öder.' : ''}'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sat')),
                  ],
                ),
              );
              if (evet == true) {
                final h = o.gayrimenkulSat(m, n);
                if (!context.mounted) return;
                if (h != null) bildir(context, h, ikon: Icons.error_rounded, renk: kirmizi);
                if (h == null && !o.gayrimenkul.mulkler.contains(m)) Navigator.of(context).pop();
              }
            },
            child: Text('SAT  •  ${tl(o.mulkSatisNet(m, n))}'),
          ),
        ]);
      },
    );
  }

  String _anahtarAdi(Oyun o, String a) {
    if (a.startsWith('d')) return '${ilBul(int.tryParse(a.substring(1)) ?? 34).ad} deposu';
    if (a.startsWith('f')) {
      final f = o.fabrikaBul(int.tryParse(a.substring(1)) ?? -1);
      return f?.ad ?? 'Fabrika';
    }
    for (final s in o.subeler) {
      if (o.gmSubeAnahtari(s) == a) return s.ad;
    }
    return 'İşletme';
  }
}
