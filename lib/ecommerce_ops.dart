// G16: E-ticaret, oyun tarafı (Oyun sınıfının parçası).
//
// * Satış yalnız DEPO stoğundan yapılır (G02 gerçek stok: ticaretMalAyir ile partiden düşer); dükkân rafı kullanılmaz,
//   böylece dükkân satışıyla çifte sayım olmaz. İade edilen malın %85'i aynı depoya döner, %15'i hasarlıdır (SMM).
// * Gelir/gider merkezi muhasebeye TEK yerden akar (merkez AyHesabi, para, KDV, toplamSatis; nakit defteri kalemi
//   'eticaret'): gelir = net satış + müşteriden alınan kargo; SMM = satılan malın maliyeti + kargo; fatura = komisyon,
//   sanal pos, kargo anlaşması; reklam = günlük bütçe. Para yetmezse gider yetene kadar ödenir, para eksiye düşmez.
// * Talep: G06 il ağırlığı x teslim süresi etkisi x fiyat isteği x mevsim x kanal x marka (G12 bilinirlik/itibar) x
//   reklam x müşteri puanı x G17 talep şoku. Sipariş adetleri kesir artığıyla tutulur; günlük akış çevrimdışıyla aynı.
part of 'game.dart';

class EAday {
  final String mal;
  final double stok, maliyet;
  const EAday(this.mal, this.stok, this.maliyet);
  String get ad => malAdi(mal);
}

extension EticaretOps on Oyun {
  /// Kademeli açılış: 2 Mn değer ve en az bir depo (ya da zaten açık/işi olan).
  bool get eticaretAcik => eMagaza.acik || eMagaza.toplamSiparis > 0 || (enYuksekDeger >= eticaretAcilisDegeri && depolar.isNotEmpty);

  double get eKurulumUcreti => (60000 * endeks).roundToDouble();

  void eTanit() {
    eMagaza.tanitildi = true;
    _bildir();
  }

  /// Depolardaki satılabilir ürünler (mal kimliği, toplam adet, ortalama maliyet), değere göre.
  List<EAday> eAdaylar() {
    final m = <String, (double, double)>{};
    for (final d in depolar) {
      _depoEsitle(d);
      for (final e in d.urunStok.entries) {
        for (final p in e.value.partiler) {
          final id = '${e.key}:${p.urun}';
          if (p.miktar < 1e-9 || malUrunu(id) == null) continue;
          final o = m[id] ?? (0.0, 0.0);
          m[id] = (o.$1 + p.miktar, o.$2 + p.miktar * p.maliyet);
        }
      }
    }
    final l = [for (final e in m.entries) EAday(e.key, e.value.$1, e.value.$2 / max(1e-9, e.value.$1))];
    l.sort((a, b) => (b.stok * b.maliyet).compareTo(a.stok * a.maliyet));
    return l;
  }

  /// Perakende referans fiyat (KDV dahil, G01 piyasasıyla).
  double ePerakende(String mal) {
    final u = malUrunu(mal);
    if (u == null) return 0;
    return urunleri(u.$1)[u.$2].fiyat * endeks * pazarCarpani(u.$1, u.$2);
  }

  double eFiyat(String mal) => ePerakende(mal) * (eMagaza.urunler[mal] ?? 1.0);

  /// Bir depoda satılabilir adet (kalite partilerinin tam sayı toplamı).
  double _eMevcut(Depo d, String mal) {
    final u = malUrunu(mal);
    final st = u == null ? null : d.urunStok[u.$1.ad];
    if (u == null || st == null) return 0;
    var t = 0.0;
    for (final k in const [0, 1, 2]) {
      t += st.partiler.where((p) => p.urun == u.$2 && p.kalite == k).fold(0.0, (a, p) => a + p.miktar).floorToDouble();
    }
    return t;
  }

