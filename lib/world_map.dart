// Dünya haritası: Türkiye açık, Avrupa ülkeleri "yakında", diğerleri kapalı.
import 'dart:math';

import 'package:flutter/material.dart';

import 'bayrak.dart';
import 'countries.dart';
import 'game.dart' show UlkeOps;
import 'theme.dart';
import 'ulke.dart';
import 'ulke_ui.dart';
import 'world_data.dart';

/// Oyundaki Avrupa ülkelerinin ISO sayısal kodu → ISO harf kodu.
const _avrupaIso = {
  '276': 'DE', '250': 'FR', '380': 'IT', '724': 'ES', '528': 'NL', '056': 'BE', '040': 'AT', '620': 'PT', '372': 'IE', //
  '246': 'FI', '300': 'GR', '703': 'SK', '705': 'SI', '191': 'HR', '440': 'LT', '428': 'LV', '233': 'EE', '442': 'LU',
};
const turkiyeIso = '792';

/// Sık görülen ülkelerin Türkçe adları (diğerleri İngilizce kalır).
const _turkceAd = {
  '792': 'Türkiye', '100': 'Bulgaristan', '268': 'Gürcistan', '051': 'Ermenistan', '031': 'Azerbaycan', '364': 'İran',
  '368': 'Irak', '760': 'Suriye', '196': 'Kıbrıs', '': 'Kıbrıs', '643': 'Rusya', '804': 'Ukrayna', '112': 'Belarus',
  '840': 'ABD', '124': 'Kanada', '484': 'Meksika', '076': 'Brezilya', '032': 'Arjantin', '156': 'Çin', '392': 'Japonya',
  '410': 'Güney Kore', '356': 'Hindistan', '036': 'Avustralya', '682': 'Suudi Arabistan', '784': 'BAE', '818': 'Mısır',
  '434': 'Libya', '012': 'Cezayir', '504': 'Fas', '788': 'Tunus', '710': 'Güney Afrika', '566': 'Nijerya', '398': 'Kazakistan',
  '860': 'Özbekistan', '795': 'Türkmenistan', '417': 'Kırgızistan', '762': 'Tacikistan', '004': 'Afganistan', '586': 'Pakistan',
  '360': 'Endonezya', '620': 'Portekiz', '372': 'İrlanda', '208': 'Danimarka', '246': 'Finlandiya', '352': 'İzlanda',
  '703': 'Slovakya', '705': 'Slovenya', '191': 'Hırvatistan', '070': 'Bosna-Hersek', '688': 'Sırbistan', '499': 'Karadağ',
  '008': 'Arnavutluk', '807': 'Kuzey Makedonya', '498': 'Moldova', '440': 'Litvanya', '428': 'Letonya', '233': 'Estonya',
  '400': 'Ürdün', '422': 'Lübnan', '376': 'İsrail', '275': 'Filistin', '414': 'Kuveyt', '634': 'Katar', '512': 'Umman',
  '887': 'Yemen', '496': 'Moğolistan', '764': 'Tayland', '704': 'Vietnam', '458': 'Malezya', '608': 'Filipinler',
  '554': 'Yeni Zelanda', '304': 'Grönland', '442': 'Lüksemburg', '729': 'Sudan', '231': 'Etiyopya', '404': 'Kenya',
};

enum UlkeDurumu { acik, acilabilir, yakinda, kapali }

/// Oyunda açılabilen pazarlar (ISO numarası → ülke kodu).
const _pazarIso = {'792': 'TR', '276': 'DE'};

/// [acik]: oyuncunun şirket kurduğu ülkeler.
UlkeDurumu ulkeDurumu(DunyaUlkesi u, [Set<String> acik = const {'TR'}]) {
  final p = _pazarIso[u.iso];
  if (p != null) return acik.contains(p) ? UlkeDurumu.acik : UlkeDurumu.acilabilir;
  return _avrupaIso.containsKey(u.iso) ? UlkeDurumu.yakinda : UlkeDurumu.kapali;
}

/// Dünya ülkesinin oyundaki pazar kodu ('TR', 'DE'); yoksa null.
String? pazarKodu(DunyaUlkesi u) => _pazarIso[u.iso];

Ulke? oyunUlkesi(DunyaUlkesi u) {
  final k = _avrupaIso[u.iso];
  return k == null ? null : avrupaUlkeleri.firstWhere((x) => x.kod == k);
}

