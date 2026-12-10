// Oyunun başlangıcı: açılış ekranı, şirket kurma, meslek, zincir ve il seçimi.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'data.dart';
import 'game.dart';
import 'map.dart';
import 'online.dart';
import 'theme.dart';

class AcilisEkrani extends StatefulWidget {
  const AcilisEkrani({super.key});

  @override
  State<AcilisEkrani> createState() => _AcilisEkraniState();
}

class _AcilisEkraniState extends State<AcilisEkrani> with TickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  late final AnimationController _giris = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _a.dispose();
    _giris.dispose();
    super.dispose();
  }

  /// Sırayla beliren parçalar.
  Widget _belir(double bas, Widget child) => AnimatedBuilder(
        animation: _giris,
        builder: (_, c) {
          final v = Curves.easeOutCubic.transform(((_giris.value - bas) / (1 - bas)).clamp(0.0, 1.0));
          return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 24), child: c));
        },
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Arkaplan(
      child: Stack(children: [
        Positioned.fill(
          child: AnimatedBuilder(animation: _a, builder: (_, _) => CustomPaint(painter: SehirPainter(_a.value))),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(children: [
              const Spacer(flex: 3),
              _belir(
                0,
                AnimatedBuilder(
                  animation: _a,
                  builder: (_, c) => Transform.translate(offset: Offset(0, sin(_a.value * 2 * pi) * 5), child: c),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: turuncu.withValues(alpha: 0.25), blurRadius: 80, spreadRadius: 10)],
                    ),
                    child: const TicaronLogo(boyut: 112),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              _belir(0.15, const FittedBox(child: TicaronYazisi(boyut: 44))),
              const SizedBox(height: 10),
              _belir(
                0.25,
                const Text('Bakkaldan holdinge, 81 ilde ticaret',
                    style: TextStyle(fontSize: 15.5, color: soluk, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(height: 22),
              _belir(
                0.35,
                const Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  Cip('81 il', renk: mavi, ikon: Icons.place_rounded),
                  Cip('99 meslek', renk: altin, ikon: Icons.work_rounded),
                  Cip('Canlı sıralama', renk: yesil, ikon: Icons.emoji_events_rounded),
                ]),
              ),
              const Spacer(flex: 5),
              _belir(0.5, const GirisButonlari()),
              const SizedBox(height: 12),
              _belir(
                0.7,
                const Text('Oynamak için giriş yap. İlerlemen bulutta saklanır.', style: TextStyle(color: soluk, fontSize: 12)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// "Google ile devam et" ve "Apple ile devam et" butonları.
class GirisButonlari extends StatelessWidget {
  const GirisButonlari({super.key});

  Future<void> _google(BuildContext context) async {
    final mesaj = ScaffoldMessenger.of(context);
    try {
      if (await Online.googleIleGir()) return;
    } catch (e) {
      debugPrint('Google girişi: $e');
    }
    mesaj.showSnackBar(const SnackBar(content: Text('Giriş yapılamadı. İnternetini kontrol edip tekrar dene.')));
  }

  Future<void> _apple(BuildContext context) async {
    final mesaj = ScaffoldMessenger.of(context);
    try {
      if (await Online.appleIleGir()) return;
    } catch (e) {
      debugPrint('Apple girişi: $e');
    }
    mesaj.showSnackBar(const SnackBar(content: Text('Apple ile giriş yapılamadı.')));
  }

  Widget _buton(String yazi, Widget simge, Color zeminRengi, Color yaziRengi, VoidCallback onTap, {bool cerceve = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: zeminRengi,
              foregroundColor: yaziRengi,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16), side: cerceve ? const BorderSide(color: Color(0x33FFFFFF)) : BorderSide.none),
              textStyle: const TextStyle(fontFamily: yaziTipi, fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            onPressed: onTap,
            child: FittedBox(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 26, child: Center(child: simge)),
                const SizedBox(width: 10),
                Text(yazi),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        _buton(
            'Google ile devam et',
            const Text('G',
                style: TextStyle(fontFamily: yaziTipi, fontSize: 21, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
            Colors.white,
            const Color(0xFF1A1C24),
            () => _google(context)),
        _buton('Apple ile devam et', const Icon(Icons.apple, size: 25), Colors.black, Colors.white, () => _apple(context),
            cerceve: true),
      ]);
}

class KurulumEkrani extends StatefulWidget {
  final ValueChanged<Oyun> onBitti;
  final VoidCallback onGeri;
  const KurulumEkrani({super.key, required this.onBitti, required this.onGeri});

  @override
  State<KurulumEkrani> createState() => _KurulumEkraniState();
}

class _KurulumEkraniState extends State<KurulumEkrani> {
  int adim = 0;
  final _ad = TextEditingController();
  final _zincir = TextEditingController();
  int ikon = 0, renk = 0;
  Meslek? meslek;
  Il? il;

  @override
  void dispose() {
    _ad.dispose();
    _zincir.dispose();
    super.dispose();
  }

  int get logo => ikon + 8 * renk;

  bool get tamam => switch (adim) {
        0 => _ad.text.trim().length >= 3,
        1 => meslek != null,
        2 => _zincir.text.trim().length >= 3,
        _ => il != null,
      };

  void ileri() {
    FocusScope.of(context).unfocus();
    if (adim < 3) {
      setState(() => adim++);
    } else {
      widget.onBitti(Oyun.yeni(_ad.text.trim(), logo, meslek!, il!, _zincir.text.trim()));
    }
  }

  static const _adimlar = ['Şirket', 'Meslek', 'Zincir', 'İl'];
  static const _basliklar = ['Şirketini kur', 'İlk işini seç', 'Zincirine isim ver', 'Hangi ilde başlıyorsun?'];
  static const _altlar = [
    'Holdingin adı ve amblemi. Sıralamada bu görünür.',
    'Başta küçük işler açık. Büyüdükçe yenileri açılır.',
    'Tabelada bu isim yazar. Yeni şubeler numarayla açılır.',
    'Büyük şehirde müşteri çok ama kira da yüksek.',
  ];

  @override
  Widget build(BuildContext context) {
    return Arkaplan(
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
            child: Row(children: [
              _GeriButonu(onTap: () => adim == 0 ? widget.onGeri() : setState(() => adim--)),
              const SizedBox(width: 10),
              Expanded(
                child: Row(children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 350),
                            height: 5,
                            decoration: BoxDecoration(
                              gradient: i <= adim ? anaGecis : null,
                              color: i <= adim ? null : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(3),
                              boxShadow: [if (i == adim) BoxShadow(color: ana.withValues(alpha: 0.6), blurRadius: 8)],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(_adimlar[i],
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: i == adim ? Colors.white : (i < adim ? ana : soluk))),
                        ]),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Column(key: ValueKey(adim), crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ADIM ${adim + 1} / 4',
                    style: const TextStyle(color: ana, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: Text(_basliklar[adim], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                ),
                const SizedBox(height: 4),
                Text(_altlar[adim], style: const TextStyle(color: soluk, fontSize: 13.5)),
              ]),
            ),
          ),
          Expanded(child: [_sirket, _meslek, _zincirAdi, _il][adim]()),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00070B18), zemin]),
            ),
            child: SizedBox(
              width: double.infinity,
              child: OyunButonu(
                onTap: tamam ? ileri : null,
                ikon: adim == 3 ? Icons.storefront_rounded : null,
                child: Text(adim == 3 ? 'İLK ŞUBEYİ AÇ' : 'DEVAM'),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _sirket() => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
        Kutu(
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          child: Column(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Amblem(logo, key: ValueKey(logo), boyut: 96),
            ),
            const SizedBox(height: 14),
            Text(_ad.text.trim().isEmpty ? 'Şirket adın' : _ad.text.trim(),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.w800, color: _ad.text.trim().isEmpty ? soluk : Colors.white)),
            const SizedBox(height: 2),
            const Text('Esnaf • 0 şube', style: TextStyle(color: soluk, fontSize: 12.5)),
          ]),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ad,
          maxLength: 20,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          decoration: _giris('Şirketine bir ad ver (en az 3 harf)', Icons.edit_rounded),
        ),
        const SizedBox(height: 18),
        const Text('AMBLEM', style: TextStyle(color: soluk, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (var i = 0; i < 8; i++)
              _secenek('Amblem ${i + 1}', ikon == i, () => setState(() => ikon = i), Center(child: Amblem(i + 8 * renk, boyut: 54))),
          ],
        ),
        const SizedBox(height: 18),
        const Text('RENK', style: TextStyle(color: soluk, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 8; i++)
            Semantics(
              label: 'Renk ${i + 1}',
              button: true,
              selected: renk == i,
              child: GestureDetector(
                onTap: () => setState(() => renk = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: logoRenkleri[i]),
                    border: Border.all(color: renk == i ? Colors.white : Colors.transparent, width: 2.5),
                    boxShadow: [if (renk == i) BoxShadow(color: logoRenkleri[i][1].withValues(alpha: 0.7), blurRadius: 12)],
                  ),
                  child: renk == i ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
                ),
              ),
            ),
        ]),
      ]);

  Widget _secenek(String etiket, bool secili, VoidCallback onTap, Widget child) => Semantics(
        label: etiket,
        button: true,
        selected: secili,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: secili ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.02),
              border: Border.all(color: secili ? ana : cizgi, width: secili ? 2 : 1),
            ),
            child: child,
          ),
        ),
      );

  Widget _meslek() => MeslekSecici(secili: meslek, onSec: (m) => setState(() => meslek = m));

  Widget _zincirAdi() => ListView(padding: const EdgeInsets.all(20), children: [
        ZincirOnizleme(meslek: meslek!, ad: _zincir.text.trim()),
        const SizedBox(height: 18),
        TextField(
          controller: _zincir,
          maxLength: 18,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: _giris('Örn. ${_ornekZincir(meslek!)}', Icons.storefront_rounded),
        ),
        const SizedBox(height: 10),
        Text(
          'Bu isim ${meslek!.ad.toLowerCase()} zincirinin adı olur ve tabelada yazar. '
          'Sonra açacağın şubeler otomatik olarak "${_zincir.text.trim().isEmpty ? 'İsim' : _zincir.text.trim()} 2", '
          '"... 3" diye adlanır.',
          style: const TextStyle(color: soluk, fontSize: 13, height: 1.4),
        ),
      ]);

  Widget _il() => IlSecici(secili: il, onSec: (x) => setState(() => il = x));
}

