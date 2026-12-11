// Finans sekmesi: banka (mevduat, kredi), borsa, fonlar ve ekonomi haberleri.
import 'dart:math';

import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'franchise_ui.dart';
import 'game.dart';
import 'logistics_ui.dart' show tlKurus;
import 'news_ui.dart';
import 'parts.dart';
import 'realestate_ui.dart';
import 'theme.dart';

String _yuzdeIsaretli(double v) => '${v >= 0 ? '+' : ''}${(v * 100).toStringAsFixed(2).replaceAll('.', ',')}%';

class FinansSayfasi extends StatelessWidget {
  final Oyun o;
  const FinansSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final b = o.banka, bo = o.borsa;
    final eg = bo.endeksGecmisi;
    final gunluk = eg.length < 2 ? 0.0 : eg.last / eg[eg.length - 2] - 1;
    return ListView(padding: sayfaBoslugu, children: [
      const Text('Finans', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
      const Text('Banka, borsa ve fonlar. Faizler yıllıktır.', style: bilgiStili),
      const SizedBox(height: 12),
      Kutu(
        child: Column(children: [
          Row(children: [
            Expanded(child: _Makro('Politika faizi', yuzde(b.etkinPolitika), Icons.account_balance_rounded, mor)),
            Expanded(child: _Makro('Yıllık enflasyon', yuzde(b.etkinEnflasyon), Icons.local_fire_department_rounded, turuncu)),
            Expanded(child: _Makro('Kredi notu', '${b.krediNotu}', Icons.speed_rounded, b.krediNotu >= 1400 ? yesil : (b.krediNotu >= 1100 ? altin : kirmizi))),
          ]),
          const SizedBox(height: 12),
          Ilerleme(b.krediNotu / 1900, renk: b.krediNotu >= 1400 ? yesil : (b.krediNotu >= 1100 ? altin : kirmizi), kalinlik: 6),
          const SizedBox(height: 6),
          Row(children: [
            Text('Not: ${b.notAdi}', style: bilgiStili.copyWith(fontSize: 11.5)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Taksitleri zamanında öde, not yükselsin',
                  textAlign: TextAlign.end, maxLines: 2, style: bilgiStili.copyWith(fontSize: 11.5)),
            ),
          ]),
          const Divider(height: 22),
          Satir('Nakit', tl(o.para), renk: o.para >= 0 ? Colors.white : kirmizi, alt: o.para < 0 ? 'Kredili mevduat hesabı kullanılıyor (${yuzde(b.kmhFaizi)})' : null),
          Satir('Mevduat', tl(b.mevduat)),
          Satir('Borsa ve fonlar', tl(bo.toplam)),
          Satir('Kredi borcu', '-${tl(b.toplamBorc)}', renk: b.toplamBorc > 0 ? kirmizi : soluk),
        ]),
      ),
      const Bolum('Banka', alt: 'Ticari kredi ve vadeli mevduat'),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.savings_rounded, 'Vadeli mevduat',
              renk: yesil,
              alt: 'Yıllık ${yuzde(b.mevduatFaizi)} • %15 stopaj kesilir',
              sag: Text(tl(b.mevduat), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: rakam))),
          const SizedBox(height: 8),
          Text(
            'Bu bakiyeyle 30 dakikada net ${tl(b.mevduat * b.mevduatFaizi / 12 * (1 - Banka.mevduatStopaji))} faiz. '
            'Faiz her dakika işler, 30 dakikada bir hesabına geçer.',
            style: bilgiStili,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OyunButonu(
                  yukseklik: 44, renk: yesil, onTap: o.para >= 1 ? () => alttanAc(context, (_) => _MevduatFormu(o, yatir: true)) : null, child: const Text('YATIR')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OyunButonu(
                  yukseklik: 44, renk: const Color(0xFF2B3463), onTap: b.mevduat >= 1 ? () => alttanAc(context, (_) => _MevduatFormu(o, yatir: false)) : null, child: const Text('ÇEK')),
            ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.request_quote_rounded, 'Ticari kredi',
              renk: mor,
              alt: 'Yıllık ${yuzde(b.krediFaizi)} • eşit taksit',
              sag: Text(tl(o.krediLimiti), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: rakam))),
          const SizedBox(height: 4),
          Text('Kullanılabilir limit sağda. Limit şirket değerine, kârına ve kredi notuna bağlı.', style: bilgiStili.copyWith(fontSize: 12)),
          const SizedBox(height: 12),
          OyunButonu(
            renk: mor,
            ikon: Icons.add_card_rounded,
            onTap: o.krediLimiti >= 10000 ? () => alttanAc(context, (_) => _KrediFormu(o)) : null,
            child: const Text('KREDİ ÇEK'),
          ),
          for (final k in b.krediler) ...[
            const Divider(height: 24),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Kalan ${tl(k.kalan)}', style: baslikStili),
                  Text('${k.kalanAy}/${k.vade} taksit kaldı • ${tl(k.taksit)} • ${yuzde(k.faiz)}', style: bilgiStili.copyWith(fontSize: 11.5)),
                  const SizedBox(height: 6),
                  Ilerleme(1 - k.kalanAy / k.vade, renk: mor, kalinlik: 5),
                ]),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: o.para >= b.kapatmaTutari(k)
                    ? () async {
                        final evet = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Krediyi kapat?'),
                            content: Text('Kalan anapara ve %2 erken ödeme ücreti: ${tl(b.kapatmaTutari(k))}', style: const TextStyle(color: soluk)),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kapat')),
                            ],
                          ),
                        );
                        if (evet == true) o.krediKapat(k);
                      }
                    : null,
                child: const Text('Kapat'),
              ),
            ]),
          ],
          const Divider(height: 24),
          Text('Kredili mevduat: kasa ${tl(b.kmhLimiti(o.deger))} eksiye kadar düşebilir, ${yuzde(b.kmhFaizi)} faiz işler. '
              'Bu sınırı aşarsan maaşlar ödenmez, taksitler gecikir.', style: bilgiStili.copyWith(fontSize: 11.5)),
        ]),
      ),
      Bolum('Borsa', alt: 'Hayali şirketler • komisyon %0,2'),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('TİCARON 30', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            const Spacer(),
            Cip(_yuzdeIsaretli(gunluk), renk: gunluk >= 0 ? yesil : kirmizi),
          ]),
          const SizedBox(height: 4),
          Text(o.borsa.endeks.toStringAsFixed(0), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          const SizedBox(height: 10),
          DegerGrafigi(eg, bicim: (v) => v.toStringAsFixed(0)),
        ]),
      ),
      const SizedBox(height: 10),
      for (final h in bo.hisseler)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => alttanAc(context, (_) => _HisseFormu(o, h)),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              kenar: h.adet > 0 ? ana : null,
              child: Row(children: [
                Text(h.ikon, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(h.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 14)),
                    Text(h.adet > 0 ? '${h.adet} lot • ${isaretli(h.karZarar, tl)}' : h.sektor, style: bilgiStili.copyWith(fontSize: 11.5, color: h.adet > 0 ? (h.karZarar >= 0 ? yesil : kirmizi) : soluk)),
                  ]),
                ),
                MiniGrafik(h.gecmis.length > 30 ? h.gecmis.sublist(h.gecmis.length - 30) : h.gecmis, genislik: 56),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(tlKurus(h.fiyat), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
                  Text(_yuzdeIsaretli(h.degisim), style: TextStyle(color: h.degisim >= 0 ? yesil : kirmizi, fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: rakam)),
                ]),
              ]),
            ),
          ),
        ),
      const Bolum('Yatırım fonları', alt: 'Kazanç kısmından stopaj kesilir (hisse fonu hariç).'),
      for (final f in bo.fonlar)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => alttanAc(context, (_) => _FonFormu(o, f)),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              kenar: f.pay > 0 ? altin : null,
              child: Row(children: [
                Text(f.ikon, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.ad, style: baslikStili.copyWith(fontSize: 14)),
                    Text(f.pay > 0 ? '${tl(f.deger)} • ${isaretli(f.karZarar, tl)}' : f.aciklama,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5, color: f.pay > 0 ? (f.karZarar >= 0 ? yesil : kirmizi) : soluk)),
                  ]),
                ),
                MiniGrafik(f.gecmis.length > 30 ? f.gecmis.sublist(f.gecmis.length - 30) : f.gecmis, genislik: 56),
                const SizedBox(width: 10),
                SizedBox(
                  width: 64,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(_yuzdeIsaretli(f.aylikGetiri), style: TextStyle(color: f.aylikGetiri >= 0 ? yesil : kirmizi, fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam)),
                    const Text('30 dk', style: TextStyle(color: soluk, fontSize: 10.5)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      GayrimenkulGirisi(o),
      FranchiseGirisi(o),
      const Bolum('Haberler'),
      Kutu(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => alttanAc(context, (_) => HaberlerSayfasi(o)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.newspaper_rounded, color: turuncu),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Ekonomi haberleri ve öngörü', style: baslikStili.copyWith(fontSize: 14)),
                  Text(o.aktifHaberSayisi > 0 ? '${o.aktifHaberSayisi} oyun içi haber sürüyor • ön haberleri gör' : 'Kurgusal oyun içi haberler ve olasılıklı ön haberler',
                      style: bilgiStili.copyWith(fontSize: 11.5)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: soluk),
            ]),
          ),
        ),
      ),
      if (o.haberler.isNotEmpty) ...[
        const SizedBox(height: 10),
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Column(children: [
            for (final h in o.haberler.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.ikon, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(h.metin, style: const TextStyle(fontSize: 12.5, height: 1.35))),
                  const SizedBox(width: 8),
                  Text(o.bugun <= h.gun ? 'şimdi' : '${sureYazi((o.bugun - h.gun) * gunSuresi)} önce', style: const TextStyle(color: soluk, fontSize: 10.5)),
                ]),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _Makro extends StatelessWidget {
  final String ad, deger;
  final IconData ikon;
  final Color renk;
  const _Makro(this.ad, this.deger, this.ikon, this.renk);

  @override
  Widget build(BuildContext context) => Column(children: [
        Icon(ikon, color: renk, size: 20),
        const SizedBox(height: 4),
        Text(deger, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: rakam)),
        Text(ad, textAlign: TextAlign.center, style: const TextStyle(color: soluk, fontSize: 10.5)),
      ]);
}

