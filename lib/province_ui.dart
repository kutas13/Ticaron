// G06: Harita sekmesinin ekonomi arayüzü: katmanlı harita, il ekonomi kartı, sektör fırsat listesi.
import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'map.dart';
import 'parts.dart';
import 'realestate_ui.dart';
import 'theme.dart';
import 'bayrak.dart';
import 'ulke.dart';
import 'world_map.dart';

/// Haritada açılıp kapanabilen katman. Yeni katman (ör. G07 rakipler) [haritaKatmanlari]na eklenir:
/// [isaret] verilirse o illerde küçük işaret çizilir ve katman düğmesi otomatik çıkar.
class HaritaKatmani {
  final String id, ad;
  final IconData ikon;
  final Color renk;
  final bool acik;
  final HaritaIsareti? Function(Oyun o)? isaret;
  const HaritaKatmani(this.id, this.ad, this.ikon, this.renk, {this.acik = true, this.isaret});
}

/// Lojistik merkezi: lojistik avantajı çok yüksek, liman ya da havalimanı olan iller.
Set<int> lojistikMerkezleri() => {
      for (final il in iller)
        if (il.veri.lojistik >= 75 && (il.veri.liman || il.veri.havalimani)) il.plaka,
    };

/// Sıra: şube, fabrika, depo, lojistik, rakipler (G07: gerçek oyuncular, sahte rakip yok), fırsat.
final haritaKatmanlari = <HaritaKatmani>[
  const HaritaKatmani('sube', 'Şube', Icons.storefront_rounded, yesil),
  const HaritaKatmani('fabrika', 'Fabrika', Icons.factory_rounded, turuncu),
  HaritaKatmani('depo', 'Depo', Icons.warehouse_rounded, mavi, isaret: (o) => HaritaIsareti({for (final d in o.depolar) d.plaka}, mavi)),
  HaritaKatmani('lojistik', 'Lojistik', Icons.local_shipping_rounded, const Color(0xFF22D3EE),
      isaret: (o) => HaritaIsareti(lojistikMerkezleri(), const Color(0xFF22D3EE), sekil: 1)),
  HaritaKatmani('rakip', 'Rakipler', Icons.groups_rounded, kirmizi, acik: false, isaret: rakipIsareti),
  const HaritaKatmani('firsat', 'Fırsat', Icons.trending_up_rounded, altin, acik: false),
];

/// G07: oyuncunun sektörlerinde başka gerçek oyuncuların şubesi olan iller (önbellekten; veri yoksa işaret yok).
HaritaIsareti? rakipIsareti(Oyun o) {
  if (!o.pazar.guncel(DateTime.now())) return null;
  final l = o.pazar.rakipliIller(o.pazarSektorlerim);
  return l.isEmpty ? null : HaritaIsareti(l, kirmizi, sekil: 2);
}

