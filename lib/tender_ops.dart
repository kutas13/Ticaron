// G10: İhaleler ve ticari sözleşmeler, oyun tarafı (Oyun sınıfının parçası).
//
// * İhaleler lib/tender.dart'ta oyun tarihinden deterministik üretilir; burada teklif, sonuçlandırma ve yürütme var.
// * Mal ihalesi gerçek stoktan teslim edilir (fabrika, depo, aynı meslekteki şube rafı; G02/G03/G04). Hizmet ihalesi
//   filo (G04 lojistik: seferler kapasiteyi ve yakıtı G04 hesabıyla kullanır), restoran mutfağı (porsiyon) ve
//   müteahhit (konut) kapasitesiyle yürür; kapasite yoksa ilerleme olmaz, süre dolunca ceza kesilir.
// * Gelir/gider merkezi muhasebeye (merkez.last = AyHesabi, para, kdv, toplamSatis) TEK yerden akar: _ihaleGelir, _ihaleGider.
//   Ceza SMM'ye yazılır; para ve stok negatife düşmez (para yetmezse iş/ceza kısmen yapılır).
// * İtibar (IhaleDurumu.itibar) kalıcıdır; kredi notunu ve ihracat sözleşmelerini (G13) de etkiler.
// Yapay zekâ rakip yoktur: sonuç yalnızca sabit puan eşiğine bağlıdır (tender.dart ihaleDegerlendir).
part of 'game.dart';

/// İhale bölümünün açıldığı en yüksek şirket değeri (Zincir aşamasından önce, ilk büyüme adımı).
const ihaleAcilisDegeri = 1500000.0;

extension IhaleOps on Oyun {
  /// Kademeli açılış: yeni oyuncuya görünmez. Bir kez açılan bölüm, işi olan oyuncu için hep açık kalır.
  bool get ihaleAcik {
    final d = ihaleDurumu;
    return d.sozlesmeler.isNotEmpty || d.teklifler.isNotEmpty || d.gecmis.isNotEmpty || enYuksekDeger >= ihaleAcilisDegeri;
  }

  // --- Fiyat ve vergi ---

  /// Birim referans fiyat (KDV hariç): mal piyasa değerinin %12 üstü; hizmetlerde sabit taban x enflasyon.
  double ihaleReferans(Ihale i) {
    final v = switch (i.tur) {
      IhaleTuru.mal => malDegeri(i.mal!, 34) * 1.12,
      IhaleTuru.filo => 6500.0 * endeks,
      IhaleTuru.yemek => 85.0 * endeks,
      IhaleTuru.insaat => 1300000.0 * endeks,
    };
    return max(0.01, (v * 100).round() / 100);
  }

  double ihaleKdv(Ihale i) => switch (i.tur) {
        IhaleTuru.mal => malKdv(i.mal!),
        IhaleTuru.yemek => 0.1,
        _ => 0.2,
      };

  /// Yemek ve inşaatta birim maliyet (malzeme, işçilik): referans fiyatın %85'i. Filoda maliyeti G04 sefer hesabı taşır.
  double ihaleHizmetMaliyeti(Ihale i) => switch (i.tur) {
        IhaleTuru.yemek || IhaleTuru.insaat => ihaleReferans(i) * 0.85,
        _ => 0.0,
      };

  // --- Kapasite ---

  /// Bu mal için aktif sözleşmelerin teslim etmesi gereken toplam kalan miktar.
  double _ihaleMalTaahhudu(String mal) {
    final i = <int>{};
    var t = 0.0;
    for (final c in ihaleDurumu.sozlesmeler) {
      final ih = ihaleBul(c.id);
      if (ih != null && ih.tur == IhaleTuru.mal && ih.mal == mal && i.add(c.id)) t += c.kalan;
    }
    return t;
  }

  double _subeRafi(Sube s, int urun) {
    _stokEsitle(s);
    return s.urunStok.miktar(urun).floorToDouble();
  }