class _MevduatFormu extends StatefulWidget {
  final Oyun o;
  final bool yatir;
  const _MevduatFormu(this.o, {required this.yatir});

  @override
  State<_MevduatFormu> createState() => _MevduatFormuState();
}

class _MevduatFormuState extends State<_MevduatFormu> {
  double? tutar;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final enCok = (widget.yatir ? max(0.0, o.para) : o.banka.mevduat).floorToDouble();
    final t = (tutar ?? (enCok / 2).floorToDouble()).clamp(0.0, enCok);
    final aylik = t * o.banka.mevduatFaizi / 12 * (1 - Banka.mevduatStopaji);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(widget.yatir ? 'Mevduata yatır' : 'Mevduattan çek', alt: 'Yıllık ${yuzde(o.banka.mevduatFaizi)} brüt faiz'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(children: [
          MiktarSecici(deger: t, enCok: enCok, onChanged: (v) => setState(() => tutar = v), etiket: tl),
          Kutu(
            child: Column(children: [
              Satir(widget.yatir ? '30 dakikada net faiz (tahmini)' : '30 dakikada vazgeçeceğin faiz', tl(aylik), renk: widget.yatir ? yesil : turuncu),
              Satir('Stopaj', '%15'),
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: yesil,
            onTap: t >= 1
                ? () {
                    final ok = widget.yatir ? o.mevduatYatir(t) : o.mevduatCek(t);
                    if (ok) Navigator.of(context).pop();
                  }
                : null,
            child: Text('${widget.yatir ? 'YATIR' : 'ÇEK'}  •  ${tl(t)}'),
          ),
        ]),
      ),
    ]);
  }
}

