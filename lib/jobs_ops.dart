// Mesleklere özel oynanış (G04): arketip kurallarının çekirdeği ve para/stok hareketleri.
// Oyun sınıfının parçası. Her arketip günde bir kez, özet veriyle hesaplanır (yüzlerce şubede
// saniyelik yük yoktur); saniyelik satış akışına yalnızca önceden hesaplanmış çarpanlar girer
// (Sube.mkTalep, mkKapasite, mkFiyat, mkStokKapasite, mkMemnuniyet).
//
// Muhasebe kuralı: mekanik satış _mkGelir ya da _mkStokSat ile (KDV, gelir, SMM, ciro bir kez),
// nakit gider _mkOde ile (ilgili AyHesabi kalemine), varlık alımı _mkVarlikAl ile (gider yazılmaz,
// varlık mekanikDegeri üzerinden şirket değerine girer). Para hiçbir mekanik işlemle negatife düşmez.
part of 'game.dart';

/// Mekanik giderin yazıldığı gelir tablosu kalemi.
enum MkKalem { smm, maas, fatura, reklam, kira }

extension MeslekMekanigi on Oyun {
  // --- Ortak ---

  /// Şubenin arketip durumu (yoksa varsayılanla oluşur).
  MeslekDurumu mekanik(Sube s) => s.mk ??= MeslekDurumu.yeni(s.meslek);

  /// Oyuncu otomasyonu açtıysa ve dükkânda müdür varsa kararları müdür verir.
  bool mkOtomatik(Sube s) => (s.mk?.oto ?? false) && mudurVar(s);

  void mkOtoAyarla(Sube s, bool acik) {
    mekanik(s).oto = acik;
    _bildir();
  }

  /// Mekaniksiz günlük hizmet kapasitesi (satış birimi, kasiyer hariç); seviyeyle büyür.
  double tabanGunluk(Sube s) => s.temelAdet * (1 + 0.3 * (s.seviye - 1)) * gunSuresi;

  /// Bir satış biriminin piyasa net fiyatı (KDV hariç).
  double tabanNetFiyat(Sube s) => s.meslek.sektor.fiyat * endeks / (1 + s.meslek.sektor.kdv);

  /// Dünkü toplam raf satışı (satış birimi).
  double dunkuSatis(Sube s) => s.gunSatis.values.fold(0.0, (t, x) => t + x);

  /// Talebin hizmet kapasitesini aştığı kısım (günlük, satış birimi).
  double kacanGunluk(Sube s) => max(0.0, talep(s) - satisHizi(s)) * gunSuresi;

  // --- Muhasebe yardımcıları ---

  /// Mekanik satış: net gelir (KDV hariç) ve maliyet dükkânın hesabına, brüt tutar kasaya.
  void _mkGelir(Sube s, double net, {double smm = 0, double? kdv}) => _kalemle('mekanik', () {
    if (net <= 0 && smm <= 0) return;
    final oran = kdv ?? s.meslek.sektor.kdv;
    final brut = max(0.0, net) * (1 + oran);
    kdvHesaplanan += brut - max(0.0, net);
    para += brut;
    toplamSatis += max(0.0, net);
    s.buAy
      ..gelir += net
      ..smm += smm;
  });

  /// Nakit gider; para yetmezse ödenmez ve false döner. [kdv] indirilecek KDV oranı.
  bool _mkOde(Sube s, double tutar, MkKalem k, {double kdv = 0}) => _yazarak(() => _kalemle('mekanik', () {
    if (tutar <= 0) return true;
    final brut = tutar * (1 + kdv);
    if (para < brut) return false;
    para -= brut;
    kdvIndirilecek += tutar * kdv;
    final h = s.buAy;
    switch (k) {
      case MkKalem.smm:
        h.smm += tutar;
      case MkKalem.maas:
        h.maas += tutar;
      case MkKalem.fatura:
        h.fatura += tutar;
      case MkKalem.reklam:
        h.reklam += tutar;
      case MkKalem.kira:
        h.kira += tutar;
    }
    return true;
  }));

  /// Günlük maaş payı: gider bugün yazılır, para ayın 5'inde topluca çıkar. Karşılanamıyorsa false döner.
  bool _mkMaas(Sube s, double tutar) {
    if (tutar <= 0) return true;
    if (!sadeMod && para - maasBorcu < tutar) return false;
    maasBorcu += tutar;
    s.buAy.maas += tutar;
    return true;
  }

