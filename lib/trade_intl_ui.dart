// G13: İthalat ve ihracat ekranları. Lojistik sekmesinden açılır; 12 Mn şirket değeri ve depo/fabrika olmadan görünmez
// (kademeli açılış). Ülkeler kurgusaldır. Varsayılanlar akıllıdır (en ucuz yol, en uygun hedef, bir konteyner);
// kur sabitleme ve hedef seçimi "Gelişmiş" altındadır.
import 'dart:math';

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
String _yuzde(double v) => '%${(v * 100).toStringAsFixed(v.abs() < 0.1 ? 1 : 0).replaceAll('.', ',')}';

IconData _modIkon(Tasima t) => switch (t) {
      Tasima.deniz => Icons.directions_boat_rounded,
      Tasima.kara => Icons.local_shipping_rounded,
      Tasima.hava => Icons.flight_rounded,
    };

/// Lojistik sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class DisTicaretGirisi extends StatelessWidget {
  final Oyun o;
  const DisTicaretGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.disTicaretAcik) return const SizedBox.shrink();
    final d = o.disTicaret;
    final yeni = !d.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DisTicaretSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: yeni ? mavi : null,
          child: Row(children: [
            const Icon(Icons.public_rounded, color: mavi, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('İthalat ve ihracat', style: baslikStili.copyWith(fontSize: 14)),
                Text(yeni ? 'Yeni: yurt dışından mal getir, ürünlerini ihraç et' : '${d.sevkiyatlar.length} sevkiyat yolda • ${d.sozlesmeler.length} ihracat sözleşmesi', style: bilgiStili.copyWith(fontSize: 11.5)),
              ]),
            ),
            if (yeni) const Cip('Yeni', renk: mavi),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class DisTicaretSayfasi extends StatefulWidget {
  final Oyun o;
  const DisTicaretSayfasi(this.o, {super.key});

  @override
  State<DisTicaretSayfasi> createState() => _DisTicaretSayfasiState();
}

