// G16: e-ticaret. Ağ yok; her şey oyun içi hesap.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/ecommerce.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/stock.dart';

/// Butik şubesi + İstanbul deposunda 300 TL maliyetli pantolon stoğu. Risk olayları kapatılır (sonuçlar sabit kalsın).
Oyun kur({double stok = 5000, int seed = 7}) {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Butik'), ilBul(34), 'Deneme', rastgele: Random(seed));
  o
    ..para = 1e8
    ..enYuksekDeger = 1e8;
  final d = Depo(34);
  d.urunStok['Butik'] = Stok([Parti(1, stok, 300)]);
  d.stok['Butik'] = stok;
  d.maliyet['Butik'] = 300;
  o.depolar.add(d);
  o.riskDurumu.sonOlayGunu = 1 << 30;
  return o;
}

double depoStok(Oyun o) => o.depolar.first.stok['Butik'] ?? 0;

void gun(Oyun o, [int n = 1]) => o.ilerle(gunSuresi * n);

void main() {
  setUp(() => Ses.etkin = false);

  group('kurallar', () {
    test('teslim süresi mesafe ve kargo firmasına göre; hızlı < standart < ekonomik', () {
      const km = 1800.0;
      final eko = teslimGunu(km, kargoBul('eko')), std = teslimGunu(km, kargoBul('std')), hizli = teslimGunu(km, kargoBul('hizli'));
      expect(hizli, lessThan(std));
      expect(std, lessThan(eko));
      expect(teslimGunu(15, kargoBul('hizli')), 1);
      expect(teslimGunu(km, kargoBul('std'), ek: 2), std + 2);
    });

    test('kargo ücreti mesafe ve firmayla artar, anlaşma %20 indirir', () {
      final std = kargoBul('std'), hizli = kargoBul('hizli');
      expect(kargoUcretiHesapla(1000, std, 1), greaterThan(kargoUcretiHesapla(100, std, 1)));
      expect(kargoUcretiHesapla(500, hizli, 1), greaterThan(kargoUcretiHesapla(500, std, 1)));
      expect(kargoUcretiHesapla(500, std, 1, anlasma: true), closeTo(kargoUcretiHesapla(500, std, 1) * 0.8, 1e-9));
      expect(kargoUcretiHesapla(500, std, 2), closeTo(kargoUcretiHesapla(500, std, 1) * 2, 1e-9));
    });

    test('geç teslimat talebi ve puanı düşürür, iadeyi artırır', () {
      expect(teslimTalepEtkisi(1), greaterThan(teslimTalepEtkisi(5)));
      expect(teslimTalepEtkisi(5), greaterThan(teslimTalepEtkisi(9)));
      double p(double g) => hedefPuan(gun: g, fiyatCarpani: 1, iade: 0.05, kacanOrani: 0, ucretsizKargo: false, kargoOrani: 0.05);
      expect(p(2), greaterThan(p(6)));
      expect(iadeOrani(gun: 7, puan: 4), greaterThan(iadeOrani(gun: 2, puan: 4)));
      expect(iadeOrani(gun: 2, puan: 2.5), greaterThan(iadeOrani(gun: 2, puan: 4.5)));
      expect(iadeOrani(gun: 2, puan: 4, kolay: true), greaterThan(iadeOrani(gun: 2, puan: 4)));
      expect(komisyonOrani(4.6), lessThan(komisyonOrani(3.9)));
    });

    test('dağıtım toplamı korur ve ağırlığa oranlıdır', () {
      final d = dagit(100, [1, 1, 2]);
      expect(d.fold(0, (a, b) => a + b), 100);
      expect(d[2], 50);
      expect(dagit(7, [0.2, 0.2, 0.2]).fold(0, (a, b) => a + b), 7);
      expect(dagit(0, [1, 2]), [0, 0]);
      expect(dagit(10, [0, 0]), [0, 0]);
      expect(ilAgirliklari.length, 81);
    });
  });

  group('oyun', () {
    test('kademeli açılış: yeni oyuncuya kapalı, depo ve değerle açılır', () {
      final o = Oyun.yeni('Deneme', 0, meslekBul('Butik'), ilBul(34), 'Deneme', rastgele: Random(7));
      expect(o.eticaretAcik, isFalse);
      o.enYuksekDeger = 3e6;
      expect(o.eticaretAcik, isFalse, reason: 'depo gerekli');
      o.depolar.add(Depo(34));
      expect(o.eticaretAcik, isTrue);
    });

    test('mağaza açılır: ücret düşer, depodaki ürünler listelenir; para yoksa açılmaz', () {
      final o = kur();
      final p0 = o.para;
      expect(o.eMagazaAc(), isTrue);
      expect(o.eMagaza.acik, isTrue);
      expect(o.eMagaza.urunler.keys, contains('Butik:1'));
      expect(o.para, closeTo(p0 - o.eKurulumUcreti, 1));
      expect(o.eMagazaAc(), isFalse, reason: 'ikinci kez açılmaz');
      final y = kur()..para = 100;
      expect(y.eMagazaAc(), isFalse);
      expect(y.eMagaza.acik, isFalse);
    });

    test('sipariş akışı: 81 ilden sipariş, stok depodan düşer, para ve defter tutarlı', () {
      final o = kur();
      o.eMagazaAc();
      final stok0 = depoStok(o), p0 = o.para, g0 = o.merkez.last.gelir, s0 = o.toplamSatis;
      gun(o, 6);
      final e = o.eMagaza;
      expect(e.toplamSiparis, greaterThan(20));
      expect(e.ilSiparis.length, greaterThan(7), reason: 'tek depodan çok ile satış');
      final dusen = stok0 - depoStok(o);
      expect(dusen, greaterThan(0));
      expect(depoStok(o), greaterThanOrEqualTo(0));
      // Gönderilen = düşen + geri dönen iade; iade en çok gönderilenin %30'u.
      expect(dusen, lessThanOrEqualTo(e.toplamSiparis.toDouble()));
      expect(dusen, greaterThanOrEqualTo(e.toplamSiparis * 0.7));
      expect(e.ayCiro, closeTo(o.merkez.last.gelir - g0, 1), reason: 'gelir tek yerden: mağaza cirosu = merkez geliri');
      expect(o.toplamSatis - s0, greaterThanOrEqualTo(e.ayCiro - 1), reason: 'toplam satışa bir kez eklenir (dükkân satışı ayrıca)');
      expect(o.toplamSatis, greaterThan(s0));
      expect(o.para, greaterThan(p0 - o.eKurulumUcreti - 1e6));
      expect(o.kasaFarki.abs(), lessThan(1));
      expect(o.muhasebe.defter.giris['eticaret'] ?? 0, greaterThan(0));
      expect(e.ayKar, isNotNaN);
    });

    test('stok bitince sipariş kaçar, stok ve para eksiye düşmez', () {
      final o = kur(stok: 12);
      o.eMagazaAc();
      gun(o, 5);
      final e = o.eMagaza;
      expect(depoStok(o), greaterThanOrEqualTo(0));
      expect(e.ayKacan + e.dunKacan, greaterThan(0));
      expect(o.para, greaterThan(0));
      expect(e.puan, lessThan(4.0), reason: 'stoksuzluk puanı düşürür');
    });

    test('hızlı kargo: teslim süresi kısa, kargo gideri yüksek; yakın şehre teslim 1 gün', () {
      final a = kur(), b = kur();
      a.eMagazaAc();
      b.eMagazaAc();
      b.eKargoSec('hizli');
      a.eKargoSec('eko');
      gun(a, 4);
      gun(b, 4);
      expect(b.eMagaza.ortTeslim, lessThan(a.eMagaza.ortTeslim));
      expect(b.eMagaza.ayKargo / max(1, b.eMagaza.aySiparis), greaterThan(a.eMagaza.ayKargo / max(1, a.eMagaza.aySiparis)));
      final t = b.eIlTeslimi(34, 'Butik:1');
      expect(t, isNotNull);
      expect(t!.$1, 1);
      final uzak = b.eIlTeslimi(36, 'Butik:1');
      expect(uzak!.$1, greaterThan(1));
      expect(uzak.$2, greaterThan(t.$2));
    });

    test('iade: iade edilen mal depoya %85 döner; iade sayısı siparişi aşmaz', () {
      final o = kur();
      o.eMagazaAc();
      o.eSecenekler(kolayIade: true);
      gun(o, 8);
      final e = o.eMagaza;
      expect(e.ayIade, greaterThan(0));
      expect(e.ayIade, lessThanOrEqualTo(e.aySiparis));
      expect(o.merkez.last.smm, greaterThan(0));
    });

    test('pazaryeri kapalıyken komisyon payı düşer; en az bir kanal kalır', () {
      final a = kur(), b = kur();
      a.eMagazaAc();
      b.eMagazaAc();
      a.eKanalAyarla(pazaryeri: false);
      a.eKanalAyarla(kendiSite: false);
      expect(a.eMagaza.kendiSite, isTrue, reason: 'iki kanalın ikisi birden kapatılamaz');
      expect(a.eMagaza.pazaryeri, isFalse);
      gun(a, 6);
      gun(b, 6);
      expect(a.eMagaza.aySiparis, greaterThan(0));
      expect(a.eMagaza.ayKomisyon / a.eMagaza.ayCiro, lessThan(b.eMagaza.ayKomisyon / b.eMagaza.ayCiro));
    });

    test('ürün fiyatı ve listeleme sınırı', () {
      final o = kur();
      o.eMagazaAc();
      o.eFiyatAyarla('Butik:1', 9);
      expect(o.eMagaza.urunler['Butik:1'], 1.5);
      o.eFiyatAyarla('Butik:1', 0.1);
      expect(o.eMagaza.urunler['Butik:1'], 0.7);
      expect(o.eUrunListele('Butik:1', false), isTrue);
      expect(o.eMagaza.urunler, isEmpty);
      expect(o.eUrunListele('yok:9', true), isFalse);
      for (var i = 0; i < 6; i++) {
        o.eUrunListele('Butik:$i', true);
      }
      expect(o.eMagaza.urunler.length, 6);
    });

    test('kayıt gidiş dönüş ve eski kayıt', () {
      final o = kur();
      o.eMagazaAc();
      o.eKargoSec('hizli');
      o.eAnlasmaDegistir('hizli');
      o.eMReklamAyarla(5000);
      gun(o, 3);
      final veri = o.kaydet(DateTime.now());
      expect(jsonDecode(veri), contains('et'));
      final y = Oyun.yukle(veri).$1;
      expect(jsonEncode(y.eMagaza.toJson()), jsonEncode(o.eMagaza.toJson()));
      expect(y.eMagaza.kargo, 'hizli');
      expect(y.eMagaza.anlasmalar, {'hizli'});
      // Eski kayıt (anahtar yok) açılır.
      final eski = jsonDecode(veri) as Map<String, dynamic>;
      eski
        ..remove('et')
        ..remove('rk');
      final z = Oyun.yukle(jsonEncode(eski)).$1;
      expect(z.eMagaza.acik, isFalse);
      expect(z.eMagaza.bos, isTrue);
      // Bozuk kayıt çökmez.
      eski['et'] = {'u': {'yok:99': 3, 'Butik:1': 'x'}, 'p': 'a', 'm': [1], 'kg': 5};
      final w = Oyun.yukle(jsonEncode(eski)).$1;
      expect(w.eMagaza.urunler.containsKey('yok:99'), isFalse);
      expect(w.eMagaza.puan, 4.0);
    });

    test('çevrimdışı ilerleme çevrimiçiyle aynı sonucu verir', () {
      final a = kur(), b = kur();
      a.eMagazaAc();
      b.eMagazaAc();
      a.cevrimdisi(const Duration(minutes: 5));
      b.ilerle(300);
      expect(a.eMagaza.toplamSiparis, b.eMagaza.toplamSiparis);
      expect(depoStok(a), depoStok(b));
      expect(a.para, closeTo(b.para, 1e-6));
      expect(a.eMagaza.puan, closeTo(b.eMagaza.puan, 1e-9));
    });

    test('reklam siparişi artırır ve gider yazılır', () {
      final a = kur(), b = kur();
      a.eMagazaAc();
      b.eMagazaAc();
      b.eMReklamAyarla(b.eOnerilenReklam * 4);
      gun(a, 5);
      gun(b, 5);
      expect(b.eMagaza.toplamSiparis, greaterThan(a.eMagaza.toplamSiparis));
      expect(b.eMagaza.ayReklam, greaterThan(0));
      expect(b.merkez.last.reklam, greaterThan(a.merkez.last.reklam));
    });
  });
}
