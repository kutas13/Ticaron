// Fabrika ekranları: Lojistik sekmesindeki "Fabrikalarım" bölümü, kurulum formu, fabrika sayfası,
// ham madde alımı ve ürün gönderme formları, haritadaki il kartı.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'factory_art.dart';
import 'game.dart';
import 'logistics_ui.dart' show tlKurus;
import 'onboarding.dart' show Plaka;
import 'parts.dart';
import 'staff_ui.dart';
import 'theme.dart';

const _etiket = TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1);
Widget _etiketYazi(String yazi) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(yazi, style: _etiket));

/// Miktar: büyükse binlik ayraçla, küçükse bir ondalıkla.
String miktarYazi(double a) {
  if (a >= 100) return tl(a).substring(1);
  final s = a.toStringAsFixed(a == a.roundToDouble() ? 0 : 1).replaceAll('.', ',');
  return s;
}

String malMiktari(String mal, double a) => '${miktarYazi(a)} ${malBirimi(mal)}';

IconData malIkonu(String mal) {
  final u = malUrunu(mal);
  if (u != null) {
    return switch (u.$1.sektor.ad) {
      'Tarım ve hayvancılık' => Icons.agriculture_rounded,
      'Yeme içme' => Icons.restaurant_rounded,
      'Perakende' => Icons.shopping_basket_rounded,
      'Sanayi ve zanaat' => Icons.handyman_rounded,
      'Otomotiv ve ulaşım' => Icons.directions_car_rounded,
      'İnşaat ve emlak' => Icons.construction_rounded,
      'Teknoloji' => Icons.devices_rounded,
      _ => Icons.category_rounded,
    };
  }
  return switch (mal) {
    'tohum' => Icons.spa_rounded,
    'yem' => Icons.grain_rounded,
    'pancar' => Icons.eco_rounded,
    'pamuk' => Icons.cloud_rounded,
    'un' => Icons.bakery_dining_rounded,
    'seker' => Icons.cookie_rounded,
    'ambalaj' => Icons.inventory_2_rounded,
    'kereste' => Icons.forest_rounded,
    'plastik' => Icons.bubble_chart_rounded,
    'kum' => Icons.landscape_rounded,
    'cip' => Icons.memory_rounded,
    'celik' => Icons.view_week_rounded,
    _ => Icons.category_rounded,
  };
}

/// Malın tam adı: dükkân ürünü ise hangi dükkânda satıldığıyla.
String malTamAdi(String mal) {
  final m = malMeslegi(mal);
  return m == null ? malAdi(mal) : '${malAdi(mal)} ($m)';
}

Color durumRengi(FabrikaDurumu d) => switch (d) {
      FabrikaDurumu.calisiyor => yesil,
      FabrikaDurumu.durduruldu => soluk,
      FabrikaDurumu.depoDolu => turuncu,
      _ => kirmizi,
    };

// --- Lojistik sekmesindeki bölüm ---

class FabrikalarBolumu extends StatelessWidget {
  final Oyun o;
  const FabrikalarBolumu(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final calisan = o.fabrikalar.where((f) => f.durum == FabrikaDurumu.calisiyor).length;
    final gider = o.fabrikalar.fold(0.0, (t, f) => t + o.fabrikaAylikGider(f));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Bolum('Fabrikalarım',
          alt: 'Ham maddeyi üret, işle; depona ve dükkânlarına gönder.',
          sag: TextButton.icon(
              onPressed: () => alttanAc(context, (_) => FabrikaKurFormu(o)), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Fabrika kur'))),
      if (o.fabrikalar.isEmpty)
        Kutu(
          kenar: turuncu,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Baslik(Icons.factory_rounded, 'Kendi malını üret', renk: turuncu),
            const SizedBox(height: 10),
            const Text(
              'Buğday tarlası → un fabrikası → ekmek fabrikası → depo → market. Her parti gerçek ham maddeyi stoktan düşer; '
              'ürünün maliyeti ham madde, işçilik, elektrik, bakım, kira ve amortismandan hesaplanır. '
              'Kendi zincirine üretmek toptancıdan almaktan ucuzdur, fazlasını toptancıya satarsın.',
              style: TextStyle(color: yazi2, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            if (!fabrikaTurleri.any(o.fabrikaTuruAcik))
              Kutu(
                kenar: turuncu,
                child: Row(children: [
                  const Icon(Icons.lock_outline_rounded, color: turuncu),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Fabrika kurmak için şirket değerin en az ${tl(fabrikaTurleri.map((t) => t.gerekenDeger).reduce(min))} olmalı. '
                        'Şu an ${tl(o.deger)}. İşletmelerini yükselt, yeni şube aç.',
                        style: const TextStyle(fontSize: 13, height: 1.35)),
                  ),
                ]),
              )
            else
              OyunButonu(renk: turuncu, ikon: Icons.factory_rounded, onTap: () => alttanAc(context, (_) => FabrikaKurFormu(o)), child: const Text('FABRİKA KUR')),
          ]),
        )
      else ...[
        Row(children: [
          Expanded(child: Gosterge('Fabrika', '${o.fabrikalar.length}/${o.fabrikaLimiti}', Icons.factory_rounded, turuncu, alt: asamalar[o.asama].ad)),
          const SizedBox(width: 10),
          Expanded(child: Gosterge('Üretimde', '$calisan', Icons.precision_manufacturing_rounded, yesil, alt: 'fabrika')),
          const SizedBox(width: 10),
          Expanded(child: Gosterge('30 dakikalık gider', tl(gider), Icons.receipt_long_rounded, kirmizi, alt: 'tam çalışırken')),
        ]),
        const SizedBox(height: 12),
        for (final f in o.fabrikalar) Padding(padding: const EdgeInsets.only(bottom: 10), child: FabrikaKarti(o, f)),
      ],
      if (o.fabrikaSevkleri.isNotEmpty) ...[
        const SizedBox(height: 4),
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.only(top: 6, bottom: 4), child: Text('FABRİKALARA GELEN MAL', style: _etiket)),
            for (final v in o.fabrikaSevkleri.take(12))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Icon(malIkonu(v.mal), color: turuncu, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${malMiktari(v.mal, v.adet)} ${malAdi(v.mal)} → ${o.fabrikaBul(v.hedef)?.ad ?? '?'}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 13)),
                      Text('${v.kaynak}${v.araclar.isEmpty ? '' : ' • ${v.araclar}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
                      const SizedBox(height: 5),
                      Ilerleme(v.ilerleme, renk: turuncu, kalinlik: 4),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text(sureYazi(max(0.0, v.kalan)), style: const TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ),
            if (o.fabrikaSevkleri.length > 12) Text('ve ${o.fabrikaSevkleri.length - 12} sevkiyat daha', style: bilgiStili),
          ]),
        ),
      ],
    ]);
  }
}

