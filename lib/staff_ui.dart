// Personel arayüzü (G05): Dükkân'daki Çalışanlar bölümü, kadro sayfası, işe alım, personel merkezi (holding).
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'sound.dart';
import 'theme.dart';

const _rolSimgeleri = <String, IconData>{
  'kasiyer': Icons.point_of_sale_rounded,
  'satis': Icons.shopping_bag_rounded,
  'depo': Icons.inventory_2_rounded,
  'sofor': Icons.local_shipping_rounded,
  'uretim': Icons.precision_manufacturing_rounded,
  'guvenlik': Icons.shield_rounded,
  'muhasebeci': Icons.calculate_rounded,
  'satinalma': Icons.receipt_long_rounded,
  'pazarlama': Icons.campaign_rounded,
  'mudur': Icons.badge_rounded,
  'fmudur': Icons.factory_rounded,
  'bolge': Icons.explore_rounded,
  'finans': Icons.account_balance_rounded,
  'genel': Icons.workspace_premium_rounded,
};

Color rolRengi(Rol r) => r.rutbe == 1 ? mor : (r.id == 'kasiyer' || r.id == 'satis' ? mavi : (r.id == 'muhasebeci' ? yesil : turuncu));

Color mutlulukRengi(double m) => m >= 60 ? yesil : (m >= 35 ? altin : kirmizi);

/// Otomasyon rollerinin ayar seçenekleri (Kisi.ayar).
const _ayarSecenekleri = <String, List<String>>{
  'satinalma': ['En ucuz (müdür gibi)', 'En güvenilir firma', 'En kaliteli firma'],
  'pazarlama': ['El ilanı', 'Sosyal medya', 'Yerel radyo', 'Billboard'],
  'finans': ['Tampon 1 dönemlik gider', 'Tampon 2 dönemlik gider', 'Tampon 3 dönemlik gider', 'Tampon 4 dönemlik gider'],
  'bolge': ['Fiyata dokunma', 'Fiyatı talebe göre ayarla'],
};

const _otomasyonBilgisi = <String, String>{
  'satinalma': 'Kapsamdaki müdürsüz şubelerin siparişini ve tedarikçi seçimini yapar (40 şube).',
  'depo': 'Otomatik olmayan depoları doldurur, kapsamdaki şubelere depodan sevk eder (30 şube, 3 depo).',
  'pazarlama': 'Reklam bitince, getirisi maliyetini aşıyorsa yenisini başlatır (30 şube).',
  'finans': 'Fazla parayı mevduata yatırır, vade ve taksit için gerekeni çeker, pahalı krediyi erken kapatır.',
  'bolge': 'Bölgedeki 25 şubeyi yönetir: siparişleri verir, istenirse fiyatı ayarlar, yönetim yükünü taşır.',
  'genel': 'Holdingi yönetir: 200 şubeye bakar, eksik yöneticilerin işini (sipariş, depo, reklam, nakit) üstlenir.',
};

String _kisiOzeti(Oyun o, Kisi k) => '${tl(o.kisiMaasi(k))} / 30 dk';

