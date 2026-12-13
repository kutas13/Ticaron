// G09: oyuncular arası ticaret, istemci tarafı. Ağ yok: TicaretArka bellek içi sahte sunucuyla değiştirilir.
// Sahte sunucu yalnızca supabase/ticaret.sql'in kurallarını (emanet, idempotency, kendine satış, bakiye/stok
// kontrolü, kısmi doldurma) taklit eder; sahte OYUNCU ya da ilan üretmez, testteki iki oyuncu A ve B'dir.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/logistics_ui.dart';
import 'package:ticaron/sound.dart';
import 'package:ticaron/theme.dart';
import 'package:ticaron/trade.dart';
import 'package:ticaron/trade_ui.dart';

class SahteSunucu implements TicaretArka {
  String kim = 'A';
  bool giris = true, kurulu = true;

  /// Sonraki çağrıda bağlantı kopar: 'once' işlem yapılmadan, 'sonra' işlem yapılıp cevap kaybolunca.
  String? kopma;
  double yatirmaSiniri = 1e7;
  final bakiye = <String, double>{};
  final stok = <String, double>{};
  final anahtarlar = <String, Map<String, dynamic>>{};
  final onay = <String>{};
  final ilanlar = <int, Map<String, dynamic>>{};
  final islemler = <Map<String, dynamic>>[];
  int _id = 0;

  @override
  bool get acik => giris;

  @override
  Future<dynamic> rpc(String ad, Map<String, dynamic> p) async {
    if (!kurulu) throw Exception('PostgrestException(message: Could not find the function public.$ad, code: PGRST202)');
    if (kopma == 'once') {
      kopma = null;
      throw Exception('SocketException: bağlantı koptu');
    }
    final r = _isle(ad, p);
    if (kopma == 'sonra') {
      kopma = null;
      throw Exception('TimeoutException: cevap gelmedi');
    }
    return r;
  }

  Never _hata(String kod) => throw Exception('PostgrestException(message: tic:$kod, code: P0001)');

  String _sk(String u, String mal, int k, int il) => '$u|$mal|$k|$il';

  dynamic _isle(String ad, Map<String, dynamic> p) {
    final a = p['p_anahtar'];
    final ak = '$kim|$a';
    // ticaret_onayla anahtarı yeniden kullanır ama idempotency kaydına bakmaz (SQL'de de öyle).
    if (ad != 'ticaret_onayla' && a is String && anahtarlar.containsKey(ak)) return {...anahtarlar[ak]!, 'tekrar': true, 'onaylandi': onay.contains(ak)};
    final r = _islem(ad, p);
    if (ad != 'ticaret_onayla' && a is String && r is Map<String, dynamic>) anahtarlar[ak] = r;
    return r;
  }

