// Açılış özeti: bir tarafta gelirler, bir tarafta giderler.
import 'package:flutter/material.dart';

import 'accounting.dart';
import 'data.dart';
import 'parts.dart';
import 'theme.dart';

class GelirGiderOzeti extends StatelessWidget {
  final NakitDefteri d;
  const GelirGiderOzeti(this.d, {super.key});

  @override
  Widget build(BuildContext context) {
    final fark = d.toplamNet;
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _sutun('Gelirler', d.giris, d.toplamGiris, yesil)),
        const SizedBox(width: 12),
        Expanded(child: _sutun('Giderler', d.cikis, d.toplamCikis, kirmizi)),
      ]),
      const Divider(height: 20),
      Text('Kasaya kalan: ${fark < 0 ? '-' : '+'}${tl(fark.abs())}',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: fark < 0 ? kirmizi : yesil)),
    ]);
  }

  Widget _sutun(String baslik, Map<String, double> kalemler, double toplam, Color renk) {
    final sirali = kalemler.entries.where((e) => e.value >= 0.5).toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(baslik, style: TextStyle(fontWeight: FontWeight.w800, color: renk)),
      Text(tl(toplam), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      const SizedBox(height: 6),
      if (sirali.isEmpty) const Text('Yok', style: bilgiStili),
      for (final e in sirali)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nakitKalemi(e.key).ad, style: bilgiStili.copyWith(fontSize: 11)),
            Text(tl(e.value), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
        ),
    ]);
  }
}
