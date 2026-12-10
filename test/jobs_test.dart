import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun oyun(String meslek, {int il = 34, double para = 2e7}) =>
    Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(il), 'Deneme $meslek', rastgele: Random(7))..para = para;

/// Kayıt-yükleme gidiş dönüşü: mekanik durumu aynı kalır.
Oyun gidisDonus(Oyun o) {
  final (y, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
  for (var i = 0; i < o.subeler.length; i++) {
    expect(jsonEncode(y.subeler[i].mk?.toJson() ?? {}), jsonEncode(o.subeler[i].mk?.toJson() ?? {}), reason: o.subeler[i].meslekAdi);
  }
  return y;
}

void gunGecir(Oyun o, [int gun = 1]) => o.ilerle(gunSuresi * gun);

void saglam(Oyun o) {
  expect(o.para, greaterThanOrEqualTo(0));
  expect(o.para.isFinite && o.deger.isFinite, isTrue);
  for (final s in o.subeler) {
    expect(s.stok, greaterThanOrEqualTo(0));
    expect(s.urunStok.toplam, closeTo(s.stok, 1e-6));
  }
}

void main() {
  setUp(() => Ses.etkin = false);

  test('99 mesleğin her biri tam bir arketipe bağlı; 10-16 arketip var', () {
    final gorulen = <String>[];
    for (final e in arketipMeslekleri.entries) {
      gorulen.addAll(e.value.split(','));
    }
    expect(gorulen.length, 99);
    expect(gorulen.toSet().length, 99, reason: 'bir meslek iki arketipte');
    expect(gorulen.toSet(), tumMeslekler.map((m) => m.ad).toSet());
    for (final m in tumMeslekler) {
      expect(arketipAdi(m.ad), isNotNull, reason: m.ad);
    }
    expect(Arketip.values.length, inInclusiveRange(10, 16));
    expect(arketipMeslekleri.keys.toSet(), Arketip.values.toSet(), reason: 'boş arketip olmasın');
    // Görevde sayılan sektörler kendi arketipinde.
    expect(arketipi(meslekBul('Bakkal')), Arketip.market);
    expect(arketipi(meslekBul('Fırın')), Arketip.firin);
    expect(arketipi(meslekBul('Kebapçı')), Arketip.restoran);
    expect(arketipi(meslekBul('Oto galerici')), Arketip.galeri);
    expect(arketipi(meslekBul('Pansiyon')), Arketip.konaklama);
    expect(arketipi(meslekBul('Kuyumcu')), Arketip.kuyumcu);
    expect(arketipi(meslekBul('Mimar')), Arketip.insaat);
    expect(arketipi(meslekBul('Nakliyeci')), Arketip.lojistik);
    expect(arketipi(meslekBul('Tekstil atölyesi')), Arketip.atolye);
    expect(arketipi(meslekBul('Çiftçi')), Arketip.tarim);
    expect(arketipi(meslekBul('Akaryakıt istasyonu')), Arketip.akaryakit);
    expect(arketipi(meslekBul('Kuaför')), Arketip.randevu);
    expect(arketipi(meslekBul('Butik')), Arketip.eticaret);
    expect(arketipi(meslekBul('Seyahat acentesi')), Arketip.turizm);
    expect(arketipi(meslekBul('Yazılımcı')), Arketip.proje);
    expect(arketipi(meslekBul('Kreş')), Arketip.uyelik);
  });

  test('her meslek varsayılan durumla açılır, birkaç gün çalışır ve kaydedilir', () {
    for (final m in tumMeslekler) {
      final o = oyun(m.ad, para: 5e6);
      final s = o.sube;
      expect(o.mekanik(s).tip, arketipi(m), reason: m.ad);
      expect(o.mekanik(s).toJson(), isEmpty, reason: '${m.ad}: varsayılan durum kayıtta yer kaplamaz');
      gunGecir(o, 2);
      saglam(o);
      gidisDonus(o);
    }
  });

  test('eski kayıt (mk anahtarı yok) varsayılan mekanikle açılır', () {
    final o = oyun('Fırın');
    o.girdiAl(o.sube, 100, 5);
    o.uretimHedefi(o.sube, 40);
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
    for (final s in j['subeler'] as List) {
      (s as Map).remove('mk');
    }
    final (y, _) = Oyun.yukle(jsonEncode(j));
    final d = y.mekanik(y.sube) as FirinDurumu;
    expect(d.hedef, 0);
    expect(d.ana, 0);
    // Bozuk mk de çökertmez.
    (j['subeler'] as List).first['mk'] = {'g': 'bozuk', 'h': [1, 2]};
    final (z, _) = Oyun.yukle(jsonEncode(j));
    expect(z.mekanik(z.sube), isA<FirinDurumu>());
  });

  test('market: kampanya fiyatı düşürür müşteriyi artırır; raf genişletme kapasite verir', () {
    final o = oyun('Bakkal');
    final s = o.sube;
    final talep = o.talep(s), fiyat = o.satisFiyati(s), kap = s.kapasite;
    final p = o.para;
    expect(o.kampanyaBaslat(s, 0.2, 3), isTrue);
    expect(o.para, lessThan(p), reason: 'kampanya gideri');
    expect(s.buAy.reklam, greaterThan(0));
    expect(o.talep(s), greaterThan(talep * 1.4));
    expect(o.satisFiyati(s), closeTo(fiyat * 0.8, fiyat * 0.01));
    expect(o.kampanyaBaslat(s, 0.1, 3), isFalse, reason: 'aynı anda iki kampanya olmaz');
    gunGecir(o, 4);
    expect((o.mekanik(s) as MarketDurumu).kampanyaVar(o.bugun), isFalse);
    expect(s.mkFiyat, 1);
    expect(o.rafGenislet(s), isTrue);
    expect(s.kapasite, greaterThan(kap));
    gidisDonus(o);
    o.para = 10;
    expect(o.rafGenislet(s), isFalse, reason: 'para yetmez');
    expect(o.kampanyaBaslat(s, 0.1, 3), isFalse);
    saglam(o);
  });

  test('fırın: üretim girdiyle sınırlı, satılmayan ekmek bayatlar, para negatife düşmez', () {
    final o = oyun('Fırın');
    final s = o.sube;
    final d = o.mekanik(s) as FirinDurumu;
    expect(o.girdiAl(s, 30, 10), isTrue);
    expect(o.mekanikDegeri, greaterThan(0), reason: 'girdi stoğu şirket değerinde');
    o.uretimHedefi(s, 50);
    gunGecir(o);
    expect(d.dunUretim, closeTo(25, 1e-6), reason: '30 kg un 25 birim ekmek eder');
    expect(d.ana, closeTo(0, 1e-6));
    expect(o.gunlukUretim.values.fold(0.0, (t, x) => t + x), greaterThan(0), reason: 'üretim piyasa arzına girer');
    o.girdiAl(s, 600, 20);
    gunGecir(o);
    expect(d.dunFire, greaterThan(0), reason: 'dünkü ekmek bayatlar');
    final kalan = d.ana;
    o.para = 0;
    gunGecir(o);
    saglam(o);
    expect(d.ana, lessThanOrEqualTo(kalan));
    expect(o.girdiAl(s, 1e6, 0), isFalse);
    gidisDonus(o);
  });

  test('restoran: masa tek başına kapasite vermez, aşçıyla artar; aşçı maaşı ödenir', () {
    final o = oyun('Kebapçı');
    final s = o.sube;
    final k = s.hizmetKapasitesi;
    expect(o.masaEkle(s), isTrue);
    expect(o.masaEkle(s), isTrue);
    expect(o.masaEkle(s), isTrue);
    expect(s.hizmetKapasitesi, closeTo(k, 1e-9), reason: 'mutfak yetmiyor');
    expect(o.asciAl(s), isTrue);
    expect(s.hizmetKapasitesi, greaterThan(k * 1.4));
    final maas = s.buAy.maas;
    gunGecir(o);
    expect(s.buAy.maas, greaterThan(maas));
    o.porsiyonAyarla(s, true);
    expect(s.mkMemnuniyet, greaterThan(0));
    final (c, f) = o.tarifMaliyeti(s, 0);
    expect(c, greaterThan(0));
    expect(f, greaterThan(c));
    gidisDonus(o);
    saglam(o);
  });
}