  /// Teslime hazır stok: fabrika + depo + aynı meslekteki şube rafı (tam birim).
  double ihaleMalStogu(String mal) {
    var t = 0.0;
    for (final k in ticaretKaynaklari(mal: mal)) {
      t += k.miktar;
    }
    final u = malUrunu(mal);
    if (u != null) {
      for (final s in subeler) {
        if (s.meslekAdi == u.$1.ad) t += _subeRafi(s, u.$2);
      }
    }
    return t;
  }

  /// Aktif fabrikaların bir malı günde üreteceği miktar (G03).
  double gunlukUretimMal(String mal) {
    var t = 0.0;
    for (final f in fabrikalar) {
      if (f.aktif && f.aktifRecete.cikti == mal) t += f.hiz(tarih.mevsim) * gunSuresi * f.aktifRecete.miktar;
    }
    return t;
  }

  /// Bir şubenin hizmet türüne ayırabileceği günlük kapasite (filoda G04'ün kendi sözleşmelerinden artan sefer).
  double ihaleSubeKapasitesi(Sube s, IhaleTuru t) {
    final d = mekanik(s);
    return switch (t) {
      IhaleTuru.filo => d is LojistikDurumu ? max(0.0, filoKapasitesi(s) - _g04SozlesmeYuku(s)) : 0.0,
      IhaleTuru.yemek => d is RestoranDurumu ? 150.0 * s.seviye * restoranKapasiteOrani(d) : 0.0,
      IhaleTuru.insaat => d is InsaatDurumu ? 0.6 * s.seviye : 0.0,
      IhaleTuru.mal => 0.0,
    };
  }

  double _ihaleToplamYuk(IhaleTuru t) {
    var y = 0.0;
    for (final c in ihaleDurumu.sozlesmeler) {
      final ih = ihaleBul(c.id);
      if (ih != null && ih.tur == t && !c.bitti) y += ih.gunlukYuk;
    }
    return y;
  }

  /// Hizmet sözleşmelerinin yükünün şubelere dağılımı (en geniş kapasiteli şubeden başlayarak).
  Map<Sube, double> ihaleDagilimi(IhaleTuru t) {
    final yuk = _ihaleToplamYuk(t);
    final m = <Sube, double>{};
    if (yuk <= 0) return m;
    final l = [for (final s in subeler) (s, ihaleSubeKapasitesi(s, t))]..removeWhere((e) => e.$2 <= 1e-9);
    l.sort((a, b) => b.$2.compareTo(a.$2));
    var kalan = yuk;
    for (final e in l) {
      if (kalan <= 1e-9) break;
      final x = min(kalan, e.$2);
      m[e.$1] = x;
      kalan -= x;
    }
    return m;
  }

  /// G04 lojistik: ihale seferlerinin bu şubeye düşen günlük payı (sozlesmeYuku'na eklenir).
  double ihaleFiloPayi(Sube s) {
    if (ihaleDurumu.sozlesmeler.isEmpty) return 0;
    return ihaleDagilimi(IhaleTuru.filo)[s] ?? 0;
  }

  /// Restoran mutfağının ihale yemeğine ayırdığı pay kadar raf satış kapasitesi düşer (en çok %70).
  double ihaleRestoranCarpani(Sube s) {
    if (ihaleDurumu.sozlesmeler.isEmpty) return 1;
    final pay = ihaleDagilimi(IhaleTuru.yemek)[s] ?? 0;
    if (pay <= 0) return 1;
    final kap = ihaleSubeKapasitesi(s, IhaleTuru.yemek);
    return kap <= 0 ? 1 : (1 - pay / kap).clamp(0.3, 1.0);
  }

