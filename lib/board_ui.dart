// Yönetim kurulu sayfası: tek seferlik tutulan müdürler.
import 'package:flutter/material.dart';

import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'theme.dart';

class YonetimKuruluSayfasi extends StatelessWidget {
  final Oyun o;
  const YonetimKuruluSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Yönetim Kurulu')),
        body: ListenableBuilder(
          listenable: o,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
            Text('Müdüre bir kez ödersin. Her biri sınırlı sayıda dükkana bakar; dükkanın artarsa aynı görevden bir tane daha tut.', style: bilgiStili),
            const SizedBox(height: 6),
            Text('Kasan: ${tl(o.para)}', style: baslikStili),
            const SizedBox(height: 12),
            for (final g in o.kurulListesi) ...[_kart(context, g), const SizedBox(height: 10)],
          ]),
        ),
      );

  Widget _kart(BuildContext context, KurulGorevi g) {
    final n = o.kurulSayisi(g.id);
    final toplam = g.id == 'uretim'
        ? o.fabrikalar.length
        : o.subeler.where((s) => !g.id.startsWith('magaza:') || s.meslekAdi == g.id.substring(7)).length;
    final kapasite = o.kurulKapasitesi(g.id);
    final ucret = o.kurulUcreti(g.id);
    return Kutu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(g.ad, style: baslikStili)),
          if (n > 0) Cip('$n müdür', renk: yesil),
        ]),
        const SizedBox(height: 4),
        Text(g.aciklama, style: bilgiStili),
        const SizedBox(height: 4),
        Text(
          n == 0 ? 'Bir müdür ${g.kapasite} ${g.birim}ya bakar.' : 'Baktığı ${g.birim}: ${toplam < kapasite ? toplam : kapasite} / $toplam (kapasite $kapasite)',
          style: bilgiStili.copyWith(color: n > 0 && toplam > kapasite ? kirmizi : soluk),
        ),
        const SizedBox(height: 10),
        OyunButonu(
          yukseklik: 44,
          onTap: o.para >= ucret
              ? () {
                  if (o.kurulaAl(g.id)) bildir(context, '${g.ad} işe başladı.', ikon: Icons.check_circle_rounded, renk: yesil);
                }
              : null,
          child: Text('${n == 0 ? 'İŞE AL' : 'BİR TANE DAHA'}  •  ${tl(ucret)}'),
        ),
      ]),
    );
  }
}