class FabrikaKarti extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const FabrikaKarti(this.o, this.f, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = f.aktifRecete;
    return GestureDetector(
      onTap: () => alttanAc(context, (_) => FabrikaSayfasi(o, f)),
      child: Kutu(
        padding: const EdgeInsets.all(12),
        kenar: f.durum == FabrikaDurumu.calisiyor ? null : durumRengi(f.durum),
        child: Row(children: [
          FabrikaSimgesi(f.turu, seviye: f.seviye, hat: f.hat, boyut: 58),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili),
              Text('${r.ad} • ${malMiktari(r.cikti, f.adet(r.cikti))} elde', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5)),
              const SizedBox(height: 6),
              Row(children: [
                Flexible(child: Cip(fabrikaDurumYazi(f.durum), renk: durumRengi(f.durum))),
                const SizedBox(width: 6),
                Cip('Sv. ${f.seviye} • ${f.hat} hat', renk: altin),
              ]),
              const SizedBox(height: 6),
              Ilerleme(f.ilerleme, renk: durumRengi(f.durum), kalinlik: 5),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: soluk),
        ]),
      ),
    );
  }
}

// --- Kurulum ---

class FabrikaKurFormu extends StatefulWidget {
  final Oyun o;
  final Il? il;
  const FabrikaKurFormu(this.o, {super.key, this.il});

  @override
  State<FabrikaKurFormu> createState() => _FabrikaKurFormuState();
}

