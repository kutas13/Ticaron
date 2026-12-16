// Kişisel servet ekranı: ülkeye göre ev, araba, yat ve uçak ilanları; sahip olunanlar ve satış.
import 'package:flutter/material.dart';

import 'bayrak.dart';
import 'data.dart';
import 'game.dart';
import 'parts.dart';
import 'servet.dart';
import 'theme.dart';
import 'ulke.dart';

IconData servetIkonu(ServetTuru t) => switch (t) {
      ServetTuru.ev => Icons.villa_rounded,
      ServetTuru.araba => Icons.directions_car_filled_rounded,
      ServetTuru.yat => Icons.sailing_rounded,
      ServetTuru.ucak => Icons.flight_rounded,
    };

class ServetSayfasi extends StatefulWidget {
  final Oyun ana;
  const ServetSayfasi(this.ana, {super.key});

  @override
  State<ServetSayfasi> createState() => _ServetSayfasiState();
}

class _ServetSayfasiState extends State<ServetSayfasi> {
  late String _ulke = ulkeBaglami;
  ServetTuru? _tur;

  Oyun get ana => widget.ana;

  String _para(String ulke, double tlTutar) => ulkedeCalis(ulke, () => tl(tlTutar));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ana,
        builder: (context, _) {
          final ilanlar = servetKatalogu.where((u) => u.ulke == _ulke && (_tur == null || u.tur == _tur)).toList();
          final acik = ana.ulkeAcik(_ulke);
          return Scaffold(
            backgroundColor: zemin,
            appBar: AppBar(
              title: const Text('Kişisel servet', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              backgroundColor: kontur,
              foregroundColor: Colors.white,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
              _ozet(),
              if (ana.servet.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Bolum('Varlıklarım'),
                for (final v in ana.servet) _sahipSatiri(v),
              ],
              const SizedBox(height: 16),
              const Bolum('İlanlar'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final u in pazarUlkeleri)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: ValueKey('servetUlke_${u.kod}'),
                        avatar: Bayrak(u.kod, en: 20),
                        label: Text(u.ad),
                        selected: _ulke == u.kod,
                        onSelected: (_) => setState(() => _ulke = u.kod),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: const Text('Hepsi'), selected: _tur == null, onSelected: (_) => setState(() => _tur = null)),
                  ),
                  for (final t in ServetTuru.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(servetIkonu(t), size: 18),
                        label: Text(servetTuruAdi(t)),
                        selected: _tur == t,
                        onSelected: (_) => setState(() => _tur = t),
                      ),
                    ),
                ]),
              ),
              if (!acik)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('${pazarUlkesi(_ulke).ad}\'da alım yapmak için önce orada şirket kurmalısın (üstteki bayrak düğmesi).',
                      style: const TextStyle(color: kirmizi, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 10),
              for (final u in ilanlar) _ilan(u),
            ]),
          );
        },
      );

  Widget _ozet() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF1B2A5C), Color(0xFF0B1230)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: kartGolgesi,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('KİŞİSEL SERVET', style: TextStyle(color: Color(0xFF9FB0CC), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(_para('TR', ana.servetDegeri), style: const TextStyle(color: altinAcik, fontSize: 30, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Toplam (şirketler + servet): ${_para('TR', ana.toplamServet)}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          const SizedBox(height: 4),
          const Text('Evler değer kazanır; araba, yat ve uçak zamanla değer kaybeder.', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
        ]),
      );

  Widget _resim(ServetUrunu u, {double yukseklik = 150}) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: SizedBox(
          height: yukseklik,
          width: double.infinity,
          child: Image.asset(
            u.resim,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: switch (u.tur) {
                    ServetTuru.ev => const [Color(0xFF3B6E8F), Color(0xFF1C3550)],
                    ServetTuru.araba => const [Color(0xFF5B5F73), Color(0xFF20232E)],
                    ServetTuru.yat => const [Color(0xFF1F7FA6), Color(0xFF0D3A5C)],
                    ServetTuru.ucak => const [Color(0xFF6D8BB8), Color(0xFF2A3D66)],
                  },
                ),
              ),
              child: Center(child: Icon(servetIkonu(u.tur), size: 64, color: Colors.white.withValues(alpha: 0.85))),
            ),
          ),
        ),
      );

  /// Fotoğraf üstündeki okunaklı etiket.
  Widget _etiket(String yazi, IconData? ikon, Color zemin, {String? bayrak}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: zemin, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (bayrak != null) ...[Bayrak(bayrak, en: 18), const SizedBox(width: 6)],
          if (ikon != null) ...[Icon(ikon, size: 15, color: Colors.white), const SizedBox(width: 5)],
          Text(yazi, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _ilan(ServetUrunu u) {
    final engel = ana.servetAlmaEngeli(u);
    final sayi = ana.servet.where((v) => v.id == u.id).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(color: kart, borderRadius: BorderRadius.circular(18), border: Border.all(color: cizgi), boxShadow: kartGolgesi),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(children: [
            _resim(u),
            Positioned(left: 10, top: 10, child: _etiket(servetTuruAdi(u.tur), servetIkonu(u.tur), const Color(0xCC0B1230))),
            Positioned(right: 10, top: 10, child: _etiket(pazarUlkesi(u.ulke).ad, null, const Color(0xCC0B1230), bayrak: u.ulke)),
            if (sayi > 0) Positioned(right: 10, bottom: 10, child: _etiket('Sende $sayi', Icons.check_circle_rounded, yesil)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(u.ad, style: baslikStili.copyWith(fontSize: 16))),
                Text(_para(u.ulke, ana.servetFiyati(u)), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: rakam)),
              ]),
              Text(u.aciklama, style: bilgiStili),
              const SizedBox(height: 10),
              OyunButonu(
                key: ValueKey('servetAl_${u.id}'),
                yukseklik: 44,
                renk: engel == null ? yesil : const Color(0xFF8A94A6),
                onTap: engel == null ? () => ana.servetAl(u) : null,
                child: Text(engel == null ? 'SATIN AL' : engel, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _sahipSatiri(ServetVarligi v) {
    final u = v.urun!;
    final deger = v.deger(ana.bugun);
    final fark = deger - v.alis;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Kutu(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(children: [
          Simge(servetIkonu(u.tur), renk: altin, boyut: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Bayrak(u.ulke, en: 16),
                const SizedBox(width: 6),
                Expanded(child: Text(u.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: baslikStili.copyWith(fontSize: 14))),
              ]),
              Text('Değer ${_para(u.ulke, deger)} (${fark >= 0 ? '+' : '-'}${_para(u.ulke, fark.abs())})',
                  style: bilgiStili.copyWith(fontSize: 11.5, color: fark >= 0 ? yesil : kirmizi)),
            ]),
          ),
          TextButton(
            onPressed: () async {
              final evet = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text('${u.ad} satılsın mı?'),
                  content: Text('${pazarUlkesi(u.ulke).ad} kasana ${_para(u.ulke, ana.servetSatisBedeli(v))} geçer (komisyon %${(servetSatisKesintisi * 100).round()}).'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sat')),
                  ],
                ),
              );
              if (evet == true) ana.servetSat(v);
            },
            child: const Text('SAT'),
          ),
        ]),
      ),
    );
  }
}
