// G11: gayrimenkul ve inşaat. Ağ yok; her şey oyun içi hesap.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/realestate.dart';
import 'package:ticaron/realestate_ui.dart';
import 'package:ticaron/sound.dart';

/// Bol paralı, her şeyi açık, dükkânı satış yapmayan (para akışı yalnız gayrimenkulden gelsin) oyun.
Oyun hazir([String meslek = 'Bakkal']) {
  final o = Oyun.yeni('Deneme', 0, meslekBul(meslek), ilBul(34), 'Deneme', rastgele: Random(7));
  o
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  o.sube.stok = 0;
  return o;
}

void gun(Oyun o, [int n = 1]) => o.ilerle(gunSuresi * n);

Mulk al(Oyun o, MulkTuru t, int plaka, double m2) {
  final onceki = o.gayrimenkul.mulkler.length;
  expect(o.mulkSatinAl(t, plaka, m2), isNull);
  expect(o.gayrimenkul.mulkler.length, onceki + 1);
  return o.gayrimenkul.mulkler.last;
}

void main() {
  setUp(() => Ses.etkin = false);

  test('türler eksiksiz: 13 tür, her birinin farklı getiri/bakım, boyutları var', () {
    expect(MulkTuru.values.length, 13);
    expect({for (final t in MulkTuru.values) t.bilgi.getiri}.length, greaterThan(8));
    for (final t in MulkTuru.values) {
      expect(t.bilgi.boyutlar, isNotEmpty);
      expect(t.bilgi.acilis, greaterThan(0));
      if (t.bilgi.insa) {
        expect(t.bilgi.emsal, greaterThan(0));
        expect(t.bilgi.sure, greaterThan(0));
      }
    }
  });

  test('fiyat ve kira il verisiyle değişir; il endeksi ve haber etkisi değeri kaydırır', () {
    final o = hazir();
    expect(o.mulkM2Fiyati(MulkTuru.apartman, 34), greaterThan(o.mulkM2Fiyati(MulkTuru.apartman, 29) * 1.5));
    expect(o.mulkM2Fiyati(MulkTuru.arsa, 34), greaterThan(o.mulkM2Fiyati(MulkTuru.arsa, 29)));
    // Turizm yoğun ilde otel getirisi, düşük turizmli ilden yüksek; tarım güçlü ilde tarla değerli.
    expect(o.kiraGetirisi(MulkTuru.otel, 7), greaterThan(o.kiraGetirisi(MulkTuru.otel, 12)));
    expect(o.mulkM2Fiyati(MulkTuru.tarla, 1) / ilMulkArsa(o, 1), greaterThan(o.mulkM2Fiyati(MulkTuru.tarla, 34) / ilMulkArsa(o, 34)));
    final m = al(o, MulkTuru.dukkan, 34, 120);
    final d0 = o.mulkDegeri(m), k0 = o.mulkAylikKira(m);
    expect(k0, greaterThan(0));
    o.ilEndeksiKaydir(34, 0.10);
    expect(o.mulkDegeri(m), greaterThan(d0 * 1.1));
    expect(o.mulkAylikKira(m), greaterThan(k0 * 1.1));
    o.ilEndeksiKaydir(34, -0.3);
    expect(o.mulkDegeri(m), lessThan(d0));
  });

  test('satın alma ve satışta para korunur: harç/komisyon gider, defter tutarlı, para negatife düşmez', () {
    final o = hazir();
    final p0 = o.para, d0 = o.deger;
    final fiyat = o.mulkAlisFiyati(MulkTuru.arsa, 34, 1000);
    final masraf = fiyat * (tapuHarci + emlakKomisyonu);
    final m = al(o, MulkTuru.arsa, 34, 1000);
    expect(o.para, closeTo(p0 - fiyat - masraf, 1));
    // Şirket değeri: kasa düştü, mülk piyasa değeriyle girdi; fark yalnız masraf ve ilan primi.
    expect(o.deger, closeTo(d0 + o.mulkDegeri(m) - fiyat - masraf, 1));
    expect(o.gayrimenkulDegeri, closeTo(o.mulkDegeri(m), 1));
    expect(o.merkez.last.vergi, closeTo(fiyat * tapuHarci, 1));
    expect(o.merkez.last.fatura, closeTo(fiyat * emlakKomisyonu, 1));
    final p1 = o.para, gelir0 = o.merkez.last.gelir, smm0 = o.merkez.last.smm;
    final deger = o.mulkDegeri(m);
    expect(o.gayrimenkulSat(m), isNull);
    expect(o.gayrimenkul.mulkler, isEmpty);
    expect(o.para, closeTo(p1 + deger * (1 - tapuHarci - emlakKomisyonu), 1));
    expect(o.merkez.last.gelir - gelir0, closeTo(deger, 1));
    expect(o.merkez.last.smm - smm0, closeTo(fiyat, 1));
    // Alıp hemen satmak para kazandırmaz.
    expect(o.para, lessThan(p0));
    expect(o.para, greaterThan(p0 - fiyat * 0.12));
    expect(o.gayrimenkulDegeri, 0);

    o.para = 1000;
    expect(o.mulkSatinAl(MulkTuru.arsa, 34, 250), isNotNull);
    expect(o.para, 1000);
    expect(o.gayrimenkul.mulkler, isEmpty);
    // Kilitli tür ve geçersiz boyut reddedilir.
    o.enYuksekDeger = 3e6;
    o.para = 5e9;
    expect(o.mulkSatinAl(MulkTuru.holding, 34, 10000), isNotNull);
    expect(o.mulkSatinAl(MulkTuru.arsa, 34, 123), isNotNull);
    expect(o.gayrimenkul.mulkler, isEmpty);
  });

  test('yeni oyuncuya görünmez: eşik altında kapalı, türler kademeli açılır', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    expect(o.gayrimenkulAcik, isFalse);
    expect(o.insaatAcik, isFalse);
    o.enYuksekDeger = 3e6;
    expect(o.gayrimenkulAcik, isTrue);
    expect(o.turAcik(MulkTuru.arsa), isTrue);
    expect(o.turAcik(MulkTuru.avm), isFalse);
    expect(o.turAcik(MulkTuru.holding), isFalse);
    o.enYuksekDeger = 2e9;
    expect(o.turAcik(MulkTuru.holding), isTrue);
  });

  test('kira geliri ay sonunda merkez hesaba akar; bakım ve vergi düşer', () {
    final o = hazir();
    final m = al(o, MulkTuru.dukkan, 34, 120);
    final beklenen = o.mulkAylikKira(m);
    gun(o, 30);
    expect(o.ay, 2);
    expect(o.gayrimenkul.kiraToplami, closeTo(beklenen, beklenen * 0.3));
    final h = o.merkez[o.merkez.length - 2];
    expect(h.gelir, greaterThanOrEqualTo(o.gayrimenkul.kiraToplami - 1));
    expect(h.vergi, greaterThan(0));
    expect(m.sonGun, 30);
    // Aynı ay için ikinci kez tahsil edilmez.
    final k = o.gayrimenkul.kiraToplami;
    gun(o, 1);
    expect(o.gayrimenkul.kiraToplami, k);
  });

  test('kendi gayrimenkulünü kullanan işletme kira ödemez; kullanım kira gelirini azaltır', () {
    final o = hazir();
    o.depoAc(ilBul(34));
    final s = o.sube;
    final m = al(o, MulkTuru.dukkan, 34, 120);
    final depo = al(o, MulkTuru.depo, 34, 500);
    expect(o.aylikKira(s), greaterThan(0));
    final gelir = o.mulkAylikKira(m);
    expect(o.mulkKullan(m, o.gmSubeAnahtari(s)), isTrue);
    expect(o.aylikKira(s), 0);
    expect(o.mulkAylikKira(m), lessThan(gelir));
    expect(o.mulkKullan(m, o.gmSubeAnahtari(s)), isFalse);
    expect(o.depoKira(o.depolar.first), greaterThan(0));
    expect(o.mulkKullan(depo, 'd34'), isTrue);
    expect(o.depoKira(o.depolar.first), 0);
    // Başka ildeki işletme kullanamaz.
    final izmir = al(o, MulkTuru.dukkan, 35, 60);
    expect(o.kullanilabilirIsletmeler(izmir), isEmpty);
    o.mulkKullanimiBirak(m, o.gmSubeAnahtari(s));
    expect(o.aylikKira(s), greaterThan(0));
    // Satınca kullanım biter.
    o.mulkKullan(depo, 'd34');
    o.gayrimenkulSat(depo);
    expect(o.depoKira(o.depolar.first), greaterThan(0));
  });

  test('inşaat: malzeme stoktan gerçekten düşer, kalanı piyasadan alınır, süre ve tamamlanma', () {
    final o = hazir();
    o.depoAc(ilBul(34));
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    o.ticaretMalKoy('d34', 'Nalbur:3', 1, 34, 5, 2000);
    expect(o.ihaleMalStogu('Nalbur:3'), 5);
    final plan = o.insaatPlani(MulkTuru.apartman, 1000, 34, 1);
    expect(plan.brut, 1600);
    expect(plan.adet, 12);
    expect(plan.malzeme['Nalbur:3'], 1600);
    expect(plan.beklenenKar, greaterThan(0), reason: 'İstanbul apartmanı kârlı olmalı');
    final p0 = o.para, d0 = o.deger;
    expect(o.insaatBaslat(arsa, MulkTuru.apartman, 1), isNull);
    final p = o.gayrimenkul.projeler.single;
    expect(o.gayrimenkul.mulkler, isEmpty);
    expect(o.para, lessThan(p0));
    // Başlangıçta şirket değeri korunur (arsa piyasa değeriyle projeye geçer, harç projeye eklenir).
    expect(o.deger, closeTo(d0, 2));
    final baslangic = o.bugun;
    // Ruhsat süresi: ilerleme yok.
    gun(o, 24);
    expect(p.ruhsat, 1);
    expect(p.ilerleme, 0);
    gun(o, 1);
    expect(p.ruhsat, 0);
    expect(o.gmInsaatYuku, 0.25);
    // İlk iş günü: 5 çimento stoktan düşer, fazlası piyasadan alınır; maliyet = nakit + stok.
    final para1 = o.para, stokD = o.stokDegeri, kdvI = o.kdvIndirilecek, wip = p.maliyet;
    gun(o, 1);
    expect(p.ilerleme, greaterThan(0));
    expect(o.ihaleMalStogu('Nalbur:3'), 0);
    expect(p.malTeslim['Nalbur:3'], greaterThan(5));
    expect(p.maliyet - wip, closeTo((para1 - o.para) - (o.kdvIndirilecek - kdvI) + (stokD - o.stokDegeri), 2));
    // Müteahhit şubesi yok: taşeron hızı 0,75.
    expect(o.gmInsaatHizi, 0.75);
    // Süre: ruhsat + süre / hız civarında biter.
    var g = 0;
    while (o.gayrimenkul.projeler.isNotEmpty && g < 600) {
      gun(o);
      g++;
    }
    expect(o.gayrimenkul.projeler, isEmpty);
    final gecen = o.bugun - baslangic;
    expect(gecen, greaterThanOrEqualTo(25 + plan.sure));
    expect(gecen, lessThanOrEqualTo(25 + (plan.sure / 0.75).ceil() + 3));
    final bina = o.gayrimenkul.mulkler.single;
    expect(bina.tur, MulkTuru.apartman);
    expect(bina.adet, 12);
    expect(bina.yeni, isTrue);
    expect(bina.kiradaAdet, 12);
    expect(o.mulkDegeri(bina), greaterThan(bina.maliyet), reason: 'kârlı proje');
    expect(o.para, greaterThanOrEqualTo(0));
    for (final e in plan.malzeme.entries) {
      expect(p.malTeslim[e.key]!, greaterThanOrEqualTo(e.value));
    }
    // Yeni daireler KDV'li satılır: gelir net, KDV hesaplanan.
    final kdv0 = o.kdvHesaplanan, gelir0 = o.merkez.last.gelir;
    final v = o.mulkDegeri(bina) * 4 / 12;
    expect(o.gayrimenkulSat(bina, 4), isNull);
    expect(o.kdvHesaplanan - kdv0, closeTo(v - v / 1.1, 1));
    expect(o.merkez.last.gelir - gelir0, closeTo(v / 1.1, 1));
    expect(bina.adet, 8);
    expect(bina.m2, closeTo(1600 * 8 / 12, 0.2));
  });

  test('para yoksa şantiye durur, para ve stok negatife düşmez', () {
    final o = hazir();
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    expect(o.insaatBaslat(arsa, MulkTuru.apartman, 1), isNull);
    final p = o.gayrimenkul.projeler.single;
    gun(o, 26);
    final il0 = p.ilerleme, w0 = p.maliyet;
    o.para = 0;
    gun(o, 3);
    expect(p.ilerleme, il0);
    expect(p.maliyet, w0);
    expect(o.para, greaterThanOrEqualTo(0));
    expect(p.durum, startsWith('Durdu'));
    // Yetersiz parayla proje de başlamaz.
    final o2 = hazir();
    final a2 = al(o2, MulkTuru.arsa, 34, 1000);
    o2.para = 1000;
    expect(o2.insaatBaslat(a2, MulkTuru.apartman, 1), isNotNull);
    expect(o2.gayrimenkul.projeler, isEmpty);
    expect(o2.gayrimenkul.mulkler, contains(a2));
  });

  test('müteahhit şubesi işçiliği ucuzlatır ve işi hızlandırır; küçük arsa reddedilir', () {
    final o = hazir('Emlakçı');
    final y = hazir();
    expect(o.gmMuteahhitSayisi, 1);
    expect(o.gmInsaatHizi, 1.0);
    expect(y.gmInsaatHizi, 0.75);
    final a = o.insaatPlani(MulkTuru.apartman, 1000, 34, 1), b = y.insaatPlani(MulkTuru.apartman, 1000, 34, 1);
    expect(a.iscilik, lessThan(b.iscilik));
    final kucuk = al(o, MulkTuru.arsa, 34, 250);
    expect(o.insaatBaslat(kucuk, MulkTuru.avm, 1), isNotNull);
    expect(o.gayrimenkul.projeler, isEmpty);
    // Kalite: lüks pahalı ve uzun, ekonomik ucuz.
    final eko = o.insaatPlani(MulkTuru.apartman, 1000, 34, 0), luks = o.insaatPlani(MulkTuru.apartman, 1000, 34, 2);
    expect(luks.toplamMaliyet, greaterThan(eko.toplamMaliyet));
    expect(luks.sure, greaterThan(eko.sure));
    expect(luks.beklenenDeger, greaterThan(eko.beklenenDeger));
  });

  test('ön satış: avans borç sayılır (şirket değeri değişmez), teslimde gelir olur, kalanı portföye girer', () {
    final o = hazir();
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    expect(o.insaatBaslat(arsa, MulkTuru.apartman, 1), isNull);
    final p = o.gayrimenkul.projeler.single;
    expect(o.onSatisEnCok(p), 0, reason: 'ruhsattan önce ön satış yok');
    gun(o, 26);
    expect(o.onSatisEnCok(p), 7);
    final d0 = o.deger, p0 = o.para;
    expect(o.onSatisYap(p, 8), isNotNull);
    expect(o.onSatisYap(p, 5), isNull);
    expect(o.para, greaterThan(p0));
    expect(p.onTutar, greaterThan(0));
    expect(o.deger, closeTo(d0, d0 * 1e-6 + 5));
    expect(o.onSatisEnCok(p), 2);
    final onTutar = p.onTutar;
    var g = 0;
    while (o.gayrimenkul.projeler.isNotEmpty && g < 600) {
      gun(o);
      g++;
    }
    expect(o.gmOnSatisBorcu, 0);
    final bina = o.gayrimenkul.mulkler.single;
    expect(bina.adet, 7);
    expect(o.merkez.last.gelir, greaterThanOrEqualTo(onTutar / 1.1 - 1));
    expect(o.gayrimenkul.satisKari, isNot(isNaN));
  });

  test('G10 ile ortak kapasite: aktif proje inşaat ihale kapasitesinden pay alır', () {
    final o = hazir('Emlakçı');
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    expect(o.gmInsaatYuku, 0);
    o.insaatBaslat(arsa, MulkTuru.apartman, 1);
    expect(o.gmInsaatYuku, 0, reason: 'ruhsat aşamasında yük yok');
    gun(o, 26);
    expect(o.gmInsaatYuku, 0.25);
  });

  test('kayıt gidiş dönüş: mülk, proje ve kullanım aynen döner; boyut sınırlı', () {
    final o = hazir();
    o.depoAc(ilBul(34));
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    al(o, MulkTuru.dukkan, 34, 120);
    final depo = al(o, MulkTuru.depo, 34, 500);
    o.mulkKullan(depo, 'd34');
    o.insaatBaslat(arsa, MulkTuru.apartman, 2);
    final p = o.gayrimenkul.projeler.single;
    gun(o, 30);
    o.onSatisYap(p, 3);
    o.gayrimenkul.tanitildi = true;
    final veri = o.kaydet(DateTime(2027));
    final (y, _) = Oyun.yukle(veri);
    expect(jsonEncode(y.gayrimenkul.toJson()), jsonEncode(o.gayrimenkul.toJson()));
    expect(y.gayrimenkul.projeler.single.malTeslim, o.gayrimenkul.projeler.single.malTeslim);
    expect(y.depoKira(y.depolar.first), 0);
    expect(y.gayrimenkulDegeri, closeTo(o.gayrimenkulDegeri, o.gayrimenkulDegeri * 2e-3));
    expect(jsonEncode(o.gayrimenkul.toJson()).length, lessThan(4000));
    gun(y, 3);
    expect(y.para, greaterThanOrEqualTo(0));
    // Portföy ve proje sınırı yük sınırı içinde kalır.
    for (var i = 0; i < enFazlaMulk + 5; i++) {
      o.mulkSatinAl(MulkTuru.arsa, 1 + i % 81, 250);
    }
    expect(o.gayrimenkul.mulkler.length, lessThanOrEqualTo(enFazlaMulk + 1));
    expect(o.kaydet(DateTime(2027)).length, lessThan(200000));
  });

  test('eski kayıt (gayrimenkul anahtarı yok) açılır; bozuk kayıt ayıklanır', () {
    final o = hazir();
    al(o, MulkTuru.arsa, 34, 500);
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
    expect(j.containsKey('gm'), isTrue);
    j.remove('gm');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.gayrimenkul.mulkler, isEmpty);
    expect(e.gayrimenkulDegeri, 0);
    gun(e, 2);
    expect(e.para, greaterThan(0));
    expect(Oyun.yukle(Oyun.yeni('A', 0, meslekBul('Bakkal'), ilBul(34), 'A').kaydet(DateTime(2027))).$1.gayrimenkul.bos, isTrue);

    j['gm'] = {
      'm': [
        {'t': 99},
        5,
        'x',
        {'t': 2, 'p': 999, 'm': -5, 'a': -3, 'k': 99999, 'r': 50, 'u': [1, 'f2']},
      ],
      'p': [
        {'t': 0},
        {'t': 5, 'p': 34, 'a': 1000, 'b': 1600, 'n': 12, 'k': 9, 's': 0, 'mp': {'zzz': 5, 'celik': 3}, 'oa': 99, 'ot': 1},
      ],
    };
    final (b, _) = Oyun.yukle(jsonEncode(j));
    expect(b.gayrimenkul.mulkler, hasLength(1));
    final m = b.gayrimenkul.mulkler.single;
    expect(m.plaka, inInclusiveRange(1, 81));
    expect(m.adet, 1);
    expect(m.kiradaAdet, lessThanOrEqualTo(m.adet));
    expect(m.kullanan, ['f2']);
    expect(b.gayrimenkul.projeler, hasLength(1));
    final p = b.gayrimenkul.projeler.single;
    expect(p.malPlan.keys, ['celik']);
    expect(p.onAdet, lessThanOrEqualTo(p.adet));
    gun(b, 2);
    expect(b.para, isNot(isNaN));
  });

  test('çevrimdışı ilerleme: proje ilerler, kira işlenir, para negatife düşmez', () {
    final o = hazir();
    al(o, MulkTuru.dukkan, 34, 120);
    final arsa = al(o, MulkTuru.arsa, 34, 1000);
    expect(o.insaatBaslat(arsa, MulkTuru.apartman, 1), isNull);
    final p = o.gayrimenkul.projeler.single;
    final r = o.cevrimdisi(const Duration(hours: 1));
    expect(r.gun, greaterThan(50));
    expect(o.ay, 3);
    expect(p.ruhsat, 0);
    expect(p.ilerleme, greaterThan(0.1));
    expect(o.gayrimenkul.kiraToplami, greaterThan(0));
    expect(o.para, greaterThan(0));
    // Çevrimdışı ve çevrimiçi aynı sonuç: ikinci oyun saniye saniye ilerler.
    final o2 = hazir();
    al(o2, MulkTuru.dukkan, 34, 120);
    final a2 = al(o2, MulkTuru.arsa, 34, 1000);
    o2.insaatBaslat(a2, MulkTuru.apartman, 1);
    o2.ilerle(3600);
    expect(o2.gayrimenkul.projeler.single.ilerleme, closeTo(p.ilerleme, 1e-9));
  });

  testWidgets('gayrimenkul ekranı açılır: kilitliyken görünmez, açılınca satın alma ve portföy çalışır', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = hazir();
    o.enYuksekDeger = 1000;
    await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: Scaffold(body: GayrimenkulGirisi(o))));
    expect(find.text('Gayrimenkul ve inşaat'), findsNothing);
    o.enYuksekDeger = 1e10;
    await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: Brightness.dark), home: Scaffold(body: ListView(children: [GayrimenkulGirisi(o)]))));
    expect(find.text('Gayrimenkul ve inşaat'), findsOneWidget);
    await t.tap(find.text('Gayrimenkul ve inşaat'));
    await t.pumpAndSettle();
    expect(find.text('Nasıl çalışır?'), findsOneWidget);
    await t.tap(find.text('Anladım'));
    await t.pumpAndSettle();
    await t.tap(find.text('Satın al'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('AL').first, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('AL').first);
    await t.pumpAndSettle();
    expect(o.gayrimenkul.mulkler, hasLength(1));
    await t.tap(find.text('Portföy'));
    await t.pumpAndSettle();
    expect(find.textContaining('Arsa'), findsWidgets);
    await t.ensureVisible(find.textContaining('Arsa • ').first);
    await t.tap(find.textContaining('Arsa • ').first);
    await t.pumpAndSettle();
    expect(find.textContaining('Güncel değer'), findsOneWidget);
  });
}

double ilMulkArsa(Oyun o, int plaka) => o.mulkM2Fiyati(MulkTuru.arsa, plaka);
