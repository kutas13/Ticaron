// Mesleklere özel oynanış (G04): kapasite ve müşteri akışı arketipleri (konaklama, randevu,
// akaryakıt, e-ticaret, üyelik) ve kalan arketiplerin dağıtıcısı. Oyun sınıfının parçası.
part of 'game.dart';

extension MeslekMekanigi2 on Oyun {
  // --- Dağıtıcılar (jobs_ops.dart çekirdeğinden çağrılır) ---

  void _mkEtki2(Sube s) {
    switch (mekanik(s)) {
      case final KonaklamaDurumu d:
        s.mkKapasite = max(0, d.birim - d.rezervasyon(bugun)) / d.varsayilan;
      case final KuyumcuDurumu d:
        s
          ..mkFiyat = mekanikAlisCarpani(s.meslek)
          ..mkTalep = 1 + 0.06 * d.cesit;
      case final AkaryakitDurumu d:
        s
          ..mkStokKapasite = 1 + 0.5 * d.tank
          ..mkKapasite = d.pompa / 2
          ..mkTalep = d.yogunluk;
      case final RandevuDurumu d:
        final y = d.ortYetenek;
        s
          ..mkKapasite = d.uzmanlar.fold(0.0, (t, u) => t + uzmanGucu(u)) / uzmanGucu(3)
          ..mkMemnuniyet = 0.3 * (y - 3)
          ..mkTalep = (1 + 0.05 * (y - 3)) * (d.sistem ? 1.08 : 1);
      default:
        break;
    }
  }

  bool _mkTedarikGerekmez2(Sube s) => switch (s.mk) {
        AkaryakitDurumu() => mkOtomatik(s),
        final KuyumcuDurumu d => mkOtomatik(s) && d.has >= birimGram(s.meslek) * tabanGunluk(s),
        _ => false,
      };

  double _mkVarlik2(Sube s) => switch (s.mk) {
        final KuyumcuDurumu d => d.has * kiymetliFiyati(s.meslek) * (1 - kiymetliMakas),
        _ => _mkVarlik3(s),
      };

  void _mekanikGunu2(Sube s, MeslekDurumu d) {
    switch (d) {
      case final KonaklamaDurumu x:
        _konaklamaGunu(s, x);
      case final RandevuDurumu x:
        _randevuGunu(s, x);
      case final AkaryakitDurumu x:
        _akaryakitGunu(s, x);
      case final EticaretDurumu x:
        _eticaretGunu(s, x);
      case final UyelikDurumu x:
        _uyelikGunu(s, x);
      default:
        _mekanikGunu3(s, d);
    }
  }

  void _mekanikAyi2(Sube s, MeslekDurumu d) => _mekanikAyi3(s, d);

  // --- Konaklama ve rezervasyon ---

  /// Bir birimin (oda, koltuk, saha) günlük satış birimi karşılığı.
  double birimBasina(Sube s) => tabanGunluk(s) / konaklamaBirimi(s.meslekAdi).$2;
  int enFazlaBirim(Sube s) => konaklamaBirimi(s.meslekAdi).$2 * (1 + s.seviye);
  double birimUcreti(Sube s) => _bin(konaklamaBirimi(s.meslekAdi).$3 * endeks);

  bool birimEkle(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! KonaklamaDurumu || d.birim >= enFazlaBirim(s)) return false;
    final u = birimUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.birim++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  /// Grup rezervasyonunun toplam brüt tutarı (KDV dahil).
  double grupTutari(Sube s, GrupTalebi t) => t.adet * t.gece * birimBasina(s) * satisFiyati(s) * t.oran;

  /// Bugünkü fiyat ve sezonla beklenen doluluk (grup + bireysel, 0-1).
  double dolulukTahmini(Sube s) {
    final d = mekanik(s);
    if (d is! KonaklamaDurumu || d.birim <= 0) return 0;
    final bb = birimBasina(s);
    final bireysel = min(talep(s), s.hizmetKapasitesi) * gunSuresi;
    return ((bireysel + d.rezervasyon(bugun) * bb) / (d.birim * bb)).clamp(0.0, 1.0);
  }