class _KrediFormu extends StatefulWidget {
  final Oyun o;
  const _KrediFormu(this.o);

  @override
  State<_KrediFormu> createState() => _KrediFormuState();
}

class _KrediFormuState extends State<_KrediFormu> {
  double? tutar;
  int vade = 12;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final limit = o.krediLimiti;
    final t = (tutar ?? (limit / 2 / 1000).floorToDouble() * 1000).clamp(0.0, limit);
    final faiz = o.banka.krediFaizi;
    final taksit = Kredi.taksitHesapla(max(1, t), faiz, vade);
    final toplam = taksit * vade;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi('Kredi çek', alt: 'Yıllık ${yuzde(faiz)} • limit ${tl(limit)}', sol: const Simge(Icons.request_quote_rounded, renk: mor, boyut: 44)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MiktarSecici(deger: t, enCok: limit, onChanged: (v) => setState(() => tutar = (v / 1000).floorToDouble() * 1000), etiket: tl),
          const Text('VADE', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
          const SizedBox(height: 8),
          Row(children: [
            for (final v in const [6, 12, 24, 36])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SecimCipi('$v taksit', secili: v == vade, renk: mor, onTap: () => setState(() => vade = v)),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          Kutu(
            child: Column(children: [
              Satir('Taksit', tl(taksit), kalin: true),
              Satir('Toplam geri ödeme', tl(toplam)),
              Satir('Toplam faiz', tl(toplam - t), renk: kirmizi),
            ]),
          ),
          const SizedBox(height: 8),
          Text('Taksitler 30 dakikada bir kasadan otomatik ödenir.', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 14),
          OyunButonu(
            renk: mor,
            onTap: t >= 1000
                ? () {
                    if (o.krediCek(t, vade)) {
                      Navigator.of(context).pop();
                      bildir(context, '${tl(t)} kredi hesabına geçti.', ikon: Icons.account_balance_rounded, renk: mor);
                    }
                  }
                : null,
            child: Text('KREDİYİ ÇEK  •  ${tl(t)}'),
          ),
        ]),
      ),
    ]);
  }
}