  /// Depodan en çok [adet] birim alır (standart, premium, ekonomik sırasıyla); (alınan, toplam maliyet).
  (double, double) _eStokAl(Depo d, String mal, double adet) {
    var kalan = adet.floorToDouble(), alinan = 0.0, maliyet = 0.0;
    final u = malUrunu(mal);
    final st = u == null ? null : d.urunStok[u.$1.ad];
    if (u == null || st == null) return (0, 0);
    for (final k in const [1, 2, 0]) {
      if (kalan < 1) break;
      final var0 = st.partiler.where((p) => p.urun == u.$2 && p.kalite == k).fold(0.0, (a, p) => a + p.miktar).floorToDouble();
      final x = min(kalan, var0);
      if (x < 1) continue;
      final r = ticaretMalAyir('d${d.plaka}', mal, k, x);
      if (r == null) continue;
      alinan += r.$1;
      maliyet += r.$1 * r.$2;
      kalan -= r.$1;
    }
    return (alinan, maliyet);
  }

  /// Gider ödemesi (KDV %20 eklenir); kasa yetmezse yetene kadar. Ödenen net tutarı döndürür.
  double _eOde(double net, String alan) {
    if (net <= 0 || para <= 0) return 0;
    final x = net * min(1.0, para / (net * 1.2));
    if (x <= 0) return 0;
    para -= x * 1.2;
    kdvIndirilecek += x * 0.2;
    if (alan == 'reklam') {
      merkez.last.reklam += x;
    } else if (alan == 'smm') {
      merkez.last.smm += x;
    } else {
      merkez.last.fatura += x;
    }
    return x;
  }

  // --- Ayarlar ---

  bool eMagazaAc() => _kalemle('eticaret', () {
    if (eMagaza.acik || !eticaretAcik) return false;
    final u = eKurulumUcreti;
    if (!_odeNakit(u)) return false;
    merkez.last.fatura += u;
    eMagaza.acik = true;
    eMagaza.sonGun = bugun;
    for (final a in eAdaylar().take(6)) {
      eMagaza.urunler[a.mal] = 1.0;
    }
    _haber('🛒', 'İnternet mağazası açıldı: 81 ile satış başladı. Depo stoğun yeterli olsun.');
    _bildir();
    return true;
  });

  /// Ürünü listeler ya da kaldırır; sınır [eUrunSiniri].
  bool eUrunListele(String mal, bool liste) {
    if (malUrunu(mal) == null) return false;
    if (liste) {
      if (!eMagaza.urunler.containsKey(mal) && eMagaza.urunler.length >= eUrunSiniri) return false;
      eMagaza.urunler.putIfAbsent(mal, () => 1.0);
    } else {
      eMagaza.urunler.remove(mal);
      eMagaza.artik.remove(mal);
      eMagaza.artik.remove('i|$mal');
    }
    _bildir();
    return true;
  }

  void eFiyatAyarla(String mal, double carpan) {
    if (!eMagaza.urunler.containsKey(mal)) return;
    eMagaza.urunler[mal] = carpan.clamp(0.7, 1.5).toDouble();
    _bildir();
  }

  void eKargoSec(String id) {
    eMagaza.kargo = kargoBul(id).id;
    _bildir();
  }

  void eAnlasmaDegistir(String id) {
    if (!kargoFirmalari.any((k) => k.id == id)) return;
    if (!eMagaza.anlasmalar.remove(id)) eMagaza.anlasmalar.add(id);
    _bildir();
  }

  void eKanalAyarla({bool? kendiSite, bool? pazaryeri}) {
    final e = eMagaza;
    final ks = kendiSite ?? e.kendiSite, pz = pazaryeri ?? e.pazaryeri;
    if (!ks && !pz) return;
    e
      ..kendiSite = ks
      ..pazaryeri = pz;
    _bildir();
  }

  void eMReklamAyarla(double gunluk) {
    eMagaza.reklam = max(0.0, (gunluk / 100).roundToDouble() * 100);
    _bildir();
  }

  void eSecenekler({bool? ucretsizKargo, bool? kolayIade}) {
    if (ucretsizKargo != null) eMagaza.ucretsizKargo = ucretsizKargo;
    if (kolayIade != null) eMagaza.kolayIade = kolayIade;
    _bildir();
  }

  /// Önerilen günlük reklam bütçesi (azalan getirinin ortası).
  double get eOnerilenReklam => (2500 * endeks / 100).roundToDouble() * 100;

