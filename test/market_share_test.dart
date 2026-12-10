import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/home.dart';
import 'package:ticaron/market_sync.dart';
import 'package:ticaron/rivals_ui.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';

Oyun oyun({int il = 34}) => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(il), 'Deneme Market', rastgele: Random(7))..para = 2e8;

int get perakende => sektorNo(meslekBul('Bakkal').sektor);

/// Sunucu cevabı biçiminde pazar haritası (testte ağ yok; değerler sunucu çıktısını taklit eder).
Map<String, dynamic> haritaJson(List<List<Object?>> hucreler, [List<List<Object?>> turkiye = const []]) =>
    {'hucreler': hucreler, 'turkiye': turkiye};

/// [il, sk, oyuncu, sube, rakip_oyuncu, rakip_sube, rakip_fiyat, rakip_marka, ort_fiyat, benim_pay, lider, ben_lider]
List<Object?> hucre(int il, int sk, {int rakipSube = 0, double rakipFiyat = 1, double rakipMarka = 40, double pay = 100, bool lider = false}) =>
    [il, sk, rakipSube > 0 ? 2 : 1, rakipSube + 1, rakipSube > 0 ? 1 : 0, rakipSube, rakipFiyat, rakipMarka, 1.0, pay, lider ? 'Deneme' : 'Öteki AŞ', lider];

class SahteArka implements PazarArka {
  bool acikMi = true;
  Object? hata;
  Map<String, dynamic> cevap = haritaJson([]);
  int gonderim = 0, okuma = 0;
  List<PazarSatiri>? son;

  @override
  bool get acik => acikMi;
  @override
  Future<String> gonder(List<PazarSatiri> satirlar, String anahtar) async {
    if (hata != null) throw hata!;
    gonderim++;
    son = satirlar;
    return 'tamam';
  }

  @override
  Future<Map<String, dynamic>> harita() async {
    if (hata != null) throw hata!;
    okuma++;
    return cevap;
  }

