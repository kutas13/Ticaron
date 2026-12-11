// G07: Rakip şirketler ve pazar payları arayüzü. Rakipler GERÇEK oyunculardır (sunucudaki şirketler);
// veri yoksa ekranlar "çevrimiçi rakip verisi yok" der, hiçbir örnek/sahte şirket gösterilmez.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'market_sync.dart';
import 'parts.dart';
import 'theme.dart';

String _pay(double v) => '%${v.toStringAsFixed(v >= 10 ? 0 : 1).replaceAll('.', ',')}';
String _endeks(double v) => '×${v.toStringAsFixed(2).replaceAll('.', ',')}';
String _etki(double v) => '${v >= 1 ? '+' : '-'}%${((v - 1).abs() * 100).round()}';

const _dilimRenkleri = [ana, altin, mavi, turuncu, yesil, mor];

/// Veri yokken gösterilen bilgi kutusu (durum değişince kendini yeniler).
class PazarVeriYok extends StatelessWidget {
  const PazarVeriYok({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PazarDurumu>(
        valueListenable: PazarEsitleme.durum,
        builder: (_, _, _) => Row(children: [
          const Icon(Icons.cloud_off_rounded, color: soluk, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(PazarEsitleme.aciklama().isEmpty ? 'Çevrimiçi rakip verisi yok.' : PazarEsitleme.aciklama(), style: bilgiStili)),
        ]),
      );
}

/// Pazar payı halkası.
class PayHalkasi extends StatelessWidget {
  final List<(String, double)> dilimler;
  final double boyut;
  const PayHalkasi(this.dilimler, {super.key, this.boyut = 132});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: boyut,
        height: boyut,
        child: CustomPaint(painter: _HalkaPainter([for (final (i, d) in dilimler.indexed) (d.$2, dilimRengi(i, d.$1))])),
      );

  static Color dilimRengi(int i, String ad) => ad == 'Diğer' ? soluk.withValues(alpha: 0.5) : _dilimRenkleri[i % _dilimRenkleri.length];
}

class _HalkaPainter extends CustomPainter {
  final List<(double, Color)> dilimler;
  _HalkaPainter(this.dilimler);

  @override
  void paint(Canvas c, Size s) {
    final r = min(s.width, s.height) / 2;
    final kalinlik = r * 0.34;
    final alan = Rect.fromCircle(center: s.center(Offset.zero), radius: r - kalinlik / 2);
    final kalem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kalinlik;
    c.drawCircle(alan.center, alan.width / 2, kalem..color = cizgi);
    var a = -pi / 2;
    for (final (pay, renk) in dilimler) {
      final aci = 2 * pi * (pay / 100).clamp(0.0, 1.0);
      if (aci <= 0) continue;
      c.drawArc(alan, a + 0.015, max(0.001, aci - 0.03), false, kalem..color = renk);
      a += aci;
    }
  }

  @override
  bool shouldRepaint(_HalkaPainter o) => o.dilimler != dilimler;
}

/// Harita il kartına eklenen rakip katmanı: bu ildeki gerçek oyuncular, sektör bazında.
class RakipIlKarti extends StatelessWidget {
  final Oyun o;
  final Il il;
  const RakipIlKarti(this.o, this.il, {super.key});