/// Dükkân sayfasındaki Çalışanlar bölümü: kadro özeti, en önemli kişiler ve yönetim düğmeleri.
class KadroBolumu extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const KadroBolumu(this.o, this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final y = KadroYeri.sube(s);
    final ik = s.ik;
    final eksik = ik.eksik;
    final gosterilen = s.kadro.take(4).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Bolum('Çalışanlar', alt: '${s.kadro.length} kişi • maaş ${tl(o.aylikMaas(s))} / 30 dk${s.kadroSerbest && s.kadro.isNotEmpty ? ' • kazandırdığı +${tl(o.elemanKazanci(s))}' : ''}${o.sadeMod ? '' : ' • işe alım masrafı maaşın %25\'i'}'),
      Kutu(
        kenar: eksik > 0 ? kirmizi : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Gosterge(o.sadeMod ? 'Ekip' : 'Saha kadrosu', o.sadeMod ? '${s.kadro.length} kişi' : '${ik.saha} / ${ik.gereken}', Icons.groups_rounded, eksik > 0 ? kirmizi : yesil)),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Kapasite', '%${(ik.kapasite * 100).round()}', Icons.speed_rounded, mavi)),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('Müşteri', '%${(ik.talep * s.ikYonetim * 100).round()}', Icons.people_alt_rounded, ana)),
          ]),
          const SizedBox(height: 8),
          Text(
            o.sadeMod
                ? 'Ekibi Yönetim Kurulu\'ndaki İnsan Kaynakları Müdürü kurar: ${gorevAdi('kasiyer', s.meslek).toLowerCase()} ve ${gorevAdi('satis', s.meslek).toLowerCase()}.'
                : eksik > 0
                ? 'Kadro eksik: ${s.seviye}. seviye dükkân için en az ${ik.gereken} saha çalışanı (kasiyer, satış danışmanı, depo, güvenlik, şoför) gerekir. Eksik $eksik kişi müşteri kaybına ve yavaş hizmete yol açar.'
                : (s.seviye <= 1
                    ? 'İlk seviye dükkânı tek başına çevirebilirsin. Büyüdükçe her seviye için bir saha çalışanı gerekir.'
                    : 'Saha kadrosu tam. Mutlu ve eğitimli personel verimi artırır.'),
            style: bilgiStili.copyWith(fontSize: 12, color: eksik > 0 ? kirmizi : soluk),
          ),
          if (s.ikYonetim < 0.999) ...[
            const SizedBox(height: 6),
            Text('Holding çok büyük: yönetim yükü verimi %${((1 - s.ikYonetim) * 100).round()} düşürüyor. Bölge ya da genel müdür al.',
                style: bilgiStili.copyWith(fontSize: 12, color: turuncu)),
          ],
          if (gosterilen.isNotEmpty) const Divider(height: 22),
          for (final k in gosterilen) KisiSatiri(o, y, k),
          if (s.kadro.length > gosterilen.length) Text('+ ${s.kadro.length - gosterilen.length} kişi daha', style: bilgiStili),
          const SizedBox(height: 12),
          Row(children: [
            if (!o.sadeMod) ...[
              Expanded(
                child: OyunButonu(
                  yukseklik: 42,
                  ikon: Icons.person_add_rounded,
                  onTap: () => alttanAc(context, (_) => IseAlimSayfasi(o, y)),
                  child: const FittedBox(child: Text('İŞE AL')),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: OyunButonu(
                yukseklik: 42,
                renk: mor,
                ikon: Icons.manage_accounts_rounded,
                onTap: () => alttanAc(context, (_) => PersonelSayfasi(o, y)),
                child: const FittedBox(child: Text('KADROYU YÖNET')),
              ),
            ),
          ]),
        ]),
      ),
    ]);
  }
}

/// Kısa kişi satırı: ad, rol, mutluluk ve maaş.
class KisiSatiri extends StatelessWidget {
  final Oyun o;
  final KadroYeri y;
  final Kisi k;
  const KisiSatiri(this.o, this.y, this.k, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = k.rolu;
    return InkWell(
      onTap: () => alttanAc(context, (_) => PersonelSayfasi(o, y, odak: k)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Simge(_rolSimgeleri[r.id] ?? Icons.person_rounded, renk: rolRengi(r), boyut: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 13.5)),
              Text('${gorevAdi(k.rol, y.sube?.meslek)} • ${_kisiOzeti(o, k)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          SizedBox(width: 54, child: Ilerleme(k.mutluluk / 100, renk: mutlulukRengi(k.mutluluk), kalinlik: 6)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: soluk.withValues(alpha: 0.7), size: 18),
        ]),
      ),
    );
  }
}

/// Bir yerin kadrosu: kişi kartları (zam, terfi, eğitim, prim, çıkarma) ve işe alım.
class PersonelSayfasi extends StatefulWidget {
  final Oyun o;
  final KadroYeri y;
  final Kisi? odak;
  const PersonelSayfasi(this.o, this.y, {super.key, this.odak});

  @override
  State<PersonelSayfasi> createState() => _PersonelSayfasiState();
}

