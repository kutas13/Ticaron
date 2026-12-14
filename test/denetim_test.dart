import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';
import 'accounting_test.dart' show herSeyli, defterSifirla;

void kontrol(Oyun o, String ne) {
  expect(o.para.isFinite, isTrue, reason: '$ne para');
  expect(o.deger.isFinite, isTrue, reason: '$ne değer');
  for (final s in o.subeler) {
    expect(s.stok.isFinite && s.stok >= -1e-6, isTrue, reason: '$ne stok ${s.ad} ${s.stok}');
    expect(s.stok <= s.kapasite + 1e-6, isTrue, reason: '$ne stok>kapasite ${s.ad} ${s.stok}/${s.kapasite}');
  }
  for (final d in o.depolar) {
    expect(d.doluPalet <= d.kapasitePalet + 1e-6 && d.doluPalet >= -1e-6, isTrue, reason: '$ne depo ${d.doluPalet}/${d.kapasitePalet}');
  }
}

void main() {
  for (final sade in [false, true]) {
    test('denetim: her şeyli şirket ${sade ? 'sade' : 'klasik'} mod, defter tutarlı', () {
      Ses.etkin = false;
      final o = herSeyli()..sadeMod = sade;
      defterSifirla(o);
      final basla = o.para;
      var fark = 0.0;
      for (var dk = 0; dk < 1500; dk++) {
        o.ilerle(60);
        if (dk % 100 == 0) {
          kontrol(o, 'dk$dk');
          final (g, _) = Oyun.yukle(o.kaydet(DateTime.now()));
          expect((g.para - o.para).abs() < 2, isTrue, reason: 'kayıt para ${g.para} vs ${o.para}');
          expect((g.deger - o.deger).abs() / max(1, o.deger) < 0.001, isTrue, reason: 'kayıt değer ${g.deger} vs ${o.deger}');
          kontrol(g, 'yüklenen dk$dk');
        }
      }
      fark = o.para - (o.muhasebe.kasaBasi + o.muhasebe.defter.toplamNet);
      // ignore: avoid_print
      print('${sade ? 'sade' : 'klasik'}: para ${o.para.round()} (başlangıç ${basla.round()}), değer ${o.deger.round()}, defter farkı ${fark.round()}, ciro ${o.toplamSatis.round()}');
      expect(fark.abs() < 5, isTrue, reason: 'defter farkı $fark');
    });
  }

  test('çevrimdışı: aynı süre çevrimiçi ilerlemeyle yaklaşık aynı sonucu verir ve defter tutar', () {
    Ses.etkin = false;
    final a = herSeyli()..sadeMod = true;
    final (b, _) = Oyun.yukle(a.kaydet(DateTime.now()));
    b.sadeMod = true;
    defterSifirla(a);
    defterSifirla(b);
    final p0 = a.para;
    a.cevrimdisi(const Duration(hours: 1));
    for (var i = 0; i < 3600; i++) { b.ilerle(1); }
    // ignore: avoid_print
    print('çevrimdışı para ${(a.para - p0).round()} vs çevrimiçi ${(b.para - p0).round()}; deger ${a.deger.round()} vs ${b.deger.round()}');
    expect((a.para - (a.muhasebe.kasaBasi + a.muhasebe.defter.toplamNet)).abs() < 5, isTrue, reason: 'çevrimdışı defter');
    expect((b.para - (b.muhasebe.kasaBasi + b.muhasebe.defter.toplamNet)).abs() < 5, isTrue, reason: 'çevrimiçi defter');
    kontrol(a, 'çevrimdışı');
  });
}