class _DisTicaretSayfasiState extends State<DisTicaretSayfasi> {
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
              final d = o.disTicaret;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('İthalat ve ihracat', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Kurgusal ülkelerle dış ticaret', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!d.tanitildi) ...[const SizedBox(height: 8), _tanitim(d)],
                const SizedBox(height: 10),
                Row(children: [
                  for (final (i, ad) in const ['Pazar', 'Sevkiyatlar', 'Sözleşmeler'].indexed)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                        child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: mavi),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                ...switch (sekme) {
                  0 => _pazar(o),
                  1 => _sevkiyatlar(o),
                  _ => _sozlesmeler(o),
                },
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(DisTicaretDurumu d) => Kutu(
        kenar: mavi,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: mavi),
          const SizedBox(height: 8),
          const Text(
            '1) Pazar: her ülke bazı malları ucuza satar, bazılarına yüksek fiyat öder. İthal edilen mal depona/fabrikana girer; ihraç edilen mal stoğundan düşer.\n'
            '2) Maliyet = mal bedeli (döviz kuruyla) + nakliye (konteyner, TIR, hava kargo) + gümrük + beyan. Kur, gecikme ve gümrük kâr ya da zarar yaratabilir.\n'
            '3) İthalatta bedelin %30\'u siparişte, kalanı gelişte ödenir; para yetmezse mal gümrükte bekler. Liman ve lojistik gücü yüksek illerde nakliye ucuzlar.\n'
            'Ülkeler kurgusaldır; gerçek ülke ya da kur değildir.',
            style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 12.5, height: 1.4),
          ),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => d.tanitildi = true), child: const Text('Anladım'))),
        ]),
      );

  List<Widget> _pazar(Oyun o) => [
        Kutu(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Satir('Dolar', _fiyat(o.dolarKuru())),
            Satir('Reel kur endeksi', o.disKurOrani.toStringAsFixed(2).replaceAll('.', ','), alt: 'Döviz olayları ve haberler bunu oynatır'),
            Satir('İtibarın', '${o.ihaleDurumu.itibar.round()}/100', alt: 'Yüksek itibar gecikmeyi azaltır, sözleşme fiyatını artırır'),
          ]),
        ),
        const SizedBox(height: 10),
        for (final u in ulkeler) Padding(padding: const EdgeInsets.only(bottom: 8), child: _UlkeKarti(o, u)),
      ];

  List<Widget> _sevkiyatlar(Oyun o) {
    final d = o.disTicaret;
    return [
      if (d.sevkiyatlar.isEmpty) const Kutu(child: Text('Yolda sevkiyat yok. Pazar sekmesinden ülke seçip başla.', style: bilgiStili)),
      for (final s in d.sevkiyatlar)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            kenar: s.bekliyor ? turuncu : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(_modIkon(s.mod), color: s.ithalat ? mavi : yesil, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('${s.ithalat ? 'İthalat' : 'İhracat'} • ${malAdi(s.mal)} • ${_sayi(s.miktar)} ${malBirimi(s.mal)}', style: baslikStili.copyWith(fontSize: 13.5))),
              ]),
              const SizedBox(height: 4),
              Text(
                '${s.ulkeBilgisi.ad} • ${s.konteyner} ${tasimaTipleri[s.mod]!.birim} • ${s.bekliyor ? 'gümrükte ödeme bekliyor' : (o.bugun > s.tahmin ? 'gecikti' : 'tahmini ${max(0, s.tahmin - o.bugun)} gün')}'
                '${s.sozlesme >= 0 ? ' • sözleşmeli' : ''}',
                style: bilgiStili.copyWith(fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              Ilerleme(((o.bugun - s.baslangic) / max(1, s.tahmin - s.baslangic)).clamp(0.0, 1.0), renk: s.ithalat ? mavi : yesil, kalinlik: 5),
            ]),
          ),
        ),
      if (d.gecmis.isNotEmpty) const Bolum('Tamamlananlar'),
      for (final k in d.gecmis.reversed.take(20))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Kutu(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Icon(k.ithalat ? Icons.south_west_rounded : Icons.north_east_rounded, color: k.net >= 0 ? yesil : kirmizi, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('${malAdi(k.mal)} • ${ulkeBul(k.ulke).ad} • ${_sayi(k.miktar)}', style: bilgiStili.copyWith(fontSize: 12))),
              Text('${k.net >= 0 ? '+' : '-'}${tl(k.net.abs())}', style: TextStyle(color: k.net >= 0 ? yesil : kirmizi, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _sozlesmeler(Oyun o) {
    final d = o.disTicaret;
    final acik = [for (final t in acikIhracatTeklifleri(o.bugun)) if (!d.kabul.contains(t.id)) t];
    return [
      if (d.sozlesmeler.isNotEmpty) const Bolum('Yürüyen ihracat sözleşmeleri'),
      for (final c in d.sozlesmeler)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            kenar: c.termin - o.bugun <= 5 ? turuncu : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ulkeBul(c.ulke).ad} • ${malAdi(c.mal)}', style: baslikStili.copyWith(fontSize: 14)),
              Text('Kalan ${_sayi(c.kalan)} / ${_sayi(c.miktar)} ${malBirimi(c.mal)} • termin ${max(0, c.termin - o.bugun)} gün • birim ${_fiyat(c.birimTaban * o.disKur(ulkeBul(c.ulke)))}', style: bilgiStili.copyWith(fontSize: 11.5)),
              const SizedBox(height: 6),
              Ilerleme(1 - c.kalan / c.miktar, renk: yesil, kalinlik: 6),
              const SizedBox(height: 8),
              OyunButonu(
                renk: yesil,
                yukseklik: 42,
                ikon: Icons.north_east_rounded,
                onTap: c.kalan < 1 ? null : () => alttanAc(context, (_) => IhracatFormu(o, ulke: ulkeBul(c.ulke), mal: c.mal, sozlesme: c)),
                child: const Text('SEVK ET'),
              ),
            ]),
          ),
        ),
      const Bolum('Açık ihracat teklifleri', alt: 'Sabit fiyat, süresinde teslim; gecikmede indirim, tamamlanmazsa ceza ve itibar kaybı'),
      if (acik.isEmpty) const Kutu(child: Text('Şu an açık teklif yok; yenileri 15 günde bir gelir.', style: bilgiStili)),
      for (final t in acik)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${ulkeBul(t.ulke).ad} • ${malAdi(t.mal)}', style: baslikStili.copyWith(fontSize: 14))),
                Cip('${t.kapanis - o.bugun} gün kaldı', renk: altin),
              ]),
              const SizedBox(height: 2),
              Text('${_sayi(t.miktar)} ${malBirimi(t.mal)} • ${t.sure} gün içinde • birim ~${_fiyat(o.ihracatSozlesmeFiyati(t) * o.disKur(ulkeBul(t.ulke)))} (yerli ${_fiyat(o.disTaban(t.mal))})', style: bilgiStili.copyWith(fontSize: 11.5)),
              const SizedBox(height: 8),
              OyunButonu(
                renk: altin,
                yukseklik: 42,
                ikon: Icons.handshake_rounded,
                onTap: () {
                  final h = o.ihracatSozlesmeKabul(t.id);
                  bildir(context, h ?? 'Sözleşme imzalandı.', ikon: h == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: h == null ? yesil : kirmizi);
                },
                child: const Text('SÖZLEŞMEYİ KABUL ET'),
              ),
            ]),
          ),
        ),
    ];
  }
}