class _PersonelSayfasiState extends State<PersonelSayfasi> {
  String? rolFiltre;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, y = widget.y;
    final tum = o.kadroListesi(y);
    final roller = {for (final k in tum) k.rol}.toList();
    final l = [...tum.where((k) => rolFiltre == null || k.rol == rolFiltre)]..sort((a, b) {
        final c = b.rolu.rutbe.compareTo(a.rolu.rutbe);
        return c != 0 ? c : a.mutluluk.compareTo(b.mutluluk);
      });
    final ort = tum.isEmpty ? 0.0 : tum.fold(0.0, (t, k) => t + k.mutluluk) / tum.length;
    return Column(children: [
      SayfaBasligi('Kadro • ${y.ad}', alt: '${tum.length} kişi • ${tl(o.kadroMaasi(tum))} / 30 dk', sol: const Simge(Icons.groups_rounded, renk: mor, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (y.fabrika != null) _FabrikaIsciKarti(o, y.fabrika!),
          Row(children: [
            Expanded(child: Gosterge('Ort. mutluluk', tum.isEmpty ? '-' : '%${ort.round()}', Icons.mood_rounded, mutlulukRengi(ort))),
            const SizedBox(width: 8),
            Expanded(child: Gosterge('30 dakikalık maaş', tl(o.kadroMaasi(tum)), Icons.payments_rounded, altin)),
          ]),
          const SizedBox(height: 10),
          if (y.sube == null || !o.sadeMod)
            OyunButonu(
              yukseklik: 44,
              ikon: Icons.person_add_rounded,
              onTap: () => alttanAc(context, (_) => IseAlimSayfasi(o, y)),
              child: const FittedBox(child: Text('YENİ PERSONEL İŞE AL')),
            ),
          if (roller.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              SecimCipi('Hepsi', secili: rolFiltre == null, onTap: () => setState(() => rolFiltre = null)),
              for (final r in roller) SecimCipi(gorevAdi(r, y.sube?.meslek), secili: rolFiltre == r, onTap: () => setState(() => rolFiltre = r), renk: rolRengi(rolBul(r))),
            ]),
          ],
          const SizedBox(height: 10),
          if (l.isEmpty)
            Kutu(child: Text('Henüz kimse çalışmıyor. İşe alım ekranından aday havuzuna bak.', style: bilgiStili))
          else
            for (final k in l.take(60)) ...[
              KisiKarti(o, y, k, acik: widget.odak == k),
              const SizedBox(height: 10),
            ],
          if (l.length > 60) Text('+ ${l.length - 60} kişi daha (filtreyi daralt)', style: bilgiStili),
        ]),
      ),
    ]);
  }
}

