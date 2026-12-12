// Oyuncu haberleri: diğer şirketlerin yeni dükkanları, değer atlamaları ve franchise yıldızları.
import 'dart:async';

import 'package:flutter/material.dart';

import 'online.dart';
import 'parts.dart';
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
        backgroundColor: zemin,
        appBar: AppBar(title: const Text('Haberler'), backgroundColor: kontur, foregroundColor: Colors.white),
        body: RefreshIndicator(
          onRefresh: () => HaberServisi.yenile(zorla: true),
          child: ValueListenableBuilder<bool>(
            valueListenable: HaberServisi.hata,
            builder: (context, hata, _) => ValueListenableBuilder<List<OyuncuHaberi>>(
              valueListenable: HaberServisi.liste,
              builder: (context, l, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
                const Text('Diğer patronlar ne yapıyor?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('Yeni dükkanlar, değer atlamaları ve yıldızlar. Sen de büyüdükçe burada yer alırsın.', style: bilgiStili),
                const SizedBox(height: 14),
                if (l.isEmpty)
                  Kutu(
                    child: Text(hata ? 'Haberler şu an alınamıyor. İnternetini kontrol et.' : 'Henüz haber yok. İlk haber senden gelsin: yeni bir dükkan aç!',
                        style: bilgiStili),
                  ),
                for (final h in l)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Kutu(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Simge(haberIkonu(h.tur), renk: altin, boyut: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(h.metin, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.35)),
                            const SizedBox(height: 3),
                            Text(haberZamani(h.zaman), style: bilgiStili.copyWith(fontSize: 11.5)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}