class _FabrikaKurFormuState extends State<FabrikaKurFormu> {
  late FabrikaTuru tur = fabrikaTurleri.firstWhere(widget.o.fabrikaTuruAcik, orElse: () => fabrikaTurleri.first);
  late int plaka = widget.il?.plaka ?? tur.iller.first;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final il = ilBul(plaka);
    final ucret = o.fabrikaKurulumUcreti(tur, il);
    final sorun = o.fabrikaKurSorunu(tur, il);
    final bonus = tur.iller.contains(plaka);
    return Column(children: [
      SayfaBasligi('Fabrika kur', alt: widget.il == null ? 'Tür ve il seç' : '${widget.il!.ad} iline', sol: const Simge(Icons.factory_rounded, renk: turuncu, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          _etiketYazi('TÜR'),
          for (final t in fabrikaTurleri)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: o.fabrikaTuruAcik(t)
                    ? () => setState(() {
                          tur = t;
                          if (widget.il == null) plaka = t.iller.first;
                        })
                    : null,
                child: Kutu(
                  padding: const EdgeInsets.all(10),
                  kenar: t == tur ? turuncu : null,
                  child: Opacity(
                    opacity: o.fabrikaTuruAcik(t) ? 1 : 0.5,
                    child: Row(children: [
                      FabrikaSimgesi(t, boyut: 46),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.ad, style: baslikStili.copyWith(fontSize: 14)),
                          Text(t.aciklama, maxLines: 2, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
                        ]),
                      ),
                      const SizedBox(width: 6),
                      o.fabrikaTuruAcik(t)
                          ? Text(tl(o.fabrikaKurulumUcreti(t, il)), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, fontFeatures: rakam))
                          : Column(children: [
                              const Icon(Icons.lock_rounded, size: 16, color: soluk),
                              Text(tl(t.gerekenDeger), style: const TextStyle(color: soluk, fontSize: 10.5, fontWeight: FontWeight.w700)),
                            ]),
                    ]),
                  ),
                ),
              ),
            ),
          if (widget.il == null) ...[
            _etiketYazi('İL'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in {...tur.iller, ...merkezIller}.take(10))
                SecimCipi(ilBul(p).ad, alt: tur.iller.contains(p) ? 'verim +%12' : 'merkez', secili: p == plaka, renk: turuncu, onTap: () => setState(() => plaka = p)),
            ]),
            const SizedBox(height: 6),
            DropdownButton<int>(
              value: plaka,
              isExpanded: true,
              dropdownColor: kartAcik,
              items: [for (final x in iller) DropdownMenuItem(value: x.plaka, child: Text('${x.plaka} ${x.ad}'))],
              onChanged: (v) => setState(() => plaka = v ?? plaka),
            ),
          ],
          const SizedBox(height: 8),
          Kutu(
            child: Column(children: [
              Satir('Kurulum', tl(ucret), alt: 'il kira çarpanı ×${il.kira.toStringAsFixed(2).replaceAll('.', ',')}'),
              Satir('İşçi', '${tur.isci} kişi', alt: '${tl(o.endeks * fabrikaIsciMaasi * il.veri.maas)} / kişi / 30 dk'),
              Satir('Elektrik + bakım', tl((tur.elektrik + tur.bakim) * o.endeks), alt: 'tam çalışırken, 30 dk'),
              Satir('Kira', tl(tur.kira * (0.5 + 0.5 * il.kira) * o.endeks), alt: 'arsa alınırsa ödenmez'),
              Satir('Depolama', '${tur.stokPalet.round()} palet', alt: 'parti süresi ${sureYazi(tur.sure)}'),
              Satir('Verim', bonus ? '+%12' : (tur.ileriTeknoloji && il.buyukluk == 0 ? '-%10' : 'normal'),
                  renk: bonus ? yesil : (tur.ileriTeknoloji && il.buyukluk == 0 ? kirmizi : yazi1),
                  alt: bonus ? 'üretim bölgesi' : (tur.ileriTeknoloji ? 'nitelikli işgücü büyük şehirde' : 'üretim bölgesi değil')),
              const Divider(height: 16),
              Text('Üretir: ${tur.receteler.map((r) => r.ad).join(', ')}', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: turuncu,
            ikon: Icons.factory_rounded,
            onTap: sorun == null
                ? () {
                    final f = o.fabrikaKur(tur, il);
                    if (f != null) {
                      Navigator.of(context).pop();
                      bildir(context, '${f.ad} kuruldu. Ham madde al ya da otomatik tedariki aç.', ikon: Icons.factory_rounded, renk: turuncu);
                    }
                  }
                : null,
            child: FittedBox(child: Text(sorun ?? 'KUR  •  ${tl(ucret)}')),
          ),
        ]),
      ),
    ]);
  }
}

// --- Fabrika sayfası ---