/// Fabrikadaki anonim işçiler için zam ve prim.
class _FabrikaIsciKarti extends StatelessWidget {
  final Oyun o;
  final Fabrika f;
  const _FabrikaIsciKarti(this.o, this.f);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kutu(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Baslik(Icons.engineering_rounded, '${f.isci} işçi', renk: turuncu, alt: 'Standart maaşın %${(f.isciZam * 100).round()} üstü • ${tl(o.isciMaasi(f))} kişi başı'),
          const SizedBox(height: 10),
          Row(children: [
            const Text('Mutluluk', style: TextStyle(color: soluk, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: Ilerleme(f.isciMutluluk / 100, renk: mutlulukRengi(f.isciMutluluk), kalinlik: 8)),
            const SizedBox(width: 10),
            Text('%${f.isciMutluluk.round()}', style: TextStyle(color: mutlulukRengi(f.isciMutluluk), fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 4),
          Text('Üretim verimi %${(f.ikVerim * 100).round()}. Mutsuz işçi yavaş çalışır, çok mutsuzsa istifa eder.', style: bilgiStili.copyWith(fontSize: 11.5)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OyunButonu(
                yukseklik: 38,
                renk: yesil,
                onTap: () {
                  if (!o.fabrikaZam(f, 0.05)) bildir(context, 'Zam sınırı %50.', ikon: Icons.error_rounded, renk: kirmizi);
                },
                child: const FittedBox(child: Text('ZAM +%5')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OyunButonu(
                yukseklik: 38,
                renk: altin,
                onTap: () {
                  final t = o.fabrikaPrimTutari(f, 0.5);
                  if (!o.fabrikaPrim(f, 0.5)) bildir(context, 'Prim için ${tl(t)} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
                },
                child: FittedBox(child: Text('PRİM ½ MAAŞ • ${tl(o.fabrikaPrimTutari(f, 0.5))}')),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Tek kişinin kartı: bilgiler ve işlemler.
class KisiKarti extends StatelessWidget {
  final Oyun o;
  final KadroYeri y;
  final Kisi k;
  final bool acik;
  const KisiKarti(this.o, this.y, this.k, {super.key, this.acik = false});

  void _hata(BuildContext c, String m) => bildir(c, m, ikon: Icons.error_rounded, renk: kirmizi);

  Future<void> _cikar(BuildContext context) async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${k.ad} işten çıkarılsın mı?'),
        content: Text('Yarım dönemlik maaş kadar tazminat (${tl(o.tazminat(k))}) ödenir. Diğer çalışanlar tedirgin olur.', style: const TextStyle(color: soluk)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Çıkar', style: TextStyle(color: kirmizi))),
        ],
      ),
    );
    if (evet == true && context.mounted && !o.kisiCikar(y, k)) _hata(context, 'Tazminat için ${tl(o.tazminat(k))} gerekiyor.');
  }

  Future<double?> _sec(BuildContext context, String baslik, List<(String, double)> secenekler) => showModalBottomSheet<double>(
        context: context,
        backgroundColor: zemin2,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(baslik, style: baslikStili)),
            for (final (ad, v) in secenekler) ListTile(title: Text(ad), onTap: () => Navigator.pop(c, v)),
            const SizedBox(height: 8),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = k.rolu;
    final plaka = o.yerPlaka(y);
    final beklenen = k.beklenenMaas(plaka);
    final yetersizMaas = k.maas < beklenen * 0.92;
    final terfiSorun = o.terfiSorunu(y, k);
    final terfiRol = terfiYolu[k.rol];
    return Kutu(
      kenar: k.mutluluk < 30 ? kirmizi : (acik ? altin : null),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Simge(_rolSimgeleri[r.id] ?? Icons.person_rounded, renk: rolRengi(r), boyut: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.ad, style: baslikStili),
              Text(gorevAdi(k.rol, y.sube?.meslek), style: bilgiStili.copyWith(fontSize: 12)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_kisiOzeti(o, k), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: rakam)),
            Yildizlar((k.etkin * 3).clamp(0.0, 5.0), boyut: 13),
          ]),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Cip('${k.tecrube ~/ 12} yıl ${k.tecrube % 12} ay', renk: mavi),
          Cip(egitimAdlari[k.egitim], renk: mor),
          for (var i = 0; i < 3; i++) Cip('${yetenekAdlari[i]} ${k.yet[i]}', renk: i == r.yetenek ? altin : soluk),
          if (k.egitimde) const Cip('Eğitimde', renk: turuncu),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const SizedBox(width: 62, child: Text('Mutluluk', style: TextStyle(color: soluk, fontSize: 12))),
          Expanded(child: Ilerleme(k.mutluluk / 100, renk: mutlulukRengi(k.mutluluk), kalinlik: 7)),
          const SizedBox(width: 8),
          Text('%${k.mutluluk.round()}', style: TextStyle(color: mutlulukRengi(k.mutluluk), fontWeight: FontWeight.w800, fontSize: 12.5)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          const SizedBox(width: 62, child: Text('Verim', style: TextStyle(color: soluk, fontSize: 12))),
          Expanded(child: Ilerleme((k.etkin / 1.6).clamp(0.0, 1.0), renk: ana, kalinlik: 7)),
          const SizedBox(width: 8),
          Text('%${(k.etkin * 100).round()}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
        ]),
        if (yetersizMaas || k.mutluluk < 30) ...[
          const SizedBox(height: 6),
          Text(
            k.mutluluk < 30
                ? 'Çok mutsuz: verimi düştü, istifa edebilir. Zam, prim ya da eğitim ver.'
                : 'Maaşı piyasanın altında (piyasa: ${tl(beklenen * o.endeks)}). Mutluluğu düşebilir.',
            style: bilgiStili.copyWith(fontSize: 11.5, color: k.mutluluk < 30 ? kirmizi : turuncu),
          ),
        ],
        if (r.rutbe == 1 && _ayarSecenekleri.containsKey(r.id) && y.merkezMi) ...[
          const SizedBox(height: 6),
          Text('Ayar: ${_ayarSecenekleri[r.id]![k.ayar.clamp(0, _ayarSecenekleri[r.id]!.length - 1)]} • ${kapsamAdi(k.kapsam)}', style: bilgiStili.copyWith(fontSize: 11.5)),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Islem('ZAM', Icons.trending_up_rounded, yesil, k.sonZam == o.ay ? null : () async {
            final v = await _sec(context, 'Zam oranı', const [('%5', 0.05), ('%10', 0.10), ('%20', 0.20)]);
            if (v != null && context.mounted && !o.maasArtir(y, k, v)) _hata(context, 'Bu ay zam yapıldı.');
          }),
          _Islem('TERFİ', Icons.military_tech_rounded, mor, terfiSorun != null && terfiRol == null ? null : () {
            if (terfiSorun != null) {
              _hata(context, 'Terfi (${terfiRol == null ? '-' : rolBul(terfiRol).ad}): $terfiSorun');
            } else if (o.terfiEt(y, k)) {
              Ses.al();
            }
          }),
          _Islem('EĞİTİM • ${tl(o.kisiEgitimUcreti(k))}', Icons.school_rounded, mavi, o.egitimSorunu(k) != null
              ? null
              : () {
                  if (!o.egitimVer(y, k)) _hata(context, 'Eğitim için ${tl(o.kisiEgitimUcreti(k))} gerekiyor.');
                }),
          _Islem('PRİM', Icons.card_giftcard_rounded, altin, () async {
            final v = await _sec(context, 'Prim (30 dakikalık maaş katı)', [
              for (final x in const [0.5, 1.0, 2.0]) ('${x == 1.0 ? '1' : (x == 0.5 ? '½' : '2')} maaş • ${tl(o.primTutari(k, x))}', x)
            ]);
            if (v != null && context.mounted && !o.primVer(y, k, v)) _hata(context, 'Prim için ${tl(o.primTutari(k, v))} gerekiyor.');
          }),
          _Islem('ÇIKAR', Icons.person_remove_rounded, kirmizi, () => _cikar(context)),
        ]),
      ]),
    );
  }
}

class _Islem extends StatelessWidget {
  final String ad;
  final IconData ikon;
  final Color renk;
  final VoidCallback? onTap;
  const _Islem(this.ad, this.ikon, this.renk, this.onTap);

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(ikon, size: 16, color: onTap == null ? soluk : renk),
        label: Text(ad, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: onTap == null ? soluk : yazi1)),
        backgroundColor: renk.withValues(alpha: onTap == null ? 0.05 : 0.16),
        side: BorderSide(color: renk.withValues(alpha: 0.4)),
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      );
}