  /// Bir ilin mağazaya göre teslim süresi ve kargo ücreti: (gün, ücret, depo); stoklu depo yoksa null.
  (int, double, Depo)? eIlTeslimi(int plaka, String mal) {
    final firma = kargoBul(eMagaza.kargo);
    final an = eMagaza.anlasmalar.contains(firma.id);
    Depo? en;
    var enKm = double.infinity;
    for (final d in depolar) {
      if (_eMevcut(d, mal) < 1) continue;
      final km = ilMesafesi(d.plaka, plaka);
      if (km < enKm) {
        enKm = km;
        en = d;
      }
    }
    if (en == null) return null;
    return (teslimGunu(enKm, firma, ek: eGecikmeEki), kargoUcretiHesapla(enKm, firma, endeks, anlasma: an), en);
  }

  double get eGecikmeEki => eMagaza.gecikmeBitis > bugun ? eMagaza.gecikmeEk : 0.0;

  // --- Günlük akış ---

  void _eticaretGunu() {
    final e = eMagaza;
    if (!e.acik || e.sonGun == bugun) return;
    e.sonGun = bugun;
    e
      ..dunSiparis = 0
      ..dunIade = 0
      ..dunKacan = 0
      ..dunCiro = 0
      ..dunGider = 0
      ..dunTeslim = 0;
    if (e.gecikmeBitis <= bugun) e.gecikmeEk = 0;
    for (final d in depolar) {
      _depoEsitle(d);
    }
    final firma = kargoBul(e.kargo);
    final anlasma = e.anlasmalar.contains(firma.id);
    final ek = eGecikmeEki;

    // Reklam: kasada yoksa o gün verilmez.
    final reklam = e.reklam > 0 ? _eOde(e.reklam, 'reklam') : 0.0;
    e.ayReklam += reklam;
    var gider = reklam;
    final reklamG = 1 - exp(-reklam / (3500 * endeks));
    final kanal = (e.kendiSite ? 0.45 * (1 + 1.5 * reklamG) : 0.0) + (e.pazaryeri ? 1.0 * (1 + 0.6 * reklamG) : 0.0);
    final pazaryeriPayi = kanal <= 0 || !e.pazaryeri ? 0.0 : (1.0 * (1 + 0.6 * reklamG)) / kanal;
    final marka = 1 + 0.5 * turkiyeBilinirligi / 100 + 0.25 * ((pazarlama.itibar - 50) / 50).clamp(-1.0, 1.0);
    final trafik = kanal *
        marka *
        (0.6 + 0.1 * e.puan) *
        (e.kolayIade ? 1.06 : 1.0) *
        (e.ucretsizKargo ? 1.12 : 1.0) *
        riskTalep;
    final mevsim = tarih.mevsim;
    var kalanKap = depolar.fold(0.0, (t, d) => t + 40.0 * d.seviye);

    var topN = 0, topR = 0, topKacan = 0;
    var topBrut = 0.0, topNet = 0.0, topKdv = 0.0, topKargo = 0.0, topIadeKargo = 0.0, topSmm = 0.0, topGunAgirlik = 0.0, topFiyatC = 0.0;
    final ilTop = <int, int>{};

    for (final mal in e.urunler.keys.toList()) {
      final u = malUrunu(mal);
      if (u == null) continue;
      final carpan = e.urunler[mal]!;
      final fiyat = ePerakende(mal) * carpan;
      if (fiyat <= 0) continue;
      final stoklu = [for (final d in depolar) if (_eMevcut(d, mal) >= 1) d];
      final avail = {for (final d in stoklu) d.plaka: _eMevcut(d, mal)};
      // İl başına en yakın stoklu depo, teslim günü ve ağırlık.
      final gun = List<double>.filled(81, 0), km = List<double>.filled(81, 0), agirlik = List<double>.filled(81, 0);
      final sira = List<List<Depo>>.generate(81, (_) => const []);
      var wToplam = 0.0, wTeslim = 0.0;
      for (var p = 1; p <= 81; p++) {
        final i = p - 1;
        final yakin = [...stoklu]..sort((a, b) => ilMesafesi(a.plaka, p).compareTo(ilMesafesi(b.plaka, p)));
        sira[i] = yakin;
        final k = yakin.isEmpty ? 600.0 : ilMesafesi(yakin.first.plaka, p);
        km[i] = k;
        gun[i] = teslimGunu(k, firma, ek: ek).toDouble();
        agirlik[i] = ilAgirliklari[i] * teslimTalepEtkisi(gun[i]);
        wToplam += ilAgirliklari[i];
        wTeslim += agirlik[i];
      }
      final taban = 6.0 * pow(1500 / max(150.0, fiyat / endeks), 0.4).toDouble();
      final beklenen = taban *
          trafik *
          istek(carpan, fiyatHassasiyeti(u.$1, u.$2)) *
          mevsimCarpani(u.$1, -1, mevsim) *
          (wToplam <= 0 ? 1.0 : wTeslim / wToplam);
      final toplam = beklenen + (e.artik[mal] ?? 0);
      final n = max(0, toplam.floor());
      e.artik[mal] = toplam - n;
      if (n <= 0) continue;
      final dag = dagit(n, agirlik);
      final gonderilen = <int, double>{};
      var nSevk = 0, kacan = 0;
      var kargoSum = 0.0, gunSum = 0.0;
      for (var i = 0; i < 81; i++) {
        var kalan = dag[i];
        if (kalan <= 0) continue;
        for (final d in sira[i]) {
          if (kalan <= 0 || kalanKap < 1) break;
          final mevcutD = avail[d.plaka] ?? 0.0;
          final x = min(min(kalan.toDouble(), mevcutD), kalanKap.floorToDouble());
          if (x < 1) continue;
          avail[d.plaka] = mevcutD - x;
          kalanKap -= x;
          gonderilen[d.plaka] = (gonderilen[d.plaka] ?? 0.0) + x;
          kalan -= x.toInt();
          nSevk += x.toInt();
          kargoSum += x * kargoUcretiHesapla(ilMesafesi(d.plaka, i + 1), firma, endeks, anlasma: anlasma);
          gunSum += x * teslimGunu(ilMesafesi(d.plaka, i + 1), firma, ek: ek);
          ilTop[i + 1] = (ilTop[i + 1] ?? 0) + x.toInt();
        }
        kacan += kalan;
      }
      topKacan += kacan;
      if (nSevk <= 0) continue;
      // Depodan gerçek stok düşer.
      var alinanToplam = 0.0, maliyet = 0.0;
      Depo? enCok;
      var enCokAdet = 0.0;
      for (final d in stoklu) {
        final adet = gonderilen[d.plaka] ?? 0;
        if (adet < 1) continue;
        final r = _eStokAl(d, mal, adet);
        alinanToplam += r.$1;
        maliyet += r.$2;
        if (r.$1 > enCokAdet) {
          enCokAdet = r.$1;
          enCok = d;
        }
      }
      if (alinanToplam < 1) continue;
      final oran = alinanToplam / nSevk;
      kargoSum *= oran;
      gunSum *= oran;
      final nGercek = alinanToplam.toInt();
      final birim = maliyet / alinanToplam;
      final ogun = gunSum / alinanToplam;
      // İade.
      final ir = iadeOrani(gun: ogun, puan: e.puan, kolay: e.kolayIade);
      final riTop = alinanToplam * ir + (e.artik['i|$mal'] ?? 0);
      final rIade = min(nGercek, max(0, riTop.floor()));
      e.artik['i|$mal'] = riTop - rIade;
      final geri = (rIade * 0.85).floor();
      if (geri > 0 && enCok != null) {
        ticaretMalKoy('d${enCok.plaka}', mal, 1, enCok.plaka, geri.toDouble(), birim);
      }
      final kalanAdet = nGercek - rIade;
      final brut = kalanAdet * fiyat;
      final kdvO = malKdv(mal);
      final net = brut / (1 + kdvO);
      topN += nGercek;
      topR += rIade;
      topBrut += brut;
      topNet += net;
      topKdv += brut - net;
      topKargo += kargoSum;
      topIadeKargo += rIade * (kargoSum / nGercek) * 0.5;
      topSmm += (kalanAdet + (rIade - geri)) * birim;
      topGunAgirlik += ogun * nGercek;
      topFiyatC += carpan * nGercek;
      e.toplamSiparis += nGercek;
    }

    // Gelir: kasaya KDV'siyle girer; müşteriden alınan kargo da gelir.
    final kargoGeliri = e.ucretsizKargo ? 0.0 : topKargo * kargoYansitma * 1.2;
    final kargoNet = kargoGeliri / 1.2;
    final nakit = topBrut + kargoGeliri;
    if (nakit > 0) {
      para += nakit;
      kdvHesaplanan += topKdv + (kargoGeliri - kargoNet);
      merkez.last.gelir += topNet + kargoNet;
      toplamSatis += topNet + kargoNet;
    }
    merkez.last.smm += topSmm;
    final kargoOdenen = _eOde(topKargo + topIadeKargo, 'smm');
    final komisyon = _eOde(topNet * pazaryeriPayi * komisyonOrani(e.puan), 'fatura');
    final pos = _eOde(topBrut * sanalPosKesintisi, 'fatura');
    gider += kargoOdenen + komisyon + pos + topSmm;
    final ciro = topNet + kargoNet;
    final kar = ciro - gider;

    // Puan ve yorumlar.
    final ortGun = topN > 0 ? topGunAgirlik / topN : 3.0;
    final iade = topN > 0 ? topR / topN : 0.05;
    final kacanOrani = topKacan + topN > 0 ? topKacan / (topKacan + topN) : 0.0;
    if (topN + topKacan > 0) {
      final hedef = hedefPuan(
        gun: ortGun,
        fiyatCarpani: topN > 0 ? topFiyatC / topN : 1.0,
        iade: iade,
        kacanOrani: kacanOrani,
        ucretsizKargo: e.ucretsizKargo,
        kargoOrani: topBrut > 0 ? topKargo / topBrut : 0,
      );
      e.puan = (e.puan + (hedef - e.puan) * 0.12).clamp(1.0, 5.0).toDouble();
    }
    if (topN > 0) {
      e.yorum += (topN / 12).round();
      final kod = ortGun <= 2.2
          ? 0
          : ortGun >= 5.5
              ? 1
              : (!e.ucretsizKargo && topBrut > 0 && topKargo / topBrut > 0.12)
                  ? 2
                  : iade > 0.2
                      ? 8
                      : kacanOrani > 0.3
                          ? 5
                          : (topFiyatC / topN) > 1.2
                              ? 7
                              : (topFiyatC / topN) < 0.95
                                  ? 6
                                  : e.puan >= 4.2
                                      ? 3
                                      : 9;
      e.yorumEkle(kod, yorumKodlari[kod].$2);
    }

    e
      ..dunSiparis = topN
      ..dunIade = topR
      ..dunKacan = topKacan
      ..dunCiro = ciro
      ..dunGider = gider
      ..dunTeslim = ortGun
      ..aySiparis += topN
      ..ayIade += topR
      ..ayKacan += topKacan
      ..ayCiro += ciro
      ..ayKargo += kargoOdenen
      ..ayKomisyon += komisyon + pos
      ..ayKar += kar
      ..ayTeslim += ortGun * topN
      ..toplamKar += kar;
    for (final x in ilTop.entries) {
      e.ilSiparis[x.key] = (e.ilSiparis[x.key] ?? 0) + x.value;
    }
  }

  /// Ay sonu: kargo anlaşması ücretleri; aylık özet sıfırlanır.
  void _eticaretAyi() {
    final e = eMagaza;
    if (!e.acik) return;
    var ucret = 0.0;
    for (final id in e.anlasmalar) {
      ucret += kargoBul(id).aylik * endeks;
    }
    final odenen = _eOde(ucret, 'fatura');
    e.ayKar -= odenen;
    e.toplamKar -= odenen;
    e.ayiSifirla();
  }

  // --- Kayıt ---

  Map<String, dynamic> _eticaretKaydi() => eMagaza.bos ? const {} : {'et': eMagaza.toJson()};

  void _eticaretYukle(Map<String, dynamic> j) => eMagaza.yukle(j['et']);
}
