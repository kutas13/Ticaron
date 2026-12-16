// Lojistik sekmesi: depolar, yoldaki sevkiyatlar, tedarikçi fiyatları; sipariş ve sevk formları.
import 'dart:math';

import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'ecommerce_ui.dart';
import 'factory_ui.dart';
import 'game.dart';
import 'onboarding.dart';
import 'parts.dart';
import 'staff_ui.dart';
import 'stock_ui.dart';
import 'store_ui.dart';
import 'tender_ui.dart';
import 'theme.dart';
import 'trade_intl_ui.dart';
import 'trade_ui.dart';

/// Yol süresi (oyun saati) gerçek süre olarak.
String _gun(double saat) => sureYazi(saat / 24 * gunSuresi);

String _adet(double a) => tl(a).substring(1);

String _palet(double p) => p < 10 ? p.toStringAsFixed(1).replaceAll('.', ',') : p.round().toString();

/// Tedarikçiden mal alma formu: il toptancıları (peşin) ve tedarikçi firmalar (kalite, vade, sadakat).
class SiparisFormu extends StatefulWidget {
  final Oyun o;
  final Meslek? meslek;
  final Hedef? hedef;

  /// Başta seçili ürün (null: karışık) ve firma.
  final int? urun;
  final String? firma;
  const SiparisFormu(this.o, {super.key, this.meslek, this.hedef, this.urun, this.firma});

  @override
  State<SiparisFormu> createState() => _SiparisFormuState();
}

class _SiparisFormuState extends State<SiparisFormu> {
  late Meslek m = widget.meslek ?? widget.hedef?.sube?.meslek ?? widget.o.zincirler.first.meslek;
  late Hedef h = widget.hedef ?? widget.o.hedeflerFor(m).first;
  late int? urun = widget.urun;
  late String? secim = widget.firma;
  late double adet = _firmayaUydur(_bos());
  int vade = 0;

  /// Seçili firmanın en az ve en çok sipariş miktarına uydurur.
  double _firmayaUydur(double a) {
    final f = tedarikciBul(secim);
    if (f == null) return a;
    final bos = _bos();
    return min(bos, a.clamp(f.minAdet(m), max(f.minAdet(m), f.maksAdet(m)))).floorToDouble();
  }

  double _bos() => urun != null && h.sube != null ? widget.o.urunBosYer(h.sube!, urun!) : widget.o.bosYer(h, m);