String _nufus(int bin) => bin >= 1000 ? '${(bin / 1000).toStringAsFixed(1).replaceAll('.', ',')} milyon' : '$bin bin';
String _yuzde(double v) => '%${(v * 100).round()}';
String _puan(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

Color _skorRengi(double skor) => skor >= 62 ? yesil : (skor <= 44 ? kirmizi : altin);

/// Katman düğmeleri, fırsat için sektör seçimi ve harita.
class HaritaKatmanliGorunum extends StatefulWidget {
  final Oyun o;
  final int secili;
  final ValueChanged<Il> onSec;
  const HaritaKatmanliGorunum(this.o, {super.key, required this.secili, required this.onSec});

  @override
  State<HaritaKatmanliGorunum> createState() => _HaritaKatmanliGorunumState();
}

class _HaritaKatmanliGorunumState extends State<HaritaKatmanliGorunum> {
  late final Set<String> acik = {for (final k in haritaKatmanlari) if (k.acik) k.id};
  late int sektor = sektorNo(widget.o.sube.meslek.sektor);
  Map<int, double>? _firsat;
  String _anahtar = '';
  bool _dunya = false;

  Widget get _secici => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, icon: Bayrak(widget.o.ulke, en: 22), label: Text(pazarUlkesi(widget.o.ulke).ad)),
            const ButtonSegment(value: true, icon: Icon(Icons.public_rounded, size: 18), label: Text('Dünya')),
          ],
          selected: {_dunya},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _dunya = v.first),
        ),
      );

  Map<int, double> _firsatHaritasi() {
    final o = widget.o;
    final a = '$sektor-${o.ilEkonomiYili}-${o.ilEkonomiEndeksi.length}-${o.ilBuyumeSokulari.length}';
    if (a != _anahtar || _firsat == null) {
      _anahtar = a;
      _firsat = {for (final il in iller) il.plaka: o.ilFirsatSkoru(il, sektorler[sektor])};
    }
    return _firsat!;
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final firsatAcik = acik.contains('firsat');
    final ekler = <HaritaIsareti>[
      for (final k in haritaKatmanlari)
        if (acik.contains(k.id) && k.isaret != null) ?k.isaret!(o),
    ];
    if (_dunya) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_secici, const DunyaHaritasi()]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _secici,
      if (!o.sadeMod) Wrap(spacing: 6, runSpacing: 6, children: [
        for (final k in haritaKatmanlari)
          FilterChip(
            key: ValueKey('katman_${k.id}'),
            avatar: Icon(k.ikon, size: 16, color: acik.contains(k.id) ? k.renk : soluk),
            label: Text(k.ad, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            selected: acik.contains(k.id),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (v) => setState(() => v ? acik.add(k.id) : acik.remove(k.id)),
          ),
      ]),
      if (firsatAcik) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: sektorler.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ChoiceChip(
              key: ValueKey('sektor_$i'),
              label: Text('${sektorler[i].ikon} ${sektorler[i].ad}', style: const TextStyle(fontSize: 12)),
              selected: sektor == i,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => sektor = i),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          const Text('Zayıf', style: TextStyle(color: soluk, fontSize: 11)),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(colors: [for (final x in [20.0, 40.0, 55.0, 70.0, 90.0]) HaritaPainter.firsatRengi(x)]),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Text('Kârlı', style: TextStyle(color: soluk, fontSize: 11)),
        ]),
      ],
      const SizedBox(height: 10),
      TurkiyeHaritasi(
        secili: widget.secili,
        acikIller: o.sadeMod ? o.acikIller.toSet() : const {},
        subeli: acik.contains('sube') ? o.subeler.map((s) => s.plaka).toSet() : const {},
        fabrikali: acik.contains('fabrika') ? o.fabrikalar.map((f) => f.plaka).toSet() : const {},
        ekler: ekler,
        firsat: firsatAcik ? _firsatHaritasi() : null,
        onSec: widget.onSec,
      ),
      const SizedBox(height: 6),
      if (o.sadeMod && !firsatAcik)
        const Wrap(spacing: 12, runSpacing: 4, children: [
          _Renk(yesil, 'Şuben var'),
          _Renk(acikIlRengi, 'Açık il'),
          _Renk(Color(0xFF32407A), 'Kilitli'),
        ]),
      if (!o.sadeMod)
        Wrap(spacing: 10, runSpacing: 2, children: [
          for (final k in haritaKatmanlari)
            if (acik.contains(k.id) && k.id != 'firsat') Text('${k.ad}: ${_simge(k)}', style: const TextStyle(color: soluk, fontSize: 10.5)),
        ]),
    ]);
  }

  String _simge(HaritaKatmani k) => switch (k.id) {
        'sube' => 'iğne',
        'fabrika' => 'fabrika',
        'depo' => 'kare',
        'lojistik' => 'baklava (limanlı/havalimanlı lojistik merkezi)',
        'rakip' => 'kırmızı daire (sektörlerinde başka oyuncu var)',
        _ => 'işaret',
      };
}

class _Renk extends StatelessWidget {
  final Color renk;
  final String ad;
  const _Renk(this.renk, this.ad);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(ad, style: const TextStyle(color: soluk, fontSize: 11)),
      ]);
}

/// Seçili ilin ekonomi profili ve sektör fırsatları.
class IlEkonomiKarti extends StatelessWidget {
  final Oyun o;
  final Il il;
  const IlEkonomiKarti(this.o, this.il, {super.key});

