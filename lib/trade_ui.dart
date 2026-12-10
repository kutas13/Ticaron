// G09: Oyuncular arası ticaret pazarı ekranları. Lojistik sekmesinden açılır (kademeli: depo/fabrika ve
// 3 Mn şirket değeriyle). Karşı taraflar gerçek oyunculardır; görünen bilgi yalnız şirket adı, şehir, puan
// ve işlem sayısıdır. Sunucu kurulu değil, çevrimdışı ya da misafirse açıklama gösterir, oyunu etkilemez.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';
import 'trade.dart';

String _mik(double x) {
  if (x >= 1000) return tl(x).substring(1);
  final s = x.toStringAsFixed(x == x.roundToDouble() ? 0 : 1);
  return s.replaceAll('.', ',');
}

String _kurus(double v) => v.abs() >= 1000 ? tl(v) : '₺${v.toStringAsFixed(2).replaceAll('.', ',')}';

double? _sayi(String s) {
  var t = s.trim().replaceAll(' ', '').replaceAll('₺', '');
  if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
  return double.tryParse(t);
}

/// Oyuncunun mal tutabildiği iller (fabrika ve depo); yoksa merkez dükkânın ili.
List<int> _illerim(Oyun o) {
  final s = <int>{for (final f in o.fabrikalar) f.plaka, for (final d in o.depolar) d.plaka};
  return s.isEmpty ? [o.sube.plaka] : (s.toList()..sort());
}

String _malYazi(String mal, int k) => '${malAdi(mal)}${k == 1 ? '' : ' (${kaliteAdlari[k].toLowerCase()})'}';

