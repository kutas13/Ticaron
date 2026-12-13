// G14: Gelişmiş bankacılık ekranları (Finans sekmesi > Banka). Kademeli: kart 2 Mn, bankalar ve kredi türleri
// 3 Mn, yatırım araçları (vadeli, döviz, altın, tahvil) 5 Mn en yüksek şirket değerinde açılır.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'economy.dart';
import 'game.dart';
import 'logistics_ui.dart' show tlKurus;
import 'parts.dart';
import 'theme.dart';

/// Kredi çekme formu. Bankalar açıksa tür ve banka seçilir; değilse ana bankanın işletme kredisi.
class KrediFormu extends StatefulWidget {
  final Oyun o;
  final KrediTuru tur;
  final int? banka;
  const KrediFormu(this.o, {super.key, this.tur = KrediTuru.isletme, this.banka});

  @override
  State<KrediFormu> createState() => _KrediFormuState();
}

class _KrediFormuState extends State<KrediFormu> {
  double? tutar;
  late KrediTuru tur = widget.tur;
  late int banka = widget.banka ?? (widget.o.bankalarAcik ? widget.o.enIyiTeklif(widget.tur).banka : 0);
  int? vade;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final teklif = o.krediTeklifi(banka, tur);
    final limit = teklif.uygun ? teklif.limit : 0.0;
    final vadeler = tur.bilgi.vadeler;
    final v = vade != null && vadeler.contains(vade) ? vade! : (vadeler.contains(12) ? 12 : vadeler[1]);
    final t = (tutar ?? (limit / 2 / 1000).floorToDouble() * 1000).clamp(0.0, limit);
    final taksit = Kredi.taksitHesapla(max(1, t), teklif.faiz, v);
    final toplam = taksit * v;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(o.bankalarAcik ? tur.bilgi.ad : 'Kredi çek',
          alt: '${bankaKurumlari[banka].kisa} • yıllık ${yuzde(teklif.faiz)} • limit ${tl(limit)}', sol: const Simge(Icons.request_quote_rounded, renk: mor, boyut: 44)),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (o.bankalarAcik) ...[
            const Text('TÜR', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final x in KrediTuru.values)
                if (o.enYuksekDeger >= x.bilgi.acilis)
                  SecimCipi(x.bilgi.ad, secili: x == tur, renk: mor, onTap: () => setState(() {
                        tur = x;
                        banka = o.enIyiTeklif(x).banka;
                        tutar = null;
                      })),
            ]),
            const SizedBox(height: 6),
            Text(tur.bilgi.aciklama, style: bilgiStili.copyWith(fontSize: 11.5)),
            if (tur.teminatli) Text('Teminat değeri ${tl(o.teminatDegeri(tur))}', style: bilgiStili.copyWith(fontSize: 11.5)),
            const SizedBox(height: 10),
            const Text('BANKA', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var b = 0; b < bankaKurumlari.length; b++)
                SecimCipi(bankaKurumlari[b].kisa,
                    alt: o.krediTeklifi(b, tur).uygun ? yuzde(o.krediTeklifi(b, tur).faiz) : 'yok',
                    secili: b == banka,
                    renk: mor,
                    onTap: () => setState(() {
                          banka = b;
                          tutar = null;
                        })),
            ]),
            if (!teklif.uygun) Padding(padding: const EdgeInsets.only(top: 8), child: Text(teklif.sorun!, style: const TextStyle(color: kirmizi, fontSize: 12))),
            const SizedBox(height: 12),
          ],
          MiktarSecici(deger: t, enCok: limit, onChanged: (x) => setState(() => tutar = (x / 1000).floorToDouble() * 1000), etiket: tl),
          const Text('VADE', style: TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
          const SizedBox(height: 8),
          Row(children: [
            for (final x in vadeler)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SecimCipi('$x taksit', secili: x == v, renk: mor, onTap: () => setState(() => vade = x)),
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
          Text('Taksitler 30 dakikada bir kasadan otomatik ödenir. Geciken taksite faiz ve %2 ceza işler, 3 gecikmede kredi takibe düşer.',
              style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 14),
          OyunButonu(
            renk: mor,
            onTap: t >= 1000 && teklif.uygun
                ? () {
                    if (o.krediCek(t, v, tur: tur, bankaNo: banka)) {
                      Navigator.of(context).pop();
                      bildir(context, '${tl(t)} kredi hesabına geçti.', ikon: Icons.account_balance_rounded, renk: mor);
                    } else if (o.sadeMod) {
                      bildir(context, 'Taksitler aylık cironun %30\'unu geçemez. Vadeyi uzat ya da tutarı düşür.', ikon: Icons.info_outline_rounded, renk: turuncu);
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

/// Basit tutar formu: başlık, en çok tutar, onay.
class TutarFormu extends StatefulWidget {
  final String baslik, alt, buton;
  final double enCok;
  final String Function(double) etiket;
  final String Function(double)? bilgi;
  final bool Function(double) onay;
  const TutarFormu({super.key, required this.baslik, required this.alt, required this.buton, required this.enCok, required this.onay, this.etiket = tl, this.bilgi});

  @override
  State<TutarFormu> createState() => _TutarFormuState();
}

class _TutarFormuState extends State<TutarFormu> {
  double? tutar;

  @override
  Widget build(BuildContext context) {
    final enCok = max(0.0, widget.enCok);
    final t = (tutar ?? (enCok / 2)).clamp(0.0, enCok);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(widget.baslik, alt: widget.alt),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(children: [
          MiktarSecici(deger: t, enCok: enCok, onChanged: (v) => setState(() => tutar = v), etiket: widget.etiket),
          if (widget.bilgi != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(widget.bilgi!(t), style: bilgiStili)),
          OyunButonu(
            renk: yesil,
            onTap: t > 0
                ? () {
                    if (widget.onay(t)) Navigator.of(context).pop();
                  }
                : null,
            child: Text(widget.buton),
          ),
        ]),
      ),
    ]);
  }
}

/// Finans sekmesindeki banka kartının altında: kredi kartı ve gelişmiş bankacılık girişleri.
class GelismisBankaKarti extends StatelessWidget {
  final Oyun o;
  const GelismisBankaKarti(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.kartAcilabilir && !o.bankalarAcik && !o.yatirimAraclariAcik) return const SizedBox.shrink();
    final b = o.banka;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Kutu(
        kenar: b.tanitildi ? null : mor,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!b.tanitildi) ...[
            const Text('Yeni: ticari kredi kartı, farklı bankalar ve kredi türleri, vadeli mevduat, döviz, altın ve tahvil. '
                'Kredi notun ödeme geçmişine, nakit akışına, şirket değerine ve itibarına göre her ay güncellenir.',
                style: TextStyle(fontSize: 12.5, height: 1.4)),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: o.bankaTanit, child: const Text('Anladım'))),
            const Divider(height: 14),
          ],
          if (o.kartAcilabilir) ..._kart(context),
          if (o.bankalarAcik)
            _Giris(Icons.account_balance_rounded, 'Bankalar ve kredi türleri', '${bankaKurumlari.length} banka • ${KrediTuru.values.length} kredi türü • yapılandırma',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BankalarSayfasi(o)))),
          if (o.yatirimAraclariAcik)
            _Giris(Icons.savings_rounded, 'Vadeli mevduat, döviz, altın, tahvil', o.finansVarliklari > 0 ? 'Toplam ${tl(o.finansVarliklari)}' : 'Paranı farklı araçlarda değerlendir',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => YatirimAraclariSayfasi(o)))),
        ]),
      ),
    );
  }

  List<Widget> _kart(BuildContext context) {
    final b = o.banka;
    if (!b.kartAcik) {
      return [
        Row(children: [
          const Icon(Icons.credit_card_rounded, color: mor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Ticari kredi kartı', style: baslikStili.copyWith(fontSize: 14)),
              Text('Limit ${tl(o.kartLimiti)} • kasada para yetmezse alımı karta alır', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          TextButton(onPressed: b.takipte(o.ay) ? null : o.kartAc, child: const Text('Aç')),
        ]),
        const Divider(height: 14),
      ];
    }
    return [
      Row(children: [
        const Icon(Icons.credit_card_rounded, color: mor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ticari kredi kartı', style: baslikStili.copyWith(fontSize: 14)),
            Text('Borç ${tl(b.kartBorcu)} / limit ${tl(o.kartLimiti)} • faiz ${yuzde(b.kartFaizi)}', style: bilgiStili.copyWith(fontSize: 11.5)),
          ]),
        ),
        Switch(value: b.kartOtomatik, onChanged: o.kartOtomatik),
      ]),
      Text(
          b.kartGecikme > 0
              ? 'Asgari ödeme gecikti: kart kullanıma kapalı, borcu öde.'
              : 'Ay sonunda borcun tamamı ödenirse faiz yok; yetmezse en az %20 ödenir, kalanına faiz işler.',
          style: bilgiStili.copyWith(fontSize: 11.5, color: b.kartGecikme > 0 ? kirmizi : soluk)),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (b.kartBorcu <= 0.5) TextButton(onPressed: o.kartKapat, child: const Text('Kartı kapat')),
        TextButton(
          onPressed: b.kartBorcu >= 1 && o.para >= 1
              ? () => alttanAc(
                  context,
                  (_) => TutarFormu(
                      baslik: 'Kart borcu öde', alt: 'Borç ${tl(b.kartBorcu)}', buton: 'ÖDE', enCok: min(b.kartBorcu, max(0.0, o.para)).floorToDouble(), onay: o.kartBorcuOde))
              : null,
          child: const Text('Borcu öde'),
        ),
      ]),
      const Divider(height: 14),
    ];
  }
}

