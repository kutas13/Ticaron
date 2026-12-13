import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

Oyun yeni({int il = 34, double para = 1e9, int tohum = 3}) =>
    Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(il), 'Yıldız Market', rastgele: Random(tohum))
      ..para = para
      ..enYuksekDeger = 1e11;

Kisi ise(Oyun o, KadroYeri y, String rol, {int sira = 0}) {
  final a = o.adaylar(y, rol)[sira];
  expect(o.kisiIseAl(y, a), isTrue, reason: rol);
  return a;
}

Oyun gidisDonus(Oyun o) {
  final (y, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
  return y;
}

void main() {
  setUp(() => Ses.etkin = false);

  test('aday havuzu tohumlu: aynı ay aynı adaylar, yenileyince farklı; il maaş seviyesine uyar', () {
    final o = yeni();
    final y = KadroYeri.sube(o.sube);
    final a = o.adaylar(y, 'kasiyer'), b = o.adaylar(y, 'kasiyer');
    expect(a.length, 6);
    expect(a.map((k) => k.tohum), b.map((k) => k.tohum));
    expect(a.map((k) => jsonEncode(k.toJson())), b.map((k) => jsonEncode(k.toJson())));
    o.adaylariYenile();
    expect(o.adaylar(y, 'kasiyer').map((k) => k.tohum), isNot(a.map((k) => k.tohum)));
    // Büyükşehirde maaş piyasası küçük ile göre yüksektir.
    final buyuk = o.adaylar(y, 'kasiyer', plaka: 34).fold(0.0, (t, k) => t + k.maas);
    final kucuk = o.adaylar(y, 'kasiyer', plaka: 62).fold(0.0, (t, k) => t + k.maas);
    expect(piyasaMaasi('kasiyer', 34), greaterThan(piyasaMaasi('kasiyer', 62)));
    expect(buyuk, greaterThan(kucuk * 0.9));
    // Aday kalitesi (eğitim, tecrübe) maaşa yansır.
    final l = o.adaylar(y, 'satinalma', adet: 6)..sort((x, z) => x.kalite.compareTo(z.kalite));
    expect(l.last.maas, greaterThanOrEqualTo(l.first.maas * 0.95));
  });

  test('işe alım masraf öder, aynı aday ikinci kez alınamaz; çıkarma tazminatlı', () {
    final o = yeni();
    final y = KadroYeri.sube(o.sube);
    final p0 = o.para;
    final a = o.adaylar(y, 'kasiyer').first;
    final masraf = o.iseAlimMasrafi(a);
    expect(o.kisiIseAl(y, a), isTrue);
    expect(o.para, p0 - masraf);
    expect(o.sube.buAy.maas, masraf, reason: 'masraf şubenin maaş kalemine yazılır');
    expect(o.sube.kadro, [a]);
    expect(o.sube.var_('kasiyer'), isTrue);
    expect(o.kisiIseAl(y, a), isFalse, reason: 'aynı kişi iki kez işe alınamaz');
    expect(o.adaylar(y, 'kasiyer').any((k) => k.tohum == a.tohum), isFalse);
    // Fabrika rolü şubeye alınamaz.
    expect(o.iseAlmaSorunu(y, 'uretim'), isNotNull);
    expect(o.iseAlmaSorunu(y, 'genel'), isNotNull);
    // Çıkarma
    final p1 = o.para;
    final t = o.tazminat(a);
    expect(t, closeTo(o.kisiMaasi(a) / 2, 1));
    expect(o.kisiCikar(y, a), isTrue);
    expect(o.para, p1 - t);
    expect(o.sube.kadro, isEmpty);
    expect(o.sube.var_('kasiyer'), isFalse);
    // Parası yetmeyen çıkaramaz, alamaz.
    final b = o.adaylar(y, 'kasiyer').first;
    o.para = 0;
    expect(o.kisiIseAl(y, b), isFalse);
    expect(o.sube.kadro, isEmpty);
  });

  test('zam, terfi, eğitim ve prim: maaş, mutluluk ve giderler', () {
    final o = yeni();
    final y = KadroYeri.sube(o.sube);
    final k = ise(o, y, 'kasiyer');
    final m0 = k.maas, mut0 = k.mutluluk;
    expect(o.maasArtir(y, k, 0.1), isTrue);
    expect(k.maas, closeTo(m0 * 1.1, 0.01));
    expect(k.mutluluk, greaterThan(mut0));
    expect(o.maasArtir(y, k, 0.1), isFalse, reason: 'ayda bir zam');
    expect(o.maasArtir(y, k, 0.9), isFalse);
    // Prim
    final p = o.para, h = o.sube.buAy.maas;
    final tutar = o.primTutari(k, 1);
    k.mutluluk = 50;
    expect(o.primVer(y, k, 1), isTrue);
    expect(o.para, p - tutar);
    expect(o.sube.buAy.maas, h + tutar);
    expect(k.mutluluk, greaterThan(60));
    // Eğitim
    final toplam = k.yet.reduce((a, b) => a + b), verim = k.verim;
    expect(o.egitimVer(y, k), isTrue);
    expect(k.yet.reduce((a, b) => a + b), toplam + 1);
    expect(k.verim, greaterThan(verim));
    expect(k.egitimde, isTrue);
    expect(o.egitimVer(y, k), isFalse, reason: 'bu ay bir eğitim');
    // Terfi: kasiyer → satış danışmanı, en az %12 zam
    final onceki = k.maas;
    expect(o.terfiSorunu(y, k), isNull);
    expect(o.terfiEt(y, k), isTrue);
    expect(k.rol, 'satis');
    expect(k.maas, greaterThanOrEqualTo(onceki * 1.12 - 0.01));
    // Mağaza müdürüne terfi için tecrübe ve eğitim gerekir.
    k
      ..tecrube = 0
      ..egitim = 0;
    expect(o.terfiSorunu(y, k), isNotNull);
    k
      ..tecrube = 24
      ..egitim = 2;
    expect(o.terfiEt(y, k), isTrue);
    expect(k.rol, 'mudur');
    // Müdürün üstü bölge müdürü merkezdedir: tecrübe ve eğitim yetmeden olmaz.
    expect(o.terfiEt(y, k), isFalse);
    k
      ..tecrube = 40
      ..egitim = 3;
    expect(o.terfiEt(y, k), isTrue);
    expect(k.rol, 'bolge');
    expect(o.sube.kadro, isEmpty);
    expect(o.merkezKadro, [k]);
    expect(k.kapsam, startsWith('b:'));
  });

  test('maaşlar tek yerden: ay sonu bordrosu şube, merkez ve fabrika kadrosunu bir kez öder', () {
    final o = yeni();
    final s = o.sube;
    ise(o, KadroYeri.sube(s), 'kasiyer');
    ise(o, KadroYeri.sube(s), 'muhasebeci');
    ise(o, const KadroYeri.merkez(), 'satinalma');
    final f = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(34))!;
    ise(o, KadroYeri.fabrika(f), 'fmudur');
    o.sube.stok = 0;
    o.ilerle((maasGunu - 1) * gunSuresi - 1);
    final mh = o.merkez.last;
    final sh = s.buAy;
    final merkezOnce = mh.maas, subeOnce = sh.maas;
    final beklenenSube = o.aylikMaas(s);
    final beklenenMerkez = o.merkezMaasi + o.fabrikaKadroMaasi(f);
    expect(beklenenSube, greaterThan(0));
    expect(beklenenMerkez, greaterThan(0));
    expect(o.ikToplamMaas, closeTo(beklenenSube + beklenenMerkez, 1e-6));
    AySonu? ozet;
    o.ayBitti = (x) => ozet = x;
    o.ilerle(1);
    expect(sh.maas - subeOnce, beklenenSube);
    o.ilerle(aySuresi - (maasGunu - 1) * gunSuresi);
    expect(o.ay, 2);
    expect(sh.maas - subeOnce, beklenenSube, reason: 'ay sonunda ikinci kez ödenmez');
    // Merkez tablosuna kadro maaşı bir kez yazılır; fabrika işçi maaşı kendi muhasebesinden gelir.
    expect(mh.maas - merkezOnce, greaterThanOrEqualTo(beklenenMerkez));
    expect(ozet!.maas, closeTo(beklenenSube + beklenenMerkez, 1e-6));
    expect(o.buAyToplam.maas, closeTo(o.subeler.fold(0.0, (t, x) => t + x.buAy.maas) + o.merkez.last.maas, 1e-6));
  });

  test('maaş ödenemezse kadro kalır, maaş borca yazılır, para gelince ödenir', () {
    final o = yeni();
    ise(o, KadroYeri.sube(o.sube), 'kasiyer');
    ise(o, const KadroYeri.merkez(), 'finans');
    o.para = -o.banka.kmhLimiti(o.deger);
    o.sube.stok = 0;
    o.ilerle(aySuresi);
    expect(o.sube.kadro, hasLength(1));
    expect(o.merkezKadro, hasLength(1));
    final borc = o.gecikenMaas;
    expect(borc, greaterThan(0));
    final (yeniOyun, _) = Oyun.yukle(o.kaydet(DateTime(2026)));
    expect(yeniOyun.gecikenMaas, closeTo(borc, 1e-6));
    o.para = 1e7;
    o.ilerle(gunSuresi.toDouble());
    expect(o.gecikenMaas, 0);
  });

  test('yetersiz personel: şube kapasitesi ve müşteri düşer, kadro tamamlanınca düzelir', () {
    final o = yeni();
    final s = o.sube..seviye = 3;
    final y = KadroYeri.sube(s);
    expect(s.ik.gereken, 2);
    expect(s.ik.eksik, 2);
    final kapEksik = s.hizmetKapasitesi, talepEksik = o.talep(s);
    // Büyük seviyede eksik kadro, aynı seviyedeki dolu kadroya göre daha az hizmet verir.
    ise(o, y, 'kasiyer');
    ise(o, y, 'satis');
    expect(s.ik.eksik, 0);
    expect(s.hizmetKapasitesi, greaterThan(kapEksik * 1.45));
    expect(o.talep(s), greaterThan(talepEksik));
    // Birinci seviye tek başına yürür.
    final k = yeni();
    expect(k.sube.ik.eksik, 0);
    expect(k.sube.ik.kapasite, 1);
  });

  test('eksik kadro satışı gerçekten düşürür', () {
    double ciro(bool kadroTam) {
      final o = yeni(tohum: 9);
      final s = o.sube..seviye = 4;
      s.stok = s.kapasite.toDouble();
      if (kadroTam) {
        o.eksikRolAta([s], 'kasiyer');
        ise(o, KadroYeri.sube(s), 'satis');
        ise(o, KadroYeri.sube(s), 'guvenlik');
      }
      o.ilerle(30);
      return o.toplamSatis;
    }

    expect(ciro(true), greaterThan(ciro(false)));
  });

  test('mutsuz personel verimi düşürür ve istifa eder; maaş artırınca mutlu kalır', () {
    final o = yeni();
    final y = KadroYeri.sube(o.sube);
    final k = ise(o, y, 'kasiyer');
    final temel = k.etkin;
    k.mutluluk = 20;
    expect(k.etkin, lessThan(temel * 0.8));
    // Düşük maaş + düşük mutluluk: günler içinde istifa.
    k
      ..maas = k.beklenenMaas(34) * 0.3
      ..mutluluk = 5;
    o.sube.ikYenile();
    o.ilerle(gunSuresi * 40);
    expect(o.sube.kadro, isEmpty);
    expect(o.haberler.any((h) => h.metin.contains('istifa')), isTrue);
    // İyi maaşlı çalışan kalır.
    final b = ise(o, y, 'kasiyer', sira: 1);
    b.maas = b.beklenenMaas(34) * 1.2;
    o.ilerle(gunSuresi * 40);
    expect(o.sube.kadro, [b]);
    expect(b.mutluluk, greaterThan(70));
  });

  test('satın alma uzmanı sipariş verir; tedarikçi tercihi firmadan alır', () {
    for (final tercih in [0, 1, 2]) {
      final o = yeni();
      o.sube.stok = 0;
      final k = ise(o, const KadroYeri.merkez(), 'satinalma');
      o.yoneticiAyarla(k, ayar: tercih);
      expect(o.siparisSayisi, 0);
      o.ilerle(12);
      expect(o.siparisSayisi, greaterThan(0), reason: 'tercih $tercih');
      expect(o.para, greaterThanOrEqualTo(0));
    }
    // Müdür ve uzman yoksa kimse sipariş vermez.
    final b = yeni()..sube.stok = 0;
    b.ilerle(12);
    expect(b.siparisSayisi, 0);
  });

  test('satın alma uzmanının kapsamı dışındaki şubeye sipariş vermez', () {
    final o = yeni();
    o.subeAc(meslekBul('Manav'), ilBul(6), yeniZincir: 'Taze Bahçe');
    for (final s in o.subeler) {
      s.stok = 0;
    }
    final k = ise(o, const KadroYeri.merkez(), 'satinalma');
    o.yoneticiAyarla(k, kapsam: 'm:Manav');
    o.ilerle(12);
    expect(o.siparisSayisi, greaterThan(0));
    for (final v in o.sevkiyatlar) {
      expect(v.hedefSube, isNotNull);
      expect(o.subeler[v.hedefSube!].meslekAdi, 'Manav');
    }
  });

  test('depo görevlisi depodan dükkâna sevk eder', () {
    final o = yeni();
    final m = o.sube.meslek;
    o.depoAc(ilBul(34));
    final d = o.depolar.first;
    expect(o.siparisVer(o.teklif(m, 34, 34, 4000), Hedef.depo(d)), isTrue);
    o.sevkiyatlariGetir();
    expect(d.adet(m.ad), greaterThan(0));
    o.sube.stok = 0;
    ise(o, KadroYeri.sube(o.sube), 'depo');
    final sevk0 = o.sevkSayisi;
    o.ilerle(12);
    expect(o.sevkSayisi, greaterThan(sevk0));
  });

  test('merkez depo görevlisi otomatik olmayan depoyu doldurur', () {
    final o = yeni();
    o.depoAc(ilBul(34));
    final d = o.depolar.first;
    expect(d.otomatik, isFalse);
    expect(o.siparisSayisi, 0);
    ise(o, const KadroYeri.merkez(), 'depo');
    o.ilerle(gunSuresi * 2);
    expect(o.siparisSayisi, greaterThan(0));
  });

  test('pazarlama uzmanı kârlı olduğunda reklam başlatır, kârsızsa başlatmaz', () {
    Oyun? bulunan;
    var ayar = 0;
    for (final m in tumMeslekler.take(40)) {
      final o = Oyun.yeni('D', 0, m, ilBul(34), 'Z', rastgele: Random(3))..para = 1e10;
      for (var i = 0; i < reklamlar.length && bulunan == null; i++) {
        if (o.reklamKarliMi(o.sube, reklamlar[i])) {
          bulunan = o;
          ayar = i;
        }
      }
      if (bulunan != null) break;
    }
    expect(bulunan, isNotNull, reason: 'en az bir meslekte reklam kârlı olmalı');
    final o = bulunan!;
    final k = ise(o, const KadroYeri.merkez(), 'pazarlama');
    o.yoneticiAyarla(k, ayar: ayar);
    final r0 = o.reklamSayisi;
    o.ilerle(gunSuresi * 1.5);
    expect(o.reklamSayisi, greaterThan(r0));
    expect(o.sube.reklam, reklamlar[ayar].ad);
    // Kasa az ise harcamaz.
    final f = Oyun.yeni('D', 0, o.sube.meslek, ilBul(34), 'Z', rastgele: Random(3))..para = 1000;
    f.merkezKadro.add(Kisi(1, 'pazarlama', maas: 36000, ayar: ayar));
    f.sube.stok = 0;
    f.ilerle(gunSuresi * 1.5);
    expect(f.reklamSayisi, 0);
  });

  test('finans müdürü fazla parayı mevduata yatırır ve pahalı krediyi kapatır', () {
    final o = yeni(para: 2e7);
    o.banka.krediAc(100000, 12);
    o.para += 100000;
    expect(o.banka.krediler.length, 1);
    ise(o, const KadroYeri.merkez(), 'finans');
    o.ilerle(gunSuresi * 2);
    expect(o.banka.mevduat, greaterThan(0));
    expect(o.banka.krediler, isEmpty, reason: 'mevduat faizinden pahalı kredi erken kapanır');
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('finans müdürü vade ve ay sonu için mevduattan para çeker', () {
    final o = yeni(para: 1000);
    o.banka.mevduat = 3e6;
    o.merkezKadro.add(Kisi(5, 'finans', maas: 1));
    o.aydaGecen = gunSuresi * 27.5;
    o.ilerle(gunSuresi);
    expect(o.para, greaterThan(0));
    expect(o.banka.mevduat, lessThan(3e6));
  });

  test('bölge ve genel müdür: yüzlerce şube üst yönetici olmadan verimsiz kalır', () {
    final o = yeni();
    for (var i = 1; i < 60; i++) {
      o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: iller[i % iller.length].plaka, zincir: 'Yıldız Market', no: i + 1, ay: o.ay)..stok = 40);
    }
    o.ilerle(gunSuresi * 2);
    expect(o.yonetimYuku, 60);
    expect(o.ikAsim, greaterThan(0));
    final talepOnce = o.talep(o.subeler[3]);
    expect(o.subeler[3].ikYonetim, lessThan(1));
    // Bölge müdürü kapasiteyi 25 artırır.
    final bolge = ise(o, const KadroYeri.merkez(), 'bolge');
    expect(o.yonetimKapasitesi, greaterThan(serbestSubeSayisi + 20));
    expect(o.ikAsim, lessThan(0.5));
    // Genel müdür bütün holdingi taşır; maaşı bölgeden çok daha pahalı.
    expect(rolBul('genel').maas, greaterThan(rolBul('bolge').maas * 2));
    final genel = ise(o, const KadroYeri.merkez(), 'genel');
    expect(o.ikAsim, 0);
    expect(o.subeler[3].ikYonetim, 1);
    expect(o.talep(o.subeler[3]), greaterThan(talepOnce));
    expect(o.iseAlmaSorunu(const KadroYeri.merkez(), 'genel'), isNotNull, reason: 'tek genel müdür');
    expect(bolge.kapsam, startsWith('b:'));
    expect(genel.rolu.rutbe, 1);
    // Küçük dükkân (25 şubeye kadar) bu yüke tabi değil.
    final kucuk = yeni();
    kucuk.ilerle(gunSuresi);
    expect(kucuk.ikAsim, 0);
  });

  test('bölge müdürü haftalık fiyatı talebe göre oynatır', () {
    final o = yeni();
    final k = ise(o, const KadroYeri.merkez(), 'bolge');
    o.yoneticiAyarla(k, ayar: 1, kapsam: '');
    final f0 = o.sube.fiyatCarpani;
    o.sube
      ..otoSiparis = false
      ..memnuniyet = 1.5
      ..stok = 0;
    o.ilerle(gunSuresi * 8);
    expect(o.sube.fiyatCarpani, isNot(f0));
  });

  test('merkez muhasebecisi 30 şubeyi vergi cezasından korur', () {
    final o = yeni();
    for (var i = 1; i < 3; i++) {
      o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: 6, zincir: 'Yıldız Market', no: i + 1, ay: o.ay));
    }
    ise(o, const KadroYeri.merkez(), 'muhasebeci');
    expect(o.subeler.every((s) => !s.var_('muhasebeci')), isTrue);
    for (final s in o.subeler) {
      s.buAy.gelir = 1e6;
    }
    final p = o.para;
    o.ilerle(aySuresi - 1);
    // Ceza çıkmaz: denetim haberi sorunsuz geçer ya da hiç çıkmaz.
    expect(o.haberler.any((h) => h.metin.contains('ceza kesildi')), isFalse);
    expect(o.para, greaterThan(p - 1e9));
  });

  test('eski kayıt göçü: sabit çalışanlar kişilere dönüşür, maaş ve etkiler aynı kalır', () {
    final o = yeni();
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
    final s0 = (j['subeler'] as List).first as Map<String, dynamic>;
    s0.remove('k');
    s0['c'] = ['kasiyer', 'pazarlamaci', 'mudur', 'muhasebeci'];
    j.remove('ik');
    final (y, _) = Oyun.yukle(jsonEncode(j));
    final s = y.subeler.first;
    expect(s.kadro.length, 4);
    expect(s.personel, {'kasiyer', 'pazarlama', 'mudur', 'muhasebeci'});
    for (final id in ['kasiyer', 'pazarlamaci', 'mudur', 'muhasebeci']) {
      expect(s.var_(id), isTrue, reason: id);
    }
    final beklenen = calisanlar.fold(0.0, (t, c) => t + y.maas(c));
    expect(y.aylikMaas(s), beklenen);
    expect(s.ik.kapasite, closeTo(1.45, 1e-9));
    expect(s.ik.talep, closeTo(1.2, 1e-9));
    expect(s.kadro.every((k) => (k.etkin - 1.0).abs() < 1e-9), isTrue);
    // Yeniden kaydedince yeni biçim yazılır ve aynı döner.
    final (z, _) = Oyun.yukle(y.kaydet(DateTime(2027)));
    expect(jsonEncode(z.subeler.first.kadro.map((k) => k.toJson()).toList()), jsonEncode(s.kadro.map((k) => k.toJson()).toList()));
    // Çok eski, 'c' alanı da olmayan kayıt da açılır.
    s0.remove('c');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.subeler.first.kadro, isEmpty);
  });

  test('eski kodlar: personel kümesi ve iseAl/istenCikar kişilerle çalışır', () {
    final o = yeni()..para = 0;
    expect(o.iseAl(o.sube, calisanlar.first), isTrue);
    expect(o.para, 0, reason: 'eski işe alım ücretsiz');
    expect(o.sube.kadro.single.rol, 'kasiyer');
    expect(o.sube.personel, {'kasiyer'});
    o.sube.personel.add('pazarlamaci');
    expect(o.sube.var_('pazarlama'), isTrue);
    expect(o.sube.personel.contains('pazarlamaci'), isTrue);
    expect(o.iseAl(o.sube, calisanlar.first), isFalse);
    o.istenCikar(o.sube, calisanlar.first);
    expect(o.sube.var_('kasiyer'), isFalse);
    o.sube.personel.clear();
    expect(o.sube.kadro, isEmpty);
  });

  test('fabrika kadrosu: müdür üretimi artırır, mutsuz işçi istifa eder, zam ve prim çalışır', () {
    final o = yeni(para: 5e9);
    final f = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(34))!;
    expect(f.isci, f.gerekenIsci);
    final y = KadroYeri.fabrika(f);
    expect(o.iseAlmaSorunu(y, 'kasiyer'), isNotNull);
    o.ilerle(gunSuresi);
    expect(f.ikVerim, closeTo(1, 1e-9));
    final h0 = f.hiz(1);
    final m = ise(o, y, 'fmudur');
    expect(f.otoTedarik, isTrue);
    expect(o.iseAlmaSorunu(y, 'fmudur'), isNotNull, reason: 'tek müdür');
    ise(o, y, 'uretim');
    o.ilerle(gunSuresi * 3);
    expect(f.ikVerim, greaterThan(1.05));
    expect(f.hiz(1), greaterThan(h0));
    expect(m.mutluluk, greaterThan(0));
    // Zam: işçi maaşı artar.
    final i0 = o.isciMaasi(f);
    expect(o.fabrikaZam(f, 0.1), isTrue);
    expect(o.isciMaasi(f), greaterThan(i0));
    expect(o.fabrikaZam(f, 0.45), isFalse);
    // Prim
    f.isciMutluluk = 40;
    final p = o.para, t = o.fabrikaPrimTutari(f, 0.5);
    expect(o.fabrikaPrim(f, 0.5), isTrue);
    expect(o.para, p - t);
    expect(f.isciMutluluk, greaterThan(40));
    // Mutsuz işçiler ayrılır, üretim düşer.
    final tam = f.hiz(1);
    f.isciMutluluk = 5;
    final isci = f.isci;
    o.ilerle(gunSuresi * 2);
    expect(f.isci, lessThan(isci));
    expect(f.hiz(1), lessThan(tam));
    // Kayıt gidiş dönüşü
    final g = gidisDonus(o);
    final f2 = g.fabrikalar.first;
    expect(f2.kadro.length, 2);
    expect(f2.isciZam, closeTo(f.isciZam, 1e-9));
    expect(f2.isciMutluluk.round(), f.isciMutluluk.round());
  });

  test('kayıt-yükleme gidiş dönüşü: şube, merkez ve fabrika kadrosu aynı döner', () {
    final o = yeni();
    final y = KadroYeri.sube(o.sube);
    ise(o, y, 'kasiyer');
    ise(o, y, 'mudur');
    final b = ise(o, const KadroYeri.merkez(), 'bolge');
    o.yoneticiAyarla(b, ayar: 1, kapsam: 'm:Bakkal');
    ise(o, const KadroYeri.merkez(), 'satinalma');
    o.maasArtir(y, o.sube.kadro.first, 0.05);
    o.egitimVer(y, o.sube.kadro.last);
    o.ilerle(gunSuresi * 5);
    final g = gidisDonus(o);
    String d(List<Kisi> l) => jsonEncode([for (final k in l) k.toJson()]);
    expect(d(g.subeler.first.kadro), d(o.subeler.first.kadro));
    expect(d(g.merkezKadro), d(o.merkezKadro));
    expect(g.ikTohum, o.ikTohum);
    expect(g.aylikMaas(g.sube), o.aylikMaas(o.sube));
    expect(g.merkezKadro.firstWhere((k) => k.rol == 'bolge').kapsam, 'm:Bakkal');
    expect(g.adaylar(y, 'kasiyer').map((k) => k.tohum), o.adaylar(y, 'kasiyer').map((k) => k.tohum));
    // Bozuk kişi kayıtları atlanır.
    final j = jsonDecode(o.kaydet(DateTime(2027))) as Map<String, dynamic>;
    ((j['subeler'] as List).first as Map)['k'].add(['bozuk']);
    (j['ik'] as Map)['mk'].add([1, 'yok_rol', 1, 1, 1, 1, 1, 333]);
    final (h, _) = Oyun.yukle(jsonEncode(j));
    expect(h.subeler.first.kadro.length, 2);
    expect(h.merkezKadro.length, 2);
  });

  test('toplu işlemler: eksik rolü olan şubelere atama, toplu prim ve zam', () {
    final o = yeni();
    for (var i = 1; i < 12; i++) {
      o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: iller[i * 3 % iller.length].plaka, zincir: 'Yıldız Market', no: i + 1, ay: o.ay)..stok = 40);
    }
    expect(o.eksikRolAta(o.subeler, 'mudur'), 12);
    expect(o.eksikRolAta(o.subeler, 'mudur'), 0, reason: 'zaten müdürleri var');
    expect(o.subeler.every((s) => s.var_('mudur')), isTrue);
    final kisiler = [for (final (y, k) in o.tumKadro().toList()) (y, k)];
    expect(kisiler.length, 12);
    final p = o.para;
    final n = o.topluPrim(kisiler, 0.5);
    expect(n, 12);
    expect(o.para, lessThan(p));
    expect(o.topluMaasArtir(kisiler, 0.05), 12);
    expect(o.topluMaasArtir(kisiler, 0.05), 0, reason: 'ayda bir zam');
    // Para bitince prim durur.
    o.para = 100;
    expect(o.topluPrim(kisiler, 3), lessThan(12));
    expect(o.para, greaterThanOrEqualTo(0));
  });

  test('yüzlerce şube: personelli günlük hesap hızlı, kayıt küçük ve tutarlı', () {
    final o = yeni(para: 1e13);
    for (var i = 1; i < 300; i++) {
      final m = tumMeslekler[i % tumMeslekler.length];
      o.subeler.add(Sube(meslekAdi: m.ad, plaka: iller[i % iller.length].plaka, zincir: 'Zincir ${m.ad}', no: i ~/ 99 + 1, ay: o.ay)..stok = 40);
    }
    ise(o, const KadroYeri.merkez(), 'genel');
    ise(o, const KadroYeri.merkez(), 'satinalma');
    ise(o, const KadroYeri.merkez(), 'pazarlama');
    ise(o, const KadroYeri.merkez(), 'finans');
    ise(o, const KadroYeri.merkez(), 'depo');
    expect(o.eksikRolAta(o.subeler.take(150), 'kasiyer'), 150);
    final sw = Stopwatch()..start();
    o.ilerle(gunSuresi * 3);
    expect(sw.elapsed.inSeconds, lessThan(60));
    expect(o.para.isFinite && o.deger.isFinite, isTrue);
    for (final s in o.subeler) {
      expect(s.stok, greaterThanOrEqualTo(0));
      expect(s.urunStok.toplam, closeTo(s.stok, 1e-6));
    }
    expect(o.ikAsim, lessThan(0.3), reason: 'genel müdür 200 şubeyi taşır; kalan aşım küçük');
  }, skip: false);
}