/// İşe alım: yer, rol ve ile göre aday havuzu.
class IseAlimSayfasi extends StatefulWidget {
  final Oyun o;
  final KadroYeri y;
  final String? rol;
  const IseAlimSayfasi(this.o, this.y, {super.key, this.rol});

  @override
  State<IseAlimSayfasi> createState() => _IseAlimSayfasiState();
}

class _IseAlimSayfasiState extends State<IseAlimSayfasi> {
  late String rol = widget.rol ?? roller.firstWhere((r) => r.yerde(widget.y.tip)).id;
  late int plaka = widget.o.yerPlaka(widget.y);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final o = widget.o, y = widget.y;
    final izinli = [for (final r in roller) if (r.yerde(y.tip)) r];
    final sorun = o.iseAlmaSorunu(y, rol);
    final l = sorun == null ? o.adaylar(y, rol, plaka: plaka) : <Kisi>[];
    final piyasa = piyasaMaasi(rol, plaka) * o.endeks;
    return Column(children: [
      SayfaBasligi('İşe alım • ${y.ad}', alt: 'Aday havuzu ${ilBul(plaka).ad} • ${rolBul(rol).ad} piyasa maaşı ${tl(piyasa)}', sol: const Simge(Icons.person_search_rounded, renk: ana, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in izinli) SecimCipi('${r.ikon} ${r.ad}', secili: rol == r.id, renk: rolRengi(r), onTap: () => setState(() => rol = r.id)),
          ]),
          const SizedBox(height: 10),
          Text(rolBul(rol).bilgi, style: bilgiStili),
          const SizedBox(height: 10),
          Row(children: [
            const Text('Aday havuzu ili: ', style: TextStyle(color: soluk, fontSize: 13)),
            Expanded(
              child: DropdownButton<int>(
                isExpanded: true,
                value: plaka,
                dropdownColor: zemin2,
                items: [for (final il in iller) DropdownMenuItem(value: il.plaka, child: Text('${il.plaka} ${il.ad}'))],
                onChanged: (v) => setState(() => plaka = v ?? plaka),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          if (sorun != null)
            Kutu(kenar: kirmizi, child: Text(sorun, style: const TextStyle(color: kirmizi)))
          else ...[
            for (final a in l) ...[
              _AdayKarti(o, y, a, plaka),
              const SizedBox(height: 10),
            ],
            OyunButonu(
              yukseklik: 42,
              renk: kartAcik,
              ikon: Icons.refresh_rounded,
              onTap: o.adaylariYenile,
              child: const FittedBox(child: Text('BAŞKA ADAYLAR GETİR')),
            ),
          ],
        ]),
      ),
    ]);
  }
}