class _Giris extends StatelessWidget {
  final IconData ikon;
  final String ad, alt;
  final VoidCallback onTap;
  const _Giris(this.ikon, this.ad, this.alt, this.onTap);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Icon(ikon, color: mor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: baslikStili.copyWith(fontSize: 14)),
                Text(alt, style: bilgiStili.copyWith(fontSize: 11.5)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      );
}

class _Sayfa extends StatelessWidget {
  final Oyun o;
  final String baslik, alt;
  final List<Widget> Function() icerik;
  const _Sayfa(this.o, this.baslik, this.alt, this.icerik);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: zemin,
        body: Arkaplan(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: o,
              builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(baslik, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text(alt, style: bilgiStili),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                ...icerik(),
              ]),
            ),
          ),
        ),
      );
}

/// Bankaların kredi türü teklifleri ve mevcut krediler (yapılandırma).
class BankalarSayfasi extends StatelessWidget {
  final Oyun o;
  const BankalarSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => _Sayfa(o, 'Bankalar', 'Kredi notun ${o.banka.krediNotu} (${o.banka.notAdi}) • yöneldiği ${o.krediNotuHedef}', () {
        final b = o.banka;
        return [
          if (b.takipte(o.ay))
            Kutu(kenar: kirmizi, child: Text('Kredin takipte: ${b.takipBitis - o.ay} ay yeni kredi ve kart kullanımı yok.', style: const TextStyle(color: kirmizi))),
          for (final t in KrediTuru.values)
            if (o.enYuksekDeger >= t.bilgi.acilis) ...[
              Bolum(t.bilgi.ad, alt: t.bilgi.aciklama),
              Kutu(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: Column(children: [
                  for (var i = 0; i < bankaKurumlari.length; i++) _teklif(context, o.krediTeklifi(i, t)),
                ]),
              ),
            ],
          const Bolum('Kredilerim'),
          if (b.krediler.isEmpty) const Text('Açık kredin yok.', style: bilgiStili),
          for (final k in b.krediler) ...[_kredi(context, k), const SizedBox(height: 8)],
          const SizedBox(height: 6),
          for (final x in bankaKurumlari) Text('${x.kisa}: ${x.ad}. ${x.aciklama}', style: bilgiStili.copyWith(fontSize: 11)),
        ];
      });