  void _meslekSec(Meslek yeni) => setState(() {
        m = yeni;
        urun = null;
        secim = null;
        if (h.sube != null && h.sube!.meslekAdi != m.ad) h = widget.o.hedeflerFor(m).first;
        adet = _bos();
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final bos = _bos();
    adet = adet.clamp(0, bos);
    final teklifler = o.teklifler(m, h.plaka, max(1, adet), urun: urun, firmalar: true, vade: vade);
    final t = teklifler.firstWhere((x) => x.anahtar == secim,
        orElse: () => teklifler.firstWhere((x) => o.teklifSorunu(x, h) == null && x.firma == null, orElse: () => teklifler.first));
    final sorun = o.teklifSorunu(t, h);
    final satici = h.sube ?? o.subeler.where((s) => s.meslekAdi == m.ad).firstOrNull;
    final net = satici == null ? null : (urun == null ? o.netFiyat(satici) : o.urunFiyati(satici, urun!) / (1 + m.sektor.kdv) / urunleri(m)[urun!].fiyat * m.sektor.fiyat);
    final meslekler = o.zincirler.map((z) => z.meslek).toList();
    final raf = h.sube?.raftakiler ?? const <int>[];
    final urunSirasi = [...raf, for (var i = 0; i < urunSayisi; i++) if (!raf.contains(i)) i];
    final notlar = [
      if (t.indirim > 0) 'İndirim ${yuzde(t.indirim, basamak: 0)}${t.sadakat > 0 ? ' (sadakat ${yuzde(t.sadakat, basamak: 0)})' : ''}',
      if (t.kalite != 1) '${kaliteAdlari[t.kalite]} kalite',
    ].join(' • ');
    return Column(children: [
      SayfaBasligi('Sipariş ver', alt: '${tedarikciAdi(m)} • ${m.sektor.urun} başına fiyatlar KDV hariç', sol: EmojiSimge(m.ikon, renk: m.sektor.renk)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (widget.hedef?.sube == null && meslekler.length > 1) ...[
            const Text('MAL', style: _etiket),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in meslekler) SecimCipi('${x.ikon} ${x.ad}', secili: x.ad == m.ad, onTap: () => _meslekSec(x)),
            ]),
            const SizedBox(height: 16),
          ],
          const Text('NEREYE', style: _etiket),
          const SizedBox(height: 8),
          YatayCipler([
            for (final x in o.hedeflerFor(m))
              SecimCipi(x.ad,
                  alt: 'boş: ${_adet(o.bosYer(x, m))}',
                  secili: x == h,
                  renk: x.depo != null ? mavi : ana,
                  onTap: () => setState(() {
                        h = x;
                        adet = _firmayaUydur(_bos());
                      })),
          ]),
          const SizedBox(height: 16),
          const Text('ÜRÜN', style: _etiket),
          const SizedBox(height: 8),
          YatayCipler([
            SecimCipi('Karışık', alt: 'rafa göre paylaşılır', secili: urun == null, onTap: () => setState(() {
                  urun = null;
                  adet = _bos();
                })),
            for (final i in urunSirasi)
              SecimCipi('${urunleri(m)[i].ikon} ${urunleri(m)[i].ad}',
                  alt: h.sube == null ? null : (raf.contains(i) ? 'stok ${_adet(h.sube!.urunStok.miktar(i))}' : 'rafta değil'),
                  secili: urun == i,
                  onTap: () => setState(() {
                        urun = i;
                        adet = _firmayaUydur(_bos());
                      })),
          ]),
          const SizedBox(height: 16),
          const Text('MİKTAR', style: _etiket),
          MiktarSecici(
            deger: adet,
            enCok: bos,
            onChanged: (v) => setState(() => adet = v),
            etiket: (v) => '${_adet(v)} ${m.sektor.urun} • ${_palet(v / m.sektor.paletBasi)} palet',
          ),
          if (bos < 1)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Burada boş yer yok. Mal satıldıkça ya da yoldaki sevkiyat gelince yer açılır.', style: TextStyle(color: kirmizi, fontSize: 12.5)),
            ),
          Row(children: [
            const Text('ÖDEME', style: _etiket),
            const SizedBox(width: 6),
            Expanded(
              child: Text('vadeyi firmalar verir • 30 dk farkı ${yuzde(vadeFarkiOrani(30, o.banka.etkinPolitika))}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11)),
            ),
          ]),
          const SizedBox(height: 8),
          YatayCipler([
            for (final v in vadeler) SecimCipi(vadeAdi(v), secili: vade == v, renk: v == 0 ? yesil : turuncu, onTap: () => setState(() => vade = v)),
          ]),
          const SizedBox(height: 16),
          const Text('TEDARİKÇİLER', style: _etiket),
          const SizedBox(height: 4),
          const Text('Teslim birim maliyetine göre sıralı (alış + nakliye).', style: bilgiStili),
          const SizedBox(height: 10),
          for (final x in teklifler) _teklifSatiri(o, x, x.anahtar == t.anahtar, x == teklifler.first),
          const SizedBox(height: 6),
          Kutu(
            child: Column(children: [
              Satir('Mal bedeli', tl(t.alisToplam), alt: notlar.isEmpty ? '8 palet ve üstünde toplu indirim' : notlar),
              Satir('Nakliye', tl(t.nakliye.ucret),
                  alt: t.nakliye.araclar.isEmpty ? null : '${t.nakliye.araclar}, ${t.nakliye.km.round()} km${t.soguk ? ', soğutmalı' : ''}'),
              Satir('KDV', tl(t.odenecek - t.alisToplam - t.nakliye.ucret), alt: 'Ödeyeceğin KDV\'den düşülür'),
              const Divider(height: 16),
              if (t.vade > 0) ...[
                Satir('Vade farkı', tl(t.vadeFarki), renk: turuncu, alt: '${t.vade} dk, finansman gideri'),
                Satir('Şimdi ödenecek', tl(0), kalin: true),
                Satir('${t.vade} dk sonra ödenecek', tl(t.toplamBorc), kalin: true, renk: turuncu),
              ] else
                Satir('Toplam ödenecek', tl(t.odenecek), kalin: true, renk: o.para >= t.odenecek ? yazi1 : kirmizi),
              Satir('Birim maliyet', tlKurus(t.birimMaliyet), renk: altin),
              if (net != null)
                Satir('Birim kâr (net satış ${tlKurus(net)})', '${tlKurus(net - t.birimMaliyet)}  ${yuzde((net - t.birimMaliyet) / net, basamak: 0)}',
                    renk: net > t.birimMaliyet ? yesil : kirmizi),
            ]),
          ),
          if (urun != null && urunOmru(m, urun!).bozulur && h.sube != null && adet > max(1.0, o.urunGunlukTahmin(h.sube!, urun!)) * urunOmru(m, urun!).gun! * dukkanOmurKati)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Bu kadar mal son kullanma tarihine kadar satılamaz; kalanı fire olur.', style: TextStyle(color: turuncu, fontSize: 12.5)),
            ),
          const SizedBox(height: 14),
          OyunButonu(
            ikon: Icons.local_shipping_rounded,
            onTap: sorun == null
                ? () {
                    if (o.siparisVer(t, h)) {
                      Navigator.of(context).pop();
                      bildir(context, 'Sipariş yola çıktı: ${_adet(t.adet)} ${m.sektor.urun}, ${_gun(t.nakliye.saat)} içinde ${h.ad}.',
                          ikon: Icons.local_shipping_rounded, renk: yesil);
                    }
                  }
                : null,
            child: FittedBox(child: Text(sorun != null ? sorun.toUpperCase() : (t.vade > 0 ? 'VADELİ SİPARİŞ VER  •  ${tl(t.toplamBorc)}' : 'SİPARİŞ VER  •  ${tl(t.odenecek)}'))),
          ),
        ]),
      ),
    ]);
  }

  Widget _teklifSatiri(Oyun o, Teklif x, bool secili, bool enUcuz) {
    final f = x.firma;
    final sorun = o.teklifSorunu(x, h);
    final alt = f == null
        ? '${bolgeNotu(m, x.kaynak)} • peşin • ${x.nakliye.km.round()} km • ${_gun(x.nakliye.saat)}'
        : '${kaliteAdlari[f.kalite]} • güven ${yuzde(f.guvenilirlik, basamak: 0)} • ${x.nakliye.km.round()} km • ${_gun(x.nakliye.saat)} • ${vadeAdi(x.vade)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => setState(() {
              secim = x.anahtar;
              adet = _firmayaUydur(adet);
            }),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: secili ? ana : null,
          child: Row(children: [
            Icon(secili ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: secili ? ana : soluk, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(x.tedarikci, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 14))),
                  if (enUcuz) ...[const SizedBox(width: 6), const Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Cip('En ucuz', renk: yesil)))],
                  if (f != null && !enUcuz) ...[const SizedBox(width: 6), Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Cip('Firma', renk: kaliteRengi(f.kalite.toDouble()))))],
                ]),
                const SizedBox(height: 2),
                Text(alt, maxLines: 2, style: bilgiStili.copyWith(fontSize: 11.5)),
                if (sorun != null) Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 11)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tlKurus(x.birimMaliyet), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, fontFeatures: rakam)),
              Text('${tlKurus(x.birimAlis)} + ${tlKurus(x.birimNakliye)}', style: const TextStyle(color: soluk, fontSize: 10.5, fontFeatures: rakam)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Tek satırda yana kayan seçim çipleri (dar ekranda formu kısa tutar).
class YatayCipler extends StatelessWidget {
  final List<Widget> children;
  const YatayCipler(this.children, {super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, c) in children.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 8), child: c),
        ]),
      );
}

