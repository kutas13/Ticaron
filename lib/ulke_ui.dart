// Ülke seçimi: üst bardaki bayrak düğmesi, "Ülkelerim" sayfası, Almanya'yı açma ve ülkeler arası para transferi.
import 'package:flutter/material.dart';

import 'bayrak.dart';
import 'data.dart';
import 'game.dart';
import 'home.dart';
import 'parts.dart';
import 'theme.dart';
import 'ulke.dart';

/// Ana şirketi ve ekranda gösterilen ülkeyi alt widget'lara taşır.
class UlkeKapsami extends InheritedWidget {
  final Oyun ana;
  final String secili;
  final ValueChanged<String> sec;
  const UlkeKapsami({super.key, required this.ana, required this.secili, required this.sec, required super.child});

  static UlkeKapsami? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<UlkeKapsami>();

  @override
  bool updateShouldNotify(UlkeKapsami o) => o.secili != secili || !identical(o.ana, ana);
}

/// Oyunun kabuğu: seçili ülkenin şirketini ana ekranda gösterir. Ülke değişince bütün ekran o ülkeye döner.
class UlkeKabugu extends StatefulWidget {
  final Oyun ana;
  final VoidCallback onSifirla;
  final ValueChanged<Il>? onYeniSehir;
  const UlkeKabugu({super.key, required this.ana, required this.onSifirla, this.onYeniSehir});

  @override
  State<UlkeKabugu> createState() => _UlkeKabuguState();
}

class _UlkeKabuguState extends State<UlkeKabugu> {
  String _secili = 'TR';

  @override
  void dispose() {
    ulkeBaglami = 'TR';
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ana = widget.ana;
    final sirket = ana.ulkeSirketi(_secili) ?? ana;
    final kod = identical(sirket, ana) ? ana.ulke : _secili;
    // Ekran bu ülkenin illeri, haritası ve para birimiyle çizilir.
    ulkeBaglami = kod;
    return UlkeKapsami(
      ana: ana,
      secili: kod,
      sec: (k) => setState(() => _secili = k),
      child: AnaEkran(
        key: ObjectKey(sirket),
        oyun: sirket,
        onSifirla: widget.onSifirla,
        onYeniSehir: identical(sirket, ana) ? widget.onYeniSehir : null,
      ),
    );
  }
}

/// Üst bardaki bayrak düğmesi: dokununca ülkeler açılır.
class UlkeDugmesi extends StatelessWidget {
  const UlkeDugmesi({super.key});

  @override
  Widget build(BuildContext context) {
    final k = UlkeKapsami.of(context);
    if (k == null) return const SizedBox.shrink();
    final u = pazarUlkesi(k.secili);
    return Semantics(
      button: true,
      label: 'Ülke: ${u.ad}. Ülkeleri aç.',
      child: InkWell(
        key: const ValueKey('ulkeDugmesi'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => ulkelerSayfasi(context, k),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Bayrak(u.kod, en: 24),
            const SizedBox(width: 2),
            const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 18),
          ]),
        ),
      ),
    );
  }
}

/// Ülkelerim: açık ülkeler arasında geçiş, kilitli ülkeyi açma, para transferi.
Future<void> ulkelerSayfasi(BuildContext context, UlkeKapsami k) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: zemin,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => _UlkelerSayfasi(k),
    );

class _UlkelerSayfasi extends StatefulWidget {
  final UlkeKapsami k;
  const _UlkelerSayfasi(this.k);

  @override
  State<_UlkelerSayfasi> createState() => _UlkelerSayfasiState();
}