  @override
  Widget build(BuildContext context) {
    final guncel = o.pazar.guncel(DateTime.now());
    final hucreler = guncel ? o.pazar.ilHucreleri(il.plaka) : const <PazarHucresi>[];
    return Kutu(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Simge(Icons.groups_rounded, renk: kirmizi, boyut: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${il.ad}: rakip oyuncular', style: baslikStili.copyWith(fontSize: 14)),
              const Text('Gerçek oyuncuların şirketleri; pay satış hacmine göre', style: TextStyle(color: soluk, fontSize: 11)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        if (!guncel)
          const PazarVeriYok()
        else if (hucreler.isEmpty)
          const Text('Bu ilde henüz başka oyuncunun şubesi yok.', style: bilgiStili)
        else
          for (final h in hucreler.take(6)) _hucreSatiri(h),
        const SizedBox(height: 10),
        OyunButonu(
          renk: kirmizi,
          yukseklik: 42,
          ikon: Icons.pie_chart_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PazarSayfasi(o, il: il.plaka))),
          child: const Text('PAZAR PAYLARI'),
        ),
      ]),
    );
  }

  Widget _hucreSatiri(PazarHucresi h) {
    final sk = sektorler[h.sk];
    final benim = o.subeler.where((s) => s.plaka == h.il && sektorNo(s.meslek.sektor) == h.sk).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Text(sk.ikon, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sk.ad, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            Text(
              '${h.oyuncu} oyuncu • ${h.sube} şube • fiyat ${_endeks(h.ortFiyat)}'
              '${h.lider != null && !h.benLider ? ' • lider: ${h.lider}' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: soluk, fontSize: 11),
            ),
            if (benim.isNotEmpty)
              Text('Müşteri payına etkisi ${_etki(benim.first.rakipEtki)}',
                  style: TextStyle(color: benim.first.rakipEtki >= 1 ? yesil : kirmizi, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
        if (ilLideriMi(h))
          const Cip('Lidersin', renk: altin, ikon: Icons.workspace_premium_rounded)
        else if (h.benimPay > 0)
          Cip('Payın ${_pay(h.benimPay)}', renk: ana),
      ]),
    );
  }
}

/// İl ya da Türkiye geneli, sektör bazında pazar payları: grafik, oyuncu listesi, şirket profili.
class PazarSayfasi extends StatefulWidget {
  final Oyun o;
  final int? il, sk;
  const PazarSayfasi(this.o, {super.key, this.il, this.sk});

  @override
  State<PazarSayfasi> createState() => _PazarSayfasiState();
}

class _PazarSayfasiState extends State<PazarSayfasi> {
  late bool turkiye = widget.il == null;
  late int il = widget.il ?? widget.o.sube.plaka;
  late int sk = widget.sk ?? sektorNo(widget.o.sube.meslek.sektor);
  Future<Map<String, dynamic>?>? _veri;

  @override
  void initState() {
    super.initState();
    _getir(tazele: true);
  }

  void _getir({bool tazele = false}) {
    if (!PazarEsitleme.arka.acik) {
      _veri = null;
      return;
    }
    final o = widget.o;
    final f = PazarEsitleme.detay(turkiye ? null : il, sk);
    _veri = tazele ? PazarEsitleme.calis(o, zorla: true).then((_) => f) : f;
  }

