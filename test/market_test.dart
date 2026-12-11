import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(7));

void main() {
  setUp(() => Ses.etkin = false);

  test('varsayılan hassasiyette istek eski formülle aynı', () {
    for (final c in [0.7, 0.9, 1.0, 1.2, 1.4, 1.5]) {
      final eski = c <= 1 ? 1 + (1 - c) * 1.2 : max(0.06, pow(max(0.0, (1.6 - c) / 0.6), 1.5).toDouble());
      expect(istek(c), closeTo(eski, 1e-12));
    }
  });

  test('temel ihtiyaç lüksten daha az fiyat hassasıdır', () {
    expect(fiyatHassasiyeti(meslekBul('Fırın'), 0), lessThan(fiyatHassasiyeti(meslekBul('Kuyumcu'), 0)));
    expect(istek(1.3, 0.7), greaterThan(istek(1.3, 1.4)));
    expect(istek(0.8, 1.4), greaterThan(istek(0.8, 0.7)));
    for (final m in tumMeslekler) {
      for (var i = 0; i < urunleri(m).length; i++) {
        expect(fiyatHassasiyeti(m, i), inInclusiveRange(0.5, 1.8));
      }
    }
  });

  test('talep artınca ya da arz azalınca fiyat yükselir', () {
    final r = Random(1);
    final p = UrunPiyasasi(1, 1, 1);
    for (var i = 0; i < 30; i++) {
      p.gunGecti(r, talepHedefi: 1.5, arzHedefi: 1.0);
    }
    expect(p.fiyat, greaterThan(1.1));
    final q = UrunPiyasasi(1, 1, 1);
    for (var i = 0; i < 30; i++) {
      q.gunGecti(r, talepHedefi: 1.0, arzHedefi: 0.7);
    }
    expect(q.fiyat, greaterThan(1.05));
    expect(q.alisCarpani, greaterThan(1.1), reason: 'arz azalınca toptan mal da pahalanır');
  });

  test('şehir farkı: büyükşehir pahalı, üretim bölgesi ucuz', () {
    final m = meslekBul('Fırın');
    expect(ilFiyatFarki(ilBul(34), m), greaterThan(ilFiyatFarki(ilBul(2), m)));
    expect(ilFiyatFarki(ilBul(42), m), lessThan(kademeFiyatFarki[1]), reason: 'Konya un üretim bölgesi');
  });

  test('piyasa fiyatı yükselince ürün ve satış fiyatı yükselir', () {
    final o = yeni();
    final s = o.sube, m = s.meslek;
    final p = o.urunPazari(m, 0);
    final once = o.urunPiyasaFiyati(s, 0), onceSatis = o.satisFiyati(s);
    p.fiyat *= 1.2;
    expect(o.urunPiyasaFiyati(s, 0), closeTo(once * 1.2, 1e-6));
    expect(o.satisFiyati(s), greaterThan(onceSatis));
  });

  test('piyasa sınırlar içinde kalır, geçmiş 90 günü aşmaz, kayıttan geri gelir', () {
    final o = yeni();
    for (var g = 0; g < 200; g++) {
      o.ilerle(gunSuresi);
    }
    final m = o.sube.meslek;
    for (var i = 0; i < urunleri(m).length; i++) {
      final p = o.urunPazari(m, i);
      expect(p.fiyat, inInclusiveRange(0.7, 1.45));
      expect(p.gecmis.length, lessThanOrEqualTo(90));
      expect(p.gecmis.length, greaterThan(30));
    }
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    final a = o.urunPazari(m, 0), b = geri.urunPazari(m, 0);
    expect(b.gecmis.length, a.gecmis.length);
    expect(b.fiyat, closeTo(a.fiyat, 0.002));
    expect(b.gecmis.last, closeTo(a.gecmis.last, 0.002));
    expect(geri.sube.gunSatis.length, o.sube.gunSatis.length);
  });

  test('ürün piyasası olmayan eski kayıt açılır ve piyasa kendiliğinden başlar', () {
    final o = yeni()..ilerle(gunSuresi * 3);
    final j = (jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>)..remove('urunP');
    final (geri, _) = Oyun.yukle(jsonEncode(j));
    expect(geri.urunPiyasalari, isEmpty);
    geri.ilerle(gunSuresi * 2);
    expect(geri.urunPiyasalari, isNotEmpty);
  });

  test('satılan ürünler gün sonunda şubenin ürün satışına yazılır', () {
    final o = yeni();
    o.sube.stok = 5000;
    o.ilerle(gunSuresi * 2);
    final toplam = o.sube.gunSatis.values.fold(0.0, (t, x) => t + x);
    expect(toplam, greaterThan(0));
    expect(o.sube.gunSatis.keys.every(o.sube.raftakiler.contains), isTrue);
  });

  test('tavan fiyatta lüks ürün satışı temel ihtiyaçtan daha çok düşer', () {
    double kalan(String meslek) {
      final o = Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(34), 'Deneme', rastgele: Random(1));
      final s = o.sube;
      for (final i in s.raftakiler) {
        o.urunFiyatAyarla(s, i, tavanCarpan);
      }
      return o.fiyatEtkisi(s);
    }

    expect(kalan('Fırın'), greaterThan(kalan('Kuyumcu')));
  });
}