class _AdayKarti extends StatelessWidget {
  final Oyun o;
  final KadroYeri y;
  final Kisi a;
  final int plaka;
  const _AdayKarti(this.o, this.y, this.a, this.plaka);

  @override
  Widget build(BuildContext context) {
    final r = a.rolu;
    final piyasa = piyasaMaasi(r.id, plaka);
    return Kutu(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Simge(_rolSimgeleri[r.id] ?? Icons.person_rounded, renk: rolRengi(r), boyut: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.ad, style: baslikStili),
              Text('${a.tecrube ~/ 12} yıl ${a.tecrube % 12} ay tecrübe • ${egitimAdlari[a.egitim]}', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tl(a.maas * o.endeks), style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: rakam)),
            Text(a.maas > piyasa * 1.05 ? 'pahalı' : (a.maas < piyasa * 0.95 ? 'ucuz' : 'piyasa'), style: bilgiStili.copyWith(fontSize: 11)),
          ]),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Yildizlar((a.etkin * 3).clamp(0.0, 5.0), boyut: 14),
          const SizedBox(width: 10),
          Expanded(child: Text('${yetenekAdlari[0]} ${a.yet[0]} • ${yetenekAdlari[1]} ${a.yet[1]} • ${yetenekAdlari[2]} ${a.yet[2]}', style: bilgiStili.copyWith(fontSize: 11.5))),
        ]),
        const SizedBox(height: 10),
        OyunButonu(
          yukseklik: 40,
          onTap: () {
            if (o.kisiIseAl(y, a)) {
              Ses.al();
              bildir(context, '${a.ad} işe başladı.', ikon: Icons.check_circle_rounded, renk: yesil);
              // Tek kişilik görevlerde (müdür) form "zaten var" uyarısı göstermesin diye kapanır.
              if (const {'mudur', 'fmudur', 'genel'}.contains(a.rol)) Navigator.of(context).maybePop();
            } else {
              bildir(context, 'İşe alım masrafı ${tl(o.iseAlimMasrafi(a))} gerekiyor.', ikon: Icons.error_rounded, renk: kirmizi);
            }
          },
          child: FittedBox(child: Text('İŞE AL • masraf ${tl(o.iseAlimMasrafi(a))}')),
        ),
      ]),
    );
  }
}

/// Holding personel merkezi: yönetim yükü, otomasyon yöneticileri, merkez kadrosu ve şubeler için filtreli toplu işlemler.
class PersonelMerkeziSayfasi extends StatefulWidget {
  final Oyun o;
  const PersonelMerkeziSayfasi(this.o, {super.key});

  @override
  State<PersonelMerkeziSayfasi> createState() => _PersonelMerkeziSayfasiState();
}

