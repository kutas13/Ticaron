// Mesleklere özel oynanış (G04): üretim ve proje arketipleri (sipariş atölyesi ve ihracat,
// tarım ve hayvancılık, tur paketleri, proje ve abonelik). Oyun sınıfının parçası.
part of 'game.dart';

extension MeslekMekanigi4 on Oyun {
  double _mkVarlik4(Sube s) => switch (s.mk) {
        final AtolyeDurumu d => d.hammadde * d.hmMaliyet + d.siparisler.fold(0.0, (t, o) => t + o.yariMamul),
        final TarimDurumu d => d.araziDegeri + d.hayvanDegeri + d.maliyet,
        final TurizmDurumu d => d.paketler.fold(0.0, (t, p) => t + p.onOdeme),
        final ProjeDurumu d => d.projeler.fold(0.0, (t, p) => t + p.malzeme),
        _ => 0.0,
      };

  void _mekanikGunu4(Sube s, MeslekDurumu d) {
    switch (d) {
      case final AtolyeDurumu x:
        _atolyeGunu(s, x);
      case final TarimDurumu x:
        _tarimGunu(s, x);
      case final TurizmDurumu x:
        _turizmGunu(s, x);
      case final ProjeDurumu x:
        _projeGunu(s, x);
      default:
        break;
    }
  }

  void _mekanikAyi4(Sube s, MeslekDurumu d) {
    if (d is ProjeDurumu && d.aboneler > 0) {
      // Abone kaybı: destek ekibi yetmezse hızlanır.
      final oran = 0.03 + (ekipGucu(s) < d.aboneler / 12 ? 0.08 : 0);
      final kayip = (d.aboneler * oran).round();
      if (kayip > 0) {
        d
          ..aylikAbonelik *= (d.aboneler - kayip) / d.aboneler
          ..aboneler -= kayip;
      }
    }
  }

  // --- Sipariş atölyesi ve ihracat ---

  /// Dolar kuru: internetten alınan gerçek kur; alınamadıysa oyunun kendi kuru.
  double dolarKuru() => gercekKurlar['USD'] ?? kiymetliTaban('Döviz bürosu') * borsa.fon('doviz').fiyat;

  /// Ham maddenin piyasa fiyatı (KDV hariç) ve KDV oranı.
  double hmFiyati(Sube s) {
    final id = atolyeHammaddesi(s.meslekAdi).$2;
    final a = id == null ? null : araMal(id);
    return a == null ? 400 * endeks * piyasa['Enerji ve maden']! : a.fiyat * endeks * (piyasa[a.sektor] ?? 1);
  }

  double hmKdv(Sube s) {
    final id = atolyeHammaddesi(s.meslekAdi).$2;
    return (id == null ? null : araMal(id))?.kdv ?? 0.2;
  }

  /// Bir satış birimi için gereken ham madde (malzeme payı %35).
  double hmBirim(Sube s) {
    final id = atolyeHammaddesi(s.meslekAdi).$2;
    final f = (id == null ? null : araMal(id))?.fiyat ?? 400;
    return s.meslek.sektor.fiyat / (1 + s.meslek.sektor.kdv) * 0.35 / f;
  }

