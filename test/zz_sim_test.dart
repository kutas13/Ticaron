import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

String mn(double v) => (v / 1000).round().toString();

/// Basit oyuncu: parası yetince yükseltir ya da yeni şube açar; dakikada bir bakar.
void kos(String meslek, int il, int tohum, int dakika) {
  final o = Oyun.yeni('S', 0, meslekBul(meslek), ilBul(il), 'Zincir', rastgele: Random(tohum))..sadeMod = true;
  final olay = <String>[];
  var acma = 0.0, yuk = 0.0;
  void rapor(String s) => print('SIM $meslek/$il $s');
  rapor('basla para=${mn(o.para)} sube2=${mn(o.subeUcreti(ilBul(il), meslekBul(meslek)))} yukselt=${mn(o.yukseltmeUcreti(o.sube))} net=${mn(o.subeAylikKar(o.sube))} kira=${mn(o.aylikKira(o.sube))} fat=${mn(o.aylikFatura(o.sube))}');
  for (var dk = 1; dk <= dakika; dk++) {
    for (var i = 0; i < 60; i++) {
      o.ilerle(1);
    }
    final m = meslekBul(meslek);
    final su = o.subeUcreti(ilBul(il), m);
    if (o.subeler.length < 8 && o.para > su * 1.1) {
      if (o.subeAc(m, ilBul(il))) {
        acma += su;
        olay.add('dk$dk:sube${o.subeler.length}');
      }
    } else {
      for (final s in o.subeler) {
        final u = o.yukseltmeUcreti(s);
        if (s.seviye < 4 && s.yukseltmeKalan <= 0 && o.para > u * 1.2 && u < su * 0.5 && o.yukselt(s)) {
          yuk += u;
          olay.add('dk$dk:sv${s.seviye + 1}');
          break;
        }
      }
    }
    if (dk % 30 == 0 && (dk <= 120 || dk % 120 == 0)) {
      final h = o.subeler.map((s) => s.hesaplar.length > 1 ? s.hesaplar[s.hesaplar.length - 2] : s.buAy);
      double t(double Function(AyHesabi) f) => h.fold(0.0, (a, x) => a + f(x));
      final mz = o.merkez.length > 1 ? o.merkez[o.merkez.length - 2] : o.merkez.last;
      rapor('dk$dk sube=${o.subeler.length} para=${mn(o.para)} deger=${mn(o.deger)} ciro=${mn(t((x) => x.gelir))} smm=${mn(t((x) => x.smm))} kira=${mn(t((x) => x.kira))} fat=${mn(t((x) => x.fatura))} maas=${mn(t((x) => x.maas))} vergi=${mn(mz.vergi)} mzfaiz=${mn(mz.faiz)} stok%=${(o.sube.stok * 100 / o.sube.kapasite).round()} memnun=${o.sube.memnuniyet.toStringAsFixed(1)}');
    }
  }
  rapor('olaylar ${olay.join(' ')}');
}

void main() {
  setUp(() => Ses.etkin = false);
  test('sim', () {
    for (final (m, il) in [('Bakkal', 34), ('Berber', 6), ('Kurye', 34), ('Simitçi', 3), ('Çiftçi', 42)]) {
      kos(m, il, 3, 600);
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