class _UlkeKarti extends StatelessWidget {
  final Oyun o;
  final Ulke u;
  const _UlkeKarti(this.o, this.u);

  @override
  Widget build(BuildContext context) {
    final ucuz = u.uretir.keys.where(disTicaretMaliMi).toList();
    final talep = u.talep.keys.where(disTicaretMaliMi).toList();
    String ithal(String m) {
      final f = o.ithalatBirimFiyati(u, m), y = o.malDegeri(m, 34);
      return '${malAdi(m)} ${_fiyat(f)} (yerli ${y <= 0 ? '-' : _yuzde(f / y - 1)})';
    }

    String ihrac(String m) {
      final f = o.ihracatBirimFiyati(u, m) ?? 0, y = o.malDegeri(m, 34);
      return '${malAdi(m)} ${_fiyat(f)} (yerli ${y <= 0 ? '-' : _yuzde(f / y - 1)}) • kalan ${_sayi(o.disTicaret.kalanTalep(u, m, o.disPencere))}';
    }

    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(u.ad, style: baslikStili.copyWith(fontSize: 15))),
          Text('1 ${u.para} = ${_fiyat(o.ulkeParasiTl(u))}', style: bilgiStili.copyWith(fontSize: 11.5)),
        ]),
        Text(u.aciklama, style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          Cip('Gümrük ${_yuzde(u.gumruk)}'),
          Cip('Kur oynaklığı ${_yuzde(u.oynaklik)}', renk: u.oynaklik >= 0.09 ? kirmizi : soluk),
          for (final t in Tasima.values)
            if (u.yol(t)) Cip(tasimaTipleri[t]!.ad, renk: mavi, ikon: _modIkon(t)),
        ]),
        const SizedBox(height: 6),
        Text('Ucuz satar', style: bilgiStili.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700)),
        for (final m in ucuz) Text(ithal(m), style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 4),
        Text('Talep eder', style: bilgiStili.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700)),
        for (final m in talep) Text(ihrac(m), style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OyunButonu(renk: mavi, yukseklik: 42, ikon: Icons.south_west_rounded, onTap: () => alttanAc(context, (_) => IthalatFormu(o, ulke: u)), child: const FittedBox(child: Text('İTHAL ET'))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OyunButonu(renk: yesil, yukseklik: 42, ikon: Icons.north_east_rounded, onTap: () => alttanAc(context, (_) => IhracatFormu(o, ulke: u)), child: const FittedBox(child: Text('İHRAÇ ET'))),
          ),
        ]),
      ]),
    );
  }
}

class IthalatFormu extends StatefulWidget {
  final Oyun o;
  final Ulke ulke;
  const IthalatFormu(this.o, {super.key, required this.ulke});

  @override
  State<IthalatFormu> createState() => _IthalatFormuState();
}

class _IthalatFormuState extends State<IthalatFormu> {
  late Ulke u = widget.ulke;
  late String mal = _ilkMal(u);
  late Tasima mod = _ilkMod(u);
  int n = 1;
  bool kilit = false;
  String? yer;

