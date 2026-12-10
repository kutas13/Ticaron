// G13: ithalat ve ihracat. Ağ yok; ülkeler kurgusal ve oyun tarihinden deterministik.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/parts.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';
import 'package:ticaron/upcoming.dart';
import 'package:ticaron/trade_intl_ui.dart';

/// 12 Mn+ değerli, İstanbul'da depolu, dükkânı satış yapmayan (para akışı yalnız dış ticaretten gelsin) oyun.
Oyun hazir() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
  o
    ..para = 5e9
    ..enYuksekDeger = 1e10;
  o.depoAc(ilBul(34));
  o.sube.stok = 0;
  return o;
}

const mal = 'Butik:0';


DisSevkiyat? ilkSevkiyat(Oyun o) => o.disTicaret.sevkiyatlar.firstOrNull;

/// Yoldaki bütün sevkiyatları bugün varacak şekilde ayarlar ve bir gün ilerletir.
void variyor(Oyun o, [int gun = 1]) {
  for (final s in o.disTicaret.sevkiyatlar) {
    s.varis = o.bugun;
  }
  o.ilerle(gunSuresi * gun);
}

/// Dükkân ürünü ve deniz yolu olan ülkeden ilk ihracat teklifi.
IhracatTeklifi urunTeklifi() {
  for (var p = 0; p < 400; p++) {
    for (final x in ihracatTeklifleriUret(p)) {
      if (malUrunu(x.mal) != null && ulkeBul(x.ulke).deniz) return x;
    }
  }
  throw StateError('teklif yok');
}

void gunAyarla(Oyun o, int gun) {
  o.ay = gun ~/ 30 + 1;
  o.aydaGecen = (gun % 30) * gunSuresi + 1;
  o.ilerle(1);
}