class _PersonelMerkeziSayfasiState extends State<PersonelMerkeziSayfasi> {
  String filtre = 'hepsi';
  String? zincir;
  int gosterilen = 20;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.o, builder: (context, _) => _icerik(context));

  List<Sube> _suzulmus(Oyun o) => [
        for (final s in o.subeler)
          if ((zincir == null || s.meslekAdi == zincir) &&
              switch (filtre) {
                'eksik' => s.ik.eksik > 0,
                'mudursuz' => !s.ik.var_('mudur'),
                'mutsuz' => s.kadro.any((k) => k.mutluluk < 40),
                'bos' => s.kadro.isEmpty,
                _ => true,
              })
            s
      ];

  Widget _icerik(BuildContext context) {
    final o = widget.o;
    final merkez = const KadroYeri.merkez();
    final l = _suzulmus(o);
    final yuk = o.yonetimYuku, kap = o.yonetimKapasitesi;
    final zincirler = o.zincirler;
    final kisiler = [for (final s in l) for (final k in s.kadro) (KadroYeri.sube(s), k)];
    return Column(children: [
      SayfaBasligi('Personel merkezi', alt: '${o.ikToplamKisi} kişi • ${tl(o.ikToplamMaas)} / 30 dk maaş', sol: const Simge(Icons.groups_rounded, renk: mor, boyut: 44)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Kutu(
            kenar: o.ikAsim > 0 ? turuncu : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Baslik(Icons.account_tree_rounded, 'Yönetim yükü', renk: o.ikAsim > 0 ? turuncu : yesil, alt: '${yuk.round()} birim (şube + 3 x fabrika) / ${kap.round()} kapasite'),
              const SizedBox(height: 10),
              Ilerleme((yuk / max(1.0, kap)).clamp(0.0, 1.0), renk: o.ikAsim > 0 ? turuncu : yesil, kalinlik: 8),
              const SizedBox(height: 8),
              Text(
                o.ikAsim > 0
                    ? 'Üst yönetici yetersiz: bütün şubelerde müşteri ve kapasite en çok %${(o.ikAsim * 40).round()} düşük. Her bölge müdürü 25, genel müdür 200 şubeye bakar.'
                    : 'Sen $serbestSubeSayisi şubeye kadar tek başına bakabilirsin. Daha büyüyünce bölge müdürü ve genel müdür gerekir; maaşları pahalıdır.',
                style: bilgiStili.copyWith(fontSize: 12),
              ),
            ]),
          ),
          const Bolum('Yönetici otomasyonu', alt: 'Yöneticiler kendi alanlarını kurallara göre yürütür'),
          for (final id in const ['satinalma', 'depo', 'pazarlama', 'finans', 'bolge', 'genel']) ...[
            _OtomasyonKarti(o, id),
            const SizedBox(height: 10),
          ],
          Bolum('Merkez kadrosu', alt: '${o.merkezKadro.length} kişi • ${tl(o.merkezMaasi)} / 30 dk'),
          OyunButonu(
            yukseklik: 44,
            renk: mor,
            ikon: Icons.manage_accounts_rounded,
            onTap: () => alttanAc(context, (_) => PersonelSayfasi(o, merkez)),
            child: const FittedBox(child: Text('MERKEZ KADROSUNU YÖNET')),
          ),
          Bolum('Şubeler', alt: '${l.length} / ${o.subeler.length} şube listeleniyor'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (k, ad) in const [('hepsi', 'Hepsi'), ('eksik', 'Eksik kadro'), ('mudursuz', 'Müdürsüz'), ('mutsuz', 'Mutsuz çalışan'), ('bos', 'Kimsesiz')])
              SecimCipi(ad, secili: filtre == k, onTap: () => setState(() {
                    filtre = k;
                    gosterilen = 20;
                  })),
          ]),
          if (zincirler.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              SecimCipi('Tüm zincirler', secili: zincir == null, onTap: () => setState(() => zincir = null)),
              for (final z in zincirler) SecimCipi('${z.meslek.ikon} ${z.ad}', secili: zincir == z.meslek.ad, onTap: () => setState(() => zincir = z.meslek.ad)),
            ]),
          ],
          const SizedBox(height: 10),
          Kutu(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Toplu işlem (${l.length} şube, ${kisiler.length} kişi)', style: baslikStili),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (!o.sadeMod) _Islem('Müdür ata', Icons.badge_rounded, mor, l.isEmpty ? null : () => _sonuc(context, '${o.eksikRolAta(l, 'mudur')} şubeye müdür alındı.')),
                if (!o.sadeMod) _Islem('Kasiyer ata', Icons.point_of_sale_rounded, mavi, l.isEmpty ? null : () => _sonuc(context, '${o.eksikRolAta(l, 'kasiyer')} şubeye kasiyer alındı.')),
                if (!o.sadeMod) _Islem('Güvenlik ata', Icons.shield_rounded, turuncu, l.isEmpty ? null : () => _sonuc(context, '${o.eksikRolAta(l, 'guvenlik')} şubeye güvenlik alındı.')),
                _Islem('Prim ½ maaş', Icons.card_giftcard_rounded, altin, kisiler.isEmpty ? null : () => _sonuc(context, '${o.topluPrim(kisiler, 0.5)} kişiye prim verildi.')),
                _Islem('Zam %5', Icons.trending_up_rounded, yesil, kisiler.isEmpty ? null : () => _sonuc(context, '${o.topluMaasArtir(kisiler, 0.05)} kişiye zam yapıldı.')),
              ]),
            ]),
          ),
          const SizedBox(height: 10),
          for (final s in l.take(gosterilen)) ...[
            _SubeSatiri(o, s),
            const SizedBox(height: 8),
          ],
          if (l.length > gosterilen)
            OyunButonu(
              yukseklik: 40,
              renk: kartAcik,
              onTap: () => setState(() => gosterilen += 30),
              child: FittedBox(child: Text('DAHA FAZLA GÖSTER (${l.length - gosterilen})')),
            ),
        ]),
      ),
    ]);
  }

  void _sonuc(BuildContext context, String yazi) => bildir(context, yazi, ikon: Icons.groups_rounded, renk: mor);
}

