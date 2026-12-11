// G12: franchise. Sunucu kuralları supabase/franchise.sql'de (yerel PostgreSQL 16 ile ayrıca denendi);
// burada saf formüller, cihaz tarafı muhasebe/kayıt ve bellek içi sahte sunucuyla ağ akışı sınanır.
// Sahte sunucu yalnız ağ cevabını taklit eder; sahte OYUNCU ya da AI alıcı üretmez.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/economy.dart';
import 'package:ticaron/franchise.dart';
import 'package:ticaron/game.dart';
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
    if (f == null) throw Exception('PostgrestException(message: fr:sozlesme_yok)');
    return f(p);
  }
}

final baskaMeslek = tumMeslekler.firstWhere((m) => m.ad != 'Bakkal' && m.kademe == 0).ad;

Map<String, dynamic> sozlesme({int id = 7, String durum = 'aktif', double teminat = 40000, int ihlal = 0}) => {
      'id': id,
      'marka_id': 1,
      'marka': 'Lezzet Durağı',
      'meslek': baskaMeslek,
      'il': 35,
      'durum': durum,
      'karsi_ad': 'Yıldız Holding',
      'giris_ucreti': 500000,
      'aylik_ucret': 20000,
      'royalty': 0.05,
      'min_seviye': 1,
      'kalite_std': 3.0,
      'sure_ay': 12,
      'teminat': teminat,
      'borc': 0,
      'ihlal': ihlal,
      'son_donem': 0,
      'bilinirlik': 40,
      'itibar': 70,
    };

Oyun yeni() {
  final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
  o
    ..para = 1e8
    ..enYuksekDeger = 1e8;
  return o;
}