class _UlkelerSayfasiState extends State<_UlkelerSayfasi> {
  @override
  Widget build(BuildContext context) {
    final ana = widget.k.ana;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: cizgi, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Text('Ülkelerim', style: baslikStili.copyWith(fontSize: 20)),
          const SizedBox(height: 2),
          Text('Bir ülkeye dokun: ekran o ülkedeki şirketine geçer.', style: bilgiStili),
          const SizedBox(height: 14),
          for (final u in pazarUlkeleri) _satir(context, ana, u),
          if (ana.yanSirketler.isNotEmpty) ...[
            const SizedBox(height: 6),
            OyunButonu(
              key: const ValueKey('paraTransferi'),
              renk: mavi,
              ikon: Icons.currency_exchange_rounded,
              onTap: () async {
                await paraTransferiFormu(context, ana);
                if (mounted) setState(() {});
              },
              child: const Text('ÜLKELER ARASI PARA TRANSFERİ'),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _satir(BuildContext context, Oyun ana, PazarUlkesi u) {
    final sirket = ana.ulkeSirketi(u.kod);
    final secili = widget.k.secili == u.kod;
    final engel = sirket == null ? ana.ulkeAcmaEngeli(u) : null;
    String ozet() => ulkedeCalis(u.kod, () => '${sirket!.subeler.length} işletme • kasa ${tl(sirket.para)} • değer ${tl(sirket.deger)}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: kart,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: ValueKey('ulke_${u.kod}'),
          borderRadius: BorderRadius.circular(18),
          onTap: sirket == null
              ? null
              : () {
                  Navigator.pop(context);
                  widget.k.sec(u.kod);
                },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: secili ? altin : cizgi, width: secili ? 2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Bayrak(u.kod, en: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.ad, style: baslikStili.copyWith(fontSize: 16)),
                    Text(
                        sirket != null
                            ? ozet()
                            : 'Vergi %${(u.vergi * 100).round()} • para birimi ${u.paraSimgesi} • kira ve maaş yüksek',
                        style: bilgiStili.copyWith(fontSize: 11.5)),
                  ]),
                ),
                if (secili)
                  const Cip('EKRANDA', renk: altin)
                else if (sirket != null)
                  const Icon(Icons.chevron_right_rounded, color: soluk)
                else
                  const Icon(Icons.lock_outline_rounded, color: soluk),
              ]),
              if (sirket == null) ...[
                const SizedBox(height: 10),
                Text(engel ?? 'Açılış bedeli ${tl(u.bedel)}. Bunun ${tl(u.bedel * 0.25)} kadarı yeni şirkete sermaye olur.',
                    style: TextStyle(color: engel == null ? yesil : kirmizi, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                OyunButonu(
                  key: ValueKey('ulkeAc_${u.kod}'),
                  renk: engel == null ? yesil : const Color(0xFF8A94A6),
                  yukseklik: 46,
                  onTap: engel == null
                      ? () async {
                          final ok = await ulkeAcmaFormu(context, ana, u);
                          if (ok && context.mounted) {
                            Navigator.pop(context);
                            widget.k.sec(u.kod);
                          }
                        }
                      : null,
                  child: Text('${u.ad.toUpperCase()}\'YI AÇ • ${tl(u.bedel)}'),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Ülkeyi açma: ilk dükkanın şehrini ve işini seçer. Açıldıysa true.
Future<bool> ulkeAcmaFormu(BuildContext context, Oyun ana, PazarUlkesi u) async {
  final sonuc = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: zemin,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => _UlkeAcma(ana, u),
  );
  return sonuc == true;
}

class _UlkeAcma extends StatefulWidget {
  final Oyun ana;
  final PazarUlkesi u;
  const _UlkeAcma(this.ana, this.u);

  @override
  State<_UlkeAcma> createState() => _UlkeAcmaState();
}

class _UlkeAcmaState extends State<_UlkeAcma> {
  int _il = 103;
  late Meslek _meslek = widget.ana.sube.meslek.kademe == 0 ? widget.ana.sube.meslek : tumMeslekler.firstWhere((m) => m.kademe == 0);

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final bolgeler = [for (final il in almanyaIlleri) il]..sort((a, b) => b.veri.nufusBin.compareTo(a.veri.nufusBin));
    final meslekler = tumMeslekler.where((m) => m.kademe == 0).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (c, kaydir) => ListView(controller: kaydir, padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Row(children: [Bayrak(u.kod, en: 30), const SizedBox(width: 10), Expanded(child: Text('${u.ad}\'da şirket kur', style: baslikStili.copyWith(fontSize: 19)))]),
        const SizedBox(height: 4),
        Text('İlk dükkanın açılışla birlikte kurulur. ${u.ad}\'da kira, maaş ve rekabet Türkiye\'den yüksek; kâr vergisi %${(u.vergi * 100).round()}.',
            style: bilgiStili),
        const SizedBox(height: 14),
        const Bolum('Şehir'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final il in bolgeler)
            ChoiceChip(
              key: ValueKey('sehir_${il.plaka}'),
              label: Text(il.ad),
              selected: _il == il.plaka,
              onSelected: (_) => setState(() => _il = il.plaka),
            ),
        ]),
        const SizedBox(height: 8),
        _sehirOzeti(ilBul(_il)),
        const SizedBox(height: 14),
        const Bolum('İlk işletme'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in meslekler)
            ChoiceChip(
              label: Text('${m.ikon} ${m.ad}'),
              selected: _meslek.ad == m.ad,
              onSelected: (_) => setState(() => _meslek = m),
            ),
        ]),
        const SizedBox(height: 18),
        OyunButonu(
          key: const ValueKey('ulkeAcOnay'),
          renk: yesil,
          onTap: () {
            final ok = widget.ana.ulkeAc(u, _meslek, ilBul(_il));
            Navigator.pop(context, ok);
          },
          child: Text('KUR VE AÇ • ${tl(u.bedel)}'),
        ),
      ]),
    );
  }

  Widget _sehirOzeti(Il il) {
    final v = il.veri;
    return Kutu(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(child: _kucuk('Nüfus', '${(v.nufusBin / 1000).toStringAsFixed(1).replaceAll('.', ',')} Mn')),
        Expanded(child: _kucuk('Müşteri', '×${v.musteri.toStringAsFixed(2).replaceAll('.', ',')}')),
        Expanded(child: _kucuk('Kira', '×${v.kira.toStringAsFixed(1).replaceAll('.', ',')}')),
        Expanded(child: _kucuk('Rekabet', '${v.rekabet}')),
      ]),
    );
  }

  Widget _kucuk(String a, String d) => Column(children: [
        Text(a, style: bilgiStili.copyWith(fontSize: 11)),
        Text(d, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ]);
}