void main() {
  setUp(() => Ses.etkin = false);

  test('ülkeler kurgusal ve eksiksiz: her ülkede ucuz ve talep edilen mal, geçerli mal kimlikleri', () {
    expect(ulkeler.length, greaterThanOrEqualTo(6));
    for (final u in ulkeler) {
      expect(u.uretir, isNotEmpty);
      expect(u.talep, isNotEmpty);
      expect(u.deniz || u.kara || u.hava, isTrue);
      for (final m in [...u.uretir.keys, ...u.talep.keys]) {
        expect(disTicaretMaliMi(m), isTrue, reason: '${u.ad} $m');
        expect(gecerliMal(m), isTrue, reason: m);
        expect(ticaretMaliMi(m), isTrue, reason: 'ticaret pazarıyla aynı mal evreni');
      }
      for (final f in u.uretir.values) {
        expect(f, lessThan(1));
      }
      for (final f in u.talep.values) {
        expect(f, greaterThan(1));
      }
    }
    expect(Tasima.values.length, 3);
  });

  test('kur dalgası ülkenin oynaklığı içinde kalır ve deterministiktir; kur şoku fiyatları artırır', () {
    for (final u in ulkeler) {
      for (var g = 0; g < 400; g += 3) {
        expect(ulkeKuru(u, g), inInclusiveRange(1 - u.oynaklik, 1 + u.oynaklik));
        expect(ulkeKuru(u, g), ulkeKuru(u, g));
        expect(dunyaDalgasi(u, 'pamuk', g), inInclusiveRange(0.94, 1.06));
      }
    }
    final o = hazir();
    final u = ulkeBul(4);
    final ith0 = o.ithalatBirimFiyati(u, mal), ihr0 = o.ihracatBirimFiyati(ulkeBul(0), mal)!;
    o.borsa.kurSoku();
    expect(o.ithalatBirimFiyati(u, mal) / ith0, closeTo(1.08, 0.001), reason: 'G08 döviz olayı ithalatı pahalılaştırır');
    expect(o.ihracatBirimFiyati(ulkeBul(0), mal)! / ihr0, closeTo(1.08, 0.001), reason: 'ihracat gelirini artırır');
    expect(o.ulkeParasiTl(u), closeTo(o.dolarKuru() * ulkeKuru(u, o.bugun), 1e-9));
  });

  test('ithalat her zaman ucuz değil: mala ve ülkeye göre hem ucuz hem pahalı', () {
    final o = hazir();
    var ucuz = 0, pahali = 0;
    for (final u in ulkeler) {
      for (final m in disTicaretMallari) {
        final mod = Tasima.values.firstWhere(u.yol);
        final t = o.ithalatTeklifi(u, m, malPaletBasi(m) * tasimaTipleri[mod]!.palet, mod, 34);
        final birim = t.tutar / t.miktar;
        if (birim < t.yerliFiyat) ucuz++;
        if (birim > t.yerliFiyat) pahali++;
      }
    }
    expect(ucuz, greaterThan(0));
    expect(pahali, greaterThan(ucuz ~/ 2), reason: 'çoğu mal yerlisinden pahalıya gelir');
  });

  test('ihracat her zaman kârlı değil: kur düşüşü kârı zarara çevirir', () {
    final o = hazir();
    o.ticaretMalKoy('d34', mal, 1, 34, 20000, o.malDegeri(mal, 34) * 0.9);
    final u = ulkeBul(2);
    final k = o.disKaynaklari(mal).single;
    final iyi = o.ihracatTeklifi(u, mal, 10000, Tasima.kara, k);
    expect(iyi.sorun, isNull);
    expect(iyi.tutar, greaterThan(0));
    o.borsa.fon('doviz').fiyat *= 0.6;
    final kotu = o.ihracatTeklifi(u, mal, 10000, Tasima.kara, o.disKaynaklari(mal).single);
    expect(kotu.tutar, lessThan(0), reason: 'döviz değer kaybedince ihracat zarar yazar');
    // Hava kargo da aynı malda kârı yer.
    final hava = o.ihracatTeklifi(ulkeBul(0), mal, 3000, Tasima.hava, o.disKaynaklari(mal).single);
    final kara = o.ihracatTeklifi(ulkeBul(0), mal, 3000, Tasima.kara, o.disKaynaklari(mal).single);
    expect(hava.pesin, greaterThan(kara.pesin));
  });

  test('maliyet hesabı: gümrük, nakliye, kur, beyan ve KDV doğru toplanır', () {
    final u = ulkeBul(6);
    final m = ithalatMaliyeti(ulke: u, mal: 'seker', miktar: 800, malBedeli: 300000, nakliye: 80000, endeks: 1, kilit: true, demuraj: 5000);
    final gumruk = (300000 + 80000) * u.gumruk * 0.6;
    expect(m.gumruk, closeTo(gumruk, 1e-6));
    expect(m.beyan, 12000);
    expect(m.prim, closeTo(300000 * kurSabitlemePrimi, 1e-6));
    expect(m.kdv, closeTo((380000 + gumruk) * malKdv('seker'), 1e-6));
    expect(m.toplam, closeTo(300000 + 80000 + gumruk + 12000 + m.prim + 5000, 1e-6), reason: 'KDV stok maliyetine girmez');
    expect(gumrukOrani(u, 'Butik:0'), closeTo(u.gumruk * 1.3, 1e-9), reason: 'tekstil mamulü korumalı');
    expect(gumrukOrani(u, 'pamuk'), closeTo(u.gumruk * 0.6, 1e-9));
    // Konteyner sayısı palet kapasitesinden.
    expect(konteynerSayisi('un', 800, Tasima.deniz), 1);
    expect(konteynerSayisi('un', 801, Tasima.deniz), 2);
    expect(konteynerSayisi('un', 1, Tasima.kara), 1);
    expect(konteynerSayisi('un', 0, Tasima.kara), 0);
  });

  test('yol seçenekleri: hava hızlı ve pahalı, deniz yavaş ve ucuz, kara yalnız komşularda; uzaklık maliyeti artırır', () {
    final v = ilBul(34).veri;
    expect(tasimaSuresi(Tasima.hava, 3, v), lessThan(tasimaSuresi(Tasima.kara, 3, v)));
    expect(tasimaSuresi(Tasima.kara, 3, v), lessThan(tasimaSuresi(Tasima.deniz, 3, v)));
    expect(konteynerUcreti(Tasima.hava, 3, 1) / 6, greaterThan(konteynerUcreti(Tasima.deniz, 3, 1) / 20), reason: 'palet başına hava pahalı');
    for (final t in Tasima.values) {
      expect(konteynerUcreti(t, 5, 1), greaterThan(konteynerUcreti(t, 1, 1)));
      expect(konteynerUcreti(t, 3, 2), closeTo(2 * konteynerUcreti(t, 3, 1), 1e-9), reason: 'enflasyon endeksle ölçeklenir');
    }
    expect(ulkeler.where((u) => u.kara), isNotEmpty);
    expect(ulkeler.where((u) => !u.kara), isNotEmpty);
    expect(gecikmeOlasiligi(Tasima.deniz, 5, 50), greaterThan(gecikmeOlasiligi(Tasima.hava, 5, 50)));
    expect(gecikmeOlasiligi(Tasima.deniz, 3, 100), lessThan(gecikmeOlasiligi(Tasima.deniz, 3, 0)), reason: 'itibar gümrükte önceliktir');
    // Gecikme sevkiyat kimliğinden türer: yeniden denenemez, ama ortalamada gerçekleşir.
    var gecikenler = 0;
    for (var id = 1; id <= 300; id++) {
      final g = gecikmeGunu(id, ulkeBul(6), Tasima.deniz, 50);
      expect(g, gecikmeGunu(id, ulkeBul(6), Tasima.deniz, 50));
      if (g > 0) gecikenler++;
    }
    expect(gecikenler, inInclusiveRange(30, 150));
  });

  test('G06 il verisi: liman ve lojistik gücü yüksek il, altyapısız ilden hem ucuz hem hızlı', () {
    final limanli = ilVerileri.where((v) => v.altyapi.contains('L')).reduce((a, b) => a.lojistik >= b.lojistik ? a : b);
    final limansiz = ilVerileri.where((v) => !v.altyapi.contains('L')).reduce((a, b) => a.lojistik <= b.lojistik ? a : b);
    expect(ilLojistikCarpani(limanli, Tasima.deniz), lessThan(ilLojistikCarpani(limansiz, Tasima.deniz)));
    expect(tasimaSuresi(Tasima.deniz, 3, limanli), lessThan(tasimaSuresi(Tasima.deniz, 3, limansiz)));
    final o = hazir();
    final u = ulkeBul(4);
    final a = o.ithalatTeklifi(u, mal, 1000, Tasima.deniz, limanli.plaka), b = o.ithalatTeklifi(u, mal, 1000, Tasima.deniz, limansiz.plaka);
    expect(a.nakliye, lessThan(b.nakliye));
  });

  test('ithalat: peşinat düşer, değer korunur, gelince stoğa girer, KDV indirilecek, kur gelişte güncel', () {
    final o = hazir();
    final u = ulkeBul(4);
    final hedef = o.disVarsayilanHedef(mal, 1000, Tasima.deniz)!;
    expect(hedef.yer, 'd34');
    final t = o.ithalatTeklifi(u, mal, 2000, Tasima.deniz, 34);
    expect(t.sorun, isNull);
    final para0 = o.para, deger0 = o.deger;
    expect(o.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34'), isNull);
    expect(o.para, closeTo(para0 - t.pesin, 0.01));
    expect(o.deger, closeTo(deger0, 1), reason: 'yoldaki mal şirket değerinden düşmez');
    final s = ilkSevkiyat(o)!;
    expect(s.tahmin - s.baslangic, t.sure);
    expect(s.varis, greaterThanOrEqualTo(s.tahmin));
    final depo = o.depolar.first;
    final stok0 = depo.stok['Butik'] ?? 0;
    final kdv0 = o.kdvIndirilecek;
    final para1 = o.para;
    variyor(o);
    expect(o.disTicaret.sevkiyatlar, isEmpty);
    expect((depo.stok['Butik'] ?? 0) - stok0, closeTo(2000, 1e-6), reason: 'ithal mal stoğa girer');
    expect(para1 - o.para, lessThan(t.tutar * 1.6), reason: 'kalan bedel + gümrük + beyan + KDV (başarım ödülü eklenebilir)');
    expect(o.kdvIndirilecek - kdv0, closeTo(t.maliyet!.kdv, t.maliyet!.kdv * 0.05));
    expect(o.disTicaret.gecmis.single.ithalat, isTrue);
    expect(o.disTicaret.gecmis.single.tutar, closeTo(t.tutar, t.tutar * 0.05));
    // Stok maliyeti: bedel + nakliye + gümrük + beyan, birim başına.
    final birim = depo.maliyet['Butik']!;
    expect(birim, greaterThan(0));
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('kur sabitleme riski kapatır: kur şokunda sabitlenmeyen sipariş daha pahalıya gelir', () {
    final o = hazir();
    final u = ulkeBul(4);
    expect(o.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34'), isNull);
    expect(o.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34', kilit: true), isNull);
    expect(o.disTicaret.sevkiyatlar.map((s) => s.kilit), [false, true]);
    o.borsa.kurSoku();
    o.borsa.kurSoku();
    variyor(o);
    final g = o.disTicaret.gecmis;
    expect(g, hasLength(2));
    expect(g[0].tutar, greaterThan(g[1].tutar), reason: 'kur +%17: sabitlemeyen kalan bedelde kaybeder');
    // Kur düşerse sabitlenmeyen kazanır (risk iki yönlü).
    final p = hazir();
    expect(p.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34'), isNull);
    expect(p.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34', kilit: true), isNull);
    p.borsa.fon('doviz').fiyat *= 0.85;
    variyor(p);
    expect(p.disTicaret.gecmis[0].tutar, lessThan(p.disTicaret.gecmis[1].tutar));
  });

  test('para yetmezse mal gümrükte bekler (bekleme gideri), para negatife düşmez; para gelince teslim', () {
    final o = hazir();
    final u = ulkeBul(4);
    expect(o.ithalatSiparisVer(u, mal, 2000, Tasima.deniz, 'd34'), isNull);
    o.para = 1000;
    variyor(o);
    final s = ilkSevkiyat(o)!;
    expect(s.bekliyor, isTrue);
    expect(s.demuraj, greaterThan(0));
    expect(o.para, greaterThanOrEqualTo(0));
    expect(o.depolar.first.stok['Butik'] ?? 0, 0);
    final d1 = s.demuraj;
    o.ilerle(gunSuresi * 2);
    expect(s.demuraj, greaterThan(d1));
    o.para = 5e8;
    o.ilerle(gunSuresi);
    expect(o.disTicaret.sevkiyatlar, isEmpty);
    expect(o.depolar.first.stok['Butik'], 2000);
    expect(o.disTicaret.gecmis.single.tutar, greaterThan(0));
  });

  test('sipariş doğrulamaları: para, yol, hedef yeri, ürün; para ve stok değişmez', () {
    final o = hazir();
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 2000, Tasima.kara, 'd34'), contains('yok'), reason: 'Altara\'ya kara yolu yok');
    expect(o.ithalatSiparisVer(ulkeBul(4), 'Bakkal:0', 2000, Tasima.deniz, 'd34'), isNotNull);
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 0, Tasima.deniz, 'd34'), isNotNull);
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 2000, Tasima.deniz, 'd99'), contains('Hedef'));
    o.para = 100;
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 2000, Tasima.deniz, 'd34'), contains('gerekli'));
    expect(o.para, 100);
    expect(o.disTicaret.sevkiyatlar, isEmpty);
  });

  test('ihracat: mal stoktan düşer, değer korunur; gelişte gelir kurla tahsil edilir, KDV yok, merkez muhasebe tek yerden', () {
    final o = hazir();
    o.ticaretMalKoy('d34', mal, 1, 34, 3000, 150);
    final u = ulkeBul(0);
    final depo = o.depolar.first;
    final k = o.disKaynaklari(mal).single;
    expect(k.miktar, 3000);
    final t = o.ihracatTeklifi(u, mal, 2000, Tasima.kara, k);
    expect(t.sorun, isNull);
    final deger0 = o.deger, para0 = o.para;
    expect(o.ihracatSevkEt(u, mal, 2000, Tasima.kara, k), isNull);
    expect(depo.stok['Butik'], closeTo(1000, 1e-6), reason: 'ihracat stoktan düşer');
    expect(o.para, closeTo(para0 - t.pesin, 0.01));
    expect(o.deger, closeTo(deger0, 1), reason: 'yoldaki mal değeri korunur');
    final s = ilkSevkiyat(o)!;
    final kdv0 = o.kdvHesaplanan, satis0 = o.toplamSatis, gelir0 = o.merkez.last.gelir, smm0 = o.merkez.last.smm, para1 = o.para;
    variyor(o);
    final gelir = o.merkez.last.gelir - gelir0;
    expect(gelir, greaterThan(0));
    expect(gelir, closeTo(2000 * s.birimTaban * o.disKur(u), gelir * 0.03));
    expect(o.para - para1, greaterThanOrEqualTo(gelir - 0.01), reason: 'gelir kasaya girer (başarım ödülü eklenebilir)');
    expect(o.toplamSatis - satis0, closeTo(gelir, 0.01));
    expect(o.kdvHesaplanan, kdv0, reason: 'ihracat KDV\'siz');
    expect(o.merkez.last.smm - smm0, closeTo(2000 * 150 + t.pesin, 0.01), reason: 'maliyet = mal + nakliye + belge');
    expect(o.disTicaret.sevkiyatlar, isEmpty);
    expect(o.disTicaret.gecmis.single.ithalat, isFalse);
    expect(o.disTicaret.gecmis.single.net, closeTo(gelir - 2000 * 150 - t.pesin, 1));
  });

  test('ihracatta kur gelişte uygulanır: şok sonrası gelir artar; talep ve stok sınırı aşılamaz', () {
    final o = hazir();
    o.ticaretMalKoy('d34', mal, 1, 34, 3000, 150);
    final u = ulkeBul(0);
    final k = o.disKaynaklari(mal).single;
    expect(o.ihracatSevkEt(u, mal, 1000, Tasima.kara, k), isNull);
    final s = ilkSevkiyat(o)!;
    final beklenen = 1000 * s.birimTaban * o.disKur(u);
    o.borsa.kurSoku();
    final g0 = o.merkez.last.gelir;
    variyor(o);
    expect(o.merkez.last.gelir - g0, closeTo(beklenen * 1.08, beklenen * 0.03));
    // Stoktan fazla gönderilemez; talep olmayan ülkeye gönderilemez.
    final k2 = o.disKaynaklari(mal).single;
    expect(o.ihracatSevkEt(u, mal, 5000, Tasima.kara, k2), contains('Stokta'));
    expect(o.ihracatSevkEt(ulkeBul(4), mal, 100, Tasima.deniz, k2), contains('talep'));
    expect(o.depolar.first.stok['Butik'], closeTo(2000, 1e-6));
    // Pencere talebi: ülkenin alacağı sınırlıdır ve her satış talebi azaltır.
    final kalan = o.disTicaret.kalanTalep(u, mal, o.disPencere);
    expect(kalan, lessThan(talepHacmi(u, mal, o.disPencere)));
    expect(talepHacmi(u, mal, o.disPencere), greaterThan(0));
    expect(talepHacmi(ulkeBul(4), mal, 0), 0);
  });

  test('ihracat sözleşmesi: kabul, sevk, zamanında tamamlanınca gelir ve itibar; teklif bir kez alınır', () {
    final o = hazir();
    final t = urunTeklifi();
    gunAyarla(o, t.acilis);
    o.ticaretMalKoy('d34', t.mal, 1, 34, t.miktar, 100);
    expect(acikIhracatTeklifleri(o.bugun).map((x) => x.id), contains(t.id));
    expect(o.ihracatSozlesmeKabul(t.id), isNull);
    expect(o.ihracatSozlesmeKabul(t.id), contains('zaten'));
    final sz = o.disTicaret.sozlesmeler.single;
    expect(sz.birimTaban, closeTo(o.ihracatSozlesmeFiyati(t), sz.birimTaban * 0.05));
    final u = ulkeBul(t.ulke);
    final k = o.disKaynaklari(t.mal).single;
    // Sözleşmenin dışındaki ürün/ülke kabul edilmez; fazlası gönderilemez.
    expect(o.ihracatSevkEt(u, t.mal, t.miktar + 1, Tasima.deniz, k, sozlesme: sz.id), isNotNull);
    expect(o.ihracatSevkEt(u, t.mal, t.miktar, Tasima.deniz, k, sozlesme: sz.id), isNull);
    expect(sz.kalan, closeTo(0, 1e-6));
    final itibar0 = o.ihaleDurumu.itibar;
    variyor(o);
    expect(o.disTicaret.sozlesmeler, isEmpty, reason: 'tamamlandı');
    expect(o.ihaleDurumu.itibar, itibar0 + 3, reason: 'itibar ihale sistemiyle ortak');
    expect(o.disTicaret.gecmis.single.tutar, greaterThan(0));
    expect(o.ihracatSozlesmeKabul(t.id), contains('zaten'));
  });

  test('gecikmeli sözleşme teslimi indirimli ödenir; süresinde sevk edilmeyen sözleşmede ceza ve itibar kaybı', () {
    final o = hazir();
    final t = urunTeklifi();
    gunAyarla(o, 40);
    final u = ulkeBul(t.ulke);
    final id = t.id;
    // Gecikme: termin 10 gün önce, mal şimdi varıyor (%30 indirim tavanı).
    final sz = DisSozlesme(id, t.ulke, t.mal, 100, 200, 0, o.bugun - 10, kalan: 0);
    o.disTicaret.sozlesmeler.add(sz);
    o.disTicaret.sevkiyatlar.add(DisSevkiyat(1, false, t.ulke, t.mal, 100, 1, Tasima.deniz, 0, 34, 200, 1, false, null, id, 50, 1, 1, 0));
    o.disTicaret.sayac = 1;
    final g0 = o.merkez.last.gelir;
    o.ilerle(gunSuresi);
    expect(o.merkez.last.gelir - g0, closeTo(100 * 200 * o.disKur(u) * 0.7, 100 * 200 * 0.05));
    expect(o.ihaleDurumu.itibar, lessThan(50), reason: 'geç teslim itibarı düşürür (−4 + tamamlama +3)');

    // Süresi dolan, hiç sevk edilmemiş sözleşme: ceza, itibar kaybı, para negatife düşmez.
    final p = hazir();
    gunAyarla(p, 40);
    p.disTicaret.sozlesmeler.add(DisSozlesme(id, t.ulke, t.mal, 100, 200, 0, p.bugun - 1));
    p.para = 500;
    p.ilerle(gunSuresi);
    expect(p.disTicaret.sozlesmeler, isEmpty);
    expect(p.para, greaterThanOrEqualTo(0));
    expect(p.ihaleDurumu.itibar, lessThanOrEqualTo(44));
  });

  test('kademeli açılış: yeni oyuncuya görünmez; değer ve depo/fabrika gerekir', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    expect(o.disTicaretAcik, isFalse);
    o.enYuksekDeger = disTicaretAcilisDegeri;
    expect(o.disTicaretAcik, isFalse, reason: 'mal tutacak depo/fabrika yok');
    o
      ..para = 1e9
      ..enYuksekDeger = 1e10;
    o.depoAc(ilBul(34));
    expect(o.disTicaretAcik, isTrue);
    expect(Ozellikler.disTicaret, isTrue);
  });

  test('kayıt: gidiş dönüş, eski kayıt, bozuk veri; geçmiş en çok 50', () {
    final o = hazir();
    o.ticaretMalKoy('d34', mal, 1, 34, 3000, 150);
    o.disTicaret.tanitildi = true;
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 2000, Tasima.deniz, 'd34', kilit: true), isNull);
    expect(o.ihracatSevkEt(ulkeBul(0), mal, 1000, Tasima.kara, o.disKaynaklari(mal).single), isNull);
    final t = ihracatTeklifleriUret(0).first;
    o.disTicaret.sozlesmeler.add(DisSozlesme(t.id, t.ulke, t.mal, 500, 123.45, 0, 40, kalan: 200, gelir: 999));
    o.disTicaret.kabul.add(t.id);
    for (var i = 0; i < 70; i++) {
      o.disTicaret.kayitEkle(DisKayit(i.isEven, i % 8, 'pamuk', 10.0 + i, 1000, 100, i));
    }
    expect(o.disTicaret.gecmis, hasLength(DisTicaretDurumu.enFazlaGecmis));
    final json = o.kaydet(DateTime(2027));
    final (y, _) = Oyun.yukle(json);
    expect(jsonEncode(y.disTicaret.toJson()), jsonEncode(o.disTicaret.toJson()));
    expect(y.disTicaret.sevkiyatlar, hasLength(2));
    expect(y.disTicaret.sevkiyatlar.first.kilit, isTrue);
    expect(y.disTicaret.sozlesmeler.single.kalan, 200);
    expect(y.disTicaretDegeri, closeTo(o.disTicaretDegeri, 1));
    expect(y.deger, closeTo(o.deger, 50), reason: 'yoldaki mal yükleyince de değerde');
    expect(json.length, lessThan(200000));
    // Eski kayıt.
    final j = jsonDecode(json) as Map<String, dynamic>..remove('dt');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.disTicaret.bos, isTrue);
    // Bozuk veri atlanır, çökmez.
    j['dt'] = {
      'n': 'x',
      'v': [
        [1, 2],
        'a',
        [1, 1, 99, 'olmayan', 5, 1, 0, 0, 34, 1, 1000, 0, '', -1, 0, 1, 1, 0, 0, 0]
      ],
      's': [
        [1]
      ],
      'g': [
        [1, 2]
      ],
      'u': {'x|y': 5, '1|pamuk|3': -2}
    };
    final (b, _) = Oyun.yukle(jsonEncode(j));
    expect(b.disTicaret.sevkiyatlar, isEmpty);
    expect(b.disTicaret.sozlesmeler, isEmpty);
    expect(b.disTicaret.talepKullanim, isEmpty);
  });

  test('çevrimdışı ilerleme: bir saatte uzun deniz sevkiyatı varır, para ve stok tutarlı', () {
    final o = hazir();
    expect(o.ithalatSiparisVer(ulkeBul(4), mal, 2000, Tasima.deniz, 'd34'), isNull);
    expect(o.ithalatSiparisVer(ulkeBul(6), 'seker', 800, Tasima.deniz, 'd34'), isNotNull, reason: 'şeker depoya konmaz; hedef bulunamaz');
    o.ilerle(3600);
    expect(o.disTicaret.sevkiyatlar, isEmpty);
    expect(o.depolar.first.stok['Butik'], 2000);
    expect(o.para, greaterThanOrEqualTo(0));
    expect(o.para.isFinite && o.deger.isFinite, isTrue);
  });

  test('fabrikaya ithalat: ham madde fabrika stoğuna girer (G03 bağı); G04 ihracat siparişi ayrı kalır', () {
    final o = hazir();
    final f = o.fabrikaKur(fabrikaTuruBul('un')!, ilBul(42))!
      ..aktif = false
      ..otoTedarik = false;
    expect(o.disHedefleri('pamuk').any((h) => h.yer == 'f${f.id}'), isTrue);
    expect(o.ithalatSiparisVer(ulkeBul(6), 'pamuk', 300, Tasima.deniz, 'f${f.id}'), isNull);
    variyor(o);
    expect(f.adet('pamuk'), 300);
    expect(f.maliyet['pamuk'], greaterThan(0));
    // Dolar kuru G04 ile aynı kaynaktan.
    expect(o.dolarKuru(), closeTo(kiymetliTaban('Döviz bürosu') * o.borsa.fon('doviz').fiyat, 1e-9));
  });

  testWidgets('dış ticaret ekranı çizilir: giriş kartı kademeli; pazar, ithalat ve ihracat formları', (t) async {
    t.view.physicalSize = const Size(360, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final yeni = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: ListView(children: [DisTicaretGirisi(yeni)]))));
    expect(find.text('İthalat ve ihracat'), findsNothing, reason: 'yeni oyuncuya görünmez');
    final o = hazir();
    o.ticaretMalKoy('d34', mal, 1, 34, 3000, 150);
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: ListView(children: [DisTicaretGirisi(o)]))));
    expect(find.text('İthalat ve ihracat'), findsOneWidget);
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: DisTicaretSayfasi(o)));
    expect(find.text('Nasıl çalışır?'), findsOneWidget);
    expect(find.text('Borealya'), findsOneWidget);
    await t.tap(find.text('Anladım'));
    await t.pump();
    Future<void> ac(Widget Function(BuildContext) f) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => alttanAc(c, f), child: const Text('AC'))))));
      await t.tap(find.text('AC'));
      await t.pumpAndSettle();
    }

    await ac((_) => IthalatFormu(o, ulke: ulkeBul(4)));
    expect(find.text('SİPARİŞ VER'), findsOneWidget);
    expect(find.textContaining('Toplam maliyet'), findsOneWidget);
    await ac((_) => IhracatFormu(o, ulke: ulkeBul(0)));
    expect(t.takeException(), isNull);
    expect(find.text('SEVK ET'), findsOneWidget);
    await t.ensureVisible(find.text('SEVK ET'));
    await t.tap(find.text('SEVK ET'));
    await t.pumpAndSettle();
    expect(o.disTicaret.sevkiyatlar, hasLength(1));
    expect(t.takeException(), isNull);
  });
}