  /// Serbest kapasite (hizmet: günlük iş; mal: teslim edilebilecek miktar) ve [i]'nin bunun ne kadarını karşılayabildiği (0-1).
  double ihaleKapasiteOrani(Ihale i) {
    if (i.tur == IhaleTuru.mal) {
      final mal = i.mal!;
      final hazir = ihaleMalStogu(mal) + gunlukUretimMal(mal) * i.sure * 0.8 - _ihaleMalTaahhudu(mal);
      return (hazir / i.miktar).clamp(0.0, 1.0);
    }
    var toplam = 0.0;
    for (final s in subeler) {
      toplam += ihaleSubeKapasitesi(s, i.tur);
    }
    final serbest = toplam - _ihaleToplamYuk(i.tur) - (i.tur == IhaleTuru.insaat ? gmInsaatYuku : 0);
    return (serbest / i.gunlukYuk).clamp(0.0, 1.0);
  }

  // --- Teklif ---

  IhaleSonucu ihaleOnizleme(Ihale i, double teklif) => ihaleDegerlendir(i,
      referans: ihaleReferans(i),
      teklif: teklif,
      itibar: ihaleDurumu.itibar,
      krediNotu: banka.krediNotu.toDouble(),
      kapasiteOrani: ihaleKapasiteOrani(i),
      tamam: ihaleDurumu.tamam,
      basarisiz: ihaleDurumu.basarisiz);

  /// Akıllı varsayılan teklif: kârlı ama eşiği geçecek en yüksek fiyat (referans civarı).
  double ihaleVarsayilanTeklif(Ihale i) {
    final ref = ihaleReferans(i);
    for (var k = 1.15; k >= 0.9; k -= 0.01) {
      final t = (ref * k * 100).round() / 100;
      if (ihaleOnizleme(i, t).kazandi) return t;
    }
    return (ref * 100).round() / 100;
  }

  /// Teklif verir ya da günceller; hata varsa nedenini yazı olarak döndürür (null: tamam).
  String? ihaleTeklifVer(int id, double fiyat) {
    final i = ihaleBul(id);
    if (i == null || !acikIhaleler(bugun).any((x) => x.id == id)) return 'Bu ihale artık açık değil.';
    if (ihaleDurumu.sozlesmeler.any((c) => c.id == id)) return 'Bu ihaleyi zaten kazandın.';
    final d = ihaleDurumu;
    if (!d.teklifler.containsKey(id) && d.teklifler.length >= IhaleDurumu.enFazlaTeklif) return 'Çok fazla açık teklifin var.';
    if (!fiyat.isFinite || fiyat <= 0) return 'Geçerli bir fiyat gir.';
    final s = ihaleOnizleme(i, fiyat);
    if (!s.girdi) return s.red;
    d.teklifler[id] = (fiyat * 100).round() / 100;
    _bildir();
    return null;
  }

  void ihaleTeklifGeri(int id) {
    if (ihaleDurumu.teklifler.remove(id) != null) _bildir();
  }

  // --- Muhasebe: gelir/gider tek yerden ---

  /// Sözleşme geliri (KDV hariç [net]): kasaya KDV'siyle girer, merkez hesabına gelir yazılır.
  void _ihaleGelir(double net, double kdvOrani) => _kalemle('ihale', () {
    if (net <= 0) return;
    final kdv = net * kdvOrani;
    para += net + kdv;
    kdvHesaplanan += kdv;
    merkez.last.gelir += net;
    toplamSatis += net;
  });

  /// Sözleşme gideri (malzeme, işçilik, ceza): kasadan düşer, SMM'ye yazılır. Para yetmezse yetene kadar; ödenen tutarı döndürür.
  double _ihaleGider(double tutar) => _kalemle('ihale', () {
    final x = min(max(0.0, tutar), max(0.0, para));
    if (x <= 0) return 0;
    para -= x;
    merkez.last.smm += x;
    return x;
  });

  // --- Teslimat ---