  /// Varlık alımı (araç, arsa, ham madde, altın): gider yazılmaz; varlık şirket değerine girer.
  bool _mkVarlikAl(double net, {double kdv = 0}) => _yazarak(() => _kalemle('mekanik', () {
    if (net <= 0 || !net.isFinite) return false;
    final brut = net * (1 + kdv);
    if (para < brut) return false;
    para -= brut;
    kdvIndirilecek += net * kdv;
    return true;
  }));

  /// Dükkânın deposunda kalan boş yer (yoldaki mal düşülür).
  double mkBosYer(Sube s) => max(0.0, s.kapasite - s.stok - yoldaSube(s));

  /// Kendi üretimini (hasadı, işlenen malı) rafa koyar; raftaki ürünlere satış payına göre dağıtır.
  /// Yer yetmezse sığan kadarı girer; giren miktarı döndürür. Üretim piyasa arzına eklenir.
  double _mkStogaKoy(Sube s, double adet, double birimMaliyet, {List<int>? urunler, bool arz = true}) {
    final n = min(adet, mkBosYer(s));
    if (n <= 1e-6 || !birimMaliyet.isFinite) return 0;
    _stokEsitle(s);
    final l = (urunler == null || urunler.isEmpty) ? s.raftakiler : urunler;
    final w = {for (final i in l) i: max(0.05, urunPayi(s, i))};
    final tw = w.values.fold(0.0, (t, x) => t + x);
    for (final e in w.entries) {
      final m = n * e.value / tw;
      if (m <= 1e-9) continue;
      s.urunStok.ekle(Parti(e.key, m, max(0.0, birimMaliyet), gun: bugun));
      if (arz) {
        final k = urunAnahtari(s.meslekAdi, e.key);
        gunlukUretim[k] = (gunlukUretim[k] ?? 0.0) + m;
      }
    }
    _subeStokGuncelle(s);
    return n;
  }

  /// Raftaki maldan satış (online sipariş, grup): fiyat, KDV, gelir, SMM ve istatistik rafla aynı.
  /// Yalnızca eldeki kadar satılır; satılan miktarı döndürür.
  double _mkStokSat(Sube s, double adet, {Set<int>? izinli, double oran = 1}) => _kalemle('mekanik', () {
    if (adet <= 1e-6) return 0;
    _stokEsitle(s);
    final izin = izinli ?? s.raftakiler.toSet();
    var mevcut = 0.0;
    for (final i in izin) {
      mevcut += s.urunStok.miktar(i);
    }
    final n = min(adet, mevcut);
    if (n <= 1e-6) return 0;
    final brut = n * satisFiyati(s) * oran;
    final net = brut / (1 + s.meslek.sektor.kdv);
    kdvHesaplanan += brut - net;
    final smm = _urunSat(s, n, net, izinli: izin);
    s.buAy
      ..gelir += net
      ..smm += smm;
    para += brut;
    toplamSatis += net;
    return n;
  });

  /// Dünden kalan bozulabilir malın bir oranı bayatlar; değeri SMM'ye (fire) yazılır.
  double _mkBayat(Sube s, double oran) {
    if (oran <= 0) return 0;
    _stokEsitle(s);
    var deger = 0.0, adet = 0.0;
    for (final p in [...s.urunStok.partiler]) {
      if (p.gun >= bugun || !urunOmru(s.meslek, p.urun).bozulur) continue;
      final al = p.miktar * oran;
      if (al <= 1e-6) continue;
      p.miktar -= al;
      deger += al * p.maliyet;
      adet += al;
      s.istatistik.putIfAbsent(p.urun, UrunIstatistik.new).fire += al;
      if (p.miktar <= 1e-6) s.urunStok.partiler.remove(p);
    }
    if (adet > 0) {
      s.buAy.smm += deger;
      _subeStokGuncelle(s);
    }
    return adet;
  }

  // --- Satış akışına etkiler ---

  /// Arketip durumundan saniyelik satış akışının çarpanlarını hesaplar (günde bir ve kararda).
  void mkEtkiHesapla(Sube s) {
    s
      ..mkTalep = 1
      ..mkKapasite = 1
      ..mkFiyat = 1
      ..mkStokKapasite = 1
      ..mkMemnuniyet = 0;
    switch (mekanik(s)) {
      case final MarketDurumu d:
        s.mkStokKapasite = 1 + 0.25 * d.rafSeviye;
        if (d.kampanyaVar(bugun)) {
          s
            ..mkFiyat = 1 - d.kampanya
            ..mkTalep = 1 + 3 * d.kampanya;
        }
      case final RestoranDurumu d:
        s
          ..mkKapasite = restoranKapasiteOrani(d) * ihaleRestoranCarpani(s)
          ..mkTalep = d.bol ? 1.06 : 1
          ..mkMemnuniyet = d.bol ? 0.35 : 0;
      default:
        _mkEtki2(s);
    }
  }

