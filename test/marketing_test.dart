// G12: pazarlama ve kampanyalar. Ağ yok; her şey oyun içi hesap.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/marketing.dart';
import 'package:ticaron/sound.dart';

Oyun yeni() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
  o
    ..para = 1e8
    ..enYuksekDeger = 1e8;
  return o;
}

void gun(Oyun o, [int n = 1]) => o.ilerle(gunSuresi * n);

void main() {
  setUp(() => Ses.etkin = false);

  test('14 kampanya türü: maliyet, erişim ve etki farklı', () {
    expect(KampanyaTuru.values.length, 14);
    expect({for (final t in KampanyaTuru.values) t.bilgi.musteri}.length, greaterThan(9));
    expect({for (final t in KampanyaTuru.values) t.bilgi.enAzGunluk}.length, greaterThan(6));
    expect(KampanyaTuru.televizyon.bilgi.yerel, isFalse, reason: 'TV yalnız Türkiye geneli');
    expect(KampanyaTuru.bolgesel.bilgi.ulusal, isFalse, reason: 'bölgesel yalnız il');
    for (final t in KampanyaTuru.values) {
      expect(t.bilgi.enCokGun, greaterThan(t.bilgi.enAzGun));
    }
  });

  test('azalan getiri: bütçeyi ikiye katlamak etkiyi ikiye katlamaz', () {
    final b = KampanyaTuru.sosyalMedya.bilgi;
    final g1 = kampanyaGucu(1000, 25000, b), g2 = kampanyaGucu(2000, 25000, b), g4 = kampanyaGucu(4000, 25000, b);
    expect(g1, greaterThan(0));
    expect(g2, greaterThan(g1));
    expect(g2 - g1, lessThan(g1));
    expect(g4 - g2, lessThan(g2 - g1));
    expect(kampanyaGucu(1e12, 25000, b), lessThanOrEqualTo(1));
    expect(kampanyaGucu(0, 25000, b), 0);
    expect(kampanyaGucu(double.nan, 25000, b), 0);
    // Birleşik etki doygunlaşır, eksiler -%30'da durur.
    expect(birlesikEtki([0.3, 0.3, 0.3, 0.3]), lessThan(0.8));
    expect(birlesikEtki([0.3, 0.3]), lessThan(0.6));
    expect(birlesikEtki([-0.5, -0.5]), -0.3);
  });

  test('kalite çarpanı: iyi hizmette pozitif, kötü hizmette negatif (ters tepme)', () {
    expect(kaliteCarpani(5), closeTo(1, 1e-9));
    expect(kaliteCarpani(3), closeTo(0.8, 1e-9));
    expect(kaliteCarpani(2.5), closeTo(0, 1e-9));
    expect(kaliteCarpani(1), lessThan(0));
    expect(yorgunlukCarpani(1), closeTo(0.3, 1e-9));
    expect(yorgunlukCarpani(0), 1);
  });

  test('yeni oyuncuda bütün çarpanlar tam 1 ve kampanya görünmez', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    expect(o.pazarlamaAcik, isFalse);
    gun(o, 2);
    expect(o.sube.kmpTalep, 1);
    expect(o.sube.kmpFiyat, 1);
    expect(o.pazarlama.bos, isTrue);
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya), isNotNull, reason: 'kilitli');
  });

  test('kampanya: talep artar, gider merkez reklam kalemine, para düşer; indirim fiyatı düşürür', () {
    final o = yeni();
    final s = o.sube;
    final t0 = o.talep(s), f0 = o.satisFiyati(s), p0 = o.para, r0 = o.merkez.last.reklam;
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34, gun: 5), isNull);
    final k = o.pazarlama.aktif.single;
    expect(o.talep(s), greaterThan(t0));
    expect(o.para, closeTo(p0 - k.gunluk, 1e-6));
    expect(o.merkez.last.reklam - r0, closeTo(k.gunluk / 1.2, 1e-6));
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34), isNotNull, reason: 'aynı kampanya ikinci kez');
    expect(o.pazarlamaBaslat(KampanyaTuru.yuzdeIndirim, plaka: 34, gun: 5), isNull);
    expect(o.satisFiyati(s), closeTo(f0 * 0.9, f0 * 1e-6));
    expect(o.pazarlamaBaslat(KampanyaTuru.televizyon, plaka: 34), isNotNull, reason: 'TV il hedefli olmaz');
    expect(o.pazarlamaBaslat(KampanyaTuru.bolgesel, plaka: 6), isNotNull, reason: 'Ankara\'da şube yok');
    expect(o.pazarlamaBaslat(KampanyaTuru.acilisIndirimi, plaka: 34), isNull, reason: 'yeni şube');
  });

  test('kötü hizmette kampanya ters teper: müşteri azalır, itibar düşer', () {
    final o = yeni();
    final s = o.sube..memnuniyet = 1.2;
    final t0 = o.talep(s);
    final i0 = o.pazarlama.itibar;
    expect(o.pazarlamaBaslat(KampanyaTuru.influencer, plaka: 34, gun: 5), isNull);
    expect(o.pazarlama.aktif.single.tersTepti, isTrue);
    expect(o.talep(s), lessThan(t0));
    expect(o.pazarlama.itibar, lessThan(i0));
    // İyi hizmette aynı kampanya itibarı artırır.
    final iyi = yeni();
    iyi.sube.memnuniyet = 4.8;
    final j0 = iyi.pazarlama.itibar;
    expect(iyi.pazarlamaBaslat(KampanyaTuru.influencer, plaka: 34, gun: 5), isNull);
    expect(iyi.pazarlama.itibar, greaterThan(j0));
    expect(iyi.talep(iyi.sube), greaterThan(o.talep(o.sube)));
  });

  test('tekrar yorgunluğu: aynı türü üst üste kullanmak gücü düşürür', () {
    final o = yeni();
    o.sube.memnuniyet = 4.5;
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34, gun: 10), isNull);
    final ilk = o.pazarlama.aktif.single.guc;
    gun(o, 10);
    expect(o.pazarlama.aktif, isEmpty);
    expect(o.pazarlama.yorgun(KampanyaTuru.sosyalMedya), greaterThan(0.1));
    final y = o.pazarlama.yorgun(KampanyaTuru.sosyalMedya);
    final gunluk = o.pazarlama.gecmis.first.harcanan / 10;
    final olcek = o.pazarlamaOlcegi(o.pazarlamaSubeleri(KampanyaTuru.sosyalMedya, 34, -1));
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34, gun: 10, gunluk: gunluk), isNull);
    final guc = o.pazarlama.aktif.single.guc;
    expect(guc, closeTo(kampanyaGucu(gunluk, olcek, KampanyaTuru.sosyalMedya.bilgi) * yorgunlukCarpani(y), 1e-9));
    expect(guc, lessThan(kampanyaGucu(gunluk, olcek, KampanyaTuru.sosyalMedya.bilgi) * 0.95));
    expect(ilk, greaterThan(0));
  });

  test('bütçe yetmezse kampanya durur; para eksiye düşmez', () {
    final o = yeni();
    expect(o.pazarlamaBaslat(KampanyaTuru.internet, plaka: 34, gun: 20), isNull);
    final k = o.pazarlama.aktif.single;
    o
      ..sube.stok = 0
      ..para = k.gunluk * 0.5;
    gun(o);
    expect(o.pazarlama.aktif, isEmpty);
    expect(o.pazarlama.gecmis.first.neden, 'kasada bütçe yok');
    expect(o.para, greaterThanOrEqualTo(0));
    expect(k.harcanan, closeTo(k.gunluk, 1e-6), reason: 'yalnız ilk gün ödendi');
    o.para = 10;
    expect(o.pazarlamaBaslat(KampanyaTuru.internet, plaka: 34), isNotNull, reason: 'kasada ilk günün bütçesi yok');
    expect(o.para, 10);
  });

  test('ROI raporu: ek ciro/kâr ve indirim maliyeti biriktirilir, formül tutarlı, geçmiş sınırlı', () {
    final o = yeni();
    o.sube.memnuniyet = 4.5;
    expect(o.pazarlamaBaslat(KampanyaTuru.yuzdeIndirim, plaka: 34, gun: 3), isNull);
    gun(o, 2);
    final k = o.pazarlama.aktif.single;
    expect(k.gun, 3);
    expect(k.harcanan, closeTo(k.gunluk * 3, 1e-6));
    expect(k.ekCiro > 0 || o.kapasiteDolu(o.sube), isTrue);
    expect(k.indirimMaliyeti, greaterThanOrEqualTo(0));
    expect(k.roi, closeTo(kampanyaRoi(ekKar: k.ekKar, harcanan: k.harcanan, indirimMaliyeti: k.indirimMaliyeti), 1e-9));
    gun(o);
    expect(o.pazarlama.aktif, isEmpty);
    expect(o.pazarlama.gecmis.single.harcanan, closeTo(k.harcanan, 1e-6));
    expect(kampanyaRoi(ekKar: 300, harcanan: 100, indirimMaliyeti: 100), closeTo(0.5, 1e-9));
    expect(kampanyaRoi(ekKar: 0, harcanan: 0, indirimMaliyeti: 0), 0);
    for (var i = 0; i < 30; i++) {
      o.pazarlama.gecmiseEkle(KampanyaOzeti(KampanyaTuru.internet, 34, -1, 5, i, 100, 0, 200, 50, 'süre doldu'));
    }
    expect(o.pazarlama.gecmis.length, kampanyaGecmisSiniri);
  });

  test('bilinirlik il ve Türkiye geneli; eski reklam da iz bırakır; zamanla söner', () {
    final o = yeni();
    expect(o.turkiyeBilinirligi, 0);
    expect(o.pazarlamaBaslat(KampanyaTuru.billboard, plaka: 34, gun: 10), isNull);
    gun(o, 3);
    final ist = o.pazarlama.ilBilinirligi(34);
    expect(ist, greaterThan(0));
    expect(o.pazarlama.ilBilinirligi(6), 0);
    expect(o.turkiyeBilinirligi, greaterThan(0));
    expect(o.turkiyeBilinirligi, lessThan(ist));
    o.pazarlamaDurdur(o.pazarlama.aktif.single);
    gun(o, 20);
    expect(o.pazarlama.ilBilinirligi(34), lessThan(ist));
    final p = yeni();
    expect(p.reklamVer(p.sube, reklamlar.first), isTrue);
    expect(p.pazarlama.ilBilinirligi(34), greaterThan(0));
  });

  test('akıllı öneriler: en çok 3, tahminli, tek dokunuşla başlar', () {
    final o = yeni();
    final l = o.pazarlamaOnerileri();
    expect(l, isNotEmpty);
    expect(l.length, lessThanOrEqualTo(3));
    final x = l.first;
    expect(x.gunluk, greaterThanOrEqualTo(o.pazarlamaEnAz(x.tur)));
    expect(o.pazarlamaBaslat(x.tur, plaka: x.plaka, gunluk: x.gunluk, gun: x.gun), isNull);
    expect(o.pazarlamaOnerileri().any((y) => y.tur == x.tur && y.plaka == x.plaka), isFalse);
  });

  test('kayıt gidiş dönüşü, boyut sınırlı; eski kayıt açılır', () {
    final o = yeni();
    o.sube.memnuniyet = 4.5;
    expect(o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34, gun: 10), isNull);
    expect(o.pazarlamaBaslat(KampanyaTuru.sadakatKarti, gun: 30), isNull);
    gun(o, 2);
    for (var i = 0; i < 25; i++) {
      o.pazarlama.gecmiseEkle(KampanyaOzeti(KampanyaTuru.values[i % 14], 34, -1, 5, i, 1e6, 2e5, 3e6, 9e5, 'süre doldu'));
    }
    final kt = o.sube.kmpTalep, kf = o.sube.kmpFiyat;
    final veri = o.kaydet(DateTime(2026));
    final pzl = jsonEncode((jsonDecode(veri) as Map)['pzl']);
    expect(pzl.length, lessThan(4000));
    final (y, _) = Oyun.yukle(veri);
    expect(y.pazarlama.aktif.length, 2);
    expect(y.pazarlama.gecmis.length, kampanyaGecmisSiniri);
    expect(y.pazarlama.itibar, closeTo(o.pazarlama.itibar, 0.06));
    expect(y.pazarlama.sadakat, closeTo(o.pazarlama.sadakat, 0.06));
    expect(y.pazarlama.ilBilinirligi(34), closeTo(o.pazarlama.ilBilinirligi(34), 0.2));
    expect(y.sube.kmpTalep, closeTo(kt, 0.01));
    expect(y.sube.kmpFiyat, closeTo(kf, 1e-9));
    // Eski kayıt: anahtar yok → varsayılan, çarpan 1.
    final j = jsonDecode(veri) as Map<String, dynamic>..remove('pzl');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.pazarlama.bos, isTrue);
    expect(e.sube.kmpTalep, 1);
    // Bozuk girdi atlanır.
    final b = jsonDecode(veri) as Map<String, dynamic>;
    b['pzl'] = {
      'a': [
        [1, 99, 34],
        'x'
      ],
      'b': {'500': 3, '34': 'a'},
      'i': 'bozuk'
    };
    final (z, _) = Oyun.yukle(jsonEncode(b));
    expect(z.pazarlama.aktif, isEmpty);
    expect(z.pazarlama.bilinirlik, isEmpty);
    expect(z.pazarlama.itibar, 50);
  });

  test('çevrimdışı ilerleme: kampanya günleri işlenir, süresi dolunca biter', () {
    final o = yeni();
    expect(o.pazarlamaBaslat(KampanyaTuru.internet, plaka: 34, gun: 10), isNull);
    final k = o.pazarlama.aktif.single;
    o.cevrimdisi(const Duration(minutes: 20));
    expect(o.pazarlama.aktif, isEmpty);
    expect(o.pazarlama.gecmis.first.gun, 10);
    expect(o.pazarlama.gecmis.first.harcanan, closeTo(k.gunluk * 10, 1e-6));
    expect(o.para, greaterThan(0));
  });
}