/// Lojistik sekmesindeki giriş kartı. Kilitliyken hiçbir şey göstermez.
class TicaretGirisi extends StatelessWidget {
  final Oyun o;
  const TicaretGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.ticaretAcik) return const SizedBox.shrink();
    final t = o.ticaretYerel;
    final yeni = !t.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicaretSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: yeni ? yesil : null,
          child: Row(children: [
            const Icon(Icons.storefront_rounded, color: yesil, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ticaret pazarı', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  yeni
                      ? 'Yeni: diğer oyunculara mal sat, onlardan al'
                      : 'Hesap ${tl(t.bakiye)}${t.mallar.isEmpty ? '' : ' • ${t.mallar.length} mal'}${t.kuyruk.isEmpty ? '' : ' • ${t.kuyruk.length} bekleyen'}',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (yeni) const Cip('Yeni', renk: yesil),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class TicaretSayfasi extends StatefulWidget {
  final Oyun o;
  const TicaretSayfasi(this.o, {super.key});

  @override
  State<TicaretSayfasi> createState() => _TicaretSayfasiState();
}

class _TicaretSayfasiState extends State<TicaretSayfasi> {
  int sekme = 0;
  PazarFiltresi filtre = const PazarFiltresi();
  Future<(List<TicaretIlani>?, String?)>? _pazar;

  @override
  void initState() {
    super.initState();
    _tazele();
  }

  void _tazele() {
    TicaretServisi.calis(widget.o, zorla: true).then((_) {
      if (mounted) setState(_pazarGetir);
    });
  }

  void _pazarGetir() {
    _pazar = TicaretServisi.baglanti.value == TicaretBaglanti.hazir ? TicaretServisi.pazar(filtre) : null;
  }

  void _filtrele(PazarFiltresi f) => setState(() {
        filtre = f;
        _pazarGetir();
      });

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([o, TicaretServisi.baglanti, TicaretServisi.veri]),
            builder: (context, _) {
              final hazir = TicaretServisi.baglanti.value == TicaretBaglanti.hazir;
              final d = TicaretServisi.veri.value;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Ticaret pazarı', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Gerçek oyuncularla alım satım', style: bilgiStili),
                    ]),
                  ),
                  IconButton(tooltip: 'Yenile', onPressed: _tazele, icon: const Icon(Icons.refresh_rounded)),
                ]),
                if (!o.ticaretYerel.tanitildi) ...[const SizedBox(height: 8), _tanitim(o)],
                const SizedBox(height: 10),
                if (!hazir || d == null)
                  _durumKarti(o)
                else ...[
                  Row(children: [
                    for (final (i, ad) in const ['Pazar', 'Hesabım', 'İşlerim', 'Geçmiş'].indexed)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                          child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: yesil),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  ...switch (sekme) {
                    0 => _pazarSekmesi(o, d),
                    1 => _hesapSekmesi(o, d),
                    2 => _islerSekmesi(o, d),
                    _ => _gecmisSekmesi(o, d),
                  },
                ],
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(Oyun o) => Kutu(
        kenar: yesil,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: yesil),
          const SizedBox(height: 8),
          const Text(
            '1) Hesabım: kasadan ticaret hesabına para, depo/fabrikandan mal yatır.\n'
            '2) Pazar: ilan aç ya da başka oyuncunun ilanından al; pazarlık için teklif ver.\n'
            '3) Mal yola çıkar; gelince Hesabım\'dan depona/fabrikana çek.\n'
            'Her işlem sunucuda doğrulanır; karşı taraf gerçek oyuncudur.',
            style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 12.5, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
                onPressed: () => setState(() {
                      o.ticaretYerel.tanitildi = true;
                    }),
                child: const Text('Anladım')),
          ),
        ]),
      );

  Widget _durumKarti(Oyun o) {
    final kurulum = TicaretServisi.baglanti.value == TicaretBaglanti.kurulumYok;
    final yazi = TicaretServisi.aciklama();
    return Kutu(
      kenar: kurulum ? turuncu : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Baslik(kurulum ? Icons.dns_rounded : Icons.cloud_off_rounded, kurulum ? 'Sunucu kurulumu gerekli' : 'Pazar kullanılamıyor', renk: kurulum ? turuncu : soluk),
        const SizedBox(height: 8),
        Text(yazi.isEmpty ? 'Pazar yükleniyor…' : yazi, style: const TextStyle(color: Color(0xFFC9D0EC), fontSize: 13, height: 1.4)),
        if (o.ticaretYerel.kuyruk.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${o.ticaretYerel.kuyruk.length} işlem bekliyor; bağlantı gelince kendiliğinden tamamlanır, para/mal kaybolmaz.',
                style: bilgiStili),
          ),
        const SizedBox(height: 12),
        OyunButonu(renk: mavi, yukseklik: 44, ikon: Icons.refresh_rounded, onTap: _tazele, child: const Text('TEKRAR DENE')),
      ]),
    );
  }

  // --- Pazar ---

  List<Widget> _pazarSekmesi(Oyun o, TicaretDurumu d) {
    final f = filtre;
    PazarFiltresi yeni({String? tur, String? mal, int? il, int? kalite, double? puan, String? sira, bool turSil = false, bool malSil = false, bool ilSil = false, bool kaliteSil = false}) =>
        PazarFiltresi(
          tur: turSil ? null : (tur ?? f.tur),
          mal: malSil ? null : (mal ?? f.mal),
          il: ilSil ? null : (il ?? f.il),
          kalite: kaliteSil ? null : (kalite ?? f.kalite),
          puanMin: puan ?? f.puanMin,
          sira: sira ?? f.sira,
        );
    return [
      Row(children: [
        Expanded(
          child: OyunButonu(
            renk: yesil,
            yukseklik: 46,
            ikon: Icons.sell_rounded,
            onTap: () => alttanAc(context, (_) => IlanFormu(o, d, tur: 'sat')).then((_) => setState(_pazarGetir)),
            child: const FittedBox(child: Text('SATIŞ İLANI')),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OyunButonu(
            renk: mavi,
            yukseklik: 46,
            ikon: Icons.shopping_basket_rounded,
            onTap: () => alttanAc(context, (_) => IlanFormu(o, d, tur: 'al')).then((_) => setState(_pazarGetir)),
            child: const FittedBox(child: Text('ALIŞ İLANI')),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (ad, tur) in const [('Tümü', null), ('Satılık', 'sat'), ('Aranan', 'al')])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: SecimCipi(ad, secili: f.tur == tur, onTap: () => _filtrele(yeni(tur: tur, turSil: tur == null))),
            ),
          const SizedBox(width: 6),
          DropdownButton<String>(
            value: f.mal ?? '',
            underline: const SizedBox(),
            items: [
              const DropdownMenuItem(value: '', child: Text('Bütün mallar')),
              for (final m in ticaretMallari) DropdownMenuItem(value: m, child: Text(malAdi(m))),
            ],
            onChanged: (m) => _filtrele(yeni(mal: m, malSil: m == null || m.isEmpty)),
          ),
        ]),
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Gelişmiş', style: TextStyle(fontSize: 13, color: soluk)),
          children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (ad, s) in const [('En ucuz', 'fiyat'), ('En iyi puan', 'puan'), ('En yeni', 'yeni')])
                SecimCipi(ad, secili: f.sira == s, onTap: () => _filtrele(yeni(sira: s))),
              SecimCipi('Her kalite', secili: f.kalite == null, onTap: () => _filtrele(yeni(kaliteSil: true))),
              for (var k = 0; k < 3; k++) SecimCipi(kaliteAdlari[k], secili: f.kalite == k, onTap: () => _filtrele(yeni(kalite: k))),
              SecimCipi('Her il', secili: f.il == null, onTap: () => _filtrele(yeni(ilSil: true))),
              for (final p in _illerim(o)) SecimCipi(ilBul(p).ad, secili: f.il == p, onTap: () => _filtrele(yeni(il: p))),
              SecimCipi('4+ puan', secili: (f.puanMin ?? 0) >= 4, onTap: () => _filtrele(yeni(puan: (f.puanMin ?? 0) >= 4 ? 0 : 4))),
            ]),
            const SizedBox(height: 8),
          ],
        ),
      ),
      FutureBuilder<(List<TicaretIlani>?, String?)>(
        future: _pazar,
        builder: (context, s) {
          if (_pazar == null || s.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          }
          final (liste, hata) = s.data ?? (null, 'Pazar okunamadı.');
          if (liste == null) return Kutu(child: Text(hata ?? 'Pazar okunamadı.', style: bilgiStili));
          if (liste.isEmpty) {
            return const Kutu(
              child: Text('Bu filtreyle açık ilan yok. İlk ilanı sen aç: pazar yalnızca gerçek oyuncuların ilanlarından oluşur.',
                  style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 13, height: 1.4)),
            );
          }
          return Column(children: [
            for (final i in liste)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: IlanKarti(i, onTap: () => alttanAc(context, (_) => IlanSayfasi(o, i)).then((_) => setState(_pazarGetir))),
              ),
          ]);
        },
      ),
    ];
  }

  // --- Hesabım ---

  List<Widget> _hesapSekmesi(Oyun o, TicaretDurumu d) {
    final yolda = [for (final x in d.gecmis) if (!x.sattim && x.durum == 'yolda') x];
    final kuyruk = o.ticaretYerel.kuyruk;
    return [
      Row(children: [
        Expanded(child: Gosterge('Hesap', tl(d.bakiye), Icons.account_balance_wallet_rounded, yesil, alt: 'serbest')),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Emanette', tl(d.emanetPara), Icons.lock_rounded, altin, alt: 'ilan/teklif/teminat')),
        const SizedBox(width: 8),
        Expanded(child: Gosterge('Puanın', d.puanSayisi == 0 ? '-' : d.puan.toStringAsFixed(1).replaceAll('.', ','), Icons.star_rounded, altin, alt: '${d.islemSayisi} işlem')),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: OyunButonu(
              renk: yesil, yukseklik: 44, ikon: Icons.south_rounded, onTap: () => alttanAc(context, (_) => ParaFormu(o, d, yatir: true)), child: const FittedBox(child: Text('PARA YATIR'))),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OyunButonu(
              renk: mavi,
              yukseklik: 44,
              ikon: Icons.north_rounded,
              onTap: d.bakiye >= 0.01 ? () => alttanAc(context, (_) => ParaFormu(o, d, yatir: false)) : null,
              child: const FittedBox(child: Text('PARA ÇEK'))),
        ),
      ]),
      const SizedBox(height: 8),
      OyunButonu(
          renk: altin, yukseklik: 44, ikon: Icons.inventory_2_rounded, onTap: () => alttanAc(context, (_) => MalYatirFormu(o)), child: const FittedBox(child: Text('DEPO/FABRİKADAN MAL YATIR'))),
      const SizedBox(height: 6),
      Text(
        'Bugün yatırabileceğin ${tl(d.yatirmaKalan)} • işlem hacmi ${tl(d.hacimKalan)} • komisyon %1${d.yeniHesap ? ' • yeni hesap sınırları' : ''}',
        style: bilgiStili.copyWith(fontSize: 11),
      ),
      if (kuyruk.isNotEmpty) ...[
        const Bolum('Bekleyen işlemler', alt: 'Bağlantı gelince aynı anahtarla tamamlanır; para/mal kaybolmaz, çoğalmaz.'),
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            for (final b in kuyruk)
              Satir(b.tur == 'yatir' ? 'Yatırma' : 'Çekme', b.para ? tl(b.tutar) : '${_mik(b.miktar)} ${malAdi(b.mal!).toLowerCase()}', alt: b.uygulandi ? 'onay bekliyor' : 'sunucuya gidecek'),
          ]),
        ),
      ],
      const Bolum('Ticaret stoğum', alt: 'Sunucuda emanette duran mal (il bazında). Dokun: depona/fabrikana çek.'),
      if (d.stok.isEmpty)
        const Kutu(child: Text('Stok yok. Mal yatır ya da pazardan satın al.', style: bilgiStili))
      else
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          child: Column(children: [
            for (final s in d.stok)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_malYazi(s.mal, s.kalite), style: baslikStili.copyWith(fontSize: 13.5)),
                subtitle: Text('${ilBul(s.il).ad}${ticaretOmru(s.mal) != null && ticaretOmru(s.mal)! > 0 ? ' • bozulabilir' : ''}', style: bilgiStili),
                trailing: Text('${_mik(s.miktar)} ${malBirimi(s.mal)}', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
                onTap: () => alttanAc(context, (_) => MalCekFormu(o, s)),
              ),
          ]),
        ),
      if (yolda.isNotEmpty) ...[
        const Bolum('Yoldaki mal'),
        Kutu(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            for (final x in yolda)
              Satir('${_malYazi(x.mal, x.kalite)} → ${ilBul(x.varis).ad}', '${_mik(x.teslimMiktar)} ${malBirimi(x.mal)}',
                  alt: x.teslimZamani == null ? null : 'kalan ${sureYazi(max(0.0, x.teslimZamani!.difference(DateTime.now()).inSeconds.toDouble()))} • ${x.karsi}'),
          ]),
        ),
      ],
    ];
  }

  // --- İşlerim ---

  List<Widget> _islerSekmesi(Oyun o, TicaretDurumu d) {
    final ilanlar = [for (final i in d.ilanlar) if (i.acik) i];
    final giden = [for (final t in d.gidenTeklifler) if (t.acik) t];
    final soz = [for (final s in d.sozlesmeler) if (s.acik) s];
    final bos = ilanlar.isEmpty && giden.isEmpty && soz.isEmpty && d.gelenTeklifler.isEmpty;
    return [
      if (bos) const Kutu(child: Text('Açık ilanın, teklifin ya da sözleşmen yok.', style: bilgiStili)),
      if (d.gelenTeklifler.isNotEmpty) ...[
        const Bolum('Gelen teklifler', alt: 'Pazarlık: kabul et, karşı fiyat öner ya da reddet.'),
        for (final t in d.gelenTeklifler) Padding(padding: const EdgeInsets.only(bottom: 8), child: _TeklifKarti(o, t)),
      ],
      if (giden.isNotEmpty) ...[
        const Bolum('Verdiğim teklifler'),
        for (final t in giden) Padding(padding: const EdgeInsets.only(bottom: 8), child: _TeklifKarti(o, t)),
      ],
      if (ilanlar.isNotEmpty) ...[
        const Bolum('İlanlarım'),
        for (final i in ilanlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IlanKarti(i, onTap: () => alttanAc(context, (_) => IlanSayfasi(o, i))),
          ),
      ],
      if (soz.isNotEmpty) ...[
        const Bolum('Sözleşmeler ve düzenli tedarik'),
        for (final s in soz) Padding(padding: const EdgeInsets.only(bottom: 8), child: _SozlesmeKarti(o, s)),
      ],
    ];
  }

  // --- Geçmiş ---

  List<Widget> _gecmisSekmesi(Oyun o, TicaretDurumu d) {
    if (d.gecmis.isEmpty) return [const Kutu(child: Text('Henüz işlem yok.', style: bilgiStili))];
    return [
      for (final x in d.gecmis)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Cip(x.sattim ? 'Sattım' : 'Aldım', renk: x.sattim ? yesil : mavi),
                const SizedBox(width: 8),
                Expanded(child: Text(_malYazi(x.mal, x.kalite), style: baslikStili.copyWith(fontSize: 13.5), overflow: TextOverflow.ellipsis)),
                Text(tl(x.tutar), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
              ]),
              const SizedBox(height: 4),
              Text(
                '${_mik(x.miktar)} ${malBirimi(x.mal)} x ${_kurus(x.fiyat)} • ${ilBul(x.cikis).ad} → ${ilBul(x.varis).ad} • nakliye ${tl(x.nakliye)} (${x.odeyen == 'alici' ? 'alıcı' : 'satıcı'})'
                '${x.teslimMiktar < x.miktar - 0.001 ? ' • yolda bozulan ${_mik(x.miktar - x.teslimMiktar)}' : ''}${x.sozlesme != null ? ' • sözleşme' : ''}',
                style: bilgiStili.copyWith(fontSize: 11.5),
              ),
              Row(children: [
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                    onPressed: x.karsiId.isEmpty ? null : () => alttanAc(context, (_) => TicaretProfili(x.karsiId)),
                    child: Text(x.karsi.isEmpty ? 'kapanmış hesap' : x.karsi, overflow: TextOverflow.ellipsis),
                  ),
                ),
                if (x.durum == 'yolda') const Cip('Yolda', renk: mavi),
                if (x.geldi && !x.degerlendirdim)
                  TextButton(onPressed: () => alttanAc(context, (_) => DegerlendirmeFormu(o, x)), child: const Text('Değerlendir')),
                if (x.karsiId.isNotEmpty)
                  IconButton(
                    tooltip: 'Düzenli anlaşma öner',
                    onPressed: () => alttanAc(
                        context,
                        (_) => SozlesmeFormu(o, d,
                            karsiId: x.karsiId, karsiAd: x.karsi, mal: x.mal, kalite: x.kalite, satici: x.sattim, karsiIl: x.sattim ? x.varis : x.cikis, fiyat: x.fiyat)),
                    icon: const Icon(Icons.event_repeat_rounded, size: 20),
                  ),
              ]),
            ]),
          ),
        ),
    ];
  }
}

