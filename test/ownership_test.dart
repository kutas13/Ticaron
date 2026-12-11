// G15: ortaklık, holding, temettü ve halka arz. Sunucu kuralları supabase/ortaklik.sql'de (yerel PostgreSQL 16 ile
// uçtan uca ayrıca denendi; buradaki beklenen değerlerin bir kısmı o çalıştırmanın çıktısıdır). Burada saf formüller,
// cihaz tarafı değer/muhasebe/kayıt ve bellek içi sahte sunucuyla ağ akışı sınanır. Sahte sunucu yalnız ağ cevabını
// taklit eder; sahte OYUNCU ya da AI şirket üretmez.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/ownership.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/trade.dart';

class SahteSunucu implements TicaretArka {
  bool kurulu = true;
  final cagrilar = <String>[];
  final cevaplar = <String, dynamic Function(Map<String, dynamic>)>{};

  @override
  bool get acik => true;

  @override
  Future<dynamic> rpc(String ad, Map<String, dynamic> p) async {
    cagrilar.add(ad);
    if (!kurulu) throw Exception('PostgrestException(message: Could not find the function public.$ad, code: PGRST202)');
    final f = cevaplar[ad];
    if (f == null) throw Exception('PostgrestException(message: ort:yetki_yok)');
    return f(p);
  }
}

Oyun yeni() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
  o
    ..para = 1e8
    ..enYuksekDeger = 1e8;
  return o;
}

Map<String, dynamic> sirket(String id, {int kurucu = ortHisseAdedi, int benim = 0, double deger = 50e6, String? kontrol, double oran = 0.3, double kar = 1e6}) => {
      'id': id,
      'ad': 'Şirket $id',
      'il': 35,
      'toplam_adet': ortHisseAdedi,
      'kurucu_adet': kurucu,
      'benim_adet': benim,
      'deger': deger,
      'degerleme': ortDegerleme(deger, kar),
      'adil': ortDegerleme(deger, kar) / ortHisseAdedi,
      'fiyat': ortDegerleme(deger, kar) / ortHisseAdedi,
      'kar': kar,
      'sube': 6,
      'sektor': 1,
      'kontrol': kontrol ?? id,
      'kontrol_ad': 'Şirket ${kontrol ?? id}',
      'holding': null,
      'temettu_orani': oran,
      'uygun': true,
    };

