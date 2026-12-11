// G14: finans ve merkezi muhasebe. Ağ yok; her şey oyun içi hesap.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/marketing.dart';
import 'package:ticaron/realestate.dart';
import 'package:ticaron/sound.dart';

Oyun zengin({int tohum = 11}) {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(tohum))
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  defterSifirla(o);
  return o;
}

/// Test kurulumundaki elle para atamasını defterden temizler (bundan sonraki her kuruş bir kaleme yazılmalı).
void defterSifirla(Oyun o) {
  o.muhasebe.defter.temizle();
  o.muhasebe.kasaBasi = o.para;
}

/// Önceki paketlerin akışlarının çoğunu çalıştıran şirket: dükkân, depo, fabrika zinciri, lojistik filosu,
/// gayrimenkul, kampanya, ithalat, krediler, kart, vadeli, döviz, altın, tahvil, borsa.
Oyun herSeyli() {
  final o = zengin();
  o.depoAc(ilBul(34));
  o.depoAc(ilBul(42));
  final tarla = o.fabrikaKur(fabrikaTuruBul('tarim')!, ilBul(42))!;
  final un = o.fabrikaKur(fabrikaTuruBul('un')!, ilBul(42))!;
  final ekmek = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(34))!;
  o.otoTedarikAyarla(tarla, true);
  o.fabrikaHedefi(tarla, 'f${un.id}');
  o.fabrikaHedefi(un, 'f${ekmek.id}');
  o.otoTedarikAyarla(ekmek, true);
  o.fabrikaHedefi(ekmek, 'd34');
  o.isciAyarla(ekmek, 3);
  expect(o.subeAc(meslekBul('Nakliyeci'), ilBul(6), yeniZincir: 'Hızlı Nakliyat'), isTrue);
  final n = o.subeler.last;
  o.filoAracAl(n, 0);
  o.mulkSatinAl(MulkTuru.dukkan, 34, 120);
  o.pazarlamaBaslat(KampanyaTuru.sosyalMedya, plaka: 34);
  o.ithalatSiparisVer(ulkeBul(4), 'Butik:0', 500, Tasima.deniz, 'd34');
  expect(o.krediCek(1e6, 12), isTrue);
  expect(o.krediCek(5e5, 24, tur: KrediTuru.fabrika, bankaNo: 1), isTrue);
  expect(o.kartAc(), isTrue);
  expect(o.vadeliAc(0, 1e6, 30), isTrue);
  expect(o.dovizAl(0, 1e6), isTrue);
  expect(o.altinAl(5e5), isTrue);
  expect(o.tahvilAl(90, 1e6), isTrue);
  expect(o.hisseAl(o.borsa.hisseler.first, 100), isTrue);
  expect(o.fonAl(o.borsa.fon('para'), 1e5), isTrue);
  o.mevduatYatir(1e6);
  return o;
}

void bilancoDengede(Oyun o) {
  final b = o.bilanco;
  expect(b.toplamVarlik - b.toplamBorc, closeTo(o.deger, max(1.0, o.deger.abs() * 1e-9)), reason: 'varlık - borç = şirket değeri');
  for (final k in [...b.varliklar, ...b.borclar]) {
    expect(k.tutar, greaterThan(0), reason: '${k.ad} pozitif yazılır');
  }
}