  Widget _cubuk(String ad, double oran, Color renk, String deger) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 108, child: Text(ad, style: const TextStyle(color: soluk, fontSize: 12.5))),
          Expanded(child: Ilerleme(oran, renk: renk, kalinlik: 7)),
          SizedBox(width: 56, child: Text(deger, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final v = il.veri;
    final idx = o.ilEndeksi(il.plaka);
    final f = il.firsatlar(buyumeEndeksi: idx);
    final iyi = f.take(3).toList(), kotu = f.reversed.take(3).toList();
    final buyume = o.ilBuyumeOrani(il.plaka);
    return Kutu(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Simge(Icons.insights_rounded, renk: mavi, boyut: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${il.ad} ekonomisi', style: baslikStili.copyWith(fontSize: 14)),
              Text('${_nufus(v.nufusBin)} nüfus • büyüme %${_puan(buyume)} / yıl', style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final u in il.uzmanlik) Cip(u, renk: altin),
          if (v.liman) const Cip('Liman', renk: mavi, ikon: Icons.directions_boat_rounded),
          if (v.havalimani) const Cip('Havalimanı', renk: mavi, ikon: Icons.flight_rounded),
          if (v.otoyol) const Cip('Otoyol', renk: mavi, ikon: Icons.add_road_rounded),
          if (v.demiryolu) const Cip('Demiryolu', renk: mavi, ikon: Icons.train_rounded),
        ]),
        const SizedBox(height: 8),
        _cubuk('Alım gücü', v.alimGucu / 100, yesil, '${v.alimGucu}'),
        _cubuk('Müşteri', il.talep / 1.6, yesil, '×${_puan(il.talep)}'),
        _cubuk('Turizm', il.turizmOrani, mavi, '${v.turizm}'),
        _cubuk('Sanayi', il.sanayiOrani, turuncu, '${v.sanayi}'),
        _cubuk('Tarım', il.tarimOrani, const Color(0xFF65A30D), '${v.tarim}'),
        _cubuk('Lojistik', il.lojistikOrani, const Color(0xFF22D3EE), '${v.lojistik}'),
        _cubuk('Rekabet', v.rekabet / 100, kirmizi, '${v.rekabet}'),
        const Divider(color: cizgi, height: 18),
        Satir('Ortalama kira', tl(temelKira * il.kira * o.endeks), alt: 'Şube başına, 30 dakikada bir'),
        Satir('Maaş seviyesi', _yuzde(v.maas), alt: 'Personel ve işçi maaşlarını çarpar'),
        Satir('Piyasa fiyat seviyesi', _yuzde(v.fiyatSeviyesi), alt: 'Ürün satış fiyatlarını çarpar'),
        Satir('Arsa m²', tl(o.ilMulkFiyati(il.plaka, arsa: true)), alt: 'Fabrika arsası ve müteahhit arsaları'),
        Satir('Konut m²', tl(o.ilMulkFiyati(il.plaka)), alt: 'Daire satış fiyatı'),
        Satir('Ekonomi endeksi', '×${idx.toStringAsFixed(3).replaceAll('.', ',')}', alt: 'Yıllık büyüme birikimi: talep ve kira buna göre kayar'),
        IlGayrimenkulSatiri(o, il),
        const Divider(color: cizgi, height: 18),
        Text('Sektör fırsatları', style: baslikStili.copyWith(fontSize: 13.5)),
        const SizedBox(height: 4),
        for (final (s, skor) in iyi) _firsatSatiri(s, skor),
        const SizedBox(height: 2),
        for (final (s, skor) in kotu) _firsatSatiri(s, skor),
        const SizedBox(height: 8),
        OyunButonu(
          renk: mavi,
          yukseklik: 42,
          ikon: Icons.leaderboard_rounded,
          onTap: () => alttanAc(context, (_) => SektorFirsatlari(o, il)),
          child: const Text('TÜM SEKTÖRLER'),
        ),
      ]),
    );
  }

  Widget _firsatSatiri(Sektor s, double skor) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(s.ikon, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Expanded(child: Text(s.ad, style: const TextStyle(fontSize: 13))),
          Cip('${firsatEtiketi(skor)} ${skor.round()}', renk: _skorRengi(skor)),
        ]),
      );
}

/// Seçili ilde tüm sektörlerin fırsat skoru (en kârlıdan en zayıfa), sahip olunan sektörler işaretli.
class SektorFirsatlari extends StatelessWidget {
  final Oyun o;
  final Il il;
  const SektorFirsatlari(this.o, this.il, {super.key});

  @override
  Widget build(BuildContext context) {
    final f = il.firsatlar(buyumeEndeksi: o.ilEndeksi(il.plaka));
    final benim = {for (final s in o.subeler) s.meslek.sektor.ad};
    return ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 28), shrinkWrap: true, children: [
      Text('${il.ad}: sektör fırsatları', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Skor müşteri potansiyeli, sektörel talep, rekabet ve kira yüküne göredir. 50 ülke ortalamasıdır.', style: bilgiStili),
      const SizedBox(height: 12),
      for (final (s, skor) in f)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Text(s.ikon, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.ad}${benim.contains(s.ad) ? '  (sende var)' : ''}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                const SizedBox(height: 4),
                Ilerleme(skor / 100, renk: _skorRengi(skor), kalinlik: 7),
              ]),
            ),
            const SizedBox(width: 10),
            SizedBox(width: 74, child: Text('${firsatEtiketi(skor)} ${skor.round()}', textAlign: TextAlign.right, style: TextStyle(color: _skorRengi(skor), fontWeight: FontWeight.w800, fontSize: 13))),
          ]),
        ),
    ]);
  }
}