void main() {
  late SahteSunucu sunucu;
  setUp(() {
    Ses.etkin = false;
    sunucu = SahteSunucu();
    TicaretServisi.arka = sunucu;
    FranchiseServisi.sifirla();
  });

  test('ücret ve tahsil: aylık + ciro komisyonu + borç; bakiye eksiye düşmez', () {
    expect(franchiseUcreti(ciro: 1000000, aylik: 50000, royalty: 0.05), 100000);
    expect(franchiseUcreti(ciro: 1000000, aylik: 50000, royalty: 0.05, borc: 25000), 125000);
    expect(franchiseUcreti(ciro: -5, aylik: 10, royalty: 0.9), 10, reason: 'eksi ciro 0, oran en çok %15');
    expect(franchiseUcreti(ciro: 100, aylik: 0, royalty: 0.9), 15);
    expect(franchiseTahsil(30000, 100000), (30000.0, 70000.0));
    expect(franchiseTahsil(500000, 100000), (100000.0, 0.0));
    expect(franchiseTahsil(-10, 100), (0.0, 100.0));
    expect(franchiseTeminati(20000), 40000);
    expect(franchiseCiroTavani(1e6), 5e6);
    expect(franchiseCiroTavani(1e8), 5e7);
  });

  test('marka bonusu: bilinirlik ve itibarla artar, sınırlı', () {
    expect(franchiseMarkaBonusu(0, 50), 1);
    expect(franchiseMarkaBonusu(50, 70), greaterThan(1.05));
    expect(franchiseMarkaBonusu(100, 100), lessThanOrEqualTo(1.25));
    expect(franchiseMarkaBonusu(0, 0), greaterThanOrEqualTo(0.9));
  });

  test('koşul sınırları sunucuyla aynı', () {
    expect(FranchiseKosullari(giris: 1, aylik: 1).hata, isNull);
    expect((FranchiseKosullari(giris: 1, aylik: 1)..royalty = 0.2).hata, isNotNull);
    expect((FranchiseKosullari(giris: 1, aylik: 1)..sureAy = 3).hata, isNotNull);
    expect((FranchiseKosullari(giris: 1, aylik: 1)..kaliteStd = 5).hata, isNotNull);
    expect((FranchiseKosullari(giris: -1, aylik: 1)).hata, isNotNull);
  });

  test('kademeli açılış ve marka verme şartları', () {
    final k = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Deneme', rastgele: Random(7));
    expect(k.franchiseAcik, isFalse);
    final o = yeni();
    expect(o.franchiseAcik, isFalse, reason: '3 şube yok');
    for (var i = 0; i < 3; i++) {
      o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: 34, zincir: 'Deneme', no: i + 2, ay: o.ay));
    }
    expect(o.franchiseAcik, isTrue);
    final z = o.zincirler.single;
    expect(o.franchiseVermeEngeli(z), contains('5 kendi'));
    o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: 6, zincir: 'Deneme', no: 5, ay: o.ay));
    expect(o.franchiseVermeEngeli(o.zincirler.single), contains('itibar'));
    o.pazarlama.itibar = 70;
    expect(o.franchiseVermeEngeli(o.zincirler.single), contains('bilinirlik'));
    o.pazarlama.ulusal = 30;
    expect(o.franchiseVermeEngeli(o.zincirler.single), isNull);
    final ist = o.franchiseMarkaIstatistigi('Bakkal')!;
    expect(ist.$3, 5);
    expect(ist.$1, closeTo(30, 0.1));
    final oneri = o.franchiseOnerisi(o.zincirler.single);
    expect(oneri.hata, isNull);
    expect(oneri.giris, greaterThan(0));
  });

  test('sunucu durumu: şube kurulur, marka talebi artırır, ödemeler bir kez işlenir, bitince bağımsız', () {
    final o = yeni();
    final merkez0 = o.merkez.last.fatura;
    final d = FranchiseDurumu.fromJson({
      'bakiye': 123456,
      'alinanlar': [sozlesme()],
      'odemeler': [
        {'id': 3, 'sozlesme': 7, 'tur': 'giris', 'tutar': 500000, 'gelen': false},
        {'id': 4, 'sozlesme': 7, 'tur': 'teminat', 'tutar': 40000, 'gelen': false},
      ],
    });
    o.franchiseDurumIsle(d);
    o.franchiseDurumIsle(d);
    expect(o.ticaretYerel.bakiye, 123456);
    expect(o.franchiseYerel.sonOdeme, 4);
    expect(o.franchiseYerel.gider, 500000, reason: 'giriş bir kez, teminat gider değil');
    expect(o.merkez.last.fatura - merkez0, 500000);
    expect(o.franchiseDegeri, 40000);
    expect(o.kurulmamisFranchiselar.single.id, 7);
    final p0 = o.para, d0 = o.deger;
    expect(o.franchiseSubesiKur(o.kurulmamisFranchiselar.single), isNull);
    expect(o.franchiseSubesiKur(o.franchiseYerel.baglar[7]!), isNull, reason: 'ikinci kez şube açılmaz');
    expect(o.subeler.where((s) => s.frz == 7).length, 1);
    final s = o.subeler.firstWhere((s) => s.frz == 7);
    expect(s.zincir, 'Lezzet Durağı');
    expect(s.plaka, 35);
    expect(o.para, lessThan(p0));
    expect(o.deger, closeTo(d0, d0 * 0.05), reason: 'kurulum bedeli yatırıma döner');
    expect(s.kmpTalep, closeTo(franchiseMarkaBonusu(40, 70), 1e-9));
    expect(o.franchiseMeslegi(s.meslek), isTrue);
    expect(o.subeAc(s.meslek, ilBul(6)), isFalse, reason: 'markanın mesleğinde kendi şube açılmaz');
    // Marka sahibinden gelen ödeme (bu oyuncu başka bir markanın sahibi de olabilir) merkez gelirine.
    final g0 = o.merkez.last.gelir;
    o.franchiseDurumIsle(FranchiseDurumu.fromJson({
      'bakiye': 1000,
      'alinanlar': [sozlesme()],
      'odemeler': [
        {'id': 4, 'sozlesme': 7, 'tur': 'teminat', 'tutar': 40000, 'gelen': false},
        {'id': 9, 'sozlesme': 7, 'tur': 'aylik', 'tutar': 30000, 'gelen': false},
        {'id': 10, 'sozlesme': 99, 'tur': 'aylik', 'tutar': 25000, 'gelen': true},
      ],
    }));
    expect(s.buAy.fatura, 30000, reason: 'franchise ücreti şubenin gider tablosuna');
    expect(o.merkez.last.gelir - g0, 25000);
    expect(o.franchiseYerel.gelir, 25000);
    // Sözleşme biter: şube bağımsız, bonus yok.
    o.franchiseDurumIsle(FranchiseDurumu.fromJson({
      'bakiye': 41000,
      'alinanlar': [sozlesme(durum: 'bitti', teminat: 0)],
    }));
    expect(s.frz, isNull);
    expect(s.zincir, isNot('Lezzet Durağı'));
    expect(o.franchiseYerel.baglar, isEmpty);
    expect(s.kmpTalep, 1);
    expect(o.franchiseDegeri, 0);
  });

  test('ay sonu bildirimi kuyruğa girer; kayıt gidiş dönüşü; eski kayıt açılır', () {
    final o = yeni();
    o.franchiseDurumIsle(FranchiseDurumu.fromJson({'bakiye': 0, 'alinanlar': [sozlesme()]}));
    expect(o.franchiseSubesiKur(o.franchiseYerel.baglar[7]!), isNull);
    final ay = o.ay;
    o.ilerle(aySuresi);
    expect(o.ay, ay + 1);
    final b = o.franchiseYerel.bekleyen.single;
    expect(b.sozlesme, 7);
    expect(b.ay, ay);
    expect(b.ciro, greaterThanOrEqualTo(0));
    final veri = o.kaydet(DateTime(2026));
    final (y, _) = Oyun.yukle(veri);
    expect(y.subeler.where((s) => s.frz == 7).length, 1);
    expect(y.franchiseYerel.baglar[7]!.bilinirlik, 40);
    expect(y.franchiseYerel.bekleyen.single.anahtar, b.anahtar);
    expect(y.franchiseDegeri, o.franchiseDegeri);
    expect(y.subeler.firstWhere((s) => s.frz == 7).kmpTalep, closeTo(franchiseMarkaBonusu(40, 70), 1e-9));
    expect(jsonEncode((jsonDecode(veri) as Map)['fr']).length, lessThan(1500));
    // Eski kayıt: 'fr' yok → bağ yok, şube bağımsız sayılır.
    final j = jsonDecode(veri) as Map<String, dynamic>..remove('fr');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.franchiseYerel.bos, isTrue);
    expect(e.subeler.every((s) => s.frz == null), isTrue);
    // Hiç franchise'ı olmayan eski kayıtta anahtar yazılmaz.
    expect((jsonDecode(yeni().kaydet(DateTime(2026))) as Map).containsKey('fr'), isFalse);
  });

  test('servis: bildirim gönderilir, erken gelirse bekler, kurulum yoksa zarifçe söyler', () async {
    final o = yeni();
    o.franchiseDurumIsle(FranchiseDurumu.fromJson({'bakiye': 0, 'alinanlar': [sozlesme()]}));
    o.franchiseYerel.bildirimEkle(const FranchiseBildirimi('fdeneme-anahtar-1', 7, 1, 800000, 4, 1));
    var durum = 0;
    sunucu.cevaplar['franchise_durum'] = (_) {
      durum++;
      return {'bakiye': 77000, 'alinanlar': [sozlesme()], 'odemeler': []};
    };
    sunucu.cevaplar['franchise_bildir'] = (_) => throw Exception('PostgrestException(message: fr:erken)');
    await FranchiseServisi.calis(o, zorla: true);
    expect(o.franchiseYerel.bekleyen.length, 1, reason: 'erken: bekler');
    expect(FranchiseServisi.baglanti.value, FranchiseBaglanti.hazir);
    expect(o.ticaretYerel.bakiye, 77000);
    sunucu.cevaplar['franchise_bildir'] = (p) => {'durum': 'tamam', 'bakiye': 12000, 'odenen': 60000};
    await FranchiseServisi.calis(o, zorla: true);
    expect(o.franchiseYerel.bekleyen, isEmpty);
    expect(durum, 2);
    // Kesin ret (sözleşme kapalı) kuyruktan atılır.
    o.franchiseYerel.bildirimEkle(const FranchiseBildirimi('fdeneme-anahtar-2', 7, 2, 1, 4, 1));
    sunucu.cevaplar['franchise_bildir'] = (_) => throw Exception('PostgrestException(message: fr:sozlesme_kapali)');
    await FranchiseServisi.calis(o, zorla: true);
    expect(o.franchiseYerel.bekleyen, isEmpty);
    // Kuyruk sınırı.
    for (var i = 0; i < 20; i++) {
      o.franchiseYerel.bildirimEkle(FranchiseBildirimi('fdeneme-anahtar-x$i', 7, i, 1, 4, 1));
    }
    expect(o.franchiseYerel.bekleyen.length, FranchiseYerel.enFazlaBekleyen);
    // Sunucu kurulu değil.
    FranchiseServisi.sifirla();
    sunucu.kurulu = false;
    await FranchiseServisi.calis(o, zorla: true);
    expect(FranchiseServisi.baglanti.value, FranchiseBaglanti.kurulumYok);
    final (l, hata) = await FranchiseServisi.pazar();
    expect(l, isNull);
    expect(hata, contains('Sunucu kurulumu gerekli'));
    expect(o.franchiseYerel.bekleyen.length, FranchiseYerel.enFazlaBekleyen, reason: 'bildirimler kaybolmaz');
  });

  test('franchise alma: engeller cihazda da denetlenir', () {
    final o = yeni();
    final m = FranchiseMarka.fromJson({
      'id': 1,
      'marka': 'Lezzet Durağı',
      'meslek': baskaMeslek,
      'sahip_ad': 'Yıldız Holding',
      'giris_ucreti': 500000,
      'aylik_ucret': 20000,
      'royalty': 0.05,
      'sure_ay': 12,
      'il_hakki': 1,
      'bolgeler': [35, 34],
      'dolu_iller': [34],
    });
    for (var i = 0; i < 2; i++) {
      o.subeler.add(Sube(meslekAdi: 'Bakkal', plaka: 34, zincir: 'Deneme', no: i + 2, ay: o.ay));
    }
    expect(o.franchiseAlmaEngeli(m, 35), isNull);
    expect(o.franchiseAlmaEngeli(m, 34), isNotNull, reason: 'il dolu');
    expect(o.franchiseAlmaEngeli(m, 6), isNotNull, reason: 'bölge dışı');
    o.para = 1000;
    expect(o.franchiseAlmaEngeli(m, 35), contains('kasada'));
    final b = FranchiseMarka.fromJson({'id': 2, 'marka': 'X', 'meslek': 'Bakkal', 'durum': 'acik'});
    o.para = 1e8;
    expect(o.franchiseAlmaEngeli(b, 35), contains('kendi zincirin'));
  });
}