/// İlan satırı: mal, kalite, fiyat, kalan, karşı tarafın herkese açık bilgisi.
class IlanKarti extends StatelessWidget {
  final TicaretIlani i;
  final VoidCallback? onTap;
  const IlanKarti(this.i, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: i.benim ? ana : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Cip(i.satis ? 'Satılık' : 'Aranıyor', renk: i.satis ? yesil : mavi),
              const SizedBox(width: 8),
              Expanded(child: Text(_malYazi(i.mal, i.kalite), style: baslikStili.copyWith(fontSize: 14), overflow: TextOverflow.ellipsis)),
              Text('${_kurus(i.fiyat)}/${malBirimi(i.mal)}', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
            ]),
            const SizedBox(height: 4),
            Text(
              '${_mik(i.kalan)} ${malBirimi(i.mal)} • ${ilBul(i.il).ad}${i.enAz > 1 ? ' • en az ${_mik(i.enAz)}' : ''}${i.teklifSayisi > 0 ? ' • ${i.teklifSayisi} teklif' : ''}',
              style: bilgiStili.copyWith(fontSize: 11.5),
            ),
            if (i.sirket.isNotEmpty || i.benim)
              Row(children: [
                Expanded(
                  child: Text(i.benim ? 'Senin ilanın' : '${i.sirket} • ${ilBul(i.merkez).ad} • ${i.islemSayisi} işlem',
                      style: bilgiStili.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis),
                ),
                if (!i.benim && i.puanSayisi > 0) Yildizlar(i.puan, boyut: 13),
              ]),
          ]),
        ),
      );
}

/// İşlem düğmesi: bir kez basılır, sonuç bildirilir.
class _Gonder extends StatefulWidget {
  final String yazi, basari;
  final Color renk;
  final IconData? ikon;
  final Future<String?> Function()? islem;
  final bool kapat;
  const _Gonder(this.yazi, this.islem, {this.basari = 'Tamam.', this.renk = yesil, this.ikon, this.kapat = true});

  @override
  State<_Gonder> createState() => _GonderState();
}