  dynamic _islem(String ad, Map<String, dynamic> p) {
    double b(String u) => bakiye[u] ?? 0;
    switch (ad) {
      case 'ticaret_yatir':
        if (p['p_mal'] == null) {
          final t = (p['p_tutar'] as num).toDouble();
          if (t < 1) _hata('tutar_gecersiz');
          if (t > yatirmaSiniri) _hata('gunluk_yatirma_siniri');
          bakiye[kim] = b(kim) + t;
        } else {
          final k = _sk(kim, p['p_mal'], p['p_kalite'], p['p_il']);
          stok[k] = (stok[k] ?? 0) + (p['p_miktar'] as num).toDouble();
        }
        return {'durum': 'tamam', 'bakiye': b(kim)};
      case 'ticaret_cek':
        if (p['p_mal'] == null) {
          final t = (p['p_tutar'] as num).toDouble();
          if (t <= 0) _hata('tutar_gecersiz');
          if (b(kim) < t) _hata('bakiye_yetersiz');
          bakiye[kim] = b(kim) - t;
        } else {
          final k = _sk(kim, p['p_mal'], p['p_kalite'], p['p_il']);
          final m = (p['p_miktar'] as num).toDouble();
          if ((stok[k] ?? 0) + 1e-9 < m) _hata('stok_yetersiz');
          stok[k] = stok[k]! - m;
        }
        return {'durum': 'tamam', 'bakiye': b(kim)};
      case 'ticaret_onayla':
        onay.add('$kim|${p['p_anahtar']}');
        return true;
      case 'ilan_ac':
        final mal = p['p_mal'] as String, k = p['p_kalite'] as int, il = p['p_il'] as int;
        final m = (p['p_miktar'] as num).toDouble(), f = (p['p_fiyat'] as num).toDouble();
        var emanet = 0.0;
        if (p['p_tur'] == 'sat') {
          final sk = _sk(kim, mal, k, il);
          if ((stok[sk] ?? 0) + 1e-9 < m) _hata('stok_yetersiz');
          stok[sk] = stok[sk]! - m;
        } else {
          emanet = m * f;
          if (b(kim) < emanet) _hata('bakiye_yetersiz');
          bakiye[kim] = b(kim) - emanet;
        }
        final id = ++_id;
        ilanlar[id] = {
          'id': id, 'user': kim, 'tur': p['p_tur'], 'mal': mal, 'k': k, 'il': il, 'miktar': m, 'kalan': m, 'fiyat': f,
          'en_az': (p['p_en_az'] as num).toDouble(), 'emanet_para': emanet, 'durum': 'acik',
        };
        return {'durum': 'tamam', 'ilan': id};
      case 'satin_al':
        final i = ilanlar[p['p_ilan']] ?? _hata('ilan_yok');
        if (i['user'] == kim) _hata('kendine_satis');
        if (i['durum'] != 'acik') _hata('ilan_kapali');
        final kalan = i['kalan'] as double, fiyat = i['fiyat'] as double, mal = i['mal'] as String;
        final m = min((p['p_miktar'] as num).toDouble(), kalan);
        if (m <= 0 || m + 1e-9 < min(i['en_az'] as double, kalan)) _hata('miktar_gecersiz');
        final n = ticaretNakliyesi(mal, m, i['il'], p['p_il']);
        final tutar = m * fiyat;
        if (b(kim) < tutar + n.ucret) _hata('bakiye_yetersiz');
        bakiye[kim] = b(kim) - tutar - n.ucret;
        bakiye[i['user']] = b(i['user']) + tutar * (1 - ticaretKomisyonu);
        i['kalan'] = kalan - m;
        if (i['kalan'] < 0.001) i['durum'] = 'doldu';
        final id = 100 + islemler.length;
        islemler.add({
          'id': id, 'satici': i['user'], 'alici': kim, 'mal': mal, 'k': i['k'], 'miktar': m,
          'teslim_miktar': ticaretYoldaKalan(mal, m, n.sure), 'fiyat': fiyat, 'tutar': tutar, 'komisyon': tutar * ticaretKomisyonu,
          'nakliye': n.ucret, 'odeyen': 'alici', 'cikis': i['il'], 'varis': p['p_il'], 'durum': 'yolda',
        });
        return {'durum': 'tamam', 'islem': id, 'miktar': m};
      case 'ilan_iptal':
        final i = ilanlar[p['p_ilan']] ?? _hata('ilan_yok');
        if (i['user'] != kim) _hata('ilan_yok');
        if (i['durum'] != 'acik') _hata('ilan_kapali');
        final sk = _sk(kim, i['mal'], i['k'], i['il']);
        if (i['tur'] == 'sat') stok[sk] = (stok[sk] ?? 0) + (i['kalan'] as double);
        bakiye[kim] = b(kim) + (i['emanet_para'] as double);
        i
          ..['durum'] = 'iptal'
          ..['emanet_para'] = 0.0;
        return {'durum': 'tamam'};
      case 'ticaret_durum':
        final sonra = (p['p_sonra'] as num?)?.toInt() ?? 0;
        final benim = [for (final x in islemler) if (x['satici'] == kim || x['alici'] == kim) x];
        return {
          'kurulu': true,
          'hesap': {'bakiye': b(kim), 'puan': 0, 'puan_sayisi': 0, 'islem_sayisi': benim.length, 'yeni': false, 'sirket': true, 'yatirma_kalan': yatirmaSiniri, 'hacim_kalan': 2e6, 'tutma_kalan': 5e6},
          'emanet_para': ilanlar.values.where((i) => i['user'] == kim && i['durum'] == 'acik').fold(0.0, (t, i) => t + (i['emanet_para'] as double)),
          'stok': [
            for (final e in stok.entries)
              if (e.key.startsWith('$kim|') && e.value > 0) [e.key.split('|')[1], int.parse(e.key.split('|')[2]), int.parse(e.key.split('|')[3]), e.value],
          ],
          'ilanlar': [
            for (final i in ilanlar.values)
              if (i['user'] == kim) {...i, 'teklif': 0},
          ],
          'gelen_teklif': const [],
          'giden_teklif': const [],
          'sozlesmeler': const [],
          'gecmis': [
            for (final x in benim.reversed)
              {...x, 'rol': x['satici'] == kim ? 'satici' : 'alici', 'karsi': x['satici'] == kim ? 'Şirket ${x['alici']}' : 'Şirket ${x['satici']}', 'karsi_id': 'id-${x['satici'] == kim ? x['alici'] : x['satici']}'},
          ],
          'yeni': [
            for (final x in benim)
              if ((x['id'] as int) > sonra)
                [x['id'], x['satici'] == kim ? 's' : 'a', x['mal'], x['k'], x['miktar'], x['teslim_miktar'], x['tutar'], x['komisyon'], x['nakliye'], x['odeyen']],
          ],
          'fiyatlar': {for (final m in ticaretMallari) m: [400.0, 200.0, 1000.0]},
        };
      case 'ticaret_pazar':
        return {
          'ilanlar': [
            for (final i in ilanlar.values)
              if (i['durum'] == 'acik') {...i, 'sahip': 'id-${i['user']}', 'sirket': 'Şirket ${i['user']}', 'merkez': 42, 'puan': 4.5, 'puan_sayisi': 2, 'islem_sayisi': 3, 'benim': i['user'] == kim},
          ],
        };
      default:
        _hata('bilinmiyor');
    }
  }

