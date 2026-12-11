// Mesleklere özel oynanış ekranları (G04): Dükkân sayfasındaki arketip kartı ve alttan açılan
// yönetim sayfası. Her arketipin kendi bölümü vardır; kurallar lib/jobs_ops*.dart içindedir.
import 'dart:math';

import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';

IconData arketipIkonu(Arketip a) => switch (a) {
      Arketip.market => Icons.storefront_rounded,
      Arketip.firin => Icons.bakery_dining_rounded,
      Arketip.restoran => Icons.restaurant_menu_rounded,
      Arketip.galeri => Icons.directions_car_filled_rounded,
      Arketip.konaklama => Icons.hotel_rounded,
      Arketip.kuyumcu => Icons.diamond_rounded,
      Arketip.insaat => Icons.apartment_rounded,
      Arketip.lojistik => Icons.local_shipping_rounded,
      Arketip.atolye => Icons.precision_manufacturing_rounded,
      Arketip.tarim => Icons.agriculture_rounded,
      Arketip.akaryakit => Icons.local_gas_station_rounded,
      Arketip.randevu => Icons.event_available_rounded,
      Arketip.eticaret => Icons.shopping_bag_rounded,
      Arketip.turizm => Icons.flight_takeoff_rounded,
      Arketip.proje => Icons.integration_instructions_rounded,
      Arketip.uyelik => Icons.groups_rounded,
    };

String _say(double a) {
  if (a >= 1000) return tl(a).substring(1);
  return a.toStringAsFixed(a == a.roundToDouble() || a >= 100 ? 0 : 1).replaceAll('.', ',');
}

String _yuzde(double x) => '%${(x * 100).round()}';

/// Dükkân sayfasındaki kısa özet ve yönetim düğmesi.
class MeslekKarti extends StatelessWidget {
  final Oyun o;
  final Sube s;
  const MeslekKarti(this.o, this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final a = arketipi(s.meslek);
    final ozet = meslekOzeti(o, s);
    return Kutu(
      child: Column(children: [
        Baslik(arketipIkonu(a), a.ad, renk: s.meslek.sektor.renk, alt: a.aciklama),
        const SizedBox(height: 10),
        for (final (ad, deger) in ozet) Satir(ad, deger),
        if (o.mkOtomatik(s)) ...[
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.badge_rounded, size: 16, color: mor),
            const SizedBox(width: 6),
            Expanded(child: Text('Müdür dakikalık kararları kendisi veriyor.', style: bilgiStili.copyWith(fontSize: 12.5))),
          ]),
        ],
        const SizedBox(height: 12),
        OyunButonu(
          renk: s.meslek.sektor.renk,
          yukseklik: 46,
          ikon: Icons.tune_rounded,
          onTap: () => alttanAc(context, (_) => MeslekSayfasi(o, s)),
          child: const FittedBox(child: Text('İŞLETMEYİ YÖNET')),
        ),
      ]),
    );
  }
}

/// Kartta görünen iki üç satırlık özet.
List<(String, String)> meslekOzeti(Oyun o, Sube s) => switch (o.mekanik(s)) {
      final MarketDurumu d => [
          ('Dünkü müşteri / kaçan', '${_say(d.dunMusteri)} / ${_say(d.dunKacan)}'),
          ('Kampanya', d.kampanyaVar(o.bugun) ? '${_yuzde(d.kampanya)} indirim, ${d.kampanyaBitis - o.bugun} dk' : 'yok'),
        ],
      final FirinDurumu d => [
          ('Dakikalık üretim hedefi', d.hedef <= 0 ? 'kapalı (toptancıdan alıyorsun)' : _say(d.hedef)),
          ('Dün üretilen / bayat', '${_say(d.dunUretim)} / ${_say(d.dunFire)}'),
        ],
      final RestoranDurumu d => [
          ('Masa / aşçı', '${d.masa} / ${d.asci}'),
          ('Dünkü müşteri / kaçan', '${_say(d.dunMusteri)} / ${_say(d.dunKacan)}'),
        ],
      final GaleriDurumu d => [
          ('Galerideki araç', '${d.araclar.length} / ${o.galeriKapasitesi(s)}'),
          ('Bekleyen alıcı teklifi', '${d.alicilar.length}'),
        ],
      final KonaklamaDurumu d => [
          ('${konaklamaBirimi(s.meslekAdi).$1} / dünkü doluluk', '${d.birim} / ${_yuzde(d.dunDoluluk)}'),
          ('Grup talebi', '${d.talepler.length}'),
        ],
      final KuyumcuDurumu d => [
          ('${kiymetliAdi(s.meslekAdi)} fiyatı', tl(o.kiymetliFiyati(s.meslek))),
          ('Has stok', '${_say(d.has)} ${s.meslekAdi == 'Döviz bürosu' ? 'dolar' : 'gr'}'),
        ],
      final InsaatDurumu d => [
          ('Arsa / proje', '${d.arsalar.length} / ${d.projeler.length}'),
          ('Satılık / kiradaki daire', '${d.projeler.fold(0, (t, p) => t + p.satilik)} / ${d.projeler.fold(0, (t, p) => t + p.kiralik)}'),
        ],
      final LojistikDurumu d => [
          ('Araç / şoför', '${d.araclar.length} / ${d.sofor}'),
          ('Sözleşme / zamanında teslim', '${d.sozlesmeler.length} / ${_yuzde(d.zamanindaOrani)}'),
        ],
      final AtolyeDurumu d => [
          ('Makine / işçi', '${d.makine} / ${d.isci}'),
          ('Açık sipariş', '${d.siparisler.length}'),
        ],
      final TarimDurumu d => tarimBilgisi(s.meslekAdi).hayvan
          ? [
              (tarimBilgisi(s.meslekAdi).birim, '${d.ekili.round()} / ${o.enFazlaHayvan(s)}'),
              ('Dünkü verim', _say(d.dunUretim)),
            ]
          : [
              ('Arazi / ekili', '${_say(o.toplamArazi(s))} / ${_say(d.ekili)} dönüm'),
              ('Büyüme / hava', '${_yuzde(d.buyume)} / ${havaAdlari[d.hava]}'),
            ],
      final AkaryakitDurumu d => [
          ('Litre fiyatı', tlKurusu(o.litreFiyati(s))),
          ('Dünkü araç / pompa', '${d.dunArac.round()} / ${d.pompa}'),
        ],
      final RandevuDurumu d => [
          ('Kadro', '${d.uzmanlar.length} ${uzmanAdi(s.meslekAdi)}'),
          ('Dünkü randevu / kaçan', '${_say(d.dunRandevu)} / ${_say(d.dunKacan)}'),
        ],
      final EticaretDurumu d => [
          ('Online mağaza', d.acik ? 'açık, ${o.listelenen(s).length} ürün' : 'kapalı'),
          ('Dünkü sipariş / iade', '${_say(d.dunSiparis)} / ${_say(d.dunIade)}'),
        ],
      final TurizmDurumu d => [
          ('Otel anlaşması / paket', '${d.anlasmalar.length} / ${d.paketler.length}'),
          ('Toplam yolcu', '${d.toplamYolcu}'),
        ],
      final ProjeDurumu d => [
          ('Ekip / proje', '${d.calisan + 1} / ${d.projeler.length}'),
          ('Abone / ücret', '${d.aboneler} / ${tl(d.aylikAbonelik)}'),
        ],
      final UyelikDurumu d => [
          ('${uyelikBilgisi(s.meslekAdi).$3} / kontenjan', '${d.uye.floor()} / ${o.uyeKontenjani(s)}'),
          ('30 dakikalık ücret', tl(o.aidatTL(s))),
        ],
      _ => const [],
    };

String tlKurusu(double v) => '₺${v.toStringAsFixed(2).replaceAll('.', ',')}';

const _etiketStili = TextStyle(color: soluk, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1);
Widget _etiket(String y) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 8), child: Text(y.toUpperCase(), style: _etiketStili));

