// Oyuncu haberleri: diğer şirketlerin yeni dükkanları, değer atlamaları ve franchise yıldızları.
import 'dart:async';

import 'package:flutter/material.dart';

import 'online.dart';
import 'theme.dart';

class HaberServisi {
  static final liste = ValueNotifier<List<OyuncuHaberi>>([]);

  /// Haber tablosu sunucuda kurulu değilse ya da ağ yoksa true.
  static final hata = ValueNotifier<bool>(false);
  static DateTime _son = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> yenile({bool zorla = false}) async {
    if (!zorla && DateTime.now().difference(_son).inSeconds < 60) return;
    _son = DateTime.now();
    final l = await Online.haberler();
    hata.value = l == null;
    if (l != null) liste.value = l;
  }
}

String haberZamani(DateTime t, [DateTime? simdi]) {
  final f = (simdi ?? DateTime.now()).difference(t);
  if (f.inMinutes < 1) return 'şimdi';
  if (f.inHours < 1) return '${f.inMinutes} dk önce';
  if (f.inDays < 1) return '${f.inHours} sa önce';
  return '${f.inDays} gün önce';
}

IconData haberIkonu(String tur) => switch (tur) {
      'sube' => Icons.storefront_outlined,
      'yildiz' => Icons.star_rounded,
      _ => Icons.trending_up_rounded,
    };

/// Ana ekrandaki en yeni haber başlığı.
class HaberSeridi extends StatelessWidget {
  final VoidCallback onAc;
  const HaberSeridi({super.key, required this.onAc});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<OyuncuHaberi>>(
        valueListenable: HaberServisi.liste,
        builder: (context, l, _) {
          if (l.isEmpty) return const SizedBox.shrink();
          final h = l.first;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Kutu(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onAc,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Icon(haberIkonu(h.tur), color: altin, size: 22),
                    const SizedBox(width: 10),
                    Expanded(child: Text(h.metin, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.3))),
                    const Icon(Icons.chevron_right_rounded, color: soluk),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

const _kagit = Color(0xFFF6F1E3), _murekkep = Color(0xFF1F1B16), _soluk = Color(0xFF6E665A), _vurgu = Color(0xFF8A1C1C);

TextStyle _serif(double boyut, {FontWeight kalinlik = FontWeight.w400, Color renk = _murekkep, double yukseklik = 1.3, double aralik = 0}) => TextStyle(
    fontFamily: 'Georgia',
    fontFamilyFallback: const ['Times New Roman', 'serif'],
    fontSize: boyut,
    fontWeight: kalinlik,
    color: renk,
    height: yukseklik,
    letterSpacing: aralik);

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const _gunler = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

String gazeteTarihi(DateTime t) => '${t.day} ${_aylar[t.month - 1]} ${t.year} ${_gunler[t.weekday - 1]}';

String haberBolumu(String tur) => switch (tur) {
      'sube' => 'YENİ AÇILIŞ',
      'yildiz' => 'YILDIZLAR',
      _ => 'EKONOMİ',
    };

/// Oyuncu haberleri, gazete sayfası görünümünde.
class HaberSayfasi extends StatefulWidget {
  const HaberSayfasi({super.key});

  @override
  State<HaberSayfasi> createState() => _HaberSayfasiState();
}

class _HaberSayfasiState extends State<HaberSayfasi> {
  @override
  void initState() {
    super.initState();
    HaberServisi.yenile(zorla: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _kagit,
        appBar: AppBar(
            title: const Text('Haberler', style: TextStyle(color: Colors.white)), backgroundColor: kontur, foregroundColor: Colors.white),
        body: RefreshIndicator(
          onRefresh: () => HaberServisi.yenile(zorla: true),
          child: ValueListenableBuilder<bool>(
            valueListenable: HaberServisi.hata,
            builder: (context, hata, _) => ValueListenableBuilder<List<OyuncuHaberi>>(
              valueListenable: HaberServisi.liste,
              builder: (context, l, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
                ..._baslik(),
                if (l.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(hata ? 'Haberler şu an alınamıyor. İnternetini kontrol et.' : 'Henüz haber yok. İlk manşet senden gelsin: yeni bir dükkan aç!',
                        textAlign: TextAlign.center, style: _serif(16, renk: _soluk)),
                  )
                else ...[
                  _manset(l.first),
                  const _Cizgi(),
                  // Kalan haberler iki sütun.
                  for (var i = 1; i < l.length; i += 2) ...[
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: _sutunHaberi(l[i])),
                        const VerticalDivider(width: 21, thickness: 0.8, color: _soluk),
                        Expanded(child: i + 1 < l.length ? _sutunHaberi(l[i + 1]) : const SizedBox()),
                      ]),
                    ),
                    const _Cizgi(),
                  ],
                ],
              ]),
            ),
          ),
        ),
      );

  List<Widget> _baslik() => [
        const Divider(height: 1, thickness: 3, color: _murekkep),
        const SizedBox(height: 6),
        FittedBox(child: Text('TİCARON GAZETESİ', style: _serif(32, kalinlik: FontWeight.w700, aralik: 1))),
        Text('Piyasanın nabzı, patronların gündemi', textAlign: TextAlign.center, style: _serif(12, renk: _soluk).copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 6),
        const Divider(height: 1, thickness: 1, color: _murekkep),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text(gazeteTarihi(DateTime.now()), textAlign: TextAlign.center, style: _serif(11.5, kalinlik: FontWeight.w700)),
        ),
        const Divider(height: 1, thickness: 3, color: _murekkep),
        const SizedBox(height: 14),
      ];

  Widget _manset(OyuncuHaberi h) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('MANŞET • ${haberBolumu(h.tur)}', textAlign: TextAlign.center, style: _serif(11, kalinlik: FontWeight.w700, renk: _vurgu, aralik: 2)),
        const SizedBox(height: 8),
        Text(h.metin, textAlign: TextAlign.center, style: _serif(25, kalinlik: FontWeight.w700, yukseklik: 1.2)),
        const SizedBox(height: 12),
        Container(
          height: 120,
          decoration: BoxDecoration(color: const Color(0xFFE6DEC8), border: Border.all(color: _murekkep, width: 1)),
          child: Icon(haberIkonu(h.tur), size: 68, color: _murekkep.withValues(alpha: 0.75)),
        ),
        const SizedBox(height: 6),
        Text(haberZamani(h.zaman), style: _serif(11, renk: _soluk).copyWith(fontStyle: FontStyle.italic)),
      ]);

  Widget _sutunHaberi(OyuncuHaberi h) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(haberIkonu(h.tur), size: 14, color: _vurgu),
          const SizedBox(width: 4),
          Expanded(child: Text(haberBolumu(h.tur), style: _serif(10, kalinlik: FontWeight.w700, renk: _vurgu, aralik: 1))),
        ]),
        const SizedBox(height: 5),
        Text(h.metin, style: _serif(14, kalinlik: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(haberZamani(h.zaman), style: _serif(10.5, renk: _soluk).copyWith(fontStyle: FontStyle.italic)),
      ]);
}

class _Cizgi extends StatelessWidget {
  const _Cizgi();

  @override
  Widget build(BuildContext context) => const Divider(height: 24, thickness: 0.8, color: _soluk);
}