class _HisseFormu extends StatefulWidget {
  final Oyun o;
  final Hisse h;
  const _HisseFormu(this.o, this.h);

  @override
  State<_HisseFormu> createState() => _HisseFormuState();
}

class _HisseFormuState extends State<_HisseFormu> {
  int adet = 10;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, h = widget.h;
    final enCokAl = max(0, (o.para / (h.fiyat * (1 + Borsa.komisyon))).floor());
    final tutar = adet * h.fiyat;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(h.ad, alt: '${h.sektor} • son dakika ${_yuzdeIsaretli(h.degisim)}', sol: Text(h.ikon, style: const TextStyle(fontSize: 32))),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Text(tlKurus(h.fiyat), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, fontFeatures: rakam)),
          const SizedBox(height: 8),
          DegerGrafigi(h.gecmis, bicim: tlKurus),
          const SizedBox(height: 12),
          if (h.adet > 0)
            Kutu(
              child: Column(children: [
                Satir('Elindeki', '${h.adet} lot • ${tl(h.deger)}'),
                Satir('Ortalama maliyet', tlKurus(h.maliyet)),
                Satir('Kâr / zarar', isaretli(h.karZarar, tl), renk: h.karZarar >= 0 ? yesil : kirmizi, kalin: true),
              ]),
            ),
          const SizedBox(height: 12),
          Row(children: [
            IconButton.filledTonal(onPressed: adet > 1 ? () => setState(() => adet = max(1, adet - (adet > 100 ? 100 : (adet > 10 ? 10 : 1)))) : null, icon: const Icon(Icons.remove_rounded)),
            Expanded(
              child: Column(children: [
                Text('$adet lot', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: rakam)),
                Text('${tl(tutar)} + komisyon ${tlKurus(tutar * Borsa.komisyon)}', style: bilgiStili.copyWith(fontSize: 11.5)),
              ]),
            ),
            IconButton.filledTonal(onPressed: () => setState(() => adet += adet >= 100 ? 100 : (adet >= 10 ? 10 : 1)), icon: const Icon(Icons.add_rounded)),
          ]),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final n in const [1, 10, 100, 1000]) SecimCipi('$n', secili: adet == n, onTap: () => setState(() => adet = n)),
            if (enCokAl > 0) SecimCipi('En çok ($enCokAl)', secili: adet == enCokAl, onTap: () => setState(() => adet = enCokAl)),
            if (h.adet > 0) SecimCipi('Hepsi (${h.adet})', secili: adet == h.adet, renk: kirmizi, onTap: () => setState(() => adet = h.adet)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OyunButonu(renk: yesil, onTap: adet <= enCokAl ? () => o.hisseAl(h, adet) : null, child: const Text('AL'))),
            const SizedBox(width: 10),
            Expanded(child: OyunButonu(renk: kirmizi, onTap: adet <= h.adet ? () => o.hisseSat(h, adet) : null, child: const Text('SAT'))),
          ]),
          const SizedBox(height: 10),
          const Text('Bu şirketler hayalidir. Fiyatlar her dakika değişir; olaylar ve faiz kararları borsayı etkiler.', style: bilgiStili),
        ]),
      ),
    ]);
  }
}

class _FonFormu extends StatefulWidget {
  final Oyun o;
  final Fon f;
  const _FonFormu(this.o, this.f);

