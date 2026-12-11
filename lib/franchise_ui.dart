// G12: Franchise ekranları. Finans sekmesindeki tek karttan açılır; 5 Mn değer + 3 şubeden önce görünmez.
// Karşı taraflar GERÇEK oyunculardır (sunucu: supabase/franchise.sql). Sunucu yoksa "sunucu kurulumu gerekli" yazar.
import 'package:flutter/material.dart';

import 'data.dart';
import 'franchise.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';
import 'trade.dart';

String _oran(double x) => '%${(x * 100).toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', ',')}';

/// Finans sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class FranchiseGirisi extends StatelessWidget {
  final Oyun o;
  const FranchiseGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.franchiseAcik) return const SizedBox.shrink();
    final y = o.franchiseYerel;
    final yeni = !y.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FranchiseSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(14),
          kenar: yeni ? altin : null,
          child: Row(children: [
            const Icon(Icons.storefront_rounded, color: altin),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Franchise', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  yeni
                      ? 'Yeni: başka oyuncuların markasıyla şube aç ya da markanı ver'
                      : '${y.baglar.length} franchise şuben • royalty geliri ${tl(y.gelir)}',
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

class FranchiseSayfasi extends StatefulWidget {
  final Oyun o;
  const FranchiseSayfasi(this.o, {super.key});

  @override
  State<FranchiseSayfasi> createState() => _FranchiseSayfasiState();
}

class _FranchiseSayfasiState extends State<FranchiseSayfasi> {
  int sekme = 0;
  List<FranchiseMarka>? markalar;
  String? hata;
  bool yukleniyor = false;

  @override
  void initState() {
    super.initState();
    _yenile();
  }

  Future<void> _yenile() async {
    if (!FranchiseServisi.acik) return;
    setState(() => yukleniyor = true);
    await FranchiseServisi.calis(widget.o, zorla: true);
    final (l, e) = await FranchiseServisi.pazar();
    if (!mounted) return;
    setState(() {
      markalar = l;
      hata = e;
      yukleniyor = false;
    });
  }

  Future<void> _sonuc(Future<String?> f, String tamam) async {
    final e = await f;
    if (!mounted) return;
    bildir(context, e ?? tamam, ikon: e == null ? Icons.check_circle_rounded : Icons.error_rounded, renk: e == null ? yesil : kirmizi);
    await _yenile();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([o, FranchiseServisi.veri, FranchiseServisi.baglanti]),
            builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
              Row(children: [
                IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                const SizedBox(width: 4),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Franchise', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                    Text('Gerçek oyuncuların markaları', style: bilgiStili),
                  ]),
                ),
                if (yukleniyor) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ]),
              if (!o.franchiseYerel.tanitildi) ...[
                const SizedBox(height: 8),
                Kutu(
                  kenar: altin,
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Franchise nedir?', style: baslikStili),
                    const SizedBox(height: 6),
                    const Text(
                      'Başka bir oyuncunun tanınmış markasıyla şube açarsın: giriş bedeli ve teminatı ticaret hesabından ödersin, '
                      'her ay sabit ücret + ciro komisyonu marka sahibine gider. Markanın bilinirliği müşterini artırır. '
                      'Büyüyünce kendi markanı franchise olarak verip royalty kazanabilirsin.',
                      style: bilgiStili,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: () => setState(() => o.franchiseYerel.tanitildi = true), child: const Text('Anladım')),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 10),
              ..._baglanti(),
              ...o.kurulmamisFranchiselar.map((b) => Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Kutu(
                      kenar: altin,
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Expanded(child: Text('${b.marka} (${ilBul(b.il).ad}) sözleşmen hazır; şubeyi kur.', style: bilgiStili)),
                        TextButton(
                          onPressed: () {
                            final e = o.franchiseSubesiKur(b);
                            bildir(context, e ?? 'Şube açıldı.', renk: e == null ? yesil : kirmizi);
                          },
                          child: const Text('Şubeyi kur'),
                        ),
                      ]),
                    ),
                  )),
              const SizedBox(height: 10),
              Row(children: [
                for (final (i, ad) in [(0, 'Markalar'), (1, 'Sözleşmelerim'), (2, 'Markam')])
                  Padding(padding: const EdgeInsets.only(right: 6), child: SecimCipi(ad, secili: sekme == i, renk: altin, onTap: () => setState(() => sekme = i))),
              ]),
              const SizedBox(height: 10),
              if (FranchiseServisi.baglanti.value == FranchiseBaglanti.hazir || markalar != null)
                ...switch (sekme) {
                  0 => _pazar(),
                  1 => _sozlesmeler(),
                  _ => _markam(),
                },
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _baglanti() {
    if (!FranchiseServisi.acik) {
      return [const Kutu(child: Text('Franchise çok oyunculudur: giriş yapınca açılır. Misafir modda kendi şirketin normal çalışır.', style: bilgiStili))];
    }
    final b = FranchiseServisi.baglanti.value;
    if (b == FranchiseBaglanti.kurulumYok) {
      return [
        const Kutu(
            kenar: altin,
            child: Text('Sunucu kurulumu gerekli: supabase/franchise.sql (ticaret.sql\'den sonra) Supabase SQL Editor\'de çalıştırılmalı.', style: bilgiStili))
      ];
    }
    if (b == FranchiseBaglanti.hata || hata != null) {
      return [Kutu(child: Text(hata ?? 'Bağlantı kurulamadı; tekrar dene.', style: bilgiStili))];
    }
    return const [];
  }

  // --- Markalar (pazar) ---

  List<Widget> _pazar() {
    final l = markalar ?? const <FranchiseMarka>[];
    if (l.isEmpty) return [const Kutu(child: Text('Şu an franchise veren oyuncu yok. Büyük zincirler marka açtıkça burada görünür.', style: bilgiStili))];
    return [
      for (final m in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () => alttanAc(context, (_) => _FranchiseAl(widget.o, m, onAl: (il) => _sonuc(FranchiseServisi.al(widget.o, m, il), '${m.marka} franchise\'ı alındı.'))),
            child: Kutu(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Baslik(Icons.storefront_rounded, m.marka,
                    renk: altin, alt: '${m.meslek} • ${m.sahipAd} • ${m.subeSayisi} şube + ${m.aktif} franchise', sag: Cip('İtibar ${m.itibar.round()}', renk: m.itibar >= 60 ? yesil : altin)),
                const SizedBox(height: 6),
                Text(
                  'Giriş ${tl(m.giris)} • aylık ${tl(m.aylik)} + ciro ${_oran(m.royalty)} • ${m.sureAy} ay • bilinirlik %${m.bilinirlik.round()}',
                  style: const TextStyle(color: soluk, fontSize: 11.5),
                ),
              ]),
            ),
          ),
        ),
    ];
  }

  // --- Sözleşmelerim (alan) ---

  List<Widget> _sozlesmeler() {
    final o = widget.o;
    final d = FranchiseServisi.veri.value;
    final l = d?.alinanlar ?? const <FranchiseSozlesme>[];
    return [
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Satir('Ticaret hesabı bakiyesi', tl(o.ticaretYerel.bakiye), alt: 'Aylık ücretler buradan tahsil edilir'),
          Satir('Ödenen franchise ücreti (toplam)', tl(o.franchiseYerel.gider)),
          if (o.franchiseYerel.bekleyen.isNotEmpty) Satir('Gönderilmeyi bekleyen ay sonu bildirimi', '${o.franchiseYerel.bekleyen.length}'),
        ]),
      ),
      const SizedBox(height: 8),
      if (l.isEmpty) const Kutu(child: Text('Henüz franchise sözleşmen yok. "Markalar"dan birini seç.', style: bilgiStili)),
      for (final s in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            kenar: s.ihlal >= 2 && s.aktif ? kirmizi : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Baslik(Icons.handshake_rounded, '${s.marka} • ${ilBul(s.il.clamp(1, 81)).ad}',
                  renk: s.aktif ? altin : soluk, alt: '${s.meslek} • marka sahibi ${s.karsiAd}', sag: Cip(s.aktif ? 'Aktif' : (s.durum == 'bitti' ? 'Bitti' : 'Feshedildi'), renk: s.aktif ? yesil : soluk)),
              const SizedBox(height: 6),
              Satir('Aylık + komisyon', '${tl(s.aylik)} + ${_oran(s.royalty)}'),
              Satir('Kalite standardı / en düşük seviye', '${s.kaliteStd.toStringAsFixed(1).replaceAll('.', ',')} yıldız / ${s.minSeviye}'),
              Satir('Teminat (emanette)', tl(s.teminat)),
              if (s.borc > 0) Satir('Borç', tl(s.borc), renk: kirmizi),
              Satir('İhlal', '${s.ihlal} / 3', renk: s.ihlal > 0 ? kirmizi : Colors.white, alt: 'Ödeme, kalite ya da seviye standardı altı'),
              Satir('Dönem', '${s.sonDonem} / ${s.sureAy} ay'),
              if (s.aktif)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _onayla('Sözleşmeyi feshet?', 'Erken fesihte teminatın (${tl(s.teminat)}) ceza olarak marka sahibine geçer. Şuben bağımsız devam eder.',
                        () => _sonuc(FranchiseServisi.feshet(o, s.id), 'Sözleşme feshedildi.')),
                    child: const Text('Feshet', style: TextStyle(color: kirmizi)),
                  ),
                ),
            ]),
          ),
        ),
    ];
  }

  // --- Markam (veren) ---

  List<Widget> _markam() {
    final o = widget.o;
    final d = FranchiseServisi.veri.value;
    final benim = d?.markalarim ?? const <FranchiseMarka>[];
    final zincirler = o.zincirler.where((z) => !z.subeler.any((s) => s.frz != null)).toList();
    return [
      Kutu(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Satir('Royalty geliri (toplam)', tl(o.franchiseYerel.gelir), renk: yesil),
          Satir('Marka itibarı', '${o.pazarlama.itibar.round()} / ${frVermeItibar.round()}', alt: 'Pazarlama ekranında kaliteli kampanyalarla yükselir'),
        ]),
      ),
      for (final m in benim) ...[
        const SizedBox(height: 8),
        Kutu(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Baslik(Icons.workspace_premium_rounded, m.marka,
                renk: altin, alt: '${m.meslek} • ${m.aktif} aktif franchise', sag: Cip(m.acik ? 'Açık' : 'Kapalı', renk: m.acik ? yesil : soluk)),
            for (final s in m.sozlesmeler)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                    child: Text(
                        '${s.karsiAd} • ${ilBul(s.il.clamp(1, 81)).ad} • ${s.aktif ? 'aktif' : s.durum} • ödenen ${tl(s.toplamOdenen)} • ihlal ${s.ihlal}${s.borc > 0 ? ' • borç ${tl(s.borc)}' : ''}',
                        style: const TextStyle(color: soluk, fontSize: 11.5)),
                  ),
                  if (s.aktif && s.ihlal >= 3)
                    TextButton(
                      onPressed: () => _onayla('Franchise\'ı feshet?', 'Teminat (${tl(s.teminat)}) sana geçer; alanın şubesi bağımsız devam eder.',
                          () => _sonuc(FranchiseServisi.feshet(o, s.id), 'Sözleşme feshedildi.')),
                      child: const Text('Feshet', style: TextStyle(color: kirmizi)),
                    ),
                ]),
              ),
            if (m.acik)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _onayla('Markayı yeni franchise\'a kapat?', 'Mevcut sözleşmeler süresi bitene kadar devam eder.',
                      () => _sonuc(FranchiseServisi.markaKapat(o, m.id), 'Marka yeni başvurulara kapandı.')),
                  child: const Text('Yeni franchise\'a kapat'),
                ),
              ),
          ]),
        ),
      ],
      for (final z in zincirler) ...[
        const SizedBox(height: 8),
        _MarkaFormu(o, z, onAc: (k) => _sonuc(FranchiseServisi.markaAc(o, z, k), '${z.ad} franchise vermeye açıldı.')),
      ],
    ];
  }

  void _onayla(String baslik, String metin, VoidCallback evet) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kartAcik,
        title: Text(baslik),
        content: Text(metin),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Vazgeç')),
          TextButton(
              onPressed: () {
                Navigator.of(c).pop();
                evet();
              },
              child: const Text('Evet')),
        ],
      ),
    );
  }
}

