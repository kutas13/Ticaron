// G16: İnternet mağazası ekranları. Lojistik sekmesinden açılır; 2 Mn şirket değeri ve bir depo olmayan oyuncuya
// görünmez (kademeli açılış). Satış depo stoğundan yapılır; 81 il için teslim süresi ve kargo ücreti hesaplanır.
import 'package:flutter/material.dart';

import 'data.dart';
import 'ecommerce.dart';
import 'economy.dart';
import 'factory.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';

class EticaretGirisi extends StatelessWidget {
  final Oyun o;
  const EticaretGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.eticaretAcik) return const SizedBox.shrink();
    final e = o.eMagaza;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EticaretSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: e.tanitildi ? null : mavi,
          child: Row(children: [
            const Icon(Icons.shopping_cart_rounded, color: mavi, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('İnternet mağazası', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  !e.acik
                      ? 'Yeni: depo stoğunu 81 ile sat'
                      : 'Dün ${e.dunSiparis} sipariş • puan ${e.puan.toStringAsFixed(1).replaceAll('.', ',')} • ${e.urunler.length} ürün',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (!e.tanitildi) const Cip('Yeni', renk: mavi),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class EticaretSayfasi extends StatefulWidget {
  final Oyun o;
  const EticaretSayfasi(this.o, {super.key});

  @override
  State<EticaretSayfasi> createState() => _EticaretSayfasiState();
}

class _EticaretSayfasiState extends State<EticaretSayfasi> {
  int sekme = 0;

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
              final e = o.eMagaza;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('İnternet mağazası', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Depodan 81 ile satış, kargo ve müşteri puanı', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!e.tanitildi) ...[const SizedBox(height: 8), _tanitim(o)],
                const SizedBox(height: 10),
                if (e.acik) ...[
                  Row(children: [
                    for (final (i, ad) in const ['Özet', 'Ürünler', 'Kargo ve reklam', 'Yorumlar'].indexed)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                          child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: mavi),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  ...switch (sekme) {
                    0 => _ozet(o),
                    1 => _urunler(o),
                    2 => _kargo(o),
                    _ => _yorumlar(o),
                  },
                ] else
                  ..._kurulum(o),
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(Oyun o) => Kutu(
        kenar: mavi,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: mavi),
          const SizedBox(height: 8),
          const Text(
            '1) Depodaki ürünleri listele ve fiyatlandır; mağaza dükkân raflarına dokunmaz, yalnız depo stoğundan satar.\n'
            '2) Siparişler 81 ilden gelir. Mal, stoğu olan en yakın depodan kargolanır; uzak ile geç teslim, yüksek kargo ve düşük puan demektir.\n'
            '3) Puan talebi, iade oranı ve pazaryeri komisyonunu etkiler. Reklam ve marka bilinirliği trafiği artırır.\n'
            'Her şey gelir tablona ve kasana işlenir; gelir ve gider tek yerden akar.',
            style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 12.5, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: o.eTanit, child: const Text('Anladım')),
          ),
        ]),
      );

  List<Widget> _kurulum(Oyun o) => [
        Kutu(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Baslik(Icons.storefront_rounded, 'Mağazayı aç', renk: mavi),
            const SizedBox(height: 8),
            Satir('Kurulum (site ve altyapı)', tl(o.eKurulumUcreti)),
            Satir('Depoların', '${o.depolar.length} adet'),
            Satir('Satılabilir ürün', '${o.eAdaylar().length} çeşit'),
            const SizedBox(height: 10),
            OyunButonu(
              renk: mavi,
              yukseklik: 48,
              ikon: Icons.shopping_cart_checkout_rounded,
              onTap: () {
                if (o.eMagazaAc()) {
                  bildir(context, 'İnternet mağazan açıldı.', ikon: Icons.check_circle_rounded, renk: yesil);
                } else {
                  bildir(context, 'Kasada yeterli para yok ya da depo gerekli.', ikon: Icons.error_rounded, renk: kirmizi);
                }
              },
              child: Text('MAĞAZAYI AÇ • ${tl(o.eKurulumUcreti)}'),
            ),
          ]),
        ),
      ];

  String _puan(double p) => p.toStringAsFixed(1).replaceAll('.', ',');

  List<Widget> _ozet(Oyun o) {
    final e = o.eMagaza;
    final stoklu = {for (final a in o.eAdaylar()) a.mal};
    final stoksuz = [for (final m in e.urunler.keys) if (!stoklu.contains(m)) m];
    final sirali = e.ilSiparis.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final enCok = sirali.isEmpty ? 1 : sirali.first.value;
    return [
      Row(children: [
        Expanded(child: Gosterge('Dün', '${e.dunSiparis} sipariş', Icons.local_shipping_rounded, mavi, alt: 'ciro ${tl(e.dunCiro)}')),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Müşteri puanı', _puan(e.puan), Icons.star_rounded, e.puan >= 4 ? yesil : (e.puan >= 3 ? altin : kirmizi), alt: '${e.yorum} değerlendirme')),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Gosterge('Bu ay kâr', isaretli(e.ayKar, tl), Icons.trending_up_rounded, e.ayKar >= 0 ? yesil : kirmizi, alt: '${e.aySiparis} sipariş')),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Teslim süresi', '${e.ortTeslim.toStringAsFixed(1).replaceAll('.', ',')} dk', Icons.schedule_rounded, e.ortTeslim <= 3 ? yesil : (e.ortTeslim <= 5 ? altin : kirmizi), alt: 'bu ay ortalama')),
      ]),
      if (o.eGecikmeEki > 0) ...[
        const SizedBox(height: 8),
        Kutu(kenar: turuncu, child: Text('Teslimat gecikmesi: kargolar ${o.eGecikmeEki.round()} dk geç ulaşıyor.', style: bilgiStili)),
      ],
      if (e.dunKacan > 0) ...[
        const SizedBox(height: 8),
        Kutu(
          kenar: kirmizi,
          child: Text('Dün ${e.dunKacan} sipariş karşılanamadı: depoda stok ya da paketleme kapasitesi yetmedi. Stok yenile ya da depo büyüt.', style: bilgiStili),
        ),
      ],
      if (stoksuz.isNotEmpty) ...[
        const SizedBox(height: 8),
        Kutu(kenar: altin, child: Text('${stoksuz.length} listelenen ürünün depo stoğu yok: ${stoksuz.take(3).map(malAdi).join(', ')}', style: bilgiStili)),
      ],
      const Bolum('En çok sipariş gelen iller', alt: 'Bu ay, 81 il'),
      Kutu(
        child: sirali.isEmpty
            ? const Text('Henüz sipariş yok. Ürün listele, stok bulundur, reklam ver.', style: bilgiStili)
            : Column(children: [
                for (final x in sirali.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(width: 92, child: Text(ilBul(x.key).ad, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Expanded(child: Ilerleme(x.value / enCok, renk: mavi, kalinlik: 6)),
                      const SizedBox(width: 8),
                      SizedBox(width: 44, child: Text('${x.value}', textAlign: TextAlign.right, style: bilgiStili)),
                    ]),
                  ),
              ]),
      ),
      const Bolum('Bu ayın hesabı'),
      Kutu(
        child: Column(children: [
          Satir('Net satış', tl(e.ayCiro)),
          Satir('Kargo gideri', tl(e.ayKargo), renk: kirmizi),
          Satir('Komisyon ve pos', tl(e.ayKomisyon), renk: kirmizi),
          Satir('Reklam', tl(e.ayReklam), renk: kirmizi),
          Satir('İade', '${e.ayIade} adet'),
          Satir('Toplam kâr (başlangıçtan)', isaretli(e.toplamKar, tl), renk: e.toplamKar >= 0 ? yesil : kirmizi, kalin: true),
        ]),
      ),
    ];
  }

  List<Widget> _urunler(Oyun o) {
    final e = o.eMagaza;
    final adaylar = {for (final a in o.eAdaylar()) a.mal: a};
    final listelenen = e.urunler.keys.toList();
    final eklenecek = [for (final a in adaylar.values) if (!e.urunler.containsKey(a.mal)) a];
    return [
      if (listelenen.isEmpty) const Kutu(child: Text('Listelenen ürün yok. Aşağıdan depodaki ürünlerden ekle.', style: bilgiStili)),
      for (final mal in listelenen) _UrunKarti(o, mal, adaylar[mal]),
      if (eklenecek.isNotEmpty) ...[
        Bolum('Depodaki ürünler', alt: 'En çok ${e.urunler.length}/$eUrunSiniri listelenir'),
        Kutu(
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in eklenecek.take(40))
              SecimCipi(
                '${a.ad} (${a.stok.floor()})',
                secili: false,
                onTap: () {
                  if (!o.eUrunListele(a.mal, true)) bildir(context, 'En çok $eUrunSiniri ürün listelenebilir.', ikon: Icons.error_rounded, renk: kirmizi);
                },
              ),
          ]),
        ),
      ],
    ];
  }

  List<Widget> _kargo(Oyun o) {
    final e = o.eMagaza;
    const ornekKm = 600.0;
    final oneri = o.eOnerilenReklam;
    return [
      const Bolum('Kargo firması', alt: 'Örnek: 600 km mesafe'),
      for (final f in kargoFirmalari)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => o.eKargoSec(f.id),
            child: Kutu(
              kenar: e.kargo == f.id ? mavi : null,
              child: Row(children: [
                Icon(e.kargo == f.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: e.kargo == f.id ? mavi : soluk),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.ad, style: baslikStili),
                    Text(
                      '${f.aciklama} • sipariş başı ${tl(kargoUcretiHesapla(ornekKm, f, o.endeks, anlasma: e.anlasmalar.contains(f.id)))} • ${teslimGunu(ornekKm, f)} dk',
                      style: bilgiStili,
                    ),
                  ]),
                ),
                if (e.anlasmalar.contains(f.id)) const Cip('Anlaşmalı', renk: yesil),
              ]),
            ),
          ),
        ),
      const Bolum('Müşteri seçenekleri'),
      Kutu(
        child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ücretsiz kargo'),
            subtitle: const Text('Talep +%12, puan +0,15; kargoyu sen ödersin', style: bilgiStili),
            value: e.ucretsizKargo,
            onChanged: (v) => o.eSecenekler(ucretsizKargo: v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kolay iade'),
            subtitle: const Text('Talep +%6, ama iade oranı %25 artar', style: bilgiStili),
            value: e.kolayIade,
            onChanged: (v) => o.eSecenekler(kolayIade: v),
          ),
        ]),
      ),
      Bolum('Reklam', alt: 'Marka bilinirliği ${o.turkiyeBilinirligi.round()}% (Pazarlama ile artar)'),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (ad, v) in [('Kapalı', 0.0), ('Önerilen ${tl(oneri)}', oneri), ('2x', oneri * 2), ('4x', oneri * 4)])
              SecimCipi(ad, secili: (e.reklam - v).abs() < 1, onTap: () => o.eMReklamAyarla(v), renk: mavi),
          ]),
          const SizedBox(height: 8),
          Text('Dakikalık bütçe ${tl(e.reklam)}. Getiri azalır: bütçeyi iki katlamak trafiği iki katlamaz.', style: bilgiStili),
        ]),
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Gelişmiş', style: baslikStili),
          children: [
            Kutu(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Satış kanalları', style: baslikStili),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kendi internet sitem'),
                  subtitle: const Text('Komisyon yok; trafik için marka ve reklam gerekir', style: bilgiStili),
                  value: e.kendiSite,
                  onChanged: (v) => o.eKanalAyarla(kendiSite: v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pazaryeri'),
                  subtitle: Text('Hazır trafik; komisyon ${yuzde(komisyonOrani(e.puan), basamak: 0)} (puan 4,5+ rozetle düşer)', style: bilgiStili),
                  value: e.pazaryeri,
                  onChanged: (v) => o.eKanalAyarla(pazaryeri: v),
                ),
                const Divider(),
                const Text('Kargo anlaşmaları (%20 indirim)', style: baslikStili),
                for (final f in kargoFirmalari)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(f.ad),
                    subtitle: Text('${tl(f.aylik * o.endeks)} / 30 dk', style: bilgiStili),
                    value: e.anlasmalar.contains(f.id),
                    onChanged: (_) => o.eAnlasmaDegistir(f.id),
                  ),
              ]),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _yorumlar(Oyun o) {
    final e = o.eMagaza;
    final iade = e.aySiparis > 0 ? e.ayIade / e.aySiparis : 0.0;
    return [
      Kutu(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_puan(e.puan), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            Yildizlar(e.puan, boyut: 22),
          ]),
          const SizedBox(height: 6),
          Text('${e.yorum} değerlendirme • bu ay iade ${yuzde(iade)} • pazaryeri komisyonu ${yuzde(komisyonOrani(e.puan), basamak: 0)}', style: bilgiStili),
        ]),
      ),
      const Bolum('Müşteri yorumları'),
      if (e.yorumlar.isEmpty) const Kutu(child: Text('Henüz yorum yok.', style: bilgiStili)),
      for (final (kod, yildiz) in e.yorumlar)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Yildizlar(yildiz.toDouble(), boyut: 14),
              const SizedBox(width: 10),
              Expanded(child: Text(yorumKodlari[kod].$1)),
            ]),
          ),
        ),
      const Bolum('Puan neye bağlı?'),
      const Kutu(
        child: Text(
          'Teslim süresi (3 dakikadan sonra düşer), fiyat (piyasanın üstü), kargo ücreti, iade oranı ve stoksuzluk puanı belirler. '
          'Hızlı kargo, yakın depo ve yeterli stok puanı yükseltir; yüksek puan talebi artırır ve komisyonu düşürür.',
          style: bilgiStili,
        ),
      ),
    ];
  }
}

