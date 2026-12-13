// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void rapor(String ad, Oyun o) {
  String f(double v) => v.round().toString();
  print('TESHIS $ad | ay ${o.ay} para ${f(o.para)} deger ${f(o.deger)} stok ${f(o.stokDegeri)} yatirim ${f(o.yatirimToplami)} borc ${f(o.banka.toplamBorc + o.ticariBorcToplam)} endeks ${o.endeks.toStringAsFixed(3)} tahminiKar ${f(o.aylikKar)}');
  for (final s in o.subeler) {
    print('TESHIS $ad |  ${s.meslekAdi} sv${s.seviye} stok ${f(s.stok.toDouble())}/${f(s.kapasite.toDouble())} kar ${f(o.subeAylikKar(s))} kira ${f(o.aylikKira(s))} fatura ${f(o.aylikFatura(s))} maas ${f(o.aylikMaas(s))} hiz ${o.satisHizi(s).toStringAsFixed(3)} fiyat ${f(o.netFiyat(s))} maliyet ${f(o.tahminiMaliyet(s))} memnun ${s.memnuniyet.toStringAsFixed(2)}');
  }
}

void calistir(String ad, Oyun o) {
  rapor('$ad basta', o);
  final defter = NakitDefteri();
  var onceki = o.ay;
  for (var saat = 1; saat <= 4; saat++) {
    for (var i = 0; i < 3600; i++) {
      o.ilerle(1);
      if (o.ay != onceki) {
        onceki = o.ay;
        defter.ekle(o.muhasebe.aylar.last.nakit);
      }
    }
    rapor('$ad saat$saat', o);
  }
  for (final k in defter.kalemler) {
    print('TESHIS $ad | nakit $k ${defter.net(k).round()}');
  }
}

void main() {
  setUp(() => Ses.etkin = false);
  for (final tohum in [1, 2]) {
    test('teshis $tohum', () {
      Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Test', rastgele: Random(tohum))..sadeMod = true;
      calistir('tek$tohum', yeni());
      final o = yeni();
      o.para = 1e9;
      o.enYuksekDeger = 5e7;
      for (final m in ['Berber', 'Market']) {
        print('TESHIS ac $m ${o.subeAc(meslekBul(m), ilBul(34), yeniZincir: 'T $m')}');
      }
      for (final s in o.subeler) {
        o.yukselt(s);
      }
      o.ilerle(700);
      o.yildiz = 1;
      o.para = 300000;
      calistir('uc$tohum', o);
    });
  }
}