void main() {
  late SahteSunucu sunucu;
  setUp(() {
    Ses.etkin = false;
    sunucu = SahteSunucu();
    TicaretServisi.arka = sunucu;
    OrtaklikServisi.sifirla();
  });

  test('değerleme: net değer + kâr çarpanı (en çok değerin 1,5 katı); zarar değerlemeyi düşürmez', () {
    expect(ortDegerleme(10e6, 500000), 22e6);
    expect(ortDegerleme(10e6, 10e6), 25e6, reason: 'kâr katkısı değer x 1,5 ile sınırlı');
    expect(ortDegerleme(10e6, -3e6), 10e6);
    expect(ortDegerleme(-5, 100), 0);
  });

  test('doğrulanmış değer: hesap yaşı ve zaman tavanı, düşüş hemen (sunucu çıktısıyla aynı)', () {
    expect(ortDogrula(1e12, null, 0, 10), closeTo(100793683.99, 0.02));
    expect(ortDogrula(1e12, 1e8, 24, 90), 125e6);
    expect(ortDogrula(5e7, 1e8, 1, 30), 5e7);
    expect(ortDogrula(2e7, null, 0, 0), 1e7, reason: 'yeni hesap en çok 10 Mn');
    expect(ortDogrula(-1, 5e6, 1, 10), 0);
  });

  test('hisse fiyatı: alış yükseltir, satış düşürür, etki %15 ile sınırlı; performansa kısmen tepki; sınırlar', () {
    expect(ortIslemFiyati(100, 10000, 1e6, alis: true), 108);
    expect(ortIslemFiyati(100, 10000, 1e6, alis: false), 92);
    expect(ortIslemFiyati(212.7537, 20000, 1e6, alis: true), 244.6668, reason: 'sunucu: c_borsa_al fiyatı');
    final f = ortPerformans(100, 100, 150);
    expect(f, greaterThan(100));
    expect(f, lessThan(150));
    expect(ortPerformans(100, 100, 50), lessThan(100));
    expect(ortPerformans(0, 0, 80), 80);
    expect(ortFiyatSinirla(1000, 100), 400);
    expect(ortFiyatSinirla(1, 100), 25);
    final (alt, ust) = ortFiyatBandi(74);
    expect((alt, ust), (37.0, 222.0));
    expect(ortaklikTuru(0.55), 'Bağlı ortaklık');
    expect(ortaklikTuru(0.2), 'İştirak');
    expect(ortaklikTuru(0.05), 'Finansal yatırım');
  });

  test('temettü dağılımı: pay oranıyla, kurucuya gitmez, bakiye eksiye düşmez, eksik borç olur', () {
    final adet = {'B': 450000, 'A': 540000, 'C': 10000};
    final (p, borc) = ortTemettuDagilimi(500000, adet, ortHisseAdedi, 'B', 1e9, 0);
    expect(p.containsKey('B'), isFalse);
    expect(p['A'], 270000);
    expect(p['C'], 5000);
    expect(borc, 0);
    // Bakiye yetmezse orantılı ödenir; toplam bakiyeyi geçmez, kalan borç.
    final (q, b2) = ortTemettuDagilimi(500000, adet, ortHisseAdedi, 'B', 100000.07, 0);
    final odenen = q.values.fold(0.0, (t, x) => t + x);
    expect(odenen, lessThanOrEqualTo(100000.07));
    expect(q['A']! / q['C']!, closeTo(54, 0.01));
    expect(odenen + b2, closeTo(275000, 0.01), reason: 'para korunur: ödenen + borç = gereken');
    // Eski borç bir sonraki dağıtıma eklenir; dış ortak yoksa hiçbir şey ödenmez.
    final (r, b3) = ortTemettuDagilimi(0, adet, ortHisseAdedi, 'B', 1e9, b2);
    expect(r.values.fold(0.0, (t, x) => t + x), closeTo(b2, 0.02));
    expect(b3, closeTo(0, 0.02));
    expect(ortTemettuDagilimi(1e6, {'B': ortHisseAdedi}, ortHisseAdedi, 'B', 1e9, 0).$1, isEmpty);
  });

  test('birleşme oranı: değerleme oranı x prim x kurucu payı', () {
    final n = ortBirlesmeAdedi(1000000, 46.48e6, 10.4e6, 0.1, 1);
    expect(n, closeTo(246127, 20), reason: 'sunucu: 246120 (adil fiyat 4 hane yuvarlı)');
    expect(ortBirlesmeAdedi(1000000, 46.48e6, 10.4e6, 0.3, 1), greaterThan(n));
    expect(ortBirlesmeAdedi(1000000, 46.48e6, 10.4e6, 0.9, 1), ortBirlesmeAdedi(1000000, 46.48e6, 10.4e6, 0.3, 1), reason: 'prim en çok %30');
  });

  test('pay satışında toplam servet korunur (çifte sayım yok); bilanço dengede', () {
    final a = yeni(), b = yeni();
    const v = 50e6;
    a.ortaklikDurumIsle(OrtaklikDurumu.fromJson({'bakiye': 60e6, 'sirketim': sirket('A', deger: 90e6)}));
    b.ortaklikDurumIsle(OrtaklikDurumu.fromJson({'bakiye': 0, 'sirketim': sirket('B', deger: v)}));
    final once = a.deger + b.deger;
    // A, B'nin %40'ını değerin %20 üstüne alır.
    const p = 0.4 * v * 1.2;
    a.ortaklikDurumIsle(OrtaklikDurumu.fromJson({
      'bakiye': 60e6 - p,
      'sirketim': sirket('A', deger: 90e6),
      'paylarim': [sirket('B', kurucu: 600000, benim: 400000, deger: v)],
    }));
    b.ortaklikDurumIsle(OrtaklikDurumu.fromJson({'bakiye': p, 'sirketim': sirket('B', kurucu: 600000, deger: v)}));
    expect(a.ortaklikVarligi, closeTo(0.4 * v, 1e-6));
    expect(b.disOrtakPayi, closeTo(0.4 * v, 1e-6));
    expect(a.deger + b.deger, closeTo(once, 1e-3), reason: 'alıcının payı = satıcının dış ortak borcu');
    expect(b.ortaklikYerel.kendiPay, 0.6);
    expect(a.ortaklikYerel.paylar['B']!.pay, 0.4);
    // Sunucuya giden işletme değeri payları ve dış ortak payını içermez.
    expect(b.ortaklikBildirimi.$1, closeTo(b.deger + b.disOrtakPayi, 1));
    expect(a.ortaklikBildirimi.$1, closeTo(a.deger - a.ortaklikVarligi, 1));
    for (final o in [a, b]) {
      final bl = o.bilanco;
      expect(bl.toplamVarlik - bl.toplamBorc, closeTo(o.deger, max(1.0, o.deger.abs() * 1e-9)));
    }
    expect(a.bilanco.varliklar.map((k) => k.ad), contains('İştirak ve bağlı ortaklık payları'));
    expect(b.bilanco.borclar.map((k) => k.ad), contains('Dış ortak payları'));
  });

  test('temettü geliri muhasebeye tek yerden ve bir kez akar (finans kalemi); dağıtılan gider değildir', () {
    final o = yeni();
    final finans = o.merkez.last.finans;
    final gelir = o.merkez.last.gelir;
    final d = OrtaklikDurumu.fromJson({
      'bakiye': 270000,
      'sirketim': sirket('A'),
      'paylarim': [sirket('B', kurucu: 460000, benim: 540000, kontrol: 'A')],
      'hareketler': [
        {'id': 11, 'tur': 'temettu', 'sirket': 'B', 'sirket_ad': 'Ege', 'karsi_ad': 'Ege', 'tutar': 270000, 'gelen': true},
        {'id': 12, 'tur': 'temettu', 'sirket': 'A', 'sirket_ad': 'A', 'karsi_ad': 'C', 'tutar': 5000, 'gelen': false},
        {'id': 13, 'tur': 'teklif', 'sirket': 'A', 'sirket_ad': 'A', 'karsi_ad': 'C', 'adet': 10000, 'tutar': 900000, 'gelen': true},
      ],
    });
    o.ortaklikDurumIsle(d);
    o.ortaklikDurumIsle(d);
    expect(o.merkez.last.finans - finans, 270000, reason: 'aynı olay ikinci kez işlenmez');
    expect(o.merkez.last.gelir, gelir, reason: 'temettü satış geliri değildir');
    expect(o.ortaklikYerel.temettuGeliri, 270000);
    expect(o.ortaklikYerel.dagitilan, 5000);
    expect(o.ortaklikYerel.sonHareket, 13);
    expect(o.ticaretYerel.bakiye, 270000);
    expect(o.ortaklikYerel.paylar['B']!.kontrol, isTrue);
    expect(o.ortAyNeti(o.ay), isNot(closeTo(o.merkez.last.net + o.subeler.fold(0.0, (t, s) => t + s.buAy.net), 1)),
        reason: 'temettü (finans) şirketin kendi kârına sayılmaz');
  });

  test('kademeli açılış: yeni oyuncuya görünmez; büyük şirkette ya da ilişki olunca açılır', () {
    final o = Oyun.yeni('Yeni', 0, meslekBul('Bakkal'), ilBul(34), 'Yeni', rastgele: Random(3));
    expect(o.ortaklikAcik, isFalse);
    expect(o.ortaklikEsitlensin, isFalse);
    o.enYuksekDeger = 30e6;
    expect(o.ortaklikAcik, isFalse, reason: 'tek şube');
    expect(o.ortaklikEsitlensin, isTrue, reason: '5 Mn üstü teklif alabilsin');
    o.para = 1e8;
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(6)), isTrue);
    expect(o.subeAc(meslekBul('Bakkal'), ilBul(35)), isTrue);
    expect(o.ortaklikAcik, isTrue);
    final k = Oyun.yeni('Kucuk', 0, meslekBul('Bakkal'), ilBul(34), 'Kucuk', rastgele: Random(4));
    k.ortaklikDurumIsle(OrtaklikDurumu.fromJson({'bakiye': 0, 'sirketim': sirket('K', kurucu: 900000, deger: 6e6)}));
    expect(k.ortaklikAcik, isTrue, reason: 'dış ortağı olan küçük şirket ekranı görür');
  });

  test('ay sonu temettü kuyruğu; kayıt gidiş dönüşü; eski kayıt açılır; boyut sınırlı', () {
    final o = yeni();
    o.ortaklikDurumIsle(OrtaklikDurumu.fromJson({
      'bakiye': 1e6,
      'sirketim': sirket('B', kurucu: 600000, deger: 50e6, kontrol: 'A', oran: 0.5),
      'paylarim': [sirket('C', kurucu: 900000, benim: 100000, deger: 30e6)],
      'hareketler': [
        {'id': 4, 'tur': 'kontrol', 'sirket': 'B', 'karsi_ad': 'A', 'gelen': true},
      ],
    }));
    expect(o.ortaklikYerel.kontrolAd, 'Şirket A');
    final ay = o.ay;
    o.ilerle(aySuresi);
    expect(o.ay, ay + 1);
    final b = o.ortaklikYerel.bekleyen.single;
    expect(b.ay, ay);
    expect(b.net, closeTo(o.ortAyNeti(ay), 1));
    final veri = o.kaydet(DateTime(2026));
    final (y, _) = Oyun.yukle(veri);
    expect(y.ortaklikYerel.kendiPay, 0.6);
    expect(y.ortaklikYerel.temettuOrani, 0.5);
    expect(y.ortaklikYerel.paylar['C']!.adet, 100000);
    expect(y.ortaklikYerel.bekleyen.single.anahtar, b.anahtar);
    expect(y.ortaklikYerel.sonHareket, 4);
    expect(y.disOrtakPayi, o.disOrtakPayi);
    expect(y.ortaklikVarligi, o.ortaklikVarligi);
    // Eski kayıt: 'ok' yok → ilişki yok, değer değişmez.
    final j = jsonDecode(veri) as Map<String, dynamic>..remove('ok');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.ortaklikYerel.bos, isTrue);
    expect(e.ortaklikVarligi + e.disOrtakPayi, 0);
    expect((jsonDecode(yeni().kaydet(DateTime(2026))) as Map).containsKey('ok'), isFalse, reason: 'ortaklığı olmayan kayıtta anahtar yok');
    // Bozuk girdiler ayıklanır; 40'tan fazla pay tutulmaz; kayıt küçük kalır.
    final buyuk = OrtaklikYerel()
      ..yukle({
        'p': [
          for (var i = 0; i < 80; i++) ['s$i', 'Şirket adı uzunca $i', 10000 + i, ortHisseAdedi, 5, 2, 34, 50000000, 1000000, 20000, 0],
          ['bozuk', 'x', 0, 10, 0, 0, 0, 0, 0, 0, 0],
          'çöp',
        ],
        'k': [600000, 5e7, 1000000, 300, 0, 0],
      });
    expect(buyuk.paylar.length, OrtaklikYerel.enFazlaPay);
    expect(jsonEncode(buyuk.toJson()).length, lessThan(4000));
  });

  test('servis: değerleme bildirimi, ay sonu temettüsü, durum; kurulum yoksa "sunucu kurulumu gerekli"', () async {
    final o = yeni();
    Map<String, dynamic>? bildirim;
    sunucu.cevaplar['ortaklik_bildir'] = (p) {
      bildirim = p;
      return {'durum': 'tamam', 'deger': p['p_deger']};
    };
    sunucu.cevaplar['temettu_dagit'] = (p) => {'durum': 'tamam', 'odenen': 1000, 'borc': 0, 'bakiye': 5e8};
    sunucu.cevaplar['ortaklik_durum'] = (p) => {
          'bakiye': 5e8,
          'sirketim': sirket('B', kurucu: 600000, deger: 50e6),
          'paylarim': [],
          'teklifler': [
            {'id': 1, 'tur': 'pay', 'sirket': 'B', 'alici': 'A', 'satici': 'B', 'adet': 10000, 'fiyat': 80, 'durum': 'bekliyor', 'gelen': true, 'toplam_adet': 1000000},
          ],
        };
    o.ortaklikDurumIsle(OrtaklikDurumu.fromJson({'bakiye': 5e8, 'sirketim': sirket('B', kurucu: 600000, deger: 50e6)}));
    o.ortaklikYerel.bildirimEkle(const OrtTemettuBildirimi('odeneme-anahtar-1', 3, 2e6));
    await OrtaklikServisi.calis(o, zorla: true);
    expect(sunucu.cagrilar, ['ortaklik_bildir', 'temettu_dagit', 'ortaklik_durum']);
    expect(bildirim!['p_deger'], closeTo(o.deger + o.disOrtakPayi - o.ortaklikVarligi, 1));
    expect(o.ortaklikYerel.bekleyen, isEmpty);
    expect(o.ortaklikYerel.bekleyenTeklif, 1);
    expect(OrtaklikServisi.baglanti.value, OrtBaglanti.hazir);
    // Kesin ret (ör. yetki) gelen temettü kuyruktan düşer; 'erken' bekler.
    sunucu.cevaplar['temettu_dagit'] = (p) => throw Exception('PostgrestException(message: ort:erken)');
    o.ortaklikYerel.bildirimEkle(const OrtTemettuBildirimi('odeneme-anahtar-2', 4, 1e6));
    await OrtaklikServisi.temettuleriGonder(o);
    expect(o.ortaklikYerel.bekleyen, hasLength(1));
    OrtaklikServisi.sifirla();
    sunucu.kurulu = false;
    await OrtaklikServisi.calis(o, zorla: true);
    expect(OrtaklikServisi.baglanti.value, OrtBaglanti.kurulumYok);
    final (l, e) = await OrtaklikServisi.sirketler();
    expect(l, isNull);
    expect(e, contains('Sunucu kurulumu gerekli'));
  });
}
