// G14: Muhasebe ekranları (Finans sekmesinde tek özet kart; ayrıntılar kademeli açılır).
import 'dart:math';

import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';

String donemAdi(int ay) {
  final t = Tarih.gunden((ay - 1) * 30);
  return '${ayAdlari[t.ay - 1]} ${t.yil}';
}

AyHesabi _hesap(DonemRaporu r) {
  final g = r.gt;
  return AyHesabi(r.ay,
      gelir: g[0], smm: g[1], kira: g[2], maas: g[3], fatura: g[4], reklam: g[5], faiz: g[6], vergi: g[7], amortisman: g[8], finans: g[9]);
}

Color _renk(double v) => v >= 0 ? yesil : kirmizi;

/// Finans sekmesinin başındaki tek özet kart: bu ayın cirosu, net kârı ve kasa değişimi.
class MuhasebeOzetKarti extends StatelessWidget {
  final Oyun o;
  const MuhasebeOzetKarti(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = o.buAyToplam;
    final kasa = o.para - o.muhasebe.kasaBasi;
    final yeni = !o.muhasebe.tanitildi;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MuhasebeSayfasi(o))),
      child: Kutu(
        kenar: yeni ? yesil : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.receipt_long_rounded, 'Muhasebe',
              renk: yesil,
              alt: 'Bu ay • ${o.vergiTuruAdi}',
              sag: Row(mainAxisSize: MainAxisSize.min, children: [if (yeni) const Cip('Yeni', renk: yesil), const Icon(Icons.chevron_right_rounded, color: soluk)])),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _Ozet('Ciro', tl(h.gelir), Colors.white)),
            Expanded(child: _Ozet('Net kâr', isaretli(h.net, tl), _renk(h.net))),
            Expanded(child: _Ozet('Kasa değişimi', isaretli(kasa, tl), _renk(kasa))),
          ]),
        ]),
      ),
    );
  }
}

class _Ozet extends StatelessWidget {
  final String ad, deger;
  final Color renk;
  const _Ozet(this.ad, this.deger, this.renk);

  @override
  Widget build(BuildContext context) => Column(children: [
        FittedBox(child: Text(deger, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: renk, fontFeatures: rakam))),
        Text(ad, style: const TextStyle(color: soluk, fontSize: 10.5)),
      ]);
}

class MuhasebeSayfasi extends StatefulWidget {
  final Oyun o;
  const MuhasebeSayfasi(this.o, {super.key});

  @override
  State<MuhasebeSayfasi> createState() => _MuhasebeSayfasiState();
}