class _FranchiseAl extends StatefulWidget {
  final Oyun o;
  final FranchiseMarka m;
  final void Function(int il) onAl;
  const _FranchiseAl(this.o, this.m, {required this.onAl});

  @override
  State<_FranchiseAl> createState() => _FranchiseAlState();
}

class _FranchiseAlState extends State<_FranchiseAl> {
  int? il;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, m = widget.m;
    final uygun = [for (final x in iller) if (m.ilAcik(x.plaka)) x.plaka];
    il ??= uygun.contains(o.sube.plaka) ? o.sube.plaka : (uygun.isEmpty ? null : uygun.first);
    final secili = il;
    final engel = secili == null ? 'Bu markada boş il kalmadı.' : o.franchiseAlmaEngeli(m, secili);
    final meslek = meslekBul(m.meslek);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(m.marka, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        Text('${m.meslek} • marka sahibi ${m.sahipAd}', style: bilgiStili),
        const SizedBox(height: 10),
        Row(children: [
          const Text('İl', style: TextStyle(fontSize: 13)),
          const Spacer(),
          DropdownButton<int>(
            value: secili,
            dropdownColor: kartAcik,
            items: [for (final p in uygun) DropdownMenuItem(value: p, child: Text(ilBul(p).ad))],
            onChanged: (v) => setState(() => il = v),
          ),
        ]),
        Satir('Giriş bedeli', tl(m.giris), alt: 'Ticaret hesabından marka sahibine'),
        Satir('Teminat', tl(franchiseTeminati(m.aylik)), alt: 'Emanette; normal bitişte borç düşülüp iade'),
        if (secili != null) Satir('Şube kurulumu', tl(o.subeUcreti(ilBul(secili), meslek)), alt: 'Kendi kasandan'),
        Satir('Her ay', '${tl(m.aylik)} + ciro ${_oran(m.royalty)}'),
        Satir('Süre', '${m.sureAy} ay'),
        Satir('Standart', '${m.kaliteStd.toStringAsFixed(1).replaceAll('.', ',')} yıldız, en az seviye ${m.minSeviye}'),
        Satir('Marka etkisi', '+%${((franchiseMarkaBonusu(m.bilinirlik, m.itibar) - 1) * 100).round()} müşteri'),
        if (engel != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(engel, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
        const SizedBox(height: 10),
        OyunButonu(
          renk: altin,
          onTap: engel != null || secili == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  widget.onAl(secili);
                },
          child: const Text('FRANCHISE AL'),
        ),
      ]),
    );
  }
}