  Widget _teklif(BuildContext context, KrediTeklifi t) {
    final k = bankaKurumlari[t.banka];
    return InkWell(
      onTap: t.uygun ? () => alttanAc(context, (_) => KrediFormu(o, tur: t.tur, banka: t.banka)) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          SizedBox(width: 44, child: Text(k.kisa, style: const TextStyle(fontWeight: FontWeight.w800))),
          Expanded(child: Text(t.uygun ? 'limit ${tl(t.limit)}' : t.sorun!, style: bilgiStili.copyWith(fontSize: 11.5, color: t.uygun ? soluk : kirmizi))),
          Text(yuzde(t.faiz), style: TextStyle(fontWeight: FontWeight.w800, color: t.uygun ? yazi1 : soluk, fontFeatures: rakam)),
        ]),
      ),
    );
  }

  Widget _kredi(BuildContext context, Kredi k) => Kutu(
        kenar: k.gecikme > 0 ? kirmizi : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${k.kurum.kisa} • ${k.tur.bilgi.ad}', style: baslikStili.copyWith(fontSize: 14))),
            if (k.gecikme > 0) Cip('${k.gecikme} gecikme', renk: kirmizi),
            if (k.yapilandi) const Cip('Yapılandırıldı', renk: altin),
          ]),
          Satir('Kalan', tl(k.kalan), kalin: true),
          Satir('Taksit', '${tl(k.taksit)} • ${k.kalanAy}/${k.vade} kaldı'),
          Satir('Faiz', yuzde(k.faiz)),
          // Bu ayın taksidi elle ödendiyse sıradaki çekim bir ay sonraya kalır.
          Satir('Otomatik çekim', '${sureYazi(aySuresi - o.aydaGecen + (k.odenenAy == o.ay ? aySuresi : 0))} sonra', kalin: true),
          if (k.odenenAy != o.ay && o.para < k.taksit)
            Text('Elle ödemek için kasada ${tl(k.taksit - o.para)} eksik.', style: const TextStyle(color: kirmizi, fontSize: 12)),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (!k.yapilandi)
              TextButton(
                onPressed: () async {
                  final ek = await showDialog<int>(
                    context: context,
                    builder: (c) => SimpleDialog(title: const Text('Yeniden yapılandır'), children: [
                      const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 24),
                          child: Text('Kalan borca %1 ücret eklenir, faiz 2 puan artar, kredi notu 25 düşer. Gecikme sıfırlanır.', style: TextStyle(color: soluk))),
                      for (final x in const [6, 12, 24]) SimpleDialogOption(onPressed: () => Navigator.pop(c, x), child: Text('Vadeyi $x ay uzat')),
                    ]),
                  );
                  if (ek != null) o.krediYapilandir(k, ek);
                },
                child: const Text('Yapılandır'),
              ),
            TextButton(
              onPressed: k.odenenAy == o.ay || o.para < k.taksit
                  ? null
                  : () {
                      if (o.krediTaksitiOde(k)) {
                        bildir(context, 'Taksit ödendi: ${tl(k.taksit)}', ikon: Icons.check_circle_rounded, renk: yesil);
                      }
                    },
              child: Text(k.odenenAy == o.ay ? 'Bu ay ödendi' : (k.gecikme > 0 ? 'Gecikmiş taksiti öde' : 'Taksit öde')),
            ),
            TextButton(onPressed: o.para >= o.banka.kapatmaTutari(k) ? () => o.krediKapat(k) : null, child: Text('Kapat (${tl(o.banka.kapatmaTutari(k))})')),
          ]),
        ]),
      );
}