String ulkeAdi(DunyaUlkesi u) =>
    _turkceAd[u.iso] ?? (u.ad == 'N. Cyprus' ? 'Kıbrıs' : null) ?? oyunUlkesi(u)?.ad ?? u.ad;

// Eşdikdörtgen izdüşüm: x = boylam, y = -enlem (derece). Antarktika yok.
const _bati = -180.0, _dogu = 180.0, _kuzey = 84.0, _guney = -58.0;

class _UlkeYolu {
  final DunyaUlkesi ulke;
  final Path yol;
  final Rect kutu; // en büyük parça (etiket için)
  _UlkeYolu(this.ulke, this.yol, this.kutu);
}

final List<_UlkeYolu> _yollar = [
  for (final u in dunyaUlkeleri)
    () {
      final yol = Path();
      Rect? enBuyuk;
      for (final h in u.halkalar) {
        final p = [for (var i = 0; i + 1 < h.length; i += 2) Offset(h[i], -h[i + 1])];
        yol.addPolygon(p, true);
        final r = Rect.fromPoints(p.reduce((a, b) => Offset(min(a.dx, b.dx), min(a.dy, b.dy))), p.reduce((a, b) => Offset(max(a.dx, b.dx), max(a.dy, b.dy))));
        if (enBuyuk == null || r.width * r.height > enBuyuk.width * enBuyuk.height) enBuyuk = r;
      }
      return _UlkeYolu(u, yol, enBuyuk!);
    }(),
];

/// Haritada ölçek: derece → piksel; dünya genişliği ekrana sığar, dikeyde ortalanır.
class _Izdusum {
  final double k, y0;
  _Izdusum(Size s)
      : k = s.width / (_dogu - _bati),
        y0 = (s.height - (_kuzey - _guney) * s.width / (_dogu - _bati)) / 2;
  Offset ekran(double boylam, double enlem) => Offset((boylam - _bati) * k, y0 + (_kuzey - enlem) * k);
  Offset derece(Offset p) => Offset(p.dx / k + _bati, -(_kuzey - (p.dy - y0) / k));
}

class DunyaPainter extends CustomPainter {
  final DunyaUlkesi? secili;
  final TransformationController donusum;
  final Set<String> acik;
  DunyaPainter({this.secili, required this.donusum, this.acik = const {'TR'}}) : super(repaint: donusum);

  double get _yakin => max(1.0, donusum.value.getMaxScaleOnAxis());

  static DunyaUlkesi? ulkeBul(Offset nokta, Size s) {
    final d = _Izdusum(s).derece(nokta);
    for (final y in _yollar) {
      if (y.yol.contains(d)) return y.ulke;
    }
    return null;
  }

  @override
  void paint(Canvas c, Size s) {
    final iz = _Izdusum(s);
    final z = _yakin;

    // Okyanus ızgarası
    final izgara = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5 / z
      ..color = const Color(0xFF8FB2FF).withValues(alpha: 0.08);
    for (var b = -180.0; b <= 180; b += 15) {
      c.drawLine(iz.ekran(b, _kuzey), iz.ekran(b, _guney), izgara);
    }
    for (var e = -45.0; e <= 75; e += 15) {
      c.drawLine(iz.ekran(_bati, e), iz.ekran(_dogu, e), izgara);
    }
    c.drawLine(iz.ekran(_bati, 0), iz.ekran(_dogu, 0), izgara..color = const Color(0xFF8FB2FF).withValues(alpha: 0.16));

    c.save();
    c.translate(iz.ekran(0, 0).dx, iz.ekran(0, 0).dy);
    c.scale(iz.k);
    final sinir = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7 / (iz.k * z)
      ..color = const Color(0xFF0A1330);
    final golge = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 / iz.k);
    for (final y in _yollar) {
      c.drawPath(y.yol.shift(Offset(0, 0.6)), golge);
    }
    for (final y in _yollar) {
      final d = ulkeDurumu(y.ulke, acik);
      final sec = identical(y.ulke, secili);
      final renk = switch (d) {
        UlkeDurumu.acik => const Color(0xFF2E86D1),
        UlkeDurumu.acilabilir => const Color(0xFF1E9C72),
        UlkeDurumu.yakinda => const Color(0xFF7A6430),
        UlkeDurumu.kapali => const Color(0xFF253262),
      };
      if (sec) {
        c.drawPath(
            y.yol,
            Paint()
              ..color = altin.withValues(alpha: 0.8)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 / (iz.k * z)));
      }
      c.drawPath(y.yol, Paint()..color = sec ? altin : renk);
      c.drawPath(y.yol, sinir);
    }
    c.restore();

    // Etiketler: ekranda yeterince büyük görünen açık / yakında ülkeler, her yakınlıkta aynı boyutta.
    for (final y in _yollar) {
      final d = ulkeDurumu(y.ulke, acik);
      if (d == UlkeDurumu.kapali && z < 5) continue;
      final genislik = y.kutu.width * iz.k * z;
      if (genislik < (d == UlkeDurumu.acik ? 18 : 34)) continue;
      final m = iz.ekran(y.kutu.center.dx, -y.kutu.center.dy);
      c.save();
      c.translate(m.dx, m.dy);
      c.scale(1 / z);
      final tp = TextPainter(
        text: TextSpan(
            text: ulkeAdi(y.ulke),
            style: TextStyle(
                fontFamily: yaziTipi,
                color: d == UlkeDurumu.kapali ? Colors.white54 : Colors.white,
                fontSize: d == UlkeDurumu.acik ? 11 : 9,
                fontWeight: FontWeight.w800,
                shadows: const [Shadow(color: Colors.black87, blurRadius: 3)])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      tp.dispose();
      c.restore();
    }
  }

  @override
  bool shouldRepaint(DunyaPainter old) => old.secili != secili || old.donusum != donusum;
}