  /// Yolu biten malı alıcının stoğuna koyar (sunucudaki tic_teslimler).
  void teslimEt() {
    for (final x in islemler) {
      if (x['durum'] != 'yolda') continue;
      final k = _sk(x['alici'], x['mal'], x['k'], x['varis']);
      stok[k] = (stok[k] ?? 0) + (x['teslim_miktar'] as double);
      x['durum'] = 'teslim';
    }
  }

  double toplamPara() => bakiye.values.fold(0.0, (t, v) => t + v) + ilanlar.values.fold(0.0, (t, i) => t + (i['emanet_para'] as double));

  double toplamMal(String mal) =>
      stok.entries.where((e) => e.key.split('|')[1] == mal).fold(0.0, (t, e) => t + e.value) +
      ilanlar.values.where((i) => i['mal'] == mal && i['tur'] == 'sat' && i['durum'] == 'acik').fold(0.0, (t, i) => t + (i['kalan'] as double)) +
      islemler.where((x) => x['mal'] == mal && x['durum'] == 'yolda').fold(0.0, (t, x) => t + (x['teslim_miktar'] as double));
}

Oyun zengin([int tohum = 7]) => Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(tohum))
  ..para = 5e9
  ..enYuksekDeger = 1e10;

/// Konya'da (42) un fabrikası değil, unu kullanan ekmek fabrikası; stoğa 500 çuval un konur.
Fabrika fabrikali(Oyun o, int plaka) {
  final f = o.fabrikaKur(fabrikaTuruBul('ekmek')!, ilBul(plaka))!;
  f.ekle('un', 500, 400);
  return f;
}

