// G12: Pazarlama ekranı. Dükkân > Reklam kartındaki tek satırdan açılır (ana ekrana yeni düğme yok); ilk reklam,
// ikinci şube ya da 1 Mn değerden önce görünmez. Sade: 2-3 akıllı varsayılan kampanya tek dokunuşla başlar,
// özel kampanya "Gelişmiş" altında.
import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'marketing.dart';
import 'parts.dart';
import 'provinces.dart';
import 'theme.dart';

IconData kampanyaIkonu(KampanyaTuru t) => switch (t) {
      KampanyaTuru.sosyalMedya => Icons.thumb_up_alt_rounded,
      KampanyaTuru.internet => Icons.language_rounded,
      KampanyaTuru.bolgesel => Icons.radio_rounded,
      KampanyaTuru.billboard => Icons.signpost_rounded,
      KampanyaTuru.influencer => Icons.record_voice_over_rounded,
      KampanyaTuru.televizyon => Icons.tv_rounded,
      KampanyaTuru.yuzdeIndirim => Icons.percent_rounded,
      KampanyaTuru.ikiAlBirOde => Icons.exposure_plus_1_rounded,
      KampanyaTuru.sepetIndirimi => Icons.shopping_basket_rounded,
      KampanyaTuru.urunKampanyasi => Icons.sell_rounded,
      KampanyaTuru.acilisIndirimi => Icons.celebration_rounded,
      KampanyaTuru.sezonSonu => Icons.ac_unit_rounded,
      KampanyaTuru.sadakatKarti => Icons.card_membership_rounded,
      KampanyaTuru.puanSistemi => Icons.stars_rounded,
    };

String _hedef(int plaka, int sektor) {
  final il = plaka == 0 ? 'Türkiye geneli' : ilBul(plaka).ad;
  return sektor < 0 || sektor >= sektorler.length ? il : '$il • ${sektorler[sektor].ad}';
}

String _roi(double r) => '${r >= 0 ? '+' : ''}${(r * 100).round()}%';

/// Dükkân > Reklam kartının altındaki giriş satırı. Kilitliyken boş.
class PazarlamaSatiri extends StatelessWidget {
  final Oyun o;
  const PazarlamaSatiri(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!o.pazarlamaAcik) return const SizedBox.shrink();
    final p = o.pazarlama;
    final yeni = !p.tanitildi;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PazarlamaSayfasi(o))),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            const Icon(Icons.campaign_outlined, color: turuncu, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                p.aktif.isEmpty ? 'Şirket kampanyaları ve marka' : 'Şirket kampanyaları • ${p.aktif.length} aktif',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
            ),
            if (yeni) const Cip('Yeni', renk: altin),
            const Icon(Icons.chevron_right_rounded, color: soluk),
          ]),
        ),
      ),
    );
  }
}

class PazarlamaSayfasi extends StatelessWidget {
  final Oyun o;
  const PazarlamaSayfasi(this.o, {super.key});