/// Ülkeler arası para transferi: kaynak, hedef ve kaydırıcıyla tutar.
Future<void> paraTransferiFormu(BuildContext context, Oyun ana) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: zemin,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => _Transfer(ana),
    );

class _Transfer extends StatefulWidget {
  final Oyun ana;
  const _Transfer(this.ana);

  @override
  State<_Transfer> createState() => _TransferState();
}

class _TransferState extends State<_Transfer> {
  late String _kaynak = widget.ana.ulke, _hedef = widget.ana.yanSirketler.keys.first;
  double _oran = 0.25;
  String? _mesaj;

  String _para(String kod, double tlTutar) => ulkedeCalis(kod, () => tl(tlTutar));

  @override
  Widget build(BuildContext context) {
    final ana = widget.ana;
    final kasa = ana.ulkeSirketi(_kaynak)!.para;
    final tutar = (kasa * _oran).clamp(0.0, double.infinity).floorToDouble();
    final masraf = ana.transferMasrafi(_kaynak, _hedef, tutar);
    final ulkeler = ana.acikUlkeler;
    Widget secici(String baslik, String deger, ValueChanged<String> sec) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(baslik, style: bilgiStili.copyWith(fontSize: 11.5)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [
              for (final k in ulkeler)
                ChoiceChip(avatar: Bayrak(k, en: 20), label: Text(pazarUlkesi(k).ad), selected: deger == k, onSelected: (_) => sec(k)),
            ]),
          ]),
        );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Para transferi', style: baslikStili.copyWith(fontSize: 19)),
          const SizedBox(height: 4),
          Text('Şirketlerin arasında para gönder. Yabancı ülkeye ya da yabancı ülkeden gönderimde banka ve kur masrafı alınır.', style: bilgiStili),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            secici('Nereden', _kaynak, (k) => setState(() {
                  _kaynak = k;
                  if (_hedef == k) _hedef = ulkeler.firstWhere((x) => x != k);
                })),
            const Padding(padding: EdgeInsets.only(top: 26), child: Icon(Icons.arrow_forward_rounded, color: soluk)),
            const SizedBox(width: 8),
            secici('Nereye', _hedef, (k) => setState(() {
                  _hedef = k;
                  if (_kaynak == k) _kaynak = ulkeler.firstWhere((x) => x != k);
                })),
          ]),
          const SizedBox(height: 14),
          Text('Kasada ${_para(_kaynak, kasa)}', style: bilgiStili),
          Slider(value: _oran, divisions: 20, label: '%${(_oran * 100).round()}', onChanged: (v) => setState(() => _oran = v)),
          Kutu(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              _satir('Gönderilen', _para(_kaynak, tutar)),
              _satir('Masraf', _para(_kaynak, masraf)),
              const Divider(height: 14),
              _satir('Varan', _para(_hedef, tutar - masraf), kalin: true),
            ]),
          ),
          if (_mesaj != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_mesaj!, style: const TextStyle(color: kirmizi))),
          const SizedBox(height: 12),
          OyunButonu(
            key: const ValueKey('transferOnay'),
            renk: mavi,
            onTap: tutar <= 0
                ? null
                : () {
                    final hata = ana.paraGonder(_kaynak, _hedef, tutar);
                    if (hata == null) {
                      Navigator.pop(context);
                    } else {
                      setState(() => _mesaj = hata);
                    }
                  },
            child: const Text('GÖNDER'),
          ),
        ]),
      ),
    );
  }

  Widget _satir(String a, String d, {bool kalin = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontWeight: kalin ? FontWeight.w800 : FontWeight.w500))),
          Text(d, style: TextStyle(fontWeight: kalin ? FontWeight.w800 : FontWeight.w600, fontFeatures: rakam)),
        ]),
      );
}