const _etiket = TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1);

/// Küçük tutarlar için kuruşlu yazım.
String tlKurus(double v) {
  if (ekranTutari(v.abs()) >= 1000) return tl(v);
  final s = ekranTutari(v.abs()).toStringAsFixed(2).replaceAll('.', ',');
  return '${v < 0 ? '-' : ''}$paraSimgesi$s';
}

/// Depodan dükkana mal gönderme formu.
class SevkFormu extends StatefulWidget {
  final Oyun o;
  final Depo? depo;
  final Sube? sube;
  const SevkFormu(this.o, {super.key, this.depo, this.sube});

  @override
  State<SevkFormu> createState() => _SevkFormuState();
}

class _SevkFormuState extends State<SevkFormu> {
  late Depo? d = widget.depo ?? _depolar(widget.sube).firstOrNull;
  late Sube? s = widget.sube ?? _subeler(d).firstOrNull;
  double? adet;

  List<Depo> _depolar(Sube? x) => widget.o.depolar.where((d) => x == null ? d.stok.isNotEmpty : d.adet(x.meslekAdi) >= 1).toList();
  List<Sube> _subeler(Depo? x) => x == null ? [] : widget.o.subeler.where((s) => x.adet(s.meslekAdi) >= 1).toList();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final d = this.d, s = this.s;
    if (d == null || s == null) {
      // Depoda mal var ama hiçbir dükkan onu satmıyorsa nedenini ve çıkış yollarını söyle.
      final eldeki = [
        for (final x in o.depolar)
          for (final m in x.urunStok.keys)
            if (x.adet(m) >= 1) m,
      ].toSet();
      final dukkansiz = [for (final m in eldeki) if (!o.subeler.any((x) => x.meslekAdi == m)) m];
      return Column(mainAxisSize: MainAxisSize.min, children: [
        const SayfaBasligi('Sevk et'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
          child: Text(
              dukkansiz.isNotEmpty
                  ? 'Depodaki ${dukkansiz.join(', ')} ürünlerini satan bir dükkanın yok, o yüzden dükkana sevk edilemiyor.\n\nBu malı Depo sayfasından "İnternetten sat", "Diğer oyunculara sat" ya da "Depolar arası aktar" ile kullanabilir, ihale sözleşmesine teslim edebilirsin. Bu ürünü satan bir dükkan açarsan buradan sevk edebilirsin.'
                  : 'Depolarında bu dükkanların sattığı mal yok. Önce depoya sipariş ver.',
              style: bilgiStili),
        ),
      ]);
    }
    final enCok = min(d.adet(s.meslekAdi), o.bosYer(Hedef.sube(s), s.meslek)).floorToDouble();
    final a = (adet ?? enCok).clamp(0.0, enCok);
    final n = o.sevkNakliyesi(d, s, max(1, a), soguk: o.transferSogukMu(Hedef.depo(d), s.meslek));
    final depoMaliyet = d.maliyet[s.meslekAdi] ?? 0;
    final birim = depoMaliyet + (a >= 1 ? n.ucret / a : 0);
    final tutar = n.ucret * (1 + nakliyeKdv);
    return Column(children: [
      SayfaBasligi('Sevk et', alt: 'Depodan dükkana kendi aracınla', sol: const Simge(Icons.local_shipping_rounded, renk: mavi, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          const Text('HANGİ DEPODAN', style: _etiket),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in _depolar(widget.sube))
              SecimCipi(x.ad,
                  secili: x == d,
                  renk: mavi,
                  onTap: () => setState(() {
                        this.d = x;
                        if (x.adet(s.meslekAdi) < 1) this.s = _subeler(x).firstOrNull;
                        adet = null;
                      })),
          ]),
          const SizedBox(height: 16),
          const Text('HANGİ DÜKKANA', style: _etiket),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in _subeler(d))
              SecimCipi('${x.meslek.ikon} ${x.ad}',
                  alt: '${x.il.ad} • boş ${_adet(o.bosYer(Hedef.sube(x), x.meslek))}',
                  secili: x == s,
                  onTap: () => setState(() {
                        this.s = x;
                        adet = null;
                      })),
          ]),
          const SizedBox(height: 16),
          const Text('MİKTAR', style: _etiket),
          MiktarSecici(
            deger: a,
            enCok: enCok,
            onChanged: (v) => setState(() => adet = v),
            etiket: (v) => '${_adet(v)} ${s.meslek.sektor.urun} • ${_palet(v / s.paletBasi)} palet',
          ),
          Kutu(
            child: Column(children: [
              Satir('Depodaki birim maliyet', tlKurus(depoMaliyet)),
              Satir('Nakliye', tl(n.ucret), alt: '${n.araclar.isEmpty ? '-' : n.araclar}, ${n.km.round()} km, ${_gun(n.saat)}'),
              Satir('Dükkana gelince birim maliyet', tlKurus(birim), renk: altin),
              const Divider(height: 16),
              Satir('Ödenecek (KDV dahil)', tl(tutar), kalin: true, renk: o.para >= tutar ? yazi1 : kirmizi),
            ]),
          ),
          const SizedBox(height: 14),
          OyunButonu(
            renk: mavi,
            ikon: Icons.local_shipping_rounded,
            onTap: a >= 1 && o.para >= tutar
                ? () {
                    if (o.sevkEt(d, s, a)) {
                      Navigator.of(context).pop();
                      bildir(context, '${_adet(a)} ${s.meslek.sektor.urun} ${s.ad} dükkanına yola çıktı.', ikon: Icons.local_shipping_rounded, renk: mavi);
                    }
                  }
                : null,
            child: Text(a < 1 ? 'MİKTAR SEÇ' : 'SEVK ET  •  ${tl(tutar)}'),
          ),
        ]),
      ),
    ]);
  }
}