class _UrunKarti extends StatelessWidget {
  final Oyun o;
  final String mal;
  final EAday? aday;
  const _UrunKarti(this.o, this.mal, this.aday);

  @override
  Widget build(BuildContext context) {
    final e = o.eMagaza;
    final carpan = e.urunler[mal] ?? 1.0;
    final fiyat = o.eFiyat(mal);
    final kdv = malKdv(mal);
    final maliyet = aday?.maliyet ?? 0;
    final kar = fiyat / (1 + kdv) - maliyet;
    final stok = aday?.stok ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Kutu(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 4),
        kenar: stok < 1 ? kirmizi : null,
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(malAdi(mal), style: baslikStili),
                Text(
                  stok < 1
                      ? 'Depoda stok yok'
                      : 'Depo stoğu ${stok.floor()} • fiyat ${tl(fiyat)} • adet kârı ${isaretli(kar, tl)}',
                  style: bilgiStili.copyWith(color: stok < 1 ? kirmizi : soluk),
                ),
              ]),
            ),
            IconButton(tooltip: 'Listeden kaldır', onPressed: () => o.eUrunListele(mal, false), icon: const Icon(Icons.close_rounded, color: soluk)),
          ]),
          Row(children: [
            const Text('Fiyat', style: bilgiStili),
            Expanded(child: Slider(value: carpan.clamp(0.7, 1.5), min: 0.7, max: 1.5, divisions: 16, onChanged: (v) => o.eFiyatAyarla(mal, v))),
            SizedBox(width: 52, child: Text('x${carpan.toStringAsFixed(2).replaceAll('.', ',')}', style: bilgiStili)),
          ]),
        ]),
      ),
    );
  }
}
