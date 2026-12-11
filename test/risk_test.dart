// G17: risk, sigorta ve iflas. Ağ yok; olaylar tohumludur.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/risk.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/stock.dart';

/// Butik şubesi + İstanbul deposunda 300 TL maliyetli 5000 pantolon (1,5 Mn mal).
Oyun kur({String ad = 'Deneme', int seed = 7, double para = 2e6, int depo = 1}) {
  final o = Oyun.yeni(ad, 0, meslekBul('Butik'), ilBul(34), 'Deneme', rastgele: Random(seed));
  o
    ..para = para
    ..enYuksekDeger = 1e8;
  final d = Depo(34);
  d.urunStok['Butik'] = Stok([Parti(1, 5000, 300)]);
  d.stok['Butik'] = 5000;
  d.maliyet['Butik'] = 300;
  o.depolar.add(d);
  for (final p in const [6, 35, 16, 1].take(depo - 1)) {
    final x = Depo(p);
    x.urunStok['Butik'] = Stok([Parti(1, 1000, 300)]);
    x.stok['Butik'] = 1000;
    x.maliyet['Butik'] = 300;
    o.depolar.add(x);
  }
  return o;
}

double depoStok(Oyun o) => o.depolar.first.stok['Butik'] ?? 0;

void gun(Oyun o, [int n = 1]) => o.ilerle(gunSuresi * n);