  /// Arketipin alış fiyatına etkisi (kuyumcuda altın, döviz bürosunda kur).
  double mekanikAlisCarpani(Meslek m) => arketipi(m) == Arketip.kuyumcu ? 0.5 + 0.5 * kiymetliOrani(m) : 1.0;

  /// Altının (dövizin) enflasyondan arındırılmış göreli fiyatı (oyun başında 1).
  double kiymetliOrani(Meslek m) => borsa.fon(m.ad == 'Döviz bürosu' ? 'doviz' : 'altin').fiyat / max(1e-9, endeks);

  /// Kendi üretimi ya da otomatik ikmali olan dükkânda müdür tedarikçiden sipariş vermez.
  bool mkTedarikGerekmez(Sube s) => switch (s.mk) {
        final FirinDurumu d => d.hedef > 0 && d.ana >= d.hedef * firinRecetesi.ana,
        _ => _mkTedarikGerekmez2(s),
      };

  /// Mekaniklerin varlıkları (girdi, araç, arsa, has altın, hayvan...): şirket değerine girer.
  double get mekanikDegeri {
    var t = 0.0;
    for (final s in subeler) {
      if (s.mk != null) t += mkVarlikDegeri(s);
    }
    return t;
  }

  double mkVarlikDegeri(Sube s) => switch (s.mk) {
        final FirinDurumu d => d.girdiDegeri,
        _ => _mkVarlik2(s),
      };

  // --- Günlük ve aylık kancalar ---

  void _mekanikGunu() {
    for (final s in subeler) {
      final d = mekanik(s);
      final once = s.buAy.net;
      switch (d) {
        case final MarketDurumu x:
          _marketGunu(s, x);
        case final FirinDurumu x:
          _firinGunu(s, x);
        case final RestoranDurumu x:
          _restoranGunu(s, x);
        default:
          _mekanikGunu2(s, d);
      }
      // Tek seferlik teslimler (sipariş, tur, daire) tahmini oynatmasın diye yumuşatılmış ortalama.
      d.gunNet = d.gunNet * 0.8 + (s.buAy.net - once) * 0.2;
      mkEtkiHesapla(s);
    }
  }

  void _mekanikAyi() {
    for (final s in subeler) {
      if (s.mk != null) _mekanikAyi2(s, s.mk!);
    }
  }

  void _mekanikYukle() {
    for (final s in subeler) {
      mkEtkiHesapla(s);
    }
  }

  // --- Market ---

  double rafGenisletmeUcreti(Sube s) {
    final d = mekanik(s);
    final r = d is MarketDurumu ? d.rafSeviye : 0;
    return _bin(60000 * endeks * s.meslek.kademeBilgisi.maliyet * (r + 1));
  }

  /// Raf ve arka depo genişler: stok kapasitesi her seviyede %25 artar (en çok 3).
  bool rafGenislet(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! MarketDurumu || d.rafSeviye >= 3) return false;
    final u = rafGenisletmeUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.rafSeviye++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  /// Kampanyanın günlük afiş, broşür ve dijital duyuru gideri.
  double kampanyaGunlukGideri(Sube s) => (1500 * endeks * s.meslek.kademeBilgisi.gelir).roundToDouble();

