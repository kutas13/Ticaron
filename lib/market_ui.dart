// Ürün piyasası ekranı: fiyat, arz-talep, geçmiş grafiği ve şehir farkları.
import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'game.dart';
import 'logistics_ui.dart';
import 'parts.dart';
import 'theme.dart';

String _degisim(double v) => '${v >= 0 ? '+' : '-'}${yuzde(v.abs())}';

Color _renk(double v) => v.abs() < 0.005 ? soluk : (v > 0 ? yesil : kirmizi);

Color _hassasiyetRengi(double h) => h < 0.8 ? yesil : (h < 1.1 ? mavi : (h < 1.35 ? altin : turuncu));

/// Dükkanın mesleğindeki bütün ürünlerin piyasası.
class UrunPiyasaSayfasi extends StatefulWidget {
  final Oyun o;
  final Sube s;
  const UrunPiyasaSayfasi(this.o, this.s, {super.key});

  @override
  State<UrunPiyasaSayfasi> createState() => _UrunPiyasaSayfasiState();
}

class _UrunPiyasaSayfasiState extends State<UrunPiyasaSayfasi> {
  int? _acik;
  int _aralik = 30;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final s = widget.s, m = s.meslek;
    final liste = urunleri(m);
    return Column(children: [
      SayfaBasligi('Ürün piyasası', alt: '${m.ad} • ${s.il.ad}', sol: EmojiSimge(m.ikon, renk: m.sektor.renk)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          for (var i = 0; i < liste.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _kart(context, i)),
          Text(
            'Fiyatlar arz, talep, mevsim, olaylar ve nakliye maliyetine göre her dakika değişir. Grafikler enflasyon hariç, yalnızca arz-talep hareketini gösterir. '
            'Kendi satış fiyatını Fiyatlar kartından ayarlarsın.',
            style: bilgiStili.copyWith(fontSize: 11.5),
          ),
        ]),
      ),
    ]);
  }

  Widget _kart(BuildContext context, int i) {
    final o = widget.o, s = widget.s, m = s.meslek;
    final u = urunleri(m)[i];
    final p = o.urunPazari(m, i);
    final acik = _acik == i;
    final d7 = p.degisim(7);
    final h = fiyatHassasiyeti(m, i);
    return Kutu(
      kenar: acik ? mavi : null,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => setState(() => _acik = acik ? null : i),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Text(u.ikon, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    Cip(hassasiyetAdi(h), renk: _hassasiyetRengi(h)),
                    if (s.raftakiler.contains(i)) const Cip('Rafta', renk: mor),
                  ]),
                ]),
              ),
              if (p.gecmis.length > 2) ...[MiniGrafik(p.son(30), genislik: 56), const SizedBox(width: 10)],
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tl(o.urunPiyasaFiyati(s, i)), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 15, fontFeatures: rakam)),
                Text(_degisim(d7), style: TextStyle(color: _renk(d7), fontWeight: FontWeight.w700, fontSize: 12, fontFeatures: rakam)),
              ]),
            ]),
          ),
        ),
        if (acik) _detay(context, i),
      ]),
    );
  }

  Widget _detay(BuildContext context, int i) {
    final o = widget.o, s = widget.s, m = s.meslek;
    final u = urunleri(m)[i];
    final p = o.urunPazari(m, i);
    final piyasa = o.urunPiyasaFiyati(s, i);
    final benim = o.urunFiyati(s, i);
    final fark = piyasa <= 0 ? 0.0 : benim / piyasa - 1;
    final kar = o.urunBirimKari(s, i);
    final taban = u.fiyat * o.endeks * ilFiyatFarki(s.il, m);
    final seri = [for (final x in p.son(_aralik)) x * taban];
    final rafta = s.raftakiler.contains(i);
    final h = fiyatHassasiyeti(m, i);
    final e = p.egilim;
    final (oneri, oneriRenk) = e > 0.03
        ? ('Fiyat yükselmeye aday. Rafta ve depoda yerin varsa önceden stoklamak kâr getirebilir.', yesil)
        : e < -0.03
            ? ('Fiyat düşüşte. Alımı biraz erteleyip ucuzlamasını beklemek mantıklı.', turuncu)
            : ('Fiyat dengede. Normal tempoda alım yapabilirsin.', mavi);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(height: 8),
        const SizedBox(height: 8),
        Row(children: [
          for (final g in const [7, 30, 90])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text('$g dk'), selected: _aralik == g, onSelected: (_) => setState(() => _aralik = g)),
            ),
        ]),
        const SizedBox(height: 6),
        if (seri.length >= 3)
          DegerGrafigi(seri)
        else
          Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Grafik için birkaç dakikalık veri birikmesi gerekiyor.', style: bilgiStili)),
        Text('${p.gecmis.length} dakikalık veri • 7 dk ${_degisim(p.degisim(7))} • 30 dk ${_degisim(p.degisim(30))} • 90 dk ${_degisim(p.degisim(90))}',
            style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 8),
        Satir('Piyasa satış fiyatı', tl(piyasa), alt: 'KDV dahil, ${s.il.ad}'),
        Satir('Senin satış fiyatın', tl(benim), renk: altin, alt: '${_degisim(fark)} piyasaya göre'),
        Satir('Piyasa alış fiyatı', tl(o.urunAlisFiyati(m, i, s.plaka)), alt: 'KDV hariç, ${s.il.ad} tedarikçisi'),
        Satir('Ortalama stok maliyeti', tl(o.urunStokMaliyeti(s, i)), alt: 'KDV hariç, senin stoğunun karşılığı'),
        Satir('Ürün başına kâr', tl(kar), renk: kar >= 0 ? yesil : kirmizi, kalin: true),
        Satir('Dünkü satış', rafta ? '${o.urunGunlukSatis(s, i).round()} adet' : 'Rafta değil', alt: rafta ? 'Raftaki ürünler arasında paylaşılır' : 'Rafa koyunca satılır'),
        Satir('Talep', '%${(p.talep * 100).round()}', alt: 'Mevsim ve olaylardan gelir'),
        Satir('Arz', '%${(p.arz * 100).round()}', alt: 'Olaylar ve nakliyeden etkilenir'),
        Satir('Fiyat hassasiyeti', hassasiyetAdi(h), renk: _hassasiyetRengi(h), alt: h < 1 ? 'Pahalansa da müşteri vazgeçmez' : 'Pahalanınca müşteri çabuk kaybolur'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: oneriRenk.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: oneriRenk.withValues(alpha: 0.30)),
          ),
          child: Row(children: [
            Icon(e > 0.03 ? Icons.trending_up_rounded : (e < -0.03 ? Icons.trending_down_rounded : Icons.trending_flat_rounded), color: oneriRenk),
            const SizedBox(width: 10),
            Expanded(child: Text(oneri, style: const TextStyle(fontSize: 12.5, height: 1.35))),
          ]),
        ),
        const SizedBox(height: 14),
        Text('Şehirlere göre satış fiyatı', style: baslikStili.copyWith(fontSize: 13.5)),
        const SizedBox(height: 4),
        ..._sehirler(m, u, p.fiyat, s),
        const SizedBox(height: 12),
        OyunButonu(
          renk: mavi,
          ikon: Icons.shopping_cart_checkout_rounded,
          onTap: () => alttanAc(context, (_) => SiparisFormu(widget.o, meslek: m, hedef: Hedef.sube(s))),
          child: const Text('STOKLA'),
        ),
      ]),
    );
  }

  List<Widget> _sehirler(Meslek m, RafUrunu u, double pazar, Sube s) {
    final taban = u.fiyat * widget.o.endeks * pazar;
    Widget satir(String ad, double katsayi, {String? alt}) =>
        Satir(ad, tl(taban * katsayi), alt: alt ?? '${_degisim(katsayi - 1)} ülke ortalamasına göre');
    final uretim = uretimBolgeleri[m.ad];
    return [
      satir('İstanbul, Ankara, İzmir', ortalamaFiyatSeviyesi(2)),
      satir('Orta ölçekli iller', ortalamaFiyatSeviyesi(1)),
      satir('Küçük iller', ortalamaFiyatSeviyesi(0)),
      if (uretim != null)
        satir('Üretim bölgeleri', ortalamaFiyatSeviyesi(1) * uretimBolgesiFarki,
            alt: '${uretim.take(4).map((p) => ilBul(p).ad).join(', ')}: ürün üretildiği yerde ucuz'),
      Satir('Senin ilin: ${s.il.ad}', tl(taban * ilFiyatFarki(s.il, m)), renk: altin, kalin: true),
    ];
  }
}
