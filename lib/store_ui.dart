// Mağaza sayfası, ödüllü reklam butonu ve hesap kartı.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ads.dart';
import 'data.dart';
import 'game.dart';
import 'notifications.dart';
import 'online.dart';
import 'parts.dart';
import 'sound.dart';
import 'store.dart';
import 'theme.dart';

/// Ödüllü reklam izletir; sonuna kadar izlenirse [odul] çalışır.
Future<void> reklamIzle(BuildContext context, VoidCallback odul, String sonuc) async {
  final mesaj = ScaffoldMessenger.of(context);
  if (await ReklamServisi.odulluGoster()) {
    odul();
    Ses.odul();
    mesaj.showSnackBar(SnackBar(content: Text(sonuc)));
  } else {
    mesaj.showSnackBar(const SnackBar(content: Text('Reklam tamamlanmadı ya da henüz hazır değil.')));
  }
}

/// Reklam karşılığı para; günde sınırlı sayıda.
Future<void> paraReklami(BuildContext context, Oyun o) async {
  final mesaj = ScaffoldMessenger.of(context);
  if (await ReklamServisi.kalanOdul() <= 0) {
    mesaj.showSnackBar(const SnackBar(content: Text('Bugünlük reklam ödülü bitti. Yarın yine gel.')));
    return;
  }
  if (!context.mounted) return;
  final tutar = o.reklamOdulu;
  await reklamIzle(context, () {
    o.paraEkle(tutar);
    ReklamServisi.odulSay();
  }, '${tl(tutar)} kasana eklendi.');
}

/// Reklam izleyince süren yükseltmeyi ya da il açılışını 30 dakika kısaltır.
Future<void> hizlandirReklami(BuildContext context, Oyun o, {Sube? sube, Il? il}) async {
  final mesaj = ScaffoldMessenger.of(context);
  if (await ReklamServisi.kalanOdul() <= 0) {
    mesaj.showSnackBar(const SnackBar(content: Text('Bugünlük reklam hakkın bitti. Yarın yine gel.')));
    return;
  }
  if (!context.mounted) return;
  await reklamIzle(context, () {
    o.hizlandir(sube: sube, il: il);
    ReklamServisi.odulSay();
  }, 'Süre 30 dakika kısaldı.');
}

class MagazaSayfasi extends StatelessWidget {
  final Oyun o;
  const MagazaSayfasi(this.o, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: zemin,
        body: Arkaplan(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([o, Magaza.fiyatlar, Magaza.mesaj, ReklamServisi.kaldirildi]),
              builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                Row(children: [
                  IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Mağaza', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                      Text('Kasada ${tl(o.para)}', style: bilgiStili),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                if (Magaza.mesaj.value != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Kutu(kenar: yesil, padding: const EdgeInsets.all(12), child: Text(Magaza.mesaj.value!)),
                  ),
                Kutu(
                  kenar: altin,
                  child: Column(children: [
                    Row(children: [
                      const Simge(Icons.smart_display_rounded, renk: altin, boyut: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Ücretsiz sermaye', style: baslikStili),
                          Text('Kısa bir reklam izle, ${tl(o.reklamOdulu)} kazan. Günde ${ReklamServisi.gunlukOdulSiniri} kez.', style: bilgiStili),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    OyunButonu(
                      renk: altin,
                      ikon: Icons.play_arrow_rounded,
                      onTap: () => paraReklami(context, o),
                      child: Text('İZLE VE ${tl(o.reklamOdulu)} AL'),
                    ),
                  ]),
                ),
                const Bolum('Paketler'),
                for (final u in urunler) _UrunKarti(u),
                if (!Magaza.destekli)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Satın alma yalnızca telefon uygulamasında çalışır.', textAlign: TextAlign.center, style: bilgiStili),
                  )
                else
                  TextButton(onPressed: Magaza.geriYukle, child: const Text('Satın almaları geri yükle')),
              ]),
            ),
          ),
        ),
      );
}

class _UrunKarti extends StatelessWidget {
  final Urun u;
  const _UrunKarti(this.u);

  @override
  Widget build(BuildContext context) {
    final fiyat = Magaza.fiyatlar.value[u.id]?.price;
    final alindi = u.kalici && ReklamServisi.kaldirildi.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kutu(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Text(u.ikon, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u.ad, style: baslikStili),
              Text(u.aciklama, style: bilgiStili.copyWith(fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: alindi
                ? const Center(child: Icon(Icons.check_circle_rounded, color: yesil))
                : OyunButonu(
                    yukseklik: 40,
                    renk: yesil,
                    onTap: fiyat == null ? null : () => Magaza.satinAl(u),
                    child: FittedBox(child: Text(fiyat ?? 'Yakında')),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Holding sayfasındaki oyuncu ID'si, gizlilik ve hesap silme.
class HesapKarti extends StatelessWidget {
  const HesapKarti({super.key});

  Future<void> _sil(BuildContext context) async {
    final mesaj = ScaffoldMessenger.of(context);
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hesabı kalıcı olarak sil?'),
        content: const Text(
            'Giriş hesabın, oyun kaydın, sıralamadaki şirketin, oyuncu ID\'n ve sohbet mesajların silinir. Bu işlem geri alınamaz.',
            style: TextStyle(color: soluk)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hesabı sil', style: TextStyle(color: kirmizi))),
        ],
      ),
    );
    if (evet != true) return;
    try {
      await Online.hesabiSil();
      mesaj.showSnackBar(const SnackBar(content: Text('Hesabın silindi.')));
    } catch (e) {
      mesaj.showSnackBar(const SnackBar(content: Text('Hesap silinemedi. Sonra tekrar dene.')));
    }
  }

  void _gizlilik(BuildContext context) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Gizlilik'),
          content: const SingleChildScrollView(
            child: Text(
              'Giriş yaparsan e-posta adresin, oyun kaydın, şirket adın, değerin, ilin ve sohbet mesajların sunucuda saklanır.\n\n'
              'Reklamlar Google AdMob tarafından gösterilir; izin verirsen cihaz reklam kimliğin kullanılır.\n\n'
              'Ödemeler Apple ya da Google üzerinden yapılır; kart bilgin bize gelmez.\n\n'
              'Hesabını ve verilerini bu sayfadaki "Hesabı sil" ile istediğin zaman silebilirsin.',
              style: TextStyle(color: soluk, height: 1.45),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat'))],
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          const Simge(Icons.badge_rounded, renk: mavi, boyut: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Oyuncu ID', style: baslikStili),
              ValueListenableBuilder(valueListenable: Kimlik.kod, builder: (_, k, _) => Text(k, style: bilgiStili)),
            ]),
          ),
          IconButton(
            tooltip: 'ID\'yi kopyala',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: Kimlik.kod.value));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID kopyalandı.')));
            },
          ),
        ]),
        if (Bildirim.destekli)
          ValueListenableBuilder<bool>(
            valueListenable: Bildirim.acik,
            builder: (context, acik, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bildirimler', style: baslikStili),
              subtitle: Text('Yükseltme, fırsat ve günlük ödül hatırlatmaları', style: bilgiStili.copyWith(fontSize: 11.5)),
              value: acik,
              onChanged: (v) => v ? Bildirim.izinIste() : Bildirim.ayarla(false),
            ),
          ),
        Wrap(alignment: WrapAlignment.center, children: [
          TextButton(onPressed: () => _gizlilik(context), child: const Text('Gizlilik')),
          if (Online.girisYapildi) TextButton(onPressed: () => _sil(context), child: const Text('Hesabı sil', style: TextStyle(color: kirmizi))),
        ]),
      ]);
}