  @override
  Future<Map<String, dynamic>> detay(int? il, int sk) async {
    if (hata != null) throw hata!;
    return {
      'oyuncu': 2,
      'sube': 6,
      'ort_fiyat': 1.05,
      'liste': [
        {'id': 'u1', 'ad': 'Öteki AŞ', 'logo': 3, 'sube': 5, 'sira': 1, 'pay': 70.0, 'ben': false},
        {'id': 'u2', 'ad': 'Deneme', 'logo': 0, 'sube': 1, 'sira': 2, 'pay': 30.0, 'ben': true},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>?> profil(String id) async {
    if (hata != null) throw hata!;
    return {
      'id': id,
      'ad': 'Öteki AŞ',
      'logo': 3,
      'merkez': 6,
      'sira': 4,
      'sube': 5,
      'il': 1,
      'il_lider': 1,
      'sektorler': [
        {'sk': 0, 'sube': 5, 'sira': 1, 'pay': 70.0},
      ],
    };
  }
}

void main() {
  setUp(() {
    Ses.etkin = false;
    PazarEsitleme.sifirla();
    PazarEsitleme.arka = const SupabasePazarArka();
  });

  group('özet üretimi', () {
    test('il x sektör bazında doğru gruplanır ve sınırlar içindedir', () {
      final o = oyun();
      expect(o.subeAc(meslekBul('Bakkal'), ilBul(34)), isTrue);
      expect(o.subeAc(meslekBul('Manav'), ilBul(6), yeniZincir: 'Taze Bahçe'), isTrue);
      o.ilerle(aySuresi * 1.2);
      final l = o.pazarOzeti();
      expect(l, hasLength(2));
      final ist = l.firstWhere((r) => r.il == 34);
      expect(ist.sk, perakende);
      expect(ist.sube, 2);
      final ank = l.firstWhere((r) => r.il == 6);
      expect(ank.sube, 1);
      for (final r in l) {
        expect(r.satis, greaterThanOrEqualTo(0));
        expect(r.fiyat, inInclusiveRange(0.3, 3.0));
        expect(r.marka, inInclusiveRange(0, 100));
        final j = r.toJson();
        expect(j.keys, unorderedEquals(['il', 'sk', 'sube', 'satis', 'fiyat', 'marka']));
      }
      // Satış hacmi şubelerin geçen ayki net satışından gelir.
      final beklenen = o.subeler.where((s) => s.plaka == 34).fold(0.0, (t, s) => t + o.subeAylikSatis(s));
      expect(ist.satis, closeTo(beklenen, 1));
      expect(ist.satis, greaterThan(0));
    });

    test('özet satırı negatif ve aşırı değerleri sınırlar', () {
      final r = PazarSatiri(0, 99, 0, -500, double.nan, 400);
      expect(r.il, 1);
      expect(r.sk, pazarSektorSayisi - 1);
      expect(r.sube, 1);
      expect(r.satis, 0);
      expect(r.fiyat, 1);
      expect(r.marka, 100);
      final b = PazarSatiri(82, -1, 9999, double.infinity, 99, -3);
      expect(b.il, 81);
      expect(b.sk, 0);
      expect(b.sube, pazarSubeSiniri);
      expect(b.satis, 0);
      expect(b.fiyat, 3);
      expect(b.marka, 0);
    });

    test('marka puanı 0-100 arasında ve memnuniyetle artar', () {
      final dusuk = markaPuani(memnuniyet: 1, reklamOrani: 0, zincirSube: 1);
      final yuksek = markaPuani(memnuniyet: 5, reklamOrani: 1, zincirSube: 1000, ilLideri: true, turkiyeLideri: true);
      expect(dusuk, inInclusiveRange(0, 100));
      expect(yuksek, inInclusiveRange(0, 100));
      expect(yuksek, greaterThan(dusuk));
    });
  });

  group('pazar payı', () {
    test('pay yüzdeleri toplamı %100', () {
      final r = Random(3);
      for (var n = 1; n < 30; n++) {
        final satis = [for (var i = 0; i < n; i++) r.nextDouble() * 1e7];
        final sube = [for (var i = 0; i < n; i++) 1 + r.nextInt(20)];
        expect(payYuzdeleri(satis, sube).fold(0.0, (a, b) => a + b), closeTo(100, 1e-6));
        // Satış yoksa şube sayısına göre.
        final s0 = payYuzdeleri(List.filled(n, 0), sube);
        expect(s0.fold(0.0, (a, b) => a + b), closeTo(100, 1e-6));
      }
    });

    test('grafik dilimleri her zaman ~%100 (yuvarlama ve kesilmiş liste)', () {
      final eksik = grafikDilimleri([('A', 40.0), ('B', 20.0), ('C', 10.0)]);
      expect(eksik.fold(0.0, (a, b) => a + b.$2), closeTo(100, 0.01));
      expect(eksik.last.$1, 'Diğer');
      final tasan = grafikDilimleri([('A', 60.1), ('B', 40.1), ('C', 0.1)]);
      expect(tasan.fold(0.0, (a, b) => a + b.$2), closeTo(100, 0.01));
      final cok = grafikDilimleri([for (var i = 0; i < 12; i++) ('O$i', 100 / 12)], enCok: 5);
      expect(cok, hasLength(6));
      expect(cok.fold(0.0, (a, b) => a + b.$2), closeTo(100, 0.01));
    });
  });

  group('rakip etkisi', () {
    test('veri yoksa ya da rakip yoksa tam 1,0', () {
      expect(rakipEtkisi(null, benimSube: 3, benimFiyat: 1, benimMarka: 50), 1.0);
      final yalniz = PazarHucresi.listeden(hucre(34, 0))!;
      expect(rakipEtkisi(yalniz, benimSube: 3, benimFiyat: 0.5, benimMarka: 100), 1.0);
    });

    test('rakip çoksa pay düşer, ucuz ve markalıysan artar; hep ±%25 içinde', () {
      final kalabalik = PazarHucresi.listeden(hucre(34, 0, rakipSube: 40, rakipFiyat: 1, rakipMarka: 50, pay: 5))!;
      final esit = rakipEtkisi(kalabalik, benimSube: 1, benimFiyat: 1, benimMarka: 50);
      expect(esit, lessThan(1));
      final ucuz = rakipEtkisi(kalabalik, benimSube: 1, benimFiyat: 0.8, benimMarka: 80);
      final pahali = rakipEtkisi(kalabalik, benimSube: 1, benimFiyat: 1.4, benimMarka: 10);
      expect(ucuz, greaterThan(esit));
      expect(pahali, lessThan(esit));
      expect(pahali, greaterThanOrEqualTo(0.75));
      final r = Random(9);
      for (var i = 0; i < 2000; i++) {
        final h = PazarHucresi.listeden(hucre(1 + r.nextInt(81), r.nextInt(14),
            rakipSube: r.nextInt(500), rakipFiyat: 0.3 + r.nextDouble() * 2.7, rakipMarka: r.nextDouble() * 100, lider: r.nextBool()));
        final e = rakipEtkisi(h,
            benimSube: r.nextInt(600) - 50,
            benimFiyat: r.nextDouble() * 5 - 1,
            benimMarka: r.nextDouble() * 300 - 100,
            turkiyeLideri: r.nextBool());
        expect(e, inInclusiveRange(1 - PazarAyari.enCokEtki, 1 + PazarAyari.enCokEtki));
      }
    });

    test('oyunda: veri yokken talep değişmez, gerçek rakip verisi gelince sınırlı etkiler', () {
      final o = oyun();
      final s = o.sube;
      final once = o.talep(s);
      o.rakipEtkileriniGuncelle();
      expect(s.rakipEtki, 1.0);
      expect(o.talep(s), closeTo(once, once * 1e-9));
      final simdi = DateTime.now();
      o.pazarVerisiGeldi(haritaJson([hucre(34, perakende, rakipSube: 30, rakipFiyat: 0.8, rakipMarka: 90, pay: 4)]), simdi);
      expect(s.rakipEtki, lessThan(1));
      expect(s.rakipEtki, greaterThanOrEqualTo(0.75));
      expect(o.talep(s), closeTo(once * s.rakipEtki, once * 1e-6));
      // Veri eskiyince etki kalkar.
      o.rakipEtkileriniGuncelle(simdi.add(PazarAyari.veriOmru + const Duration(hours: 1)));
      expect(s.rakipEtki, 1.0);
    });

    test('il ve Türkiye liderliği bonus verir ve haber olur', () {
      final o = oyun();
      final t = DateTime.now();
      o.pazarVerisiGeldi(haritaJson([hucre(34, perakende, rakipSube: 2, pay: 30)]), t);
      final takipci = o.sube.rakipEtki;
      expect(o.pazarIlLiderlikSayisi, 0);
      o.pazarVerisiGeldi(
          haritaJson([hucre(34, perakende, rakipSube: 2, pay: 70, lider: true)], [
            [perakende, 3, 10, 55.0, 1, 'Deneme', true]
          ]),
          t);
      expect(o.pazarIlLideri(34, perakende), isTrue);
      expect(o.pazarTurkiyeLideri(perakende), isTrue);
      expect(o.pazarIlLiderlikSayisi, 1);
      expect(o.pazarTurkiyeLiderlikSayisi, 1);
      expect(o.sube.rakipEtki, greaterThan(takipci));
      expect(o.sube.rakipEtki, lessThanOrEqualTo(1.25));
      expect(o.haberler.where((h) => h.metin.contains('lider')), hasLength(2));
      // Tek oyunculu sektörde Türkiye liderliği sayılmaz.
      o.pazarVerisiGeldi(haritaJson([hucre(34, perakende, pay: 100, lider: true)], [
        [perakende, 1, 1, 100.0, 1, 'Deneme', true]
      ]));
      expect(o.pazarTurkiyeLiderlikSayisi, 0);
      expect(o.pazarIlLiderlikSayisi, 0);
      expect(o.sube.rakipEtki, 1.0);
    });
  });

  group('eşitleme ve hata yutma', () {
    test('misafir/çevrimdışı: ağa gidilmez, oyun çalışır', () async {
      final a = SahteArka()..acikMi = false;
      PazarEsitleme.arka = a;
      final o = oyun();
      await PazarEsitleme.calis(o);
      expect(a.gonderim + a.okuma, 0);
      expect(PazarEsitleme.durum.value, PazarDurumu.kapali);
      expect(PazarEsitleme.aciklama(), contains('Çevrimiçi rakip verisi yok'));
      // Gerçek Supabase arka ucu başlatılmamışken de çökmez.
      PazarEsitleme.arka = const SupabasePazarArka();
      await PazarEsitleme.calis(o);
      expect(PazarEsitleme.durum.value, PazarDurumu.kapali);
      expect(await PazarEsitleme.detay(34, 0), isNull);
    });

    test('SQL kurulu değilse hata yutulur, rakip etkisi 1,0 ve oyun ilerler', () async {
      final a = SahteArka()..hata = Exception('PostgrestException(message: Could not find the function public.pazar_ozet_gonder, code: PGRST202)');
      PazarEsitleme.arka = a;
      final o = oyun();
      final para = o.para;
      await PazarEsitleme.calis(o);
      expect(PazarEsitleme.durum.value, PazarDurumu.kurulumYok);
      expect(PazarEsitleme.aciklama(), contains('pazar.sql'));
      expect(await PazarEsitleme.detay(34, 0), isNull);
      expect(await PazarEsitleme.profil('x'), isNull);
      expect(o.sube.rakipEtki, 1.0);
      o.ilerle(gunSuresi * 3);
      expect(o.para, isNot(para));
      expect(o.para.isFinite, isTrue);
      // Geçici ağ hatası ayrı gösterilir.
      PazarEsitleme.sifirla();
      a.hata = Exception('SocketException: Failed host lookup');
      await PazarEsitleme.calis(o);
      expect(PazarEsitleme.durum.value, PazarDurumu.hata);
    });

    test('özet aralıkla gönderilir, harita okunur ve etkiler uygulanır', () async {
      final a = SahteArka()..cevap = haritaJson([hucre(34, perakende, rakipSube: 10, pay: 20)]);
      PazarEsitleme.arka = a;
      final o = oyun();
      final t = DateTime.now();
      await PazarEsitleme.calis(o, simdi: t);
      expect(a.gonderim, 1);
      expect(a.okuma, 1);
      expect(a.son, isNotEmpty);
      expect(PazarEsitleme.durum.value, PazarDurumu.hazir);
      expect(o.sube.rakipEtki, lessThan(1));
      await PazarEsitleme.calis(o, simdi: t.add(const Duration(minutes: 1)));
      expect(a.gonderim, 1, reason: 'aralık dolmadan tekrar gönderilmez');
      expect(a.okuma, 1);
      await PazarEsitleme.calis(o, simdi: t.add(PazarAyari.gonderimAraligi));
      expect(a.gonderim, 2);
      expect(a.okuma, 2);
      // Aynı gün aynı özet aynı anahtarı verir (sunucu 'ayni' der).
      final l = o.pazarOzeti();
      expect(PazarEsitleme.anahtar(o, l), PazarEsitleme.anahtar(o, o.pazarOzeti()));
    });
  });

  group('kayıt', () {
    test('kayıt-yükleme gidiş dönüşü: önbellek ve etki korunur, kayıt küçük', () {
      final o = oyun();
      o.subeAc(meslekBul('Manav'), ilBul(6), yeniZincir: 'Taze Bahçe');
      o.pazarVerisiGeldi(haritaJson([
        hucre(34, perakende, rakipSube: 12, rakipFiyat: 0.9, pay: 25),
        hucre(6, perakende, rakipSube: 3, pay: 60, lider: true),
        for (var il = 1; il <= 81; il++)
          for (var sk = 1; sk < 14; sk++) hucre(il, sk, rakipSube: 1 + (il + sk) % 9),
      ], [
        [perakende, 4, 30, 40.0, 1, 'Deneme', true]
      ]));
      final etkiler = [for (final s in o.subeler) s.rakipEtki];
      final metin = o.kaydet(DateTime.now());
      final (y, _) = Oyun.yukle(metin);
      expect(y.pazar.bos, isFalse);
      expect(y.pazar.hucreler.length, 2, reason: 'yalnızca şubesi olan hücreler kayda girer');
      expect(y.pazarTurkiyeLideri(perakende), isTrue);
      expect(y.pazarIlLideri(6, perakende), isTrue);
      for (final (i, s) in y.subeler.indexed) {
        // Etki yüklemede yeniden hesaplanır (günlük çarpanlar yeniden kurulduğu için küçük fark olabilir).
        expect(s.rakipEtki, closeTo(etkiler[i], 0.05));
        expect(s.rakipEtki, isNot(1.0));
      }
      expect(jsonEncode(o.pazar.kayit(o.pazarHucrelerim)).length, lessThan(3000));
      // İkinci tur aynı metni verir.
      expect(Oyun.yukle(y.kaydet(DateTime.fromMillisecondsSinceEpoch(0))).$1.pazar.hucreler.length, 2);
    });

    test('eski kayıt (pz yok) ve bozuk pz açılır, etki 1,0', () {
      final o = oyun();
      final metin = o.kaydet(DateTime.now());
      expect(metin.contains('"pz"'), isFalse);
      final (y, _) = Oyun.yukle(metin);
      expect(y.pazar.bos, isTrue);
      expect(y.sube.rakipEtki, 1.0);
      final bozuk = metin.replaceFirst('"surum":3', '"surum":3,"pz":{"t":"x","h":[[1,2],"a",null]}');
      final (z, _) = Oyun.yukle(bozuk);
      expect(z.pazar.bos, isTrue);
      expect(z.sube.rakipEtki, 1.0);
      z.ilerle(gunSuresi * 2);
      expect(z.para.isFinite, isTrue);
    });
  });

  group('arayüz', () {
    Future<void> ac(WidgetTester t, Widget w) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: w)));
      await t.pump(const Duration(milliseconds: 300));
    }

    testWidgets('çevrimdışı: pazar ekranı ve il kartı "çevrimiçi rakip verisi yok" der', (t) async {
      final o = oyun();
      await ac(t, PazarSayfasi(o));
      expect(find.textContaining('Çevrimiçi rakip verisi yok'), findsOneWidget);
      await t.tap(find.text('İl'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const ValueKey('pazar_sektor_1')));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      await ac(t, ListView(children: [RakipIlKarti(o, ilBul(34))]));
      expect(find.textContaining('Çevrimiçi rakip verisi yok'), findsOneWidget);
      expect(find.text('PAZAR PAYLARI'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('sıralama çevrimdışıyken sahte rakip göstermez', (t) async {
      final o = oyun();
      await ac(t, SiralamaSayfasi(o));
      expect(find.textContaining('Çevrimiçi rakip verisi yok'), findsOneWidget);
      expect(find.text('Yıldız Ticaret'), findsNothing);
      expect(find.text('Anadolu Grup'), findsNothing);
      expect(find.text('Deneme (sen)'), findsOneWidget);
      expect(find.text('Pazar payları'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('veriyle: il kartı lideri, pazar ekranı grafik ve oyuncuları, profil önizlemesi gösterir', (t) async {
      final a = SahteArka()..cevap = haritaJson([hucre(34, perakende, rakipSube: 5, pay: 30)]);
      PazarEsitleme.arka = a;
      final o = oyun();
      o.pazarVerisiGeldi(a.cevap);
      await ac(t, ListView(children: [RakipIlKarti(o, ilBul(34))]));
      expect(find.textContaining('lider: Öteki AŞ'), findsOneWidget);
      expect(find.text('Payın %30'), findsOneWidget);
      expect(find.textContaining('Müşteri payına etkisi'), findsOneWidget);
      await ac(t, PazarSayfasi(o, il: 34));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(PayHalkasi), findsOneWidget);
      expect(find.text('Deneme (sen)'), findsOneWidget);
      expect(find.text('Sen 2. sıradasın'), findsOneWidget);
      expect(find.text('Öteki AŞ'), findsWidgets);
      await ac(t, SirketProfiliOnizleme('u1'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Türkiye lideri'), findsOneWidget);
      expect(find.textContaining('Şirket değeri, nakit'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