/// Küçük işlem düğmesi.
class _Dugme extends StatelessWidget {
  final String yazi;
  final Color renk;
  final VoidCallback? onTap;
  const _Dugme(this.yazi, this.onTap, {this.renk = ana});

  @override
  Widget build(BuildContext context) => Material(
        color: renk.withValues(alpha: onTap == null ? 0.06 : 0.18),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Text(yazi, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: onTap == null ? soluk : renk)),
          ),
        ),
      );
}

/// Liste öğesi: başlık, alt yazı, isteğe bağlı gösterge ve düğmeler.
class _Kalem extends StatelessWidget {
  final String baslik;
  final String? alt;
  final Widget? sag, ara;
  final List<Widget> dugmeler;
  const _Kalem(this.baslik, {this.alt, this.sag, this.ara, this.dugmeler = const []});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kartAcik, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(baslik, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (alt != null) Text(alt!, maxLines: 3, overflow: TextOverflow.ellipsis, style: bilgiStili.copyWith(fontSize: 12)),
              ]),
            ),
            if (sag != null) ...[const SizedBox(width: 8), sag!],
          ]),
          if (ara != null) ...[const SizedBox(height: 8), ara!],
          if (dugmeler.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.end, children: dugmeler),
          ],
        ]),
      );
}

Widget _gostergeler(List<Widget> l) => Row(children: [
      for (var i = 0; i < l.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: l[i]),
      ],
    ]);

Widget _bos(String y) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(y, style: bilgiStili));

/// Arketipin yönetim sayfası.
class MeslekSayfasi extends StatefulWidget {
  final Oyun o;
  final Sube s;
  const MeslekSayfasi(this.o, this.s, {super.key});

  @override
  State<MeslekSayfasi> createState() => _MeslekSayfasiState();
}

class _MeslekSayfasiState extends State<MeslekSayfasi> {
  final Map<String, num> _secim = {};
  Oyun get o => widget.o;
  Sube get s => widget.s;
  int _al(String k, int v) => (_secim[k] ?? v).toInt();
  double _ald(String k, double v) => (_secim[k] ?? v).toDouble();
  void _sec(String k, num v) => setState(() => _secim[k] = v);