  void _degistir(VoidCallback f) => setState(() {
        f();
        _getir();
      });

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final illerim = {for (final s in o.subeler) s.plaka};
    final ilListesi = [...illerim.map(ilBul), ...iller.where((x) => !illerim.contains(x.plaka))];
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
                  Text('Pazar payları', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                  Text('Rakiplerin gerçek oyuncular', style: bilgiStili),
                ]),
              ),
              IconButton(tooltip: 'Yenile', onPressed: () => setState(() => _getir(tazele: true)), icon: const Icon(Icons.refresh_rounded)),
            ]),
            const SizedBox(height: 10),
            _liderlik(o),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Türkiye'), icon: Icon(Icons.public_rounded)),
                ButtonSegment(value: false, label: Text('İl'), icon: Icon(Icons.place_rounded)),
              ],
              selected: {turkiye},
              onSelectionChanged: (v) => _degistir(() => turkiye = v.first),
            ),
            if (!turkiye) ...[
              const SizedBox(height: 8),
              DropdownButton<int>(
                key: const ValueKey('pazar_il'),
                value: il,
                isExpanded: true,
                dropdownColor: kart,
                icon: const Icon(Icons.place_rounded),
                items: [
                  for (final x in ilListesi)
                    DropdownMenuItem(value: x.plaka, child: Text(illerim.contains(x.plaka) ? '${x.ad} (şuben var)' : x.ad)),
                ],
                onChanged: (v) {
                  if (v != null) _degistir(() => il = v);
                },
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: sektorler.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) => ChoiceChip(
                  key: ValueKey('pazar_sektor_$i'),
                  label: Text('${sektorler[i].ikon} ${sektorler[i].ad}', style: const TextStyle(fontSize: 12)),
                  selected: sk == i,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _degistir(() => sk = i),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_veri == null)
              const Kutu(padding: EdgeInsets.all(14), child: PazarVeriYok())
            else
              FutureBuilder<Map<String, dynamic>?>(
                future: _veri,
                builder: (_, a) {
                  if (a.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
                  }
                  final j = a.data;
                  if (j == null) return const Kutu(padding: EdgeInsets.all(14), child: PazarVeriYok());
                  return _icerik(context, j);
                },
              ),
          ]),
        ),
      ),
    );
  }

  Widget _liderlik(Oyun o) {
    final ilL = o.pazarIlLiderlikSayisi, trL = o.pazarTurkiyeLiderlikSayisi;
    final trAdlar = [for (final s in o.pazarSektorlerim) if (o.pazarTurkiyeLideri(s)) sektorler[s].ad];
    return Kutu(
      padding: const EdgeInsets.all(12),
      kenar: ilL + trL > 0 ? altin : null,
      child: Row(children: [
        Icon(Icons.workspace_premium_rounded, color: ilL + trL > 0 ? altin : soluk, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ilL + trL > 0 ? 'Sektör liderliğin' : 'Henüz sektör lideri değilsin', style: baslikStili.copyWith(fontSize: 14)),
            Text(
              ilL + trL > 0
                  ? '$ilL il pazarında lider${trL > 0 ? ' • Türkiye lideri: ${trAdlar.join(', ')}' : ''}. Liderlik marka puanına ve müşteri payına küçük bonus verir.'
                  : 'Bir il ya da Türkiye genelinde en büyük satış payına sahip ol (en az bir rakip oyuncu varken).',
              style: const TextStyle(color: soluk, fontSize: 11.5),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _icerik(BuildContext context, Map<String, dynamic> j) {
    final liste = [for (final x in (j['liste'] as List? ?? const [])) if (x is Map) Map<String, dynamic>.from(x)];
    final oyuncu = (j['oyuncu'] as num?)?.toInt() ?? 0;
    final sube = (j['sube'] as num?)?.toInt() ?? 0;
    final ortFiyat = (j['ort_fiyat'] as num?)?.toDouble() ?? 1;
    final yer = turkiye ? 'Türkiye' : ilBul(il).ad;
    if (liste.isEmpty) {
      return Kutu(
        padding: const EdgeInsets.all(14),
        child: Text('$yer ${sektorler[sk].ad.toLowerCase()} pazarında henüz çevrimiçi oyuncu yok.', style: bilgiStili),
      );
    }
    final ben = liste.where((x) => x['ben'] == true).firstOrNull;
    final dilimler = grafikDilimleri([for (final x in liste) ('${x['ad']}', (x['pay'] as num?)?.toDouble() ?? 0)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Gosterge('Oyuncu', '$oyuncu', Icons.groups_rounded, mavi)),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Şube', '$sube', Icons.storefront_rounded, ana)),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Ort. fiyat', _endeks(ortFiyat), Icons.sell_rounded, turuncu)),
      ]),
      const SizedBox(height: 10),
      Kutu(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          PayHalkasi(dilimler),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$yer • ${sektorler[sk].ad}', style: baslikStili.copyWith(fontSize: 13.5)),
              const SizedBox(height: 6),
              for (final (i, d) in dilimler.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(color: PayHalkasi.dilimRengi(i, d.$1), shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(d.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                    Text(_pay(d.$2), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFeatures: rakam)),
                  ]),
                ),
              if (ben != null) ...[
                const SizedBox(height: 6),
                Cip('Sen ${ben['sira']}. sıradasın', renk: ana, ikon: Icons.person_pin_circle_rounded),
              ],
            ]),
          ),
        ]),
      ),
      const Bolum('Oyuncular', alt: 'Şirkete dokun: herkese açık profil. Nakit, borç ve ciro gizlidir.'),
      for (final x in liste) _oyuncuSatiri(context, x),
    ]);
  }

  Widget _oyuncuSatiri(BuildContext context, Map<String, dynamic> x) {
    final ben = x['ben'] == true;
    final pay = (x['pay'] as num?)?.toDouble() ?? 0;
    final sira = (x['sira'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: x['id'] is String ? () => alttanAc(context, (_) => SirketProfiliOnizleme(x['id'] as String)) : null,
        child: Kutu(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          kenar: ben ? ana : null,
          child: Column(children: [
            Row(children: [
              SizedBox(
                width: 28,
                child: sira == 1
                    ? const Icon(Icons.workspace_premium_rounded, color: altin, size: 20)
                    : Text('$sira', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, color: soluk, fontFeatures: rakam)),
              ),
              const SizedBox(width: 6),
              Amblem(((x['logo'] as num?)?.toInt() ?? 0).clamp(0, 63), boyut: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ben ? '${x['ad']} (sen)' : '${x['ad']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${x['sube']} şube', style: const TextStyle(color: soluk, fontSize: 11.5)),
                ]),
              ),
              Text(_pay(pay), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontFeatures: rakam)),
            ]),
            const SizedBox(height: 6),
            Ilerleme(pay / 100, renk: ben ? ana : altin, kalinlik: 5),
          ]),
        ),
      ),
    );
  }
}

