// G17: Risk, sigorta ve borç ekranları. Finans sekmesinden açılır; şirket değeri 1,5 Mn'ye ulaşmayan oyuncuya
// görünmez (riskler de o zamana kadar kapalıdır). Sekmeler: Durum (risk düzeyi, önlemler, olaylar), Sigorta, Borç.
import 'package:flutter/material.dart';

import 'data.dart';
import 'economy.dart' show yuzde;
import 'game.dart';
import 'parts.dart';
import 'risk.dart';
import 'theme.dart';

class RiskGirisi extends StatelessWidget {
  final Oyun o;
  const RiskGirisi(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.riskAcik) return const SizedBox.shrink();
    final r = o.riskDurumu;
    final sik = o.borcSikintisiSeviyesi;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RiskSayfasi(o))),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: sik >= 2 ? kirmizi : (r.tanitildi ? null : turuncu),
          child: Row(children: [
            Icon(Icons.shield_rounded, color: sik >= 2 ? kirmizi : turuncu, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Risk, sigorta ve borç', style: baslikStili.copyWith(fontSize: 14)),
                Text(
                  sik >= 1
                      ? 'Ödeme sıkıntısı: yapılandırma ve varlık satışı seçenekleri'
                      : '${r.policeler.length} poliçe • ${r.onlemler.length} önlem • ${o.riskKademe == 1 ? 'hafif risk' : 'normal risk'}',
                  style: bilgiStili.copyWith(fontSize: 11.5),
                ),
              ]),
            ),
            if (!r.tanitildi) const Cip('Yeni', renk: turuncu),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

Future<bool> _onay(BuildContext context, String baslik, String metin) async {
  final s = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(baslik),
      content: Text(metin),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Vazgeç')),
        TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Onayla')),
      ],
    ),
  );
  return s ?? false;
}

class RiskSayfasi extends StatefulWidget {
  final Oyun o;
  const RiskSayfasi(this.o, {super.key});

  @override
  State<RiskSayfasi> createState() => _RiskSayfasiState();
}

class _RiskSayfasiState extends State<RiskSayfasi> {
  int sekme = 0;

  /// Poliçe formu: tür başına seçilen (teminat, muafiyet).
  final Map<SigortaTuru, (int, int)> secim = {};