/// Vadeli mevduat, döviz, altın ve tahvil.
class YatirimAraclariSayfasi extends StatelessWidget {
  final Oyun o;
  const YatirimAraclariSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => _Sayfa(o, 'Yatırım araçları', 'Oyun içi sanal araçlar • kur: döviz fonu', () {
        final b = o.banka;
        final kasa = max(0.0, o.para).floorToDouble();
        return [
          Bolum('Vadeli mevduat', alt: 'Vade sonunda anapara + net faiz kasaya • erken bozmada faiz yanar'),
          Kutu(
            child: Column(children: [
              for (final g in vadeliVadeler.keys)
                Row(children: [
                  SizedBox(width: 64, child: Text('$g dk', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Expanded(
                    child: Wrap(alignment: WrapAlignment.end, children: [
                  for (final i in [0, 1, 4])
                      TextButton(
                        onPressed: kasa >= 1000 && b.vadeliler.length < enCokVadeli
                            ? () => alttanAc(
                                context,
                                (_) => TutarFormu(
                                    baslik: '${bankaKurumlari[i].kisa} $g dk vadeli',
                                    alt: 'Yıllık ${yuzde(o.vadeliFaizi(i, g))} brüt • %15 stopaj',
                                    buton: 'HESAP AÇ',
                                    enCok: kasa,
                                    bilgi: (t) => 'Vade sonunda net ${tl(t * o.vadeliFaizi(i, g) * g / 360 * (1 - Banka.mevduatStopaji))} faiz',
                                    onay: (t) => o.vadeliAc(i, t, g)))
                            : null,
                        child: Text('${bankaKurumlari[i].kisa} ${yuzde(o.vadeliFaizi(i, g))}'),
                      ),
                    ]),
                  ),
                ]),
              for (final v in b.vadeliler) ...[
                const Divider(height: 14),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${bankaKurumlari[v.banka].kisa} • ${tl(v.tutar)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${yuzde(v.faiz)} • ${max(0, v.bitis - o.bugun)} dk kaldı • net faiz ${tl(v.netFaiz)}', style: bilgiStili.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                  TextButton(onPressed: () => o.vadeliBoz(v), child: const Text('Boz')),
                ]),
              ],
            ]),
          ),
          Bolum('Döviz', alt: 'Makas %1 • dolar yıllık %2, euro %1,5 faiz'),
          for (final i in [0, 1]) ...[
            Kutu(
              child: Column(children: [
                Baslik(Icons.currency_exchange_rounded, i == 0 ? 'Dolar hesabı' : 'Euro hesabı',
                    renk: altin, alt: 'Kur ${tlKurus(o.dovizKuru(i))}', sag: Text('${b.doviz[i].toStringAsFixed(2)} ${i == 0 ? 'USD' : 'EUR'}', style: const TextStyle(fontWeight: FontWeight.w800))),
                if (b.doviz[i] > 0) Satir('TL değeri', tl(b.doviz[i] * o.dovizKuru(i)), alt: 'maliyet ${tl(b.dovizMaliyet[i])}'),
                Row(children: [
                  Expanded(
                    child: TextButton(
                        onPressed: kasa >= 100
                            ? () => alttanAc(context,
                                (_) => TutarFormu(baslik: i == 0 ? 'Dolar al' : 'Euro al', alt: 'Alış kuru ${tlKurus(o.dovizKuru(i) * (1 + dovizMakasi))}', buton: 'AL', enCok: kasa, onay: (t) => o.dovizAl(i, t)))
                            : null,
                        child: const Text('Al')),
                  ),
                  Expanded(
                    child: TextButton(
                        onPressed: b.doviz[i] > 0
                            ? () => alttanAc(
                                context,
                                (_) => TutarFormu(
                                    baslik: i == 0 ? 'Dolar sat' : 'Euro sat',
                                    alt: 'Satış kuru ${tlKurus(o.dovizKuru(i) * (1 - dovizMakasi))}',
                                    buton: 'SAT',
                                    enCok: b.doviz[i],
                                    etiket: (v) => v.toStringAsFixed(2),
                                    onay: (v) => o.dovizSat(i, v) > 0))
                            : null,
                        child: const Text('Sat')),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          Bolum('Altın', alt: 'Gram fiyatı altın fonuna bağlı • makas %1,5'),
          Kutu(
            child: Column(children: [
              Baslik(Icons.workspace_premium_rounded, 'Altın hesabı',
                  renk: altin, alt: 'Gram ${tlKurus(o.altinGramFiyati)}', sag: Text('${b.altinGram.toStringAsFixed(2)} gr', style: const TextStyle(fontWeight: FontWeight.w800))),
              if (b.altinGram > 0) Satir('TL değeri', tl(o.altinDegeri), alt: 'maliyet ${tl(b.altinMaliyet)}'),
              Row(children: [
                Expanded(
                  child: TextButton(
                      onPressed: kasa >= 100
                          ? () => alttanAc(context, (_) => TutarFormu(baslik: 'Altın al', alt: 'Gram ${tlKurus(o.altinGramFiyati * (1 + altinMakasi))}', buton: 'AL', enCok: kasa, onay: o.altinAl))
                          : null,
                      child: const Text('Al')),
                ),
                Expanded(
                  child: TextButton(
                      onPressed: b.altinGram > 0
                          ? () => alttanAc(
                              context,
                              (_) => TutarFormu(
                                  baslik: 'Altın sat',
                                  alt: 'Gram ${tlKurus(o.altinGramFiyati * (1 - altinMakasi))}',
                                  buton: 'SAT',
                                  enCok: b.altinGram,
                                  etiket: (v) => '${v.toStringAsFixed(2)} gr',
                                  onay: (v) => o.altinSat(v) > 0))
                          : null,
                      child: const Text('Sat')),
                ),
              ]),
            ]),
          ),
          Bolum('Tahvil ve bono', alt: 'Kupon alış gününe sabit • faiz yükselirse değeri düşer • kazançtan %10 stopaj'),
          Kutu(
            child: Column(children: [
              for (final g in tahvilVadeleri.keys)
                Row(children: [
                  Expanded(child: Text(g < 360 ? '$g dk bono' : '${g ~/ 360} yıl tahvil', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(yuzde(o.tahvilFaizi(g)), style: const TextStyle(fontFeatures: rakam)),
                  TextButton(
                    onPressed: kasa >= 1000 && b.tahviller.length < enCokTahvil
                        ? () => alttanAc(
                            context,
                            (_) => TutarFormu(
                                baslik: 'Tahvil al',
                                alt: '$g dk • kupon ${yuzde(o.tahvilFaizi(g))}',
                                buton: 'AL',
                                enCok: kasa,
                                bilgi: (t) => 'Vadede ${tl(t * (1 + o.tahvilFaizi(g) * g / 360))} (stopaj öncesi)',
                                onay: (t) => o.tahvilAl(g, t)))
                        : null,
                    child: const Text('Al'),
                  ),
                ]),
              for (final t in b.tahviller) ...[
                const Divider(height: 14),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${tl(t.nominal)} • kupon ${yuzde(t.kupon)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('Değer ${tl(o.tahvilDegeri(t))} • ${max(0, t.bitis - o.bugun)} dk kaldı', style: bilgiStili.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                  TextButton(onPressed: () => o.tahvilSat(t), child: const Text('Sat')),
                ]),
              ],
            ]),
          ),
        ];
      });
}
