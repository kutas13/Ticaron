// G08: Ekonomi haberleri ekranı. Aktif ve geçmiş haberler, etkilenen ürün/sektör/il etiketleri, kalan süre,
// birleşik etki özeti ve olasılıklı öngörü (ön haber). Finans sekmesindeki Haberler bölümünden açılır.
import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';

/// Haber ekranının üstündeki kurgusal uyarı.
const haberUyarisi =
    'Buradaki haberlerin hepsi KURGUSAL oyun içi olaylardır. Gerçek kişi, kurum, fiyat ya da rakamları anlatmaz; '
    '"Merkez Bankası" gibi adlar oyun içi kurumlardır. Küresel haberler tarihten üretilir: bütün oyuncular aynı haberi aynı oyun gününde yaşar.';

class HaberlerSayfasi extends StatelessWidget {
  final Oyun o;
  const HaberlerSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final aktif = [...o.olaylar]..sort((a, b) => (b.tip.kuresel ? 1 : 0).compareTo(a.tip.kuresel ? 1 : 0));
    final ongoru = ongoruler(o.bugun);
    return Column(children: [
      const SayfaBasligi('Ekonomi haberleri', alt: 'Oyun içi kurgusal olaylar ve öngörü', sol: Icon(Icons.newspaper_rounded, color: turuncu, size: 30)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Kutu(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: mavi),
              const SizedBox(width: 10),
              Expanded(child: Text(haberUyarisi, style: bilgiStili.copyWith(fontSize: 12, height: 1.4))),
            ]),
          ),
          const Bolum('Şu anki etki özeti', alt: 'Aktif haberlerin toplam etkisi'),
          _ozet(),
          Bolum('Aktif haberler', alt: aktif.isEmpty ? null : '${aktif.length} olay sürüyor'),
          if (aktif.isEmpty)
            Kutu(child: Text('Şu anda etkisi süren bir haber yok. Ön haberlere bakıp bir sonraki dönem için hazırlanabilirsin.', style: bilgiStili))
          else
            for (final x in aktif) Padding(padding: const EdgeInsets.only(bottom: 10), child: _olayKarti(x)),
          const Bolum('Öngörü (ön haber)', alt: 'Kesin değil: olasılıklı ipuçları'),
          if (ongoru.isEmpty)
            Kutu(child: Text('Önümüzdeki dönem için belirgin bir sinyal yok.', style: bilgiStili))
          else
            for (final x in ongoru) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ongoruKarti(x)),
          Text(
            'Olasılıklar kesin değildir: güçlü sinyaller bazen gerçekleşmez, zayıf sinyaller bazen gerçekleşir. Kararlarını riskini dağıtarak ver.',
            style: bilgiStili.copyWith(fontSize: 11.5),
          ),
          const Bolum('Haber geçmişi', alt: 'Son ${o.haberGecmisi.length} kayıt (en çok $haberGecmisSiniri)'),
          if (o.haberGecmisi.isEmpty)
            Kutu(child: Text('Henüz kayıtlı haber yok.', style: bilgiStili))
          else
            Kutu(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Column(children: [for (final h in o.haberGecmisi.take(30)) _gecmisSatiri(h)]),
            ),
        ]),
      ),
    ]);
  }

  Widget _ozet() {
    final e = o.haberEtkisi;
    String yz(double c) => '${c >= 1 ? '+' : '-'}${yuzde((c - 1).abs())}';
    final nk = o.nakliyeEtkisi;
    final satirlar = <Widget>[
      if ((e.maas - 1).abs() > 0.002) Satir('Maaş giderleri', yz(e.maas), renk: e.maas > 1 ? kirmizi : yesil),
      if ((e.kira - 1).abs() > 0.002) Satir('Kiralar (ülke geneli)', yz(e.kira), renk: e.kira > 1 ? kirmizi : yesil),
      for (final k in e.ilKira.entries) Satir('Kira • ${ilBul(k.key).ad}', yz(k.value), renk: k.value > 1 ? kirmizi : yesil),
      if ((e.elektrik - 1).abs() > 0.002) Satir('Elektrik giderleri', yz(e.elektrik), renk: e.elektrik > 1 ? kirmizi : yesil),
      if (e.faiz.abs() > 0.0005) Satir('Faizler', '${e.faiz > 0 ? '+' : '-'}${(e.faiz.abs() * 100).toStringAsFixed(1).replaceAll('.', ',')} puan', renk: e.faiz > 0 ? kirmizi : yesil),
      if (e.enflasyon.abs() > 0.0005) Satir('Yıllık enflasyon', '+${(e.enflasyon * 100).toStringAsFixed(1).replaceAll('.', ',')} puan', renk: kirmizi),
      if ((nk - 1).abs() > 0.002) Satir('Nakliye ücretleri', yz(nk), renk: nk > 1 ? kirmizi : yesil),
      if ((e.mulk - 1).abs() > 0.002) Satir('Gayrimenkul fiyatı', yz(e.mulk), renk: turuncu),
      for (final k in e.ilEndeks.entries.take(8))
        Satir('İl ekonomisi • ${ilBul(k.key).ad}', yz(k.value), renk: k.value > 1 ? yesil : kirmizi),
      for (final k in e.kurulum.entries.take(8)) Satir('Fabrika kurulumu • ${ilBul(k.key).ad}', yz(k.value), renk: k.value < 1 ? yesil : kirmizi),
    ];
    return Kutu(
      child: satirlar.isEmpty
          ? Text('Maliyet ve faiz kalemleri şu an normal seviyede.', style: bilgiStili)
          : Column(children: satirlar),
    );
  }

  Widget _olayKarti(Olay x) {
    final t = x.tip;
    final sure = (x.bitis - x.baslangic).clamp(1, 1 << 30);
    final kalan = (x.bitis - o.bugun).clamp(0, 1 << 30);
    final etki = (x.guc * x.siddet * 100).round();
    final etiketler = olayEtiketleri(x).take(8).toList();
    final etkilenen = o.olaydanEtkilenenSube(x);
    return Kutu(
      kenar: t.kuresel ? turuncu.withValues(alpha: 0.4) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t.ikon, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(child: Text(x.baslik, style: baslikStili.copyWith(fontSize: 15))),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Cip(t.kuresel ? 'Kurgusal oyun içi haber' : (t.takvim ? 'Takvim olayı' : 'Rastgele olay'), renk: t.kuresel ? turuncu : mavi),
          Cip('${sureYazi(kalan * gunSuresi)} kaldı', renk: altin, ikon: Icons.schedule_rounded),
          if (t.kuresel) Cip('Etki %$etki', renk: etki >= 70 ? kirmizi : mor),
        ]),
        const SizedBox(height: 8),
        Text(t.aciklama, style: const TextStyle(fontSize: 12.5, height: 1.35)),
        const SizedBox(height: 8),
        Ilerleme(1 - kalan / sure, renk: turuncu, kalinlik: 5),
        if (etiketler.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 5, runSpacing: 5, children: [for (final e in etiketler) Cip(e, renk: soluk)]),
        ],
        for (final l in etkiOzeti(x).take(6)) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• $l', style: bilgiStili.copyWith(fontSize: 11.5))),
        if (etkilenen > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('$etkilenen dükkânın doğrudan etkileniyor.', style: bilgiStili.copyWith(fontSize: 11.5, color: altin)),
          ),
      ]),
    );
  }

  Widget _ongoruKarti(Ongoru g) {
    final t = g.tip;
    final onizleme = Olay(g.tipId, g.enErken, g.enGec + 20, il: null);
    final etki = etkiOzeti(onizleme).take(3).toList();
    final yakin = (g.enErken - o.bugun) * gunSuresi, uzak = (g.enGec - o.bugun) * gunSuresi;
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t.ikon, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(child: Text('Olası: ${t.ad.toLowerCase()}', style: baslikStili.copyWith(fontSize: 14))),
          Text('%${g.olasilik}', style: TextStyle(fontWeight: FontWeight.w800, color: g.olasilik >= 60 ? turuncu : soluk, fontSize: 15)),
        ]),
        const SizedBox(height: 6),
        Ilerleme(g.olasilik / 100, renk: g.olasilik >= 60 ? turuncu : mavi, kalinlik: 5),
        const SizedBox(height: 6),
        Text(t.ipucu, style: const TextStyle(fontSize: 12.5, height: 1.35)),
        const SizedBox(height: 4),
        Text('Beklenen zaman: ${sureYazi(yakin)} - ${sureYazi(uzak)} içinde', style: bilgiStili.copyWith(fontSize: 11.5)),
        if (g.bolge != null || g.sektor != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 5, children: [
              if (g.bolge != null) Cip('${g.bolge} bölgesi', renk: mavi),
              if (g.sektor != null) Cip(g.sektor!, renk: mor),
            ]),
          ),
        for (final l in etki) Padding(padding: const EdgeInsets.only(top: 3), child: Text('Olursa: $l', style: bilgiStili.copyWith(fontSize: 11.5))),
      ]),
    );
  }

  Widget _gecmisSatiri(HaberKaydi h) {
    final surer = h.tur == 0 && o.olaylar.any((x) => x.id == h.tipId && x.baslangic == h.gun);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(h.tip?.ikon ?? '🏚️', style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h.baslik, style: const TextStyle(fontSize: 12.5, height: 1.35)),
            Text(
              '${Tarih.gunden(h.gun)}${h.tur == 1 ? ' • gerçek oyuncu verisi' : ' • oyun içi haber • ${surer ? 'etkisi sürüyor' : 'sona erdi'}'}',
              style: bilgiStili.copyWith(fontSize: 10.5),
            ),
          ]),
        ),
      ]),
    );
  }
}
