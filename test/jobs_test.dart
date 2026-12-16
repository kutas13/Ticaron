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
    expect(o.firinYukselt(s), isTrue);
    o.uretimHedefi(s, 500);
    expect(d.hedef, o.firinKapasitesi(s));
    o.fiyatAyarla(s, 1.4);
    gunGecir(o, 2);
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

  test('para azken hiçbir meslek mekaniği parayı ya da stoğu negatife düşürmez', () {
    for (final m in tumMeslekler) {
      final o = oyun(m.ad, para: 500);
      o.mkOtoAyarla(o.sube, true);
      o.iseAl(o.sube, calisanlar.firstWhere((c) => c.id == 'mudur'));
      gunGecir(o, 3);
      saglam(o);
    }
  });

  test('konaklama: rezervasyon kapasiteyi aşamaz, pahalı oda doluluğu düşürür, grup günü oda kapanır', () {
    final o = oyun('Pansiyon', il: 7);
    final s = o.sube;
    final d = o.mekanik(s) as KonaklamaDurumu;
    expect(d.birim, 8);
    final t1 = GrupTalebi(o.bugun + 2, 6, 2, 0.9, o.bugun + 3);
    final t2 = GrupTalebi(o.bugun + 3, 3, 1, 0.9, o.bugun + 3);
    d.talepler
      ..clear()
      ..addAll([t1, t2]);
    expect(o.grupTutari(s, t1), greaterThan(0));
    expect(o.grupKabul(s, t1), isTrue);
    expect(o.grupKabul(s, t2), isFalse, reason: '6 + 3 oda 8 odayı aşar');
    expect(d.rezervasyon(o.bugun + 3), 6);
    o.fiyatAyarla(s, 0.8);
    final ucuz = o.dolulukTahmini(s);
    o.fiyatAyarla(s, 1.45);
    expect(o.dolulukTahmini(s), lessThan(ucuz));
    o.fiyatAyarla(s, 1);
    gunGecir(o, 2);
    expect(s.mkKapasite, closeTo(2 / 8, 1e-9), reason: 'grup 6 odayı tuttu');
    expect(o.birimEkle(s), isTrue);
    expect(d.birim, 9);
    gidisDonus(o);
    saglam(o);
  });

  test('randevu: yetenekli uzman kapasite ve memnuniyet getirir, maaş ve eğitim gideri yazılır', () {
    final o = oyun('Kuaför');
    final s = o.sube;
    final d = o.mekanik(s) as RandevuDurumu;
    final k = o.randevuKapasitesi(s);
    d.adaylar
      ..clear()
      ..add(4.5);
    expect(o.uzmanAl(s, 0), isTrue);
    expect(o.randevuKapasitesi(s), greaterThan(k * 2));
    expect(s.mkMemnuniyet, greaterThan(0));
    final maas = s.buAy.maas;
    gunGecir(o);
    expect(s.buAy.maas, greaterThan(maas));
    expect(o.uzmanEgit(s, 0), isTrue);
    expect(d.uzmanlar.first, 3.5);
    expect(o.uzmanCikar(s, 0), isFalse, reason: 'dükkân sahibi çıkarılamaz');
    o.randevuSistemi(s, true);
    expect(s.mkTalep, greaterThan(1.08));
    gidisDonus(o);
  });

  test('akaryakıt: tanker ucuza gelir ama tanka sığmalı; pompa ve tank kapasite verir', () {
    final o = oyun('Akaryakıt istasyonu');
    final s = o.sube;
    s.stok = (s.kapasite - tankerBirim(s.meslekAdi)).toDouble(); // tam bir tankerlik yer
    final st = s.stok, p = o.para;
    expect(o.tankerBirimMaliyeti(s), lessThan(o.alisFiyati(s.meslek, s.plaka, 1)));
    expect(o.tankerAl(s), isTrue);
    expect(s.stok, closeTo(st + tankerBirim(s.meslekAdi), 1e-6));
    expect(o.para, lessThan(p));
    expect(o.tankerAl(s), isFalse, reason: 'tank dolu');
    final k = s.hizmetKapasitesi, kap = s.kapasite;
    expect(o.pompaEkle(s), isTrue);
    expect(s.hizmetKapasitesi, closeTo(k * 1.5, 1e-9));
    expect(o.tankBuyut(s), isTrue);
    expect(s.kapasite, greaterThan(kap));
    expect(o.litreFiyati(s), greaterThan(0));
    gunGecir(o);
    expect((o.mekanik(s) as AkaryakitDurumu).yogunluk, inInclusiveRange(0.5, 1.6));
    gidisDonus(o);
    saglam(o);
  });

  test('akaryakıt: otomatik sipariş stoğu bir tankerle yetinmez, %70\'e kadar doldurur', () {
    final o = oyun('Akaryakıt istasyonu');
    o.para = 1e9;
    final s = o.sube;
    o.mkOtoAyarla(s, true);
    o.iseAl(s, calisanlar.firstWhere((c) => c.id == 'mudur'));
    s.stok = 0;
    gunGecir(o);
    expect(s.stok, greaterThan(s.kapasite * 0.5), reason: 'tek tanker (${tankerBirim(s.meslekAdi)}) değil, kapasiteye göre sipariş');
  });

  test('e-ticaret: online sipariş raftan düşer, komisyon ve iade yazılır; listesiz satış olmaz', () {
    final o = oyun('Butik');
    final s = o.sube;
    final d = o.mekanik(s) as EticaretDurumu;
    gunGecir(o);
    expect(d.dunSiparis, 0, reason: 'mağaza kapalı');
    o.onlineAc(s, true);
    expect(o.listelenen(s), isNotEmpty);
    o.eReklamAyarla(s, 2);
    final fatura = s.buAy.fatura, reklam = s.buAy.reklam;
    gunGecir(o);
    expect(d.dunSiparis, greaterThan(0));
    expect(d.dunIade, greaterThan(0));
    expect(s.buAy.fatura, greaterThan(fatura), reason: 'komisyon ve kargo');
    expect(s.buAy.reklam, greaterThan(reklam));
    saglam(o);
    for (final i in [...o.listelenen(s)]) {
      o.listele(s, i);
    }
    gunGecir(o);
    expect(d.dunSiparis, 0);
    gidisDonus(o);
  });

  test('üyelik: kontenjan aşılmaz, kayıt döneminde talep artar, pahalı aidat üye kaçırır', () {
    final o = oyun('Kreş');
    final s = o.sube;
    final d = o.mekanik(s) as UyelikDurumu;
    expect(o.uyeKontenjani(s), 12);
    gunGecir(o, 20);
    expect(d.uye, greaterThan(0));
    expect(d.uye, lessThanOrEqualTo(12 + 1e-9));
    expect(kayitDonemi('Kreş', 9), greaterThan(kayitDonemi('Kreş', 7)));
    final ayrilma = o.gunlukAyrilmaOrani(s);
    o.aidatAyarla(s, 1.6);
    expect(o.gunlukAyrilmaOrani(s), greaterThan(ayrilma));
    expect(o.egitmenAl(s), isTrue);
    expect(o.uyeKontenjani(s), 24);
    gidisDonus(o);
    saglam(o);
  });

  test('galeri: araç değer kaybeder, pazarlıkla satılır, KDV kâr üzerinden; otopark kapasitesi', () {
    final o = oyun('Oto galerici');
    final s = o.sube;
    final d = o.mekanik(s) as GaleriDurumu;
    final sifir = aracDegeri(0, sifir: true, yasAy: 0);
    expect(aracDegeri(0, sifir: false, yasAy: 0), closeTo(sifir * 0.85, 1));
    expect(aracDegeri(0, sifir: false, yasAy: 24), lessThan(aracDegeri(0, sifir: false, yasAy: 6)));
    expect(o.sifirAracAl(s, 0), isTrue);
    final a = d.araclar.single;
    expect(o.mekanikDegeri, closeTo(a.alis, 1));
    gunGecir(o, 30);
    expect(o.aracPiyasaDegeri(a), lessThan(aracDegeri(0, sifir: true, yasAy: 0, endeks: o.endeks)));
    final t = AracTeklifi(a.model, a.yas(o.bugun), 1200000, o.bugun + 2, arac: a.id);
    d.alicilar.add(t);
    final p = o.para, gelir = s.buAy.gelir, smm = s.buAy.smm;
    expect(o.aliciKabul(s, t), isTrue);
    expect(d.araclar, isEmpty);
    expect(o.para, closeTo(p + 1200000, 1e-6));
    expect(s.buAy.smm - smm, closeTo(a.alis, 1e-6));
    expect(s.buAy.gelir - gelir, closeTo(1200000 - (1200000 - a.alis) * 0.2 / 1.2, 1e-3));
    for (var i = 0; i < o.galeriKapasitesi(s); i++) {
      expect(o.sifirAracAl(s, 7), isTrue);
    }
    expect(o.sifirAracAl(s, 7), isFalse, reason: 'otopark dolu');
    final y = gidisDonus(o);
    expect((y.mekanik(y.sube) as GaleriDurumu).araclar.length, o.galeriKapasitesi(s));
    o.para = 0;
    expect(o.aracToptanSat(s, d.araclar.first), isTrue);
    saglam(o);
  });

  test('kuyumcu: makas, işçilikle vitrine koyma, altın fiyatı stok değerini değiştirir', () {
    final o = oyun('Kuyumcu');
    final s = o.sube;
    final d = o.mekanik(s) as KuyumcuDurumu;
    expect(o.hasAl(s, 100), isTrue);
    expect(d.has, 100);
    expect(o.mekanikDegeri, lessThan(100 * o.kiymetliAlisFiyati(s.meslek)), reason: 'makas');
    expect(o.hasSat(s, 200), isFalse);
    final gelir = s.buAy.gelir, smm = s.buAy.smm;
    expect(o.hasSat(s, 50), isTrue);
    expect(s.buAy.gelir - gelir, lessThan(s.buAy.smm - smm), reason: 'al-sat makas kadar zarar');
    final st = s.stok;
    expect(o.isle(s, 20), closeTo(20, 1e-6));
    expect(s.stok, closeTo(st + 20, 1e-6));
    expect(d.has, closeTo(50 - 20 * o.birimGram(s.meslek), 1e-9));
    final deger = o.mekanikDegeri;
    final f = o.borsa.fon('altin');
    f.fiyat *= 1.2;
    expect(o.mekanikDegeri, greaterThan(deger * 1.15));
    o.mkEtkiHesapla(s);
    expect(s.mkFiyat, greaterThan(1.05));
    expect(o.cesitEkle(s), isTrue);
    expect(s.mkTalep, closeTo(1.06, 1e-9));
    gidisDonus(o);
  });

  test('müteahhit: arsa, proje ilerler, para yoksa durur, biten daire satılır ve kiralanır', () {
    final o = oyun('Mimar', para: 5e8);
    final s = o.sube;
    final d = o.mekanik(s) as InsaatDurumu;
    gunGecir(o);
    expect(d.arsaTeklifleri, hasLength(3));
    final t = d.arsaTeklifleri.first;
    expect(o.insaatArsaAl(s, t), isTrue);
    final a = d.arsalar.single;
    final (daire, butce, sure) = o.projePlani(a);
    expect(daire, greaterThan(0));
    expect(o.projeBaslat(s, a), isTrue);
    final p = d.projeler.single;
    gunGecir(o, 5);
    expect(p.ilerleme, 5);
    expect(p.harcanan, closeTo(butce / sure * 5, 1));
    expect(o.mekanikDegeri, closeTo(a.maliyet + p.harcanan, 1));
    o.para = 0;
    gunGecir(o);
    saglam(o);
    o.para = 5e8;
    p.ilerleme = p.sure - 1;
    gunGecir(o);
    expect(p.bitti, isTrue);
    expect(o.daireKirala(s, p), isTrue);
    expect(p.satilik, p.daire - p.kiralik - p.satilan);
    o.daireFiyatAyarla(s, 0.8);
    final gelir = s.buAy.gelir;
    gunGecir(o, 25);
    expect(p.satilan + p.kiralik, greaterThan(1));
    expect(s.buAy.gelir, isNot(gelir));
    gidisDonus(o);
  });

  test('lojistik: şoför ve araç kapasiteyi belirler, aşılan sözleşme gecikir, yakıt ve bakım gideri', () {
    final o = oyun('Nakliyeci');
    final s = o.sube;
    final d = o.mekanik(s) as LojistikDurumu;
    expect(o.filoAracAl(s, 0), isTrue);
    expect(o.filoKapasitesi(s), 3);
    expect(o.filoAracAl(s, 0), isTrue);
    expect(o.filoKapasitesi(s), 3, reason: 'ikinci araca şoför yok');
    expect(o.soforAl(s), isTrue);
    expect(o.filoKapasitesi(s), 6);
    final t = Sozlesme(++d.sayac, 0, 10, 5000, o.bugun + 30);
    d.teklifler
      ..clear()
      ..add(t);
    expect(o.sozlesmeKabul(s, t), isTrue);
    final fatura = s.buAy.fatura;
    gunGecir(o);
    expect(d.dunIstenen, 10);
    expect(d.dunSefer, closeTo(6, 1e-6));
    expect(t.gecikme, 1);
    expect(d.zamanindaOrani, lessThan(1));
    expect(d.dunYakit, greaterThan(0));
    expect(s.buAy.fatura, greaterThan(fatura));
    final a = d.araclar.first;
    expect(a.bakim, lessThan(1));
    expect(o.bakimYap(s, a), isTrue);
    expect(a.bakim, 1);
    gidisDonus(o);
    saglam(o);
  });

  test('atölye: kapasite makine ve işçinin azı; ham madde önce fabrikadan; ihracat siparişi teslim edilir', () {
    final o = oyun('Tekstil atölyesi', para: 5e9)..enYuksekDeger = 1e10;
    final s = o.sube;
    final d = o.mekanik(s) as AtolyeDurumu;
    final cap = o.atolyeKapasitesi(s);
    expect(o.atolyeIsciAl(s), isTrue);
    expect(o.atolyeKapasitesi(s), closeTo(cap * 4 / 3, 1e-6));
    expect(o.atolyeIsciAl(s), isTrue);
    expect(o.atolyeKapasitesi(s), closeTo(cap * 4 / 3, 1e-6), reason: 'makine darboğaz');
    final f = o.fabrikaKur(fabrikaTuruBul('tekstil')!, ilBul(34))!;
    f.ekle('pamuk', 100, 500);
    final p = o.para;
    expect(o.atolyeHammaddeAl(s, 60), closeTo(60, 1e-9));
    expect(f.adet('pamuk'), closeTo(40, 1e-9));
    expect(o.para, p, reason: 'kendi fabrikasından nakitsiz');
    expect(d.hmMaliyet, closeTo(500, 1e-9));
    final o2 = UretimSiparisi(500, 0, 30, 10, o.bugun + 20, true);
    d.teklifler
      ..clear()
      ..add(o2);
    expect(o.siparisKabul(s, o2), isTrue);
    d.hammadde = 0;
    gunGecir(o);
    expect(d.dunUretim, 0, reason: 'ham madde yok');
    o.atolyeHammaddeAl(s, 30 * o.hmBirim(s) + 1);
    final gelir = s.buAy.gelir;
    gunGecir(o, 3);
    expect(d.siparisler, isEmpty);
    expect(s.buAy.gelir - gelir, greaterThan(30 * 10 * o.dolarKuru() * 0.99));
    gidisDonus(o);
    saglam(o);
  });

  test('tarım: mevsim dışında ekim olmaz, sulamasız kuraklık zarar verir, hasat rafa gelir; hayvan her gün verir', () {
    final c = oyun('Çiftçi');
    expect(c.ekimMevsimi(c.sube), isFalse, reason: 'oyun kışın başlar');
    expect(c.ekimYap(c.sube, donum: 10), isFalse);
    final b = tarimBilgisi('Çiftçi');
    expect(tarimSaglikEtkisi(b, 1, sulama: false), lessThan(0));
    expect(tarimSaglikEtkisi(b, 1, sulama: true), 0);
    expect(tarimBuyumesi(b, 1, sulama: false), lessThan(tarimBuyumesi(b, 1, sulama: true)));
    final o = oyun('Seracı');
    final s = o.sube;
    final d = o.mekanik(s) as TarimDurumu;
    expect(o.ekimYap(s, donum: 5, gubre: 1), isTrue);
    expect(o.ekimYap(s, donum: 5), isFalse, reason: 'zaten ekili');
    expect(o.mekanikDegeri, closeTo(d.maliyet, 1));
    gunGecir(o, 10);
    expect(d.buyume, inExclusiveRange(0.1, 0.4));
    expect(o.hasatEt(s), isFalse, reason: 'henüz olgun değil');
    d.buyume = 1;
    final st = s.stok, gelir = s.buAy.gelir;
    expect(o.hasatEt(s), isTrue);
    expect(d.dunUretim, greaterThan(0));
    expect(s.stok > st || s.buAy.gelir > gelir, isTrue);
    expect(d.ekiliMi, isFalse);
    expect(o.araziAl(s, 2), isTrue);
    expect(o.toplamArazi(s), 12);
    gidisDonus(o);
    final h = oyun('Süt üreticisi');
    expect(h.hayvanAl(h.sube, 3), isTrue);
    expect(h.hayvanAl(h.sube, 100), isFalse, reason: 'ahır kapasitesi');
    gunGecir(h);
    expect((h.mekanik(h.sube) as TarimDurumu).dunUretim, greaterThan(0));
    gidisDonus(h);
    saglam(h);
  });

  test('turizm: paket kontenjanı anlaşmayı aşamaz, yaz talebi kıştan yüksek, kalkışta gelir yazılır', () {
    final o = oyun('Seyahat acentesi');
    final s = o.sube;
    final d = o.mekanik(s) as TurizmDurumu;
    expect(o.otelAnlasmasiYap(s, 7, 20, garantili: false), isTrue);
    final a = d.anlasmalar.single;
    expect(o.paketOlustur(s, a, gece: 3, kontenjan: 25), isFalse);
    expect(o.paketOlustur(s, a, gece: 3, kontenjan: 15), isTrue);
    expect(o.paketOlustur(s, a, gece: 3, kontenjan: 6), isFalse, reason: 'anlaşmada 5 yer kaldı');
    final p = d.paketler.single;
    final yaz = TurPaketi(0, a.id, 7, 3, 200, 20, p.fiyat, p.maliyet, 0);
    final kis = TurPaketi(0, a.id, 7, 3, 20, 20, p.fiyat, p.maliyet, 0);
    expect(o.paketTalebi(s, yaz), greaterThan(o.paketTalebi(s, kis)));
    gunGecir(o, 5);
    expect(p.satilan, lessThanOrEqualTo(p.kontenjan));
    gidisDonus(o);
    final gelir = s.buAy.gelir;
    gunGecir(o, 6);
    expect(d.paketler, isEmpty);
    expect(d.toplamYolcu, inInclusiveRange(0, 15));
    if (d.toplamYolcu > 0) expect(s.buAy.gelir, greaterThan(gelir));
    expect(o.otelAnlasmasiYap(s, 48, 10, garantili: true), isTrue);
    final g = d.anlasmalar.last;
    final para = o.para;
    expect(o.paketOlustur(s, g, gece: 2, kontenjan: 10), isTrue);
    expect(o.para, lessThan(para), reason: 'garantili oda peşin ödenir');
    expect(o.mekanikDegeri, greaterThan(0));
    saglam(o);
  });

  test('proje: ekip işi bitirince bedel, abonelik düzenli gelir; proje sınırı ve maaş', () {
    final o = oyun('Yazılımcı');
    final s = o.sube;
    final d = o.mekanik(s) as ProjeDurumu;
    final t = Proje(900, 0, 2, 100000, o.bugun + 10);
    d.teklifler
      ..clear()
      ..add(t);
    expect(o.projeKabul(s, t), isTrue);
    gunGecir(o, 2);
    expect(d.projeler, isEmpty);
    expect(d.tamamlanan, 1);
    d
      ..aboneler = 2
      ..aylikAbonelik = 30000;
    final g = s.buAy.gelir;
    gunGecir(o);
    expect(s.buAy.gelir - g, greaterThanOrEqualTo(1000 - 1e-6));
    d.teklifler
      ..clear()
      ..addAll([for (var i = 0; i < 4; i++) Proje(950 + i, 0, 50, 1000, o.bugun + 90)]);
    for (var i = 0; i < 3; i++) {
      expect(o.projeKabul(s, d.teklifler.first), isTrue);
    }
    expect(o.projeKabul(s, d.teklifler.first), isFalse, reason: 'proje sınırı');
    final guc = o.ekipGucu(s);
    expect(o.projeCalisanAl(s), isTrue);
    expect(o.ekipGucu(s), greaterThan(guc));
    final maas = s.buAy.maas;
    gunGecir(o);
    expect(s.buAy.maas, greaterThan(maas));
    gidisDonus(o);
    saglam(o);
  });

  test('yüz elli şubede günlük mekanik hesabı hızlı ve tutarlı', () {
    final o = oyun('Bakkal', para: 1e12)..enYuksekDeger = 1e13;
    for (var i = 1; i < 150; i++) {
      final m = tumMeslekler[i % tumMeslekler.length];
      o.subeler.add(Sube(meslekAdi: m.ad, plaka: iller[i % iller.length].plaka, zincir: 'Zincir ${m.ad}', no: i ~/ 99 + 1, ay: o.ay)..stok = 40);
    }
    for (final s in o.subeler) {
      s.personel.add('mudur');
      o.mkOtoAyarla(s, true);
    }
    final sw = Stopwatch()..start();
    gunGecir(o, 3);
    expect(sw.elapsed.inSeconds, lessThan(60));
    saglam(o);
    final (y, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(y.subeler.length, o.subeler.length);
    expect(o.kaydet(DateTime(2027)).length, lessThan(1000000));
  });
}