/// İl seçip depo açma.
class DepoAcFormu extends StatefulWidget {
  final Oyun o;
  const DepoAcFormu(this.o, {super.key});

  @override
  State<DepoAcFormu> createState() => _DepoAcFormuState();
}

class _DepoAcFormuState extends State<DepoAcFormu> {
  String ara = '';

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final subeli = o.subeler.map((s) => s.plaka).toSet();
    final depolu = o.depolar.map((d) => d.plaka).toSet();
    int sira(Il il) => subeli.contains(il.plaka) ? 0 : (merkezIller.contains(il.plaka) ? 1 : 2);
    final liste = iller.where((il) => !depolu.contains(il.plaka) && sade(il.ad).contains(sade(ara))).toList()
      ..sort((a, b) => sira(a) != sira(b) ? sira(a) - sira(b) : a.ad.compareTo(b.ad));
    return Column(children: [
      const SayfaBasligi('Depo aç', alt: 'Kiralık depo, raflar, forklift ve bir depocu', sol: Simge(Icons.warehouse_rounded, renk: mavi, boyut: 44)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          onChanged: (v) => setState(() => ara = v),
          decoration: const InputDecoration(hintText: 'İl ara', prefixIcon: Icon(Icons.search_rounded)),
        ),
      ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: liste.length,
          itemBuilder: (_, i) {
            final il = liste[i];
            final ucret = o.depoUcreti(il);
            final gider = o.depoGideri(Depo(il.plaka));
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () async {
                  final evet = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text('${il.ad} deposu'),
                      content: Text('Açılış ${tl(ucret)}. 30 dakikada bir ${tl(gider)} kira ve depocu maaşı ödenir. ${depoPaleti.round()} palet alır.',
                          style: const TextStyle(color: soluk)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Depoyu aç')),
                      ],
                    ),
                  );
                  if (evet != true || !context.mounted) return;
                  if (o.depoAc(il)) {
                    Navigator.of(context).pop();
                    bildir(context, '${il.ad} deposu açıldı. Artık tırla toplu sipariş verebilirsin.', ikon: Icons.warehouse_rounded, renk: mavi);
                  } else {
                    bildir(context, 'Depo için ${tl(ucret)} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
                  }
                },
                child: Kutu(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Plaka(il.plaka),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(il.ad, style: baslikStili),
                        Text('${tl(gider)} / 30 dk • ${il.bolge}', style: bilgiStili),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(tl(ucret), style: TextStyle(fontWeight: FontWeight.w800, color: o.para >= ucret ? yazi1 : kirmizi, fontFeatures: rakam)),
                      if (subeli.contains(il.plaka))
                        const Cip('Şuben var', renk: yesil)
                      else if (merkezIller.contains(il.plaka))
                        const Cip('Büyük merkez', renk: altin),
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class LojistikSayfasi extends StatefulWidget {
  final Oyun o;
  const LojistikSayfasi(this.o, {super.key});

  @override
  State<LojistikSayfasi> createState() => _LojistikSayfasiState();
}

class _LojistikSayfasiState extends State<LojistikSayfasi> {
  Oyun get o => widget.o;
  bool diger = false;

  String _hedefAdi(Sevkiyat v) {
    if (v.hedefSube != null && v.hedefSube! < o.subeler.length) return o.subeler[v.hedefSube!].ad;
    if (v.hedefDepo != null && v.hedefDepo! < o.depolar.length) return o.depolar[v.hedefDepo!].ad;
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    final doluPalet = o.depolar.fold(0.0, (t, d) => t + d.doluPalet);
    final kapasite = o.depolar.fold(0.0, (t, d) => t + d.kapasitePalet);
    return ListView(padding: sayfaBoslugu, children: [
      Row(children: [
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Depo', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            Text('Al, depona koy, sat ya da dükkanlarına gönder.', style: bilgiStili),
          ]),
        ),
        Cip('${o.sevkiyatlar.length} sevkiyat yolda', renk: mavi, ikon: Icons.local_shipping_rounded),
      ]),
      if (o.ileriEkranlar) ...[
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Gosterge('Depolar', '${o.depolar.length}', Icons.warehouse_rounded, mavi, alt: kapasite > 0 ? '${_palet(doluPalet)}/${kapasite.round()} palet' : 'henüz yok')),
          const SizedBox(width: 10),
          Expanded(child: Gosterge('Stok değeri', tl(o.stokDegeri), Icons.inventory_2_rounded, altin, alt: 'raf + depo + yol')),
          const SizedBox(width: 10),
          Expanded(child: Gosterge('Depo gideri', tl(o.depolar.fold(0.0, (t, d) => t + o.depoGideri(d))), Icons.receipt_long_rounded, turuncu, alt: '30 dakikada')),
        ]),
      ],
      const Bolum('Depoya alış'),
      _Secenek(Icons.shopping_cart_checkout_rounded, yesil, 'Mal satın al', 'Depona ya da dükkanına sipariş ver',
          () => alttanAc(context, (_) => SiparisFormu(o, hedef: o.depolar.isEmpty ? null : Hedef.depo(o.depolar.first)))),
      if (o.ileriEkranlar)
        _Secenek(
            Icons.handshake_rounded,
            turuncu,
            'Tedarikçi firmalar',
            o.ticariBorclar.isNotEmpty
                ? 'Borcun ${tl(o.ticariBorcToplam)} • en yakın vade ${max(0, o.ticariBorclar.map((b) => b.vadeGunu).reduce(min) - o.bugun)} dk sonra'
                : '${o.anlasmalar.length} anlaşma • vadeli alım',
            () => alttanAc(context, (_) => TedarikcilerSayfasi(o))),
      const Bolum('Depodan satış ve gönderim'),
      _Secenek(Icons.local_shipping_rounded, mavi, 'Kendi dükkanlarıma gönder', 'Depodaki malı raflarına yolla',
          o.depolar.any((d) => d.stok.isNotEmpty) ? () => alttanAc(context, (_) => SevkFormu(o)) : null),
      EticaretGirisi(o),
      TicaretGirisi(o),
      IhaleGirisi(o),
      DisTicaretGirisi(o),
      if (o.ileriEkranlar)
        _Secenek(Icons.swap_horiz_rounded, mavi, 'Depolar arası aktar', 'Bir depodan ya da dükkandan diğerine taşı',
            () => alttanAc(context, (_) => TransferFormu(o))),
      if (o.ileriEkranlar) ...[
        const Bolum('Kendi dükkanlarım'),
        _Secenek(Icons.hub_rounded, mor, 'Stok kuralları', 'Tüm dükkanlar için otomatik sipariş ayarı',
            () => alttanAc(context, (_) => TopluYonetimSayfasi(o))),
        _Secenek(Icons.leaderboard_rounded, altin, 'Ürün raporu', 'Hangi ürün ne kadar satıyor, ne kazandırıyor',
            () => alttanAc(context, (_) => UrunRaporuSayfasi(o))),
        _Secenek(Icons.groups_rounded, mavi, 'Personel', '${o.ikToplamKisi} kişi çalışıyor',
            () => alttanAc(context, (_) => PersonelMerkeziSayfasi(o))),
      ] else ...[
        const SizedBox(height: 10),
        const SonraAcilir('Depo, fabrika, transfer ve stok kuralları'),
      ],
      if (o.ileriEkranlar) ...[
      Bolum('Depolarım',
          alt: 'Tırla toplu al, ucuza mal et, şubelere dağıt.',
          sag: TextButton.icon(onPressed: () => alttanAc(context, (_) => DepoAcFormu(o)), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Depo aç'))),
      if (o.depolar.isEmpty)
        Kutu(
          kenar: mavi,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Baslik(Icons.warehouse_rounded, 'Neden depo?', renk: mavi),
            const SizedBox(height: 10),
            const Text(
              'Dükkanın rafı yaklaşık 12 dakikalık mal alır; her seferinde kamyonetle az az almak pahalıdır. '
              'Depoda 60 palet saklarsın: tırla toplu alım %5-8 indirim getirir, üretim bölgesinden (ör. Antalya hali, Konya un fabrikası) '
              'ucuza alıp şubelerine dağıtırsın.',
              style: TextStyle(color: yazi2, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            OyunButonu(renk: mavi, ikon: Icons.add_business_rounded, onTap: () => alttanAc(context, (_) => DepoAcFormu(o)), child: const Text('DEPO AÇ')),
          ]),
        ),
      for (final d in o.depolar) Padding(padding: const EdgeInsets.only(bottom: 12), child: _DepoKarti(o, d)),
      ],
      if (o.sevkiyatlar.isNotEmpty) ...[
        const Bolum('Yoldaki sevkiyatlar'),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OyunButonu(
            renk: altin,
            yukseklik: 44,
            ikon: Icons.smart_display_rounded,
            onTap: () => reklamIzle(context, o.sevkiyatlariGetir, 'Bütün sevkiyatlar teslim edildi.'),
            child: const Text('REKLAM İZLE, HEMEN GELSİN'),
          ),
        ),
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            for (final (i, v) in o.sevkiyatlar.indexed) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Text(meslekBul(v.urun).ikon, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text('${_adet(v.adet)} ${meslekBul(v.urun).sektor.urun} → ${_hedefAdi(v)}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 13.5)),
                        ),
                        if (v.soguk) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.ac_unit_rounded, size: 14, color: mavi)),
                        if (v.gecikiyor) const Padding(padding: EdgeInsets.only(left: 4), child: Cip('Gecikiyor', renk: kirmizi)),
                      ]),
                      Text('${v.kaynak}${v.araclar.isEmpty ? '' : ' • ${v.araclar}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5)),
                      const SizedBox(height: 6),
                      Ilerleme(v.ilerleme, renk: mavi, kalinlik: 5),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Text(_gun(max(0, v.kalan) / gunSuresi * 24), style: const TextStyle(color: soluk, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ]),
              ),
            ],
          ]),
        ),
      ],
      if (o.ileriEkranlar) FabrikalarBolumu(o),
      const SizedBox(height: 12),
      TextButton.icon(
        onPressed: () => setState(() => diger = !diger),
        icon: Icon(diger ? Icons.expand_less_rounded : Icons.expand_more_rounded),
        label: Text(diger ? 'ALIŞ FİYATLARINI GİZLE' : 'ALIŞ FİYATLARINI GÖSTER'),
      ),
      if (diger) ...[
      const Bolum('Tedarik fiyatları', alt: 'Dükkanına teslim birim maliyetiyle en iyi tedarikçiler.'),
      for (final z in o.zincirler) Padding(padding: const EdgeInsets.only(bottom: 10), child: _TedarikKarti(o, z)),
      if (o.ileriEkranlar) ...[
      const Bolum('Toptan piyasa', alt: 'Sektörlerin toptan fiyat seviyesi (son 30 dakika).'),
      Kutu(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Column(children: [
          for (final s in sektorler)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Text(s.ikon, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(child: Text(s.ad, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
                MiniGrafik(o.piyasaGecmisi[s.ad]!, renk: o.piyasa[s.ad]! <= 1 ? yesil : kirmizi),
                const SizedBox(width: 10),
                SizedBox(
                  width: 52,
                  child: Text(
                    '${o.piyasa[s.ad]! >= 1 ? '+' : ''}${((o.piyasa[s.ad]! - 1) * 100).toStringAsFixed(0)}%',
                    textAlign: TextAlign.end,
                    style: TextStyle(color: o.piyasa[s.ad]! <= 1 ? yesil : kirmizi, fontWeight: FontWeight.w800, fontFeatures: rakam),
                  ),
                ),
              ]),
            ),
        ]),
      ),
      ],
      ],
    ]);
  }
}

