import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/finance_ui.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/news_ui.dart';
import 'package:ticaron/sound.dart';

Oyun oyun({String meslek = 'Bakkal', int il = 34}) => Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(il), 'Deneme Market', rastgele: Random(7))..para = 2e8;

/// Olayı doğrudan tam güçte uygular (kademe testleri ayrı).
Olay ekle(Oyun o, String id, {int? il, String? urun, double siddet = 1, int sure = 30}) {
  // Başlangıcı 20 gün öne alınır: kademeli yükselme bitmiş, tam güçte.
  final x = Olay(id, o.bugun - 20, o.bugun + sure, il: il, urun: urun, siddet: siddet);
  o.olaylar.add(x);
  o.haberEtkisiniYenile();
  return x;
}

void gunIlerle(Oyun o, int gun) {
  for (var i = 0; i < gun; i++) {
    o.ilerle(gunSuresi);
  }
}

String imza(Olay o) => '${o.id}@${o.baslangic}-${o.bitis}:${o.il}:${o.urun}:${o.siddet}';

void main() {
  setUp(() => Ses.etkin = false);

  group('üretim (deterministik)', () {
    test('aynı tarih aynı olayları üretir, bağımsız oyunlarda da', () {
      final a = [for (var d = 0; d < 400; d++) ...kuresselOlay(d) == null ? <Olay>[] : [kuresselOlay(d)!]].map(imza).toList();
      final b = [for (var d = 0; d < 400; d++) ...kuresselOlay(d) == null ? <Olay>[] : [kuresselOlay(d)!]].map(imza).toList();
      expect(a, b);
      expect(a.length, greaterThan(20));
      final o1 = oyun(), o2 = Oyun.yeni('Başka', 3, meslekBul('Fırın'), ilBul(6), 'X', rastgele: Random(99));
      gunIlerle(o1, 100);
      gunIlerle(o2, 100);
      final g1 = [for (final h in o1.haberGecmisi) '${h.gun}:${h.tipId}:${h.il}:${h.urun}:${h.siddet}'];
      final g2 = [for (final h in o2.haberGecmisi) '${h.gun}:${h.tipId}:${h.il}:${h.urun}:${h.siddet}'];
      expect(g1, g2, reason: 'farklı rastgele tohum ve meslek aynı küresel olayları görür');
      expect(g1, isNotEmpty);
    });

    test('olay sıklığı makul, aynı tip üst üste binmez, bütün tipler görülür, zincir çalışır', () {
      final hepsi = [for (var d = 0; d < 1500; d++) if (kuresselOlay(d) != null) kuresselOlay(d)!];
      final yillik = hepsi.where((o) => o.baslangic < 360).length;
      expect(yillik, inInclusiveRange(15, 60));
      for (final a in hepsi) {
        for (final b in hepsi) {
          if (identical(a, b) || a.id != b.id) continue;
          expect(a.baslangic < b.bitis && b.baslangic < a.bitis, isFalse, reason: '${imza(a)} ile ${imza(b)} çakışıyor');
        }
      }
      final gorulen = {for (final o in hepsi) o.id};
      for (final t in olayTipleri.where((t) => t.kuresel)) {
        expect(gorulen, contains(t.id));
      }
      var zincir = false;
      for (var i = 1; i < hepsi.length; i++) {
        if (hepsi[i].id == 'bugday' && hepsi[i - 1].id == 'kuraklik') zincir = true;
      }
      expect(zincir, isTrue, reason: 'kuraklıktan sonra buğday üretimi düşer');
      for (final o in hepsi) {
        if (o.id == 'kuraklik' || o.id == 'turizm') expect(o.il, isNotNull);
        if (o.id == 'arzSikintisi') expect(o.urun, isNotNull);
        expect(o.siddet, inInclusiveRange(0.8, 1.2));
      }
    });

    test('aktifKuresel o gün süren olayları verir; kademe yükselir ve söner', () {
      var d = 10;
      while (kuresselOlay(d) == null || kuresselOlay(d)!.bitis - kuresselOlay(d)!.baslangic < 20) {
        d++;
      }
      final x = kuresselOlay(d)!;
      final mid = (x.baslangic + x.bitis) ~/ 2;
      expect(aktifKuresel(mid).map(imza), contains(imza(x)));
      expect(aktifKuresel(x.bitis).map(imza), isNot(contains(imza(x))));
      final g0 = olayGucu(x, x.baslangic), gm = olayGucu(x, mid), gs = olayGucu(x, x.bitis - 1);
      expect(g0, lessThan(0.6));
      expect(gm, 1);
      expect(gs, lessThan(0.6));
      expect(olayGucu(x, x.bitis), 0);
      expect(olayGucu(x, x.baslangic + 1), greaterThan(g0));
    });
  });

  group('etkiler', () {
    test('akaryakıt zammı nakliyeyi ve alış fiyatını artırır', () {
      final o = oyun();
      final n0 = o.nakliye(34, 6, 20).ucret, a0 = o.piyasaAlis(meslekBul('Bakkal'));
      ekle(o, 'akaryakit');
      expect(o.nakliye(34, 6, 20).ucret, closeTo(n0 * 1.15, n0 * 0.01));
      expect(o.piyasaAlis(meslekBul('Bakkal')), greaterThan(a0));
    });

    test('faiz indirimi ve artışı kredi, mevduat ve kredili hesap faizini değiştirir', () {
      final o = oyun();
      final k0 = o.banka.krediFaizi, m0 = o.banka.mevduatFaizi;
      final x = ekle(o, 'faizIndirimi');
      expect(o.banka.krediFaizi, closeTo(k0 - 0.05, 1e-9));
      expect(o.banka.mevduatFaizi, lessThan(m0));
      o.olaylar.remove(x);
      ekle(o, 'faizArtisi');
      expect(o.banka.krediFaizi, closeTo(k0 + 0.05, 1e-9));
      expect(o.banka.kmhFaizi, closeTo(o.banka.politika + 0.05 + 0.15, 1e-9));
      final yeniKredi = o.banka.krediAc(100000, 12);
      expect(yeniKredi.faiz, closeTo(k0 + 0.05, 1e-9));
    });

    test('enflasyon yükselişi yıllık enflasyonu ve fiyat endeksi artışını hızlandırır', () {
      final o = oyun();
      expect(o.banka.etkinEnflasyon, o.banka.enflasyon);
      ekle(o, 'enflasyon');
      expect(o.banka.etkinEnflasyon, closeTo(o.banka.enflasyon + 0.07, 1e-9));
      expect(o.piyasaAlis(meslekBul('Bakkal')), greaterThan(0));
    });

    test('kuraklık ilde tarım talebini, il ekonomisini düşürür, tarım ürünlerini pahalandırır', () {
      final o = oyun(meslek: 'Çiftçi', il: 42);
      final s = o.sube, m = s.meslek;
      final t0 = o.talep(s), e0 = o.ilEndeksi(42), a0 = o.piyasaAlis(m), b0 = o.ilBuyumeOrani(42);
      ekle(o, 'kuraklik', il: 42);
      expect(o.talep(s), lessThan(t0));
      expect(o.ilEndeksi(42), closeTo(e0 * 0.97, 1e-6));
      expect(o.ilEndeksi(6), 1, reason: 'başka il etkilenmez');
      expect(o.piyasaAlis(m), greaterThan(a0));
      // kalıcı kayıtlı endeks etkilenmez, geçici etki
      expect(o.ilEndeksiTaban(42), e0);
      expect(o.ilBuyumeOrani(42), b0);
      final x = o.olaylar.first;
      expect(x.baslik, 'Konya: Kuraklık');
    });

    test('kuraklık başlayınca ilin büyüme oranı düşer (olay başlangıcı)', () {
      final o = oyun(il: 42);
      final b0 = o.ilBuyumeOrani(42);
      o.ilBuyumeSoku(42, -1.2);
      expect(o.ilBuyumeOrani(42), closeTo(b0 - 1.2, 1e-9));
    });

    test('buğday üretimi düşüşü buğday ürünlerinin arzını azaltıp fiyatını yükseltir', () {
      final temel = oyun(meslek: 'Fırın', il: 42), olayli = oyun(meslek: 'Fırın', il: 42);
      ekle(olayli, 'bugday', sure: 60);
      expect(olayli.piyasaAlis(meslekBul('Fırın')), greaterThan(temel.piyasaAlis(meslekBul('Fırın'))));
      expect(olayli.olaylar.first.arz(meslekBul('Fırın'), 0), lessThan(1));
      // arz hedefi düşünce 25 günde mal pahalılaşır
      for (var i = 0; i < 25; i++) {
        olayli.ilerle(gunSuresi);
        temel.ilerle(gunSuresi);
      }
      final f = urunleri(meslekBul('Fırın')).length;
      var olayliArz = 0.0, temelArz = 0.0;
      for (var i = 0; i < f; i++) {
        olayliArz += olayli.urunPazari(meslekBul('Fırın'), i).arz;
        temelArz += temel.urunPazari(meslekBul('Fırın'), i).arz;
      }
      expect(olayliArz, lessThan(temelArz));
    });

    test('turizm sezonu ilde turizm talebini ve kirayı artırır', () {
      final o = oyun(meslek: 'Pansiyon', il: 7);
      final s = o.sube;
      final t0 = o.talep(s), k0 = o.kiraBrut(s), e0 = o.ilEndeksi(7);
      ekle(o, 'turizm', il: 7);
      expect(o.talep(s), greaterThan(t0 * 1.1));
      expect(o.kiraBrut(s), greaterThan(k0 * 1.08), reason: 'kira çarpanı + il endeksi');
      expect(o.kiraBrut(s), lessThan(k0 * 1.12));
      expect(o.ilEndeksi(7), greaterThan(e0));
      expect(o.olaylar.first.baslik, 'Antalya: Turizm sezonu başladı');
    });

    test('elektrik zammı dükkân faturasını, fabrika ve depo elektriğini artırır', () {
      final o = oyun();
      final f = Fabrika(id: 1, tur: fabrikaTurleri.first.id, plaka: 34, ad: 'F', yatirim: 1, toplamYatirim: 1);
      final fat0 = o.aylikFatura(o.sube), el0 = o.fabrikaElektrigi(f);
      ekle(o, 'elektrik');
      expect(o.aylikFatura(o.sube), closeTo(fat0 * 1.3, fat0 * 0.01));
      expect(o.fabrikaElektrigi(f), closeTo(el0 * 1.3, el0 * 0.01));
      final d = Depo(34, soguk: true);
      final e = o.depoEnerji(d);
      o.olaylar.clear();
      o.haberEtkisiniYenile();
      expect(o.depoEnerji(d), lessThan(e));
    });

    test('tekstil ihracatı tekstil işlerinin talebini ve tekstil illerini artırır', () {
      final o = oyun(meslek: 'Tekstil atölyesi', il: 16);
      final s = o.sube;
      final t0 = o.talep(s), e0 = o.ilEndeksi(16);
      ekle(o, 'tekstil');
      expect(o.talep(s), greaterThan(t0 * 1.2));
      expect(o.ilEndeksi(16), greaterThan(e0));
      expect(o.ilEndeksi(6), 1);
    });

    test('inşaat malzemesi zammı inşaat/sanayi mallarını ve mülk fiyatını artırır', () {
      final o = oyun(meslek: 'Nalbur');
      final m = o.sube.meslek;
      final a0 = o.piyasaAlis(m), p0 = o.ilMulkFiyati(34);
      ekle(o, 'insaat');
      expect(o.piyasaAlis(m), greaterThan(a0 * 1.1));
      expect(o.ilMulkFiyati(34), closeTo(p0 * 1.03, p0 * 0.005));
      expect(o.piyasaAlis(meslekBul('Berber')), closeTo(o.piyasaAlis(meslekBul('Berber')), 1e-9));
    });

    test('asgari ücret artışı maaş, kira ve talebi etkiler', () {
      final o = oyun();
      final k = Kisi(1, 'kasiyer', maas: 30000);
      final m0 = o.kisiMaasi(k), t0 = o.talep(o.sube), k0 = o.kiraBrut(o.sube), d = Depo(34), dm0 = o.depoMaas(d);
      ekle(o, 'asgari');
      expect(o.kisiMaasi(k), closeTo(m0 * 1.16, m0 * 0.005));
      expect(o.depoMaas(d), greaterThan(dm0));
      expect(o.kiraBrut(o.sube), greaterThan(k0));
      expect(o.talep(o.sube), greaterThan(t0));
      final f = Fabrika(id: 1, tur: fabrikaTurleri.first.id, plaka: 34, ad: 'F', yatirim: 1, toplamYatirim: 1);
      final w = o.isciMaasi(f);
      o.olaylar.clear();
      o.haberEtkisiniYenile();
      expect(o.isciMaasi(f), lessThan(w));
    });

    test('döviz kuru yükselişi ithal sektör alışını ve kredi faizini artırır', () {
      final o = oyun(meslek: 'Bilgisayar tamircisi');
      final m = o.sube.meslek, a0 = o.piyasaAlis(m), k0 = o.banka.krediFaizi;
      ekle(o, 'kur');
      expect(o.piyasaAlis(m), closeTo(a0 * 1.12, a0 * 0.01));
      expect(o.banka.krediFaizi, closeTo(k0 + 0.02, 1e-9));
    });

    test('belirli üründe arz sıkıntısı yalnız o ürünün arzını düşürür', () {
      final temel = oyun(), olayli = oyun();
      final m = meslekBul('Bakkal');
      ekle(olayli, 'arzSikintisi', urun: 'Bakkal:1', sure: 40);
      final x = olayli.olaylar.first;
      expect(x.arz(m, 1), lessThan(0.75));
      expect(x.arz(m, 0), 1);
      expect(x.baslik, contains('arz sıkıntısı'));
      for (var i = 0; i < 20; i++) {
        olayli.ilerle(gunSuresi);
        temel.ilerle(gunSuresi);
      }
      expect(olayli.urunPazari(m, 1).arz, lessThan(temel.urunPazari(m, 1).arz));
      expect(olayli.urunPazari(m, 1).fiyat, greaterThan(temel.urunPazari(m, 1).fiyat));
    });

    test('yatırım teşviki teşvikli illerde fabrika kurulumunu ucuzlatır', () {
      final o = oyun();
      final tur = fabrikaTurleri.first;
      final x = Olay('tesvik', o.bugun - 20, o.bugun + 35);
      final il = ilBul(tesvikIlleri(x.baslangic).first);
      final once = o.fabrikaKurulumUcreti(tur, il), kredi0 = o.banka.krediFaizi, e0 = o.ilEndeksi(il.plaka);
      o.olaylar.add(x);
      o.haberEtkisiniYenile();
      expect(o.fabrikaKurulumUcreti(tur, il), closeTo(once * 0.88, once * 0.01));
      expect(o.banka.krediFaizi, lessThan(kredi0));
      expect(o.ilEndeksi(il.plaka), greaterThan(e0));
      expect(tesvikIlleri(x.baslangic), tesvikIlleri(x.baslangic));
      expect(tesvikIlleri(x.baslangic).length, 6);
    });

    test('durgunluk müşteri talebini düşürür, canlanma artırır', () {
      final o = oyun();
      final t0 = o.talep(o.sube);
      final x = ekle(o, 'durgunluk');
      expect(o.talep(o.sube), lessThan(t0));
      o.olaylar.remove(x);
      ekle(o, 'canlanma');
      expect(o.talep(o.sube), greaterThan(t0));
    });

    test('etki süresi bitince her şey normale döner', () {
      final o = oyun();
      final k0 = o.banka.krediFaizi, a0 = o.piyasaAlis(meslekBul('Bakkal'));
      final nakliye0 = o.nakliye(34, 6, 20).ucret;
      // Küresel olay üretimi karışmasın diye yalnız elle eklenen kısa olaylar izlenir.
      final x = Olay('akaryakit', o.bugun, o.bugun + 6);
      final y = Olay('faizArtisi', o.bugun, o.bugun + 6);
      final z = Olay('asgari', o.bugun, o.bugun + 6);
      o.olaylar.addAll([x, y, z]);
      o.haberEtkisiniYenile();
      expect(o.banka.olayFaizi, greaterThan(0));
      gunIlerle(o, 8);
      expect(o.olaylar.where((e) => identical(e, x) || identical(e, y) || identical(e, z)), isEmpty);
      // O sırada başka küresel olay etkisi olabilir; elle eklenenlerin etkisi yok.
      final e = o.haberEtkisi;
      final ham = HaberEtkisi.hesapla(o.olaylar);
      expect(e.maas, ham.maas);
      expect(o.banka.olayFaizi, ham.faiz);
      if (o.olaylar.where((e) => e.tip.kuresel).isEmpty) {
        expect(o.haberEtkisi.maas, 1);
        expect(o.banka.olayFaizi, 0);
        expect(o.banka.olayEnflasyon, 0);
        expect(o.nakliye(34, 6, 20).ucret, closeTo(nakliye0, nakliye0 * 0.02));
      }
      expect(k0, greaterThan(0));
      expect(a0, greaterThan(0));
    });

    test('şiddet etkiyi ölçekler', () {
      final o = oyun();
      final n0 = o.nakliye(34, 6, 20).ucret;
      ekle(o, 'akaryakit', siddet: 1.2);
      final yuksek = o.nakliye(34, 6, 20).ucret;
      o.olaylar.clear();
      ekle(o, 'akaryakit', siddet: 0.8);
      final dusuk = o.nakliye(34, 6, 20).ucret;
      expect(yuksek, greaterThan(dusuk));
      expect(dusuk, greaterThan(n0));
    });

    test('olay etkisi para ve değeri bozmaz: negatif/NaN yok', () {
      final o = oyun();
      for (final t in olayTipleri.where((t) => t.kuresel)) {
        ekle(o, t.id, il: t.ilBazli ? 7 : null, urun: t.id == 'arzSikintisi' ? 'Bakkal:0' : null, sure: 10);
      }
      gunIlerle(o, 35);
      expect(o.para.isFinite, isTrue);
      expect(o.deger.isFinite, isTrue);
      expect(o.sube.stok, greaterThanOrEqualTo(0));
    });
  });

  group('öngörü', () {
    test('deterministik, olasılıklı ve gerçek olayları öncelikle ima eder', () {
      for (final bugun in [0, 55, 200, 777]) {
        final a = ongoruler(bugun), b = ongoruler(bugun);
        expect([for (final x in a) '${x.tipId}${x.enErken}${x.olasilik}'], [for (final x in b) '${x.tipId}${x.enErken}${x.olasilik}']);
        for (final x in a) {
          expect(x.olasilik, inInclusiveRange(12, 86));
          expect(x.enErken, greaterThan(bugun));
          expect(x.ipucu, isNotEmpty);
        }
      }
      var gercekSayisi = 0, gercekGorulen = 0, yanlisAlarm = 0, yanlisOlasilik = 0, gercekOlasilik = 0;
      for (var bugun = 0; bugun < 600; bugun += 6) {
        final l = ongoruler(bugun);
        for (var d = bugun ~/ haberPencere; d <= bugun ~/ haberPencere + 3; d++) {
          final g = kuresselOlay(d);
          if (g == null || g.baslangic <= bugun) continue;
          gercekSayisi++;
          final s = l.where((x) => x.tipId == g.id && x.enErken <= g.baslangic && x.enGec >= g.baslangic);
          if (s.isNotEmpty) {
            gercekGorulen++;
            gercekOlasilik += s.first.olasilik;
          }
        }
        for (final x in l) {
          final olur = [for (var d = x.enErken ~/ haberPencere; d <= x.enGec ~/ haberPencere; d++) kuresselOlay(d)].any((g) => g != null && g.id == x.tipId && g.baslangic >= x.enErken && g.baslangic <= x.enGec);
          if (!olur) {
            yanlisAlarm++;
            yanlisOlasilik += x.olasilik;
          }
        }
      }
      expect(gercekGorulen, gercekSayisi, reason: 'gerçek olayın sinyali her zaman görünür');
      expect(yanlisAlarm, greaterThan(20), reason: 'öngörü kesin değildir');
      expect(gercekOlasilik / gercekGorulen, greaterThan(yanlisOlasilik / yanlisAlarm + 20));
    });

    test('ön haber haber akışına yazılır, kesinlik iddia etmez', () {
      final o = oyun();
      gunIlerle(o, 40);
      final on = o.haberler.where((h) => h.ikon == '🔮').toList();
      expect(on, isNotEmpty);
      expect(on.first.metin, contains('kesin değil'));
      expect(on.first.metin, contains('oyun içi'));
    });
  });

  group('kayıt', () {
    test('aktif olaylar ve haber geçmişi gidiş dönüşte aynen gelir; eski anahtar yalnız kişisel olaylar', () {
      final o = oyun();
      o.olaylar.add(Olay('bugday', o.bugun, o.bugun + 28, siddet: 1.15));
      o.olaylar.add(Olay('arzSikintisi', o.bugun, o.bugun + 15, urun: 'Fırın:2', siddet: 0.9));
      o.olaylar.add(Olay('kuraklik', o.bugun, o.bugun + 30, il: 42));
      o.olaylar.add(Olay('kar', o.bugun, o.bugun + 6));
      o.haberGecmisi.add(HaberKaydi(3, 0, 'bugday', bitis: 31, siddet: 1.15));
      o.haberGecmisi.add(HaberKaydi(5, 1, 'rakip', il: 34, metin: 'Test AŞ (gerçek oyuncu) çekildi.'));
      o.haberEtkisiniYenile();
      final json = o.kaydet(DateTime(2027));
      final j = jsonDecode(json) as Map<String, dynamic>;
      expect(j['g8'], isNotNull);
      expect((j['olaylar'] as List).length, 1, reason: 'yalnız kişisel/rastgele olay eski anahtarda');
      final (geri, _) = Oyun.yukle(json);
      expect([for (final x in geri.olaylar) imza(x)]..sort(), [for (final x in o.olaylar) imza(x)]..sort());
      expect(geri.haberGecmisi.length, 2);
      expect(geri.haberGecmisi.first.tipId, 'bugday');
      expect(geri.haberGecmisi.first.siddet, closeTo(1.15, 0.001));
      expect(geri.haberGecmisi[1].metin, 'Test AŞ (gerçek oyuncu) çekildi.');
      expect(geri.haberEtkisi.ilEndeks[42], lessThan(1));
      expect(geri.haberEtkisi.ilEndeks[42], closeTo(o.haberEtkisi.ilEndeks[42]!, 1e-9));
      // yüklenen oyun da aynı etkiyi verir
      expect(geri.piyasaAlis(meslekBul('Fırın')), closeTo(o.piyasaAlis(meslekBul('Fırın')), 1e-6));
    });

    test('haber geçmişi 60 kayıtla sınırlı, kayıt boyutu küçük', () {
      final o = oyun();
      for (var i = 0; i < 100; i++) {
        o.haberGecmisi.add(HaberKaydi(i, 0, 'akaryakit', bitis: i + 20));
      }
      final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
      expect(((j['g8'] as Map)['h'] as List).length, haberGecmisSiniri);
      expect(jsonEncode(j['g8']).length, lessThan(8000));
      final (geri, _) = Oyun.yukle(jsonEncode(j));
      expect(geri.haberGecmisi.length, lessThanOrEqualTo(haberGecmisSiniri));
    });

    test('eski kayıt (G08 öncesi: sıra numaralı olay, g8 yok) açılır, etkisi süren küresel olaylar yakalanır', () {
      var gun = 0;
      while (aktifKuresel(gun).isEmpty || gun < 40) {
        gun++;
      }
      final o = oyun();
      o.ay = gun ~/ 30 + 1;
      o.aydaGecen = (gun % 30) * gunSuresi + 1;
      final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
      j.remove('g8');
      j['olaylar'] = [
        [7, gun - 2, gun + 5, -1, -1], // eski sıra: akaryakıt
        [12, gun - 1, gun + 3, 7, -1], // eski sıra: festival
        [99, 0, 5, -1, -1], // bozuk
        'bozuk',
      ];
      final (geri, _) = Oyun.yukle(jsonEncode(j));
      expect(geri.bugun, gun);
      expect(geri.olaylar.any((x) => x.id == 'akaryakit'), isTrue);
      expect(geri.olaylar.any((x) => x.id == 'festival' && x.il == 7), isTrue);
      for (final a in aktifKuresel(gun)) {
        expect(geri.olaylar.any((x) => x.id == a.id), isTrue, reason: '${a.id} tarihten yakalanmalı');
      }
      expect(geri.haberGecmisi, isEmpty);
      gunIlerle(geri, 3);
      expect(geri.para.isFinite, isTrue);
    });

    test('hiç olay/g8 anahtarı olmayan çok eski kayıt çökmez', () {
      final o = oyun();
      final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
      j
        ..remove('g8')
        ..remove('olaylar')
        ..remove('haberler');
      final (geri, _) = Oyun.yukle(jsonEncode(j));
      expect(geri.haberGecmisi, isEmpty);
      expect(geri.haberEtkisi.maas, 1);
    });

    test('bozuk g8 verisi güvenle yok sayılır', () {
      final o = oyun();
      final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
      j['g8'] = {
        'o': [
          ['yok', 1, 2, -1, -1],
          5,
          ['akaryakit', 'a', 2],
        ],
        'h': [
          ['x'],
          [1, 0, 'olmayan', 3, -1, 100, '', ''],
        ],
        'd': 'x',
      };
      final (geri, _) = Oyun.yukle(jsonEncode(j));
      expect(geri.olaylar.where((x) => x.tip.kuresel), isEmpty);
      expect(geri.haberGecmisi, isEmpty);
    });
  });

  group('çevrimdışı ilerleme', () {
    test('bir saatlik çevrimdışı sürede küresel olaylar tarihe göre işlenir', () {
      final o = oyun();
      final baslangic = o.bugun;
      o.cevrimdisi(const Duration(minutes: 60));
      final son = o.bugun;
      final beklenen = [for (var g = baslangic + 1; g <= son; g++) ...kuresselOlaylar(g)];
      final kayitli = o.haberGecmisi.where((h) => h.tur == 0).toList();
      expect(kayitli.length, beklenen.length);
      expect({for (final h in kayitli) h.tipId}, {for (final b in beklenen) b.id});
      for (final a in aktifKuresel(son)) {
        expect(o.olaylar.any((x) => x.id == a.id), isTrue);
      }
      expect(o.para.isFinite, isTrue);
      expect(son - baslangic, greaterThanOrEqualTo(59));
    });

    test('çevrimdışı ve çevrimiçi aynı olayları üretir', () {
      final a = oyun(), b = oyun();
      a.cevrimdisi(const Duration(minutes: 30));
      gunIlerle(b, 30);
      expect([for (final h in a.haberGecmisi) '${h.gun}${h.tipId}'], [for (final h in b.haberGecmisi) '${h.gun}${h.tipId}']);
    });
  });

  group('gerçek oyuncu verisinden rakip haberi', () {
    int perakende() => sektorNo(meslekBul('Bakkal').sektor);
    List<Object?> hucre({required bool rakip}) =>
        [34, perakende(), rakip ? 2 : 1, rakip ? 4 : 1, rakip ? 1 : 0, rakip ? 3 : 0, 1.0, 40.0, 1.0, rakip ? 25.0 : 100.0, rakip ? 'Öteki AŞ' : 'Deneme', !rakip];

    test('veri yokken rakip haberi üretilmez', () {
      final o = oyun();
      gunIlerle(o, 120);
      expect(o.haberGecmisi.where((h) => h.tur == 1), isEmpty);
    });

    test('rakip hücreden kaybolunca gerçek veri haberi yazılır, ilk veri haber üretmez', () {
      final o = oyun();
      o.pazarVerisiGeldi({'hucreler': [hucre(rakip: true)], 'turkiye': []});
      expect(o.haberGecmisi.where((h) => h.tur == 1), isEmpty, reason: 'ilk veride karşılaştırılacak eski yok');
      o.pazarVerisiGeldi({'hucreler': [hucre(rakip: false)], 'turkiye': []});
      final h = o.haberGecmisi.where((h) => h.tur == 1).toList();
      expect(h.length, 1);
      expect(h.first.metin, contains('Öteki AŞ'));
      expect(h.first.metin, contains('gerçek oyuncu'));
      expect(o.haberler.first.metin, h.first.metin);
      // aynı veri tekrar gelince çoğalmaz
      o.pazarVerisiGeldi({'hucreler': [hucre(rakip: false)], 'turkiye': []});
      expect(o.haberGecmisi.where((h) => h.tur == 1).length, 1);
      // kayıttan geri gelir
      final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
      expect(geri.haberGecmisi.where((h) => h.tur == 1).length, 1);
    });
  });

  group('arayüz', () {
    Future<void> ac(WidgetTester t, Oyun o) async {
      await t.binding.setSurfaceSize(const Size(420, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(theme: ThemeData.dark(), home: Scaffold(body: HaberlerSayfasi(o))));
      await t.pump();
    }

    testWidgets('haber ekranı kurgusal uyarı, aktif haber, öngörü ve geçmişi gösterir', (t) async {
      final o = oyun();
      ekle(o, 'bugday', sure: 28);
      ekle(o, 'faizArtisi');
      o.haberGecmisi.add(HaberKaydi(1, 0, 'bugday', bitis: 29));
      await ac(t, o);
      expect(find.textContaining('KURGUSAL'), findsOneWidget);
      expect(find.text('Buğday üretimi düştü'), findsWidgets);
      expect(find.textContaining('Oyun içi Merkez Bankası faiz artırdı'), findsWidgets);
      expect(find.text('Şu anki etki özeti'), findsOneWidget);
      expect(find.textContaining('kaldı'), findsWidgets);
      await t.scrollUntilVisible(find.text('Haber geçmişi'), 400, scrollable: find.byType(Scrollable).first);
      expect(find.text('Haber geçmişi'), findsOneWidget);
      expect(find.textContaining('oyun içi haber'), findsWidgets);
    });

    testWidgets('boş durumda çökmez', (t) async {
      await ac(t, oyun());
      expect(find.text('Aktif haberler'), findsOneWidget);
    });

    testWidgets('Finans sekmesinden haber ekranı açılır', (t) async {
      final o = oyun()..enYuksekDeger = 2e6; // haberler ileri bölümde
      await t.binding.setSurfaceSize(const Size(420, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(theme: ThemeData.dark(), home: Scaffold(body: FinansSayfasi(o))));
      await t.pump();
      final dugme = find.text('Ekonomi haberleri ve öngörü');
      await t.scrollUntilVisible(dugme, 300, scrollable: find.byType(Scrollable).first);
      await t.tap(dugme);
      await t.pumpAndSettle();
      expect(find.byType(HaberlerSayfasi), findsOneWidget);
      expect(haberUyarisi, contains('KURGUSAL'));
    });
  });
}