class _MarkaFormu extends StatefulWidget {
  final Oyun o;
  final Zincir z;
  final void Function(FranchiseKosullari k) onAc;
  const _MarkaFormu(this.o, this.z, {required this.onAc});

  @override
  State<_MarkaFormu> createState() => _MarkaFormuState();
}

class _MarkaFormuState extends State<_MarkaFormu> {
  late final FranchiseKosullari k = widget.o.franchiseOnerisi(widget.z);
  bool yalnizIllerim = false;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, z = widget.z;
    final engel = o.franchiseVermeEngeli(z);
    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Baslik(Icons.workspace_premium_outlined, '${z.ad} markasını ver', renk: engel == null ? altin : soluk, alt: '${z.meslek.ad} • ${z.subeler.length} şube'),
        if (engel != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(engel, style: bilgiStili))
        else ...[
          const SizedBox(height: 6),
          Text('Giriş bedeli: ${tl(k.giris)}', style: const TextStyle(fontSize: 13)),
          Slider(value: k.giris.clamp(0.0, 50000000.0), min: 0, max: 50000000, onChanged: (v) => setState(() => k.giris = (v / 10000).roundToDouble() * 10000)),
          Text('Aylık sabit ücret: ${tl(k.aylik)}', style: const TextStyle(fontSize: 13)),
          Slider(value: k.aylik.clamp(0.0, 5000000.0), min: 0, max: 5000000, onChanged: (v) => setState(() => k.aylik = (v / 1000).roundToDouble() * 1000)),
          Text('Ciro komisyonu: ${_oran(k.royalty)}', style: const TextStyle(fontSize: 13)),
          Slider(value: k.royalty, min: 0, max: frEnCokRoyalty, divisions: 30, onChanged: (v) => setState(() => k.royalty = (v * 200).round() / 200)),
          Text('Süre: ${k.sureAy} ay', style: const TextStyle(fontSize: 13)),
          Slider(value: k.sureAy.toDouble(), min: frEnAzSure.toDouble(), max: frEnCokSure.toDouble(), divisions: frEnCokSure - frEnAzSure, onChanged: (v) => setState(() => k.sureAy = v.round())),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Gelişmiş', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              children: [
                Text('Kalite standardı: ${k.kaliteStd.toStringAsFixed(1).replaceAll('.', ',')} yıldız', style: const TextStyle(fontSize: 13)),
                Slider(value: k.kaliteStd, min: frEnAzKalite, max: frEnCokKalite, divisions: 25, onChanged: (v) => setState(() => k.kaliteStd = (v * 10).round() / 10)),
                Text('En düşük işletme seviyesi: ${k.minSeviye}', style: const TextStyle(fontSize: 13)),
                Slider(value: k.minSeviye.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => k.minSeviye = v.round())),
                Text('İl başına franchise hakkı: ${k.ilHakki}${k.ilHakki == 1 ? ' (bölgesel tekel)' : ''}', style: const TextStyle(fontSize: 13)),
                Slider(value: k.ilHakki.toDouble(), min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => k.ilHakki = v.round())),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Yalnız şubem olan illerde ver', style: TextStyle(fontSize: 13)),
                  value: yalnizIllerim,
                  onChanged: (v) => setState(() {
                    yalnizIllerim = v;
                    k.bolgeler = v ? ({for (final s in z.subeler) s.plaka}.toList()..sort()) : [];
                  }),
                ),
              ],
            ),
          ),
          if (k.hata != null) Text(k.hata!, style: const TextStyle(color: kirmizi, fontSize: 12)),
          const SizedBox(height: 6),
          OyunButonu(
            yukseklik: 42,
            renk: altin,
            onTap: k.hata != null || !TicaretServisi.acik ? null : () => widget.onAc(k),
            child: const Text('MARKAYI FRANCHISE\'A AÇ'),
          ),
        ],
      ]),
    );
  }
}