class _MuhasebeSayfasiState extends State<MuhasebeSayfasi> {
  String sekme = 'Özet';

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
              final sekmeler = [
                'Özet',
                'Gelir tablosu',
                'Şubeler',
                if (o.muhasebeDetayAcik) ...['Nakit akışı', 'Ürün ve il'],
                if (o.gelismisMuhasebeAcik) ...['Bilanço', 'Vergi', 'Raporlar'],
              ];
              if (!sekmeler.contains(sekme)) sekme = 'Özet';
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Muhasebe', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Bütün rakamlar tek merkezi defterden', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!o.muhasebe.tanitildi) ...[
                  const SizedBox(height: 8),
                  Kutu(
                    kenar: yesil,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Kasana giren ve çıkan her lira burada bir kaleme yazılır. Gelir tablosu kârını, nakit akışı paranın '
                          'nereye gittiğini, şubeler hangi dükkânın kazandırdığını gösterir. Şirket büyüdükçe bilanço, vergi ve '
                          'yıllık raporlar da açılır.', style: TextStyle(fontSize: 12.5, height: 1.4)),
                      const SizedBox(height: 10),
                      OyunButonu(renk: yesil, yukseklik: 42, onTap: o.muhasebeTanit, child: const Text('ANLADIM')),
                    ]),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in sekmeler) SecimCipi(s, secili: s == sekme, renk: yesil, onTap: () => setState(() => sekme = s)),
                ]),
                const SizedBox(height: 12),
                ...switch (sekme) {
                  'Gelir tablosu' => _gelirTablosu(o),
                  'Şubeler' => _subeler(o),
                  'Nakit akışı' => _nakitAkisi(o),
                  'Ürün ve il' => _urunIl(o),
                  'Bilanço' => _bilanco(o),
                  'Vergi' => _vergi(o),
                  'Raporlar' => _raporlar(o),
                  _ => _ozet(o),
                },
                if (!o.gelismisMuhasebeAcik) ...[
                  const SizedBox(height: 12),
                  Text(
                      o.muhasebeDetayAcik
                          ? 'Bilanço, vergi ve yıllık raporlar ${tl(gelismisMuhasebeDegeri)} şirket değerinde açılır.'
                          : 'Nakit akışı ve ürün/il kırılımı ikinci şubede ya da ${tl(muhasebeDetayDegeri)} değerde açılır.',
                      style: bilgiStili.copyWith(fontSize: 11.5)),
                ],
              ]);
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _ozet(Oyun o) {
    final m = o.muhasebe, h = o.buAyToplam;
    final bugun = max(0.0, h.gelir - m.gunOnceki);
    final son30 = m.gunlukCiro.fold(0.0, (t, v) => t + v);
    final yil = o.tarih.yil;
    final yilR = m.yillar.isNotEmpty && m.yillar.last.yil == yil ? m.yillar.last : null;
    final gecen = m.aylar.isNotEmpty ? m.aylar.last : null;
    return [
      Kutu(
        child: Column(children: [
          Baslik(Icons.point_of_sale_rounded, 'Ciro', renk: yesil, alt: 'KDV hariç'),
          const SizedBox(height: 8),
          Satir('Bugün', tl(bugun)),
          Satir('Dün', tl(m.gunlukCiro.isNotEmpty ? m.gunlukCiro.last : 0)),
          Satir('Son ${m.gunlukCiro.length} dk', tl(son30)),
          Satir('Bu ay', tl(h.gelir), kalin: true),
          if (gecen != null) Satir('Geçen ay', tl(gecen.ciro)),
          Satir('$yil yılı', tl((yilR?.ciro ?? 0) + h.gelir), alt: 'kapanan aylar + bu ay'),
          if (m.gunlukCiro.length >= 2) ...[const SizedBox(height: 8), DegerGrafigi(m.gunlukCiro)],
        ]),
      ),
      const SizedBox(height: 12),
      Kutu(
        child: Column(children: [
          Baslik(Icons.trending_up_rounded, 'Kâr', renk: mor, alt: 'Bu ay'),
          const SizedBox(height: 8),
          Satir('Brüt kâr', tl(h.brutKar), renk: _renk(h.brutKar)),
          Satir('Net kâr', isaretli(h.net, tl), renk: _renk(h.net), kalin: true),
          if (gecen != null) Satir('Geçen ay net', isaretli(gecen.net, tl), renk: _renk(gecen.net)),
          Satir('Kasa değişimi', isaretli(o.para - m.kasaBasi, tl), alt: 'kâr ile nakit farkı: stok, yatırım, kredi'),
        ]),
      ),
      if (m.aylar.isNotEmpty) ...[
        const SizedBox(height: 12),
        Kutu(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Baslik(Icons.bar_chart_rounded, '30 dakikalık gelir ve gider', renk: altin, alt: 'Son 6 dönem'),
            const SizedBox(height: 8),
            GelirGiderGrafigi([for (final r in m.aylar) _hesap(r), h]),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.show_chart_rounded, 'Şirket değeri', renk: ana, alt: 'Son ${o.degerGecmisi.length} dk', sag: Text(tl(o.deger), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam))),
          const SizedBox(height: 8),
          DegerGrafigi(o.degerGecmisi),
        ]),
      ),
    ];
  }

  List<Widget> _gelirTablosu(Oyun o) {
    final h = o.buAyToplam;
    final g = o.muhasebe.aylar.isNotEmpty ? o.muhasebe.aylar.last : null;
    final b = h.kalemler;
    Widget satir(String ad, double bu, double? gecen, {bool gider = false, bool kalin = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(ad, style: TextStyle(fontSize: 12.5, fontWeight: kalin ? FontWeight.w800 : FontWeight.w500))),
            SizedBox(
                width: 96,
                child: Text(gider ? '-${tl(bu)}' : isaretli(bu, tl),
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12.5, fontWeight: kalin ? FontWeight.w800 : FontWeight.w600, color: gider ? kirmizi : _renk(bu), fontFeatures: rakam))),
            if (g != null)
              SizedBox(
                  width: 88,
                  child: Text(gecen == null ? '' : (gider ? '-${tl(gecen)}' : isaretli(gecen, tl)),
                      textAlign: TextAlign.end, style: const TextStyle(fontSize: 11.5, color: soluk, fontFeatures: rakam))),
          ]),
        );
    final gg = g?.gt;
    return [
      Kutu(
        child: Column(children: [
          Row(children: [
            const Expanded(child: Text('KDV hariç', style: TextStyle(color: soluk, fontSize: 11))),
            const SizedBox(width: 96, child: Text('Bu ay', textAlign: TextAlign.end, style: TextStyle(color: soluk, fontSize: 11))),
            if (g != null) const SizedBox(width: 88, child: Text('Geçen ay', textAlign: TextAlign.end, style: TextStyle(color: soluk, fontSize: 11))),
          ]),
          const Divider(height: 14),
          satir('Net satış', b[0], gg?[0]),
          satir('Satılan malın maliyeti', b[1], gg?[1], gider: true),
          satir('Brüt kâr', h.brutKar, g?.brutKar, kalin: true),
          const Divider(height: 14),
          for (final i in [2, 3, 4, 5, 8]) satir(gelirTablosuAdlari[i], b[i], gg?[i], gider: true),
          satir('Faiz (net)', -b[6], gg == null ? null : -gg[6]),
          satir('Finansal gelir', b[9], gg?[9]),
          satir('Vergi ve cezalar', b[7], gg?[7], gider: true),
          const Divider(height: 14),
          satir('Net kâr', h.net, g?.net, kalin: true),
        ]),
      ),
      const SizedBox(height: 10),
      Kutu(
        child: Column(children: [
          Satir('Ay sonu kâr vergisi (tahmini)', tl(o.karVergisiTahmini), renk: turuncu, alt: o.vergiTuruAdi),
          Satir('Ay sonu KDV (tahmini)', tl(o.kdvTahmini), renk: turuncu),
          if (o.zararDevri > 0) Satir('Devreden geçmiş zarar', tl(o.zararDevri), alt: 'gelecek kârdan düşülür'),
        ]),
      ),
      const SizedBox(height: 8),
      const Text('Satılan malın maliyetine alış, nakliye ve fabrika üretim gideri (fabrika amortismanı dahil) girer. '
          'Amortisman: filo araçlarının eskimesi. Finansal gelir: hisse, fon, döviz, altın, tahvil satış kâr/zararı.', style: bilgiStili),
    ];
  }

  List<Widget> _subeler(Oyun o) {
    final l = [...o.subeler]..sort((a, b) => b.buAy.net.compareTo(a.buAy.net));
    final mk = o.merkez.last;
    return [
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Column(children: [
          for (final s in l.take(60))
            _KarSatiri('${s.zincir} #${s.no}', '${ilBul(s.plaka).ad} • ciro ${tl(s.buAy.gelir)}', s.buAy.net,
                s.hesaplar.length > 1 ? s.hesaplar[s.hesaplar.length - 2].net : null),
          if (l.length > 60) Text('+${l.length - 60} şube daha', style: bilgiStili),
          const Divider(height: 14),
          _KarSatiri('Merkez', 'Depo, fabrika, ihale, gayrimenkul, finans, vergi', mk.net, o.merkez.length > 1 ? o.merkez[o.merkez.length - 2].net : null),
        ]),
      ),
      const SizedBox(height: 8),
      Text('Kâr edenler yeşil, zarar edenler kırmızı. Sağdaki küçük rakam geçen ayın net kârı.', style: bilgiStili.copyWith(fontSize: 11.5)),
    ];
  }

  List<Widget> _nakitAkisi(Oyun o) {
    final d = o.muhasebe.defter;
    final h = o.buAyToplam;
    final degisim = o.para - o.muhasebe.kasaBasi;
    final amort = h.amortisman;
    return [
      for (final b in NakitBolumu.values)
        if (d.kalemler.any((k) => nakitKalemi(k).bolum == b)) ...[
          Kutu(
            child: Column(children: [
              Baslik(Icons.swap_vert_rounded, nakitBolumAdlari[b]!, renk: b == NakitBolumu.faaliyet ? yesil : (b == NakitBolumu.yatirim ? altin : mor),
                  sag: Text(isaretli(d.bolumNet(b), tl), style: TextStyle(fontWeight: FontWeight.w800, color: _renk(d.bolumNet(b)), fontFeatures: rakam))),
              const SizedBox(height: 6),
              for (final k in nakitKalemleri)
                if (nakitKalemi(k.id).bolum == b && d.kalemler.contains(k.id))
                  Satir(k.ad, isaretli(d.net(k.id), tl), renk: _renk(d.net(k.id)), alt: 'giriş ${tl(d.giris[k.id] ?? 0)} • çıkış ${tl(d.cikis[k.id] ?? 0)}'),
            ]),
          ),
          const SizedBox(height: 10),
        ],
      Kutu(
        child: Column(children: [
          Satir('Ay başı kasa', tl(o.muhasebe.kasaBasi)),
          Satir('Kalemlerin toplamı', isaretli(d.toplamNet, tl), renk: _renk(d.toplamNet)),
          Satir('Şimdiki kasa', tl(o.para), kalin: true),
          Satir('Tutarlılık', o.kasaFarki.abs() < 1 ? 'Kasa ile defter eşit' : 'Fark ${tl(o.kasaFarki)}', renk: o.kasaFarki.abs() < 1 ? yesil : kirmizi),
          const Divider(height: 14),
          Satir('Net kâr (bu ay)', isaretli(h.net, tl)),
          Satir('Nakit dışı: amortisman', '+${tl(amort)}'),
          Satir('Stok, yatırım, kredi ve vade farkları', isaretli(degisim - h.net - amort, tl), alt: 'kârın kasaya dönüşmeyen kısmı'),
          Satir('Kasa değişimi', isaretli(degisim, tl), kalin: true, renk: _renk(degisim)),
        ]),
      ),
    ];
  }

  List<Widget> _urunIl(Oyun o) {
    final u = o.urunKarliligi, il = o.ilKarliligi;
    return [
      const Bolum('Ürünler', alt: 'Bu ay • en kârlıdan zarara'),
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: u.isEmpty
            ? const Padding(padding: EdgeInsets.all(8), child: Text('Henüz ürün satışı yok.', style: bilgiStili))
            : Column(children: [
                for (final x in u.take(25))
                  _KarSatiri(x.ad, '${x.meslek} • ${x.adet.round()} adet • ciro ${tl(x.ciro)} • marj ${yuzde(x.marj)}', x.kar, x.gKar),
              ]),
      ),
      const Bolum('İller', alt: 'Şubelerin net kârı'),
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Column(children: [
          for (final x in il.take(81)) _KarSatiri(ilBul(x.plaka).ad, '${x.sube} şube • ciro ${tl(x.gelir)}', x.net, x.gNet),
        ]),
      ),
    ];
  }

  List<Widget> _bilanco(Oyun o) {
    final b = o.bilanco;
    final r = o.finansalRisk;
    final kdv = o.kdvTahmini > 0 ? -o.kdvTahmini : o.kdvDevreden;
    return [
      Kutu(
        child: Column(children: [
          Baslik(Icons.account_balance_wallet_rounded, 'Varlıklar', renk: yesil, sag: Text(tl(b.toplamVarlik), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam))),
          const SizedBox(height: 6),
          for (final k in b.varliklar) Satir(k.ad, tl(k.tutar)),
        ]),
      ),
      const SizedBox(height: 10),
      Kutu(
        child: Column(children: [
          Baslik(Icons.money_off_rounded, 'Borçlar', renk: kirmizi, sag: Text(tl(b.toplamBorc), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam))),
          const SizedBox(height: 6),
          if (b.borclar.isEmpty) const Satir('Borç yok', '-'),
          for (final k in b.borclar) Satir(k.ad, tl(k.tutar), renk: kirmizi),
          for (final k in o.banka.krediler.take(8)) Satir('  ${k.kurum.kisa} ${k.tur.bilgi.ad}', tl(k.kalan), alt: '${k.kalanAy} taksit • ${yuzde(k.faiz)}'),
        ]),
      ),
      const SizedBox(height: 10),
      Kutu(
        child: Column(children: [
          Satir('Özkaynak (şirket değeri)', tl(b.ozkaynak), kalin: true, renk: _renk(b.ozkaynak)),
          Satir('Borç / varlık', yuzde(b.toplamVarlik <= 0 ? 0 : b.toplamBorc / b.toplamVarlik)),
          Satir(kdv >= 0 ? 'Devreden KDV (alacak)' : 'Ödenecek KDV (ay sonu)', tl(kdv.abs()), alt: 'bilanço dışı, ay sonunda kesinleşir'),
        ]),
      ),
      const SizedBox(height: 10),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.health_and_safety_rounded, 'Finansal risk', renk: r.puan >= 55 ? yesil : (r.puan >= 35 ? altin : kirmizi), alt: r.seviye, sag: Text('${r.puan}/100', style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(height: 8),
          Ilerleme(r.puan / 100, renk: r.puan >= 55 ? yesil : (r.puan >= 35 ? altin : kirmizi), kalinlik: 6),
          const SizedBox(height: 8),
          Satir('Likidite', '${r.likidite.toStringAsFixed(1)} kat', alt: 'nakit + mevduat + menkul / 3 dönemlik sabit gider ve taksit'),
          Satir('Faiz karşılama', r.faizKarsilama >= 99 ? 'faiz yok' : '${r.faizKarsilama.toStringAsFixed(1)} kat'),
          Satir('Kredi notu', '${o.banka.krediNotu} (${o.banka.notAdi})', alt: 'yöneldiği değer ${o.krediNotuHedef}'),
          for (final u in r.uyarilar) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $u', style: const TextStyle(fontSize: 12, color: turuncu))),
        ]),
      ),
    ];
  }

  List<Widget> _vergi(Oyun o) {
    final m = o.muhasebe;
    return [
      Kutu(
        child: Column(children: [
          Baslik(Icons.gavel_rounded, 'Vergi', renk: turuncu, alt: o.vergiTuruAdi),
          const SizedBox(height: 8),
          Satir('Hesaplanan KDV (satış)', tl(o.kdvHesaplanan)),
          Satir('İndirilecek KDV (alış, fatura)', '-${tl(o.kdvIndirilecek)}'),
          Satir('Devreden KDV', '-${tl(o.kdvDevreden)}'),
          Satir('Ay sonu ödenecek KDV', tl(o.kdvTahmini), kalin: true, renk: turuncu),
          const Divider(height: 14),
          Satir('Bu ayın vergi öncesi kârı', isaretli(o.buAyToplam.net - o.buAyToplam.finans, tl)),
          if (o.zararDevri > 0) Satir('Geçmiş zarar mahsubu', '-${tl(o.zararDevri)}'),
          Satir(m.kurumsal ? 'Kurumlar vergisi (tahmini)' : 'Gelir vergisi (tahmini)', tl(o.karVergisiTahmini), kalin: true, renk: turuncu),
        ]),
      ),
      if (!m.kurumsal) ...[
        const SizedBox(height: 10),
        Kutu(
          child: Column(children: [
            const Baslik(Icons.percent_rounded, '30 dakikalık gelir vergisi dilimleri', renk: altin),
            const SizedBox(height: 6),
            for (var i = 0; i < gelirVergisiDilimleri.length; i++)
              Satir(
                  i == gelirVergisiDilimleri.length - 1
                      ? '${tl(gelirVergisiDilimleri[i - 1].$1 * o.endeks)} üstü'
                      : '${tl(gelirVergisiDilimleri[i].$1 * o.endeks)}\'ye kadar',
                  yuzde(gelirVergisiDilimleri[i].$2, basamak: 0)),
            const SizedBox(height: 6),
            Text('Şirket değerin ${tl(sirketlesmeDegeri)} olunca limited şirkete geçersin (%25 kurumlar vergisi).', style: bilgiStili.copyWith(fontSize: 11.5)),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      if (m.aylar.isNotEmpty)
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            for (final r in m.aylar.reversed)
              Satir(donemAdi(r.ay), tl(r.kdv + r.gelirVergisi), alt: 'KDV ${tl(r.kdv)} • kâr vergisi ${tl(r.gelirVergisi)} • vergi ve cezalar ${tl(r.gt[7])}'),
          ]),
        ),
      const SizedBox(height: 8),
      const Text('Oyun içi sade vergi: KDV her 30 dakikada mahsup edilir; kâr vergisinde geçmiş zarar düşülür, muhasebeci %15\'e kadar azaltır. '
          'Hisse, fon, döviz ve tahvil kazancı kaynağında stopajla vergilenir.', style: bilgiStili),
    ];
  }

  List<Widget> _raporlar(Oyun o) {
    final m = o.muhasebe;
    if (m.aylar.isEmpty) return [const Text('İlk 30 dakika dolunca rapor burada görünür.', style: bilgiStili)];
    return [
      const Bolum('30 dakikalık raporlar', alt: 'Son 12 dönem'),
      for (final r in m.aylar.reversed) ...[_RaporKarti(donemAdi(r.ay), r), const SizedBox(height: 8)],
      const Bolum('Yıllık raporlar', alt: 'Son 5 yıl'),
      for (final r in m.yillar.reversed) ...[_RaporKarti('${r.yil} (${r.aySayisi} ay)', r), const SizedBox(height: 8)],
      if (m.aylar.length >= 2) ...[
        const Bolum('Özkaynak', alt: 'Ay sonları'),
        Kutu(child: DegerGrafigi([for (final r in m.aylar) r.ozkaynak])),
      ],
      const SizedBox(height: 8),
      Text(m.tutarsiz == 0 ? 'Tüm kapanan aylarda kasa ile defter eşit.' : '${m.tutarsiz} ayda açıklanamayan kasa farkı oluştu.',
          style: bilgiStili.copyWith(color: m.tutarsiz == 0 ? yesil : kirmizi)),
    ];
  }
}