InputDecoration _giris(String ipucu, IconData ikon) => InputDecoration(
      hintText: ipucu,
      prefixIcon: Icon(ikon, color: soluk),
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
    );

class MeslekSecici extends StatefulWidget {
  final Meslek? secili;
  final ValueChanged<Meslek> onSec;

  /// Şirketin ulaştığı en yüksek değer; kilitleri buna göre açar.
  final double deger;

  /// Verilirse her açık mesleğin altında açılış ücreti yazar.
  final double Function(Meslek)? ucret;

  /// Verilirse, zinciri olan meslekte açılacak şubenin adını döndürür.
  final String? Function(Meslek)? zincir;
  const MeslekSecici({super.key, this.secili, required this.onSec, this.deger = 0, this.ucret, this.zincir});

  @override
  State<MeslekSecici> createState() => _MeslekSeciciState();
}

class _MeslekSeciciState extends State<MeslekSecici> {
  /// -1: yalnızca açık meslekler.
  int sektor = -1;
  String ara = '';

  bool _acik(Meslek m) => widget.deger >= m.kademeBilgisi.gerekenDeger;

  @override
  Widget build(BuildContext context) {
    final List<Meslek> liste;
    if (ara.isNotEmpty) {
      liste = tumMeslekler.where((m) => sade(m.ad).contains(sade(ara))).toList();
    } else if (sektor < 0) {
      liste = tumMeslekler.where(_acik).toList();
    } else {
      liste = [...sektorler[sektor].meslekler];
    }
    liste.sort((a, b) => a.kademe.compareTo(b.kademe));
    final acikSayisi = tumMeslekler.where(_acik).length;

    Widget sekme(int i, String yazi, Color renk) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTap: () => setState(() => sektor = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: ara.isEmpty && sektor == i ? renk.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ara.isEmpty && sektor == i ? renk.withValues(alpha: 0.7) : cizgi),
              ),
              child: Text(yazi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
        );

    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          onChanged: (v) => setState(() => ara = v.trim()),
          decoration: _giris('${tumMeslekler.length} meslek içinde ara', Icons.search_rounded),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          sekme(-1, 'Açık olanlar', yesil),
          for (var i = 0; i < sektorler.length; i++) sekme(i, '${sektorler[i].ikon} ${sektorler[i].ad}', sektorler[i].renk),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          Cip('$acikSayisi açık', renk: yesil, ikon: Icons.lock_open_rounded),
          const SizedBox(width: 8),
          Cip('${tumMeslekler.length - acikSayisi} kilitli', renk: soluk, ikon: Icons.lock_rounded),
        ]),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.74),
          itemCount: liste.length,
          itemBuilder: (_, i) {
            final m = liste[i];
            final acik = _acik(m);
            final secili = widget.secili?.ad == m.ad;
            final alt = !acik
                ? '${tl(m.kademeBilgisi.gerekenDeger)} değer'
                : widget.ucret != null
                    ? tl(widget.ucret!(m))
                    : m.kademeBilgisi.ad;
            return Semantics(
              button: true,
              enabled: acik,
              child: GestureDetector(
                onTap: acik ? () => widget.onSec(m) : null,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  scale: secili ? 1.03 : 1,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          acik ? m.sektor.renk.withValues(alpha: secili ? 0.42 : 0.18) : Colors.white.withValues(alpha: 0.03),
                          kart.withValues(alpha: 0.9),
                        ],
                      ),
                      border: Border.all(color: secili ? ana : (acik ? m.sektor.renk.withValues(alpha: 0.25) : cizgi), width: secili ? 2 : 1),
                      boxShadow: [if (secili) BoxShadow(color: ana.withValues(alpha: 0.45), blurRadius: 16)],
                    ),
                    child: Stack(children: [
                      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Opacity(
                          opacity: acik ? 1 : 0.35,
                          child: EmojiSimge(m.ikon, renk: acik ? m.sektor.renk : soluk, boyut: 50),
                        ),
                        const SizedBox(height: 8),
                        Text(m.ad,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, height: 1.15, color: acik ? Colors.white : soluk)),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (acik ? altin : soluk).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: FittedBox(
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (!acik) const Padding(padding: EdgeInsets.only(right: 3), child: Icon(Icons.lock_rounded, size: 10, color: soluk)),
                              Text(alt,
                                  style: TextStyle(fontSize: 10, color: acik ? altin : soluk, fontWeight: FontWeight.w700, fontFeatures: rakam)),
                            ]),
                          ),
                        ),
                        if (acik && widget.zincir?.call(m) != null) ...[
                          const SizedBox(height: 3),
                          FittedBox(
                            child: Text(widget.zincir!(m)!, style: const TextStyle(fontSize: 10, color: yesil, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ]),
                      if (secili)
                        const Positioned(
                          right: 0,
                          top: -4,
                          child: Icon(Icons.check_circle_rounded, color: ana, size: 20),
                        ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class IlSecici extends StatefulWidget {
  final Il? secili;
  final ValueChanged<Il> onSec;
  const IlSecici({super.key, this.secili, required this.onSec});

  @override
  State<IlSecici> createState() => _IlSeciciState();
}

class _IlSeciciState extends State<IlSecici> {
  String ara = '';

  @override
  Widget build(BuildContext context) {
    final liste = iller.where((i) => sade(i.ad).contains(sade(ara)) || '${i.plaka}' == ara).toList()
      ..sort((a, b) => a.plaka.compareTo(b.plaka));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TurkiyeHaritasi(secili: widget.secili?.plaka, onSec: widget.onSec),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: TextField(
          onChanged: (v) => setState(() => ara = v.trim()),
          decoration: _giris('İl adı veya plaka yaz', Icons.search_rounded),
        ),
      ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: liste.length,
          itemBuilder: (_, i) {
            final x = liste[i];
            final secili = widget.secili?.plaka == x.plaka;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => widget.onSec(x),
                child: Kutu(
                  padding: const EdgeInsets.all(12),
                  kenar: secili ? ana : null,
                  child: Row(children: [
                    Plaka(x.plaka),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text(x.ozet, style: const TextStyle(color: soluk, fontSize: 12)),
                      ]),
                    ),
                    if (secili) const Icon(Icons.check_circle_rounded, color: ana) else const Icon(Icons.chevron_right_rounded, color: soluk),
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

class Plaka extends StatelessWidget {
  final int no;
  const Plaka(this.no, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 54,
        height: 32,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFF1B1F2E), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
        ),
        child: Row(children: [
          Container(
            width: 13,
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B5CE6), Color(0xFF1A3DB0)]),
            ),
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.only(bottom: 3),
            child: const Text('TR', style: TextStyle(fontSize: 6.5, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
          Expanded(
            child: Center(
              child: Text(no.toString().padLeft(2, '0'),
                  style: const TextStyle(color: Color(0xFF0F1222), fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: rakam)),
            ),
          ),
        ]),
      );
}

/// Yuvarlak cam geri butonu.
class _GeriButonu extends StatelessWidget {
  final VoidCallback onTap;
  const _GeriButonu({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Geri',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.06),
              border: Border.all(color: cizgi),
            ),
            child: const Icon(Icons.arrow_back_rounded, size: 21),
          ),
        ),
      );
}

String _ornekZincir(Meslek m) => switch (m.yapi) {
      Yapi.lokanta || Yapi.firin => 'Lezzet ${m.ad}',
      Yapi.garaj => 'Hızlı ${m.ad}',
      Yapi.ciftlik => 'Bereket ${m.ad}',
      _ => 'Yıldız ${m.ad}',
    };

/// Zincir adı yazılırken gösterilen tabela önizlemesi.
class ZincirOnizleme extends StatelessWidget {
  final Meslek meslek;
  final String ad;
  const ZincirOnizleme({super.key, required this.meslek, required this.ad});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 1.6,
          child: CustomPaint(
            painter: DukkanPainter(
              t: 2,
              meslek: meslek,
              tabela: ad.isEmpty ? meslek.ad : ad,
              seviye: 1,
              stokVar: true,
              yogunluk: 0.4,
              saat: 0.62,
            ),
          ),
        ),
      );
}