class FabrikaSayfasi extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const FabrikaSayfasi(this.o, this.f, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    if (!o.fabrikalar.contains(f)) {
      return const Column(mainAxisSize: MainAxisSize.min, children: [
        SayfaBasligi('Fabrika'),
        Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 40), child: Text('Bu fabrika kapatıldı.', style: bilgiStili)),
      ]);
    }
    final r = f.aktifRecete;
    final bm = o.birimMaliyet(f);
    final deger = o.malDegeri(r.cikti, f.plaka);
    final aylik = o.aylikParti(f) * r.miktar;
    final kar = o.fabrikaAylikKar(f);
    final mallar = {...r.girdi.keys, r.cikti, ...f.stok.keys}.toList();
    return Column(children: [
      SayfaBasligi(f.ad, alt: '${f.turu.ad} • ${f.il.ad}', sol: Plaka(f.plaka)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
          FabrikaSahnesi(f.turu, seviye: f.seviye, hat: f.hat, otomasyon: f.otomasyon, calisiyor: f.durum == FabrikaDurumu.calisiyor),
          const SizedBox(height: 10),
          Row(children: [
            Cip(fabrikaDurumYazi(f.durum), renk: durumRengi(f.durum), ikon: Icons.circle),
            const SizedBox(width: 8),
            Expanded(child: Ilerleme(f.ilerleme, renk: durumRengi(f.durum), kalinlik: 7)),
            const SizedBox(width: 4),
            Switch(value: f.aktif, onChanged: (v) => o.fabrikaCalistir(f, v)),
          ]),
          if (f.durum == FabrikaDurumu.hammaddeYok)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Bir parti için: ${r.girdi.entries.map((e) => '${malMiktari(e.key, e.value)} ${malAdi(e.key)}').join(', ')}. Ham madde al ya da otomatik tedariki aç.',
                  style: bilgiStili.copyWith(color: kirmizi, fontSize: 11.5)),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Gosterge('30 dk üretim', miktarYazi(aylik), Icons.precision_manufacturing_rounded, mavi, alt: malBirimi(r.cikti))),
            const SizedBox(width: 8),
            Expanded(
                child: Gosterge('Birim maliyet', tlKurus(bm.toplam), Icons.calculate_rounded, bm.toplam <= deger ? yesil : kirmizi,
                    alt: 'piyasa ${tlKurus(deger)}')),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('30 dakikalık kâr', tl(kar), Icons.trending_up_rounded, kar >= 0 ? yesil : kirmizi, alt: 'piyasa değeriyle')),
          ]),
          _etiketYazi('HAM MADDEDEN ÜRÜNE'),
          _DonusumKarti(o, f),
          _etiketYazi('NE ÜRETİLSİN'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, x) in f.turu.receteler.indexed) SecimCipi(x.ad, secili: i == f.recete, renk: turuncu, onTap: () => o.receteSec(f, i)),
          ]),
          const SizedBox(height: 8),
          Text(
            'Bir hat ${sureYazi(f.turu.sure)}de ${malMiktari(r.cikti, r.miktar)} ${malAdi(r.cikti)} üretir; '
            'girdi ${r.girdi.entries.map((e) => '${malMiktari(e.key, e.value)} ${malAdi(e.key)}').join(' + ')}.',
            style: bilgiStili.copyWith(fontSize: 12),
          ),
          _etiketYazi('STOK  •  ${f.doluPalet.toStringAsFixed(1).replaceAll('.', ',')}/${f.kapasitePalet.round()} PALET'),
          Kutu(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Column(children: [
              for (final (i, mal) in mallar.indexed) ...[
                if (i > 0) const Divider(height: 1),
                _StokSatiri(o, f, mal),
              ],
            ]),
          ),
          _etiketYazi('OTOMASYON'),
          Kutu(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: f.otoTedarik,
                onChanged: (v) => o.otoTedarikAyarla(f, v),
                title: const Text('Ham maddeyi kendin tedarik et', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text('Önce kendi fabrikalarından, sonra depolarından, yoksa en ucuz toptancıdan alır.', style: bilgiStili.copyWith(fontSize: 11.5)),
              ),
              Text('Ürün nereye gitsin: ${o.fabrikaHedefAdi(f.hedef)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                SecimCipi('Elde tut', secili: f.hedef == null, onTap: () => o.fabrikaHedefi(f, null)),
                for (final (k, ad) in o.fabrikaHedefSecenekleri(f)) SecimCipi(ad, secili: f.hedef == k, renk: k == 'p' ? altin : mavi, onTap: () => o.fabrikaHedefi(f, k)),
              ]),
            ]),
          ),
          _etiketYazi('PERSONEL'),
          _PersonelKarti(o, f),
          _etiketYazi('BİRİM MALİYET'),
          Kutu(
            child: Column(children: [
              Satir('Ham madde', tlKurus(bm.hamMadde), alt: 'eldeki stok maliyetiyle, yoksa piyasa'),
              Satir('İşçilik', tlKurus(bm.iscilik)),
              Satir('Elektrik', tlKurus(bm.elektrik)),
              Satir('Bakım', tlKurus(bm.bakim)),
              Satir('Kira', tlKurus(bm.kira)),
              Satir('Amortisman', tlKurus(bm.amortisman), alt: 'makine ve binanın eskimesi'),
              const Divider(height: 16),
              Satir('Toplam', tlKurus(bm.toplam), kalin: true, renk: bm.toplam <= deger ? yesil : kirmizi, alt: 'toptancıya satış ${tlKurus(o.toptanSatisFiyati(f, r.cikti))}'),
            ]),
          ),
          _etiketYazi('GELİŞTİR'),
          _GelistirKarti(o, f),
          _etiketYazi('BU AY / GEÇEN AY'),
          Kutu(
            child: Column(children: [
              _AySatiri('Üretilen parti', f.buAy.uretim, f.gecenAy.uretim, sayi: true),
              _AySatiri('Üretim maliyeti', f.buAy.uretimDegeri, f.gecenAy.uretimDegeri),
              _AySatiri('Ödenen gider', f.buAy.gider, f.gecenAy.gider),
              _AySatiri('Toptan satış', f.buAy.gelir, f.gecenAy.gelir),
              _AySatiri('Boşta kalan kapasite', f.buAy.bos, f.gecenAy.bos),
              _AySatiri('Bozulan ürün', f.buAy.fire, f.gecenAy.fire),
            ]),
          ),
          const SizedBox(height: 16),
          OyunButonu(
            renk: kirmizi,
            yukseklik: 46,
            ikon: Icons.delete_forever_rounded,
            onTap: () => _kapat(context),
            child: const FittedBox(child: Text('FABRİKAYI KAPAT')),
          ),
        ]),
      ),
    ]);
  }

  Future<void> _kapat(BuildContext context) async {
    final sorun = o.fabrikaKapatSorunu(f);
    if (sorun != null) {
      bildir(context, sorun, ikon: Icons.error_rounded, renk: kirmizi);
      return;
    }
    final tamam = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kartAcik,
        title: const Text('Fabrika kapatılsın mı?'),
        content: Text('Stok %${(kapanisStokOrani * 100).round()} değerle toptancıya, makine ve bina defter değerinin yarısına satılır, '
            'işçilere tazminat ödenir. Kasaya yaklaşık ${tl(o.fabrikaKapanisTutari(f))} girer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Kapat', style: TextStyle(color: kirmizi))),
        ],
      ),
    );
    if (tamam != true || !context.mounted) return;
    if (o.fabrikaKapat(f)) {
      Navigator.of(context).pop();
      bildir(context, '${f.ad} kapatıldı.', ikon: Icons.factory_rounded, renk: turuncu);
    }
  }
}

class _AySatiri extends StatelessWidget {
  final String ad;
  final double bu, gecen;
  final bool sayi;
  const _AySatiri(this.ad, this.bu, this.gecen, {this.sayi = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(ad, style: const TextStyle(color: soluk, fontSize: 13))),
          SizedBox(
              width: 84,
              child: Text(sayi ? miktarYazi(bu) : tl(bu), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam))),
          SizedBox(
              width: 84,
              child: Text(sayi ? miktarYazi(gecen) : tl(gecen), textAlign: TextAlign.end, style: const TextStyle(color: soluk, fontWeight: FontWeight.w700, fontSize: 12.5, fontFeatures: rakam))),
        ]),
      );
}