  @override
  State<_FonFormu> createState() => _FonFormuState();
}

class _FonFormuState extends State<_FonFormu> {
  bool al = true;
  double? tutar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, f = widget.f;
    final enCok = (al ? max(0.0, o.para) : f.deger).floorToDouble();
    final t = (tutar ?? (enCok / 2).floorToDouble()).clamp(0.0, enCok);
    final stopaj = al ? 0.0 : o.fonStopaji(f, t);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(f.ad, alt: f.aciklama, sol: Text(f.ikon, style: const TextStyle(fontSize: 32))),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          DegerGrafigi(f.gecmis, bicim: (v) => v.toStringAsFixed(4).replaceAll('.', ',')),
          const SizedBox(height: 12),
          Kutu(
            child: Column(children: [
              Satir('Pay fiyatı', f.fiyat.toStringAsFixed(4).replaceAll('.', ',')),
              Satir('Son 30 dakika', _yuzdeIsaretli(f.aylikGetiri), renk: f.aylikGetiri >= 0 ? yesil : kirmizi),
              if (f.pay > 0) ...[
                Satir('Elindeki', tl(f.deger)),
                Satir('Kâr / zarar', isaretli(f.karZarar, tl), renk: f.karZarar >= 0 ? yesil : kirmizi, kalin: true),
              ],
              Satir('Stopaj', f.stopaj == 0 ? 'Yok' : yuzde(f.stopaj)),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: SecimCipi('Al', secili: al, renk: yesil, onTap: () => setState(() {
              al = true;
              tutar = null;
            }))),
            const SizedBox(width: 8),
            Expanded(child: SecimCipi('Sat', secili: !al, renk: kirmizi, onTap: f.pay > 0
                ? () => setState(() {
                      al = false;
                      tutar = null;
                    })
                : () {})),
          ]),
          const SizedBox(height: 8),
          MiktarSecici(deger: t, enCok: enCok, onChanged: (v) => setState(() => tutar = v), etiket: tl),
          if (!al) Satir('Kesilecek stopaj', tl(stopaj), renk: turuncu, alt: 'Yalnızca kazanç kısmından'),
          const SizedBox(height: 12),
          OyunButonu(
            renk: al ? yesil : kirmizi,
            onTap: t >= (al ? 100 : 1)
                ? () {
                    if (al) {
                      o.fonAl(f, t);
                    } else {
                      o.fonSat(f, t);
                    }
                    Navigator.of(context).pop();
                  }
                : null,
            child: Text(al ? 'FON AL  •  ${tl(t)}' : 'FON SAT  •  ${tl(t - stopaj)} eline geçer'),
          ),
        ]),
      ),
    ]);
  }
}

/// Şirketin bu ayki gelir tablosu (holding sayfasında).
class GelirTablosu extends StatelessWidget {
  final Oyun o;
  const GelirTablosu(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = o.buAyToplam;
    return Kutu(
      child: Column(children: [
        Baslik(Icons.receipt_long_rounded, 'Gelir tablosu', renk: yesil, alt: 'Bu 30 dakika • KDV hariç'),
        const SizedBox(height: 10),
        Satir('Net satış', tl(h.gelir), renk: yesil),
        Satir('Satılan malın maliyeti', '-${tl(h.smm)}', renk: kirmizi, alt: 'Alış + nakliye'),
        Satir('Brüt kâr', tl(h.brutKar), kalin: true),
        const Divider(height: 14),
        Satir('Kira', '-${tl(h.kira)}', renk: kirmizi),
        Satir('Maaşlar', '-${tl(h.maas)}', renk: kirmizi),
        Satir('Elektrik, su, internet', '-${tl(h.fatura)}', renk: kirmizi),
        Satir('Reklam', '-${tl(h.reklam)}', renk: kirmizi),
        Satir('Faiz (net)', isaretli(-h.faiz, tl), renk: h.faiz > 0 ? kirmizi : yesil),
        Satir('Vergi ve cezalar', '-${tl(h.vergi)}', renk: kirmizi),
        const Divider(height: 14),
        Satir('Net kâr', isaretli(h.net, tl), kalin: true, renk: h.net >= 0 ? yesil : kirmizi),
        Satir('Ödenecek KDV (tahmini)', tl(o.kdvTahmini), renk: turuncu, alt: 'Satıştaki KDV eksi alışlarda ödenen KDV'),
      ]),
    );
  }
}
