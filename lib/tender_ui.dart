// G10: İhaleler ve ticari sözleşmeler ekranları. Lojistik sekmesinden açılır; şirket değeri 1,5 Mn'ye ulaşmayan
// oyuncuya görünmez (kademeli açılış). Alıcı kurumlar kurgusaldır ("oyun içi"); yarışılan başka şirket yoktur,
// sonuç sabit puan eşiğine bağlıdır.
import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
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

String _fiyat(double v) => v >= 1000 ? tl(v) : '₺${v.toStringAsFixed(2).replaceAll('.', ',')}';

double? _oku(String s) {
  var t = s.trim().replaceAll(' ', '').replaceAll('₺', '');
  if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
  return double.tryParse(t);
}

IconData _ikon(IhaleTuru t) => switch (t) {
      IhaleTuru.mal => Icons.inventory_2_rounded,
      IhaleTuru.filo => Icons.local_shipping_rounded,
      IhaleTuru.yemek => Icons.restaurant_rounded,
      IhaleTuru.insaat => Icons.apartment_rounded,
    };

String _yetenek(IhaleTuru t) => switch (t) {
      IhaleTuru.mal => 'Stok ve üretim',
      IhaleTuru.filo => 'Filo kapasitesi',
      IhaleTuru.yemek => 'Mutfak kapasitesi',
      IhaleTuru.insaat => 'İnşaat kapasitesi',
    };

/// Lojistik sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class IhaleGirisi extends StatelessWidget {
  final Oyun o;
  const IhaleGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.ihaleAcik) return const SizedBox.shrink();
    final d = o.ihaleDurumu;
    final yeni = !d.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => IhaleSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: yeni ? altin : null,
          child: Row(children: [
            const Icon(Icons.gavel_rounded, color: altin, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('İhaleler', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  yeni
                      ? 'Yeni: kurumlara fiyat teklifi ver, sözleşme kazan'
                      : '${acikIhaleler(o.bugun).length} açık • ${d.sozlesmeler.length} sözleşme • itibar ${d.itibar.round()}',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (yeni) const Cip('Yeni', renk: altin),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class IhaleSayfasi extends StatefulWidget {
  final Oyun o;
  const IhaleSayfasi(this.o, {super.key});

  @override
  State<IhaleSayfasi> createState() => _IhaleSayfasiState();
}

class _IhaleSayfasiState extends State<IhaleSayfasi> {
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
              final d = o.ihaleDurumu;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('İhaleler', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Kurum ve şirketlere fiyat teklifi (oyun içi, kurgusal)', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!d.tanitildi) ...[const SizedBox(height: 8), _tanitim(d)],
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Gosterge('İtibar', '${d.itibar.round()}/100', Icons.verified_rounded, d.itibar >= 50 ? yesil : (d.itibar >= 25 ? altin : kirmizi), alt: 'kredi notun ${o.banka.krediNotu}')),
                  const SizedBox(width: 8),
                  Expanded(child: Gosterge('Teslimat', '${d.tamam}/${d.tamam + d.basarisiz}', Icons.task_alt_rounded, mavi, alt: 'zamanında')),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  for (final (i, ad) in const ['Açık ihaleler', 'Sözleşmelerim', 'Geçmiş'].indexed)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                        child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: altin),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                ...switch (sekme) {
                  0 => _acik(o),
                  1 => _sozlesmeler(o),
                  _ => _gecmis(o),
                },
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(IhaleDurumu d) => Kutu(
        kenar: altin,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: altin),
          const SizedBox(height: 8),
          const Text(
            '1) Açık ihalelerden birini seç, birim fiyat teklif et (önerilen fiyat hazır).\n'
            '2) Kapanışta sonuç fiyata, güvenilirliğine (itibar + kredi notu), kapasitene (stok, üretim, filo, mutfak, inşaat) '
            've teslimat geçmişine göre sabit bir puanla belirlenir.\n'
            '3) Kazanırsan teslim et: mal gerçek stoktan düşer. Zamanında bitirirsen gelir ve itibar, bitirmezsen ceza ve itibar kaybı.\n'
            'Alıcılar kurgusaldır; yarıştığın başka şirket yoktur.',
            style: TextStyle(color: yazi2, fontSize: 12.5, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => setState(() => d.tanitildi = true), child: const Text('Anladım')),
          ),
        ]),
      );

  List<Widget> _acik(Oyun o) {
    final l = acikIhaleler(o.bugun);
    if (l.isEmpty) return [const Kutu(child: Text('Şu an açık ihale yok; yenileri birkaç dakikada bir açılır.', style: bilgiStili))];
    return [
      for (final i in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _IhaleKarti(o, i, onTap: () => alttanAc(context, (_) => IhaleTeklifSayfasi(o, i))),
        ),
    ];
  }

  List<Widget> _sozlesmeler(Oyun o) {
    final d = o.ihaleDurumu;
    final bekleyen = [for (final e in d.teklifler.entries) if (ihaleBul(e.key) != null) (ihaleBul(e.key)!, e.value)];
    if (d.sozlesmeler.isEmpty && bekleyen.isEmpty) {
      return [const Kutu(child: Text('Henüz sözleşmen ya da bekleyen teklifin yok.', style: bilgiStili))];
    }
    return [
      if (bekleyen.isNotEmpty) const Bolum('Sonuç bekleyen teklifler'),
      for (final (i, f) in bekleyen)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _IhaleKarti(o, i, teklif: f, onTap: () => alttanAc(context, (_) => IhaleTeklifSayfasi(o, i))),
        ),
      if (d.sozlesmeler.isNotEmpty) const Bolum('Yürüyen sözleşmeler'),
      for (final c in d.sozlesmeler) Padding(padding: const EdgeInsets.only(bottom: 8), child: _SozlesmeKarti(o, c)),
    ];
  }

  List<Widget> _gecmis(Oyun o) {
    final g = o.ihaleDurumu.gecmis.reversed.toList();
    if (g.isEmpty) return [const Kutu(child: Text('Tamamlanan sözleşme yok.', style: bilgiStili))];
    return [
      for (final k in g)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(k.zamaninda ? Icons.check_circle_rounded : Icons.error_rounded, color: k.zamaninda ? yesil : kirmizi, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ihaleBul(k.id)?.baslik ?? 'İhale', style: baslikStili.copyWith(fontSize: 13)),
                  Text('Gün ${k.bitis} • gelir ${tl(k.gelir)} • ${k.zamaninda ? 'net' : 'ceza dahil net'} ${tl(k.net)}', style: bilgiStili.copyWith(fontSize: 11.5)),
                ]),
              ),
            ]),
          ),
        ),
    ];
  }
}