class _GonderState extends State<_Gonder> {
  bool _mesgul = false;

  Future<void> _calis() async {
    setState(() => _mesgul = true);
    final nav = Navigator.of(context);
    final hata = await widget.islem!();
    if (!mounted) return;
    setState(() => _mesgul = false);
    bildir(context, hata ?? widget.basari,
        ikon: hata == null ? Icons.check_circle_rounded : Icons.error_outline_rounded, renk: hata == null ? yesil : kirmizi);
    if (hata == null && widget.kapat && nav.canPop()) nav.pop();
  }

  @override
  Widget build(BuildContext context) => OyunButonu(
        renk: widget.renk,
        yukseklik: 46,
        ikon: widget.ikon,
        onTap: widget.islem == null || _mesgul ? null : _calis,
        child: _mesgul ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : FittedBox(child: Text(widget.yazi)),
      );
}

class _Alan extends StatelessWidget {
  final TextEditingController c;
  final String etiket;
  final String? alt;
  final bool sayi;
  final int uzunluk;
  final VoidCallback? degisti;
  const _Alan(this.c, this.etiket, {this.alt, this.sayi = true, this.uzunluk = 140, this.degisti});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: sayi ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          maxLength: sayi ? null : uzunluk,
          onChanged: (_) => degisti?.call(),
          decoration: InputDecoration(labelText: etiket, helperText: alt, isDense: true, counterText: ''),
        ),
      );
}

Widget _ilSecici(String etiket, int deger, List<int> secenekler, ValueChanged<int> sec) {
  final l = {...secenekler, deger}.toList();
  return Row(children: [
    Expanded(child: Text(etiket, style: bilgiStili)),
    DropdownButton<int>(
      value: deger,
      items: [for (final p in l) DropdownMenuItem(value: p, child: Text(ilBul(p).ad))],
      onChanged: (p) {
        if (p != null) sec(p);
      },
    ),
  ]);
}

Widget _kaliteSecici(int k, ValueChanged<int> sec) => Wrap(spacing: 6, children: [
      for (var i = 0; i < 3; i++) SecimCipi(kaliteAdlari[i], secili: k == i, onTap: () => sec(i)),
    ]);

/// Satış ya da alış ilanı açma formu. Satışta mal ticaret stoğundan, alışta para hesaptan emanete alınır.
class IlanFormu extends StatefulWidget {
  final Oyun o;
  final TicaretDurumu d;
  final String tur;
  const IlanFormu(this.o, this.d, {super.key, required this.tur});

  @override
  State<IlanFormu> createState() => _IlanFormuState();
}

class _IlanFormuState extends State<IlanFormu> {
  late bool satis = widget.tur == 'sat';
  TicaretStokSatiri? stok;
  late String mal = ticaretMallari.first;
  int kalite = 1;
  late int il = _illerim(widget.o).first;
  int gun = 7;
  final miktar = TextEditingController(), fiyat = TextEditingController(), enAz = TextEditingController(text: '1'), aciklama = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (satis && widget.d.stok.isNotEmpty) _stokSec(widget.d.stok.first);
    _fiyatOner();
  }

  void _stokSec(TicaretStokSatiri s) {
    stok = s;
    mal = s.mal;
    kalite = s.kalite;
    il = s.il;
    miktar.text = s.miktar.floor().toString();
    _fiyatOner();
  }

  void _fiyatOner() {
    final b = widget.d.bant(mal, kalite);
    if (b != null) fiyat.text = b.ref.toStringAsFixed(2).replaceAll('.', ',');
  }

  @override
  void dispose() {
    for (final c in [miktar, fiyat, enAz, aciklama]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o, d = widget.d;
    final b = d.bant(mal, kalite);
    final m = _sayi(miktar.text) ?? 0, f = _sayi(fiyat.text) ?? 0;
    final tutar = m * f;
    String? sorun;
    if (satis && stok == null) {
      sorun = 'Önce Hesabım\'dan ticaret stoğuna mal yatır.';
    } else if (m <= 0) {
      sorun = 'Miktar gir.';
    } else if (satis && m > d.stokta(mal, kalite, il) + 1e-6) {
      sorun = 'Bu ilde o kadar stoğun yok.';
    } else if (!satis && tutar > d.bakiye + 0.005) {
      sorun = 'Alış ilanı için ${tl(tutar)} gerekir; hesabında ${tl(d.bakiye)} var.';
    } else if (b != null && !b.icinde(f)) {
      sorun = 'Fiyat ${_kurus(b.alt)} - ${_kurus(b.ust)} arasında olmalı.';
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(satis ? 'Satış ilanı' : 'Alış ilanı',
          alt: satis ? 'Mal ilan süresince emanette durur; kalanı iptalde döner.' : 'Bedel emanete alınır; nakliyeyi satıcı öder.'),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          if (satis)
            if (d.stok.isEmpty)
              const Text('Ticaret stoğun boş. Hesabım > Depo/fabrikadan mal yatır.', style: bilgiStili)
            else
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in d.stok)
                  SecimCipi(_malYazi(s.mal, s.kalite), alt: '${ilBul(s.il).ad} • ${_mik(s.miktar)}', secili: identical(s, stok), onTap: () => setState(() => _stokSec(s))),
              ])
          else ...[
            DropdownButton<String>(
              isExpanded: true,
              value: mal,
              items: [for (final x in ticaretMallari) DropdownMenuItem(value: x, child: Text(malAdi(x)))],
              onChanged: (x) => setState(() {
                if (x != null) mal = x;
                _fiyatOner();
              }),
            ),
            _kaliteSecici(kalite, (k) => setState(() {
                  kalite = k;
                  _fiyatOner();
                })),
            _ilSecici('Teslim ili', il, _illerim(o), (p) => setState(() => il = p)),
          ],
          const SizedBox(height: 10),
          _Alan(miktar, 'Miktar (${malBirimi(mal)})', degisti: () => setState(() {})),
          _Alan(fiyat, 'Birim fiyat (₺)', alt: b == null ? null : 'Piyasa ${_kurus(b.ref)} • izinli ${_kurus(b.alt)} - ${_kurus(b.ust)}', degisti: () => setState(() {})),
          _Alan(enAz, 'En az sipariş (toplu alımda kısmi doldurma)'),
          Wrap(spacing: 6, children: [
            for (final g in const [1, 3, 7, 14, 30]) SecimCipi('$g gün', secili: gun == g, onTap: () => setState(() => gun = g)),
          ]),
          const SizedBox(height: 10),
          _Alan(aciklama, 'Açıklama (isteğe bağlı)', sayi: false),
          Satir('Toplam', tl(tutar), kalin: true, alt: satis ? 'satıştan %1 komisyon kesilir' : 'emanete alınacak'),
          if (sorun != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
          const SizedBox(height: 12),
          _Gonder(
            'İLANI AÇ',
            sorun != null
                ? null
                : () => TicaretServisi.ilanAc(o,
                    tur: satis ? 'sat' : 'al', mal: mal, kalite: kalite, il: il, miktar: m, fiyat: f, enAz: min(m, max(1.0, _sayi(enAz.text) ?? 1.0)), gun: gun, aciklama: aciklama.text),
            basari: 'İlan açıldı.',
          ),
        ]),
      ),
    ]);
  }
}