  /// Stoktan en çok [adet] birim alır (fabrika, depo, şube rafı); (alınan, toplam maliyet) döndürür.
  (double, double) _ihaleMalAl(String mal, double adet) {
    var kalan = adet.floorToDouble(), alinan = 0.0, maliyet = 0.0;
    if (kalan < 1) return (0, 0);
    for (final k in ticaretKaynaklari(mal: mal)) {
      if (kalan < 1) break;
      final x = min(kalan, k.miktar);
      final r = ticaretMalAyir(k.yer, mal, k.kalite, x);
      if (r == null) continue;
      alinan += r.$1;
      maliyet += r.$1 * r.$2;
      kalan -= r.$1;
    }
    final u = malUrunu(mal);
    if (u != null && kalan >= 1) {
      for (final s in subeler) {
        if (kalan < 1) break;
        if (s.meslekAdi != u.$1.ad) continue;
        _stokEsitle(s);
        final uygun = s.urunStok.partiler.where((p) => p.urun == u.$2).toList()..sort((a, b) => a.gun.compareTo(b.gun));
        var al = 0.0;
        for (final p in uygun) {
          if (kalan - al < 1e-9) break;
          final x = min(kalan - al, p.miktar);
          p.miktar -= x;
          maliyet += x * p.maliyet;
          al += x;
          if (p.miktar <= 1e-6) s.urunStok.partiler.remove(p);
        }
        if (al > 0) {
          _subeStokGuncelle(s);
          alinan += al;
          kalan -= al;
        }
      }
    }
    return (alinan, maliyet);
  }

  /// Mal sözleşmesine stoktan teslimat (elle ya da otomatik). Teslim edilen miktarı döndürür.
  double ihaleTeslimEt(IhaleSozlesmesi c, [double? adet]) {
    final i = ihaleBul(c.id);
    if (i == null || i.tur != IhaleTuru.mal || !ihaleDurumu.sozlesmeler.contains(c)) return 0;
    final hedef = min(c.kalan, adet ?? c.kalan);
    final (alinan, maliyet) = _ihaleMalAl(i.mal!, hedef);
    if (alinan <= 0) return 0;
    final net = alinan * c.birimFiyat;
    _ihaleGelir(net, ihaleKdv(i));
    merkez.last.smm += maliyet;
    c.ilerleme = min(c.miktar, c.ilerleme + alinan);
    c.gelir += net;
    c.maliyet += maliyet;
    _bildir();
    return alinan;
  }

  void ihaleOtoTeslim(IhaleSozlesmesi c, bool acik) {
    c.oto = acik;
    _bildir();
  }

  // --- Günlük akış ---

  /// Her oyun gününün sonunda: kapanan ihaleleri sonuçlandırır, sözleşmeleri yürütür. Çevrimdışı ilerleme de buradan geçer.
  void _ihaleGunu() {
    final d = ihaleDurumu;
    if (d.bos) return;
    _ihaleSonuclari();
    final filoOran = _hizmetOrani(IhaleTuru.filo), yemekOran = _hizmetOrani(IhaleTuru.yemek), insaatOran = _hizmetOrani(IhaleTuru.insaat);
    for (final c in [...d.sozlesmeler]) {
      final i = ihaleBul(c.id);
      if (i == null) {
        d.sozlesmeler.remove(c);
        continue;
      }
      if (!c.bitti && bugun >= c.baslangic) {
        if (i.tur == IhaleTuru.mal) {
          if (c.oto) ihaleTeslimEt(c);
        } else {
          final oran = switch (i.tur) {
            IhaleTuru.filo => filoOran,
            IhaleTuru.yemek => yemekOran,
            _ => insaatOran,
          };
          var yap = min(c.kalan, i.gunlukYuk * oran);
          final maliyet = ihaleHizmetMaliyeti(i) * yap;
          if (maliyet > 0 && yap > 0) {
            // Malzeme ve işçilik parası yetmezse o gün yapılan iş azalır; para negatife düşmez.
            yap *= (para / maliyet).clamp(0.0, 1.0);
          }
          if (yap > 1e-9) {
            final gider = _ihaleGider(ihaleHizmetMaliyeti(i) * yap);
            final net = yap * c.birimFiyat;
            _ihaleGelir(net, ihaleKdv(i));
            c.ilerleme = min(c.miktar, c.ilerleme + yap);
            c.gelir += net;
            c.maliyet += gider;
          }
        }
      }
      if (c.bitti) {
        _ihaleTamamla(c, i);
      } else if (bugun > c.termin) {
        _ihaleBasarisiz(c, i);
      }
    }
  }