/// Şirket profili önizlemesi: yalnız herkese açık bilgi (sunucu özel finansal veri döndürmez).
class SirketProfiliOnizleme extends StatelessWidget {
  final String id;
  const SirketProfiliOnizleme(this.id, {super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: PazarEsitleme.profil(id),
        builder: (_, a) {
          if (a.connectionState != ConnectionState.done) {
            return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
          }
          final j = a.data;
          if (j == null) {
            return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: const [
              SayfaBasligi('Şirket profili'),
              PazarVeriYok(),
            ]);
          }
          final merkez = (j['merkez'] as num?)?.toInt() ?? 0;
          final sektorL = [for (final x in (j['sektorler'] as List? ?? const [])) if (x is Map) x];
          return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(0, 0, 0, 24), children: [
            SayfaBasligi('${j['ad']}',
                alt: merkez >= 1 && merkez <= 81 ? 'Merkez: ${ilBul(merkez).ad}' : null,
                sol: Amblem(((j['logo'] as num?)?.toInt() ?? 0).clamp(0, 63), boyut: 44)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Gosterge('Türkiye sırası', '${j['sira']}.', Icons.emoji_events_rounded, altin)),
                  const SizedBox(width: 8),
                  Expanded(child: Gosterge('Şube', '${j['sube']}', Icons.storefront_rounded, ana)),
                  const SizedBox(width: 8),
                  Expanded(child: Gosterge('İl', '${j['il']}', Icons.place_rounded, mavi)),
                ]),
                const SizedBox(height: 8),
                Satir('İl pazar liderliği', '${j['il_lider']}'),
                const Divider(color: cizgi, height: 16),
                Text('Sektörler', style: baslikStili.copyWith(fontSize: 13.5)),
                const SizedBox(height: 4),
                if (sektorL.isEmpty) const Text('Pazar özeti henüz yok.', style: bilgiStili),
                for (final x in sektorL)
                  if (x['sk'] is num && (x['sk'] as num).toInt() >= 0 && (x['sk'] as num).toInt() < sektorler.length)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Text(sektorler[(x['sk'] as num).toInt()].ikon, style: const TextStyle(fontSize: 15)),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${sektorler[(x['sk'] as num).toInt()].ad} • ${x['sube']} şube', style: const TextStyle(fontSize: 13))),
                        if (x['sira'] == 1)
                          const Cip('Türkiye lideri', renk: altin, ikon: Icons.workspace_premium_rounded)
                        else
                          Cip('Türkiye payı ${_pay((x['pay'] as num?)?.toDouble() ?? 0)}', renk: ana),
                      ]),
                    ),
                const SizedBox(height: 8),
                const Text('Şirket değeri, nakit, kasa, borç ve ciro gizlidir.', style: TextStyle(color: soluk, fontSize: 11)),
              ]),
            ),
          ]);
        },
      );
}