/// İlan ayrıntısı: satın al / sat (kısmi), pazarlık teklifi, düzenli anlaşma önerisi; kendi ilanında iptal.
class IlanSayfasi extends StatefulWidget {
  final Oyun o;
  final TicaretIlani i;
  const IlanSayfasi(this.o, this.i, {super.key});

  @override
  State<IlanSayfasi> createState() => _IlanSayfasiState();
}

class _IlanSayfasiState extends State<IlanSayfasi> {
  late int il;
  double miktar = 0;
  bool pazarlik = false;
  final fiyat = TextEditingController(), mesaj = TextEditingController();

  TicaretDurumu get d => TicaretServisi.veri.value ?? const TicaretDurumu();

  @override
  void initState() {
    super.initState();
    final i = widget.i;
    final stokIlleri = _stokIlleri();
    il = i.satis ? _illerim(widget.o).first : (stokIlleri.isEmpty ? _illerim(widget.o).first : stokIlleri.first);
    miktar = min(i.kalan, max(i.enAz, _enCok())).floorToDouble();
    fiyat.text = i.fiyat.toStringAsFixed(2).replaceAll('.', ',');
  }

  List<int> _stokIlleri() => [for (final s in d.stok) if (s.mal == widget.i.mal && s.kalite == widget.i.kalite) s.il];

  double _enCok() => widget.i.satis ? widget.i.kalan : min(widget.i.kalan, d.stokta(widget.i.mal, widget.i.kalite, il));

  @override
  void dispose() {
    fiyat.dispose();
    mesaj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.o, i = widget.i;
    final enCok = _enCok().floorToDouble();
    final m = miktar.clamp(0, max(0.0, enCok)).toDouble();
    final f = pazarlik ? (_sayi(fiyat.text) ?? 0) : i.fiyat;
    final n = i.satis ? ticaretNakliyesi(i.mal, m, i.il, il) : ticaretNakliyesi(i.mal, m, il, i.il);
    final varan = ticaretYoldaKalan(i.mal, m, n.sure);
    final tutar = m * f;
    String? sorun;
    if (m <= 0 || m + 1e-6 < min(i.enAz, i.kalan)) {
      sorun = i.satis ? 'En az ${_mik(i.enAz)} ${malBirimi(i.mal)} alınabilir.' : 'Bu ilde yeterli ${malAdi(i.mal).toLowerCase()} stoğun yok (en az ${_mik(i.enAz)}).';
    } else if (i.satis && tutar + n.ucret > d.bakiye + 0.005) {
      sorun = 'Ticaret hesabında ${tl(tutar + n.ucret)} gerekir (${tl(d.bakiye)} var).';
    } else if (!i.satis && tutar * (1 - ticaretKomisyonu) < n.ucret) {
      sorun = 'Bedel nakliyeyi karşılamıyor.';
    } else if (pazarlik && d.bant(i.mal, i.kalite) != null && !d.bant(i.mal, i.kalite)!.icinde(f)) {
      final b = d.bant(i.mal, i.kalite)!;
      sorun = 'Teklif ${_kurus(b.alt)} - ${_kurus(b.ust)} arasında olmalı.';
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(_malYazi(i.mal, i.kalite), alt: '${i.satis ? 'Satılık' : 'Aranıyor'} • ${ilBul(i.il).ad}'),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          if (!i.benim)
            GestureDetector(
              onTap: () => alttanAc(context, (_) => TicaretProfili(i.sahip)),
              child: Kutu(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Amblem(i.logo, boyut: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.sirket, style: baslikStili.copyWith(fontSize: 14)),
                      Text('${ilBul(i.merkez).ad} • ${i.islemSayisi} işlem${i.puanSayisi > 0 ? ' • ${i.puanSayisi} değerlendirme' : ''}', style: bilgiStili.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                  if (i.puanSayisi > 0) Yildizlar(i.puan, boyut: 14),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Satir('Birim fiyat', '${_kurus(i.fiyat)}/${malBirimi(i.mal)}'),
          Satir('Kalan', '${_mik(i.kalan)} ${malBirimi(i.mal)}', alt: i.enAz > 1 ? 'en az ${_mik(i.enAz)}' : null),
          if (i.bitis != null) Satir('Bitiş', '${i.bitis!.day}.${i.bitis!.month} ${i.bitis!.hour.toString().padLeft(2, '0')}:${i.bitis!.minute.toString().padLeft(2, '0')}'),
          if (i.aciklama.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('"${i.aciklama}"', style: bilgiStili)),
          if (i.benim) ...[
            const SizedBox(height: 12),
            _Gonder('İLANI İPTAL ET', () => TicaretServisi.ilanIptal(o, i.id), renk: kirmizi, basari: 'İlan kapandı; emanet geri döndü.'),
          ] else ...[
            const Divider(height: 24),
            if (i.satis)
              _ilSecici('Teslim ili (depon/fabrikan)', il, _illerim(o), (p) => setState(() => il = p))
            else if (_stokIlleri().isEmpty)
              const Text('Bu maldan ticaret stoğunda yok. Önce Hesabım\'dan yatır.', style: bilgiStili)
            else
              _ilSecici('Malın çıkacağı il', il, _stokIlleri(), (p) => setState(() => il = p)),
            MiktarSecici(deger: m, enCok: enCok, onChanged: (v) => setState(() => miktar = v), etiket: (v) => '${_mik(v)} ${malBirimi(i.mal)}'),
            Satir('Nakliye', tl(n.ucret), alt: '${n.km.round()} km • ${n.araclar.isEmpty ? '-' : n.araclar} • ${sureYazi(n.sure)} • ${i.satis ? 'alıcı öder' : 'sen ödersin'}'),
            if (varan < m - 0.001) Satir('Yolda bozulma', '-${_mik(m - varan)}', renk: turuncu, alt: ticaretSoguk(i.mal) ? 'soğuk zincirle' : 'normal araçla'),
            Satir(i.satis ? 'Ödeyeceğin' : 'Eline geçecek', tl(i.satis ? tutar + n.ucret : tutar * (1 - ticaretKomisyonu) - n.ucret), kalin: true),
            Row(children: [
              Expanded(child: Text('Pazarlık yap (teklif ver)', style: bilgiStili)),
              Switch(value: pazarlik, onChanged: (v) => setState(() => pazarlik = v)),
            ]),
            if (pazarlik) ...[
              _Alan(fiyat, 'Önerdiğin birim fiyat (₺)', degisti: () => setState(() {})),
              _Alan(mesaj, 'Mesaj (isteğe bağlı)', sayi: false, uzunluk: 200),
            ],
            if (sorun != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
            pazarlik
                ? _Gonder('TEKLİF GÖNDER', sorun != null ? null : () => TicaretServisi.teklifVer(o, i, m, f, il, mesaj.text),
                    renk: altin, basari: 'Teklif gönderildi; ${i.satis ? 'bedel' : 'mal'} emanette.')
                : _Gonder(i.satis ? 'SATIN AL' : 'SAT', sorun != null ? null : () => TicaretServisi.ilanDoldur(o, i, m, il),
                    basari: i.satis ? 'Satın alındı; mal yola çıktı.' : 'Satıldı; mal yola çıktı.'),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => alttanAc(
                  context,
                  (_) => SozlesmeFormu(o, d,
                      karsiId: i.sahip, karsiAd: i.sirket, mal: i.mal, kalite: i.kalite, satici: !i.satis, karsiIl: i.il, fiyat: i.fiyat)),
              icon: const Icon(Icons.event_repeat_rounded),
              label: const Text('Düzenli tedarik anlaşması öner'),
            ),
          ],
        ]),
      ),
    ]);
  }
}