class _SubeSatiri extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const _SubeSatiri(this.o, this.s);

  @override
  Widget build(BuildContext context) {
    final ik = s.ik;
    final ort = s.kadro.isEmpty ? 0.0 : s.kadro.fold(0.0, (t, k) => t + k.mutluluk) / s.kadro.length;
    return GestureDetector(
      onTap: () => alttanAc(context, (_) => PersonelSayfasi(o, KadroYeri.sube(s))),
      child: Kutu(
        padding: const EdgeInsets.all(12),
        kenar: ik.eksik > 0 ? kirmizi : null,
        child: Row(children: [
          Text(s.meslek.ikon, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.ad} • ${s.il.ad}', maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 13.5)),
              Text('${s.kadro.length} kişi • saha ${ik.saha}/${ik.gereken} • ${tl(o.aylikMaas(s))}${ik.var_('mudur') ? ' • müdürlü' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          if (s.kadro.isNotEmpty) Text('%${ort.round()}', style: TextStyle(color: mutlulukRengi(ort), fontWeight: FontWeight.w800)),
          const Icon(Icons.chevron_right_rounded, color: soluk, size: 18),
        ]),
      ),
    );
  }
}

/// Bir otomasyon rolü: kimler çalışıyor, kapsam ve ayar; yoksa işe alım.
class _OtomasyonKarti extends StatelessWidget {
  final Oyun o;
  final String id;
  const _OtomasyonKarti(this.o, this.id);

  @override
  Widget build(BuildContext context) {
    final r = rolBul(id);
    final kisiler = o.merkezKadro.where((k) => k.rol == id).toList();
    final secenekler = _ayarSecenekleri[id];
    final kapsamlar = <String>['', ...{for (final s in o.subeler) 'b:${s.il.bolge}'}, ...{for (final s in o.subeler) 'm:${s.meslekAdi}'}];
    return Kutu(
      kenar: kisiler.isEmpty ? null : yesil,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Simge(_rolSimgeleri[id] ?? Icons.person_rounded, renk: rolRengi(r), boyut: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.ad, style: baslikStili),
              Text('${tl(r.maas * o.endeks)} / 30 dk • ${kisiler.length} kişi', style: bilgiStili.copyWith(fontSize: 11.5)),
            ]),
          ),
          IconButton(
            tooltip: 'İşe al',
            onPressed: () => alttanAc(context, (_) => IseAlimSayfasi(o, const KadroYeri.merkez(), rol: id)),
            icon: const Icon(Icons.person_add_rounded, color: ana),
          ),
        ]),
        const SizedBox(height: 6),
        Text(_otomasyonBilgisi[id] ?? r.bilgi, style: bilgiStili.copyWith(fontSize: 12)),
        for (final k in kisiler) ...[
          const Divider(height: 18),
          Row(children: [
            Expanded(child: Text('${k.ad} • %${(k.etkin * 100).round()} verim', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
            IconButton(
              tooltip: 'Kadro',
              visualDensity: VisualDensity.compact,
              onPressed: () => alttanAc(context, (_) => PersonelSayfasi(o, const KadroYeri.merkez(), odak: k)),
              icon: const Icon(Icons.manage_accounts_rounded, size: 20),
            ),
          ]),
          if (id != 'genel' && id != 'finans')
            DropdownButton<String>(
              isExpanded: true,
              value: kapsamlar.contains(k.kapsam) ? k.kapsam : '',
              dropdownColor: zemin2,
              items: [for (final c in kapsamlar) DropdownMenuItem(value: c, child: Text('Kapsam: ${kapsamAdi(c)}'))],
              onChanged: (v) => o.yoneticiAyarla(k, kapsam: v ?? ''),
            ),
          if (secenekler != null)
            DropdownButton<int>(
              isExpanded: true,
              value: k.ayar.clamp(0, secenekler.length - 1),
              dropdownColor: zemin2,
              items: [for (var i = 0; i < secenekler.length; i++) DropdownMenuItem(value: i, child: Text(secenekler[i]))],
              onChanged: (v) => o.yoneticiAyarla(k, ayar: v ?? 0),
            ),
        ],
      ]),
    );
  }
}