/// Kaydırılıp yakınlaştırılabilen dünya haritası ve seçilen ülkenin kartı.
class DunyaHaritasi extends StatefulWidget {
  const DunyaHaritasi({super.key});

  @override
  State<DunyaHaritasi> createState() => _DunyaHaritasiState();
}

class _DunyaHaritasiState extends State<DunyaHaritasi> {
  static const _enCok = 14.0;
  final _donusum = TransformationController();
  Size _boyut = Size.zero;
  DunyaUlkesi? _secili;
  bool _ilk = true;

  double get _olcek => _donusum.value.getMaxScaleOnAxis();

  Set<String> get _acik => {...?UlkeKapsami.of(context)?.ana.acikUlkeler};

  @override
  void initState() {
    super.initState();
    _secili = dunyaUlkeleri.firstWhere((u) => u.iso == turkiyeIso);
    KurServisi.ornek.baslat();
  }

  @override
  void dispose() {
    _donusum.dispose();
    super.dispose();
  }

  /// [boylam],[enlem] ekranın ortasına gelecek şekilde [olcek] kadar yakınlaştırır.
  void _odakla(double boylam, double enlem, double olcek) {
    if (_boyut.isEmpty) return;
    final p = _Izdusum(_boyut).ekran(boylam, enlem);
    final o = _boyut.center(Offset.zero);
    double sinirla(double v, double boy) => v.clamp(boy * (1 - olcek), 0.0);
    setState(() => _donusum.value = Matrix4.identity()
      ..setEntry(0, 0, olcek)
      ..setEntry(1, 1, olcek)
      ..setEntry(0, 3, sinirla(o.dx - p.dx * olcek, _boyut.width))
      ..setEntry(1, 3, sinirla(o.dy - p.dy * olcek, _boyut.height)));
  }

  void _yakinlas(double kat) {
    final yeni = (_olcek * kat).clamp(1.0, _enCok);
    final d = _Izdusum(_boyut).derece(_donusum.toScene(_boyut.center(Offset.zero)));
    _odakla(d.dx, -d.dy, yeni);
  }