  /// Grup talebini kabul eder; kapasite herhangi bir gecede aşılıyorsa reddedilir (false).
  bool grupKabul(Sube s, GrupTalebi t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! KonaklamaDurumu || !d.talepler.contains(t) || t.sonGun < bugun) return false;
    d.kaydir(bugun);
    if (!d.sigar(t)) return false;
    final gecelik = grupTutari(s, t) / t.gece;
    for (var g = t.gun; g < t.gun + t.gece; g++) {
      final i = g - d.rezBas;
      d.rez[i] += t.adet;
      d.rezGelir[i] += gecelik;
    }
    d
      ..talepler.remove(t)
      ..grupSayisi += 1;
    mkEtkiHesapla(s);
    if (!otomatik) _bildir();
    return true;
  }

  void grupReddet(Sube s, GrupTalebi t) {
    final d = mekanik(s);
    if (d is! KonaklamaDurumu) return;
    d.talepler.remove(t);
    _bildir();
  }

  static const _tekGeceIsler = {'Düğün salonu', 'Sinema', 'Halı saha', 'Oyun salonu', 'İnternet kafe'};

  void _konaklamaGunu(Sube s, KonaklamaDurumu d) {
    final bb = birimBasina(s);
    final dunGrup = d.rezBas == bugun - 1 ? d.rez[0] : 0;
    d.dunDoluluk = d.birim <= 0 ? 0 : ((dunkuSatis(s) + dunGrup * bb) / (d.birim * bb)).clamp(0.0, 1.0);
    d.kaydir(bugun);
    // Bugün gelen grup: geliri yazılır, tükettiği mal raftan düşer; yetmeyeni o gün nakit alınır.
    final brut = d.rezGelir[0];
    if (brut > 0 && d.rez[0] > 0) {
      final net = brut / (1 + s.meslek.sektor.kdv);
      final birimler = d.rez[0] * bb;
      final stoktan = min(birimler, satilabilir(s));
      var smm = stoktan > 1e-6 ? _urunSat(s, stoktan, net * stoktan / birimler) : 0.0;
      final eksik = max(0.0, birimler - stoktan) * tahminiMaliyet(s);
      smm += eksik;
      kdvHesaplanan += brut - net;
      para += brut - eksik;
      toplamSatis += net;
      s.buAy
        ..gelir += net
        ..smm += smm;
    }
    d.talepler.removeWhere((t) => t.sonGun < bugun || t.gun <= bugun);
    final sezon = mevsimCarpani(s.meslek, s.plaka, tarih.mevsim);
    if (d.talepler.length < 3 && _mkR.nextDouble() < 0.3 * sezon) {
      final adet = max(1, (d.birim * (0.2 + 0.4 * _mkR.nextDouble())).round());
      final gece = _tekGeceIsler.contains(s.meslekAdi) ? 1 : 1 + _mkR.nextInt(4);
      d.talepler.add(GrupTalebi(bugun + 2 + _mkR.nextInt(18), adet, gece, 0.7 + 0.25 * _mkR.nextDouble(), bugun + 3));
    }
    if (mkOtomatik(s)) {
      for (final t in [...d.talepler]) {
        if (d.sigar(t) && (t.oran >= 0.85 || (sezon < 1 && t.oran >= 0.75))) grupKabul(s, t, otomatik: true);
      }
    }
  }

  // --- Randevu ve uzman kadrosu ---

  /// Bir uzmanın günlük randevu gücü (yetenek 3 = 1,2).
  double uzmanGucu(double y) => 0.6 + 0.2 * y;
  double uzmanMaasi(double y) => (30000 * endeks * uzmanGucu(y)).roundToDouble();
  int enFazlaUzman(Sube s) => 1 + 2 * s.seviye;
  double egitimUcreti(double y) => _bin(12000 * endeks * y);
  double randevuSistemiUcreti() => (2500 * endeks).roundToDouble();

  /// Günde verilebilecek randevu (satış birimi).
  double randevuKapasitesi(Sube s) => s.hizmetKapasitesi * gunSuresi;

  bool uzmanAl(Sube s, int aday, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! RandevuDurumu || aday < 0 || aday >= d.adaylar.length || d.uzmanlar.length >= enFazlaUzman(s)) return false;
    if (para < uzmanMaasi(d.adaylar[aday])) return false;
    d.uzmanlar.add(d.adaylar.removeAt(aday));
    mkEtkiHesapla(s);
    if (!otomatik) _bildir();
    return true;
  }

  bool uzmanCikar(Sube s, int i) {
    final d = mekanik(s);
    if (d is! RandevuDurumu || i <= 0 || i >= d.uzmanlar.length) return false;
    d.uzmanlar.removeAt(i);
    mkEtkiHesapla(s);
    _bildir();
    return true;
  }

  /// Eğitim: uzmanın yeteneği yarım puan artar (en çok 5); gider personel giderine yazılır.
  bool uzmanEgit(Sube s, int i) {
    final d = mekanik(s);
    if (d is! RandevuDurumu || i < 0 || i >= d.uzmanlar.length || d.uzmanlar[i] >= 5) return false;
    if (!_mkOde(s, egitimUcreti(d.uzmanlar[i]), MkKalem.maas)) return false;
    d.uzmanlar[i] = min(5.0, d.uzmanlar[i] + 0.5);
    mkEtkiHesapla(s);
    _bildir();
    return true;
  }

  void randevuSistemi(Sube s, bool acik) {
    final d = mekanik(s);
    if (d is! RandevuDurumu) return;
    d.sistem = acik;
    mkEtkiHesapla(s);
    _bildir();
  }

  void _randevuGunu(Sube s, RandevuDurumu d) {
    d
      ..dunRandevu = dunkuSatis(s)
      ..dunKacan = kacanGunluk(s);
    if (bugun - d.adayGunu >= 5 || d.adaylar.isEmpty) {
      d
        ..adayGunu = bugun
        ..adaylar.clear();
      for (var i = 0; i < 3; i++) {
        d.adaylar.add(((1.5 + 3 * _mkR.nextDouble()) * 2).round() / 2);
      }
    }
    for (var i = 1; i < d.uzmanlar.length; i++) {
      if (!_mkMaas(s, uzmanMaasi(d.uzmanlar[i]) / 30)) {
        d.uzmanlar.removeRange(i, d.uzmanlar.length);
        _haber('✂️', '${s.ad}: maaşı ödenemeyen ${uzmanAdi(s.meslekAdi)} ayrıldı.');
        break;
      }
    }
    if (d.sistem && !_mkOde(s, randevuSistemiUcreti() / 30, MkKalem.fatura, kdv: 0.2)) d.sistem = false;
    if (mkOtomatik(s) && d.dunKacan > d.dunRandevu * 0.15 && d.adaylar.isNotEmpty) {
      var en = 0;
      for (var i = 1; i < d.adaylar.length; i++) {
        if (d.adaylar[i] > d.adaylar[en]) en = i;
      }
      if (para > uzmanMaasi(d.adaylar[en]) * 3) uzmanAl(s, en, otomatik: true);
    }
  }

  // --- Akaryakıt ---

  double litreFiyati(Sube s) => satisFiyati(s) / litreBirim(s.meslekAdi);

  /// Rafineriden (dolum tesisinden) doğrudan alımın birim maliyeti: toptancıdan %5 ucuz, nakliye dahil.
  double tankerBirimMaliyeti(Sube s) => piyasaAlis(s.meslek) * bolgeCarpani(s.meslek, s.plaka) * 0.95;
  double tankerMaliyeti(Sube s) => tankerBirim(s.meslekAdi) * tankerBirimMaliyeti(s);
  List<int> _yakitlar(Sube s) {
    final l = s.meslekAdi == 'Akaryakıt istasyonu' ? s.raftakiler.where((i) => i <= 2).toList() : s.raftakiler;
    return l.isEmpty ? s.raftakiler : l;
  }

  /// Tanker siparişi: yarısı bile sığmıyorsa verilmez.
  bool tankerAl(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! AkaryakitDurumu) return false;
    final n = min(tankerBirim(s.meslekAdi), mkBosYer(s)).floorToDouble();
    if (n < tankerBirim(s.meslekAdi) * 0.5) return false;
    final birim = tankerBirimMaliyeti(s);
    if (!_mkVarlikAl(n * birim, kdv: s.meslek.sektor.kdv)) return false;
    _mkStogaKoy(s, n, birim, urunler: _yakitlar(s), arz: false);
    siparisSayisi++;
    if (!otomatik) _bildir();
    return true;
  }

  int enFazlaPompa(Sube s) => 2 + 2 * s.seviye;
  double pompaUcreti(Sube s) => _bin(350000 * endeks);
  double tankUcreti(Sube s) {
    final d = mekanik(s);
    return _bin(500000 * endeks * ((d is AkaryakitDurumu ? d.tank : 0) + 1));
  }

  bool pompaEkle(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! AkaryakitDurumu || d.pompa >= enFazlaPompa(s)) return false;
    final u = pompaUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.pompa++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  bool tankBuyut(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! AkaryakitDurumu || d.tank >= 3) return false;
    final u = tankUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.tank++;
    mkEtkiHesapla(s);
    _bildir();
    return true;
  });

  void _akaryakitGunu(Sube s, AkaryakitDurumu d) {
    d.dunArac = dunkuSatis(s) * litreBirim(s.meslekAdi) / (s.meslekAdi == 'Tüpçü' ? 12 : 40);
    final haftaSonu = bugun % 7 >= 5;
    final tatil = olaylar.any((o) => o.id == 'yilbasi' || o.id == 'ramazanBayrami' || o.id == 'kurban');
    final zam = olaylar.any((o) => o.id == 'akaryakit');
    d.yogunluk = ((haftaSonu ? 1.15 : 1.0) * (tatil ? 1.2 : 1.0) * (zam ? 0.92 : 1.0) * (0.93 + 0.14 * _mkR.nextDouble())).clamp(0.5, 1.6);
    if (mkOtomatik(s)) {
      // Satış günde tankerden çok fazlaysa tek tanker yetmez: stok %70'e dolana kadar tanker al.
      for (var k = 0; k < 120 && s.stok + yoldaSube(s) < s.kapasite * 0.7; k++) {
        if (!tankerAl(s, otomatik: true)) break;
      }
    }
  }

  // --- E-ticaret ---

  static const pazaryeriKomisyonu = 0.15;

  Set<int> listelenen(Sube s) {
    final d = mekanik(s);
    return d is EticaretDurumu ? d.liste.intersection(s.raftakiler.toSet()) : <int>{};
  }

  double eReklamGideri(Sube s, int seviye) => (seviye * 0.04 * tabanGunluk(s) * tabanNetFiyat(s)).roundToDouble();
  double kargoUcreti(bool hizli) => ((hizli ? 110 : 70) * endeks).roundToDouble();

  /// Günlük online sipariş isteği (satış birimi): listeleme, reklam, fiyat, puan ve kargo hızına bağlı.
  double onlineTalep(Sube s) {
    final d = mekanik(s);
    final l = listelenen(s);
    if (d is! EticaretDurumu || !d.acik || l.isEmpty) return 0;
    final istekOrt = l.fold(0.0, (t, i) => t + urunIstek(s, i)) / l.length;
    return tabanGunluk(s) * 0.3 * (0.5 + 0.5 * min(1.0, l.length / 3)) * (1 + 0.45 * d.reklam) * istekOrt * (0.75 + 0.1 * s.memnuniyet) * (d.hizliKargo ? 1.1 : 1);
  }

  void onlineAc(Sube s, bool acik) {
    final d = mekanik(s);
    if (d is! EticaretDurumu) return;
    d.acik = acik;
    if (acik && listelenen(s).isEmpty) d.liste.addAll(s.raftakiler);
    _bildir();
  }

  /// Ürünü online listeler ya da listeden kaldırır (yalnızca raftaki ürünler).
  void listele(Sube s, int urun) {
    final d = mekanik(s);
    if (d is! EticaretDurumu || !s.raftakiler.contains(urun)) return;
    if (!d.liste.remove(urun)) d.liste.add(urun);
    _bildir();
  }

  void eReklamAyarla(Sube s, int seviye) {
    final d = mekanik(s);
    if (d is! EticaretDurumu) return;
    d.reklam = seviye.clamp(0, 3);
    _bildir();
  }

  void kargoAyarla(Sube s, bool hizli) {
    final d = mekanik(s);
    if (d is! EticaretDurumu) return;
    d.hizliKargo = hizli;
    _bildir();
  }

  void _eticaretGunu(Sube s, EticaretDurumu d) {
    d
      ..dunSiparis = 0
      ..dunIade = 0
      ..dunCiro = 0;
    if (!d.acik) return;
    if (d.reklam > 0 && !_mkOde(s, eReklamGideri(s, d.reklam), MkKalem.reklam, kdv: 0.2)) d.reklam = 0;
    final l = listelenen(s);
    if (l.isEmpty) return;
    final gelirOnce = s.buAy.gelir, smmOnce = s.buAy.smm;
    final satilan = _mkStokSat(s, onlineTalep(s) * (0.85 + 0.3 * _mkR.nextDouble()), izinli: l);
    if (satilan > 1e-6) {
      final ciro = s.buAy.gelir - gelirOnce;
      final birimMal = (s.buAy.smm - smmOnce) / satilan;
      const sepet = 1.5;
      final siparis = satilan / sepet;
      _mkOde(s, ciro * pazaryeriKomisyonu + siparis * kargoUcreti(d.hizliKargo), MkKalem.fatura, kdv: 0.2);
      // İade: ücret geri ödenir; malın %90'ı rafa döner, %10'u hasarlı (fire olarak SMM'de kalır).
      final oran = d.hizliKargo ? 0.06 : 0.08;
      final iadeNet = ciro * oran, kdv = s.meslek.sektor.kdv;
      if (iadeNet > 0 && para >= iadeNet * (1 + kdv)) {
        para -= iadeNet * (1 + kdv);
        kdvHesaplanan = max(0.0, kdvHesaplanan - iadeNet * kdv);
        toplamSatis -= iadeNet;
        s.buAy.gelir -= iadeNet;
        final geri = _mkStogaKoy(s, satilan * oran * 0.9, birimMal, urunler: l.toList(), arz: false);
        s.buAy.smm -= geri * birimMal;
        d.dunIade = satilan * oran / sepet;
        d.dunCiro = ciro - iadeNet;
      } else {
        d.dunCiro = ciro;
      }
      d.dunSiparis = siparis;
    }
    if (mkOtomatik(s)) {
      if (s.stok > s.kapasite * 0.7 && d.reklam < 3) d.reklam++;
      if (s.stok < s.kapasite * 0.25 && d.reklam > 0) d.reklam--;
    }
  }

  // --- Üyelik ve kayıt ---

  int uyeKontenjani(Sube s) {
    final d = mekanik(s);
    final e = d is UyelikDurumu ? d.egitmen : 1;
    return (e * uyelikBilgisi(s.meslekAdi).$1 * (1 + 0.25 * (s.seviye - 1))).floor();
  }

  /// Üye başına aylık ücret (KDV hariç).
  double aidatTL(Sube s) {
    final d = mekanik(s);
    return uyelikBilgisi(s.meslekAdi).$2 * endeks * (d is UyelikDurumu ? d.aidat : 1);
  }

  double egitmenMaasi() => (32000 * endeks).roundToDouble();
  int enFazlaEgitmen(Sube s) => 1 + 3 * s.seviye;

  double gunlukKayitTahmini(Sube s) {
    final d = mekanik(s);
    final a = d is UyelikDurumu ? d.aidat : 1.0;
    return uyeKontenjani(s) * 0.02 * kayitDonemi(s.meslekAdi, tarih.ay) * ilTalebi(s) * istek(a) * (0.75 + 0.1 * s.memnuniyet);
  }

  double gunlukAyrilmaOrani(Sube s) {
    final d = mekanik(s);
    final a = d is UyelikDurumu ? d.aidat : 1.0;
    final egitim = s.meslek.sektor.ad == 'Eğitim';
    return 0.012 + 0.02 * max(0.0, a - 1) + (s.memnuniyet < 3 ? 0.01 : 0) + (egitim && tarih.ay == 6 ? 0.03 : 0);
  }

  bool egitmenAl(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! UyelikDurumu || d.egitmen >= enFazlaEgitmen(s) || para < egitmenMaasi()) return false;
    d.egitmen++;
    if (!otomatik) _bildir();
    return true;
  }

  bool egitmenCikar(Sube s) {
    final d = mekanik(s);
    if (d is! UyelikDurumu || d.egitmen <= 1) return false;
    d.egitmen--;
    d.uye = min(d.uye, uyeKontenjani(s).toDouble());
    _bildir();
    return true;
  }

  void aidatAyarla(Sube s, double c) {
    final d = mekanik(s);
    if (d is! UyelikDurumu) return;
    d.aidat = c.clamp(0.6, 1.8);
    _bildir();
  }

  void _uyelikGunu(Sube s, UyelikDurumu d) {
    for (var i = 1; i < d.egitmen; i++) {
      if (!_mkMaas(s, egitmenMaasi() / 30)) {
        d.egitmen = i;
        _haber('🎓', '${s.ad}: maaşı ödenemeyen eğitmen ayrıldı.');
        break;
      }
    }
    final k = uyeKontenjani(s).toDouble();
    final yeni = min(max(0.0, k - d.uye), gunlukKayitTahmini(s) * (0.8 + 0.4 * _mkR.nextDouble()));
    final ayrilan = d.uye * gunlukAyrilmaOrani(s);
    d
      ..uye = (d.uye + yeni - ayrilan).clamp(0.0, k)
      ..dunKayit = yeni
      ..dunAyrilan = ayrilan;
    final net = d.uye * aidatTL(s) / 30;
    if (net > 0) {
      _mkGelir(s, net);
      // Sigortada hasar ödemesi, diğerlerinde ders malzemesi.
      final gider = s.meslekAdi == 'Sigortacı' ? net * 0.55 * (0.5 + _mkR.nextDouble()) : net * 0.06;
      _mkOde(s, gider, MkKalem.smm);
    }
    if (mkOtomatik(s) && d.uye > k * 0.9 && para > egitmenMaasi() * 3) egitmenAl(s, otomatik: true);
  }
}