class _TeklifKarti extends StatelessWidget {
  final Oyun o;
  final PazarlikTeklifi t;
  const _TeklifKarti(this.o, this.t);

  @override
  Widget build(BuildContext context) {
    final bekle = t.gelen ? t.karsi : t.bekliyor;
    return Kutu(
      padding: const EdgeInsets.all(12),
      kenar: t.benKabulEderim ? altin : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${_malYazi(t.mal, t.kalite)} • ${_mik(t.miktar)} ${malBirimi(t.mal)}', style: baslikStili.copyWith(fontSize: 13.5))),
          Text(_kurus(t.gecerliFiyat), style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: rakam)),
        ]),
        Text(
          '${t.gelen ? 'Gönderen' : 'İlan sahibi'}: ${t.karsiAd}${t.gelen && t.islemSayisi > 0 ? ' (${t.islemSayisi} işlem)' : ''} • ilan fiyatı ${_kurus(t.ilanFiyat)}'
          '${t.karsi ? ' • karşı teklif ${_kurus(t.karsiFiyat ?? t.fiyat)} (ilk ${_kurus(t.fiyat)})' : ''}',
          style: bilgiStili.copyWith(fontSize: 11.5),
        ),
        if (t.mesaj.isNotEmpty) Text('"${t.mesaj}"', style: bilgiStili.copyWith(fontSize: 11.5)),
        if (t.karsiMesaj.isNotEmpty) Text('Cevap: "${t.karsiMesaj}"', style: bilgiStili.copyWith(fontSize: 11.5)),
        if (bekle) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Karşı tarafın cevabı bekleniyor.', style: bilgiStili.copyWith(fontSize: 11.5))),
        const SizedBox(height: 8),
        Row(children: [
          if (t.benKabulEderim) ...[
            Expanded(child: _Gonder('KABUL', () => TicaretServisi.teklifKabul(o, t.id), basari: 'Anlaşıldı; mal yola çıktı.', kapat: false)),
            const SizedBox(width: 6),
          ],
          if (t.gelen && t.bekliyor) ...[
            Expanded(
              child: OyunButonu(
                  renk: altin, yukseklik: 46, onTap: () => alttanAc(context, (_) => _KarsiTeklifFormu(o, t)), child: const FittedBox(child: Text('KARŞI FİYAT'))),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: _Gonder(t.gelen ? 'REDDET' : 'GERİ ÇEK', () => TicaretServisi.teklifReddet(o, t.id), renk: kirmizi, basari: 'Teklif kapandı; emanet iade edildi.', kapat: false),
          ),
        ]),
      ]),
    );
  }
}

class _KarsiTeklifFormu extends StatefulWidget {
  final Oyun o;
  final PazarlikTeklifi t;
  const _KarsiTeklifFormu(this.o, this.t);

  @override
  State<_KarsiTeklifFormu> createState() => _KarsiTeklifFormuState();
}

class _KarsiTeklifFormuState extends State<_KarsiTeklifFormu> {
  late final fiyat = TextEditingController(text: ((widget.t.fiyat + widget.t.ilanFiyat) / 2).toStringAsFixed(2).replaceAll('.', ','));
  final mesaj = TextEditingController();

  @override
  void dispose() {
    fiyat.dispose();
    mesaj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _sayi(fiyat.text) ?? 0;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi('Karşı teklif', alt: 'Teklif ${_kurus(widget.t.fiyat)} • ilanın ${_kurus(widget.t.ilanFiyat)}'),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(children: [
          _Alan(fiyat, 'Birim fiyat (₺)', degisti: () => setState(() {})),
          _Alan(mesaj, 'Mesaj (isteğe bağlı)', sayi: false, uzunluk: 200),
          _Gonder('GÖNDER', f <= 0 ? null : () => TicaretServisi.karsiTeklif(widget.o, widget.t.id, f, mesaj.text), renk: altin, basari: 'Karşı teklif gönderildi.'),
        ]),
      ),
    ]);
  }
}

class _SozlesmeKarti extends StatelessWidget {
  final Oyun o;
  final TicaretSozlesmesi s;
  const _SozlesmeKarti(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final teklif = s.durum == 'teklif';
    return Kutu(
      padding: const EdgeInsets.all(12),
      kenar: teklif && !s.onerenBenim ? altin : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Cip(s.saticiyim ? 'Tedarikçiyim' : 'Alıcıyım', renk: s.saticiyim ? yesil : mavi),
          const SizedBox(width: 8),
          Expanded(child: Text(_malYazi(s.mal, s.kalite), style: baslikStili.copyWith(fontSize: 13.5), overflow: TextOverflow.ellipsis)),
          Text(teklif ? 'Öneri' : '${s.yapilan}/${s.toplam}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        Text(
          '${s.karsi} • ${_mik(s.miktar)} ${malBirimi(s.mal)} x ${_kurus(s.fiyat)} • ${s.periyot} günde bir • ${ilBul(s.saticiIl).ad} → ${ilBul(s.aliciIl).ad}',
          style: bilgiStili.copyWith(fontSize: 11.5),
        ),
        Text('Teminat ${tl(s.teminat)} (her taraf) • senin emanette ${tl(s.benimTeminat)}${s.sonOlay.isEmpty ? '' : ' • son: ${s.sonOlay.replaceAll('_', ' ')}'}',
            style: bilgiStili.copyWith(fontSize: 11.5)),
        if (!teklif && s.toplam > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Ilerleme(s.yapilan / s.toplam, renk: yesil, kalinlik: 5)),
        if (s.mesaj.isNotEmpty) Text('"${s.mesaj}"', style: bilgiStili.copyWith(fontSize: 11.5)),
        const SizedBox(height: 8),
        Row(children: [
          if (teklif && !s.onerenBenim) ...[
            Expanded(child: _Gonder('KABUL', () => TicaretServisi.sozlesmeYanit(o, s.id, true), basari: 'Sözleşme başladı.', kapat: false)),
            const SizedBox(width: 6),
            Expanded(child: _Gonder('REDDET', () => TicaretServisi.sozlesmeYanit(o, s.id, false), renk: kirmizi, basari: 'Reddedildi.', kapat: false)),
          ] else
            Expanded(
              child: _Gonder(teklif ? 'GERİ ÇEK' : 'FESHET (teminat karşı tarafa)', () => TicaretServisi.sozlesmeIptal(o, s.id),
                  renk: kirmizi, basari: teklif ? 'Öneri geri çekildi.' : 'Sözleşme feshedildi.', kapat: false),
            ),
        ]),
        if (s.saticiyim && !teklif)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Her teslimde ${ilBul(s.saticiIl).ad} ticaret stoğunda ${_mik(s.miktar)} bulunmalı; iki kez kaçırırsan teminatın alıcıya geçer.',
                style: bilgiStili.copyWith(fontSize: 11)),
          )
        else if (!teklif)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Her teslimde hesabında bedel + nakliye bulunmalı; iki kez kaçırırsan teminatın tedarikçiye geçer.', style: bilgiStili.copyWith(fontSize: 11)),
          ),
      ]),
    );
  }
}