  Widget _dugme(IconData ikon, String ad, VoidCallback f) =>
      IconButton.filledTonal(visualDensity: VisualDensity.compact, tooltip: ad, onPressed: f, icon: Icon(ikon));

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const RadialGradient(
              center: Alignment(-0.1, -0.3), radius: 1.3, colors: [Color(0xFF13285A), Color(0xFF0A1330), Color(0xFF070D22)]),
          border: Border.all(color: cizgi),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 8))],
        ),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Column(children: [
          AspectRatio(
            aspectRatio: 1.45,
            child: LayoutBuilder(builder: (context, b) {
              final s = _boyut = Size(b.maxWidth, b.maxHeight);
              if (_ilk) {
                _ilk = false;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _odakla(22, 46, 3.2);
                });
              }
              return Semantics(
                label: 'Dünya haritası. Bir ülkeye dokun.',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: InteractiveViewer(
                    transformationController: _donusum,
                    maxScale: _enCok,
                    onInteractionEnd: (_) => setState(() {}),
                    child: GestureDetector(
                      onTapUp: (d) {
                        final u = DunyaPainter.ulkeBul(d.localPosition, s);
                        if (u != null) setState(() => _secili = u);
                      },
                      child: CustomPaint(size: s, painter: DunyaPainter(secili: _secili, donusum: _donusum, acik: _acik)),
                    ),
                  ),
                ),
              );
            }),
          ),
          Row(children: [
            TextButton.icon(onPressed: () => _odakla(22, 46, 3.2), icon: const Icon(Icons.public_rounded, size: 18), label: const Text('Avrupa')),
            TextButton(onPressed: () => _odakla(0, 13, 1), child: const Text('Tüm dünya')),
            const Spacer(),
            _dugme(Icons.remove_rounded, 'Uzaklaştır', () => _yakinlas(1 / 1.6)),
            const SizedBox(width: 8),
            _dugme(Icons.add_rounded, 'Yakınlaştır', () => _yakinlas(1.6)),
          ]),
        ]),
      ),
      const SizedBox(height: 8),
      const Wrap(spacing: 12, runSpacing: 4, children: [
        _Renk(Color(0xFF2E86D1), 'Şirketin var'),
        _Renk(Color(0xFF1E9C72), 'Açılabilir'),
        _Renk(Color(0xFF7A6430), 'Yakında'),
        _Renk(Color(0xFF253262), 'Henüz yok'),
      ]),
      if (_secili != null) ...[const SizedBox(height: 10), _UlkeKarti(_secili!, _acik)],
    ]);
  }
}

class _Renk extends StatelessWidget {
  final Color renk;
  final String ad;
  const _Renk(this.renk, this.ad);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(ad, style: const TextStyle(color: soluk, fontSize: 11)),
      ]);
}

class _UlkeKarti extends StatelessWidget {
  final DunyaUlkesi u;
  final Set<String> acik;
  const _UlkeKarti(this.u, this.acik);

  @override
  Widget build(BuildContext context) {
    final d = ulkeDurumu(u, acik);
    final pk = pazarKodu(u);
    final kapsam = UlkeKapsami.of(context);
    final ou = oyunUlkesi(u);
    final (yazi, renk) = switch (d) {
      UlkeDurumu.acik => ('ŞİRKETİN VAR', yesil),
      UlkeDurumu.acilabilir => ('AÇILABİLİR', yesil),
      UlkeDurumu.yakinda => ('YAKINDA', altin),
      UlkeDurumu.kapali => ('HENÜZ YOK', soluk),
    };
    return ListenableBuilder(
      listenable: KurServisi.ornek,
      builder: (context, _) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF111A3A), borderRadius: BorderRadius.circular(16), border: Border.all(color: cizgi)),
        child: Row(children: [
          if (pk != null) Bayrak(pk, en: 40) else Text(ou?.bayrak ?? '🌍', style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ulkeAdi(u), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 2),
              Text(
                switch (d) {
                  UlkeDurumu.acik => pk == 'TR' ? 'Ana şirketin burada. 81 il açılmayı bekliyor.' : 'Şirketin burada. Üstteki bayrak düğmesinden geçebilirsin.',
                  UlkeDurumu.acilabilir => 'Şirket kurabilirsin: vergi %${(pazarUlkesi(pk!).vergi * 100).round()}, işlemler euro ile.',
                  UlkeDurumu.yakinda =>
                    '${ou!.nufusMilyon.toStringAsFixed(ou.nufusMilyon < 20 ? 1 : 0).replaceAll('.', ',')} milyon nüfus • 1 ${ou.para} = ₺${KurServisi.ornek.kur(ou.para).toStringAsFixed(2).replaceAll('.', ',')}',
                  UlkeDurumu.kapali => 'Bu pazar ileride açılabilir.',
                },
                style: const TextStyle(color: soluk, fontSize: 12),
              ),
            ]),
          ),
          if (pk != null && kapsam != null && pk != kapsam.secili)
            FilledButton(
              key: ValueKey('dunyaUlke_$pk'),
              onPressed: () => d == UlkeDurumu.acik ? kapsam.sec(pk) : ulkelerSayfasi(context, kapsam),
              child: Text(d == UlkeDurumu.acik ? 'GEÇ' : 'AÇ'),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: renk.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
              child: Text(yazi, style: TextStyle(color: renk, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
            ),
        ]),
      ),
    );
  }
}