  void _sonuc(bool ok, String iyi, [String kotu = 'Yapılamadı: para, yer ya da sınır yetmiyor.']) =>
      bildir(context, ok ? iyi : kotu, ikon: ok ? Icons.check_circle_rounded : Icons.error_rounded, renk: ok ? yesil : kirmizi);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: o, builder: (context, _) => _icerik(context));

  Widget _icerik(BuildContext context) {
    final a = arketipi(s.meslek);
    final d = o.mekanik(s);
    final govde = switch (d) {
      final MarketDurumu x => _market(x),
      final FirinDurumu x => _firin(x),
      final RestoranDurumu x => _restoran(x),
      final GaleriDurumu x => _galeri(x),
      final KonaklamaDurumu x => _konaklama(x),
      final KuyumcuDurumu x => _kuyumcu(x),
      final InsaatDurumu x => _insaat(x),
      final LojistikDurumu x => _lojistik(x),
      final AtolyeDurumu x => _atolye(x),
      final TarimDurumu x => _tarim(x),
      final AkaryakitDurumu x => _akaryakit(x),
      final RandevuDurumu x => _randevu(x),
      final EticaretDurumu x => _eticaret(x),
      final TurizmDurumu x => _turizm(x),
      final ProjeDurumu x => _proje(x),
      final UyelikDurumu x => _uyelik(x),
      _ => const <Widget>[],
    };
    final mudur = s.var_('mudur');
    return Column(children: [
      SayfaBasligi(a.ad, alt: '${s.ad} • ${s.il.ad}', sol: Simge(arketipIkonu(a), renk: s.meslek.sektor.renk)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
          Text(a.aciklama, style: bilgiStili),
          const SizedBox(height: 10),
          _Kalem(
            'Müdüre bırak',
            alt: mudur
                ? 'Açıkken müdür her dakika bu işletmenin kararlarını kendisi verir.'
                : 'Otomasyon için dükkâna müdür alman gerekir (Çalışanlar bölümü).',
            sag: Switch(value: d.oto, onChanged: mudur ? (v) => o.mkOtoAyarla(s, v) : null),
          ),
          ...govde,
          const SizedBox(height: 8),
          Text('Bu mekaniğin dakikalık ortalama etkisi: ${isaretli(d.gunNet, tl)} (tahmini kâra dahil)', style: bilgiStili.copyWith(fontSize: 12)),
        ]),
      ),
    ]);
  }

  // --- Market ---

  List<Widget> _market(MarketDurumu d) {
    const saatler = [0.3, 0.45, 0.6, 0.85, 1.0, 0.8, 0.7, 0.75, 0.95, 0.9, 0.6, 0.35];
    final kampanya = d.kampanyaVar(o.bugun);
    final oran = _ald('ko', 0.1), gun = _al('kg', 3);
    return [
      _gostergeler([
        Gosterge('Müşteri', _say(d.dunMusteri), Icons.people_alt_rounded, mavi, alt: 'dün'),
        Gosterge('Kaçan', _say(d.dunKacan), Icons.directions_walk_rounded, d.dunKacan > 0 ? turuncu : soluk, alt: 'kasa yetmedi'),
        Gosterge('Raf', '${s.kapasite}', Icons.inventory_2_rounded, yesil, alt: 'kapasite'),
      ]),
      _etiket('Müşteri yoğunluğu (saatlik tahmin)'),
      SizedBox(
        height: 64,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < saatler.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(height: 46 * saatler[i], decoration: BoxDecoration(color: mavi.withValues(alpha: 0.3 + 0.6 * saatler[i]), borderRadius: BorderRadius.circular(4))),
                  const SizedBox(height: 2),
                  Text('${8 + i}', style: const TextStyle(color: soluk, fontSize: 9)),
                ]),
              ),
            ),
        ]),
      ),
      Text('Kaçan müşteri çoksa kasiyer al ya da dükkânı büyüt; fiyatı Fiyatlar kartından değiştirirsin.', style: bilgiStili.copyWith(fontSize: 12)),
      _etiket('Kampanya'),
      if (kampanya)
        _Kalem('${_yuzde(d.kampanya)} indirim sürüyor', alt: '${d.kampanyaBitis - o.bugun} dk kaldı • dakikalık gider ${tl(o.kampanyaGunlukGideri(s))}', dugmeler: [
          _Dugme('BİTİR', () => o.kampanyaBitir(s), renk: kirmizi),
        ])
      else
        _Kalem('İndirim kampanyası', alt: 'Fiyat düşer, müşteri indirimin üç katı artar. Dakikalık gider ${tl(o.kampanyaGunlukGideri(s))}.', ara: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in const [0.1, 0.2]) SecimCipi(_yuzde(x), secili: oran == x, onTap: () => _sec('ko', x)),
          for (final x in const [3, 7]) SecimCipi('$x dk', secili: gun == x, onTap: () => _sec('kg', x)),
        ]), dugmeler: [
          _Dugme('BAŞLAT', () => _sonuc(o.kampanyaBaslat(s, oran, gun), 'Kampanya başladı.'), renk: yesil),
        ]),
      _etiket('Raf kapasitesi'),
      _Kalem('Raf ve arka depoyu genişlet', alt: 'Seviye ${d.rafSeviye}/3 • her seviye stok yerini %25 artırır', dugmeler: [
        _Dugme(d.rafSeviye >= 3 ? 'EN ÜST' : tl(o.rafGenisletmeUcreti(s)), d.rafSeviye >= 3 ? null : () => _sonuc(o.rafGenislet(s), 'Raflar genişledi.')),
      ]),
    ];
  }

  // --- Fırın ---

  List<Widget> _firin(FirinDurumu d) {
    final g = firinGirdileri(s.meslekAdi);
    final kap = o.firinKapasitesi(s);
    final gunluk = max(1.0, d.hedef > 0 ? d.hedef : kap / 2);
    final toptan = o.tahminiMaliyet(s);
    return [
      _gostergeler([
        Gosterge('Üretim', _say(d.dunUretim), Icons.bakery_dining_rounded, yesil, alt: 'dün'),
        Gosterge('Bayat', _say(d.dunFire), Icons.delete_sweep_rounded, d.dunFire > 0 ? kirmizi : soluk, alt: 'fire'),
        Gosterge('Kapasite', _say(kap), Icons.local_fire_department_rounded, turuncu, alt: 'dakikalık'),
      ]),
      _etiket('Dakikalık üretim hedefi'),
      _Kalem(d.hedef <= 0 ? 'Kendi üretimin kapalı' : 'Her sabah ${_say(d.hedef)} ${s.meslek.sektor.urun} üretilir',
          alt: 'Birim maliyet ${tlKurusu(o.uretimBirimMaliyeti(s))} • toptancıdan ${tlKurusu(toptan)}. Satılmayan dünkü ürünün ${_yuzde(o.bayatOrani(s.meslekAdi))} kadarı bayatlar.',
          ara: Slider(value: d.hedef.clamp(0.0, max(1.0, kap)), min: 0, max: max(1.0, kap), onChanged: (v) => o.uretimHedefi(s, v))),
      _etiket('Girdi stoğu'),
      Satir('${g[0]} (kg)', _say(d.ana), alt: '${_say(d.ana / firinRecetesi.ana)} birimlik'),
      Satir('${g[1]} (kg)', _say(d.katki), alt: '${_say(d.katki / firinRecetesi.katki)} birimlik'),
      Satir(g[2], 'şebekeden', alt: 'Su ve enerji üretimde ödenir'),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final n in const [1, 5])
          _Dugme('$n GÜNLÜK AL (${tl(n * gunluk * (firinRecetesi.ana * o.firinGirdiFiyati(0) + firinRecetesi.katki * o.firinGirdiFiyati(1)))})',
              () => _sonuc(o.girdiAl(s, n * gunluk * firinRecetesi.ana, n * gunluk * firinRecetesi.katki), 'Girdi alındı.'),
              renk: yesil),
      ]),
      _etiket('Fırın'),
      _Kalem('Fırını büyüt', alt: 'Seviye ${d.firin}/4 • kapasite %40 artar', dugmeler: [
        _Dugme(d.firin >= 4 ? 'EN ÜST' : tl(o.firinYukseltmeUcreti(s)), d.firin >= 4 ? null : () => _sonuc(o.firinYukselt(s), 'Fırın büyüdü.')),
      ]),
    ];
  }

  // --- Restoran ---

  List<Widget> _restoran(RestoranDurumu d) {
    final l = urunleri(s.meslek);
    return [
      _gostergeler([
        Gosterge('Müşteri', _say(d.dunMusteri), Icons.people_alt_rounded, mavi, alt: 'dün'),
        Gosterge('Kaçan', _say(d.dunKacan), Icons.directions_walk_rounded, d.dunKacan > 0 ? turuncu : soluk, alt: 'yer yoktu'),
        Gosterge('Kapasite', _yuzde(o.restoranKapasiteOrani(d)), Icons.table_restaurant_rounded, yesil, alt: 'masa ve mutfak'),
      ]),
      _etiket('Salon ve mutfak'),
      _Kalem('Masa: ${d.masa}/${o.enFazlaMasa(s)}', alt: 'Kapasiteyi masa ve mutfağın azı belirler.', dugmeler: [
        _Dugme('+ MASA ${tl(o.masaUcreti(s))}', d.masa >= o.enFazlaMasa(s) ? null : () => _sonuc(o.masaEkle(s), 'Masa eklendi.')),
      ]),
      _Kalem('Aşçı: ${d.asci} (sen dahil değil)', alt: 'Aşçı maaşı ${tl(o.asciMaasi())} / 30 dk, ilki ücretsiz usta', dugmeler: [
        _Dugme('ÇIKAR', d.asci <= 1 ? null : () => _sonuc(o.asciCikar(s), 'Aşçı ayrıldı.'), renk: kirmizi),
        _Dugme('İŞE AL', d.asci >= o.enFazlaAsci(s) ? null : () => _sonuc(o.asciAl(s), 'Aşçı işe başladı.'), renk: yesil),
      ]),
      _etiket('Porsiyon'),
      Wrap(spacing: 6, children: [
        SecimCipi('Standart', secili: !d.bol, onTap: () => o.porsiyonAyarla(s, false)),
        SecimCipi('Bol porsiyon', secili: d.bol, alt: 'malzeme +%20, memnuniyet ↑', onTap: () => o.porsiyonAyarla(s, true)),
      ]),
      _etiket('Menü ve tarif maliyeti'),
      for (final i in s.raftakiler)
        () {
          final (c, f) = o.tarifMaliyeti(s, i);
          return Satir('${l[i].ikon} ${l[i].ad}', '${tl(f)} / ${tl(c)}', alt: 'satış / malzeme • marj ${_yuzde(f <= 0 ? 0 : (f - c) / f)}');
        }(),
      Text('Menüdeki çeşitleri Menü kartından, fiyatları Fiyatlar kartından değiştirirsin.', style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- Oto galeri ---

  List<Widget> _galeri(GaleriDurumu d) {
    final stokDegeri = d.araclar.fold(0.0, (t, a) => t + o.aracPiyasaDegeri(a));
    return [
      _gostergeler([
        Gosterge('Araç', '${d.araclar.length}/${o.galeriKapasitesi(s)}', Icons.directions_car_rounded, mavi, alt: 'otopark'),
        Gosterge('Stok değeri', tl(stokDegeri), Icons.account_balance_wallet_rounded, altin, alt: 'piyasa'),
        Gosterge('Satılan', '${d.satilan}', Icons.sell_rounded, yesil, alt: 'kâr ${tl(d.toplamKar)}'),
      ]),
      _etiket('Alıcı teklifleri'),
      if (d.alicilar.isEmpty) _bos('Şimdilik teklif yok. İlan fiyatı düşükse alıcı daha sık gelir.'),
      for (final t in d.alicilar)
        () {
          Arac? a;
          for (final x in d.araclar) {
            if (x.id == t.arac) a = x;
          }
          final ilan = a == null ? 0.0 : o.aracIlanFiyati(a);
          return _Kalem('${a?.ad ?? 'Araç'}: ${tl(t.tutar)}', alt: 'İlan ${tl(ilan)} • ${t.sonGun - o.bugun + 1} dk geçerli', dugmeler: [
            _Dugme('REDDET', () => o.aliciReddet(s, t), renk: kirmizi),
            _Dugme('PAZARLIK', () => _sonuc(o.karsiTeklif(s, t), 'Alıcı karşı teklifi kabul etti, araç satıldı.', 'Alıcı vazgeçti.'), renk: turuncu),
            _Dugme('SAT', () => _sonuc(o.aliciKabul(s, t), 'Araç satıldı.'), renk: yesil),
          ]);
        }(),
      _etiket('Galerideki araçlar'),
      if (d.araclar.isEmpty) _bos('Galeri boş. Aşağıdan sıfır ya da ikinci el araç al.'),
      for (final a in d.araclar)
        _Kalem('${a.ad} • ${a.sifir ? 'sıfır' : '${(a.yas(o.bugun) / 12).toStringAsFixed(1).replaceAll('.', ',')} yaş'}',
            alt: 'Alış ${tl(a.alis)} • değer ${tl(o.aracPiyasaDegeri(a))} • ilan ${tl(o.aracIlanFiyati(a))} (${_yuzde(a.ilan)})',
            dugmeler: [
              _Dugme('İLAN −', a.ilan <= 0.85 ? null : () => o.ilanAyarla(s, a, a.ilan - 0.05)),
              _Dugme('İLAN +', a.ilan >= 1.3 ? null : () => o.ilanAyarla(s, a, a.ilan + 0.05)),
              _Dugme('TOPTANCIYA', () => _sonuc(o.aracToptanSat(s, a), 'Araç toptancıya satıldı.'), renk: kirmizi),
            ]),
      _etiket('İkinci el satıcılar'),
      if (d.saticilar.isEmpty) _bos('Bugün satıcı yok.'),
      for (final t in d.saticilar)
        _Kalem('${aracModelleri[t.model.clamp(0, aracModelleri.length - 1)].$1} • ${(t.yasAy / 12).toStringAsFixed(1).replaceAll('.', ',')} yaş',
            alt: 'İstenen ${tl(t.tutar)} • piyasa ${tl(aracDegeri(t.model, sifir: false, yasAy: t.yasAy, endeks: o.endeks))}',
            dugmeler: [_Dugme('SATIN AL', () => _sonuc(o.ikinciElAl(s, t), 'Araç galeriye geldi.'), renk: yesil)]),
      _etiket('Bayiden sıfır araç'),
      for (var i = 0; i < aracModelleri.length; i++)
        _Kalem(aracModelleri[i].$1, alt: 'Bayi fiyatı ${tl(o.sifirAlisFiyati(i))} • liste ${tl(aracModelleri[i].$2 * o.endeks)}', dugmeler: [
          _Dugme('AL', () => _sonuc(o.sifirAracAl(s, i), 'Sıfır araç galeride.'), renk: yesil),
        ]),
      Text('Sıfır araç galeride beklerken model yılı eskir; tescilli araç her ay ~%1,2 değer kaybeder. KDV kâr üzerinden ödenir.',
          style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- Konaklama ---

  List<Widget> _konaklama(KonaklamaDurumu d) {
    final ad = konaklamaBirimi(s.meslekAdi).$1;
    return [
      _gostergeler([
        Gosterge(ad, '${d.birim}', Icons.meeting_room_rounded, mavi, alt: 'en çok ${o.enFazlaBirim(s)}'),
        Gosterge('Doluluk', _yuzde(d.dunDoluluk), Icons.hotel_rounded, yesil, alt: 'dün'),
        Gosterge('Tahmin', _yuzde(o.dolulukTahmini(s)), Icons.query_stats_rounded, altin, alt: 'bugünkü fiyatla'),
      ]),
      _etiket('Önümüzdeki 14 dk (grup)'),
      SizedBox(
        height: 54,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var g = 0; g < 14; g++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: 4 + 36 * (d.birim <= 0 ? 0 : d.rezervasyon(o.bugun + g) / d.birim),
                    decoration: BoxDecoration(color: d.rezervasyon(o.bugun + g) > 0 ? mor : cizgi, borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(height: 2),
                  Text('${g + 1}', style: const TextStyle(color: soluk, fontSize: 9)),
                ]),
              ),
            ),
        ]),
      ),
      Text('Grup rezervasyonu o gün bireysel müşteriye kalan $ad sayısını azaltır. Sezonda indirimli grup zarar ettirebilir.', style: bilgiStili.copyWith(fontSize: 12)),
      _etiket('Grup talepleri'),
      if (d.talepler.isEmpty) _bos('Bekleyen talep yok. Sezonda daha sık gelir.'),
      for (final t in d.talepler)
        _Kalem('${t.adet} $ad, ${t.gece} gece • ${t.gun - o.bugun} dk sonra', alt: '${_yuzde(1 - t.oran)} indirim • toplam ${tl(o.grupTutari(s, t))}', dugmeler: [
          _Dugme('REDDET', () => o.grupReddet(s, t), renk: kirmizi),
          _Dugme(d.sigar(t) ? 'KABUL' : 'YER YOK', d.sigar(t) ? () => _sonuc(o.grupKabul(s, t), 'Rezervasyon alındı.') : null, renk: yesil),
        ]),
      _etiket('Kapasite'),
      _Kalem('Yeni $ad ekle', alt: 'Oda fiyatını Fiyatlar kartından değiştirirsin; turizm sezonu doluluğu belirler.', dugmeler: [
        _Dugme(tl(o.birimUcreti(s)), d.birim >= o.enFazlaBirim(s) ? null : () => _sonuc(o.birimEkle(s), 'Kapasite arttı.')),
      ]),
    ];
  }

  // --- Kuyumcu ---

  List<Widget> _kuyumcu(KuyumcuDurumu d) {
    final doviz = s.meslekAdi == 'Döviz bürosu';
    final birim = doviz ? 'dolar' : 'gr';
    final adimlar = doviz ? const [1000.0, 5000.0, 20000.0] : const [10.0, 50.0, 200.0];
    final gunluk = (o.tabanGunluk(s) / 2).roundToDouble();
    return [
      _gostergeler([
        Gosterge(doviz ? 'Dolar' : 'Gram altın', tlKurusu(o.kiymetliFiyati(s.meslek)), Icons.show_chart_rounded, altin, alt: 'makas ${_yuzde(kiymetliMakas)}'),
        Gosterge('Has stok', '${_say(d.has)} $birim', Icons.savings_rounded, mavi, alt: 'maliyet ${tlKurusu(d.hasMaliyet)}'),
        Gosterge('Değer', tl(o.mkVarlikDegeri(s)), Icons.account_balance_wallet_rounded, yesil, alt: 'bugünkü fiyatla'),
      ]),
      _etiket('Has ${doviz ? 'döviz' : 'altın'} al / sat'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final x in adimlar) _Dugme('AL ${_say(x)} $birim', () => _sonuc(o.hasAl(s, x), 'Alındı.'), renk: yesil),
        for (final x in adimlar) _Dugme('SAT ${_say(x)}', d.has + 1e-9 < x ? null : () => _sonuc(o.hasSat(s, x), 'Satıldı.'), renk: kirmizi),
      ]),
      _etiket(doviz ? 'Gişeye aktar' : 'Atölye ve vitrin'),
      _Kalem(doviz ? 'Dövizi gişeye koy' : 'Hası işleyip vitrine koy',
          alt: 'Birim: ${o.birimGram(s.meslek).toStringAsFixed(4).replaceAll('.', ',')} $birim has + ${tlKurusu(o.iscilikBirim(s))} işçilik. Vitrin fiyatı altınla birlikte oynar.',
          dugmeler: [
            _Dugme('${_say(gunluk)} BİRİM İŞLE', d.has <= 0 ? null : () => _sonuc(o.isle(s, gunluk) > 0, 'Vitrine kondu.'), renk: yesil),
          ]),
      _Kalem('Müşteriden bozdurma al', alt: 'Her dakika müşterinin getirdiği ${doviz ? 'dövizi' : 'altını'} piyasanın %2 altına alırsın. Dün: ${_say(d.dunBozdurma)} $birim',
          sag: Switch(value: d.bozdurma, onChanged: (v) => o.bozdurmaAyarla(s, v))),
      _etiket('Ürün çeşitliliği'),
      _Kalem('Yeni koleksiyon', alt: 'Seviye ${d.cesit}/3 • her biri müşteriyi %6 artırır', dugmeler: [
        _Dugme(d.cesit >= 3 ? 'EN ÜST' : tl(o.cesitUcreti(s)), d.cesit >= 3 ? null : () => _sonuc(o.cesitEkle(s), 'Vitrin genişledi.')),
      ]),
    ];
  }

  // --- Müteahhit ---

  List<Widget> _insaat(InsaatDurumu d) => [
        _gostergeler([
          Gosterge('Arsa', '${d.arsalar.length}', Icons.landscape_rounded, turuncu, alt: 'boş'),
          Gosterge('Proje', '${o.aktifProje(d)}/${o.enFazlaProje(s)}', Icons.construction_rounded, mavi, alt: 'süren'),
          Gosterge('Varlık', tl(o.mkVarlikDegeri(s)), Icons.account_balance_rounded, altin, alt: 'defter'),
        ]),
        _etiket('Daire satış fiyatı'),
        Wrap(spacing: 6, children: [
          for (final c in const [0.9, 1.0, 1.1, 1.2]) SecimCipi(_yuzde(c), secili: (d.fiyat - c).abs() < 0.01, onTap: () => o.daireFiyatAyarla(s, c)),
        ]),
        _etiket('Projeler'),
        if (d.projeler.isEmpty) _bos('Arsa alıp proje başlat. Hakediş her dakika ödenir; para yetmezse şantiye durur.'),
        for (final p in d.projeler)
          _Kalem('${ilBul(p.plaka).ad} • ${p.daire} daire',
              alt: p.bitti
                  ? 'Satılık ${p.satilik} • kirada ${p.kiralik} • satılan ${p.satilan} • daire ${tl(o.daireFiyati(p.plaka) * d.fiyat)}, kira ${tl(o.daireKirasi(p.plaka))} / 30 dk'
                  : 'İnşaat ${p.ilerleme}/${p.sure} dk • harcanan ${tl(p.harcanan)} / ${tl(p.butce)}',
              ara: p.bitti ? null : Ilerleme(p.ilerleme / p.sure, renk: turuncu),
              dugmeler: p.bitti
                  ? [
                      _Dugme('KİRADAN ÇIKAR', p.kiralik <= 0 ? null : () => o.kiradanCikar(s, p)),
                      _Dugme('KİRAYA VER', p.satilik <= 0 ? null : () => o.daireKirala(s, p), renk: yesil),
                    ]
                  : const []),
        _etiket('Arsalarım'),
        if (d.arsalar.isEmpty) _bos('Arsan yok.'),
        for (final a in d.arsalar)
          () {
            final (daire, butce, sure) = o.projePlani(a);
            return _Kalem('${ilBul(a.plaka).ad} • ${a.m2.round()} m²', alt: '$daire daire • bütçe ${tl(butce)} • $sure dk', dugmeler: [
              _Dugme('PROJE BAŞLAT', () => _sonuc(o.projeBaslat(s, a), 'Şantiye kuruldu.'), renk: yesil),
            ]);
          }(),
        _etiket('Satılık arsalar'),
        for (final a in d.arsaTeklifleri)
          () {
            final (daire, butce, sure) = o.projePlani(a);
            return _Kalem('${ilBul(a.plaka).ad} • ${a.m2.round()} m² • ${tl(a.maliyet)}', alt: 'Çıkan proje: $daire daire, inşaat ${tl(butce)}, $sure dk', dugmeler: [
              _Dugme('SATIN AL', () => _sonuc(o.insaatArsaAl(s, a), 'Arsa alındı.'), renk: yesil),
            ]);
          }(),
        Text('Tam gayrimenkul piyasası (kiracı, tapu, kredi) ilerideki pakette gelecek.', style: bilgiStili.copyWith(fontSize: 12)),
      ];

  // --- Lojistik ---

  List<Widget> _lojistik(LojistikDurumu d) {
    final tipler = aracTipleri(s.meslekAdi);
    final kap = o.filoKapasitesi(s), yuk = o.sozlesmeYuku(s);
    return [
      _gostergeler([
        Gosterge('Kapasite', '${_say(yuk)}/${_say(kap)}', Icons.route_rounded, yuk > kap ? kirmizi : mavi, alt: 'sefer/dk'),
        Gosterge('Zamanında', _yuzde(d.zamanindaOrani), Icons.timer_rounded, d.zamanindaOrani < 0.9 ? turuncu : yesil, alt: 'teslim'),
        Gosterge('Yakıt', tlKurusu(o.yakitLitreFiyati()), Icons.local_gas_station_rounded, altin, alt: 'litre'),
      ]),
      _etiket('Sözleşmeler'),
      if (d.sozlesmeler.isEmpty) _bos('Sözleşme yok. Kapasiten kadar teklif kabul et.'),
      for (final c in d.sozlesmeler)
        _Kalem('${c.musteriAdi} • ${_say(c.sefer)} sefer/dk', alt: 'Sefer ${tl(c.ucret)} • ${c.bitis - o.bugun} dk kaldı${c.gecikme > 0 ? ' • ${c.gecikme} dk gecikme' : ''}', dugmeler: [
          _Dugme('BIRAK (${tl(o.sozlesmeCezasi(c))})', () => _sonuc(o.sozlesmeBirak(s, c), 'Sözleşme bırakıldı.'), renk: kirmizi),
        ]),
      _etiket('Teklifler'),
      for (final t in d.teklifler)
        _Kalem('${t.musteriAdi} • ${_say(t.sefer)} sefer/dk', alt: 'Sefer ${tl(t.ucret)} • ${t.bitis - o.bugun} dk', dugmeler: [
          _Dugme('REDDET', () => o.sozlesmeReddet(s, t), renk: kirmizi),
          _Dugme('KABUL', d.sozlesmeler.length >= 5 ? null : () => _sonuc(o.sozlesmeKabul(s, t), 'Sözleşme imzalandı.'), renk: yesil),
        ]),
      _etiket('Filo'),
      if (soforGerekir(s.meslekAdi))
        _Kalem('Şoför: ${d.sofor} (+ sen)', alt: 'Şoför maaşı ${tl(o.soforMaasi())} / 30 dk. Şoförsüz araç çalışmaz.', dugmeler: [
          _Dugme('ÇIKAR', d.sofor <= 0 ? null : () => o.soforCikar(s), renk: kirmizi),
          _Dugme('İŞE AL', () => _sonuc(o.soforAl(s), 'Şoför işe başladı.'), renk: yesil),
        ]),
      for (final a in d.araclar)
        _Kalem('${o.aracTipi(s, a).ad}${a.arizali ? ' • ARIZALI' : ''}', alt: 'Değer ${tl(a.deger(o.bugun))} • bakım ${_yuzde(a.bakim)}',
            ara: Ilerleme(a.bakim, renk: a.bakim < 0.4 ? kirmizi : yesil),
            dugmeler: [
              _Dugme('SAT', () => _sonuc(o.filoAracSat(s, a), 'Araç satıldı.'), renk: kirmizi),
              _Dugme('BAKIM ${tl(o.bakimUcreti(s, a))}', a.bakim >= 0.99 && !a.arizali ? null : () => _sonuc(o.bakimYap(s, a), 'Bakım yapıldı.')),
            ]),
      for (var i = 0; i < tipler.length; i++)
        _Kalem('Yeni ${tipler[i].ad}', alt: '${_say(tipler[i].seferGun)} sefer/dk • ${tipler[i].litre > 0 ? '${_say(tipler[i].litre)} L/100 km' : 'yakıtı müşteri öder'}', dugmeler: [
          _Dugme(tl(o.filoAracFiyati(s, i)), d.araclar.length >= o.filoSiniri(s) ? null : () => _sonuc(o.filoAracAl(s, i), 'Araç filoya katıldı.'), renk: yesil),
        ]),
    ];
  }

  // --- Atölye ---

  List<Widget> _atolye(AtolyeDurumu d) {
    final (hmAd, _) = atolyeHammaddesi(s.meslekAdi);
    final hb = o.hmBirim(s);
    final cap = o.atolyeKapasitesi(s);
    final fab = o.fabrikadakiHammadde(s);
    return [
      _gostergeler([
        Gosterge('Kapasite', _say(cap), Icons.speed_rounded, mavi, alt: 'birim/dk'),
        Gosterge('Ham madde', _say(d.hammadde / hb), Icons.inventory_rounded, altin, alt: 'birimlik'),
        Gosterge('Üretim', _say(d.dunUretim), Icons.precision_manufacturing_rounded, yesil, alt: 'dün'),
      ]),
      _etiket('Makine ve işçi'),
      _Kalem('Makine: ${d.makine}/${o.enFazlaMakine(s)}', alt: 'Kapasiteyi makine ve işçinin (sen dahil) azı belirler.', dugmeler: [
        _Dugme('+ MAKİNE ${tl(o.atolyeMakineUcreti(s))}', d.makine >= o.enFazlaMakine(s) ? null : () => _sonuc(o.atolyeMakineAl(s), 'Makine kuruldu.')),
      ]),
      _Kalem('İşçi: ${d.isci} (+ sen)', alt: '${tl(o.atolyeIsciMaasi())} / 30 dk', dugmeler: [
        _Dugme('ÇIKAR', d.isci <= 0 ? null : () => o.atolyeIsciCikar(s), renk: kirmizi),
        _Dugme('İŞE AL', d.isci >= o.enFazlaIsci(s) ? null : () => _sonuc(o.atolyeIsciAl(s), 'İşçi başladı.'), renk: yesil),
      ]),
      _etiket('Ham madde: $hmAd'),
      Satir('Stok', '${_say(d.hammadde)} (${tlKurusu(d.hmMaliyet)})', alt: fab > 0 ? 'Fabrikalarında ${_say(fab)} var; önce oradan alınır' : 'Piyasa ${tlKurusu(o.hmFiyati(s))}'),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final g in const [3, 10])
          _Dugme('$g GÜNLÜK AL', () => _sonuc(o.atolyeHammaddeAl(s, max(1.0, cap) * g * hb) > 0, 'Ham madde geldi.'), renk: yesil),
      ]),
      _etiket('Üretim siparişleri'),
      if (d.siparisler.isEmpty) _bos('Sipariş yok. Kapasitene göre teklif kabul et.'),
      for (final x in d.siparisler)
        _Kalem('${x.musteriAdi}${x.ihracat ? ' • İHRACAT' : ''}', alt: '${_say(x.uretilen)}/${_say(x.miktar)} • ${tl(o.siparisTutari(x))} • termin ${x.termin - o.bugun} dk',
            ara: Ilerleme(x.miktar <= 0 ? 1 : x.uretilen / x.miktar, renk: x.termin < o.bugun ? kirmizi : yesil)),
      _etiket('Teklifler'),
      for (final t in d.teklifler)
        _Kalem('${t.musteriAdi}${t.ihracat ? ' • İHRACAT (KDV\'siz)' : ''}',
            alt: '${_say(t.miktar)} birim • ${tl(o.siparisTutari(t))} • ${t.termin - o.bugun} dk içinde${t.ihracat ? ' • birim ${t.fiyat.toStringAsFixed(1)} \$' : ''}',
            dugmeler: [
              _Dugme('REDDET', () => o.siparisReddet(s, t), renk: kirmizi),
              _Dugme('KABUL', d.siparisler.length >= 4 ? null : () => _sonuc(o.siparisKabul(s, t), 'Sipariş alındı.'), renk: yesil),
            ]),
    ];
  }

  // --- Tarım ---

  List<Widget> _tarim(TarimDurumu d) {
    final b = tarimBilgisi(s.meslekAdi);
    final l = urunleri(s.meslek);
    if (b.hayvan) {
      return [
        _gostergeler([
          Gosterge(b.birim, '${d.ekili.round()}/${o.enFazlaHayvan(s)}', Icons.pets_rounded, mavi, alt: 'kapasite'),
          Gosterge('Sağlık', _yuzde(d.saglik), Icons.favorite_rounded, d.saglik < 0.6 ? kirmizi : yesil),
          Gosterge('Verim', _say(d.dunUretim), Icons.inventory_2_rounded, altin, alt: 'dün'),
        ]),
        _etiket('Ürün'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in s.raftakiler) SecimCipi('${l[i].ikon} ${l[i].ad}', secili: d.urun == i, onTap: () => o.tarimUrunSec(s, i)),
        ]),
        Text('Dakikalık verim rafa girer; sığmayan toptancıya satılır. Yem her dakika ödenir; parasızlıkta sağlık düşer.', style: bilgiStili.copyWith(fontSize: 12)),
        _etiket('Sürü'),
        _Kalem('${b.birim} başı ${tl(o.hayvanFiyati(s))}', alt: 'Dakikalık gider ${tl(b.gunluk * o.endeks)} • hava: ${havaAdlari[d.hava]}', dugmeler: [
          _Dugme('SAT 1', d.ekili < 1 ? null : () => _sonuc(o.hayvanSat(s, 1), 'Satıldı.'), renk: kirmizi),
          _Dugme('AL 1', () => _sonuc(o.hayvanAl(s, 1), 'Alındı.'), renk: yesil),
          _Dugme('AL 5', () => _sonuc(o.hayvanAl(s, 5), 'Alındı.'), renk: yesil),
        ]),
      ];
    }
    final urun = _al('tu', d.urun), gubre = _al('tg', 1);
    final alan = o.toplamArazi(s);
    const mevsimler = ['kış', 'ilkbahar', 'yaz', 'sonbahar'];
    return [
      _gostergeler([
        Gosterge('Arazi', '${_say(alan)} dn', Icons.landscape_rounded, turuncu, alt: '${_say(b.alan)} kiralık'),
        Gosterge('Hava', havaAdlari[d.hava], Icons.wb_sunny_rounded, d.hava == 1 || d.hava == 3 ? kirmizi : mavi, alt: 'bugün'),
        Gosterge('Sulama', d.sulama ? 'var' : 'yok', Icons.water_drop_rounded, d.sulama ? mavi : soluk),
      ]),
      _etiket('Tarla'),
      if (d.ekiliMi)
        _Kalem('${l[d.urun].ikon} ${l[d.urun].ad} • ${_say(d.ekili)} dönüm',
            alt: 'Büyüme ${_yuzde(d.buyume)} • sağlık ${_yuzde(d.saglik)} • beklenen hasat ${_say(o.hasatTahmini(s))} ${s.meslek.sektor.urun}',
            ara: Ilerleme(d.buyume, renk: yesil),
            dugmeler: [_Dugme('HASAT ET', d.buyume < 1 ? null : () => _sonuc(o.hasatEt(s), 'Hasat yapıldı.'), renk: yesil)])
      else
        _Kalem(o.ekimMevsimi(s) ? 'Ekim zamanı' : 'Ekim mevsimi değil',
            alt: 'Ekim: ${b.ekim.map((m) => mevsimler[m]).join(', ')} • ${b.sure} dakikada olgunlaşır • maliyet ${tl(o.ekimMaliyeti(s, alan, gubre))}',
            ara: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final i in s.raftakiler) SecimCipi('${l[i].ikon} ${l[i].ad}', secili: urun == i, onTap: () => _sec('tu', i)),
              for (var g = 0; g < gubreler.length; g++)
                SecimCipi(g == 0 ? 'Gübresiz' : 'Gübre ${'+' * g}', secili: gubre == g, alt: 'verim ${_yuzde(gubreler[g].$2)}', onTap: () => _sec('tg', g)),
            ]),
            dugmeler: [
              _Dugme('EK', !o.ekimMevsimi(s) ? null : () => _sonuc(o.ekimYap(s, donum: alan, urun: urun, gubre: gubre), 'Ekim yapıldı.'), renk: yesil),
            ]),
      _etiket('Yatırım'),
      _Kalem('Sulama sistemi', alt: 'Kurak havada bitki zarar görmez; kurak günlerde su parası ödenir.', dugmeler: [
        _Dugme(d.sulama ? 'KURULU' : tl(o.sulamaUcreti(s)), d.sulama ? null : () => _sonuc(o.sulamaKur(s), 'Sulama kuruldu.')),
      ]),
      _Kalem('Arazi satın al', alt: 'Dönümü ${tl(o.donumFiyati(s))} • satın alınan arazi şirket değerine girer', dugmeler: [
        _Dugme('+5 DÖNÜM', () => _sonuc(o.araziAl(s, 5), 'Arazi alındı.'), renk: yesil),
      ]),
    ];
  }

  // --- Akaryakıt ---

  List<Widget> _akaryakit(AkaryakitDurumu d) {
    final tup = s.meslekAdi == 'Tüpçü';
    return [
      _gostergeler([
        Gosterge(tup ? 'Tüp (kg)' : 'Litre', tlKurusu(o.litreFiyati(s)), Icons.local_gas_station_rounded, altin, alt: 'satış'),
        Gosterge('Araç', '${d.dunArac.round()}', Icons.directions_car_rounded, mavi, alt: 'dün'),
        Gosterge('Yoğunluk', _yuzde(d.yogunluk), Icons.traffic_rounded, d.yogunluk > 1.05 ? yesil : soluk, alt: 'bugün'),
      ]),
      _etiket('Tank'),
      _Kalem('Stok ${s.stok.floor()} / ${s.kapasite} birim', alt: 'Bir birim ${_say(litreBirim(s.meslekAdi))} ${tup ? 'kg' : 'litre'}',
          ara: Ilerleme(s.kapasite <= 0 ? 0 : s.stok / s.kapasite, renk: s.stok < s.kapasite * 0.3 ? kirmizi : mavi)),
      _Kalem(tup ? 'Dolum tesisinden araç' : 'Rafineriden tanker',
          alt: '${_say(tankerBirim(s.meslekAdi))} birim • toptancıdan %5 ucuz • ${tl(o.tankerMaliyeti(s))} + KDV', dugmeler: [
        _Dugme('SİPARİŞ', () => _sonuc(o.tankerAl(s), 'Tank doldu.', 'Tankta yer ya da para yok.'), renk: yesil),
      ]),
      _etiket('Kapasite'),
      _Kalem('${tup ? 'Dolum noktası' : 'Pompa'}: ${d.pompa}/${o.enFazlaPompa(s)}', alt: 'Hizmet kapasitesi pompa sayısıyla artar.', dugmeler: [
        _Dugme(tl(o.pompaUcreti(s)), d.pompa >= o.enFazlaPompa(s) ? null : () => _sonuc(o.pompaEkle(s), 'Pompa eklendi.')),
      ]),
      _Kalem('Tankı büyüt', alt: 'Seviye ${d.tank}/3 • stok yeri %50 artar', dugmeler: [
        _Dugme(d.tank >= 3 ? 'EN ÜST' : tl(o.tankUcreti(s)), d.tank >= 3 ? null : () => _sonuc(o.tankBuyut(s), 'Tank büyüdü.')),
      ]),
      Text('Hafta sonu ve bayramlarda araç yoğunluğu artar; zam haberinde düşer.', style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- Randevu ---

  List<Widget> _randevu(RandevuDurumu d) {
    final ad = uzmanAdi(s.meslekAdi);
    return [
      _gostergeler([
        Gosterge('Randevu', _say(d.dunRandevu), Icons.event_available_rounded, yesil, alt: 'dün'),
        Gosterge('Kaçan', _say(d.dunKacan), Icons.event_busy_rounded, d.dunKacan > 0 ? turuncu : soluk, alt: 'yer yoktu'),
        Gosterge('Kapasite', _say(o.randevuKapasitesi(s)), Icons.schedule_rounded, mavi, alt: 'dakikalık'),
      ]),
      _Kalem('Online randevu sistemi', alt: 'Kaçan müşterinin bir kısmını başka saate alır (+%8). 30 dakikada ${tl(o.randevuSistemiUcreti())}.',
          sag: Switch(value: d.sistem, onChanged: (v) => o.randevuSistemi(s, v))),
      _etiket('Kadro'),
      for (var i = 0; i < d.uzmanlar.length; i++)
        _Kalem(i == 0 ? 'Sen' : '${ad[0].toUpperCase()}${ad.substring(1)} $i',
            alt: i == 0 ? 'Maaş yok' : '${tl(o.uzmanMaasi(d.uzmanlar[i]))} / 30 dk',
            sag: Yildizlar(d.uzmanlar[i]),
            dugmeler: [
              if (i > 0) _Dugme('ÇIKAR', () => o.uzmanCikar(s, i), renk: kirmizi),
              _Dugme('EĞİT ${tl(o.egitimUcreti(d.uzmanlar[i]))}', d.uzmanlar[i] >= 5 ? null : () => _sonuc(o.uzmanEgit(s, i), 'Eğitim tamamlandı.')),
            ]),
      _etiket('Adaylar'),
      if (d.adaylar.isEmpty) _bos('Yeni aday birkaç dakika içinde gelir.'),
      for (var i = 0; i < d.adaylar.length; i++)
        _Kalem('Aday ${i + 1}', alt: '${tl(o.uzmanMaasi(d.adaylar[i]))} / 30 dk', sag: Yildizlar(d.adaylar[i]), dugmeler: [
          _Dugme('İŞE AL', d.uzmanlar.length >= o.enFazlaUzman(s) ? null : () => _sonuc(o.uzmanAl(s, i), 'İşe başladı.'), renk: yesil),
        ]),
      Text('Yetenekli kadro hem daha çok randevu verir hem memnuniyeti artırır; yüksek fiyata daha kolay müşteri gelir.', style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- E-ticaret ---

  List<Widget> _eticaret(EticaretDurumu d) {
    final l = urunleri(s.meslek);
    return [
      _gostergeler([
        Gosterge('Sipariş', _say(d.dunSiparis), Icons.shopping_cart_rounded, yesil, alt: 'dün'),
        Gosterge('İade', _say(d.dunIade), Icons.assignment_return_rounded, d.dunIade > 0 ? turuncu : soluk, alt: 'dün'),
        Gosterge('Online ciro', tl(d.dunCiro), Icons.trending_up_rounded, altin, alt: 'dün'),
      ]),
      _Kalem('Online mağaza', alt: 'Pazaryeri komisyonu ${_yuzde(MeslekMekanigi2.pazaryeriKomisyonu)}, kargo sipariş başına. Siparişler raftaki stoktan düşer.',
          sag: Switch(value: d.acik, onChanged: (v) => o.onlineAc(s, v))),
      _etiket('Listelenen ürünler'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final i in s.raftakiler) SecimCipi('${l[i].ikon} ${l[i].ad}', secili: d.liste.contains(i), onTap: () => o.listele(s, i)),
      ]),
      _etiket('Reklam'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var r = 0; r <= 3; r++) SecimCipi(r == 0 ? 'Yok' : '$r. seviye', secili: d.reklam == r, alt: r == 0 ? null : '${tl(o.eReklamGideri(s, r))}/dk', onTap: () => o.eReklamAyarla(s, r)),
      ]),
      _etiket('Kargo'),
      Wrap(spacing: 6, children: [
        SecimCipi('Standart', secili: !d.hizliKargo, alt: '${tl(o.kargoUcreti(false))}, iade %8', onTap: () => o.kargoAyarla(s, false)),
        SecimCipi('Hızlı', secili: d.hizliKargo, alt: '${tl(o.kargoUcreti(true))}, iade %6', onTap: () => o.kargoAyarla(s, true)),
      ]),
      const SizedBox(height: 8),
      Text('Tahmini dakikalık online istek: ${_say(o.onlineTalep(s))} ${s.meslek.sektor.urun}. Tam e-ticaret sistemi ilerideki pakette gelecek.',
          style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- Turizm ---

  static const _turIlleri = [7, 48, 35, 9, 50, 34, 61, 17];

  List<Widget> _turizm(TurizmDurumu d) {
    final il = _al('ti', 7), kont = _al('tk', 20), gar = _al('tg', 0) == 1;
    final gece = _al('pg', 3), carpan = _ald('pc', 1.3);
    return [
      _gostergeler([
        Gosterge('Anlaşma', '${d.anlasmalar.length}/${o.anlasmaSiniri(s)}', Icons.handshake_rounded, mavi),
        Gosterge('Paket', '${d.paketler.length}', Icons.luggage_rounded, altin),
        Gosterge('Yolcu', '${d.toplamYolcu}', Icons.groups_rounded, yesil, alt: 'toplam'),
      ]),
      _etiket('Paketler'),
      if (d.paketler.isEmpty) _bos('Otel anlaşmasından paket oluştur.'),
      for (final p in d.paketler)
        _Kalem('${ilBul(p.plaka).ad} • ${p.gece} gece • ${p.kalkis - o.bugun} dk sonra', alt: '${p.satilanKisi}/${p.kontenjan} kişi • kişi başı ${tl(p.fiyat)} (maliyet ${tl(p.maliyet)})',
            ara: Ilerleme(p.satilan / p.kontenjan, renk: yesil)),
      _etiket('Otel anlaşmaları'),
      for (final a in d.anlasmalar)
        _Kalem('${ilBul(a.plaka).ad} • ${a.kontenjan} kişi/dk${a.garantili ? ' • garantili' : ''}',
            alt: 'Gece ${tl(a.gece)} • boş ${o.bosKontenjan(d, a)} • ${a.bitis - o.bugun} dk • paket maliyeti ${tl(o.paketMaliyeti(s, a, gece))}',
            dugmeler: [
              _Dugme('PAKET YAP', o.bosKontenjan(d, a) <= 0 ? null : () => _sonuc(o.paketOlustur(s, a, gece: gece, kontenjan: o.bosKontenjan(d, a), fiyatCarpani: carpan), 'Paket satışa çıktı.'),
                  renk: yesil),
            ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final g in const [3, 5, 7]) SecimCipi('$g gece', secili: gece == g, onTap: () => _sec('pg', g)),
        for (final c in const [1.2, 1.3, 1.5]) SecimCipi('Kâr ${_yuzde(c - 1)}', secili: (carpan - c).abs() < 0.01, onTap: () => _sec('pc', c)),
      ]),
      _etiket('Yeni otel anlaşması'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final p in _turIlleri) SecimCipi(ilBul(p).ad, secili: il == p, onTap: () => _sec('ti', p)),
      ]),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final k in const [10, 20, 40]) SecimCipi('$k kişi', secili: kont == k, onTap: () => _sec('tk', k)),
        SecimCipi('Serbest', secili: !gar, alt: 'satılmayan oda iade', onTap: () => _sec('tg', 0)),
        SecimCipi('Garantili', secili: gar, alt: '%15 ucuz, peşin', onTap: () => _sec('tg', 1)),
      ]),
      const SizedBox(height: 8),
      _Kalem('${ilBul(il).ad}: gece ${tl(o.otelGeceFiyati(s, il, garantili: gar))}', alt: '60 dk geçerli. Kendi konaklama şuben olan ilde oda %25 ucuz.', dugmeler: [
        _Dugme('ANLAŞ', () => _sonuc(o.otelAnlasmasiYap(s, il, kont, garantili: gar), 'Anlaşma imzalandı.'), renk: yesil),
      ]),
    ];
  }

  // --- Proje ---

  List<Widget> _proje(ProjeDurumu d) {
    final (adlar, abonelik, malzeme) = projeBilgisi(s.meslekAdi);
    return [
      _gostergeler([
        Gosterge('Ekip gücü', _say(o.ekipGucu(s)), Icons.bolt_rounded, mavi, alt: 'puan/dk'),
        Gosterge('Abone', '${d.aboneler}', Icons.autorenew_rounded, yesil, alt: abonelik),
        Gosterge('Düzenli', tl(d.aylikAbonelik), Icons.payments_rounded, altin, alt: '30 dakikalık'),
      ]),
      _etiket('Ekip'),
      _Kalem('Çalışan: ${d.calisan} (+ sen)', alt: '${tl(o.projeCalisanMaasi(s))} / 30 dk • yetenek', sag: Yildizlar(d.yetenek), dugmeler: [
        _Dugme('ÇIKAR', d.calisan <= 0 ? null : () => o.projeCalisanCikar(s), renk: kirmizi),
        _Dugme('EĞİT ${tl(o.ekipEgitimUcreti(s))}', d.yetenek >= 5 ? null : () => _sonuc(o.ekipEgit(s), 'Ekip eğitildi.')),
        _Dugme('İŞE AL', d.calisan >= o.ekipSiniri(s) ? null : () => _sonuc(o.projeCalisanAl(s), 'Yeni çalışan başladı.'), renk: yesil),
      ]),
      _etiket('Süren projeler'),
      if (d.projeler.isEmpty) _bos('Proje yok.'),
      for (final p in d.projeler)
        _Kalem(adlar[p.ad % adlar.length], alt: '${_say(p.yapilan)}/${_say(p.is_)} puan • ${tl(p.bedel)} • teslim ${p.termin - o.bugun} dk',
            ara: Ilerleme(p.yapilan / p.is_, renk: p.termin < o.bugun ? kirmizi : yesil)),
      _etiket('Teklifler'),
      for (final t in d.teklifler)
        _Kalem(adlar[t.ad % adlar.length],
            alt: '${_say(t.is_)} puan • ${tl(t.bedel)} • ${t.termin - o.bugun} dk${malzeme > 0 ? ' • malzeme peşin ${tl(t.bedel * malzeme)}' : ''}',
            dugmeler: [
              _Dugme('REDDET', () => o.projeReddet(s, t), renk: kirmizi),
              _Dugme('KABUL', d.projeler.length >= o.projeSiniri(s) ? null : () => _sonuc(o.projeKabul(s, t), 'Proje başladı.'), renk: yesil),
            ]),
      Text('Teslim edilen projelerin yarısı $abonelik olarak düzenli gelir bırakır; destek ekibi yetmezse abone kaybı artar.', style: bilgiStili.copyWith(fontSize: 12)),
    ];
  }

  // --- Üyelik ---

  List<Widget> _uyelik(UyelikDurumu d) {
    final (_, _, ad) = uyelikBilgisi(s.meslekAdi);
    return [
      _gostergeler([
        Gosterge(ad, '${d.uye.floor()}/${o.uyeKontenjani(s)}', Icons.groups_rounded, mavi, alt: 'kontenjan'),
        Gosterge('30 dakikalık', tl(d.uye * o.aidatTL(s)), Icons.payments_rounded, yesil, alt: 'gelir'),
        Gosterge('Dönem', _yuzde(kayitDonemi(s.meslekAdi, o.tarih.ay)), Icons.calendar_month_rounded, altin, alt: 'kayıt isteği'),
      ]),
      Satir('Dün kayıt / ayrılan', '${_say(d.dunKayit)} / ${_say(d.dunAyrilan)}'),
      _etiket('30 dakikalık ücret'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final c in const [0.8, 1.0, 1.2, 1.5]) SecimCipi(_yuzde(c), secili: (d.aidat - c).abs() < 0.01, onTap: () => o.aidatAyarla(s, c)),
      ]),
      Text('Ücret ${tl(o.aidatTL(s))}. Pahalı ücret yeni kaydı azaltır, ayrılanı artırır.', style: bilgiStili.copyWith(fontSize: 12)),
      _etiket('Eğitmen'),
      _Kalem('Eğitmen: ${d.egitmen} (sen dahil)', alt: 'Her eğitmen ${uyelikBilgisi(s.meslekAdi).$1} $ad kontenjan açar • maaşı ${tl(o.egitmenMaasi())} / 30 dk', dugmeler: [
        _Dugme('ÇIKAR', d.egitmen <= 1 ? null : () => o.egitmenCikar(s), renk: kirmizi),
        _Dugme('İŞE AL', d.egitmen >= o.enFazlaEgitmen(s) ? null : () => _sonuc(o.egitmenAl(s), 'Eğitmen başladı.'), renk: yesil),
      ]),
    ];
  }
}