class _RaporKarti extends StatelessWidget {
  final String baslik;
  final DonemRaporu r;
  const _RaporKarti(this.baslik, this.r);

  @override
  Widget build(BuildContext context) => Kutu(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(baslik, style: baslikStili.copyWith(fontSize: 14))),
            Icon(r.tutarli ? Icons.verified_rounded : Icons.error_rounded, size: 16, color: r.tutarli ? yesil : kirmizi),
          ]),
          Satir('Ciro', tl(r.ciro)),
          Satir('Brüt kâr', tl(r.brutKar)),
          Satir('Net kâr', isaretli(r.net, tl), renk: _renk(r.net), kalin: true),
          Satir('İşletme nakit akışı', isaretli(r.nakit.bolumNet(NakitBolumu.faaliyet), tl)),
          Satir('Kasa değişimi', isaretli(r.kasaDegisimi, tl), alt: '${tl(r.kasaBasi)} → ${tl(r.kasaSonu)}'),
          Satir('Özkaynak', tl(r.ozkaynak), alt: 'varlık ${tl(r.varlik)} • borç ${tl(r.borc)}'),
          Satir('KDV + kâr vergisi', tl(r.kdv + r.gelirVergisi)),
        ]),
      );
}

class _KarSatiri extends StatelessWidget {
  final String ad, alt;
  final double net;
  final double? gecen;
  const _KarSatiri(this.ad, this.alt, this.net, this.gecen);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Container(width: 4, height: 30, decoration: BoxDecoration(color: _renk(net), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              Text(alt, maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(isaretli(net, tl), style: TextStyle(fontWeight: FontWeight.w800, color: _renk(net), fontFeatures: rakam)),
            if (gecen != null) Text(isaretli(gecen!, tl), style: const TextStyle(color: soluk, fontSize: 10.5, fontFeatures: rakam)),
          ]),
        ]),
      );
}