  void _baslat(BuildContext context, KampanyaTuru t, {int plaka = 0, int sektor = -1, double? gunluk, int? gun}) {
    final e = o.pazarlamaBaslat(t, plaka: plaka, sektor: sektor, gunluk: gunluk, gun: gun);
    bildir(context, e ?? '${t.bilgi.ad} başladı.', ikon: e == null ? Icons.campaign_rounded : Icons.error_rounded, renk: e == null ? yesil : kirmizi);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: o,
            builder: (context, _) {
              final p = o.pazarlama;
              final oneriler = o.pazarlamaOnerileri();
              return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Pazarlama', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      Text('Kampanyalar, marka bilinirliği ve itibar', style: bilgiStili),
                    ]),
                  ),
                ]),
                if (!p.tanitildi) ...[
                  const SizedBox(height: 8),
                  Kutu(
                    kenar: altin,
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Nasıl çalışır?', style: baslikStili),
                      const SizedBox(height: 6),
                      const Text(
                        'Kampanya bütçesi arttıkça etkisi azalarak artar. Aynı türü üst üste kullanmak müşteriyi bıktırır. '
                        'Hizmetin kötüyse (düşük memnuniyet) kampanya ters teper: müşteri kaçar, itibar düşer. '
                        'Bilinirlik ve itibar kampanya bitince de bir süre kalır.',
                        style: bilgiStili,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: o.pazarlamaTanit, child: const Text('Anladım')),
                      ),
                    ]),
                  ),
                ],
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Gosterge('Bilinirlik', '%${o.turkiyeBilinirligi.toStringAsFixed(1).replaceAll('.', ',')}', Icons.visibility_rounded, mavi, alt: 'Türkiye geneli')),
                  const SizedBox(width: 8),
                  Expanded(child: Gosterge('Marka itibarı', '${p.itibar.round()}/100', Icons.verified_rounded, p.itibar >= 50 ? yesil : kirmizi, alt: '50 nötr')),
                  const SizedBox(width: 8),
                  Expanded(child: Gosterge('Sadakat', '${p.sadakat.round()}/100', Icons.favorite_rounded, mor, alt: 'kalıcı müşteri')),
                ]),
                if (o.pazarlamaRiskli) ...[
                  const SizedBox(height: 10),
                  const Kutu(
                    kenar: kirmizi,
                    padding: EdgeInsets.all(12),
                    child: Row(children: [
                      Icon(Icons.warning_amber_rounded, color: kirmizi),
                      SizedBox(width: 10),
                      Expanded(child: Text('Müşteri memnuniyeti düşük: kampanyalar ters tepebilir. Önce personel, kalite ve fiyatı düzelt.', style: bilgiStili)),
                    ]),
                  ),
                ],
                const Bolum('Önerilen kampanyalar', alt: 'Tek dokunuşla başlar; bütçe ve süre hazır'),
                if (oneriler.isEmpty) const Kutu(child: Text('Şu an önerilecek kampanya yok (benzerleri zaten sürüyor).', style: bilgiStili)),
                for (final x in oneriler)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Kutu(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Baslik(kampanyaIkonu(x.tur), x.tur.bilgi.ad, renk: turuncu, alt: '${_hedef(x.plaka, x.sektor)} • ${x.gun} dk • ${x.neden}'),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: Text('Bütçe ${tl(x.gunluk * x.gun)} • tahmini getiri ${_roi(x.tahminiRoi)}',
                                style: TextStyle(color: x.tahminiRoi >= 0 ? yesil : altin, fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                          SizedBox(
                            width: 104,
                            child: OyunButonu(
                              yukseklik: 36,
                              renk: turuncu,
                              onTap: o.para >= x.gunluk ? () => _baslat(context, x.tur, plaka: x.plaka, gunluk: x.gunluk, gun: x.gun) : null,
                              child: const Text('Başlat', style: TextStyle(fontSize: 13)),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ),
                if (p.aktif.isNotEmpty) ...[
                  const Bolum('Yürüyen kampanyalar'),
                  for (final k in p.aktif) _AktifKampanya(o, k),
                ],
                if (o.enBilinenIller().isNotEmpty) ...[
                  const Bolum('Marka bilinirliği', alt: 'İl bazında (Türkiye geneli kampanyalar dahil)'),
                  Kutu(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      for (final (pl, b) in o.enBilinenIller())
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            SizedBox(width: 92, child: Text(ilBul(pl).ad, style: const TextStyle(fontSize: 12.5))),
                            Expanded(child: Ilerleme(b / 100, renk: mavi, kalinlik: 6)),
                            SizedBox(width: 44, child: Text('%${b.round()}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontFeatures: rakam))),
                          ]),
                        ),
                    ]),
                  ),
                ],
                const SizedBox(height: 14),
                Kutu(
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      title: const Text('Gelişmiş: özel kampanya', style: baslikStili),
                      subtitle: const Text('Tür, hedef il/sektör, bütçe ve süre', style: bilgiStili),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [_OzelKampanya(o, onBaslat: (t, pl, sk, g, gun) => _baslat(context, t, plaka: pl, sektor: sk, gunluk: g, gun: gun))],
                    ),
                  ),
                ),
                if (p.gecmis.isNotEmpty) ...[
                  const Bolum('Kampanya raporu', alt: 'Getiri = (ek brüt kâr - bütçe - indirim) / (bütçe + indirim), tahmini'),
                  Kutu(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      for (final g in p.gecmis)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            Icon(kampanyaIkonu(g.tur), size: 18, color: soluk),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(g.tur.bilgi.ad, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                Text('${_hedef(g.plaka, g.sektor)} • ${g.gun} dk • ${tl(g.harcanan + g.indirimMaliyeti)} → ek ciro ${tl(g.ekCiro)}',
                                    style: const TextStyle(color: soluk, fontSize: 11)),
                              ]),
                            ),
                            Text(_roi(g.roi), style: TextStyle(color: g.roi >= 0 ? yesil : kirmizi, fontWeight: FontWeight.w800, fontFeatures: rakam)),
                          ]),
                        ),
                    ]),
                  ),
                ],
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _AktifKampanya extends StatelessWidget {
  final Oyun o;
  final Kampanya k;
  const _AktifKampanya(this.o, this.k);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Kutu(
          padding: const EdgeInsets.all(12),
          kenar: k.tersTepti ? kirmizi : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Baslik(kampanyaIkonu(k.tur), k.bilgi.ad,
                renk: k.tersTepti ? kirmizi : turuncu,
                alt: '${_hedef(k.plaka, k.sektor)} • ${k.bitis - o.bugun} dk kaldı • dakikalık ${tl(k.gunluk)}',
                sag: k.tersTepti ? const Cip('Ters tepiyor', renk: kirmizi) : Cip('Güç %${(k.guc * 100).round()}', renk: yesil)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text('Harcama ${tl(k.harcanan + k.indirimMaliyeti)} • ek ciro ${tl(k.ekCiro)} • getiri ${_roi(k.roi)}',
                    style: TextStyle(color: k.roi >= 0 ? yesil : soluk, fontSize: 12)),
              ),
              TextButton(onPressed: () => o.pazarlamaDurdur(k), child: const Text('Durdur')),
            ]),
          ]),
        ),
      );
}