/// Eldeki ham maddenin ne kadar ürüne dönüşeceği ve üretilen malı depoya çekme.
class _DonusumKarti extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const _DonusumKarti(this.o, this.f);

  @override
  Widget build(BuildContext context) {
    final r = f.aktifRecete;
    final parti = o.uretilebilirParti(f);
    final kalan = parti * r.miktar;
    final uretilen = f.adet(r.cikti);
    final toplam = uretilen + kalan;
    final oran = toplam <= 0 ? 0.0 : uretilen / toplam;
    final girdi = r.girdi.entries.map((e) => '${malMiktari(e.key, f.adet(e.key))} ${malAdi(e.key)}').join(' + ');
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(girdi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward_rounded, color: turuncu, size: 20)),
          Expanded(
              child: Text('${malMiktari(r.cikti, kalan)} ${malAdi(r.cikti)}',
                  textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: turuncu))),
        ]),
        const SizedBox(height: 10),
        Ilerleme(oran, renk: yesil, kalinlik: 10),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text('Üretildi: ${malMiktari(r.cikti, uretilen)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5, color: yesil))),
          Flexible(
              child: Text('Kalan ham maddeyle: ${malMiktari(r.cikti, kalan)}',
                  textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5))),
        ]),
        const SizedBox(height: 10),
        OyunButonu(
          renk: mavi,
          yukseklik: 42,
          ikon: Icons.warehouse_rounded,
          onTap: uretilen < 1
              ? null
              : () {
                  final sorun = o.fabrikaDepoyaCek(f);
                  bildir(context, sorun ?? '${malAdi(r.cikti)} depoya yola çıktı. Bundan sonra üretilen de otomatik gider.',
                      ikon: sorun == null ? Icons.local_shipping_rounded : Icons.error_rounded, renk: sorun == null ? mavi : kirmizi);
                },
          child: FittedBox(child: Text('ÜRETİLENİ DEPOYA ÇEK  •  ${malMiktari(r.cikti, uretilen)}')),
        ),
      ]),
    );
  }
}

class _StokSatiri extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  final String mal;
  const _StokSatiri(this.o, this.f, this.mal);

  @override
  Widget build(BuildContext context) {
    final girdi = f.girdiMi(mal);
    final adet = f.adet(mal);
    final yolda = o.fabrikaYolda(f, mal);
    final gerek = f.aktifRecete.girdi[mal];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Simge(malIkonu(mal), renk: girdi ? mavi : turuncu, boyut: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(malTamAdi(mal), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            Text(
              '${malMiktari(mal, adet)}${adet >= 1 ? ' • ${tlKurus(f.maliyet[mal] ?? 0)}' : ''}${yolda > 0 ? ' • yolda ${miktarYazi(yolda)}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: bilgiStili.copyWith(fontSize: 11, color: gerek != null && adet < gerek ? kirmizi : soluk),
            ),
          ]),
        ),
        if (girdi)
          IconButton(
            tooltip: 'Ham madde al',
            visualDensity: VisualDensity.compact,
            onPressed: () => alttanAc(context, (_) => HamMaddeFormu(o, f, mal)),
            icon: const Icon(Icons.add_shopping_cart_rounded, color: mavi, size: 20),
          ),
        if (adet >= 1)
          IconButton(
            tooltip: 'Gönder ya da sat',
            visualDensity: VisualDensity.compact,
            onPressed: () => alttanAc(context, (_) => UrunGonderFormu(o, f, mal)),
            icon: const Icon(Icons.local_shipping_rounded, color: turuncu, size: 20),
          ),
      ]),
    );
  }
}

class _PersonelKarti extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const _PersonelKarti(this.o, this.f);

  void _ayarla(BuildContext context, int n) {
    if (!o.isciAyarla(f, n)) bildir(context, 'Tazminat için ${tl(o.isciTazminati(f, n))} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
  }

  @override
  Widget build(BuildContext context) {
    final eksik = f.isci < f.gerekenIsci;
    final adim = max(1, f.gerekenIsci ~/ 10);
    return Kutu(
      kenar: eksik ? kirmizi : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Simge(Icons.groups_rounded, renk: ana, boyut: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f.isci} / ${f.gerekenIsci} işçi', style: baslikStili),
              Text('${tl(o.isciMaasi(f))} kişi başı • ${tl(o.fabrikaMaasi(f))} / 30 dk', style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
          IconButton(tooltip: 'Azalt', onPressed: f.isci > 0 ? () => _ayarla(context, f.isci - adim) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
          IconButton(tooltip: 'Artır', onPressed: f.isci < f.gerekenIsci * 2 ? () => _ayarla(context, f.isci + adim) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
        ]),
        const SizedBox(height: 8),
        Ilerleme(f.personelOrani, renk: eksik ? kirmizi : yesil, kalinlik: 6),
        const SizedBox(height: 6),
        Text(
          eksik
              ? 'Kadro eksik: üretim %${(f.personelOrani * 100).round()} hızla. Çıkarılan işçiye yarım maaş tazminat.'
              : (f.isci > f.gerekenIsci ? 'Fazla işçi üretimi artırmaz, yalnızca maaş yükü.' : 'Tam kadro. Otomasyon gereken işçiyi azaltır.'),
          style: bilgiStili.copyWith(fontSize: 11.5, color: eksik ? kirmizi : soluk),
        ),
        const SizedBox(height: 8),
        OyunButonu(
          yukseklik: 40,
          renk: mor,
          ikon: Icons.manage_accounts_rounded,
          onTap: () => alttanAc(context, (_) => PersonelSayfasi(o, KadroYeri.fabrika(f))),
          child: FittedBox(child: Text('KADRO, ZAM VE PRİM • ${f.kadro.length} YÖNETİCİ/USTA')),
        ),
        if (f.isci != f.gerekenIsci) ...[
          const SizedBox(height: 8),
          OyunButonu(yukseklik: 40, renk: ana, onTap: () => _ayarla(context, f.gerekenIsci), child: const FittedBox(child: Text('TAM KADRO'))),
        ],
      ]),
    );
  }
}