  /// İndirim kampanyası: fiyat [oran] kadar düşer, müşteri 3 katı oranda artar; her gün gider yazılır.
  bool kampanyaBaslat(Sube s, double oran, int gun, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! MarketDurumu || d.kampanyaVar(bugun) || oran <= 0) return false;
    if (!_mkOde(s, kampanyaGunlukGideri(s), MkKalem.reklam, kdv: 0.2)) return false;
    d
      ..kampanya = oran.clamp(0.05, 0.3)
      ..kampanyaBitis = bugun + gun.clamp(1, 14);
    mkEtkiHesapla(s);
    if (!otomatik) _bildir();
    return true;
  }

  void kampanyaBitir(Sube s) {
    final d = mekanik(s);
    if (d is! MarketDurumu) return;
    d.kampanya = 0;
    mkEtkiHesapla(s);
    _bildir();
  }

  void _marketGunu(Sube s, MarketDurumu d) {
    const sepet = 2.5;
    d
      ..dunMusteri = dunkuSatis(s) / sepet
      ..dunKacan = kacanGunluk(s) / sepet;
    if (d.kampanyaVar(bugun)) {
      if (!_mkOde(s, kampanyaGunlukGideri(s), MkKalem.reklam, kdv: 0.2)) {
        d.kampanya = 0;
        _haber('🏷️', '${s.ad}: kampanya gideri ödenemedi, kampanya bitti.');
      }
    } else if (d.kampanya > 0) {
      d.kampanya = 0;
    }
    if (mkOtomatik(s) && !d.kampanyaVar(bugun)) {
      if (bayatVar(s)) {
        kampanyaBaslat(s, 0.2, 3, otomatik: true);
      } else if (s.stok > s.kapasite * 0.85 && stokSuresi(s) > gunSuresi * 4) {
        kampanyaBaslat(s, 0.1, 5, otomatik: true);
      }
    }
  }

  // --- Fırın (günlük üretim) ---

  double firinKapasitesi(Sube s) {
    final d = mekanik(s);
    return (tabanGunluk(s) * (0.6 + 0.4 * (d is FirinDurumu ? d.firin : 1))).floorToDouble();
  }

  /// Ana girdinin (0) ya da katkının (1) kg fiyatı (KDV hariç).
  double firinGirdiFiyati(int tur) => (tur == 0 ? firinFiyatlari.ana : firinFiyatlari.katki) * endeks * piyasa['Tarım ve hayvancılık']!;

  /// Bir birimin su ve enerji gideri (üretimde peşin ödenir, ürün maliyetine girer).
  double firinEnerjiBirim() => (firinFiyatlari.enerji + firinRecetesi.su * firinFiyatlari.su) * endeks;

  double uretimBirimMaliyeti(Sube s) {
    final d = mekanik(s);
    if (d is! FirinDurumu) return 0;
    final ana = d.anaMaliyet > 0 ? d.anaMaliyet : firinGirdiFiyati(0);
    final katki = d.katkiMaliyet > 0 ? d.katkiMaliyet : firinGirdiFiyati(1);
    return firinRecetesi.ana * ana + firinRecetesi.katki * katki + firinEnerjiBirim();
  }

  bool girdiAl(Sube s, double anaKg, double katkiKg, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! FirinDurumu || anaKg < 0 || katkiKg < 0 || anaKg + katkiKg <= 0) return false;
    final a = anaKg * firinGirdiFiyati(0), k = katkiKg * firinGirdiFiyati(1);
    if (!_mkVarlikAl(a + k, kdv: 0.01)) return false;
    if (anaKg > 0) {
      d.anaMaliyet = (d.ana * d.anaMaliyet + a) / (d.ana + anaKg);
      d.ana += anaKg;
    }
    if (katkiKg > 0) {
      d.katkiMaliyet = (d.katki * d.katkiMaliyet + k) / (d.katki + katkiKg);
      d.katki += katkiKg;
    }
    if (!otomatik) _bildir();
    return true;
  }

  void uretimHedefi(Sube s, double hedef) {
    final d = mekanik(s);
    if (d is! FirinDurumu) return;
    d.hedef = hedef.clamp(0.0, firinKapasitesi(s)).roundToDouble();
    _bildir();
  }

  double firinYukseltmeUcreti(Sube s) {
    final d = mekanik(s);
    return _bin(120000 * endeks * s.meslek.kademeBilgisi.maliyet * (d is FirinDurumu ? d.firin : 1));
  }

  bool firinYukselt(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! FirinDurumu || d.firin >= 4) return false;
    final u = firinYukseltmeUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.firin++;
    _bildir();
    return true;
  });

  /// Satılmayan dünkü malın bayatlayan oranı.
  double bayatOrani(String meslek) => const {'Fırın': 0.4, 'Simitçi': 0.4, 'Pastane': 0.15}[meslek] ?? 0.03;

  void _firinGunu(Sube s, FirinDurumu d) {
    d
      ..dunUretim = 0
      ..dunFire = 0;
    if (mkOtomatik(s)) {
      final satis = dunkuSatis(s);
      if (satis > 0) d.hedef = min(firinKapasitesi(s), (satis * 1.05).roundToDouble());
      if (d.hedef > 0 && d.ana < d.hedef * firinRecetesi.ana * 2) {
        girdiAl(s, max(0.0, d.hedef * firinRecetesi.ana * 5 - d.ana), max(0.0, d.hedef * firinRecetesi.katki * 5 - d.katki), otomatik: true);
      }
    }
    if (d.hedef <= 0) return;
    d.dunFire = _mkBayat(s, bayatOrani(s.meslekAdi));
    final enerji = firinEnerjiBirim();
    final sinir = [
      d.hedef,
      firinKapasitesi(s),
      d.ana / firinRecetesi.ana,
      d.katki / firinRecetesi.katki,
      mkBosYer(s),
      if (enerji > 0) para / enerji,
    ];
    final p = (sinir.reduce(min) + 1e-9).floorToDouble();
    if (p < 1) return;
    final birim = uretimBirimMaliyeti(s);
    para -= p * enerji;
    d
      ..ana = max(0.0, d.ana - p * firinRecetesi.ana)
      ..katki = max(0.0, d.katki - p * firinRecetesi.katki);
    d.dunUretim = _mkStogaKoy(s, p, birim);
  }

  // --- Restoran ---

  /// Masa ve mutfağın (aşçı + sahibi) birlikte verdiği kapasite oranı.
  double restoranKapasiteOrani(RestoranDurumu d) => min(d.masa / RestoranDurumu.varsayilanMasa, (d.asci + 1) / 2);
  int enFazlaMasa(Sube s) => RestoranDurumu.varsayilanMasa + 4 * s.seviye;
  int enFazlaAsci(Sube s) => 1 + 2 * s.seviye;
  double masaUcreti(Sube s) => _bin(30000 * endeks * s.meslek.kademeBilgisi.maliyet);
  double asciMaasi() => (40000 * endeks).roundToDouble();

  bool masaEkle(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! RestoranDurumu || d.masa >= enFazlaMasa(s)) return false;
    final u = masaUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.masa++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  bool asciAl(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! RestoranDurumu || d.asci >= enFazlaAsci(s) || para < asciMaasi()) return false;
    d.asci++;
    mkEtkiHesapla(s);
    if (!otomatik) _bildir();
    return true;
  }

  bool asciCikar(Sube s) {
    final d = mekanik(s);
    if (d is! RestoranDurumu || d.asci <= 1) return false;
    d.asci--;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  }

  void porsiyonAyarla(Sube s, bool bol) {
    final d = mekanik(s);
    if (d is! RestoranDurumu) return;
    d
      ..bol = bol
      ..smmIz = s.buAy.smm;
    mkEtkiHesapla(s);
    _bildir();
  }

  /// Bir menü çeşidinin tarif maliyeti (porsiyon dahil, KDV hariç) ve satış fiyatı.
  (double, double) tarifMaliyeti(Sube s, int urun) {
    final d = mekanik(s);
    final c = urunStokMaliyeti(s, urun) * (d is RestoranDurumu && d.bol ? 1.2 : 1);
    return (c, urunFiyati(s, urun) / (1 + s.meslek.sektor.kdv));
  }

  void _restoranGunu(Sube s, RestoranDurumu d) {
    const kisi = 1.6;
    d
      ..dunMusteri = dunkuSatis(s) / kisi
      ..dunKacan = kacanGunluk(s) / kisi;
    for (var i = 1; i < d.asci; i++) {
      if (!_mkMaas(s, asciMaasi() / 30)) {
        d.asci = i;
        _haber('👨‍🍳', '${s.ad}: maaşı ödenemeyen aşçı ayrıldı.');
        break;
      }
    }
    final smm = s.buAy.smm;
    final fark = smm >= d.smmIz ? smm - d.smmIz : smm;
    if (d.bol && fark > 0 && !_mkOde(s, fark * 0.2, MkKalem.smm)) d.bol = false;
    d.smmIz = s.buAy.smm;
    if (mkOtomatik(s) && d.dunKacan > d.dunMusteri * 0.1) {
      if (d.masa / RestoranDurumu.varsayilanMasa > (d.asci + 1) / 2) {
        asciAl(s, otomatik: true);
      } else if (d.masa < enFazlaMasa(s) && para > masaUcreti(s) * 4) {
        final u = masaUcreti(s);
        if (_ode(u)) {
          s.yatirim += u;
          d.masa++;
        }
      }
    }
  }
}