void main() {
  late SahteSunucu s;
  setUp(() {
    Ses.etkin = false;
    TicaretServisi.sifirla();
    s = SahteSunucu();
    TicaretServisi.arka = s;
  });

  test('mal listesi sunucudaki ticaret_mal tablosuyla aynı (52) ve kurallar SQL ile aynı sonucu verir', () {
    expect(ticaretMallari, hasLength(52));
    expect(ticaretMallari.every(ticaretMaliMi), isTrue);
    expect(ticaretMaliMi('Manav:0'), isFalse);
    // select tic_nakliye_ucret('un', 400, 42, 34) → 28326; soğuk süt 100 birim → 17708 (yerel PostgreSQL 16).
    expect(mesafe(42, 34), 603);
    final n = ticaretNakliyesi('un', 400, 42, 34);
    expect(n.ucret, 28326);
    expect(n.saat, closeTo(12 + 603 / 65, 1e-9));
    expect(ticaretNakliyesi('Süt üreticisi:0', 100, 42, 34).ucret, 17708);
    expect(ticaretSoguk('Süt üreticisi:0'), isTrue);
    // tic_bozul(100, 'Süt üreticisi:0', 600, 1.6) → 28.650
    expect(ticaretBozulma('Süt üreticisi:0', 100, 600), closeTo(28.650, 0.001));
    expect(ticaretBozulma('un', 100, 1e6), 100, reason: 'un bozulmaz');
    expect(ticaretYoldaKalan('Fırın:0', 100, 600), lessThan(ticaretBozulma('Fırın:0', 100, 600)), reason: 'soğuk zincirsiz araçta daha çok bozulur');
    expect(ticaretNakliyesi('un', 400, 42, 42).ucret, lessThan(n.ucret), reason: 'aynı il yakın');
  });

  test('para ve mal yatırma/çekme sonrası korunur; negatif bakiye/stok oluşmaz', () async {
    final o = zengin();
    final f = fabrikali(o, 42);
    final para0 = o.para, deger0 = o.deger;
    expect(await TicaretServisi.paraYatir(o, 1000), isNull);
    expect(o.para, para0 - 1000);
    expect(s.bakiye['A'], 1000);
    expect(o.ticaretYerel.bakiye, 1000);
    expect(o.deger, closeTo(deger0, 1e-6), reason: 'kendi hesapları arası aktarım şirket değerini değiştirmez');
    expect(await TicaretServisi.paraCek(o, 400), isNull);
    expect(o.para, para0 - 600);
    expect(s.bakiye['A'], 600);
    expect(o.ticaretYerel.kuyruk, isEmpty);

    final k = o.ticaretKaynaklari(mal: 'un').single;
    expect(k.yer, 'f${f.id}');
    expect(await TicaretServisi.malYatir(o, k, 300), isNull);
    expect(f.adet('un'), 200);
    expect(s.stok['A|un|1|42'], 300);
    expect(o.ticaretYerel.mallar['un|1'], 300);
    final satir = TicaretServisi.veri.value!.stok.single;
    expect(await TicaretServisi.malCek(o, satir, 100, o.ticaretHedefleri('un', 42).first), isNull);
    expect(f.adet('un'), 300);
    expect(s.stok['A|un|1|42'], 200);
    expect(f.adet('un') + s.stok['A|un|1|42']!, 500, reason: 'mal korunur');
    expect(o.ticaretYerel.mallar['un|1'], 200);

    // Fazlası reddedilir; hiçbir şey eksiye düşmez.
    expect(await TicaretServisi.paraYatir(o, o.para + 1), isNotNull);
    expect(await TicaretServisi.paraCek(o, 1e6), isNotNull);
    expect(s.bakiye['A'], 600);
    expect(o.para, para0 - 600);
    expect(o.ticaretMalAyir('f${f.id}', 'un', 1, 1e6), isNull);
    expect(await TicaretServisi.malCek(o, satir, 1e6, o.ticaretHedefleri('un', 42).first), isNotNull);
    s.yatirmaSiniri = 10;
    expect(await TicaretServisi.paraYatir(o, 500), contains('yatırma sınırı'));
    expect(o.para, para0 - 600, reason: 'kesin ret: düşülen para geri konur');
    expect(o.ticaretYerel.kuyruk, isEmpty);
    expect(s.bakiye.values.every((v) => v >= 0), isTrue);
    expect(s.stok.values.every((v) => v >= 0), isTrue);
  });

  test('aynı idempotency anahtarı ikinci kez işlem yapmaz; kopan bağlantıda para kaybolmaz, çoğalmaz', () async {
    final o = zengin();
    final para0 = o.para;
    // Yatırma sunucuda yapıldı, cevap kayboldu: kuyrukta kalır, para düşülmüş durur.
    s.kopma = 'sonra';
    expect(await TicaretServisi.paraYatir(o, 1000), contains('bekleyenlere'));
    expect(o.ticaretYerel.kuyruk, hasLength(1));
    expect(o.para, para0 - 1000);
    expect(o.ticaretDegeri, 1000, reason: 'bekleyen yatırma şirket değerinde');
    // Aynı anahtarla yeniden: sunucu ilk sonucu döner, ikinci kez eklemez.
    await TicaretServisi.kuyruguIsle(o);
    expect(o.ticaretYerel.kuyruk, isEmpty);
    expect(s.bakiye['A'], 1000);
    expect(o.para, para0 - 1000);

    // Yatırma hiç gitmedi (bağlantı önce koptu): sonra bir kez yapılır.
    s.kopma = 'once';
    expect(await TicaretServisi.paraYatir(o, 500), isNotNull);
    expect(s.bakiye['A'], 1000);
    await TicaretServisi.kuyruguIsle(o);
    expect(s.bakiye['A'], 1500);
    expect(o.para, para0 - 1500);

    // Çekme sunucuda yapıldı, cevap kayboldu: yeniden denemede cihaza BİR kez eklenir.
    s.kopma = 'sonra';
    expect(await TicaretServisi.paraCek(o, 700), isNotNull);
    expect(s.bakiye['A'], 800);
    expect(o.para, para0 - 1500, reason: 'sonuç bilinmeden eklenmez');
    await TicaretServisi.kuyruguIsle(o);
    expect(o.para, para0 - 800);
    await TicaretServisi.kuyruguIsle(o);
    expect(o.para, para0 - 800);
    expect(s.onay, hasLength(1));

    // Çekme cihaza işlendi ama onay gidemedi; kayıt yüklenince yalnız onay gider, para ikinci kez eklenmez.
    final anahtar = TicaretServisi.yeniAnahtar();
    final b = BekleyenIslem(anahtar, 'cek', tutar: 300);
    o.ticaretYerel.kuyruk.add(b);
    s.kim = 'A';
    s.kopma = 'sonra'; // ticaret_cek cevabı kaybolur
    await TicaretServisi.kuyruguIsle(o);
    await TicaretServisi.kuyruguIsle(o); // cevap gelir, para eklenir, onay gider
    expect(o.para, para0 - 500);
    expect(s.bakiye['A'], 500);
    // Eski bir kayıt (çekme henüz uygulanmamış) geri yüklenirse sunucu "onaylandı" der: eklenmez.
    final eski = BekleyenIslem(anahtar, 'cek', tutar: 300);
    o.ticaretYerel.kuyruk.add(eski);
    final once = o.para;
    await TicaretServisi.kuyruguIsle(o);
    expect(o.para, once);
    expect(o.ticaretYerel.kuyruk, isEmpty);
  });

  test('oyuncular arası satış: kısmi doldurma, komisyon, nakliye, iptalde emanet iadesi, muhasebe bir kez', () async {
    final a = zengin(1), bOyun = zengin(2);
    fabrikali(a, 42);
    fabrikali(bOyun, 34);
    // A (Konya) 300 un yatırır, 300'lük ilan açar (en az 50).
    s.kim = 'A';
    expect(await TicaretServisi.malYatir(a, a.ticaretKaynaklari(mal: 'un').single, 300), isNull);
    expect(await TicaretServisi.ilanAc(a, tur: 'sat', mal: 'un', kalite: 1, il: 42, miktar: 300, fiyat: 450, enAz: 50), isNull);
    expect(s.stok['A|un|1|42'], 0, reason: 'mal emanette');
    final ilan = TicaretServisi.veri.value!.ilanlar.single;
    expect(ilan.kalan, 300);

    // B (İstanbul) para yatırır; kendine satış yok, en azdan az alınamaz, kısmi alım olur.
    s.kim = 'B';
    expect(await TicaretServisi.paraYatir(bOyun, 200000), isNull);
    final (liste, _) = await TicaretServisi.pazar(const PazarFiltresi(mal: 'un'));
    final i = liste!.single;
    expect(i.sirket, 'Şirket A');
    expect(i.benim, isFalse);
    expect(await TicaretServisi.ilanDoldur(bOyun, i, 10, 34), contains('Miktar'));
    final paraA0 = s.toplamPara(), un0 = s.toplamMal('un');
    expect(await TicaretServisi.ilanDoldur(bOyun, i, 120, 34), isNull);
    final n = ticaretNakliyesi('un', 120, 42, 34);
    expect(s.bakiye['B'], closeTo(200000 - 120 * 450 - n.ucret, 1e-6));
    expect(s.bakiye['A'], closeTo(120 * 450 * 0.99, 1e-6));
    expect(s.ilanlar[i.id]!['kalan'], 180);
    expect(s.toplamPara(), closeTo(paraA0 - n.ucret - 120 * 450 * 0.01, 1e-6), reason: 'para yalnız nakliye ve komisyonla sistemden çıkar');
    expect(s.toplamMal('un'), closeTo(un0, 1e-9), reason: 'un bozulmaz; yoldaki dahil korunur');
    s.kim = 'A';
    expect(await TicaretServisi.ilanDoldur(a, i, 10, 42), contains('Kendi ilanına'));

    // B'nin muhasebesi: alış maliyeti (bedel + nakliye) mala yazılır.
    s.kim = 'B';
    await TicaretServisi.yenile(bOyun);
    expect(bOyun.ticaretYerel.mallar['un|1'], 120);
    expect(bOyun.ticaretBirimMaliyet('un', 1), closeTo((120 * 450 + n.ucret) / 120, 1e-6));

    // A'nın muhasebesi: satış geliri bir kez işlenir.
    s.kim = 'A';
    final gelir0 = a.merkez.last.gelir;
    await TicaretServisi.yenile(a);
    await TicaretServisi.yenile(a);
    expect(a.merkez.last.gelir - gelir0, closeTo(120 * 450, 1e-6));
    expect(a.ticaretYerel.sonIslem, 100);

    // A ilanı iptal eder: kalan 180 un stoğa döner.
    expect(await TicaretServisi.ilanIptal(a, i.id), isNull);
    expect(s.stok['A|un|1|42'], 180);
    expect(await TicaretServisi.ilanIptal(a, i.id), contains('açık değil'));

    // Mal gelir, B çeker; toplam un korunmuştur.
    s.teslimEt();
    s.kim = 'B';
    await TicaretServisi.yenile(bOyun);
    final satir = TicaretServisi.veri.value!.stok.single;
    expect(satir.il, 34);
    final fB = bOyun.fabrikalar.single;
    final once = fB.adet('un');
    expect(await TicaretServisi.malCek(bOyun, satir, 120, bOyun.ticaretHedefleri('un', 34).first), isNull);
    expect(fB.adet('un'), once + 120);
    expect(s.toplamMal('un') + fB.adet('un') - once, closeTo(300, 1e-9));

    // Alış ilanı: para emanete alınır, iptalde geri döner.
    final b0 = s.bakiye['B']!;
    expect(await TicaretServisi.ilanAc(bOyun, tur: 'al', mal: 'un', kalite: 1, il: 34, miktar: 100, fiyat: 400), isNull);
    expect(s.bakiye['B'], closeTo(b0 - 40000, 1e-6));
    expect(TicaretServisi.veri.value!.emanetPara, 40000);
    final alis = TicaretServisi.veri.value!.ilanlar.firstWhere((x) => x.tur == 'al');
    expect(await TicaretServisi.ilanIptal(bOyun, alis.id), isNull);
    expect(s.bakiye['B'], closeTo(b0, 1e-6));
    expect(s.bakiye.values.every((v) => v >= 0), isTrue);
  });

  test('kayıt-yükleme gidiş dönüşü (bekleyen kuyruk dahil); eski kayıt açılır', () {
    final o = zengin();
    final t = o.ticaretYerel
      ..bakiye = 1234.5
      ..emanetPara = 99
      ..sonIslem = 42
      ..tanitildi = true;
    t.mallar['un|1'] = 120;
    t.maliyet['un|1'] = 455.25;
    t.kuyruk
      ..add(BekleyenIslem('t-aaaaaaaa1', 'yatir', tutar: 500))
      ..add(BekleyenIslem('t-aaaaaaaa2', 'cek', mal: 'un', kalite: 1, il: 42, miktar: 30, yer: 'd42', uygulandi: true, deneme: 2));
    final (g, _) = Oyun.yukle(o.kaydet(DateTime(2027)));
    final y = g.ticaretYerel;
    expect(y.bakiye, 1234.5);
    expect(y.emanetPara, 99);
    expect(y.sonIslem, 42);
    expect(y.tanitildi, isTrue);
    expect(y.mallar, {'un|1': 120});
    expect(y.maliyet, {'un|1': 455.25});
    expect(y.kuyruk.map((b) => b.toJson()).toList(), t.kuyruk.map((b) => b.toJson()).toList());
    expect(g.deger, closeTo(o.deger, 1));
    expect(g.ticaretDegeri, closeTo(1234.5 + 99 + 120 * 455.25 + 500, 1e-6));

    // Eski kayıt: 'tc' yok → boş ticaret, kilitli (yeni oyuncu görmez).
    final j = jsonDecode(zengin().kaydet(DateTime(2027))) as Map<String, dynamic>;
    expect(j.containsKey('tc'), isFalse, reason: 'boşken kayda yazılmaz');
    final (e, _) = Oyun.yukle(jsonEncode(j));
    expect(e.ticaretYerel.bos, isTrue);
    // Bozuk alanlar atlanır.
    j['tc'] = {'b': -5, 'm': {'yokboyle|1': 3, 'un|1': 'x'}, 'q': [5, {'a': 'x', 't': 'sil'}, {'a': 't-bbbbbbbb', 't': 'yatir', 'p': 10}]};
    final (z, _) = Oyun.yukle(jsonEncode(j));
    expect(z.ticaretYerel.bakiye, 0);
    expect(z.ticaretYerel.mallar, isEmpty);
    expect(z.ticaretYerel.kuyruk, hasLength(1));
  });

  test('kademeli açılış: yeni oyuncuya kapalı, depo/fabrika ve 3 Mn değerle açılır', () {
    final yeni = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3));
    expect(yeni.ticaretAcik, isFalse);
    yeni.enYuksekDeger = ticaretAcilisDegeri;
    expect(yeni.ticaretAcik, isFalse, reason: 'malın duracağı depo/fabrika yok');
    final o = zengin();
    fabrikali(o, 34);
    expect(o.ticaretAcik, isTrue);
    yeni.ticaretYerel.bakiye = 10;
    expect(yeni.ticaretAcik, isTrue, reason: 'hesabında bir şey olan için kapanmaz');
  });

  test('SQL kurulu değil, misafir ya da çevrimdışıyken oyun çalışır, para kaybolmaz', () async {
    final o = zengin();
    s.kurulu = false;
    final para0 = o.para;
    await TicaretServisi.calis(o, zorla: true);
    expect(TicaretServisi.baglanti.value, TicaretBaglanti.kurulumYok);
    expect(TicaretServisi.aciklama(), contains('ticaret.sql'));
    expect(await TicaretServisi.paraYatir(o, 1000), contains('Sunucu kurulumu gerekli'));
    expect(o.para, para0);
    expect(o.ticaretYerel.kuyruk, isEmpty);
    o.ilerle(gunSuresi * 2);
    expect(o.para.isFinite, isTrue);

    s.giris = false;
    final para1 = o.para;
    await TicaretServisi.calis(o, zorla: true);
    expect(TicaretServisi.baglanti.value, TicaretBaglanti.kapali);
    expect(await TicaretServisi.paraYatir(o, 1000), isNotNull);
    expect(o.para, para1);
    expect(o.ticaretYerel.kuyruk, isEmpty);
  });

  testWidgets('ticaret ekranları çizilir: kurulum yok mesajı, pazar, hesap, işler, geçmiş; kilitliyken Lojistik\'te görünmez', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final yeni = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(3));
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: LojistikSayfasi(yeni))));
    await t.tap(find.text('DİĞER İŞLEMLER'));
    await t.pump();
    expect(find.byType(TicaretGirisi), findsOneWidget);
    expect(find.text('Ticaret pazarı'), findsNothing);

    final o = zengin();
    fabrikali(o, 42);
    s.kurulu = false;
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: TicaretSayfasi(o)));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Sunucu kurulumu gerekli'), findsOneWidget);
    expect(t.takeException(), isNull);

    // Kurulu: A'nın ilanı, B'nin hesabı.
    s
      ..kurulu = true
      ..kim = 'A';
    await t.runAsync(() async {
      await TicaretServisi.malYatir(o, o.ticaretKaynaklari(mal: 'un').single, 200);
      await TicaretServisi.ilanAc(o, tur: 'sat', mal: 'un', kalite: 1, il: 42, miktar: 100, fiyat: 450);
    });
    s.kim = 'B';
    final b = zengin(2);
    fabrikali(b, 34);
    await t.runAsync(() async {
      await TicaretServisi.paraYatir(b, 100000);
      await TicaretServisi.ilanDoldur(b, (await TicaretServisi.pazar(const PazarFiltresi())).$1!.single, 50, 34);
    });
    await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: TicaretSayfasi(b)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Nasıl çalışır?'), findsOneWidget);
    expect(find.text('Pazar'), findsOneWidget);
    for (final sekme in ['Pazar', 'Hesabım', 'İşlerim', 'Geçmiş']) {
      await t.tap(find.text(sekme));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.takeException(), isNull, reason: sekme);
      final kaydir = find.byType(Scrollable);
      await t.drag(kaydir.first, const Offset(0, -600));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.takeException(), isNull, reason: '$sekme kaydırınca');
      await t.drag(kaydir.first, const Offset(0, 600));
      await t.pump(const Duration(milliseconds: 50));
    }
    // Formlar açılır.
    final d = TicaretServisi.veri.value!;
    for (final form in <Widget>[
      IlanFormu(b, d, tur: 'sat'),
      IlanFormu(b, d, tur: 'al'),
      ParaFormu(b, d, yatir: true),
      MalYatirFormu(b),
      if (d.stok.isNotEmpty) MalCekFormu(b, d.stok.first),
      SozlesmeFormu(b, d, karsiId: 'id-A', karsiAd: 'Şirket A', mal: 'un', kalite: 1, satici: false, karsiIl: 42, fiyat: 450),
      DegerlendirmeFormu(b, d.gecmis.first),
    ]) {
      await t.pumpWidget(MaterialApp(theme: ticaronTemasi(), home: Scaffold(body: form)));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.takeException(), isNull, reason: form.runtimeType.toString());
    }
    await t.pumpWidget(const SizedBox());
  });
}