void main() {
  setUp(() => Ses.etkin = false);

  group('saf kurallar', () {
    test('risk düzeyi: kapalı, hafif, normal', () {
      expect(riskKademesi(1e6), 0);
      expect(riskKademesi(2e6), 1);
      expect(riskKademesi(2e7), 2);
    });

    test('riskZar belirli, [0,1) aralığında ve günle değişir', () {
      expect(riskZar(5, 10, 2), riskZar(5, 10, 2));
      expect(riskZar(5, 10, 2), isNot(riskZar(5, 11, 2)));
      expect(riskZar(5, 10, 2), isNot(riskZar(6, 10, 2)));
      var toplam = 0.0;
      for (var g = 0; g < 2000; g++) {
        final z = riskZar(99, g, g % 10);
        expect(z, inInclusiveRange(0, 0.999999));
        toplam += z;
      }
      expect(toplam / 2000, closeTo(0.5, 0.05));
      expect(riskTohumuUret('Ticaron', 1), riskTohumuUret('Ticaron', 1));
    });

    test('hasar tavanı: varlığın %25\'i ve şirket değerinin %12\'si; hafif düzeyde yarısı', () {
      expect(hasarTavani(varlik: 1e6, sirketDegeri: 1e9, kademe: 2), 250000);
      expect(hasarTavani(varlik: 1e9, sirketDegeri: 1e6, kademe: 2), 120000);
      expect(hasarTavani(varlik: 1e6, sirketDegeri: 1e9, kademe: 1), 125000);
      expect(hasarTavani(varlik: -5, sirketDegeri: 100, kademe: 2), 0);
    });

    test('tazminat: teminat sınırı ve muafiyet payı', () {
      expect(sigortaTazminati(zarar: 100, varlikDegeri: 1000, teminat: 2, muafiyet: 2), closeTo(95, 1e-9));
      expect(sigortaTazminati(zarar: 100, varlikDegeri: 1000, teminat: 2, muafiyet: 0), closeTo(80, 1e-9));
      expect(sigortaTazminati(zarar: 100, varlikDegeri: 100, teminat: 0, muafiyet: 2), closeTo(47.5, 1e-9), reason: 'teminat %50');
      expect(sigortaTazminati(zarar: 0, varlikDegeri: 100, teminat: 2, muafiyet: 2), 0);
    });

    test('prim: geniş teminat pahalı, yüksek muafiyet ucuz, hasar yükü ve hasarsızlık indirimi', () {
      double p({int t = 1, int m = 1, int ay = 0, int h = 0}) =>
          sigortaAylikPrimi(tur: SigortaTuru.depo, deger: 1e6, teminat: t, muafiyet: m, hasarsizAy: ay, sonYildaHasar: h);
      expect(p(t: 2), greaterThan(p(t: 0)));
      expect(p(m: 0), lessThan(p(m: 2)));
      expect(p(h: 2), greaterThan(p()));
      expect(p(ay: 12), lessThan(p()));
      expect(p(ay: 1000), closeTo(p() * 0.75, 1e-6), reason: 'indirim en çok %25');
      expect(sigortaAylikPrimi(tur: SigortaTuru.depo, deger: 0, teminat: 1, muafiyet: 1, hasarsizAy: 0, sonYildaHasar: 0), 0);
    });

    test('alacaklı payları orantılıdır ve ödenebilir tutarı aşmaz', () {
      expect(alacakliPaylari(50, [100, 100]), [25, 25]);
      expect(alacakliPaylari(1000, [100, 300]), [100, 300]);
      expect(alacakliPaylari(0, [100]), [0]);
      expect(yenidenBaslamaSermayesi(1, 3), lessThan(yenidenBaslamaSermayesi(1, 0)));
    });

    test('poliçe ve risk durumu kayıt gidiş dönüşü, bozuk veri çökmez', () {
      final r = RiskDurumu()
        ..tohum = 77
        ..sonOlayGunu = 12
        ..sokBitis = 40
        ..sokCarpan = 0.9
        ..sokAd = 'Kriz'
        ..sikintiAy = 2
        ..iflasSayisi = 1
        ..otoSatis = false;
      r.policeler.add(Police(SigortaTuru.depo, 2, 0, 5)..hasarlar.addAll([6, 9]));
      r.onlemler.add(OnlemTuru.alarm.index);
      r.gecmiseEkle(const RiskKaydi(9, 1, 'Depo', 1000, 800));
      final y = RiskDurumu()..yukle(jsonDecode(jsonEncode(r.toJson())));
      expect(jsonEncode(y.toJson()), jsonEncode(r.toJson()));
      final b = RiskDurumu()..yukle({'p': [[99, 1], 'x'], 'o': [77, 'a'], 'g': [[1]], 'sk': 5, 'h': 'x', 'b': [1]});
      expect(b.policeler, isEmpty);
      expect(b.onlemler, isEmpty);
      expect(b.gecmis, isEmpty);
    });
  });

  group('oyun', () {
    test('yeni oyuncuda riskler kapalı ve görünmez', () {
      final o = Oyun.yeni('Deneme', 0, meslekBul('Butik'), ilBul(34), 'Deneme', rastgele: Random(7));
      expect(o.riskKademe, 0);
      expect(o.riskAcik, isFalse);
      gun(o, 40);
      expect(o.riskDurumu.gecmis, isEmpty);
      expect(o.riskTalep, 1.0);
    });

    test('tohumlu olaylar: aynı oyun aynı olayları yaşar, çevrimdışı ilerleme aynı', () {
      final a = kur(depo: 5), b = kur(depo: 5);
      a.banka.krediAc(5e5, 36);
      b.banka.krediAc(5e5, 36);
      a.ilerle(gunSuresi * 360);
      b.ilerle(gunSuresi * 360);
      String ozet(Oyun o) => jsonEncode([for (final k in o.riskDurumu.gecmis) k.toJson()]);
      expect(a.riskDurumu.gecmis, isNotEmpty, reason: '360 günde en az bir olay beklenir');
      expect(ozet(a), ozet(b));
      expect(a.para, closeTo(b.para, 1e-6));
      expect(a.riskDurumu.toplamHasar, closeTo(b.riskDurumu.toplamHasar, 1e-6));
      // Çevrimdışı: aynı adımlar, aynı sonuç.
      final x = kur(depo: 5), y = kur(depo: 5);
      x.cevrimdisi(const Duration(minutes: 60));
      y.ilerle(3600);
      expect(ozet(x), ozet(y));
      expect(x.riskDurumu.sonOlayGunu, y.riskDurumu.sonOlayGunu);
    });

    test('hasar tavanı: tek olay şirket değerinin %12\'sini geçmez, mal tükenmez', () {
      final o = kur(para: 1e6);
      final dv = o.deger, stok0 = depoStok(o);
      final k = o.riskOlayiZorla(RiskTuru.urunHasari, siddet: 1.0);
      expect(k, isNotNull);
      expect(k!.zarar, lessThanOrEqualTo(0.12 * dv + 500), reason: 'tam sayı birim yuvarlaması payı');
      expect(k.zarar, greaterThan(0));
      expect(depoStok(o), greaterThan(stok0 * 0.5), reason: 'tek olayda her şey kaybedilmez');
      expect(o.riskDurumu.ayHasar, closeTo(k.zarar, 1));
      expect(o.kasaFarki.abs(), lessThan(1));
    });

    test('yangın: stok düşer, onarım kasadan çıkar, para eksiye düşmez', () {
      final o = kur(para: 50000);
      final p0 = o.para, stok0 = o.sube.stok;
      final k = o.riskOlayiZorla(RiskTuru.yangin, siddet: 0.1);
      expect(k, isNotNull);
      expect(o.sube.stok, lessThan(stok0));
      expect(o.para, greaterThanOrEqualTo(0));
      expect(o.para, lessThan(p0), reason: 'onarım gideri');
      expect(o.kasaFarki.abs(), lessThan(1));
    });

    test('sigorta: bekleme süresinde ödemez, sonra tazminat öder (muafiyet payı sende)', () {
      final o = kur();
      expect(o.policeAl(SigortaTuru.depo, 2, 2), isNull);
      expect(o.policeAl(SigortaTuru.depo, 2, 2), isNotNull, reason: 'aynı poliçe ikinci kez alınmaz');
      final bekleme = o.riskOlayiZorla(RiskTuru.urunHasari, siddet: 0.05)!;
      expect(bekleme.tazminat, 0, reason: '7 gün bekleme');
      // Bekleme bitsin (olaylar kendiliğinden de olabilir; yalnız poliçeyi kontrol ederiz).
      gun(o, 8);
      final p = o.riskDurumu.police(SigortaTuru.depo)!;
      expect(p.gecerli(o.bugun), isTrue);
      final para0 = o.para;
      final k = o.riskOlayiZorla(RiskTuru.urunHasari, siddet: 0.05)!;
      expect(k.zarar, greaterThan(0));
      expect(k.tazminat, closeTo(k.zarar * 0.95, 2));
      expect(o.para, greaterThan(para0 - k.zarar), reason: 'tazminat kasaya girdi');
      expect(o.riskDurumu.toplamTazminat, greaterThan(0));
      expect(o.kasaFarki.abs(), lessThan(1));
      expect(o.muhasebe.defter.giris['sigorta'] ?? 0, greaterThan(0));
    });

    test('kötü kullanım: hasardan sonra ayar kilitlenir; kapsam dışı olay ödenmez', () {
      final o = kur();
      o.policeAl(SigortaTuru.depo, 2, 2);
      gun(o, 8);
      o.riskOlayiZorla(RiskTuru.urunHasari, siddet: 0.05);
      expect(o.policeDegistir(SigortaTuru.depo, 0, 0), isNotNull, reason: 'hasardan sonra 30 gün kilit');
      expect(o.riskDurumu.police(SigortaTuru.depo)!.hasarsizAy, 0);
      // Fabrika poliçesi depo hasarını karşılamaz.
      final p = Police(SigortaTuru.fabrika, 2, 2, 0);
      expect(SigortaTuru.fabrika.bilgi.kapsam.contains(RiskTuru.urunHasari), isFalse);
      expect(p.gecerli(100), isTrue);
    });

    test('prim ödenmezse poliçe askıya alınır ve ödemez', () {
      final o = kur();
      o.policeAl(SigortaTuru.depo, 2, 2);
      o.riskDurumu.sonOlayGunu = 1 << 30;
      gun(o, 29);
      o.para = -5e5;
      gun(o, 2);
      final p = o.riskDurumu.police(SigortaTuru.depo)!;
      expect(p.askida, isTrue);
      expect(p.gecerli(o.bugun), isFalse);
    });

    test('önlem olasılığı düşürür; kasa yoksa alınmaz', () {
      final o = kur();
      final once = o.riskOlasiligi(RiskTuru.hirsizlik);
      final fiyat = o.onlemFiyati(OnlemTuru.alarm);
      final p0 = o.para;
      expect(o.onlemAl(OnlemTuru.alarm), isTrue);
      expect(o.para, closeTo(p0 - fiyat, 1));
      expect(o.riskOlasiligi(RiskTuru.hirsizlik), lessThan(once));
      expect(o.onlemAl(OnlemTuru.alarm), isFalse);
      final y = kur(para: 10);
      expect(y.onlemAl(OnlemTuru.yanginSistemi), isFalse);
    });

    test('talep şoku: talep düşer, süre bitince geri döner', () {
      final o = kur();
      final t0 = o.talep(o.sube);
      final k = o.riskOlayiZorla(RiskTuru.talepDususu, siddet: 1.0);
      expect(k, isNotNull);
      expect(o.riskTalep, lessThan(1.0));
      expect(o.riskTalep, greaterThanOrEqualTo(0.7));
      expect(o.talep(o.sube), lessThan(t0));
      o.riskDurumu.sonOlayGunu = 1 << 30;
      gun(o, 40);
      expect(o.riskTalep, 1.0);
    });

    test('kredi zorluğu kredi notunu düşürür ama 350 altına indirmez', () {
      final o = kur();
      o.banka.krediAc(1e6, 12);
      final n0 = o.banka.krediNotu;
      o.riskOlayiZorla(RiskTuru.krediZorlugu);
      expect(o.banka.krediNotu, lessThan(n0));
      expect(o.banka.krediNotu, greaterThanOrEqualTo(350));
    });

    test('borç yapılandırma, varlık satışı ve küçülme', () {
      final o = kur(para: 0);
      o.banka.krediAc(3e6, 12);
      expect(o.yapilandirilabilirKredi, 1);
      expect(o.borcYapilandir(), 1);
      expect(o.banka.krediler.single.yapilandi, isTrue);
      expect(o.borcYapilandir(), 0, reason: 'her kredi bir kez');
      o.sube
        ..mulk = true
        ..mulkDegeri = 2e6;
      final l = o.varlikSatisListesi();
      expect(l.map((v) => v.id), contains('m0'));
      final p0 = o.para;
      expect(o.varlikSat('m0'), isNull);
      expect(o.sube.mulk, isFalse);
      expect(o.para, greaterThan(p0 + 1.9e6));
      expect(o.varlikSat('m0'), isNotNull, reason: 'artık satılık değil');
      expect(o.varlikSat('zz'), isNotNull);
      o.sube
        ..seviye = 3
        ..yatirim = 5e6;
      final q0 = o.para;
      expect(o.subeKucult(o.sube), isNull);
      expect(o.sube.seviye, 2);
      expect(o.para, greaterThan(q0));
      expect(o.subeKucult(Sube(meslekAdi: 'Butik', plaka: 34, zincir: 'x')), isNotNull);
      expect(o.kasaFarki.abs(), lessThan(1));
    });

    test('borç ödeme: gecikmiş kredi önce, nakit eksiye düşmez', () {
      final o = kur(para: 1e6);
      final k1 = o.banka.krediAc(2e6, 12), k2 = o.banka.krediAc(2e6, 12)..gecikme = 1;
      final odenen = o.riskBorcOde(5e5);
      expect(odenen, closeTo(5e5, 1));
      expect(k2.kalan, closeTo(2e6 - 5e5, 1));
      expect(k1.kalan, 2e6);
      expect(o.para, closeTo(5e5, 1));
      expect(o.riskBorcOde(1e9), lessThanOrEqualTo(5e5 + 1));
      expect(o.para, greaterThanOrEqualTo(0));
      expect(o.kasaFarki.abs(), lessThan(1));
    });

    test('haciz zinciri: ödenmeyen kredi için bina otomatik satılır', () {
      final o = kur(para: 0);
      o.sube
        ..mulk = true
        ..mulkDegeri = 5e6;
      o.banka.krediAc(8e6, 12);
      o.riskDurumu
        ..sikintiAy = 1
        ..sonOlayGunu = 1 << 30;
      gun(o, 31);
      expect(o.riskDurumu.sikintiAy, greaterThanOrEqualTo(2));
      expect(o.sube.mulk, isFalse, reason: 'varlık satışı borca mahsup edildi');
      expect(o.para, greaterThanOrEqualTo(-1e6));
    });

    test('iflas: şartlar yokken yapılamaz; sonra borç silinir, dükkân kalır, soğuma işler', () {
      final o = kur(para: 1e5);
      expect(o.iflasUygun, isFalse);
      expect(o.iflasEt(), isNotNull);
      o.banka.krediAc(4e7, 24);
      o.riskDurumu.sikintiAy = 2;
      expect(o.iflasUygun, isTrue);
      expect(o.borcSikintisiSeviyesi, 3);
      final deger0 = o.deger, sube0 = o.subeler.length;
      expect(o.iflasEt(), isNull);
      expect(o.banka.krediler, isEmpty);
      expect(o.banka.toplamBorc, 0);
      expect(o.banka.krediNotu, lessThanOrEqualTo(250));
      expect(o.banka.takipte(o.ay), isTrue);
      expect(o.riskDurumu.iflasSayisi, 1);
      expect(o.subeler.length, sube0, reason: 'dükkânlar kalır');
      expect(o.para, greaterThanOrEqualTo(yenidenBaslamaSermayesi(o.endeks, 0) * 0.5));
      expect(o.deger, greaterThan(deger0), reason: 'borç silindi');
      expect(o.kasaFarki.abs(), lessThan(1));
      // Soğuma: hemen tekrar yapılamaz.
      o.banka.krediAc(4e7, 24);
      o.riskDurumu.sikintiAy = 2;
      expect(o.iflasUygun, isFalse);
    });

    test('iflasta alacaklılara varlıklar paylaştırılır (bina satılır)', () {
      final o = kur(para: 0);
      o.sube
        ..mulk = true
        ..mulkDegeri = 3e6;
      o.banka.krediAc(4e7, 24);
      o.riskDurumu.sikintiAy = 2;
      expect(o.iflasEt(), isNull);
      expect(o.sube.mulk, isFalse);
      expect(o.banka.krediler, isEmpty);
    });

    test('kayıt gidiş dönüş ve eski kayıt', () {
      final o = kur();
      o.policeAl(SigortaTuru.depo, 2, 0);
      o.onlemAl(OnlemTuru.alarm);
      o.riskOlayiZorla(RiskTuru.talepDususu);
      o.riskOlayiZorla(RiskTuru.urunHasari, siddet: 0.05);
      gun(o, 2);
      final veri = o.kaydet(DateTime.now());
      expect(jsonDecode(veri), contains('rk'));
      final y = Oyun.yukle(veri).$1;
      expect(jsonEncode(y.riskDurumu.toJson()), jsonEncode(o.riskDurumu.toJson()));
      expect(y.riskDurumu.police(SigortaTuru.depo)?.muafiyet, 0);
      expect(y.onlemVar(OnlemTuru.alarm), isTrue);
      expect(veri.length, lessThan(190000), reason: 'bulut kaydı sınırı');
      final eski = jsonDecode(veri) as Map<String, dynamic>;
      eski.remove('rk');
      final z = Oyun.yukle(jsonEncode(eski)).$1;
      expect(z.riskDurumu.bos, isTrue);
      expect(z.riskDurumu.policeler, isEmpty);
    });
  });
}