  /// Hizmet türü için günlük kapasitenin yüke oranı (0-1): sözleşmelerin ne kadar hızla ilerleyebileceği.
  double _hizmetOrani(IhaleTuru t) {
    final yuk = _ihaleToplamYuk(t);
    if (yuk <= 0) return 1;
    var kap = 0.0;
    for (final s in subeler) {
      kap += ihaleSubeKapasitesi(s, t);
    }
    return (kap / yuk).clamp(0.0, 1.0);
  }

  /// Süresi dolan tekliflerin sonucu (deterministik kural); kazanırsa sözleşme başlar.
  void _ihaleSonuclari() {
    final d = ihaleDurumu;
    for (final id in [...d.teklifler.keys]) {
      final i = ihaleBul(id);
      if (i == null) {
        d.teklifler.remove(id);
        continue;
      }
      if (bugun <= i.kapanis) continue;
      final fiyat = d.teklifler.remove(id)!;
      final s = ihaleOnizleme(i, fiyat);
      if (!s.kazandi) {
        _haber('📄', '${i.baslik} ihalesini alamadın (puan ${s.toplam.round()}/${s.esik.round()}). ${s.red ?? 'Fiyat, güven ya da kapasiteni artır.'}');
      } else if (d.sozlesmeler.length >= ihaleSozlesmeSiniri(asama)) {
        _haber('📄', '${i.baslik} ihalesini kazandın ama aynı anda yürütebileceğin sözleşme sınırı dolu; iş başkasına verildi.');
      } else if (d.sozlesmeler.any((c) => c.id == id)) {
        continue;
      } else {
        d.sozlesmeler.add(IhaleSozlesmesi(id, i.miktar.toDouble(), bugun, bugun + i.sure, fiyat));
        _haber('🏆', '${i.baslik} ihalesini kazandın (${i.alici}, oyun içi). Termin ${i.sure} gün.');
      }
    }
  }

  void _ihaleTamamla(IhaleSozlesmesi c, Ihale i) {
    final d = ihaleDurumu;
    d.sozlesmeler.remove(c);
    final erken = bugun <= c.termin - (i.sure * 0.25).round();
    d.itibarDegis((i.kamu ? 5.0 : 4.0) + (erken ? 1.0 : 0.0));
    d.tamam++;
    banka.krediNotu = min(1900, banka.krediNotu + 8);
    d.kayitEkle(IhaleKaydi(c.id, c.gelir, c.gelir - c.maliyet, true, bugun));
    _haber('✅', '${i.baslik} zamanında tamamlandı: ${tl(c.gelir)} gelir, itibar arttı.');
  }

  void _ihaleBasarisiz(IhaleSozlesmesi c, Ihale i) {
    final d = ihaleDurumu;
    d.sozlesmeler.remove(c);
    final ceza = (i.kamu ? 0.15 : 0.12) * c.kalan * c.birimFiyat;
    final odenen = _ihaleGider(ceza);
    final odenmeyen = ceza <= 0 ? 0.0 : 1 - odenen / ceza;
    d.itibarDegis(-((i.kamu ? 12.0 : 10.0) + 5 * odenmeyen));
    d.basarisiz++;
    banka.krediNotu = max(0, banka.krediNotu - 40);
    d.kayitEkle(IhaleKaydi(c.id, c.gelir, c.gelir - c.maliyet - odenen, false, bugun));
    _haber('⚠️', '${i.baslik} süresinde tamamlanamadı: ${tl(odenen)} ceza ödendi, itibar düştü.');
  }

  // --- Kayıt ---

  Map<String, dynamic> _ihaleKaydi() => ihaleDurumu.bos ? const {} : {'ih': ihaleDurumu.toJson()};

  void _ihaleYukle(Map<String, dynamic> j) => ihaleDurumu.yukle(j['ih']);
}