  void _sonuc(String? hata, String tamam) {
    if (hata == null) {
      bildir(context, tamam, ikon: Icons.check_circle_rounded, renk: yesil);
    } else {
      bildir(context, hata, ikon: Icons.error_rounded, renk: kirmizi);
    }
  }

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
              final r = o.riskDurumu;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Risk, sigorta ve borç', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Olaylar adil ve sınırlıdır; önlem al, sigortalan', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!r.tanitildi) ...[const SizedBox(height: 8), _tanitim(o)],
                const SizedBox(height: 10),
                Row(children: [
                  for (final (i, ad) in const ['Durum', 'Sigorta', 'Borç'].indexed)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                        child: SecimCipi(ad, secili: sekme == i, onTap: () => setState(() => sekme = i), renk: turuncu),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                ...switch (sekme) {
                  0 => _durum(o),
                  1 => _sigorta(o),
                  _ => _borc(o),
                },
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _tanitim(Oyun o) => Kutu(
        kenar: turuncu,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Baslik(Icons.lightbulb_rounded, 'Nasıl çalışır?', renk: turuncu),
          const SizedBox(height: 8),
          const Text(
            'Yangın, hırsızlık, arıza, bozulma, gecikme, talep düşüşü gibi olaylar ara sıra olur. Tek olay şirket değerinin %12\'sini '
            'geçemez; ilk dönemde riskler hafiftir. Önlemler olasılığı düşürür, sigorta zararı karşılar (muafiyet payın sende kalır, '
            'yeni poliçe 7 dk sonra başlar). Borcunu ödeyemezsen yapılandırma, varlık satışı, küçülme ve son çare olarak yeniden başlama vardır.',
            style: TextStyle(color: Color(0xFFC9D0EC), fontSize: 12.5, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: o.riskTanit, child: const Text('Anladım')),
          ),
        ]),
      );

  // --- Durum ---

  Widget _seviyeCipi(int s) => Cip(const ['Düşük', 'Orta', 'Yüksek'][s], renk: const [yesil, altin, kirmizi][s]);

  String _once(Oyun o, int gun) {
    final f = o.bugun - gun;
    return f <= 0 ? 'bugün' : '$f dk önce';
  }

  List<Widget> _durum(Oyun o) {
    final r = o.riskDurumu;
    final sok = r.sokBitis > o.bugun;
    return [
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                o.riskKademe == 1 ? 'Risk düzeyi: hafif (yeni şirket)' : 'Risk düzeyi: normal',
                style: baslikStili,
              ),
            ),
            Cip('Bu ay hasar ${tl(r.ayHasar)}', renk: r.ayHasar > 0 ? turuncu : yesil),
          ]),
          const SizedBox(height: 6),
          Text(
            'Tek olay en çok şirket değerinin %12\'si, ayda toplam %20\'si kadar zarar verebilir. Toplam hasar ${tl(r.toplamHasar)}, sigorta ödemesi ${tl(r.toplamTazminat)}.',
            style: bilgiStili,
          ),
          if (sok) ...[
            const SizedBox(height: 8),
            Cip('${r.sokAd}: talep x${r.sokCarpan.toStringAsFixed(2).replaceAll('.', ',')} • ${r.sokBitis - o.bugun} dk', renk: turuncu, ikon: Icons.trending_down_rounded),
          ],
        ]),
      ),
      const Bolum('Risk seviyeleri', alt: 'Varlıklarına ve aldığın önlemlere göre'),
      Kutu(
        child: Column(children: [
          for (final t in RiskTuru.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.bilgi.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(t.bilgi.aciklama, style: bilgiStili.copyWith(fontSize: 11.5)),
                  ]),
                ),
                const SizedBox(width: 8),
                if (t.bilgi.onlem != null && o.onlemVar(t.bilgi.onlem!)) const Padding(padding: EdgeInsets.only(right: 6), child: Cip('Önlem', renk: mavi)),
                _seviyeCipi(o.riskSeviyesi(t)),
              ]),
            ),
        ]),
      ),
      const Bolum('Önlemler', alt: 'Tek seferlik yatırım'),
      for (final t in OnlemTuru.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.bilgi.ad, style: baslikStili),
                  Text(t.bilgi.aciklama, style: bilgiStili),
                ]),
              ),
              const SizedBox(width: 8),
              if (o.onlemVar(t))
                const Cip('Kurulu', renk: yesil, ikon: Icons.check_rounded)
              else
                SizedBox(
                  width: 112,
                  child: OyunButonu(
                    renk: turuncu,
                    yukseklik: 38,
                    onTap: () => _sonuc(o.onlemAl(t) ? null : 'Kasada yeterli para yok.', '${t.bilgi.ad} kuruldu.'),
                    child: FittedBox(child: Text(tl(o.onlemFiyati(t)))),
                  ),
                ),
            ]),
          ),
        ),
      const Bolum('Son olaylar'),
      if (r.gecmis.isEmpty) const Kutu(child: Text('Henüz bir olay yaşanmadı.', style: bilgiStili)),
      for (final k in r.gecmis)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${k.turu.bilgi.ad} • ${k.hedef}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(_once(o, k.gun), style: bilgiStili),
                ]),
              ),
              if (k.zarar > 0)
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('-${tl(k.zarar)}', style: const TextStyle(color: kirmizi, fontWeight: FontWeight.w700)),
                  if (k.tazminat > 0) Text('+${tl(k.tazminat)} sigorta', style: const TextStyle(color: yesil, fontSize: 12)),
                ])
              else
                const Cip('Parasal zarar yok', renk: mavi),
            ]),
          ),
        ),
    ];
  }

  // --- Sigorta ---

  Widget _secimSatiri(String baslik, List<String> adlar, int secili, ValueChanged<int> sec) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          SizedBox(width: 70, child: Text(baslik, style: bilgiStili)),
          for (final (i, ad) in adlar.indexed)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                child: SecimCipi(ad, secili: secili == i, onTap: () => sec(i), renk: turuncu),
              ),
            ),
        ]),
      );

  List<Widget> _sigorta(Oyun o) {
    return [
      const Kutu(
        child: Text(
          'Prim her ay sonu ödenir. Ödenmezse poliçe askıya alınır. Hasardan sonra 30 dk ayar değişmez, yılda çok hasarlı poliçenin primi artar, '
          'hasarsız aylar prim indirimi (en çok %25) getirir. Tazminat: zarar teminat sınırına kırpılır, muafiyet payı sende kalır.',
          style: bilgiStili,
        ),
      ),
      const SizedBox(height: 10),
      for (final t in SigortaTuru.values) _policeKarti(o, t),
    ];
  }

  Widget _policeKarti(Oyun o, SigortaTuru t) {
    final p = o.riskDurumu.police(t);
    final (tm, mf) = secim[t] ?? (p?.teminat ?? 1, p?.muafiyet ?? 1);
    final prim = o.sigortaPrimi(t, teminat: tm, muafiyet: mf);
    final deger = o.sigortaDegeri(t);
    String durum;
    var renk = soluk;
    if (p == null) {
      durum = 'Poliçe yok';
    } else if (p.askida) {
      durum = 'Askıda (prim ödenmedi)';
      renk = kirmizi;
    } else if (!p.gecerli(o.bugun)) {
      durum = 'Bekleme: ${sigortaBeklemeGunu - (o.bugun - p.baslangic)} dk';
      renk = altin;
    } else {
      durum = 'Aktif';
      renk = yesil;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kutu(
        kenar: p != null && p.gecerli(o.bugun) ? yesil : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(t.bilgi.ad, style: baslikStili)),
            Cip(durum, renk: renk),
          ]),
          Text(t.bilgi.aciklama, style: bilgiStili),
          const SizedBox(height: 6),
          Satir('Kapsanan varlık değeri', tl(deger)),
          _secimSatiri('Teminat', [for (final x in teminatOranlari) yuzde(x, basamak: 0)], tm, (i) => setState(() => secim[t] = (i, mf))),
          _secimSatiri('Muafiyet', [for (final x in muafiyetOranlari) yuzde(x, basamak: 0)], mf, (i) => setState(() => secim[t] = (tm, i))),
          const SizedBox(height: 8),
          Satir('30 dakikalık prim', tl(prim), kalin: true),
          if (p != null) Satir('Son yılda hasar', '${p.sonYildaHasar(o.bugun)} • hasarsız ay ${p.hasarsizAy}'),
          const SizedBox(height: 8),
          if (p == null)
            OyunButonu(
              renk: turuncu,
              yukseklik: 44,
              onTap: () => _sonuc(o.policeAl(t, tm, mf), '${t.bilgi.ad} yaptırıldı.'),
              child: Text('POLİÇE YAPTIR • ${tl(prim)} / 30 dk'),
            )
          else
            Row(children: [
              Expanded(
                child: OyunButonu(
                  renk: mavi,
                  yukseklik: 40,
                  onTap: () => _sonuc(o.policeDegistir(t, tm, mf), 'Poliçe güncellendi.'),
                  child: const Text('GÜNCELLE'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OyunButonu(
                  renk: kirmizi,
                  yukseklik: 40,
                  onTap: () async {
                    if (await _onay(context, 'Poliçe iptal', 'İptalde ödenen prim iade edilmez; yeniden yaptırırsan bekleme süresi başlar.')) {
                      o.policeIptal(t);
                      secim.remove(t);
                    }
                  },
                  child: const Text('İPTAL'),
                ),
              ),
            ]),
        ]),
      ),
    );
  }

  // --- Borç ---

  List<Widget> _borc(Oyun o) {
    final sik = o.borcSikintisiSeviyesi;
    final liste = o.varlikSatisListesi();
    final r = o.riskDurumu;
    final yap = o.yapilandirilabilirKredi;
    final mesaj = switch (sik) {
      0 => 'Borçlarını düzenli ödüyorsun.',
      1 => 'Ödeme sıkıntısı başladı. Gecikme sürerse faiz ve ceza artar, kredi notun düşer.',
      2 => 'Sıkıntı sürüyor. Otomatik satış açıksa ay sonlarında bir varlık satılıp borca mahsup edilir.',
      _ => 'Borçların varlıklarını aşıyor. Son çare olarak yeniden başlayabilirsin.',
    };
    return [
      Kutu(
        kenar: sik >= 2 ? kirmizi : (sik == 1 ? altin : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(mesaj, style: baslikStili.copyWith(fontSize: 14)),
          const SizedBox(height: 8),
          Satir('Toplam borç', tl(o.borcToplami), renk: o.borcToplami > 0 ? kirmizi : Colors.white),
          Satir('Likit varlık (kasa, mevduat, borsa)', tl(o.likitVarlik)),
          Satir('Satılabilir varlık', tl(liste.fold(0.0, (t, v) => t + v.net))),
          if (r.iflasSayisi > 0) Satir('Yeniden başlama sayısı', '${r.iflasSayisi}'),
        ]),
      ),
      const Bolum('1. Yapılandırma'),
      Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Kredilerin vadesi 12 ay uzar, taksit düşer. Kalan borca %1 ücret eklenir, faiz 2 puan artar, kredi notu düşer. Her kredi bir kez yapılandırılır.', style: bilgiStili),
          const SizedBox(height: 8),
          OyunButonu(
            renk: mavi,
            yukseklik: 44,
            onTap: yap == 0
                ? () => bildir(context, 'Yapılandırılabilir kredi yok.', ikon: Icons.info_rounded)
                : () async {
                    if (await _onay(context, 'Borç yapılandırma', '$yap kredi yapılandırılacak. Devam edilsin mi?')) {
                      final n = o.borcYapilandir();
                      if (mounted) bildir(context, '$n kredi yapılandırıldı.', ikon: Icons.check_circle_rounded, renk: yesil);
                    }
                  },
            child: Text('KREDİLERİ YAPILANDIR ($yap)'),
          ),
          const SizedBox(height: 8),
          OyunButonu(
            renk: yesil,
            yukseklik: 44,
            onTap: () {
              final x = o.riskBorcOde(o.para);
              bildir(context, x > 0 ? '${tl(x)} borç ödendi.' : 'Ödenecek borç ya da nakit yok.', ikon: Icons.payments_rounded);
            },
            child: const Text('ELDEKİ NAKİTLE BORÇ ÖDE'),
          ),
        ]),
      ),
      const Bolum('2. Varlık satışı', alt: 'Satış geliri kasaya girer; borç ödemek sana kalır'),
      if (liste.isEmpty) const Kutu(child: Text('Satılabilir bina, gayrimenkul ya da fabrika yok.', style: bilgiStili)),
      for (final v in liste)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('Eline geçecek ${tl(v.net)}', style: bilgiStili),
                ]),
              ),
              SizedBox(
                width: 84,
                child: OyunButonu(
                  renk: turuncu,
                  yukseklik: 38,
                  onTap: () async {
                    if (await _onay(context, 'Varlık satışı', '${v.ad} satılacak: ${tl(v.net)}.')) {
                      _sonuc(o.varlikSat(v.id), 'Satıldı.');
                    }
                  },
                  child: const Text('SAT'),
                ),
              ),
            ]),
          ),
        ),
      const Bolum('3. Küçülme', alt: 'Son yükseltmenin yarısı iade edilir'),
      for (final s in o.subeler.where((s) => s.seviye > 1))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(children: [
              Expanded(child: Text('${s.ad}: seviye ${s.seviye} → ${s.seviye - 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
              SizedBox(
                width: 96,
                child: OyunButonu(
                  renk: turuncu,
                  yukseklik: 38,
                  onTap: () async {
                    if (await _onay(context, 'Şube küçült', '${s.ad} bir seviye küçülecek.')) _sonuc(o.subeKucult(s), 'Şube küçüldü.');
                  },
                  child: const Text('KÜÇÜLT'),
                ),
              ),
            ]),
          ),
        ),
      for (final d in o.depolar.where((d) => d.seviye > 1))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Kutu(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(children: [
              Expanded(child: Text('${d.ad}: seviye ${d.seviye} → ${d.seviye - 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
              SizedBox(
                width: 96,
                child: OyunButonu(
                  renk: turuncu,
                  yukseklik: 38,
                  onTap: () async {
                    if (await _onay(context, 'Depo küçült', '${d.ad} bir seviye küçülecek.')) _sonuc(o.depoKucult(d), 'Depo küçüldü.');
                  },
                  child: const Text('KÜÇÜLT'),
                ),
              ),
            ]),
          ),
        ),
      const Bolum('4. Yeniden başlama (iflas)'),
      Kutu(
        kenar: o.iflasUygun ? kirmizi : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(
            'Son çare. Fabrikalar, gayrimenkul, binalar, mevduat ve yatırımlar likide edilip alacaklılara paylaştırılır; kalan borç silinir. '
            'Dükkânların ve ilerlemen kalır, küçük bir yeniden başlama sermayesi verilir. Kredi notun düşer, 12 ay kredi alamazsın, '
            'itibar yarıya iner. 24 ayda bir yapılabilir.',
            style: bilgiStili,
          ),
          const SizedBox(height: 8),
          if (o.iflasUygun)
            OyunButonu(
              renk: kirmizi,
              yukseklik: 46,
              onTap: () async {
                if (await _onay(context, 'Yeniden başlama', 'Varlıkların tasfiye edilip borçlar kapatılacak. Bu işlem geri alınamaz. Devam edilsin mi?')) {
                  _sonuc(o.iflasEt(), 'Yeniden başladın. Dükkânların seni bekliyor.');
                }
              },
              child: const Text('YENİDEN BAŞLA'),
            )
          else
            const Text('Şartlar oluşmadı: borçlar varlıklarının %75\'ini aşmalı ve ödeme sıkıntısı sürmeli.', style: TextStyle(color: soluk, fontSize: 12.5)),
        ]),
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Gelişmiş', style: baslikStili),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Otomatik varlık satışı'),
              subtitle: const Text('İki sıkıntılı aydan sonra ay sonunda bir bina/gayrimenkul satılıp gecikmiş borca mahsup edilir', style: bilgiStili),
              value: r.otoSatis,
              onChanged: o.riskOtoSatisAyarla,
            ),
          ],
        ),
      ),
    ];
  }
}