class _OzelKampanya extends StatefulWidget {
  final Oyun o;
  final void Function(KampanyaTuru t, int plaka, int sektor, double gunluk, int gun) onBaslat;
  const _OzelKampanya(this.o, {required this.onBaslat});

  @override
  State<_OzelKampanya> createState() => _OzelKampanyaState();
}

class _OzelKampanyaState extends State<_OzelKampanya> {
  KampanyaTuru tur = KampanyaTuru.sosyalMedya;
  int plaka = 0, sektor = -1;
  double? gunluk;
  int? gun;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final b = tur.bilgi;
    if (plaka == 0 && !b.ulusal) plaka = o.sube.plaka;
    if (plaka != 0 && !b.yerel) plaka = 0;
    final iller = {for (final s in o.subeler) s.plaka}.toList()..sort();
    final sektorNolari = {for (final s in o.subeler) sektorNo(s.meslek.sektor)}.toList()..sort();
    final hedef = o.pazarlamaSubeleri(tur, plaka, sektor);
    final enAz = o.pazarlamaEnAz(tur);
    final oneri = hedef.isEmpty ? enAz : o.pazarlamaOnerilenGunluk(tur, hedef);
    final ust = (oneri * 4).clamp(enAz * 2, double.infinity);
    final g = (gunluk ?? oneri).clamp(enAz, ust);
    final sure = (gun ?? b.enAzGun * 2).clamp(b.enAzGun, b.enCokGun);
    final (kar, maliyet) = hedef.isEmpty ? (0.0, 0.0) : o.pazarlamaTahmini(tur, hedef, g, sure);
    final roi = maliyet <= 0 ? 0.0 : (kar - maliyet) / maliyet;
    final yorgun = o.pazarlama.yorgun(tur);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in KampanyaTuru.values)
          if (o.pazarlamaTuruAcik(t))
            SecimCipi(t.bilgi.ad, secili: t == tur, renk: turuncu, onTap: () => setState(() {
                tur = t;
                gunluk = null;
                gun = null;
              })),
      ]),
      const SizedBox(height: 8),
      Text(b.aciklama, style: bilgiStili),
      const SizedBox(height: 10),
      Row(children: [
        const Text('Hedef il', style: TextStyle(fontSize: 13)),
        const Spacer(),
        DropdownButton<int>(
          value: plaka,
          dropdownColor: kartAcik,
          items: [
            if (b.ulusal) const DropdownMenuItem(value: 0, child: Text('Türkiye geneli')),
            if (b.yerel)
              for (final p in iller) DropdownMenuItem(value: p, child: Text(ilBul(p).ad)),
          ],
          onChanged: (v) => setState(() {
            plaka = v ?? 0;
            gunluk = null;
          }),
        ),
      ]),
      if (sektorNolari.length > 1)
        Row(children: [
          const Text('Hedef sektör', style: TextStyle(fontSize: 13)),
          const Spacer(),
          DropdownButton<int>(
            value: sektor,
            dropdownColor: kartAcik,
            items: [
              const DropdownMenuItem(value: -1, child: Text('Hepsi')),
              for (final s in sektorNolari) DropdownMenuItem(value: s, child: Text(sektorler[s].ad)),
            ],
            onChanged: (v) => setState(() {
              sektor = v ?? -1;
              gunluk = null;
            }),
          ),
        ]),
      Text('Dakikalık bütçe: ${tl(g)}', style: const TextStyle(fontSize: 13)),
      Slider(value: g, min: enAz, max: ust, onChanged: (v) => setState(() => gunluk = (v / 100).roundToDouble() * 100)),
      Text('Süre: $sure dk', style: const TextStyle(fontSize: 13)),
      Slider(
        value: sure.toDouble(),
        min: b.enAzGun.toDouble(),
        max: b.enCokGun.toDouble(),
        divisions: b.enCokGun - b.enAzGun,
        onChanged: (v) => setState(() => gun = v.round()),
      ),
      Satir('Hedefteki şube', '${hedef.length}'),
      Satir('Toplam bütçe', tl(g * sure)),
      Satir('Tahmini getiri', _roi(roi), renk: roi >= 0 ? yesil : kirmizi, alt: b.indirim > 0 ? 'indirimle verilen ciro dahil' : null),
      if (yorgun > 0.15) Text('Bu türe karşı müşteri yorgunluğu var (%${(yorgun * 100).round()}): etkisi düşük olur.', style: const TextStyle(color: altin, fontSize: 12)),
      const SizedBox(height: 8),
      OyunButonu(
        yukseklik: 42,
        renk: turuncu,
        onTap: hedef.isEmpty || o.para < g ? null : () => widget.onBaslat(tur, plaka, sektor, g, sure),
        child: const Text('KAMPANYAYI BAŞLAT'),
      ),
    ]);
  }
}