class _GelistirKarti extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const _GelistirKarti(this.o, this.f);

  Widget _satir(BuildContext context, IconData ikon, String ad, String alt, double? ucret, bool Function() islem, Color renk) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Simge(ikon, renk: renk, boyut: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text(alt, style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 104,
            child: OyunButonu(
              yukseklik: 38,
              renk: renk,
              onTap: ucret != null && o.para >= ucret
                  ? () {
                      if (islem()) bildir(context, '$ad tamam.', ikon: ikon, renk: renk);
                    }
                  : null,
              child: FittedBox(child: Text(ucret == null ? 'EN ÜST' : tl(ucret))),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Kutu(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Column(children: [
          _satir(context, Icons.apartment_rounded, 'Binayı büyüt', 'Sv. ${f.seviye}: depolama ${f.kapasitePalet.round()} palet, en çok ${f.enFazlaHat} hat',
              f.seviye >= enFazlaFabrikaSeviyesi ? null : o.fabrikaBuyutmeUcreti(f), () => o.fabrikaBuyut(f), altin),
          const Divider(height: 1),
          _satir(context, Icons.precision_manufacturing_rounded, 'Yeni makine', '${f.hat} hat çalışıyor; her hat kapasite ve kadro ekler',
              f.hat >= f.enFazlaHat ? null : o.makineUcreti(f), () => o.makineAl(f), mavi),
          const Divider(height: 1),
          _satir(context, Icons.smart_toy_rounded, 'Otomasyon', 'Kademe ${f.otomasyon}/$enFazlaOtomasyon: işçi -%22, verim +%8',
              f.otomasyon >= enFazlaOtomasyon ? null : o.otomasyonUcreti(f), () => o.otomasyonKur(f), mor),
          const Divider(height: 1),
          _satir(context, Icons.terrain_rounded, f.arsa ? 'Arsa senin' : 'Arsayı satın al',
              f.arsa ? 'Değeri ${tl(f.arsaDegeri)}, kira yok' : 'Kira ${tl(o.fabrikaKiraBrut(f))} / 30 dk biter', f.arsa ? null : o.arsaFiyati(f), () => o.arsaAl(f), yesil),
        ]),
      );
}

// --- Ham madde ---

class HamMaddeFormu extends StatefulWidget {
  final Oyun o;
  final Fabrika f;
  final String mal;
  const HamMaddeFormu(this.o, this.f, this.mal, {super.key});

  @override
  State<HamMaddeFormu> createState() => _HamMaddeFormuState();
}

class _HamMaddeFormuState extends State<HamMaddeFormu> {
  /// null: piyasa; Depo ya da Fabrika.
  Object? kaynak;
  double? adet;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, f = widget.f, mal = widget.mal;
    final u = malUrunu(mal);
    double depoda(Depo d) => u == null ? 0.0 : (d.urunStok[u.$1.ad]?.miktar(u.$2) ?? 0.0);
    double depoMaliyeti(Depo d) => u == null ? 0.0 : (d.urunStok[u.$1.ad]?.maliyet(u.$2) ?? 0.0);
    final depolar = [
      for (final d in o.depolar)
        if (depoda(d) >= 1) d,
    ];
    final fabrikalar = [
      for (final k in o.fabrikalar)
        if (k != f && k.adet(mal) >= 1) k,
    ];
    if (kaynak != null && !depolar.contains(kaynak) && !fabrikalar.contains(kaynak)) kaynak = null;
    final k = kaynak;
    final double enCok = switch (k) {
      Depo d => o.depodanFabrikayaEnCok(d, f, mal),
      Fabrika x => o.fabrikaArasiEnCok(x, f, mal),
      _ => o.fabrikaBosYer(f, mal),
    };
    final double a = (adet ?? min(enCok, (f.aktifRecete.girdi[mal] ?? 1) * 4).floorToDouble()).clamp(0.0, max(0.0, enCok)).toDouble();
    final miktar = max(1.0, a);
    final HamMaddeTeklifi? teklif = k == null ? o.hamMaddeTeklifi(f, mal, miktar) : null;
    final Nakliye n = teklif?.nakliye ?? o.fabrikaNakliyesi((k is Depo ? k.plaka : (k as Fabrika?)?.plaka) ?? f.plaka, f.plaka, mal, miktar);
    final double tutar = teklif?.odenecek ?? n.ucret * (1 + nakliyeKdv);
    final double birim = teklif?.birimMaliyet ??
        (switch (k) {
              Depo d => depoMaliyeti(d),
              Fabrika x => x.maliyet[mal] ?? 0.0,
              _ => 0.0,
            } +
            n.ucret / miktar);
    final sorun = a < 1 ? 'Miktar seç' : (o.para < tutar ? 'Para yetmiyor' : null);
    return Column(children: [
      SayfaBasligi('${malAdi(mal)} al', alt: f.ad, sol: Simge(malIkonu(mal), renk: mavi, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          _etiketYazi('NEREDEN'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SecimCipi('Toptancı', alt: 'piyasa', secili: k == null, onTap: () => setState(() {
                  kaynak = null;
                  adet = null;
                })),
            for (final d in depolar)
              SecimCipi(d.ad, alt: miktarYazi(depoda(d)), secili: k == d, renk: mavi, onTap: () => setState(() {
                    kaynak = d;
                    adet = null;
                  })),
            for (final x in fabrikalar)
              SecimCipi(x.ad, alt: miktarYazi(x.adet(mal)), secili: k == x, renk: turuncu, onTap: () => setState(() {
                    kaynak = x;
                    adet = null;
                  })),
          ]),
          _etiketYazi('MİKTAR'),
          MiktarSecici(deger: a, enCok: enCok, onChanged: (v) => setState(() => adet = v), etiket: (v) => malMiktari(mal, v)),
          Kutu(
            child: Column(children: [
              if (teklif != null) Satir('Tedarikçi', ilBul(teklif.kaynak).ad, alt: 'birim ${tlKurus(teklif.birimAlis)} (KDV hariç)'),
              Satir('Nakliye', tl(n.ucret), alt: '${n.araclar.isEmpty ? '-' : n.araclar}, ${n.km.round()} km, ${sureYazi(n.sure)}'),
              Satir('Birim maliyet', tlKurus(birim), renk: altin, alt: 'fabrikaya teslim'),
              const Divider(height: 16),
              Satir('Ödenecek (KDV dahil)', tl(tutar), kalin: true, renk: o.para >= tutar ? yazi1 : kirmizi),
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: mavi,
            ikon: Icons.local_shipping_rounded,
            onTap: sorun == null
                ? () {
                    final ok = switch (k) {
                      Depo d => o.depodanFabrikaya(d, f, mal, a),
                      Fabrika x => o.fabrikayaGonder(x, f, mal, a),
                      _ => o.hamMaddeAl(f, mal, a),
                    };
                    if (ok) {
                      Navigator.of(context).pop();
                      bildir(context, '${malMiktari(mal, a)} ${malAdi(mal)} yola çıktı.', ikon: Icons.local_shipping_rounded, renk: mavi);
                    }
                  }
                : null,
            child: FittedBox(child: Text(sorun ?? 'AL  •  ${tl(tutar)}')),
          ),
        ]),
      ),
    ]);
  }
}

// --- Ürün gönderme / satış ---

class UrunGonderFormu extends StatefulWidget {
  final Oyun o;
  final Fabrika f;
  final String mal;
  const UrunGonderFormu(this.o, this.f, this.mal, {super.key});

  @override
  State<UrunGonderFormu> createState() => _UrunGonderFormuState();
}

class _UrunGonderFormuState extends State<UrunGonderFormu> {
  /// null: toptancı; Hedef (şube/depo) ya da Fabrika.
  Object? hedef;
  double? adet;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, f = widget.f, mal = widget.mal;
    final yerler = o.fabrikaHedefleri(mal);
    final fabrikalar = o.malKullananlar(mal, haric: f);
    if (hedef != null && !yerler.contains(hedef) && !fabrikalar.contains(hedef)) hedef = null;
    final h = hedef;
    final double enCok = switch (h) {
      Hedef x => o.fabrikadanSevkEdilebilir(f, mal, x),
      Fabrika x => o.fabrikaArasiEnCok(f, x, mal),
      _ => f.adet(mal).floorToDouble(),
    };
    final double a = (adet ?? enCok).clamp(0.0, max(0.0, enCok)).toDouble();
    final miktar = max(1.0, a);
    final satis = h == null;
    final hedefPlaka = switch (h) {
      Hedef x => x.plaka,
      Fabrika x => x.plaka,
      _ => f.plaka,
    };
    final n = o.fabrikaNakliyesi(f.plaka, hedefPlaka, mal, miktar);
    final tutar = n.ucret * (1 + nakliyeKdv);
    final fiyat = o.toptanSatisFiyati(f, mal);
    final double maliyet = f.maliyet[mal] ?? 0.0;
    final gelir = fiyat * a * (1 + malKdv(mal));
    final sorun = a < 1 ? (enCok < 1 ? 'Hedefte yer yok' : 'Miktar seç') : (!satis && o.para < tutar ? 'Para yetmiyor' : null);
    return Column(children: [
      SayfaBasligi('${malAdi(mal)} gönder', alt: '${f.ad} • ${malMiktari(mal, f.adet(mal))}', sol: Simge(malIkonu(mal), renk: turuncu, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          _etiketYazi('NEREYE'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SecimCipi('Toptancıya sat', alt: '${tlKurus(fiyat)} / ${malBirimi(mal)}', secili: h == null, renk: altin, onTap: () => setState(() {
                  hedef = null;
                  adet = null;
                })),
            for (final x in yerler)
              SecimCipi(x.ad, alt: 'boş ${miktarYazi(o.fabrikadanSevkEdilebilir(f, mal, x))}', secili: h == x, renk: x.depo != null ? mavi : ana, onTap: () => setState(() {
                    hedef = x;
                    adet = null;
                  })),
            for (final x in fabrikalar)
              SecimCipi(x.ad, alt: 'ham madde', secili: h == x, renk: turuncu, onTap: () => setState(() {
                    hedef = x;
                    adet = null;
                  })),
          ]),
          if (malMeslegi(mal) != null && yerler.where((x) => x.sube != null).isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Bu ürünü satan ${malMeslegi(mal)} şuben yok; depoya gönderebilir ya da toptancıya satabilirsin.', style: bilgiStili.copyWith(fontSize: 11.5)),
            ),
          _etiketYazi('MİKTAR'),
          MiktarSecici(deger: a, enCok: enCok, onChanged: (v) => setState(() => adet = v), etiket: (v) => malMiktari(mal, v)),
          Kutu(
            child: Column(children: [
              Satir('Üretim maliyeti', tlKurus(maliyet), alt: 'birim, KDV hariç'),
              if (satis) ...[
                Satir('Toptan fiyat', tlKurus(fiyat), alt: 'piyasa değerinin %${(toptanSatisOrani * 100).round()}\'ı'),
                Satir('Kâr', tl((fiyat - maliyet) * a), renk: fiyat >= maliyet ? yesil : kirmizi),
                const Divider(height: 16),
                Satir('Kasaya girecek (KDV dahil)', tl(gelir), kalin: true, renk: yesil),
              ] else ...[
                Satir('Nakliye', tl(n.ucret), alt: '${n.araclar.isEmpty ? '-' : n.araclar}, ${n.km.round()} km, ${sureYazi(n.sure)}'),
                Satir('Teslim birim maliyeti', tlKurus(maliyet + n.ucret / miktar), renk: altin, alt: 'stoğa bu maliyetle girer'),
                const Divider(height: 16),
                Satir('Ödenecek (KDV dahil)', tl(tutar), kalin: true, renk: o.para >= tutar ? yazi1 : kirmizi),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: satis ? altin : turuncu,
            ikon: satis ? Icons.sell_rounded : Icons.local_shipping_rounded,
            onTap: sorun == null
                ? () {
                    final ok = switch (h) {
                      Hedef x => o.fabrikadanSevk(f, mal, x, a),
                      Fabrika x => o.fabrikayaGonder(f, x, mal, a),
                      _ => o.fabrikaSat(f, mal, a) > 0,
                    };
                    if (ok) {
                      Navigator.of(context).pop();
                      bildir(context, satis ? '${malMiktari(mal, a)} ${malAdi(mal)} satıldı.' : '${malMiktari(mal, a)} ${malAdi(mal)} yola çıktı.',
                          ikon: satis ? Icons.sell_rounded : Icons.local_shipping_rounded, renk: satis ? altin : turuncu);
                    }
                  }
                : null,
            child: FittedBox(child: Text(sorun ?? (satis ? 'SAT  •  ${tl(gelir)}' : 'GÖNDER  •  ${tl(tutar)}'))),
          ),
        ]),
      ),
    ]);
  }
}

// --- Harita ---

/// Haritada seçili ilin fabrikaları ve kurulum düğmesi.
class FabrikaIlKarti extends StatelessWidget {
  final Oyun o;
  final Il il;
  const FabrikaIlKarti(this.o, this.il, {super.key});

  @override
  Widget build(BuildContext context) {
    final burada = o.fabrikalar.where((f) => f.plaka == il.plaka).toList();
    final acik = fabrikaTurleri.where(o.fabrikaTuruAcik).length;
    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Simge(Icons.factory_rounded, renk: turuncu, boyut: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(burada.isEmpty ? '${il.ad} fabrikası yok' : '${il.ad}: ${burada.length} fabrika', style: baslikStili.copyWith(fontSize: 14)),
              Text(
                  [for (final t in fabrikaTurleri) if (t.iller.contains(il.plaka)) t.ad].isEmpty
                      ? '$acik/${fabrikaTurleri.length} tür açık'
                      : 'Verimli: ${[for (final t in fabrikaTurleri) if (t.iller.contains(il.plaka)) t.ad].join(', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: bilgiStili.copyWith(fontSize: 11)),
            ]),
          ),
        ]),
        for (final f in burada) Padding(padding: const EdgeInsets.only(top: 10), child: FabrikaKarti(o, f)),
        const SizedBox(height: 10),
        OyunButonu(
          renk: turuncu,
          yukseklik: 44,
          ikon: Icons.factory_rounded,
          onTap: acik > 0 ? () => alttanAc(context, (_) => FabrikaKurFormu(o, il: il)) : null,
          child: FittedBox(child: Text(acik > 0 ? 'BURAYA FABRİKA KUR' : 'FABRİKA İÇİN ${tl(fabrikaTurleri.first.gerekenDeger)} DEĞER')),
        ),
      ]),
    );
  }
}