void main() {
  setUp(() => Ses.etkin = false);

  group('merkezi defter', () {
    test('tüm paketlerin akışları tek kalem tablosuna akar: kasa değişimi = defter, Diğer kalemi boş', () {
      final o = herSeyli();
      o.ilerle(aySuresi * 2.2);
      expect(o.muhasebe.aylar.length, greaterThanOrEqualTo(2));
      for (final r in o.muhasebe.aylar) {
        expect(r.tutarli, isTrue, reason: '${r.ay}. ay fark ${r.fark}');
        expect(r.nakit.kalemler, isNot(contains('diger')), reason: 'kalemsiz para hareketi: ${r.nakit.net('diger')}');
        expect(r.kasaSonu - r.kasaBasi, closeTo(r.nakit.toplamNet, 2));
      }
      expect(o.kasaFarki.abs(), lessThan(1));
      expect(o.muhasebe.defter.kalemler, isNot(contains('diger')));
      final hepsi = {for (final r in o.muhasebe.aylar) ...r.nakit.kalemler};
      for (final k in ['satis', 'fabrika', 'mekanik', 'kira', 'fatura', 'pazarlama', 'gayrimenkul', 'kredi', 'faiz', 'menkul', 'yatirim']) {
        expect(hepsi, contains(k), reason: '$k kalemi deftere düşmeli');
      }
      bilancoDengede(o);
    });

    test('bilanço dengesi: kredi, kart, ticari borç, eksi kasa ile de varlık - borç = şirket değeri', () {
      final o = herSeyli();
      o.ilerle(gunSuresi * 3);
      bilancoDengede(o);
      o.para = -5000;
      bilancoDengede(o);
      expect(o.bilanco.borclar.map((k) => k.ad), contains('Kredili mevduat (eksi kasa)'));
      expect(o.bilanco.borclar.map((k) => k.ad), contains('Banka kredileri'));
      expect(o.finansVarliklari, greaterThan(3e6), reason: 'vadeli, döviz, altın, tahvil şirket değerinde');
    });

    test('dönem raporu: gelir tablosu şube + merkez toplamı, KDV ve vergi kendi kaleminde, ciro günlük tutulur', () {
      final o = zengin();
      AySonu? son;
      o.ayBitti = (x) => son = x;
      o.ilerle(aySuresi + gunSuresi * 2);
      final r = o.muhasebe.aylar.single;
      expect(r.ciro, greaterThan(0));
      expect(r.nakit.net('kdv'), closeTo(-son!.kdv, 1));
      expect(r.nakit.net('vergi'), lessThanOrEqualTo(-son!.vergi + 1));
      expect(r.gelirVergisi, closeTo(son!.vergi, 1));
      expect(o.muhasebe.gunlukCiro.length, greaterThanOrEqualTo(30));
      expect(o.muhasebe.gunlukCiro.every((v) => v >= 0), isTrue);
      expect(o.muhasebe.gunlukCiro.take(28).fold(0.0, (t, v) => t + v), lessThanOrEqualTo(r.ciro + 1));
      expect(o.muhasebe.yillar.single.ciro, closeTo(r.ciro, 1));
    });

    test('kayıt boyutu sınırlı: 12 ay, 5 yıl, sıfır kalem yazılmaz', () {
      final m = Muhasebe();
      for (var i = 1; i <= 90; i++) {
        final d = NakitDefteri();
        for (final k in nakitKalemleri) {
          d.kaydet(k.id, 123456.78 * (i % 3 - 1));
        }
        m.ayEkle(DonemRaporu(i, 2026 + (i - 1) ~/ 12, gt: List.filled(10, 99999.0), nakit: d, kasaBasi: 1, kasaSonu: 2));
      }
      expect(m.aylar.length, Muhasebe.enCokAy);
      expect(m.yillar.length, Muhasebe.enCokYil);
      expect(m.yillar.first.aySayisi, 12);
      expect(jsonEncode(m.toJson()).length, lessThan(30000));
      final y = Muhasebe()..yukle(jsonDecode(jsonEncode(m.toJson())));
      expect(y.aylar.length, 12);
      expect(y.yillar.last.ciro, m.yillar.last.ciro.roundToDouble());
    });
  });

  group('kredi', () {
    test('taksit: anapara + faiz ayrılır, ödeme geçmişi tutulur', () {
      final b = Banka();
      final k = b.krediAc(120000, 12);
      final faiz = 120000 * k.faiz / 12;
      final s = b.ayKapat(1e9, 0, Random(1));
      expect(s.taksit, closeTo(Kredi.taksitHesapla(120000, k.faiz, 12), 1e-6));
      expect(s.faizOdenen, closeTo(faiz, 1e-6));
      expect(k.kalan, closeTo(120000 + faiz - s.taksit, 1e-6));
      expect(k.kalanAy, 11);
      expect(b.odenenTaksit, 1);
    });

    test('gecikme: faiz x1,3 + %2 ceza anaparaya, not düşer; 3 gecikmede takip ve mevduat mahsubu', () {
      final b = Banka()..mevduat = 50000;
      final k = b.krediAc(120000, 12);
      final taksit = k.taksit, not0 = b.krediNotu;
      final faiz = 120000 * k.faiz / 12;
      final s = b.ayKapat(0, 0, Random(1), ay: 5);
      expect(s.geciken, 1);
      expect(k.kalan, closeTo(120000 + faiz * 1.3 + taksit * 0.02, 1e-6));
      expect(s.gecikmeCezasi, closeTo(taksit * 0.02, 1e-6));
      expect(s.faizGideri, closeTo(faiz * 1.3 + taksit * 0.02, 1e-6), reason: 'tahakkuk eden faiz gider olur');
      expect(b.krediNotu, not0 - 80);
      expect(k.gecikme, 1);
      b.ayKapat(0, 0, Random(1), ay: 6);
      expect(b.krediNotu, not0 - 200, reason: 'üst üste gecikme daha ağır');
      final once = b.krediler.single.kalan;
      final s3 = b.ayKapat(0, 0, Random(1), ay: 7);
      expect(s3.takip, 1);
      expect(s3.mahsup, closeTo(50000, 1e-6));
      expect(b.mevduat, 0);
      expect(b.krediler.single.kalan, lessThan(once));
      expect(b.takipte(7), isTrue);
      expect(b.takipte(13), isFalse);
      expect(b.gecikenTaksit, 3);
    });

    test('takipteki şirkete kredi ve kart yok; yapılandırma bir kez, vade uzar, not düşer', () {
      final o = zengin();
      o.banka.takipBitis = o.ay + 3;
      expect(o.krediCek(1e5, 12), isFalse);
      expect(o.krediTeklifi(0, KrediTuru.isletme).sorun, contains('takip'));
      o.banka.takipBitis = 0;
      expect(o.krediCek(1e5, 12), isTrue);
      final k = o.banka.krediler.single;
      final not0 = o.banka.krediNotu, faiz0 = o.merkez.last.faiz;
      expect(o.krediYapilandir(k, 12), isTrue);
      final y = o.banka.krediler.single;
      expect(y.kalanAy, 24);
      expect(y.faiz, greaterThan(k.faiz));
      expect(y.kalan, closeTo(k.kalan * 1.01, 1e-6));
      expect(o.merkez.last.faiz - faiz0, closeTo(k.kalan * 0.01, 1e-6), reason: 'yapılandırma ücreti faiz gideri');
      expect(o.banka.krediNotu, not0 - 25);
      expect(o.krediYapilandir(y, 6), isFalse, reason: 'ikinci kez olmaz');
    });

    test('erken kapatma: anapara kredi, ücret faiz kalemine; leasing ücreti %4', () {
      final o = zengin();
      expect(o.krediCek(5e5, 12), isTrue);
      final k = o.banka.krediler.single;
      final p0 = o.para;
      expect(o.krediKapat(k), isTrue);
      expect(p0 - o.para, closeTo(5e5 * 1.02, 1));
      expect(o.muhasebe.defter.net('faiz'), closeTo(-1e4, 1));
      expect(o.banka.kapatmaTutari(Kredi(1000, 0.3, 12, tur: KrediTuru.leasing)), 1040);
    });

    test('bankalar ve türler: teminatsız ortak tavan, teminatlı türün limiti teminata bağlı, not sınırı', () {
      final o = zengin();
      expect(o.krediTeklifi(0, KrediTuru.gayrimenkul).sorun, contains('Teminat'));
      expect(o.mulkSatinAl(MulkTuru.dukkan, 34, 120), isNull);
      final t = o.krediTeklifi(2, KrediTuru.gayrimenkul);
      expect(t.uygun, isTrue);
      expect(t.limit, closeTo((o.teminatDegeri(KrediTuru.gayrimenkul) * 0.7).floorToDouble(), 1));
      expect(t.faiz, lessThan(o.krediTeklifi(0, KrediTuru.isletme).faiz), reason: 'ipotekli kredi ucuz');
      expect(o.krediTeklifi(0, KrediTuru.isletme).limit, o.krediLimiti, reason: 'ana banka işletme limiti eski limitle aynı');
      o.banka.krediNotu = 500;
      expect(o.krediTeklifi(4, KrediTuru.isletme).sorun, isNotNull, reason: 'BYB yüksek not ister');
      expect(o.krediTeklifi(3, KrediTuru.isletme).uygun, isTrue, reason: 'esnaf bankası düşük nota da verir');
      expect(o.banka.teklifFaizi(0, KrediTuru.isletme), greaterThan(Banka(krediNotu: 1800).teklifFaizi(0, KrediTuru.isletme)));
      final y = Oyun.yeni('Yeni', 0, meslekBul('Bakkal'), ilBul(34), 'Y', rastgele: Random(1));
      expect(y.bankalarAcik, isFalse, reason: 'yeni oyuncuda gelişmiş bankacılık görünmez');
      expect(y.kartAcilabilir, isFalse);
      expect(y.krediTeklifi(0, KrediTuru.yatirim).sorun, isNotNull);
    });

    test('kredi notu: ödeme geçmişi, nakit akışı, değer ve itibar hedefi; ay sonunda hedefe yaklaşır', () {
      final iyi = krediNotuHedefi(odemeOrani: 1, nakitOrani: 0.5, deger: 1e9, itibar: 90, kaldirac: 0.1);
      final kotu = krediNotuHedefi(odemeOrani: 0.2, nakitOrani: -0.5, deger: 2e5, itibar: 20, kaldirac: 0.8);
      expect(iyi, greaterThan(1600));
      expect(kotu, lessThan(900));
      expect(krediNotuHedefi(odemeOrani: 1, nakitOrani: 0.5, deger: 1e9, itibar: 20, kaldirac: 0.1), lessThan(iyi), reason: 'itibar (G10/G12) etkiler');
      final o = zengin();
      o.banka
        ..krediNotu = 1900
        ..gecikenTaksit = 10;
      o.ihaleDurumu.itibar = 5;
      o.pazarlama.itibar = 5;
      final hedef = o.krediNotuHedef;
      expect(hedef, lessThan(1900));
      o.ilerle(aySuresi);
      expect(o.banka.krediNotu, lessThan(1900));
      expect(o.banka.krediNotu, greaterThanOrEqualTo(hedef));
    });
  });

  group('kart ve yatırım araçları', () {
    test('kart: kasada para yetmezse alım karta geçer, para eksiye düşmez; ödenmezse ceza ve not düşer', () {
      final o = zengin();
      expect(o.kartAc(), isTrue);
      o.banka.mevduat = 5e9;
      o.para = 1000;
      defterSifirla(o);
      expect(o.depoAc(ilBul(6)), isTrue);
      expect(o.para, closeTo(0, 1e-6));
      expect(o.banka.kartBorcu, greaterThan(0));
      expect(o.muhasebe.defter.giris['kart'], closeTo(o.banka.kartBorcu, 1e-6));
      o.mevduatYatir(10);
      expect(o.banka.mevduat, 5e9, reason: 'mevduat kartla yatırılmaz');
      o.banka.kartOtomatik = false;
      expect(o.depoAc(ilBul(7)), isFalse);
      o.banka.krediNotu = 1900;
      final not0 = o.banka.krediNotu, borc0 = o.banka.kartBorcu;
      o.aydaGecen = aySuresi - 0.5;
      o.ilerle(1);
      expect(o.banka.kartGecikme, 1);
      expect(o.banka.kartBorcu, greaterThan(borc0 * 1.03));
      expect(o.banka.krediNotu, lessThan(not0));
      expect(o.kasaFarki.abs(), lessThan(1));
    });

    test('vadeli mevduat vadede net faizle döner; erken bozulursa faiz yanar', () {
      final o = zengin();
      final p0 = o.para;
      expect(o.vadeliAc(0, 1e6, 30), isTrue);
      expect(o.vadeliAc(1, 1e6, 90), isTrue);
      final v = o.banka.vadeliler.first;
      expect(v.faiz, greaterThan(o.banka.mevduatFaizi));
      expect(o.vadeliBoz(o.banka.vadeliler.last), isTrue);
      o.ilerle(gunSuresi * 31);
      expect(o.banka.vadeliler, isEmpty);
      expect(o.muhasebe.aylar.isNotEmpty || o.merkez.last.faiz < 0, isTrue);
      final faizGeliri = v.netFaiz;
      expect(faizGeliri, closeTo(1e6 * v.faiz * 30 / 360 * 0.85, 1));
      final menkul = o.muhasebe.aylar.fold(0.0, (t, r) => t + r.nakit.net('menkul')) + o.muhasebe.defter.net('menkul');
      expect(menkul, closeTo(faizGeliri, 1), reason: 'yatırılan ve bozulan anapara geri döndü, net faiz kaldı');
      expect(o.para, greaterThan(p0 - 1e9));
    });

    test('döviz, altın, tahvil: değer şirket değerinde, satışta gerçekleşen kâr finans satırında', () {
      final o = zengin();
      expect(o.dovizAl(0, 1e6), isTrue);
      final d0 = o.deger;
      o.borsa.fon('doviz').fiyat *= 1.2;
      expect(o.deger, greaterThan(d0 + 1e5), reason: 'kur artışı değere yansır');
      final f0 = o.merkez.last.finans;
      final tl = o.dovizSat(0, o.banka.doviz[0]);
      expect(o.merkez.last.finans - f0, closeTo(tl - 1e6, 1));
      expect(tl, greaterThan(1e6));
      expect(o.banka.doviz[0], 0);
      expect(o.altinAl(1e5), isTrue);
      expect(o.altinSat(o.banka.altinGram), closeTo(1e5 * (1 - altinMakasi) / (1 + altinMakasi), 1));
      // Tahvil: faiz artarsa değer düşer; vadede kupon + anapara (stopajlı) döner.
      expect(o.tahvilAl(90, 1e6), isTrue);
      final t = o.banka.tahviller.single;
      final v0 = o.tahvilDegeri(t);
      o.banka.politika += 0.05;
      expect(o.tahvilDegeri(t), lessThan(v0));
      o.banka.politika -= 0.05;
      final p0 = o.para;
      o.ilerle(gunSuresi * 91);
      expect(o.banka.tahviller, isEmpty);
      final kazanc = t.odeme - 1e6;
      expect(o.para - p0, greaterThan(0));
      expect(t.odeme, closeTo(1e6 * (1 + t.kupon * 90 / 360), 1e-6));
      expect(kazanc * (1 - tahvilStopaji), greaterThan(0));
    });
  });

  group('vergi', () {
    test('gelir vergisi dilimli, kurumlar vergisi %25, muhasebeci %15 azaltır', () {
      expect(gelirVergisi(10000, 1), closeTo(1500, 1e-6));
      expect(gelirVergisi(50000, 1), closeTo(15000 * 0.15 + 20000 * 0.20 + 15000 * 0.27, 1e-6));
      expect(gelirVergisi(50000, 2), closeTo(gelirVergisi(25000, 1) * 2, 1e-6), reason: 'dilimler endeksle büyür');
      expect(gelirVergisi(-5, 1), 0);
      expect(karVergisi(100000, kurumsal: true, endeks: 1), 25000);
      expect(karVergisi(100000, kurumsal: true, endeks: 1, muhasebeOrani: 1), 21250);
      expect(karVergisi(10000, kurumsal: false, endeks: 1), lessThan(karVergisi(10000, kurumsal: true, endeks: 1)), reason: 'küçük işletmede yük düşük');
      expect(karVergisi(1e7, kurumsal: false, endeks: 1), greaterThan(karVergisi(1e7, kurumsal: true, endeks: 1)));
    });

    test('şirket büyüyünce şahıs işletmesinden limited şirkete geçer', () {
      final o = Oyun.yeni('Yeni', 0, meslekBul('Bakkal'), ilBul(34), 'Y', rastgele: Random(2));
      expect(o.muhasebe.kurumsal, isFalse);
      o.ilerle(gunSuresi);
      expect(o.muhasebe.kurumsal, isFalse);
      o.enYuksekDeger = sirketlesmeDegeri;
      o.ilerle(gunSuresi);
      expect(o.muhasebe.kurumsal, isTrue);
      expect(o.vergiTuruAdi, contains('kurumlar'));
    });
  });

  group('kayıt ve çevrimdışı', () {
    test('kayıt gidiş dönüşü: defter, raporlar, banka ürünleri; yüklenen oyunda tutarlılık sürer', () {
      final o = herSeyli();
      o.banka.kartBorcu = 1234;
      o.ilerle(aySuresi * 1.3);
      final j = o.kaydet(DateTime(2026));
      final (y, _) = Oyun.yukle(j);
      expect(y.muhasebe.aylar.length, o.muhasebe.aylar.length);
      expect(y.muhasebe.kasaBasi, o.muhasebe.kasaBasi);
      expect(y.muhasebe.defter.toplamNet, closeTo(o.muhasebe.defter.toplamNet, 1e-6));
      expect(y.kasaFarki.abs(), lessThan(1));
      expect(y.banka.krediler.map((k) => '${k.tur}${k.banka}'), o.banka.krediler.map((k) => '${k.tur}${k.banka}'));
      expect(y.banka.vadeliler.length + y.banka.tahviller.length, o.banka.vadeliler.length + o.banka.tahviller.length);
      expect(y.banka.doviz[0], closeTo(o.banka.doviz[0], 0.01));
      expect(y.banka.altinGram, closeTo(o.banka.altinGram, 0.001));
      expect(y.banka.kartAcik, isTrue);
      expect(y.banka.kartBorcu, closeTo(o.banka.kartBorcu, 1));
      expect(y.deger, closeTo(o.deger, max(5.0, o.deger.abs() * 1e-6)));
      expect(y.merkez.last.finans, closeTo(o.merkez.last.finans, 1e-6));
      expect(jsonEncode(y.muhasebe.toJson()).length, lessThan(12000));
      y.ilerle(aySuresi);
      expect(y.muhasebe.aylar.last.tutarli, isTrue, reason: 'yüklemeden sonra da defter = kasa');
    });

    test('eski kayıt (G14 öncesi) açılır: defter yüklemeden başlar, eski kredi işletme kredisi olur', () {
      final o = zengin();
      o.banka.krediAc(1e5, 12);
      final j = jsonDecode(o.kaydet(DateTime(2026))) as Map<String, dynamic>;
      j.remove('mh');
      final b = j['banka'] as Map<String, dynamic>;
      for (final a in ['og', 'v', 't', 'd', 'au', 'kr', 'tn']) {
        b.remove(a);
      }
      b['k'] = [
        for (final k in b['k'] as List) (k as List).take(5).toList(),
      ];
      j['merkez'] = [
        for (final h in j['merkez'] as List) (h as List).take(9).toList(),
      ];
      final (y, _) = Oyun.yukle(jsonEncode(j));
      expect(y.banka.krediler.single.tur, KrediTuru.isletme);
      expect(y.banka.krediler.single.banka, 0);
      expect(y.muhasebe.kasaBasi, y.para);
      expect(y.muhasebe.aylar, isEmpty);
      expect(y.muhasebe.kurumsal, isTrue, reason: 'büyük eski şirket kurumlar vergisinde');
      expect(y.finansVarliklari, 0);
      y.ilerle(aySuresi * 1.1);
      expect(y.muhasebe.aylar.single.tutarli, isTrue);
      expect(y.muhasebe.aylar.single.nakit.kalemler, isNot(contains('diger')));
    });

    test('çevrimdışı ilerleme aynı defterle işler: her ay tutarlı, para hareketleri kalemli', () {
      final o = herSeyli();
      final r = o.cevrimdisi(const Duration(hours: 2));
      expect(r.ay, 2);
      for (final a in o.muhasebe.aylar) {
        expect(a.tutarli, isTrue);
        expect(a.nakit.kalemler, isNot(contains('diger')));
      }
      expect(o.kasaFarki.abs(), lessThan(1));
      bilancoDengede(o);
    });
  });
}
