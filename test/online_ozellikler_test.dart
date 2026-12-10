import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ticaron/ads.dart';
import 'package:ticaron/chat_ui.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/online.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/store.dart';
import 'package:ticaron/store_ui.dart';
import 'package:ticaron/theme.dart';

Oyun yeni() => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market');

void main() {
  setUp(() {
    Ses.etkin = false;
    SharedPreferences.setMockInitialValues({});
  });

  test('oyuncu ID benzersiz biçimde üretilir ve cihazda saklanır', () async {
    expect(Kimlik.uret(), matches(RegExp(r'^TC-[A-HJ-NP-Z2-9]{8}$')));
    expect({for (var i = 0; i < 500; i++) Kimlik.uret()}, hasLength(500));
    await Kimlik.yukle();
    final ilk = Kimlik.kod.value;
    await Kimlik.yukle();
    expect(Kimlik.kod.value, ilk);
  });

  test('satın alınan para bir kez verilir; oyun açık değilse bekletilir', () async {
    Magaza.oyun = () => null;
    expect(await Magaza.teslimEt('ticaron_para_1', 'odeme-1'), isFalse);
    final o = yeni();
    Magaza.oyun = () => o;
    final once = o.para;
    expect(await Magaza.teslimEt('ticaron_para_1', 'odeme-1'), isTrue);
    expect(await Magaza.teslimEt('ticaron_para_1', 'odeme-1'), isTrue);
    expect(o.para, once + 100000);
  });

  test('reklamsız paketi geçiş reklamını kalıcı kapatır', () async {
    await Magaza.teslimEt('ticaron_reklamsiz', 'odeme-2');
    expect(ReklamServisi.kaldirildi.value, isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool('ticaron_reklamsiz'), isTrue);
    ReklamServisi.kaldirildi.value = false;
  });

  test('ödüllü reklam günde sınırlı sayıda para verir', () async {
    expect(await ReklamServisi.kalanOdul(), ReklamServisi.gunlukOdulSiniri);
    for (var i = 0; i < ReklamServisi.gunlukOdulSiniri; i++) {
      await ReklamServisi.odulSay();
    }
    expect(await ReklamServisi.kalanOdul(), 0);
  });

  test('ödülle bütün sevkiyatlar hemen gelir', () {
    final o = yeni()..sube.stok = 0;
    expect(o.siparisVer(o.teklifler(o.sube.meslek, o.sube.plaka, 500).first, Hedef.sube(o.sube)), isTrue);
    o.sevkiyatlariGetir();
    expect(o.sevkiyatlar, isEmpty);
    expect(o.sube.stok, 500);
  });

  testWidgets('mağaza ve sohbet sayfası telefon ekranına sığar', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final o = yeni();
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: MagazaSayfasi(o)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Reklamsız Ticaron'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: SohbetSayfasi(o)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Sohbet için giriş yap'), findsOneWidget);
    expect(t.takeException(), isNull);
    final balon = Mesaj(1, 'x', 'TC-ABCDEFGH', 'Çok Uzun Bir Şirket Adı', 3, 'Selam ' * 30, DateTime(2027));
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: MesajBalonu(balon))));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