/// Ticari sözleşme / düzenli tedarik anlaşması önerisi (teslim sayısı 1 ise tek seferlik sözleşme).
class SozlesmeFormu extends StatefulWidget {
  final Oyun o;
  final TicaretDurumu d;
  final String karsiId, karsiAd, mal;
  final int kalite, karsiIl;
  final bool satici;
  final double fiyat;
  const SozlesmeFormu(this.o, this.d,
      {super.key, required this.karsiId, required this.karsiAd, required this.mal, required this.kalite, required this.satici, required this.karsiIl, required this.fiyat});

  @override
  State<SozlesmeFormu> createState() => _SozlesmeFormuState();
}

class _SozlesmeFormuState extends State<SozlesmeFormu> {
  late bool satici = widget.satici;
  late int benimIl = _illerim(widget.o).first;
  int periyot = 3, teslim = 6;
  final miktar = TextEditingController(text: '100'), mesaj = TextEditingController();
  late final fiyat = TextEditingController(text: widget.fiyat.toStringAsFixed(2).replaceAll('.', ','));

  @override
  void dispose() {
    for (final c in [miktar, fiyat, mesaj]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final m = _sayi(miktar.text) ?? 0, f = _sayi(fiyat.text) ?? 0;
    final teminat = teslim * m * f * 0.10;
    final saticiIl = satici ? benimIl : w.karsiIl, aliciIl = satici ? w.karsiIl : benimIl;
    final n = ticaretNakliyesi(w.mal, m, saticiIl, aliciIl);
    final b = w.d.bant(w.mal, w.kalite);
    String? sorun;
    if (m <= 0 || f <= 0) {
      sorun = 'Miktar ve fiyat gir.';
    } else if (b != null && !b.icinde(f)) {
      sorun = 'Fiyat ${_kurus(b.alt)} - ${_kurus(b.ust)} arasında olmalı.';
    } else if (teminat > w.d.bakiye + 0.005) {
      sorun = 'Teminat için hesabında ${tl(teminat)} gerekir.';
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi('Düzenli tedarik anlaşması', alt: '${w.karsiAd} • ${_malYazi(w.mal, w.kalite)}'),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          Wrap(spacing: 6, children: [
            SecimCipi('Ben satarım', secili: satici, onTap: () => setState(() => satici = true)),
            SecimCipi('Ben alırım', secili: !satici, onTap: () => setState(() => satici = false)),
          ]),
          const SizedBox(height: 8),
          _ilSecici(satici ? 'Malın çıkacağı ilim' : 'Teslim ilim', benimIl, _illerim(w.o), (p) => setState(() => benimIl = p)),
          _Alan(miktar, 'Her teslimde miktar (${malBirimi(w.mal)})', degisti: () => setState(() {})),
          _Alan(fiyat, 'Birim fiyat (₺, sabit)', alt: b == null ? null : 'Piyasa ${_kurus(b.ref)}', degisti: () => setState(() {})),
          const Text('Sıklık', style: bilgiStili),
          Wrap(spacing: 6, children: [
            for (final g in const [1, 3, 7, 15, 30]) SecimCipi('$g günde', secili: periyot == g, onTap: () => setState(() => periyot = g)),
          ]),
          const SizedBox(height: 8),
          const Text('Teslim sayısı (1 = tek seferlik sözleşme)', style: bilgiStili),
          Wrap(spacing: 6, children: [
            for (final t in const [1, 3, 6, 12, 24]) SecimCipi('$t', secili: teslim == t, onTap: () => setState(() => teslim = t)),
          ]),
          const SizedBox(height: 8),
          _Alan(mesaj, 'Mesaj (isteğe bağlı)', sayi: false, uzunluk: 200),
          Satir('Her teslim', tl(m * f), alt: 'nakliye ${tl(n.ucret)} alıcıdan • ${sureYazi(n.sure)}'),
          Satir('Teminat (her taraf)', tl(teminat), kalin: true, alt: 'bitince iade; kaçırılan teslimde yarısı karşı tarafa'),
          if (sorun != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(sorun, style: const TextStyle(color: kirmizi, fontSize: 12.5))),
          const SizedBox(height: 8),
          _Gonder(
            'ÖNER',
            sorun != null
                ? null
                : () => TicaretServisi.sozlesmeOner(w.o,
                    karsi: w.karsiId,
                    rol: satici ? 'satici' : 'alici',
                    mal: w.mal,
                    kalite: w.kalite,
                    miktar: m,
                    fiyat: f,
                    periyot: periyot,
                    teslim: teslim,
                    saticiIl: saticiIl,
                    aliciIl: aliciIl,
                    mesaj: mesaj.text),
            basari: 'Öneri gönderildi; teminatın emanette.',
          ),
        ]),
      ),
    ]);
  }
}

/// Değerlendirme: yalnızca gelmiş gerçek bir işlemden sonra, işlem başına bir kez.
class DegerlendirmeFormu extends StatefulWidget {
  final Oyun o;
  final TicaretIslemi x;
  const DegerlendirmeFormu(this.o, this.x, {super.key});

  @override
  State<DegerlendirmeFormu> createState() => _DegerlendirmeFormuState();
}

class _DegerlendirmeFormuState extends State<DegerlendirmeFormu> {
  int puan = 5;
  final yorum = TextEditingController();

  @override
  void dispose() {
    yorum.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SayfaBasligi('Değerlendir', alt: '${widget.x.karsi} • ${_malYazi(widget.x.mal, widget.x.kalite)}'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => puan = i),
                  icon: Icon(i <= puan ? Icons.star_rounded : Icons.star_outline_rounded, color: altin, size: 32),
                ),
            ]),
            _Alan(yorum, 'Yorum (isteğe bağlı)', sayi: false, uzunluk: 200),
            _Gonder('GÖNDER', () => TicaretServisi.degerlendir(widget.o, widget.x.id, puan, yorum.text), basari: 'Teşekkürler.'),
          ]),
        ),
      ]);
}

/// Kasa ↔ ticaret hesabı para aktarımı.
class ParaFormu extends StatefulWidget {
  final Oyun o;
  final TicaretDurumu d;
  final bool yatir;
  const ParaFormu(this.o, this.d, {super.key, required this.yatir});

  @override
  State<ParaFormu> createState() => _ParaFormuState();
}