  /// Günlük üretim kapasitesi: makine ve işçinin (sahip dahil) azı belirler.
  double atolyeKapasitesi(Sube s) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu) return 0;
    return tabanGunluk(s) * min(0.4 * d.makine, 0.3 * (d.isci + 1));
  }

  double atolyeIsciMaasi() => (34000 * endeks).roundToDouble();
  int enFazlaMakine(Sube s) => 1 + 2 * s.seviye;
  int enFazlaIsci(Sube s) {
    final d = mekanik(s);
    return 3 * (d is AtolyeDurumu ? d.makine : 1);
  }

  double atolyeMakineUcreti(Sube s) => _bin(250000 * endeks * s.meslek.kademeBilgisi.maliyet);

  bool atolyeMakineAl(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! AtolyeDurumu || d.makine >= enFazlaMakine(s)) return false;
    final u = atolyeMakineUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.makine++;
    _bildir();
    return true;
  });

  bool atolyeIsciAl(Sube s) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu || d.isci >= enFazlaIsci(s) || para < atolyeIsciMaasi()) return false;
    d.isci++;
    _bildir();
    return true;
  }

  bool atolyeIsciCikar(Sube s) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu || d.isci <= 0) return false;
    d.isci--;
    _bildir();
    return true;
  }

  /// Oyuncunun fabrikalarında bekleyen aynı ham madde.
  double fabrikadakiHammadde(Sube s) {
    final id = atolyeHammaddesi(s.meslekAdi).$2;
    return id == null ? 0 : fabrikalar.fold(0.0, (t, f) => t + f.adet(id));
  }

  /// Ham madde alımı: önce kendi fabrikalarının stoğundan (maliyet bedeliyle, nakitsiz aktarım),
  /// kalanı piyasadan. Alınan miktarı döndürür.
  double atolyeHammaddeAl(Sube s, double miktar, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu || miktar <= 0) return 0;
    final id = atolyeHammaddesi(s.meslekAdi).$2;
    var kalan = miktar, deger = 0.0, alinan = 0.0;
    if (id != null) {
      for (final f in fabrikalar) {
        if (kalan <= 1e-9) break;
        final m = f.maliyet[id] ?? 0.0;
        final x = f.cek(id, kalan);
        deger += x * m;
        alinan += x;
        kalan -= x;
      }
    }
    if (kalan > 1e-9 && _mkVarlikAl(kalan * hmFiyati(s), kdv: hmKdv(s))) {
      deger += kalan * hmFiyati(s);
      alinan += kalan;
    }
    if (alinan <= 0) return 0;
    d
      ..hmMaliyet = (d.hammadde * d.hmMaliyet + deger) / (d.hammadde + alinan)
      ..hammadde += alinan;
    if (!otomatik) _bildir();
    return alinan;
  }

  /// Siparişin KDV hariç tutarı (ihracatta bugünkü kurla TL).
  double siparisTutari(UretimSiparisi o) => o.miktar * o.fiyat * (o.ihracat ? dolarKuru() : 1);

  bool siparisKabul(Sube s, UretimSiparisi t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu || !d.teklifler.contains(t) || d.siparisler.length >= 4) return false;
    d.teklifler.remove(t);
    d.siparisler.add(t);
    if (!otomatik) _bildir();
    return true;
  }

  void siparisReddet(Sube s, UretimSiparisi t) {
    final d = mekanik(s);
    if (d is! AtolyeDurumu) return;
    d.teklifler.remove(t);
    _bildir();
  }

  void _atolyeGunu(Sube s, AtolyeDurumu d) {
    final cap = max(1.0, atolyeKapasitesi(s));
    if (bugun % 4 == 0 || d.teklifler.isEmpty) {
      d.teklifler.clear();
      for (var i = 0; i < 3; i++) {
        final miktar = (cap * (5 + 10 * _mkR.nextDouble())).roundToDouble();
        final ihracat = _mkR.nextDouble() < min(0.6, 0.25 + 0.1 * s.seviye);
        var fiyat = tabanNetFiyat(s) * (0.85 + 0.2 * _mkR.nextDouble());
        if (ihracat) fiyat = fiyat * 1.12 / dolarKuru();
        final termin = bugun + (miktar / cap * (1.3 + 0.7 * _mkR.nextDouble())).ceil() + 1;
        d.teklifler.add(UretimSiparisi(++d.sayac, _mkR.nextInt(14), miktar, fiyat, termin, ihracat));
      }
    }
    for (var i = 0; i < d.isci; i++) {
      if (!_mkMaas(s, atolyeIsciMaasi() / 30)) {
        d.isci = i;
        _haber('🧵', '${s.ad}: maaşı ödenemeyen işçi ayrıldı.');
        break;
      }
    }
    d.dunUretim = 0;
    if (d.siparisler.isNotEmpty) {
      final hb = hmBirim(s);
      final istenen = d.siparisler.fold(0.0, (t, o) => t + o.kalan);
      var p = [cap, d.hammadde / hb, istenen].reduce(min);
      final enerji = d.makine * 50000 * endeks / 30 * (p / cap);
      if (p > 0 && !_mkOde(s, enerji, MkKalem.fatura, kdv: 0.2)) p = 0;
      d.siparisler.sort((a, b) => a.termin.compareTo(b.termin));
      var kalan = p;
      for (final o in d.siparisler) {
        if (kalan <= 1e-9) break;
        final x = min(kalan, o.kalan);
        o
          ..uretilen += x
          ..yariMamul += x * hb * d.hmMaliyet;
        kalan -= x;
      }
      d
        ..hammadde = max(0.0, d.hammadde - (p - kalan) * hb)
        ..dunUretim = p - kalan;
      for (final o in [...d.siparisler]) {
        if (o.kalan <= 1e-6) {
          final gecikme = max(0, bugun - o.termin);
          final net = siparisTutari(o) * (1 - min(0.3, 0.01 * gecikme));
          _mkGelir(s, net, smm: o.yariMamul, kdv: o.ihracat ? 0.0 : null);
          d.siparisler.remove(o);
          _haber(o.ihracat ? '🌍' : '📦', '${s.ad}: ${o.musteriAdi} siparişi teslim edildi (${tl(net)}${o.ihracat ? ', ihracat KDV\'siz' : ''}).');
        } else if (bugun > o.termin + 15) {
          s.buAy.smm += o.yariMamul;
          d.siparisler.remove(o);
          _haber('⚠️', '${s.ad}: ${o.musteriAdi} siparişi termin geçtiği için iptal etti.');
        }
      }
    }
    if (mkOtomatik(s)) {
      final hb = hmBirim(s);
      final gerek = d.siparisler.fold(0.0, (t, o) => t + o.kalan) * hb;
      final hedef = min(gerek, cap * hb * 6);
      if (d.hammadde < min(gerek, cap * hb * 3) && para > (hedef - d.hammadde) * hmFiyati(s) * 2) {
        atolyeHammaddeAl(s, hedef - d.hammadde, otomatik: true);
      }
      for (final t in [...d.teklifler]) {
        final yuk = d.siparisler.fold(0.0, (x, o) => x + o.kalan);
        if ((yuk + t.miktar) / cap <= t.termin - bugun) siparisKabul(s, t, otomatik: true);
      }
    }
  }

  // --- Tarım ve hayvancılık ---

  TarimBilgisi tarimB(Sube s) => tarimBilgisi(s.meslekAdi);
  double toplamArazi(Sube s) {
    final d = mekanik(s);
    return tarimB(s).alan + (d is TarimDurumu ? d.arazi : 0);
  }

  double donumFiyati(Sube s) => (60000 * (0.5 + 0.5 * s.il.kira) * (0.9 + 0.2 * s.il.tarimOrani) * endeks).roundToDouble();

  bool araziAl(Sube s, double donum) {
    final d = mekanik(s);
    if (d is! TarimDurumu || tarimB(s).hayvan || donum <= 0) return false;
    final t = donum * donumFiyati(s);
    if (!_mkVarlikAl(t)) return false;
    d
      ..arazi += donum
      ..araziDegeri += t;
    _bildir();
    return true;
  }

  bool ekimMevsimi(Sube s) => tarimB(s).ekim.contains(tarih.mevsim);
  double ekimMaliyeti(Sube s, double donum, int gubre) => donum * (tarimB(s).maliyet + gubreler[gubre.clamp(0, 2)].$1) * endeks;

  bool ekimYap(Sube s, {required double donum, int urun = 0, int gubre = 0, bool otomatik = false}) {
    final d = mekanik(s);
    final b = tarimB(s);
    if (d is! TarimDurumu || b.hayvan || d.ekiliMi || !ekimMevsimi(s)) return false;
    if (donum <= 0 || donum > toplamArazi(s) + 1e-9 || urun < 0 || urun >= urunSayisi) return false;
    final m = ekimMaliyeti(s, donum, gubre);
    if (!_mkVarlikAl(m, kdv: 0.01)) return false;
    d
      ..ekili = donum
      ..urun = urun
      ..gubre = gubre.clamp(0, 2)
      ..ekimGunu = bugun
      ..buyume = 0
      ..saglik = 1
      ..maliyet = m;
    if (!otomatik) _bildir();
    return true;
  }

  double _hayvanMevsimi(Sube s, int hava) => switch (s.meslekAdi) {
        'Arıcı' => const [0.2, 1.2, 1.3, 0.6][tarih.mevsim],
        'Balıkçı' => hava == 3 ? 0.0 : 1.0,
        _ => 1.0,
      };

  /// Hasatta (hayvanda bugün) beklenen ürün (satış birimi).
  double hasatTahmini(Sube s) {
    final d = mekanik(s);
    final b = tarimB(s);
    if (d is! TarimDurumu) return 0;
    if (b.hayvan) return d.ekili * b.verim * d.saglik * _hayvanMevsimi(s, d.hava) * s.il.tarimVerimi;
    return d.ekili * b.verim * d.saglik * gubreler[d.gubre].$2 * s.il.tarimVerimi;
  }

  /// Ürünü rafa koyar; sığmayan ya da rafta olmayan kısım toptancıya (alış fiyatının %90'ı) satılır.
  double _uruneYerlestir(Sube s, int urun, double n, double birim) {
    final konan = s.raftakiler.contains(urun) ? _mkStogaKoy(s, n, birim, urunler: [urun]) : 0.0;
    final kalan = n - konan;
    if (kalan > 1e-6) {
      _mkGelir(s, kalan * urunAlisSektor(s.meslek, urun, s.plaka) * 0.9, smm: kalan * birim);
      final k = urunAnahtari(s.meslekAdi, urun);
      gunlukUretim[k] = (gunlukUretim[k] ?? 0.0) + kalan;
    }
    return konan;
  }

  bool hasatEt(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! TarimDurumu || tarimB(s).hayvan || !d.ekiliMi || d.buyume < 1) return false;
    final n = hasatTahmini(s);
    final birim = n > 0 ? d.maliyet / n : 0.0;
    final konan = _uruneYerlestir(s, d.urun, n, birim);
    d
      ..dunUretim = n
      ..ekili = 0
      ..maliyet = 0
      ..buyume = 0
      ..ekimGunu = -1;
    _haber('🌾', '${s.ad}: hasat ${n.round()} ${s.meslek.sektor.urun} (${konan.round()} rafa, kalanı toptancıya).');
    if (!otomatik) _bildir();
    return true;
  }

  double sulamaUcreti(Sube s) => _bin(toplamArazi(s) * 2500 * endeks);

  bool sulamaKur(Sube s) => _kalemle('yatirim', () {
    final d = mekanik(s);
    if (d is! TarimDurumu || d.sulama || tarimB(s).hayvan) return false;
    final u = sulamaUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    d.sulama = true;
    _bildir();
    return true;
  });

  int enFazlaHayvan(Sube s) => (tarimB(s).alan * s.seviye).round();
  double hayvanFiyati(Sube s) => (tarimB(s).maliyet * endeks).roundToDouble();

  bool hayvanAl(Sube s, int n) {
    final d = mekanik(s);
    if (d is! TarimDurumu || !tarimB(s).hayvan || n <= 0 || d.ekili + n > enFazlaHayvan(s)) return false;
    final t = n * hayvanFiyati(s);
    if (!_mkVarlikAl(t, kdv: 0.01)) return false;
    d
      ..hayvanDegeri += t
      ..ekili += n;
    if (d.ekimGunu < 0) d.ekimGunu = bugun;
    _bildir();
    return true;
  }

  /// Hayvan satışı: defter değerinin %85'i; fark gidere yazılır.
  bool hayvanSat(Sube s, int n) => _kalemle('mekanik', () {
    final d = mekanik(s);
    if (d is! TarimDurumu || !tarimB(s).hayvan || n <= 0 || n > d.ekili + 1e-9) return false;
    final v = d.hayvanDegeri * n / d.ekili;
    para += v * 0.85;
    s.buAy.fatura += v * 0.15;
    d
      ..hayvanDegeri -= v
      ..ekili -= n;
    if (d.ekili <= 1e-9) {
      d
        ..ekili = 0
        ..hayvanDegeri = 0
        ..ekimGunu = -1;
    }
    _bildir();
    return true;
  });

  void tarimUrunSec(Sube s, int urun) {
    final d = mekanik(s);
    if (d is! TarimDurumu) return;
    d.urun = urun.clamp(0, urunSayisi - 1);
    _bildir();
  }

  int _havaSec() {
    final r = _mkR.nextDouble();
    if (olaylar.any((o) => o.id == 'kuraklik' || o.id == 'sicak') && r < 0.7) return 1;
    if (olaylar.any((o) => o.id == 'kar') && r < 0.7) return 3;
    return switch (tarih.mevsim) {
      2 => r < 0.3 ? 1 : (r < 0.4 ? 2 : 0),
      0 => r < 0.25 ? 3 : (r < 0.45 ? 2 : 0),
      _ => r < 0.3 ? 2 : (r < 0.36 ? 1 : 0),
    };
  }

  void _tarimGunu(Sube s, TarimDurumu d) {
    final b = tarimB(s);
    d
      ..hava = _havaSec()
      ..dunUretim = 0;
    if (b.hayvan) {
      if (d.ekili <= 0) return;
      final yem = d.ekili * b.gunluk * endeks;
      final uretim = hasatTahmini(s);
      if (uretim <= 1e-6) {
        _mkOde(s, yem, MkKalem.smm);
      } else if (_mkVarlikAl(yem, kdv: 0.01)) {
        _uruneYerlestir(s, d.urun, uretim, yem / uretim);
        d.dunUretim = uretim;
        d.saglik = (d.saglik + tarimSaglikEtkisi(b, d.hava, sulama: true)).clamp(0.2, 1.0);
      } else {
        d.saglik = max(0.2, d.saglik - 0.05);
        _haber('🐄', '${s.ad}: yem parası yok, hayvanlar zayıflıyor.');
      }
      return;
    }
    if (d.ekiliMi) {
      var sulama = d.sulama;
      if (sulama && d.hava == 1 && !_mkOde(s, d.ekili * 15 * endeks, MkKalem.fatura)) sulama = false;
      var buyur = true;
      if (b.tip == 'sera' && tarih.mevsim == 0 && !_mkOde(s, d.ekili * 40 * endeks, MkKalem.fatura)) buyur = false;
      if (buyur) d.buyume = min(1.0, d.buyume + tarimBuyumesi(b, d.hava, sulama: sulama));
      d.saglik = (d.saglik + tarimSaglikEtkisi(b, d.hava, sulama: sulama)).clamp(0.2, 1.0);
      if (d.buyume >= 1) {
        if (bugun - d.ekimGunu > b.sure + 10) d.saglik = max(0.2, d.saglik - 0.03);
        if (mkOtomatik(s)) hasatEt(s, otomatik: true);
      }
    }
    if (mkOtomatik(s) && !d.ekiliMi && ekimMevsimi(s)) {
      final a = toplamArazi(s);
      if (para > ekimMaliyeti(s, a, 1) * 2) ekimYap(s, donum: a, urun: d.urun, gubre: 1, otomatik: true);
    }
  }

  // --- Tur paketleri ---

  double otelGeceFiyati(Sube s, int plaka, {required bool garantili}) {
    final kendi = subeler.any((x) => x.plaka == plaka && arketipi(x.meslek) == Arketip.konaklama);
    return (2200 * endeks * (0.6 + 0.4 * ilBul(plaka).kira) * (0.9 + 0.2 * ilBul(plaka).turizmOrani) * mevsimCarpani(meslekBul('Pansiyon'), plaka, tarih.mevsim) * (garantili ? 0.85 : 1) * (kendi ? 0.75 : 1))
        .roundToDouble();
  }

  double ulasimMaliyeti(Sube s, int plaka) => ((600 + mesafe(s.plaka, plaka) * 1.2) * endeks).roundToDouble();
  int anlasmaSiniri(Sube s) => 2 + s.seviye;

  bool otelAnlasmasiYap(Sube s, int plaka, int kontenjan, {required bool garantili}) {
    final d = mekanik(s);
    if (d is! TurizmDurumu || d.anlasmalar.length >= anlasmaSiniri(s) || kontenjan < 5 || kontenjan > 60) return false;
    if (d.anlasmalar.any((a) => a.plaka == plaka && a.bitis > bugun)) return false;
    d.anlasmalar.add(OtelAnlasmasi(++d.sayac, plaka, kontenjan, otelGeceFiyati(s, plaka, garantili: garantili), bugun + 60, garantili));
    _bildir();
    return true;
  }

  int bosKontenjan(TurizmDurumu d, OtelAnlasmasi a) => a.kontenjan - d.paketler.where((p) => p.anlasma == a.id).fold(0, (t, p) => t + p.kontenjan);

  /// Kişi başı paket maliyeti (KDV hariç): otel geceleri ve ulaşım.
  double paketMaliyeti(Sube s, OtelAnlasmasi a, int gece) => a.gece * gece + ulasimMaliyeti(s, a.plaka);

  bool paketOlustur(Sube s, OtelAnlasmasi a,
      {required int gece, required int kontenjan, int kalkis = 10, double fiyatCarpani = 1.3, bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! TurizmDurumu || !d.anlasmalar.contains(a) || d.paketler.length >= 6) return false;
    final g = bugun + kalkis.clamp(5, 30);
    if (gece < 1 || gece > 14 || kontenjan < 1 || kontenjan > bosKontenjan(d, a) || g + gece > a.bitis) return false;
    final maliyet = paketMaliyeti(s, a, gece);
    final fiyat = (maliyet * fiyatCarpani.clamp(1.1, 2.5) * (1 + s.meslek.sektor.kdv)).roundToDouble();
    final on = a.garantili ? kontenjan * gece * a.gece : 0.0;
    if (on > 0 && !_mkVarlikAl(on)) return false;
    d.paketler.add(TurPaketi(++d.sayac, a.id, a.plaka, gece, g, kontenjan, fiyat, maliyet, on));
    if (!otomatik) _bildir();
    return true;
  }

  /// Paketin günlük satış isteği (kişi): kalkış mevsimi, fiyat ve şubenin ili.
  double paketTalebi(Sube s, TurPaketi p) {
    final sezon = mevsimCarpani(s.meslek, p.plaka, Tarih.gunden(p.kalkis).mevsim);
    final c = p.fiyat / (p.maliyet * 1.3 * (1 + s.meslek.sektor.kdv));
    return p.kontenjan * 0.12 * sezon * istek(c, 1.2) * ilTalebi(s);
  }

  void _turizmGunu(Sube s, TurizmDurumu d) {
    d.anlasmalar.removeWhere((a) => a.bitis <= bugun && !d.paketler.any((p) => p.anlasma == a.id));
    final kdv = s.meslek.sektor.kdv;
    for (final p in [...d.paketler]) {
      if (bugun < p.kalkis) {
        p.satilan = min(p.kontenjan.toDouble(), p.satilan + paketTalebi(s, p) * (0.7 + 0.6 * _mkR.nextDouble()));
        continue;
      }
      // Kalkış: gelir ve maliyet yazılır; garantili odaların peşin bedeli maliyete girer.
      final kisi = p.satilanKisi;
      final brut = kisi * p.fiyat, net = brut / (1 + kdv);
      final nakit = p.onOdeme > 0 ? kisi * (p.maliyet - p.onOdeme / p.kontenjan) : kisi * p.maliyet;
      kdvHesaplanan += brut - net;
      para += brut - nakit;
      toplamSatis += net;
      s.buAy
        ..gelir += net
        ..smm += nakit + p.onOdeme;
      d
        ..toplamYolcu += kisi
        ..paketler.remove(p);
      _haber('✈️', '${s.ad}: ${ilBul(p.plaka).ad} turu $kisi/${p.kontenjan} kişiyle yola çıktı.');
      if (mkOtomatik(s)) {
        for (final a in d.anlasmalar) {
          if (a.id == p.anlasma && bosKontenjan(d, a) >= p.kontenjan) {
            paketOlustur(s, a, gece: p.gece, kontenjan: p.kontenjan, fiyatCarpani: p.fiyat / (p.maliyet * (1 + kdv)), otomatik: true);
            break;
          }
        }
      }
    }
  }

  // --- Proje ve abonelik ---

  /// Ekibin (sahip dahil) günlük iş puanı.
  double ekipGucu(Sube s) {
    final d = mekanik(s);
    return d is ProjeDurumu ? (d.calisan + 1) * (0.6 + 0.2 * d.yetenek) : 1;
  }

  /// Bir iş puanının piyasa değeri (KDV hariç).
  double puanDegeri(Sube s) => 0.12 * tabanGunluk(s) * tabanNetFiyat(s);
  double projeCalisanMaasi(Sube s) {
    final d = mekanik(s);
    return (45000 * endeks * (0.6 + 0.2 * (d is ProjeDurumu ? d.yetenek : 3))).roundToDouble();
  }

  int projeSiniri(Sube s) => 2 + s.seviye;
  int ekipSiniri(Sube s) => 2 + 4 * s.seviye;
  double ekipEgitimUcreti(Sube s) {
    final d = mekanik(s);
    return _bin(20000 * endeks * ((d is ProjeDurumu ? d.calisan : 0) + 1));
  }

  bool projeKabul(Sube s, Proje t, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! ProjeDurumu || !d.teklifler.contains(t) || d.projeler.length >= projeSiniri(s)) return false;
    final malzeme = (t.bedel * projeBilgisi(s.meslekAdi).$3).roundToDouble();
    if (malzeme > 0 && !_mkVarlikAl(malzeme, kdv: 0.2)) return false;
    t.malzeme = malzeme;
    d.teklifler.remove(t);
    d.projeler.add(t);
    if (!otomatik) _bildir();
    return true;
  }

  void projeReddet(Sube s, Proje t) {
    final d = mekanik(s);
    if (d is! ProjeDurumu) return;
    d.teklifler.remove(t);
    _bildir();
  }

  bool projeCalisanAl(Sube s, {bool otomatik = false}) {
    final d = mekanik(s);
    if (d is! ProjeDurumu || d.calisan >= ekipSiniri(s) || para < projeCalisanMaasi(s)) return false;
    final y = 2 + 2 * _mkR.nextDouble();
    d
      ..yetenek = ((d.yetenek * (d.calisan + 1) + y) / (d.calisan + 2)).clamp(1.0, 5.0)
      ..calisan += 1;
    if (!otomatik) _bildir();
    return true;
  }

  bool projeCalisanCikar(Sube s) {
    final d = mekanik(s);
    if (d is! ProjeDurumu || d.calisan <= 0) return false;
    d.calisan--;
    _bildir();
    return true;
  }

  bool ekipEgit(Sube s) {
    final d = mekanik(s);
    if (d is! ProjeDurumu || d.yetenek >= 5) return false;
    if (!_mkOde(s, ekipEgitimUcreti(s), MkKalem.maas)) return false;
    d.yetenek = min(5.0, d.yetenek + 0.3);
    _bildir();
    return true;
  }

  void _projeGunu(Sube s, ProjeDurumu d) {
    if (bugun - d.teklifGunu >= 3 || d.teklifler.isEmpty) {
      d
        ..teklifGunu = bugun
        ..teklifler.clear();
      final adlar = projeBilgisi(s.meslekAdi).$1.length;
      for (var i = 0; i < 3; i++) {
        final is_ = ((4 + 16 * _mkR.nextDouble()) * (1 + 0.3 * (s.seviye - 1)) * 10).round() / 10;
        final bedel = (is_ * puanDegeri(s) * (0.85 + 0.35 * _mkR.nextDouble())).roundToDouble();
        final termin = bugun + (is_ / max(0.5, ekipGucu(s)) * (1.4 + 0.8 * _mkR.nextDouble())).ceil() + 1;
        d.teklifler.add(Proje(++d.sayac, _mkR.nextInt(adlar), is_, bedel, termin));
      }
    }
    final maas = projeCalisanMaasi(s) / 30;
    while (d.calisan > 0 && !_mkMaas(s, maas * d.calisan)) {
      d.calisan--;
      _haber('💼', '${s.ad}: maaşı ödenemeyen bir çalışan ayrıldı.');
    }
    var guc = ekipGucu(s);
    d.projeler.sort((a, b) => a.termin.compareTo(b.termin));
    for (final p in [...d.projeler]) {
      if (guc <= 1e-9) break;
      final x = min(guc, p.kalan);
      p.yapilan += x;
      guc -= x;
      if (p.kalan <= 1e-6) {
        final gecikme = max(0, bugun - p.termin);
        final net = p.bedel * (1 - 0.02 * gecikme).clamp(0.6, 1.0);
        _mkGelir(s, net, smm: p.malzeme, kdv: 0.2);
        d.projeler.remove(p);
        d.tamamlanan++;
        final bilgi = projeBilgisi(s.meslekAdi);
        var abone = false;
        if (_mkR.nextDouble() < 0.5) {
          d
            ..aboneler += 1
            ..aylikAbonelik += p.bedel * 0.05;
          abone = true;
        }
        _haber('✅', '${s.ad}: ${bilgi.$1[p.ad % bilgi.$1.length]} teslim edildi (${tl(net)})${abone ? ', müşteri ${bilgi.$2} başlattı' : ''}.');
      }
    }
    if (d.aylikAbonelik > 0) {
      _mkGelir(s, d.aylikAbonelik / 30, kdv: 0.2);
      _mkOde(s, d.aylikAbonelik / 30 * 0.1, MkKalem.fatura, kdv: 0.2);
    }
    if (mkOtomatik(s)) {
      for (final t in [...d.teklifler]) {
        final yuk = d.projeler.fold(0.0, (x, p) => x + p.kalan);
        if ((yuk + t.is_) / ekipGucu(s) <= t.termin - bugun) projeKabul(s, t, otomatik: true);
      }
      final yuk = d.projeler.fold(0.0, (x, p) => x + p.kalan);
      if (yuk / ekipGucu(s) > 10 && para > projeCalisanMaasi(s) * 3) projeCalisanAl(s, otomatik: true);
    }
  }
}