  String _ilkMal(Ulke x) {
    final l = [...disTicaretMallari]..sort((a, b) => ithalatFaktoru(x, a).compareTo(ithalatFaktoru(x, b)));
    return l.first;
  }

  Tasima _ilkMod(Ulke x) => Tasima.values.firstWhere(x.yol, orElse: () => Tasima.deniz);

  double get miktar => n * malPaletBasi(mal) * tasimaTipleri[mod]!.palet;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final mallar = [...disTicaretMallari]..sort((a, b) => ithalatFaktoru(u, a).compareTo(ithalatFaktoru(u, b)));
    final hedef = (yer == null ? null : o.disHedefleri(mal).where((h) => h.yer == yer).firstOrNull) ?? o.disVarsayilanHedef(mal, miktar, mod);
    final plaka = hedef?.plaka ?? o.sube.plaka;
    final t = o.ithalatTeklifi(u, mal, miktar, mod, plaka, kilit: kilit);
    final m = t.maliyet!;
    final birim = t.tutar / max(1.0, t.miktar);
    final fark = t.yerliFiyat <= 0 ? 0.0 : birim / t.yerliFiyat - 1;
    final risk = gecikmeOlasiligi(mod, u.mesafe, o.ihaleDurumu.itibar);
    String? sorun = t.sorun;
    if (sorun == null && hedef == null) sorun = 'Bu mal için boş yeri olan depo/fabrikan yok.';
    if (sorun == null && hedef != null && hedef.bosYer < miktar) sorun = 'Hedefte yer yok (boş ${hedef.bosYer.floor()}).';
    if (sorun == null && o.para < t.pesin) sorun = 'Peşinat ve nakliye için ${tl(t.pesin)} gerekli.';
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SayfaBasligi('İthalat', alt: u.ad, sol: const Simge(Icons.south_west_rounded, renk: mavi, boyut: 44)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final x in ulkeler)
                SecimCipi(x.ad, secili: x.id == u.id, renk: mavi, onTap: () => setState(() {
                      u = x;
                      if (!u.yol(mod)) mod = _ilkMod(u);
                    })),
            ]),
            const SizedBox(height: 8),
            DropdownButton<String>(
              value: mal,
              isExpanded: true,
              items: [
                for (final k in mallar) DropdownMenuItem(value: k, child: Text('${malAdi(k)} • ${_fiyat(o.ithalatBirimFiyati(u, k))}/${malBirimi(k)}${u.uretir.containsKey(k) ? ' (ucuz)' : ''}')),
              ],
              onChanged: (v) => setState(() => mal = v ?? mal),
            ),
            Wrap(spacing: 6, children: [
              for (final x in Tasima.values)
                if (u.yol(x)) SecimCipi(tasimaTipleri[x]!.ad, secili: mod == x, renk: mavi, alt: '${tasimaSuresi(x, u.mesafe, ilBul(plaka).veri)} gün', onTap: () => setState(() => mod = x)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              IconButton(onPressed: n > 1 ? () => setState(() => n--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
              Expanded(child: Text('$n ${tasimaTipleri[mod]!.birim} = ${_sayi(miktar)} ${malBirimi(mal)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              IconButton(onPressed: n < 10 ? () => setState(() => n++) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
            ]),
            Kutu(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Satir('Mal bedeli (kur ${t.kur.toStringAsFixed(2).replaceAll('.', ',')})', tl(m.mal)),
                Satir('Nakliye (${hedef == null ? ilBul(plaka).ad : hedef.ad})', tl(m.nakliye)),
                Satir('Gümrük (${_yuzde(gumrukOrani(u, mal))})', tl(m.gumruk)),
                Satir('Beyan ücreti', tl(m.beyan)),
                if (m.prim > 0) Satir('Kur sabitleme primi', tl(m.prim)),
                Satir('Toplam maliyet', tl(m.toplam), kalin: true, renk: altin),
                Satir('Birim maliyet', _fiyat(birim), alt: 'yerli piyasa ${_fiyat(t.yerliFiyat)} (${fark <= 0 ? 'ucuz' : 'pahalı'} ${_yuzde(fark.abs())})', renk: fark <= 0 ? yesil : kirmizi),
                Satir('KDV (indirilecek)', tl(m.kdv)),
                Satir('Siparişte ödenir', tl(t.pesin), alt: 'kalan bedel + gümrük gelişte, güncel kurla'),
                Satir('Gecikme olasılığı', _yuzde(risk), alt: 'ülke para oynaklığı ±${_yuzde(u.oynaklik)}'),
              ]),
            ),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Gelişmiş', style: TextStyle(fontSize: 13, color: soluk)),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Kur sabitleme', style: TextStyle(fontSize: 13)),
                    subtitle: Text('%1,5 primle bütün bedeli sipariş kuruyla öde; kur riskini kapat', style: bilgiStili.copyWith(fontSize: 11.5)),
                    value: kilit,
                    onChanged: (v) => setState(() => kilit = v),
                  ),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final h in o.disHedefleri(mal))
                      SecimCipi(h.ad, secili: hedef?.yer == h.yer, alt: '${ilBul(h.plaka).ad} • boş ${h.bosYer.floor()}', onTap: () => setState(() => yer = h.yer)),
                  ]),
                ],
              ),
            ),
            if (sorun != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
            OyunButonu(
              renk: mavi,
              ikon: Icons.south_west_rounded,
              onTap: sorun != null || hedef == null
                  ? null
                  : () {
                      final h = o.ithalatSiparisVer(u, mal, miktar, mod, hedef.yer, kilit: kilit);
                      if (h != null) {
                        bildir(context, h, ikon: Icons.error_rounded, renk: kirmizi);
                      } else {
                        Navigator.of(context).pop();
                        bildir(context, 'Sipariş verildi; sevkiyat yolda.', ikon: Icons.check_circle_rounded, renk: yesil);
                      }
                    },
              child: const Text('SİPARİŞ VER'),
            ),
          ]),
        ),
      ]),
    );
  }
}