class _IhaleKarti extends StatelessWidget {
  final Oyun o;
  final Ihale i;
  final double? teklif;
  final VoidCallback onTap;
  const _IhaleKarti(this.o, this.i, {this.teklif, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final kap = o.ihaleKapasiteOrani(i);
    final verilen = teklif ?? o.ihaleDurumu.teklifler[i.id];
    final kalanGun = i.kapanis - o.bugun;
    return GestureDetector(
      onTap: onTap,
      child: Kutu(
        padding: const EdgeInsets.all(12),
        kenar: verilen != null ? altin : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(_ikon(i.tur), color: altin, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(i.baslik, style: baslikStili.copyWith(fontSize: 14))),
            Cip(i.kamu ? 'Kamu' : 'Özel', renk: i.kamu ? mavi : turuncu),
          ]),
          const SizedBox(height: 4),
          Text('${i.alici} (oyun içi) • ${i.sure} dk • ${kalanGun <= 0 ? 'bugün kapanıyor' : '$kalanGun dk sonra kapanır'}', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Piyasa ${_fiyat(o.ihaleReferans(i))}/${i.birim}', style: bilgiStili.copyWith(fontSize: 11.5))),
            Text('${_yetenek(i.tur)} %${(kap * 100).round()}', style: TextStyle(color: kap >= 1 ? yesil : (kap >= ihaleEnAzKapasite ? altin : kirmizi), fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Ilerleme(kap, renk: kap >= 1 ? yesil : (kap >= ihaleEnAzKapasite ? altin : kirmizi), kalinlik: 5),
          if (verilen != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('Teklifin: ${_fiyat(verilen)}/${i.birim} • sonuç kapanışta', style: const TextStyle(color: altin, fontSize: 12, fontWeight: FontWeight.w700))),
        ]),
      ),
    );
  }
}