class _ParaFormuState extends State<ParaFormu> {
  double tutar = 0;

  @override
  Widget build(BuildContext context) {
    final o = widget.o, d = widget.d;
    final enCok = widget.yatir ? min(o.para, min(d.yatirmaKalan, d.tutmaKalan)) : d.bakiye;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi(widget.yatir ? 'Para yatır' : 'Para çek', alt: widget.yatir ? 'Kasadan ticaret hesabına (kasa ${tl(o.para)})' : 'Ticaret hesabından kasaya'),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(children: [
          MiktarSecici(deger: min(tutar, enCok), enCok: enCok.floorToDouble(), onChanged: (v) => setState(() => tutar = v), etiket: tl),
          if (widget.yatir) Text('Bugün en çok ${tl(d.yatirmaKalan)} yatırılabilir (hile ve para aktarmaya karşı sınır).', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 10),
          _Gonder(
            widget.yatir ? 'YATIR' : 'ÇEK',
            tutar < 1 || tutar > enCok + 0.005 ? null : () => widget.yatir ? TicaretServisi.paraYatir(o, tutar) : TicaretServisi.paraCek(o, tutar),
            basari: widget.yatir ? 'Ticaret hesabına geçti.' : 'Kasaya geçti.',
          ),
        ]),
      ),
    ]);
  }
}

/// Depo ya da fabrikadaki malı aynı ildeki ticaret stoğuna yatırma.
class MalYatirFormu extends StatefulWidget {
  final Oyun o;
  const MalYatirFormu(this.o, {super.key});

  @override
  State<MalYatirFormu> createState() => _MalYatirFormuState();
}

class _MalYatirFormuState extends State<MalYatirFormu> {
  int secili = 0;
  double miktar = 0;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final l = o.ticaretKaynaklari();
    final k = l.isEmpty ? null : l[secili.clamp(0, l.length - 1)];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SayfaBasligi('Mal yatır', alt: 'Depo/fabrikadaki mal aynı ildeki ticaret stoğuna geçer.'),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          if (k == null)
            const Text('Ticarete açık mal yok. Fabrika ürünleri, ara mallar (un, şeker...) ve bazı dükkân ürünleri depoda/fabrikada olmalı.', style: bilgiStili)
          else ...[
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (n, x) in l.indexed)
                SecimCipi(_malYazi(x.mal, x.kalite), alt: '${x.ad} • ${_mik(x.miktar)}', secili: n == secili, onTap: () => setState(() {
                      secili = n;
                      miktar = 0;
                    })),
            ]),
            const SizedBox(height: 10),
            MiktarSecici(deger: min(miktar, k.miktar), enCok: k.miktar, onChanged: (v) => setState(() => miktar = v), etiket: (v) => '${_mik(v)} ${malBirimi(k.mal)}'),
            Text('${ilBul(k.plaka).ad} ticaret stoğuna geçer; birim maliyet ${_kurus(k.birimMaliyet)}.', style: bilgiStili.copyWith(fontSize: 11.5)),
            const SizedBox(height: 10),
            _Gonder('YATIR', miktar < 1 ? null : () => TicaretServisi.malYatir(o, k, miktar), basari: 'Ticaret stoğuna geçti.'),
          ],
        ]),
      ),
    ]);
  }
}

/// Ticaret stoğundaki malı aynı ildeki depo/fabrikaya çekme.
class MalCekFormu extends StatefulWidget {
  final Oyun o;
  final TicaretStokSatiri s;
  const MalCekFormu(this.o, this.s, {super.key});

  @override
  State<MalCekFormu> createState() => _MalCekFormuState();
}

class _MalCekFormuState extends State<MalCekFormu> {
  int secili = 0;
  late double miktar = widget.s.miktar.floorToDouble();

  @override
  Widget build(BuildContext context) {
    final o = widget.o, s = widget.s;
    final l = o.ticaretHedefleri(s.mal, s.il);
    final h = l.isEmpty ? null : l[secili.clamp(0, l.length - 1)];
    final enCok = min(s.miktar, h?.bosYer ?? 0.0).floorToDouble();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SayfaBasligi('Mal çek', alt: '${_malYazi(s.mal, s.kalite)} • ${ilBul(s.il).ad} • ${_mik(s.miktar)}'),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          if (h == null)
            Text('${ilBul(s.il).ad} ilinde depon ya da fabrikan yok. Malı orada satabilir ya da o ilde depo açabilirsin.', style: bilgiStili)
          else ...[
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (n, x) in l.indexed)
                SecimCipi(x.ad, alt: 'boş ${_mik(x.bosYer)}${x.kullanir ? '' : ' • kullanmıyor'}', secili: n == secili, onTap: () => setState(() => secili = n)),
            ]),
            const SizedBox(height: 10),
            MiktarSecici(deger: min(miktar, enCok), enCok: enCok, onChanged: (v) => setState(() => miktar = v), etiket: (v) => '${_mik(v)} ${malBirimi(s.mal)}'),
            const SizedBox(height: 10),
            _Gonder('ÇEK', miktar < 1 || miktar > enCok ? null : () => TicaretServisi.malCek(o, s, miktar, h), basari: '${h.ad} stoğuna geçti.'),
          ],
        ]),
      ),
    ]);
  }
}

/// Şirketin herkese açık ticaret profili: ad, şehir, puan, işlem sayısı, son yorumlar. Finansal veri yok.
class TicaretProfili extends StatelessWidget {
  final String id;
  const TicaretProfili(this.id, {super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: TicaretServisi.profil(id),
        builder: (context, s) {
          final p = s.data;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            SayfaBasligi(p?['ad'] as String? ?? 'Ticaret profili', alt: p == null ? null : ilBul(((p['merkez'] as num?)?.toInt() ?? 34).clamp(1, 81)).ad),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                if (s.connectionState != ConnectionState.done)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                else if (p == null)
                  const Text('Profil bulunamadı.', style: bilgiStili)
                else ...[
                  Row(children: [
                    Expanded(child: Gosterge('Puan', (p['puan_sayisi'] as num? ?? 0) == 0 ? '-' : '${p['puan']}', Icons.star_rounded, altin, alt: '${p['puan_sayisi']} değerlendirme')),
                    const SizedBox(width: 8),
                    Expanded(child: Gosterge('İşlem', '${p['islem_sayisi']}', Icons.handshake_rounded, yesil, alt: '${p['acik_ilan']} açık ilan')),
                  ]),
                  const SizedBox(height: 10),
                  for (final y in (p['yorumlar'] as List? ?? const []))
                    if (y is Map)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Kutu(
                          padding: const EdgeInsets.all(10),
                          child: Row(children: [
                            Yildizlar(((y['puan'] as num?) ?? 0).toDouble(), boyut: 13),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('${y['yorum'] is String && (y['yorum'] as String).isNotEmpty ? '"${y['yorum']}" ' : ''}— ${y['kimden'] ?? ''}',
                                  style: bilgiStili.copyWith(fontSize: 11.5)),
                            ),
                          ]),
                        ),
                      ),
                ],
              ]),
            ),
          ]);
        },
      );
}