/// Depo sayfasındaki tek satırlık işlem; [onTap] yoksa soluk görünür.
class _Secenek extends StatelessWidget {
  final IconData ikon;
  final Color renk;
  final String ad, aciklama;
  final VoidCallback? onTap;
  const _Secenek(this.ikon, this.renk, this.ad, this.aciklama, this.onTap);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? 0.5 : 1,
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Icon(ikon, color: renk, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ad, style: baslikStili.copyWith(fontSize: 14)),
                    Text(aciklama, style: bilgiStili.copyWith(fontSize: 11.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: soluk),
              ]),
            ),
          ),
        ),
      );
}

class _DepoKarti extends StatelessWidget {
  final Oyun o;
  final Depo d;
  const _DepoKarti(this.o, this.d);

  @override
  Widget build(BuildContext context) {
    final doluluk = d.doluPalet / d.kapasitePalet;
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Plaka(d.plaka),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.ad, style: baslikStili.copyWith(fontSize: 16)),
              Text('Sv. ${d.seviye} • ${d.kapasitePalet.round()} palet • ${tl(o.depoGideri(d))} / 30 dk', style: bilgiStili),
            ]),
          ),
          if (d.soguk) const Cip('Soğuk hava', renk: mavi, ikon: Icons.ac_unit_rounded),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Ilerleme(doluluk, renk: doluluk > 0.9 ? turuncu : mavi, kalinlik: 9)),
          const SizedBox(width: 10),
          Text('${_palet(d.doluPalet)} / ${d.kapasitePalet.round()}', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
        ]),
        const SizedBox(height: 8),
        if (d.stok.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Depo boş.', style: bilgiStili))
        else
          for (final e in d.stok.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Text(meslekBul(e.key).ikon, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${meslekBul(e.key).ad} malı', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  ]),
                ),
                Text('${_adet(e.value)} ad. • ${tlKurus(d.maliyet[e.key] ?? 0)}',
                    style: const TextStyle(color: soluk, fontSize: 12.5, fontWeight: FontWeight.w600, fontFeatures: rakam)),
              ]),
            ),
        const Divider(height: 18),
        Row(children: [
          const Icon(Icons.smart_toy_rounded, size: 18, color: mor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Lojistik uzmanı', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text('Azalan malı en ucuz tedarikçiden sipariş eder • ${tl(lojistikUzmaniMaasi * o.endeks)} / 30 dk', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          Switch(value: d.otomatik, onChanged: (v) => o.depoOtomatik(d, v)),
        ]),
        if (!d.soguk) ...[
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.ac_unit_rounded, size: 18, color: mavi),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Soğuk hava deposu', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                Text('Bozulabilir mal 1,6 kat dayanır • elektrik ${tl(o.sogukEnerjiGideri(d))} / 30 dk', style: bilgiStili.copyWith(fontSize: 11.5)),
              ]),
            ),
            TextButton(
              onPressed: o.para >= o.sogukDepoUcreti(d) ? () => o.sogukDepoYap(d) : null,
              child: Text('Kur ${tl(o.sogukDepoUcreti(d))}'),
            ),
          ]),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OyunButonu(
              yukseklik: 42,
              onTap: () => alttanAc(context, (_) => SiparisFormu(o, hedef: Hedef.depo(d))),
              child: const Text('SİPARİŞ'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OyunButonu(
              yukseklik: 42,
              renk: mavi,
              onTap: d.stok.isEmpty ? null : () => alttanAc(context, (_) => SevkFormu(o, depo: d)),
              child: const Text('SEVK ET'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OyunButonu(
              yukseklik: 42,
              renk: turuncu,
              onTap: o.para >= o.depoBuyutmeUcreti(d) ? () => o.depoBuyut(d) : null,
              child: FittedBox(child: Text('BÜYÜT ${tl(o.depoBuyutmeUcreti(d))}')),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _TedarikKarti extends StatelessWidget {
  final Oyun o;
  final Zincir z;
  const _TedarikKarti(this.o, this.z);

  @override
  Widget build(BuildContext context) {
    final m = z.meslek;
    final s = z.subeler.first;
    final l = o.teklifler(m, s.plaka, s.kapasite.toDouble(), adetSiniri: 3);
    final g = o.piyasaGecmisi[m.sektor.ad]!;
    final degisim = g.length < 2 ? 0.0 : g.last / g.first - 1;
    return Kutu(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Row(children: [
          EmojiSimge(m.ikon, renk: m.sektor.renk, boyut: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m.ad} malı', style: baslikStili),
              Text('${tedarikciAdi(m)} • ${s.il.ad} teslim', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          MiniGrafik(g, renk: degisim <= 0 ? yesil : kirmizi),
          const SizedBox(width: 8),
          Text('${degisim >= 0 ? '+' : ''}${(degisim * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
              style: TextStyle(color: degisim <= 0 ? yesil : kirmizi, fontWeight: FontWeight.w800, fontSize: 12.5, fontFeatures: rakam)),
        ]),
        const SizedBox(height: 8),
        for (final t in l)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Icon(t == l.first ? Icons.verified_rounded : Icons.storefront_rounded, size: 15, color: t == l.first ? yesil : soluk),
              const SizedBox(width: 6),
              Expanded(child: Text('${ilBul(t.kaynak).ad} • ${bolgeNotu(m, t.kaynak)} • ${t.nakliye.km.round()} km', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
              Text(tlKurus(t.birimMaliyet), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam)),
            ]),
          ),
      ]),
    );
  }
}