/// Yeni bir meslekte ilk şube açılırken zincirin adını sorar.
Future<String?> zincirAdiSor(BuildContext context, Meslek m, {String? Function(String)? hata}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kart,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ZincirAdiFormu(m, hata),
    );

class _ZincirAdiFormu extends StatefulWidget {
  final Meslek m;
  final String? Function(String)? hata;
  const _ZincirAdiFormu(this.m, this.hata);

  @override
  State<_ZincirAdiFormu> createState() => _ZincirAdiFormuState();
}

class _ZincirAdiFormuState extends State<_ZincirAdiFormu> {
  final _ad = TextEditingController();

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  String? get _hata {
    final a = _ad.text.trim();
    if (a.length < 3) return null;
    return widget.hata?.call(a);
  }

  @override
  Widget build(BuildContext context) {
    final a = _ad.text.trim();
    final olur = a.length >= 3 && _hata == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Tutamac(),
        const SizedBox(height: 14),
        Text('Yeni zincir: ${widget.m.ad}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Bu meslekteki ilk şuben. Zincirine bir isim ver; sonraki şubeler numarayla açılır.',
            style: TextStyle(color: soluk, fontSize: 13)),
        const SizedBox(height: 14),
        ZincirOnizleme(meslek: widget.m, ad: a),
        const SizedBox(height: 14),
        TextField(
          controller: _ad,
          autofocus: true,
          maxLength: 18,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => olur ? Navigator.pop(context, a) : null,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: _giris('Örn. ${_ornekZincir(widget.m)}', Icons.storefront_rounded)
              .copyWith(errorText: _hata),
        ),
        const SizedBox(height: 12),
        OyunButonu(onTap: olur ? () => Navigator.pop(context, a) : null, ikon: Icons.storefront_rounded, child: const Text('ZİNCİRİ KUR')),
      ]),
    );
  }
}
