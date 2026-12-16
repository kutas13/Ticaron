// Mesleklere özel oynanış (G04): varlık alım satımı arketipleri (oto galeri, kuyumcu,
// müteahhit, lojistik filosu). Oyun sınıfının parçası.
part of 'game.dart';

extension MeslekMekanigi3 on Oyun {
  double _mkVarlik3(Sube s) => switch (s.mk) {
        final GaleriDurumu d => d.araclar.fold(0.0, (t, a) => t + min(a.alis, aracPiyasaDegeri(a))),
        final InsaatDurumu d =>
          d.arsalar.fold(0.0, (t, a) => t + a.maliyet) + d.projeler.fold(0.0, (t, p) => t + p.defterDegeri),
        final LojistikDurumu d => d.araclar.fold(0.0, (t, a) => t + a.deger(bugun)),
        _ => _mkVarlik4(s),
      };

  void _mekanikGunu3(Sube s, MeslekDurumu d) {
    switch (d) {
      case final GaleriDurumu x:
        _galeriGunu(s, x);
      case final KuyumcuDurumu x:
        _kuyumcuGunu(s, x);
      case final InsaatDurumu x:
        _insaatGunu(s, x);
      case final LojistikDurumu x:
        _lojistikGunu(s, x);
      default:
        _mekanikGunu4(s, d);
    }
  }

  void _mekanikAyi3(Sube s, MeslekDurumu d) => _mekanikAyi4(s, d);

  // --- Oto galeri ---

  double aracPiyasaDegeri(Arac a) => aracDegeri(a.model, sifir: a.sifir, yasAy: a.yas(bugun), endeks: endeks);
  double aracIlanFiyati(Arac a) => aracPiyasaDegeri(a) * a.ilan;
  int galeriKapasitesi(Sube s) => 4 + 2 * s.seviye;

  /// Bayiden sıfır araç alışı: liste fiyatının %93'ü.
  double sifirAlisFiyati(int model) => (aracModelleri[model.clamp(0, aracModelleri.length - 1)].$2 * endeks * 0.93).roundToDouble();

  bool sifirAracAl(Sube s, int model) {
    final d = mekanik(s);
    if (d is! GaleriDurumu || d.araclar.length >= galeriKapasitesi(s) || model < 0 || model >= aracModelleri.length) return false;
    final t = sifirAlisFiyati(model);
    if (!_mkVarlikAl(t)) return false;
    d.araclar.add(Arac(++d.sayac, model, true, 0, t, bugun));
    _bildir();
    return true;
  }

