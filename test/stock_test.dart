import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun yeni([int tohum = 3]) => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(tohum));

/// Bütün şube ve depolarda ürün kırılımı toplamla tutarlı, hiçbir şey negatif değil.
void tutarli(Oyun o) {
  for (final s in o.subeler) {
    expect(s.stok, greaterThanOrEqualTo(0));
    expect(s.urunStok.toplam, closeTo(s.stok, 1e-6), reason: '${s.ad} ürün kırılımı');
    for (final p in s.urunStok.partiler) {
      expect(p.miktar, greaterThan(0));
      expect(p.tazelik, inInclusiveRange(0, 1));
    }
  }
  for (final d in o.depolar) {
    for (final e in d.stok.entries) {
      expect(e.value, greaterThanOrEqualTo(0));
      expect(d.urunStok[e.key]!.toplam, closeTo(e.value, 1e-6));
    }
  }
  expect(o.para.isFinite && o.deger.isFinite, isTrue);
}

void main() {
  setUp(() => Ses.etkin = false);

  test('her ürünün en az iki tedarikçisi var; üç kalite ve 90 gün vade bulunur', () {
    for (final m in tumMeslekler) {
      final l = tedarikcileri(m);
      for (var u = 0; u < urunSayisi; u++) {
        expect(l.where((f) => f.satar(u)).length, greaterThanOrEqualTo(2), reason: '${m.ad} $u');
      }
      expect(l.map((f) => f.kalite).toSet().containsAll([0, 1, 2]), isTrue);
      expect(l.any((f) => f.enUzunVade == 90), isTrue);
      expect(l.map((f) => f.id).toSet().length, l.length);
      for (final f in l) {
        expect(f.minAdet(m), lessThanOrEqualTo(f.maksAdet(m)));
        expect(tedarikciBul(f.id), same(f));
      }
    }
  });

  test('yeni oyunda stok raftaki ürünlere bölünür, satışta toplamla birlikte azalır', () {
    final o = yeni();
    final s = o.sube;
    expect(s.urunStok.urunler, s.raftakiler.toSet());
    tutarli(o);
    final once = s.stok;
    o.ilerle(20);
    expect(s.stok, lessThan(once));
    expect(s.buAy.smm, closeTo((once - s.stok) * s.birimMaliyet, 1));
    tutarli(o);
    final r = o.urunRaporlari(sube: s);
    expect(r.fold(0.0, (t, x) => t + x.ciro), closeTo(s.buAy.gelir, 1), reason: 'ürün cirosu dükkan cirosuna eşit');
  });

  test('para ve stok negatife düşmez; olmayan mal sevk edilemez', () {
    final o = yeni()..para = 10;
    final s = o.sube;
    final t = o.teklifler(s.meslek, s.plaka, 100).first;
    expect(o.siparisVer(t, Hedef.sube(s)), isFalse);
    expect(o.para, 10);
    o.para = 1e8;
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    final b = o.subeler[1];
    expect(o.transferEt(Hedef.sube(s), Hedef.sube(b), s.meslek, s.stok + 10), isFalse);
    expect(o.transferEt(Hedef.sube(s), Hedef.sube(b), s.meslek, s.urunStok.miktar(2) + 1, urun: 2), isFalse);
    expect(o.transferEt(Hedef.sube(s), Hedef.sube(s), s.meslek, 5), isFalse, reason: 'aynı yere transfer olmaz');
    o.para = 0;
    expect(o.transferEt(Hedef.sube(s), Hedef.sube(b), s.meslek, 10), isFalse, reason: 'nakliye parası yok');
    expect(o.para, 0);
    tutarli(o);
  });

  test('şubeler arası ve depolar arası ürün transferi', () {
    final o = yeni()..para = 1e8;
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    final a = o.subeler[0], b = o.subeler[1];
    final cikolata = a.urunStok.miktar(2), toplam = a.stok, para = o.para;
    expect(o.transferEt(Hedef.sube(a), Hedef.sube(b), a.meslek, 50, urun: 2), isTrue);
    expect(o.para, lessThan(para), reason: 'nakliye ödenir');
    expect(a.urunStok.miktar(2), closeTo(cikolata - 50, 1e-6));
    expect(a.stok, closeTo(toplam - 50, 1e-6));
    expect(o.yoldaUrun(b, 2), 50);
    o.sevkiyatlariGetir();
    expect(b.urunStok.miktar(2), 50);
    expect(b.birimMaliyet, greaterThan(a.birimMaliyet), reason: 'İstanbul-Ankara nakliyesi maliyete eklenir');
    // Depodan depoya.
    o.depoAc(ilBul(6));
    o.depoAc(ilBul(35));
    final d1 = o.depolar[0], d2 = o.depolar[1];
    expect(o.siparisVer(o.teklif(a.meslek, 6, 6, 3000, urun: 2), Hedef.depo(d1)), isTrue);
    o.sevkiyatlariGetir();
    expect(d1.urunStok[a.meslek.ad]!.miktar(2), 3000);
    expect(o.transferEt(Hedef.depo(d1), Hedef.depo(d2), a.meslek, 1000), isTrue);
    o.sevkiyatlariGetir();
    expect(d1.adet(a.meslek.ad), 2000);
    expect(d2.urunStok[a.meslek.ad]!.miktar(2), 1000);
    tutarli(o);
  });

  test('premium mal pahalı ama müşteri daha çok ister; ürün bazlı sipariş yalnızca o ürünü getirir', () {
    final o = yeni()..para = 1e8;
    final s = o.sube, m = s.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.single;
    final f = tedarikcileri(m).firstWhere((f) => f.kalite == 2);
    final u = f.urunler.first;
    final adet = max(f.minAdet(m), 1000.0);
    final t = o.firmaTeklifi(f, m, urun: u, hedefPlaka: 34, adet: adet);
    expect(t.kalite, 2);
    expect(t.birimAlis, greaterThan(o.teklif(m, f.plaka, 34, adet, urun: u).birimAlis), reason: 'premium daha pahalı');
    expect(o.teklifSorunu(t, Hedef.depo(d)), isNull);
    expect(o.siparisVer(t, Hedef.depo(d)), isTrue);
    expect(o.sevkiyatlar.single.parti!.urunler, {u});
    o.sevkiyatlariGetir();
    final gelen = d.urunStok[m.ad]!.miktar(u);
    expect(gelen, greaterThan(0));
    expect(gelen, lessThanOrEqualTo(adet));
    if (!s.raftakiler.contains(u)) {
      s.raf = [u, ...s.raftakiler.take(2)];
    }
    s.stok = 0;
    o.ilerle(0.01);
    final standart = o.urunIstek(s, u);
    expect(o.sevkEt(d, s, min(300.0, gelen).floorToDouble(), urun: u), isTrue);
    o.sevkiyatlariGetir();
    expect(s.urunStok.kalite(u), 2);
    expect(o.urunIstek(s, u), greaterThan(standart));
    expect(o.kaliteMemnuniyetEtkisi(s), greaterThan(0));
    tutarli(o);
  });

  test('vadeli alım borç olarak yazılır, şirket değerinden düşer ve vadesinde ödenir', () {
    final o = yeni()..para = 1e7;
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.single;
    final f = tedarikcileri(m).firstWhere((f) => f.enUzunVade >= 30);
    final adet = min(f.maksAdet(m), max(f.minAdet(m), 2000.0));
    final t = o.firmaTeklifi(f, m, hedefPlaka: 34, adet: adet, vade: 30);
    expect(t.vadeFarki, greaterThan(0));
    expect(t.pesinOdeme, 0);
    final top = o.teklif(m, 34, 34, adet);
    expect(o.teklifSorunu(Teklif(m, 34, 34, adet, top.birimAlis, top.indirim, top.nakliye, vade: 30), Hedef.depo(d)), isNotNull,
        reason: 'toptancı vadeli satmaz');
    final para = o.para, deger = o.deger;
    expect(o.siparisVer(t, Hedef.depo(d)), isTrue);
    expect(o.para, para, reason: 'vadeli alımda para hemen çıkmaz');
    expect(o.ticariBorclar.single.tutar, closeTo(t.toplamBorc, 0.01));
    final kdv = t.odenecek - t.alisToplam - t.nakliye.ucret;
    expect(o.deger, closeTo(deger - kdv - t.vadeFarki, 1), reason: 'borç şirket değerine yansır');
    expect(o.merkez.last.faiz, closeTo(t.vadeFarki, 0.01), reason: 'vade farkı finansman gideri');
    for (var g = 0; g < 31; g++) {
      o.ilerle(gunSuresi);
    }
    expect(o.ticariBorclar, isEmpty, reason: 'vadesi gelince ödendi');
    expect(o.iliski(f.id).alim, greaterThan(0));
    tutarli(o);
  });

  test('vadeli borç ödenemezse gecikme faizi işler, sonra icra ve kredi notu düşer', () {
    final o = yeni()..para = 1e7;
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.single;
    final f = tedarikcileri(m).firstWhere((f) => f.enUzunVade >= 30);
    final adet = min(f.maksAdet(m), max(f.minAdet(m), 2000.0));
    expect(o.siparisVer(o.firmaTeklifi(f, m, hedefPlaka: 34, adet: adet, vade: 30), Hedef.depo(d)), isTrue);
    final borc = o.ticariBorclar.single.tutar;
    o
      ..para = 0
      ..sube.stok = 0;
    final not = o.banka.krediNotu;
    for (var g = 0; g < 33; g++) {
      o.ilerle(gunSuresi);
    }
    expect(o.ticariBorclar.single.gecikenGun, greaterThan(0));
    expect(o.ticariBorclar.single.tutar, greaterThan(borc), reason: 'gecikme faizi');
    expect(o.iliski(f.id).geciken, 1);
    final t2 = o.firmaTeklifi(f, m, hedefPlaka: 34, adet: adet, vade: 30);
    expect(o.teklifSorunu(t2, Hedef.depo(d)), contains('Geciken'), reason: 'borcu geciken vadeli alamaz');
    for (var g = 0; g < icraGunu; g++) {
      o.ilerle(gunSuresi);
    }
    expect(o.ticariBorclar, isEmpty);
    expect(o.banka.krediNotu, lessThan(not));
    expect(o.haberler.any((h) => h.metin.contains('icra')), isTrue);
  });

  test('uzun vadeli anlaşma düzenli sipariş verir, fiyat yalnızca enflasyonla değişir', () {
    final o = yeni()..para = 1e8;
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.single;
    final f = tedarikcileri(m).first;
    final adet = max(f.minAdet(m), m.sektor.paletBasi * 2);
    expect(o.anlasmaSorunu(f, m, null, adet, 0, Hedef.depo(d)), isNull);
    expect(o.anlasmaYap(f, m, adet: adet, periyot: 2, sureAy: 1, h: Hedef.depo(d)), isTrue);
    expect(o.anlasmaYap(f, m, adet: adet, periyot: 2, sureAy: 1, h: Hedef.depo(d)), isFalse, reason: 'aynısı iki kez olmaz');
    final a = o.anlasmalar.single;
    final siparis = o.siparisSayisi;
    for (var g = 0; g < 6; g++) {
      o.ilerle(gunSuresi);
    }
    expect(a.teslim, greaterThanOrEqualTo(2));
    expect(o.siparisSayisi - siparis, a.teslim);
    final t = o.anlasmaTeklifi(a, Hedef.depo(d))!;
    expect(t.birimAlis, closeTo(a.birimAlis * o.endeks / a.endeks, 1e-9));
    final ceza = o.anlasmaCezasiTutar(a);
    final para = o.para;
    expect(o.anlasmaIptal(a), isTrue);
    expect(o.para, closeTo(para - ceza, 0.01));
    expect(o.anlasmalar, isEmpty);
  });

  test('bozulabilir mal ömrü bitince fire olur; soğuk hava deposu ömrü uzatır', () {
    final o = yeni()..para = 1e8;
    final m = o.sube.meslek; // Bakkal: 0 ekmek (3 gün), 1 süt (5 gün, soğuk)
    expect(urunOmru(m, 0).gun, 3);
    expect(urunOmru(m, 1).soguk, isTrue);
    o.depoAc(ilBul(34));
    o.depoAc(ilBul(41));
    final normal = o.depolar[0], soguk = o.depolar[1];
    expect(o.sogukDepoYap(soguk), isTrue);
    expect(o.sogukDepoYap(soguk), isFalse);
    expect(o.depoEnerji(soguk), greaterThan(0), reason: 'elektrik gideri');
    expect(o.depoEnerji(normal), 0);
    for (final d in [normal, soguk]) {
      expect(o.siparisVer(o.teklif(m, d.plaka, d.plaka, 1000, urun: 1), Hedef.depo(d)), isTrue);
      expect(o.sevkiyatlar.last.soguk, isTrue, reason: 'süt soğutmalı araçla gelir');
    }
    o.sevkiyatlariGetir();
    final smm = o.merkez.last.smm;
    for (var g = 0; g < 4; g++) {
      o.ilerle(gunSuresi);
    }
    expect(normal.adet(m.ad), 0, reason: 'soğutmasız depoda süt 2 günde bozulur');
    expect(soguk.adet(m.ad), 1000, reason: 'soğuk hava deposunda 8 gün dayanır');
    expect(o.merkez.last.smm, greaterThan(smm + 1000 * o.teklif(m, 34, 34, 1000, urun: 1).birimAlis * 0.5), reason: 'fire gider yazılır');
    for (var g = 0; g < 6; g++) {
      o.ilerle(gunSuresi);
    }
    expect(soguk.adet(m.ad), 0);
    tutarli(o);
  });

  test('soğuk zincir olmadan taşınan soğuk ürün yolda bozulur', () {
    final o = yeni()..para = 1e8;
    final m = o.sube.meslek;
    o.depoAc(ilBul(65));
    final d = o.depolar.single;
    final t = o.teklif(m, 34, 65, 1000, urun: 1);
    final sogutmasiz = Teklif(m, 34, 65, 1000, t.birimAlis, t.indirim, o.nakliye(34, 65, 2), urun: 1);
    expect(t.nakliye.ucret, greaterThan(sogutmasiz.nakliye.ucret), reason: 'frigorifik araç pahalı');
    expect(o.siparisVer(sogutmasiz, Hedef.depo(d)), isTrue);
    o.sevkiyatlariGetir();
    expect(d.adet(m.ad), lessThan(1000));
    expect(o.haberler.first.metin, contains('bozuldu'));
  });

  test('eksik teslimatta para iade edilir', () {
    final o = yeni()..para = 1e6;
    final s = o.sube..stok = 0;
    o.sevkiyatlar.add(Sevkiyat(s.meslekAdi, 100, 40, 'Deneme', '', 10,
        hedefSube: 0, parti: Stok([Parti(2, 100, 40)]), teslimOrani: 0.8, iadeBirim: 33));
    final para = o.para;
    o.sevkiyatlariGetir();
    expect(s.stok, closeTo(80, 1e-6));
    expect(o.para, closeTo(para + 20 * 33, 0.01));
  });

  test('zincir kuralı bütün şubelere uygulanır; müdür ürün bazında sipariş verir', () {
    final o = yeni()..para = 1e8;
    final m = o.sube.meslek;
    o.subeAc(m, ilBul(6));
    o.subeAc(m, ilBul(35));
    expect(o.zincirOtomasyon(m, true, mudurAta: true), 3);
    expect(o.subeler.every((s) => s.var_('mudur') && s.otoSiparis), isTrue);
    o.urunAyariYap(o.subeler[0], 2, StokAyari(10, 50));
    expect(o.zincirKuraliUygula(m, 2, UrunKurali(1, 3)), 3);
    expect(o.subeler[0].stokAyarlari, isEmpty, reason: 'toplu uygulama şube ayarını siler');
    for (final s in o.subeler) {
      expect(o.stokSiniri(s, 2), isNotNull);
      expect(o.kuralKaynagi(s, 2), 'zincir');
      expect(o.stokSiniri(s, 0), isNull);
      s.stok = 0;
    }
    o.ilerle(2);
    expect(o.sevkiyatlar, isNotEmpty);
    for (final v in o.sevkiyatlar) {
      expect(v.parti!.urunler, {2}, reason: 'yalnızca kuralı olan ürün sipariş edildi');
    }
    final s = o.subeler.first;
    final (mn, mx) = o.stokSiniri(s, 2)!;
    expect(o.yoldaUrun(s, 2), lessThanOrEqualTo(mx + 0.5));
    expect(mn, lessThanOrEqualTo(mx));
    expect(o.zincirFiyatUygula(m, 2, 1.2), 3);
    expect(o.subeler.every((s) => (s.carpan(2) - 1.2).abs() < 1e-9), isTrue);
    o.zincirOtomasyon(m, false);
    final n = o.siparisSayisi;
    for (final s in o.subeler) {
      s.stok = 0;
    }
    o.sevkiyatlar.clear();
    o.ilerle(3);
    expect(o.siparisSayisi, n, reason: 'otomasyon kapalıyken müdür sipariş vermez');
  });

  test('satılmayan, en çok satan ve en çok kâr ettiren ürünler raporlanır', () {
    final o = yeni();
    final s = o.sube;
    s.raf = [0, 2, 3];
    o.ilerle(gunSuresi * 2);
    final r = o.urunRaporlari();
    final sut = r.firstWhere((x) => x.urun == 1);
    expect(sut.adet, 0, reason: 'raftan kalkan ürün satılmaz');
    if (sut.stok >= 1) expect(o.satilmiyor(sut), isTrue);
    final satan = [...r]..sort((a, b) => b.adet.compareTo(a.adet));
    expect(satan.first.adet, greaterThan(0));
    final karli = [...r]..sort((a, b) => b.kar.compareTo(a.kar));
    expect(karli.first.kar, greaterThanOrEqualTo(karli.last.kar));
    final (geri, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(geri.urunRaporlari().length, r.length);
  });

  test('kayıt ve yükleme: partiler, kurallar, borç, anlaşma, sadakat ve soğuk depo korunur', () {
    final o = yeni()..para = 1e8;
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.single;
    o.sogukDepoYap(d);
    final f = tedarikcileri(m).firstWhere((f) => f.enUzunVade >= 30);
    final adet = min(f.maksAdet(m), max(f.minAdet(m), 2000.0));
    expect(o.siparisVer(o.firmaTeklifi(f, m, hedefPlaka: 34, adet: adet, vade: 60), Hedef.depo(d)), isTrue);
    expect(o.anlasmaYap(f, m, adet: adet, periyot: 5, sureAy: 2, h: Hedef.depo(d), vade: 30), isTrue);
    o.urunAyariYap(o.sube, 1, StokAyari(20, 200, firma: f.id, vade: 30));
    o.zincirKuraliUygula(m, 0, UrunKurali(1, 2), subeAyarlariniSil: false);
    o.ilerle(5);
    final (g, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    expect(g.deger, closeTo(o.deger, 1));
    expect(g.sube.urunStok.partiler.length, o.sube.urunStok.partiler.length);
    expect(g.sube.urunStok.toplam, closeTo(o.sube.stok, 1e-6));
    for (final u in o.sube.raftakiler) {
      expect(g.sube.urunStok.miktar(u), closeTo(o.sube.urunStok.miktar(u), 0.05));
      expect(g.sube.urunStok.kalite(u), o.sube.urunStok.kalite(u));
    }
    expect(g.sube.stokAyarlari[1]!.firma, f.id);
    expect(g.sube.stokAyarlari[1]!.max, 200);
    expect(g.zincirAyarlari[m.ad]!.urunler[0]!.maxGun, 2);
    expect(g.ticariBorclar.single.tutar, closeTo(o.ticariBorclar.single.tutar, 0.01));
    expect(g.anlasmalar.single.firma, f.id);
    expect(g.anlasmalar.single.vade, 30);
    expect(g.iliski(f.id).alim, closeTo(o.iliski(f.id).alim, 1));
    expect(g.depolar.single.soguk, isTrue);
    expect(g.sevkiyatlar.length, o.sevkiyatlar.length);
    for (var i = 0; i < g.sevkiyatlar.length; i++) {
      expect(g.sevkiyatlar[i].parti?.toplam, closeTo(o.sevkiyatlar[i].parti!.toplam, 0.05));
      expect(g.sevkiyatlar[i].firma, o.sevkiyatlar[i].firma);
    }
    // Yeni borç ve anlaşma kimlikleri eskileriyle çakışmaz.
    expect(g.siparisVer(g.firmaTeklifi(f, m, hedefPlaka: 34, adet: adet, vade: 30), Hedef.depo(g.depolar.single)), isTrue);
    expect(g.ticariBorclar.map((b) => b.id).toSet().length, g.ticariBorclar.length);
    tutarli(g);
  });

  test('ürün kırılımı olmayan eski kayıt açılır, stok ürünlere doğru göç eder', () {
    final o = yeni()..para = 1e7;
    final m = o.sube.meslek;
    o.depoAc(ilBul(6));
    expect(o.siparisVer(o.teklif(m, 6, 6, 3000), Hedef.depo(o.depolar.single)), isTrue);
    o.sevkiyatlariGetir();
    expect(o.siparisVer(o.teklifler(m, 34, 300).first, Hedef.sube(o.sube)), isTrue);
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
    for (final s in j['subeler']) {
      (s as Map).remove('us');
      s.remove('ui');
    }
    for (final d in j['depolar']) {
      (d as Map).remove('us');
    }
    for (final v in j['sevkiyatlar']) {
      (v as Map).remove('pt');
    }
    j.remove('tedarik');
    final (g, _) = Oyun.yukle(jsonEncode(j));
    expect(g.sube.stok, o.sube.stok);
    expect(g.sube.urunStok.toplam, closeTo(o.sube.stok, 1e-6));
    expect(g.sube.urunStok.urunler, g.sube.raftakiler.toSet());
    expect(g.depolar.single.urunStok[m.ad]!.toplam, closeTo(3000, 1e-6));
    expect(g.deger, closeTo(o.deger, 1));
    g.sevkiyatlariGetir();
    expect(g.sube.urunStok.toplam, closeTo(g.sube.stok, 1e-6));
    expect(g.sevkEt(g.depolar.single, g.sube, 100), isTrue);
    tutarli(g);
  });

  test('iki yıl boyunca otomasyonla stok ve para tutarlı kalır', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Manav'), ilBul(7), 'Taze', rastgele: Random(11))..para = 3e6;
    final m = o.sube.meslek;
    o.subeAc(m, ilBul(6));
    o.depoAc(ilBul(7));
    o.depolar.single.otomatik = true;
    o.zincirOtomasyon(m, true, mudurAta: true);
    o.zincirKuraliUygula(m, 0, UrunKurali(1, 3, firma: tedarikcileri(m).firstWhere((f) => f.satar(0)).id));
    for (var ay = 0; ay < 24; ay++) {
      o.ilerle(aySuresi);
      tutarli(o);
    }
    expect(o.toplamSatis, greaterThan(0));
    final (g, _) = Oyun.yukle(o.kaydet(DateTime(2029)));
    expect(g.deger, closeTo(o.deger, 1));
  });
}