class IhaleTeklifSayfasi extends StatefulWidget {
  final Oyun o;
  final Ihale i;
  const IhaleTeklifSayfasi(this.o, this.i, {super.key});

  @override
  State<IhaleTeklifSayfasi> createState() => _IhaleTeklifSayfasiState();
}

class _IhaleTeklifSayfasiState extends State<IhaleTeklifSayfasi> {
  late final TextEditingController _c;
  late double fiyat;

  @override
  void initState() {
    super.initState();
    fiyat = widget.o.ihaleDurumu.teklifler[widget.i.id] ?? widget.o.ihaleVarsayilanTeklif(widget.i);
    _c = TextEditingController(text: fiyat.toStringAsFixed(2).replaceAll('.', ','));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ver() {
    final hata = widget.o.ihaleTeklifVer(widget.i.id, fiyat);
    if (hata != null) {
      bildir(context, hata, ikon: Icons.error_rounded, renk: kirmizi);
      return;
    }
    Navigator.of(context).pop();
    bildir(context, 'Teklif verildi. Sonuç kapanış gününde belli olur.', ikon: Icons.check_circle_rounded, renk: yesil);
  }

  Widget _puan(String ad, double v, double agirlik) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          SizedBox(width: 150, child: Text('$ad (%${(agirlik * 100).round()})', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5))),
          Expanded(child: Ilerleme(v / 100, renk: v >= 60 ? yesil : (v >= 35 ? altin : kirmizi), kalinlik: 6)),
          SizedBox(width: 38, child: Text('${v.round()}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final o = widget.o, i = widget.i;
    final s = o.ihaleOnizleme(i, fiyat);
    final ref = o.ihaleReferans(i);
    final w = i.kamu ? const [0.40, 0.25, 0.20, 0.15] : const [0.35, 0.25, 0.25, 0.15];
    final mevcut = o.ihaleDurumu.teklifler.containsKey(i.id);
    final tutar = fiyat * i.miktar;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SayfaBasligi(i.baslik, alt: '${i.alici} (oyun içi, kurgusal) • ${i.kamu ? 'kamu' : 'özel'} ihalesi', sol: Simge(_ikon(i.tur), renk: altin, boyut: 44)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kutu(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Satir('İş', '${_sayi(i.miktar)} ${i.birim}'),
                Satir('Teslim süresi', '${i.sure} dk'),
                Satir('Piyasa fiyatı', '${_fiyat(ref)}/${i.birim}'),
                Satir('Alıcı bütçe tavanı', '${_fiyat(ref * i.butceCarpani)}/${i.birim}'),
                Satir('Sözleşme tutarı (KDV hariç)', tl(tutar), renk: altin, kalin: true),
              ]),
            ),
            const SizedBox(height: 10),
            Kutu(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Önerilen teklif: ${_fiyat(o.ihaleVarsayilanTeklif(i))}/${i.birim}', style: baslikStili.copyWith(fontSize: 14)),
                const SizedBox(height: 8),
                _puan('Fiyat', s.fiyat, w[0]),
                _puan('Güvenilirlik', s.guven, w[1]),
                _puan(_yetenek(i.tur), s.kapasite, w[2]),
                _puan('Teslimat geçmişi', s.gecmis, w[3]),
                const Divider(color: cizgi),
                Row(children: [
                  Expanded(child: Text('Toplam ${s.toplam.round()} / eşik ${s.esik.round()}', style: const TextStyle(fontWeight: FontWeight.w800))),
                  Cip(!s.girdi ? 'Elenir' : (s.kazandi ? 'Kazanırsın' : 'Eşik altı'), renk: !s.girdi ? kirmizi : (s.kazandi ? yesil : altin)),
                ]),
                if (s.red != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.red!, style: const TextStyle(color: kirmizi, fontSize: 12))),
              ]),
            ),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Gelişmiş', style: TextStyle(fontSize: 13, color: soluk)),
                children: [
                  TextField(
                    controller: _c,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Birim fiyat (₺/${i.birim})'),
                    onChanged: (t) => setState(() => fiyat = _oku(t) ?? 0),
                  ),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, children: [
                    for (final (ad, k) in const [('Piyasa', 1.0), ('%10 üstü', 1.1), ('%10 altı', 0.9)])
                      SecimCipi(ad, secili: false, onTap: () {
                        final v = (ref * k * 100).round() / 100;
                        setState(() {
                          fiyat = v;
                          _c.text = v.toStringAsFixed(2).replaceAll('.', ',');
                        });
                      }),
                  ]),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(height: 6),
            OyunButonu(renk: altin, ikon: Icons.gavel_rounded, onTap: s.girdi ? _ver : null, child: Text(mevcut ? 'TEKLİFİ GÜNCELLE' : 'TEKLİF VER')),
            if (mevcut) ...[
              const SizedBox(height: 8),
              OyunButonu(
                  renk: kirmizi,
                  yukseklik: 44,
                  ikon: Icons.undo_rounded,
                  onTap: () {
                    o.ihaleTeklifGeri(i.id);
                    Navigator.of(context).pop();
                  },
                  child: const Text('TEKLİFİ GERİ ÇEK')),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _SozlesmeKarti extends StatelessWidget {
  final Oyun o;
  final IhaleSozlesmesi c;
  const _SozlesmeKarti(this.o, this.c);

  @override
  Widget build(BuildContext context) {
    final i = ihaleBul(c.id);
    if (i == null) return const SizedBox.shrink();
    final kalanGun = c.termin - o.bugun;
    final stok = i.tur == IhaleTuru.mal ? o.ihaleMalStogu(i.mal!) : 0.0;
    return Kutu(
      padding: const EdgeInsets.all(12),
      kenar: kalanGun < 0 ? kirmizi : (kalanGun <= 3 && !c.bitti ? turuncu : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_ikon(i.tur), color: altin, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(i.baslik, style: baslikStili.copyWith(fontSize: 14))),
          Cip('${_fiyat(c.birimFiyat)}/${i.birim}', renk: altin),
        ]),
        const SizedBox(height: 4),
        Text('${i.alici} (oyun içi) • termin ${kalanGun < 0 ? 'geçti' : '$kalanGun dk'}', style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 8),
        Ilerleme(c.oran, renk: yesil, kalinlik: 7),
        const SizedBox(height: 4),
        Text('${_sayi(c.ilerleme)} / ${_sayi(c.miktar)} ${i.birim} • tahsil ${tl(c.gelir)}', style: bilgiStili.copyWith(fontSize: 11.5)),
        if (i.tur == IhaleTuru.mal) ...[
          const SizedBox(height: 4),
          Text('Teslim edilecek ürün: ${malAdi(i.mal!)}${malMeslegi(i.mal!) == null ? '' : ' (${malMeslegi(i.mal!)} ürünü)'}', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 2),
          Text('Teslime hazır stok: ${_sayi(stok)} ${i.birim} (fabrika, depo ve şube rafı)${c.oto ? ' • her dakika kendiliğinden teslim' : ''}', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 8),
          OyunButonu(
            renk: yesil,
            yukseklik: 42,
            ikon: Icons.local_shipping_rounded,
            onTap: stok < 1 ? null : () {
              final n = o.ihaleTeslimEt(c);
              bildir(context, n > 0 ? '${_sayi(n)} ${i.birim} teslim edildi.' : 'Teslim edilecek stok yok.', ikon: Icons.check_circle_rounded, renk: n > 0 ? yesil : kirmizi);
            },
            child: const Text('ŞİMDİ TESLİM ET'),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Gelişmiş', style: TextStyle(fontSize: 13, color: soluk)),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Otomatik teslim', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Her dakika eldeki stoktan teslim eder', style: TextStyle(fontSize: 11.5, color: soluk)),
                  value: c.oto,
                  onChanged: (v) => o.ihaleOtoTeslim(c, v),
                ),
              ],
            ),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              switch (i.tur) {
                IhaleTuru.filo => 'Seferler filondan yürür (yakıt ve bakım Lojistik hesabında).',
                IhaleTuru.yemek => 'Porsiyonlar restoran mutfağından çıkar; malzeme gideri dakikalık işlenir.',
                _ => 'İnşaat müteahhit kapasitenle ilerler; malzeme ve işçilik gideri dakikalık işlenir.',
              },
              style: bilgiStili.copyWith(fontSize: 11.5),
            ),
          ),
      ]),
    );
  }
}