  bool ikinciElAl(Sube s, AracTeklifi t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! GaleriDurumu || !d.saticilar.contains(t) || d.araclar.length >= galeriKapasitesi(s)) return false;
    if (!_mkVarlikAl(t.tutar)) return false;
    d.saticilar.remove(t);
    d.araclar.add(Arac(++d.sayac, t.model, false, t.yasAy, t.tutar, bugun));
    if (!otomatik) _bildir();
    return true;
  }

  void ilanAyarla(Sube s, Arac a, double c) {
    a.ilan = c.clamp(0.85, 1.3);
    _bildir();
  }

  /// Araç satışı: ikinci elde KDV kâr üzerinden (özel matrah); SMM alış tutarıdır.
  void _aracSat(Sube s, GaleriDurumu d, Arac a, double fiyat) => _kalemle('mekanik', () {
    final kdv = max(0.0, fiyat - a.alis) * 0.2 / 1.2;
    final net = fiyat - kdv;
    kdvHesaplanan += kdv;
    para += fiyat;
    toplamSatis += net;
    s.buAy
      ..gelir += net
      ..smm += a.alis;
    d.araclar.remove(a);
    d.alicilar.removeWhere((x) => x.arac == a.id);
    d
      ..satilan += 1
      ..toplamKar += net - a.alis;
  });

  Arac? _alicininAraci(GaleriDurumu d, AracTeklifi t) {
    for (final a in d.araclar) {
      if (a.id == t.arac) return a;
    }
    return null;
  }

  bool aliciKabul(Sube s, AracTeklifi t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! GaleriDurumu || !d.alicilar.contains(t)) return false;
    final a = _alicininAraci(d, t);
    d.alicilar.remove(t);
    if (a == null) return false;
    _aracSat(s, d, a, t.tutar);
    if (!otomatik) _bildir();
    return true;
  }

  void aliciReddet(Sube s, AracTeklifi t) {
    final d = mekanik(s);
    if (d is! GaleriDurumu) return;
    d.alicilar.remove(t);
    _bildir();
  }

  /// Pazarlık: teklif ile ilan fiyatının ortası önerilir. Alıcı piyasa değerine yakınsa çoğunlukla
  /// kabul eder (true, araç satılır); kabul etmezse vazgeçer (false).
  bool karsiTeklif(Sube s, AracTeklifi t) {
    final d = mekanik(s);
    if (d is! GaleriDurumu || !d.alicilar.contains(t)) return false;
    final a = _alicininAraci(d, t);
    d.alicilar.remove(t);
    if (a == null) return false;
    final hedef = ((t.tutar + aracIlanFiyati(a)) / 2).roundToDouble();
    final olasilik = (0.6 - 2.5 * max(0.0, hedef / aracPiyasaDegeri(a) - 1)).clamp(0.05, 0.6);
    final kabul = _mkR.nextDouble() < olasilik;
    if (kabul) _aracSat(s, d, a, hedef);
    _bildir();
    return kabul;
  }

  /// Aracı hemen toptancıya bırakır: piyasa değerinin %88'i.
  bool aracToptanSat(Sube s, Arac a) {
    final d = mekanik(s);
    if (d is! GaleriDurumu || !d.araclar.contains(a)) return false;
    _aracSat(s, d, a, (aracPiyasaDegeri(a) * 0.88).roundToDouble());
    _bildir();
    return true;
  }

  void _galeriGunu(Sube s, GaleriDurumu d) {
    d.saticilar.removeWhere((t) => t.sonGun < bugun);
    d.alicilar.removeWhere((t) => t.sonGun < bugun || _alicininAraci(d, t) == null);
    if (d.saticilar.length < 4 && _mkR.nextDouble() < 0.5) {
      final model = _mkR.nextInt(aracModelleri.length);
      final yas = (12 + _mkR.nextDouble() * 110).roundToDouble();
      final deger = aracDegeri(model, sifir: false, yasAy: yas, endeks: endeks);
      d.saticilar.add(AracTeklifi(model, yas, (deger * (0.8 + 0.17 * _mkR.nextDouble())).roundToDouble(), bugun + 3));
    }
    final talepli = d.alicilar.map((t) => t.arac).toSet();
    var gider = 0.0;
    for (final a in d.araclar) {
      gider += aracPiyasaDegeri(a) * 0.0003;
      if (talepli.contains(a.id)) continue;
      final p = 0.06 * ilTalebi(s) * istek(a.ilan, 1.3) * (a.sifir ? 0.7 : 1) * mevsimCarpani(s.meslek, s.plaka, tarih.mevsim);
      if (_mkR.nextDouble() < p) {
        d.alicilar.add(AracTeklifi(a.model, a.yas(bugun), (aracIlanFiyati(a) * (0.9 + 0.1 * _mkR.nextDouble())).roundToDouble(), bugun + 2, arac: a.id));
      }
    }
    // Otopark, sigorta ve temizlik.
    _mkOde(s, gider, MkKalem.fatura, kdv: 0.2);
    if (mkOtomatik(s)) {
      for (final t in [...d.alicilar]) {
        final a = _alicininAraci(d, t);
        if (a == null) continue;
        final v = aracPiyasaDegeri(a);
        if (t.tutar >= v * 0.97 || (bugun - a.gun > 45 && t.tutar >= v * 0.9)) aliciKabul(s, t, otomatik: true);
      }
      if (d.araclar.length < galeriKapasitesi(s) / 2) {
        AracTeklifi? en;
        var oran = 0.9;
        for (final t in d.saticilar) {
          final o = t.tutar / aracDegeri(t.model, sifir: false, yasAy: t.yasAy, endeks: endeks);
          if (o <= oran && para > t.tutar * 2) {
            oran = o;
            en = t;
          }
        }
        if (en != null) ikinciElAl(s, en, otomatik: true);
      }
    }
  }

  // --- Kuyumcu ve döviz bürosu ---

  /// Gram altının (doların) piyasa fiyatı (TL).
  double kiymetliFiyati(Meslek m) => m.ad == 'Döviz bürosu' ? dolarKuru() : kiymetliTaban(m.ad) * borsa.fon('altin').fiyat;
  double kiymetliAlisFiyati(Meslek m) => kiymetliFiyati(m) * (1 + kiymetliMakas);
  double kiymetliSatisFiyati(Meslek m) => kiymetliFiyati(m) * (1 - kiymetliMakas);

  /// Bir satış biriminin has içeriği (gram ya da dolar).
  double birimGram(Meslek m) => m.sektor.fiyat / (1 + m.sektor.kdv) * m.sektor.maliyet * 0.8 / kiymetliTaban(m.ad);

  /// Bir birimin işçiliği (atölye; döviz bürosunda gişe gideri).
  double iscilikBirim(Sube s) =>
      s.meslek.sektor.fiyat / (1 + s.meslek.sektor.kdv) * s.meslek.sektor.maliyet * 0.2 * endeks * (s.meslekAdi == 'Döviz bürosu' ? 0.1 : 1);

  bool hasAl(Sube s, double gram, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! KuyumcuDurumu || gram <= 0) return false;
    final t = gram * kiymetliAlisFiyati(s.meslek);
    if (!_mkVarlikAl(t)) return false;
    d
      ..hasMaliyet = (d.has * d.hasMaliyet + t) / (d.has + gram)
      ..has += gram;
    if (!otomatik) _bildir();
    return true;
  }

  /// Has satışı (bankaya, makasla): KDV'siz gelir, maliyeti ortalama alış.
  bool hasSat(Sube s, double gram) {
    final d = mekanik(s);
    if (d is! KuyumcuDurumu || gram <= 0 || gram > d.has + 1e-9) return false;
    final g = min(gram, d.has);
    _mkGelir(s, g * kiymetliSatisFiyati(s.meslek), smm: g * d.hasMaliyet, kdv: 0);
    d.has -= g;
    if (d.has <= 1e-9) {
      d
        ..has = 0
        ..hasMaliyet = 0;
    }
    _bildir();
    return true;
  }

  /// Hası işleyip vitrine koyar: maliyet = has + işçilik (peşin). İşlenen miktarı döndürür.
  double isle(Sube s, double adet, {bool otomatik = false}) => _yazarak(() => _kalemle('mekanik', () {
    final d = mekanik(s);
    if (d is! KuyumcuDurumu || adet <= 0) return 0;
    final g = birimGram(s.meslek), isc = iscilikBirim(s);
    final n = [adet, mkBosYer(s), d.has / g, if (isc > 0) para / isc].reduce(min).floorToDouble();
    if (n < 1) return 0;
    final birim = g * d.hasMaliyet + isc;
    para -= n * isc;
    d.has = max(0.0, d.has - n * g);
    final konan = _mkStogaKoy(s, n, birim, arz: false);
    if (!otomatik) _bildir();
    return konan;
  }));

  double cesitUcreti(Sube s) {
    final d = mekanik(s);
    return _bin(120000 * endeks * s.meslek.kademeBilgisi.maliyet * ((d is KuyumcuDurumu ? d.cesit : 0) + 1));
  }

  /// Vitrine yeni koleksiyon: müşteri %6 artar (en çok 3).
  bool cesitEkle(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! KuyumcuDurumu || d.cesit >= 3) return false;
    final u = cesitUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.cesit++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  void bozdurmaAyarla(Sube s, bool acik) {
    final d = mekanik(s);
    if (d is! KuyumcuDurumu) return;
    d.bozdurma = acik;
    _bildir();
  }

  void _kuyumcuGunu(Sube s, KuyumcuDurumu d) {
    d.dunBozdurma = 0;
    final g = birimGram(s.meslek);
    if (d.bozdurma) {
      // Müşterinin getirdiği altın (döviz) piyasanın %2 altına alınır.
      final gram = tabanGunluk(s) * g * 0.12 * (0.6 + 0.8 * _mkR.nextDouble());
      final fiyat = kiymetliFiyati(s.meslek) * 0.98;
      if (gram > 0 && _mkVarlikAl(gram * fiyat)) {
        d
          ..hasMaliyet = (d.has * d.hasMaliyet + gram * fiyat) / (d.has + gram)
          ..has += gram
          ..dunBozdurma = gram;
      }
    }
    if (mkOtomatik(s)) {
      if (s.stok < s.kapasite * 0.4 && d.has > 0) isle(s, s.kapasite * 0.6 - s.stok, otomatik: true);
      final hedef = g * tabanGunluk(s) * 5;
      if (d.has < hedef * 0.5 && para > (hedef - d.has) * kiymetliAlisFiyati(s.meslek) * 2) hasAl(s, hedef - d.has, otomatik: true);
    }
  }

  // --- Müteahhitlik ---

  /// Daire satış fiyatı (110 m² net, KDV dahil) ve m² fiyatı ilin talebine göre.
  double daireM2Fiyati(int plaka) => ilMulkFiyati(plaka);
  double daireFiyati(int plaka) => (daireM2Fiyati(plaka) * 110).roundToDouble();
  double insaatM2Maliyeti(int plaka) => 18000 * (0.9 + 0.1 * ilBul(plaka).kira) * endeks;
  double daireKirasi(int plaka) => (daireFiyati(plaka) * 0.004).roundToDouble();
  int enFazlaProje(Sube s) => 1 + s.seviye;

  /// Arsadan çıkan proje: daire sayısı (emsal 1,5, brüt 125 m²), inşaat bütçesi, süre (gün).
  (int, double, int) projePlani(Arsa a) {
    final daire = max(1, (a.m2 * 1.5 / 125).floor());
    return (daire, (daire * 125 * insaatM2Maliyeti(a.plaka)).roundToDouble(), 45 + (daire * 1.5).round());
  }

  void _arsaTeklifleriniYenile(Sube s, InsaatDurumu d) {
    d
      ..teklifGunu = bugun
      ..arsaTeklifleri.clear();
    final iller = {s.plaka, ...subeler.map((x) => x.plaka), 34, 6, 35}.toList();
    for (var i = 0; i < 3; i++) {
      final plaka = i == 0 ? s.plaka : iller[_mkR.nextInt(iller.length)];
      final m2 = ((500 + _mkR.nextDouble() * 2500) / 50).round() * 50.0;
      d.arsaTeklifleri.add(Arsa(0, plaka, m2, (m2 * ilMulkFiyati(plaka, arsa: true) * (0.85 + 0.3 * _mkR.nextDouble())).roundToDouble()));
    }
  }

  bool insaatArsaAl(Sube s, Arsa t) {
    final d = mekanik(s);
    if (d is! InsaatDurumu || !d.arsaTeklifleri.contains(t) || d.arsalar.length >= 4) return false;
    if (!_mkVarlikAl(t.maliyet)) return false;
    d.arsaTeklifleri.remove(t);
    d.arsalar.add(Arsa(++d.sayac, t.plaka, t.m2, t.maliyet));
    _bildir();
    return true;
  }

  int aktifProje(InsaatDurumu d) => d.projeler.where((p) => !p.bitti).length;

  bool projeBaslat(Sube s, Arsa a) {
    final d = mekanik(s);
    if (d is! InsaatDurumu || !d.arsalar.contains(a) || aktifProje(d) >= enFazlaProje(s)) return false;
    final (daire, butce, sure) = projePlani(a);
    if (para < butce / sure) return false;
    d.arsalar.remove(a);
    d.projeler.add(InsaatProjesi(++d.sayac, a.plaka, daire, sure, a.maliyet, butce));
    _bildir();
    return true;
  }

  void daireFiyatAyarla(Sube s, double c) {
    final d = mekanik(s);
    if (d is! InsaatDurumu) return;
    d.fiyat = c.clamp(0.8, 1.3);
    _bildir();
  }

  bool daireKirala(Sube s, InsaatProjesi p) {
    if (p.satilik <= 0) return false;
    p.kiralik++;
    _bildir();
    return true;
  }

  bool kiradanCikar(Sube s, InsaatProjesi p) {
    if (p.kiralik <= 0) return false;
    p.kiralik--;
    _bildir();
    return true;
  }

  void _insaatGunu(Sube s, InsaatDurumu d) {
    if (bugun - d.teklifGunu >= 7 || d.arsaTeklifleri.isEmpty) _arsaTeklifleriniYenile(s, d);
    for (final p in [...d.projeler]) {
      if (!p.bitti) {
        // Hakediş günlük ödenir; para yoksa şantiye durur (süre uzar).
        final gunluk = p.butce / p.sure;
        if (_mkVarlikAl(gunluk)) {
          p
            ..harcanan += gunluk
            ..ilerleme += 1;
          if (p.bitti) {
            p.bitisGunu = bugun;
            _haber('🏗️', '${s.ad}: ${ilBul(p.plaka).ad} projesi tamamlandı, ${p.daire} daire satışa hazır.');
          }
        }
        continue;
      }
      final il = ilBul(p.plaka);
      final olasilik = 0.035 * ilTalebiSektor(il, meslekBul('Emlakçı').sektor) * istek(d.fiyat, 1.2);
      for (var i = p.satilik; i > 0; i--) {
        if (_mkR.nextDouble() >= olasilik) continue;
        final fiyat = daireFiyati(p.plaka) * d.fiyat;
        final net = fiyat / 1.01;
        kdvHesaplanan += fiyat - net;
        para += fiyat;
        toplamSatis += net;
        s.buAy
          ..gelir += net
          ..smm += p.birimMaliyet;
        p.satilan++;
      }
      if (p.kiralik > 0) _mkGelir(s, p.kiralik * daireKirasi(p.plaka) / 30, kdv: 0);
      if (mkOtomatik(s) && p.bitisGunu >= 0 && bugun - p.bitisGunu > 45 && p.satilik > 0) p.kiralik += p.satilik;
      if (p.satilan >= p.daire) d.projeler.remove(p);
    }
  }

  // --- Lojistik filosu ---

  double yakitLitreFiyati() =>
      44 * endeks * piyasa['Enerji ve maden']! * (olaylar.any((o) => o.id == 'akaryakit') ? 1.1 : 1) * (olaylar.any((o) => o.id == 'indirim') ? 0.95 : 1);
  int filoSiniri(Sube s) => 2 + 3 * s.seviye;
  double filoAracFiyati(Sube s, int tip) => (aracTipleri(s.meslekAdi)[tip].fiyat * endeks).roundToDouble();
  AracTipi aracTipi(Sube s, FiloArac a) {
    final l = aracTipleri(s.meslekAdi);
    return l[a.tip.clamp(0, l.length - 1)];
  }

  double soforMaasi() => (38000 * endeks).roundToDouble();

  bool filoAracAl(Sube s, int tip) {
    final d = mekanik(s);
    final l = aracTipleri(s.meslekAdi);
    if (d is! LojistikDurumu || tip < 0 || tip >= l.length || d.araclar.length >= filoSiniri(s)) return false;
    final f = filoAracFiyati(s, tip);
    if (!_mkVarlikAl(f, kdv: 0.2)) return false;
    d.araclar.add(FiloArac(++d.sayac, tip, f, bugun));
    _bildir();
    return true;
  }

  /// Aracı ikinci ele satar: defter değerinin %95'i; fark gidere yazılır.
  bool filoAracSat(Sube s, FiloArac a) => _kalemle('mekanik', () {
    final d = mekanik(s);
    if (d is! LojistikDurumu || !d.araclar.contains(a)) return false;
    final v = a.deger(bugun);
    para += v * 0.95;
    s.buAy.fatura += v * 0.05;
    d.araclar.remove(a);
    _bildir();
    return true;
  });

  double bakimUcreti(Sube s, FiloArac a) => (aracTipi(s, a).fiyat * endeks * 0.03 * (1 - a.bakim) + 2000 * endeks).roundToDouble();

  bool bakimYap(Sube s, FiloArac a, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! LojistikDurumu || !d.araclar.contains(a) || (a.bakim >= 0.99 && !a.arizali)) return false;
    if (!_mkOde(s, bakimUcreti(s, a), MkKalem.fatura, kdv: 0.2)) return false;
    a
      ..bakim = 1
      ..arizali = false;
    if (!otomatik) _bildir();
    return true;
  }

  bool soforAl(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! LojistikDurumu || !soforGerekir(s.meslekAdi) || d.sofor >= filoSiniri(s) || para < soforMaasi()) return false;
    d.sofor++;
    if (!otomatik) _bildir();
    return true;
  }

  bool soforCikar(Sube s) {
    final d = mekanik(s);
    if (d is! LojistikDurumu || d.sofor <= 0) return false;
    d.sofor--;
    _bildir();
    return true;
  }

  /// Çalışır araçlar (şoförü olanlar), günlük sefer kapasitesine göre sıralı.
  List<FiloArac> calisanAraclar(Sube s) {
    final d = mekanik(s);
    if (d is! LojistikDurumu) return const [];
    final l = d.araclar.where((a) => !a.arizali).toList()..sort((a, b) => aracTipi(s, b).seferGun.compareTo(aracTipi(s, a).seferGun));
    final surucu = soforGerekir(s.meslekAdi) ? d.sofor + 1 : l.length;
    return l.take(surucu).toList();
  }

  double filoKapasitesi(Sube s) => calisanAraclar(s).fold(0.0, (t, a) => t + aracTipi(s, a).seferGun);
  double _g04SozlesmeYuku(Sube s) {
    final d = mekanik(s);
    return d is LojistikDurumu ? d.sozlesmeler.fold(0.0, (t, c) => t + c.sefer) : 0;
  }

  /// Günlük sefer yükü: şubenin kendi taşıma sözleşmeleri + kazanılan filo ihalelerinden (G10) düşen pay.
  double sozlesmeYuku(Sube s) => _g04SozlesmeYuku(s) + ihaleFiloPayi(s);

  bool sozlesmeKabul(Sube s, Sozlesme t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! LojistikDurumu || !d.teklifler.contains(t) || d.sozlesmeler.length >= 5) return false;
    d.teklifler.remove(t);
    d.sozlesmeler.add(t);
    if (!otomatik) _bildir();
    return true;
  }

  void sozlesmeReddet(Sube s, Sozlesme t) {
    final d = mekanik(s);
    if (d is! LojistikDurumu) return;
    d.teklifler.remove(t);
    _bildir();
  }

  /// Sözleşmeyi erken bırakmanın cezası: beş günlük ücret.
  double sozlesmeCezasi(Sozlesme c) => (c.sefer * c.ucret * 5).roundToDouble();

  bool sozlesmeBirak(Sube s, Sozlesme c) {
    final d = mekanik(s);
    if (d is! LojistikDurumu || !d.sozlesmeler.contains(c)) return false;
    if (!_mkOde(s, sozlesmeCezasi(c), MkKalem.fatura)) return false;
    d.sozlesmeler.remove(c);
    _bildir();
    return true;
  }

  void _lojistikGunu(Sube s, LojistikDurumu d) {
    final tipler = aracTipleri(s.meslekAdi);
    if (bugun % 4 == 0 || d.teklifler.isEmpty) {
      d.teklifler.clear();
      for (var i = 0; i < 3; i++) {
        final tip = tipler[_mkR.nextInt(tipler.length)];
        d.teklifler.add(Sozlesme(++d.sayac, _mkR.nextInt(musteriAdlari.length), max(1.0, (tip.seferGun * (0.5 + 1.5 * _mkR.nextDouble())).roundToDouble()),
            (tip.ucret * endeks * (0.9 + 0.3 * _mkR.nextDouble())).roundToDouble(), bugun + 20 + _mkR.nextInt(40)));
      }
    }
    for (final c in [...d.sozlesmeler]) {
      if (c.bitis <= bugun) {
        d.sozlesmeler.remove(c);
        _haber('🤝', '${s.ad}: ${c.musteriAdi} sözleşmesi tamamlandı.');
      }
    }
    for (var i = 0; i < d.sofor; i++) {
      if (!_mkMaas(s, soforMaasi() / 30)) {
        d.sofor = i;
        _haber('🚚', '${s.ad}: maaşı ödenemeyen şoför ayrıldı.');
        break;
      }
    }
    d
      ..dunSefer = 0
      ..dunIstenen = 0
      ..dunYakit = 0;
    final istenen = sozlesmeYuku(s);
    if (istenen > 0) {
      // Seferler en büyük araçtan başlayarak dağıtılır; yakıt parası yetmezse sefer azalır.
      var kalan = istenen, litre = 0.0;
      final kullanilan = <FiloArac, double>{};
      for (final a in calisanAraclar(s)) {
        if (kalan <= 1e-9) break;
        final t = aracTipi(s, a);
        final x = min(kalan, t.seferGun);
        kullanilan[a] = x / t.seferGun;
        litre += x * t.kmSefer * t.litre / 100;
        kalan -= x;
      }
      var yapilan = istenen - kalan;
      final lf = yakitLitreFiyati();
      if (litre > 0 && para < litre * lf * 1.2) {
        final o = max(0.0, para / (litre * lf * 1.2));
        yapilan *= o;
        litre *= o;
      }
      _mkOde(s, litre * lf, MkKalem.fatura, kdv: 0.2);
      final oran = istenen <= 0 ? 1.0 : yapilan / istenen;
      var net = 0.0, ceza = 0.0;
      for (final c in [...d.sozlesmeler]) {
        net += c.sefer * oran * c.ucret;
        if (oran < 0.999) {
          c.gecikme++;
          ceza += c.sefer * (1 - oran) * c.ucret * 0.25;
          if (c.gecikme >= 5) {
            d.sozlesmeler.remove(c);
            _haber('⚠️', '${s.ad}: ${c.musteriAdi} teslimatlar geciktiği için sözleşmeyi feshetti.');
          }
        } else if (c.gecikme > 0) {
          c.gecikme--;
        }
      }
      _mkGelir(s, net, kdv: 0.2);
      _mkOde(s, ceza, MkKalem.fatura);
      for (final e in kullanilan.entries) {
        final a = e.key;
        a.bakim = max(0.0, a.bakim - (0.004 + 0.006 * e.value) * (1 + (bugun - a.gun) / 720));
        if (a.bakim < 0.3 && _mkR.nextDouble() < 0.15) {
          a.arizali = true;
          _haber('🔧', '${s.ad}: ${aracTipi(s, a).ad} arızalandı, bakıma girmeli.');
        }
      }
      d
        ..dunSefer = yapilan
        ..dunIstenen = istenen
        ..dunYakit = litre
        ..toplamIstenen += istenen
        ..toplamYapilan += yapilan;
    }
    if (mkOtomatik(s)) {
      for (final a in [...d.araclar]) {
        if ((a.bakim < 0.4 || a.arizali) && para > bakimUcreti(s, a) * 3) bakimYap(s, a, otomatik: true);
      }
      if (soforGerekir(s.meslekAdi) && d.araclar.length > d.sofor + 1 && para > soforMaasi() * 3) soforAl(s, otomatik: true);
      for (final t in [...d.teklifler]) {
        if (t.sefer <= filoKapasitesi(s) - sozlesmeYuku(s)) sozlesmeKabul(s, t, otomatik: true);
      }
    }
  }
}