class IhracatFormu extends StatefulWidget {
  final Oyun o;
  final Ulke ulke;
  final String? mal;
  final DisSozlesme? sozlesme;
  const IhracatFormu(this.o, {super.key, required this.ulke, this.mal, this.sozlesme});

  @override
  State<IhracatFormu> createState() => _IhracatFormuState();
}

class _IhracatFormuState extends State<IhracatFormu> {
  late Ulke u = widget.ulke;
  String? mal;
  Tasima? mod;
  double? miktar;
  String? yer;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final sz = widget.sozlesme;
    // İhraca açık mallar: stokta olan ve ülkenin talep ettiği.
    final adaylar = [for (final m in disTicaretMallari) if (widget.mal == null || m == widget.mal) if (u.talep.containsKey(m) && o.disKaynaklari(m).isNotEmpty) m];
    mal = adaylar.contains(mal) ? mal : (adaylar.isEmpty ? null : adaylar.first);
    final aktifMod = (mod != null && u.yol(mod!)) ? mod! : Tasima.values.firstWhere(u.yol, orElse: () => Tasima.deniz);
    final kaynaklar = mal == null ? <TicaretKaynagi>[] : (o.disKaynaklari(mal!)..sort((a, b) => b.miktar.compareTo(a.miktar)));
    final kaynak = kaynaklar.where((k) => k.yer == yer).firstOrNull ?? (kaynaklar.isEmpty ? null : kaynaklar.first);
    var enCok = 0.0;
    if (mal != null && kaynak != null) {
      final kapasite = 10 * malPaletBasi(mal!) * tasimaTipleri[aktifMod]!.palet;
      final talep = sz != null ? sz.kalan : o.disTicaret.kalanTalep(u, mal!, o.disPencere);
      enCok = [kaynak.miktar, talep, kapasite].reduce(min).floorToDouble();
    }
    final tek = mal == null ? 0.0 : malPaletBasi(mal!) * tasimaTipleri[aktifMod]!.palet;
    final secili = min(miktar ?? min(enCok, tek), enCok).floorToDouble();
    final t = (mal != null && kaynak != null) ? o.ihracatTeklifi(u, mal!, secili, aktifMod, kaynak, sozlesme: sz?.id ?? -1) : null;
    final risk = gecikmeOlasiligi(aktifMod, u.mesafe, o.ihaleDurumu.itibar);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SayfaBasligi(sz == null ? 'İhracat' : 'Sözleşmeli ihracat', alt: u.ad, sol: const Simge(Icons.north_east_rounded, renk: yesil, boyut: 44)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (sz == null)
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in ulkeler) SecimCipi(x.ad, secili: x.id == u.id, renk: yesil, onTap: () => setState(() => u = x)),
              ]),
            if (adaylar.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('${u.ad} için ihraç edebileceğin stok yok. Talep ettiği ürünler Pazar sekmesinde; fabrika ya da depo stoğunda bulunmalı.', style: bilgiStili),
              )
            else ...[
              DropdownButton<String>(
                value: mal,
                isExpanded: true,
                items: [
                  for (final k in adaylar) DropdownMenuItem(value: k, child: Text('${malAdi(k)} • ${_fiyat(o.ihracatBirimFiyati(u, k) ?? 0)}/${malBirimi(k)}')),
                ],
                onChanged: (v) => setState(() {
                  mal = v;
                  miktar = null;
                  yer = null;
                }),
              ),
              Wrap(spacing: 6, children: [
                for (final x in Tasima.values)
                  if (u.yol(x)) SecimCipi(tasimaTipleri[x]!.ad, secili: aktifMod == x, renk: yesil, alt: '${tasimaSuresi(x, u.mesafe, ilBul(kaynak?.plaka ?? o.sube.plaka).veri)} gün', onTap: () => setState(() => mod = x)),
              ]),
              const SizedBox(height: 8),
              MiktarSecici(deger: secili, enCok: enCok, onChanged: (v) => setState(() => miktar = v), etiket: (v) => '${_sayi(v)} ${malBirimi(mal!)}'),
              if (t != null)
                Kutu(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    Satir('Tahmini gelir (kur ${t.kur.toStringAsFixed(2).replaceAll('.', ',')})', tl(t.malBedeli)),
                    Satir('Malın maliyeti', tl(secili * (kaynak?.birimMaliyet ?? 0))),
                    Satir('Nakliye + belge', tl(t.pesin), alt: '${t.konteyner} ${tasimaTipleri[aktifMod]!.birim} • ${t.sure} gün'),
                    Satir('Tahmini kâr', tl(t.tutar), kalin: true, renk: t.tutar >= 0 ? yesil : kirmizi, alt: 'yerli piyasa ${_fiyat(t.yerliFiyat)}/${malBirimi(mal!)}'),
                    Satir('Gecikme olasılığı', _yuzde(risk), alt: 'gelişte kur değişirse gelir de değişir'),
                    if (sz != null) Satir('Sözleşme', '${_sayi(sz.kalan)} kaldı', alt: 'termin ${max(0, sz.termin - o.bugun)} gün; geç gelirse indirim'),
                  ]),
                ),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Gelişmiş', style: TextStyle(fontSize: 13, color: soluk)),
                  children: [
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final k in kaynaklar)
                        SecimCipi(k.ad, secili: kaynak?.yer == k.yer && kaynak?.kalite == k.kalite, alt: '${ilBul(k.plaka).ad} • ${_sayi(k.miktar)}', onTap: () => setState(() => yer = k.yer)),
                    ]),
                  ],
                ),
              ),
              if (t?.sorun != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t!.sorun!, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
              OyunButonu(
                renk: yesil,
                ikon: Icons.north_east_rounded,
                onTap: t == null || t.sorun != null || kaynak == null
                    ? null
                    : () {
                        final h = o.ihracatSevkEt(u, mal!, secili, aktifMod, kaynak, sozlesme: sz?.id ?? -1);
                        if (h != null) {
                          bildir(context, h, ikon: Icons.error_rounded, renk: kirmizi);
                        } else {
                          Navigator.of(context).pop();
                          bildir(context, 'Sevkiyat yola çıktı.', ikon: Icons.check_circle_rounded, renk: yesil);
                        }
                      },
                child: const Text('SEVK ET'),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
