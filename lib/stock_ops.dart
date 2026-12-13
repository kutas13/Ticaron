// Ürün bazlı stok, tedarikçi firmaları, vadeli alım, anlaşmalar, transfer ve toplu yönetim.
// Oyun sınıfının parçası (aynı kütüphane): game.dart yalnızca alanları ve kancaları tutar.
part of 'game.dart';

extension StokYonetimi on Oyun {
  // --- Ürün kırılımının toplamla eşitlenmesi ---

  /// Sube.stok doğrudan değiştiyse (eski kayıt, test, açılış) ürün kırılımını ona uydurur.
  void _stokEsitle(Sube s) {
    if ((s.urunStok.toplam - s.stok).abs() < 1e-6) return;
    s.urunStok.esitle(s.stok, s.birimMaliyet > 0 ? s.birimMaliyet : tahminiMaliyet(s), s.raftakiler, bugun);
  }

  /// Ürün kırılımı değişince toplam stok ve ortalama maliyet ondan okunur.
  void _subeStokGuncelle(Sube s) {
    s.stok = s.urunStok.toplam;
    if (s.stok > 1e-9) s.birimMaliyet = s.urunStok.ortMaliyet;
  }

  /// Zincirin raflarında duran ürünler (depodaki karışık malın paylaştırılması için).
  List<int> _depoUrunleri(String meslek) {
    final l = <int>{
      for (final s in subeler)
        if (s.meslekAdi == meslek) ...s.raftakiler
    }.toList()
      ..sort();
    return l.isEmpty ? [0, 1, 2] : l;
  }

  void _depoEsitle(Depo d) {
    for (final e in d.stok.entries) {
      final st = d.urunStok.putIfAbsent(e.key, Stok.new);
      if ((st.toplam - e.value).abs() >= 1e-6) st.esitle(e.value, d.maliyet[e.key] ?? 0, _depoUrunleri(e.key), bugun);
    }
    d.urunStok.removeWhere((k, _) => !d.stok.containsKey(k));
  }

  void _depoStokGuncelle(Depo d, String meslek) {
    final st = d.urunStok[meslek];
    final t = st?.toplam ?? 0;
    if (st == null || t < 0.5) {
      d.stok.remove(meslek);
      d.maliyet.remove(meslek);
      d.urunStok.remove(meslek);
      return;
    }
    d.stok[meslek] = t;
    d.maliyet[meslek] = st.ortMaliyet;
  }

  // --- Ürün bazında satış ---

  /// Ürün rafta satılabilecek kadar var mı (kırılım yoksa hepsi var sayılır).
  bool stokta(Sube s, int i) => s.urunStok.bos || s.urunStok.miktar(i) >= 0.5;

  /// Rafta durup stoğu olan ürünler; hiçbiri yoksa raftakilerin hepsi.
  List<int> _satilanlar(Sube s) {
    final l = s.raftakiler.where((i) => stokta(s, i)).toList();
    return l.isEmpty ? s.raftakiler : l;
  }

  /// Raftaki ürünlerden satılabilecek toplam mal.
  double satilabilir(Sube s) {
    if (s.urunStok.bos) return s.stok;
    var t = 0.0;
    for (final i in s.raftakiler) {
      t += s.urunStok.miktar(i);
    }
    return t;
  }

  /// Müşterinin fiyatı algılayışında kalite payı.
  double kaliteAlgisi(Sube s, int i) => kaliteDegeri(kaliteAlgiCarpani, s.urunStok.kalite(i));

  /// Fiyat ve kaliteye göre bir ürünün isteği (piyasa fiyatı, standart kalitede 1).
  double urunIstek(Sube s, int i) => istek(s.carpan(i) / kaliteAlgisi(s, i), fiyatHassasiyeti(s.meslek, i));

  /// Ürünün raftaki satışlar içindeki payı (0-1).
  double urunPayi(Sube s, int i) {
    if (!s.raftakiler.contains(i)) return 0;
    var t = 0.0;
    for (final j in s.raftakiler) {
      t += urunIstek(s, j);
    }
    return t <= 0 ? 1 / s.raftakiler.length : urunIstek(s, i) / t;
  }

  /// Bir ürünün tahmini günlük satışı (stok varken).
  double urunGunlukTahmin(Sube s, int i) => satisHizi(s) * gunSuresi * urunPayi(s, i);

  /// Raftaki malın kalitesinin memnuniyete etkisi (miktara göre ağırlıklı).
  double kaliteMemnuniyetEtkisi(Sube s) {
    var a = 0.0, k = 0.0;
    for (final i in s.raftakiler) {
      final q = s.urunStok.miktar(i);
      a += q;
      k += q * kaliteDegeri(kaliteMemnuniyeti, s.urunStok.kalite(i));
    }
    return a <= 0 ? 0 : k / a;
  }

  /// Rafta tarihi geçmek üzere ürün var mı.
  bool bayatVar(Sube s) => s.raftakiler.any((i) => s.urunStok.miktar(i) >= 1 && urunOmru(s.meslek, i).bozulur && s.urunStok.tazelik(i) < 0.15);

  /// Satılan malı ürünlerden düşer, ürün istatistiğine yazar; satılan malın maliyetini döndürür.
  double _urunSat(Sube s, double adet, double ciro, {Set<int>? izinli}) {
    _stokEsitle(s);
    final raf = izinli ?? s.raftakiler.toSet();
    final w = <int, double>{
      for (final i in raf)
        if (s.urunStok.miktar(i) > 1e-9) i: urunIstek(s, i)
    };
    final alinan = s.urunStok.cekKarisik(adet, w, izinli: raf);
    final miktar = <int, double>{}, maliyet = <int, double>{};
    for (final p in alinan) {
      miktar[p.urun] = (miktar[p.urun] ?? 0) + p.miktar;
      maliyet[p.urun] = (maliyet[p.urun] ?? 0) + p.miktar * p.maliyet;
    }
    final pay = {for (final e in miktar.entries) e.key: e.value * s.carpan(e.key) * pazarCarpani(s.meslek, e.key)};
    final tp = pay.values.fold(0.0, (t, x) => t + x);
    var smm = 0.0;
    for (final e in miktar.entries) {
      final c = tp <= 0 ? 0.0 : ciro * pay[e.key]! / tp;
      final mal = maliyet[e.key]!;
      smm += mal;
      final ist = s.istatistik.putIfAbsent(e.key, UrunIstatistik.new);
      ist
        ..adet += e.value
        ..ciro += c
        ..kar += c - mal
        ..sonSatis = bugun;
      s._gunBirikim[e.key] = (s._gunBirikim[e.key] ?? 0) + e.value;
    }
    _subeStokGuncelle(s);
    return smm;
  }

  // --- Ürün kuralları (min / max) ---

  /// Bir ürünün geçerli en az ve en çok stoğu (adet); kural yoksa null.
  (double, double)? stokSiniri(Sube s, int i) {
    final a = s.stokAyarlari[i];
    if (a != null) return (a.min, max(a.min, a.max));
    final k = zincirAyarlari[s.meslekAdi]?.urunler[i];
    if (k == null) return null;
    final g = max(1.0, urunGunlukTahmin(s, i));
    var mx = k.maxGun * g;
    final o = urunOmru(s.meslek, i);
    if (o.bozulur) mx = min(mx, max(g, g * o.gun! * dukkanOmurKati * 0.7));
    mx = min(mx, s.kapasite.toDouble());
    return (min(k.minGun * g, mx).floorToDouble(), mx.floorToDouble());
  }

  /// Kural nereden geliyor: 'şube', 'zincir' ya da null.
  String? kuralKaynagi(Sube s, int i) =>
      s.stokAyarlari.containsKey(i) ? 'şube' : (zincirAyarlari[s.meslekAdi]?.urunler.containsKey(i) ?? false ? 'zincir' : null);

  /// Otomatik siparişte tercih edilen tedarikçi ve vade.
  (String?, int) siparisTercihi(Sube s, int i) {
    final a = s.stokAyarlari[i];
    if (a != null) return (a.firma, a.vade);
    final k = zincirAyarlari[s.meslekAdi]?.urunler[i];
    return (k?.firma, k?.vade ?? 0);
  }

  /// Yolda bu şubeye gelen belirli ürün.
  double yoldaUrun(Sube s, int i) {
    final n = subeler.indexOf(s);
    var t = 0.0;
    for (final v in sevkiyatlar) {
      if (v.hedefSube == n && v.parti != null) t += v.parti!.miktar(i);
    }
    return t;
  }

  /// Bir ürün için şubede kalan yer: ürünün en çok stoğu (varsa) ve dükkanın boş yeri.
  double urunBosYer(Sube s, int i) {
    final genel = bosYer(Hedef.sube(s), s.meslek);
    final sinir = stokSiniri(s, i);
    if (sinir == null) return genel;
    return max(0.0, min(genel, sinir.$2 - s.urunStok.miktar(i) - yoldaUrun(s, i))).floorToDouble();
  }

  /// Karışık siparişin ürünlere dağılımı: önce eksik ürünler, bozulabilir ürün satılabileceğinden
  /// fazla alınmaz; artan bozulmayan ürünlere gider.
  Map<int, double> _karisikDagitim(Hedef h, Meslek m, double adet) {
    final s = h.sube;
    if (s == null) {
      // Depo: zincirin satış payına göre.
      final l = _depoUrunleri(m.ad);
      final ornek = subeler.where((x) => x.meslekAdi == m.ad).toList();
      final pay = <int, double>{for (final i in l) i: 0};
      for (final x in ornek) {
        for (final i in l) {
          pay[i] = pay[i]! + urunPayi(x, i);
        }
      }
      var tp = pay.values.fold(0.0, (t, x) => t + x);
      if (tp <= 0) {
        for (final i in l) {
          pay[i] = 1;
        }
        tp = l.length.toDouble();
      }
      return {for (final e in pay.entries) e.key: adet * e.value / tp};
    }
    final urunler = s.raftakiler;
    final sonuc = <int, double>{for (final i in urunler) i: 0};
    final kap = s.kapasite.toDouble();
    final eksik = <int, double>{};
    for (final i in urunler) {
      final g = urunGunlukTahmin(s, i);
      final o = urunOmru(m, i);
      var hedef = kap * urunPayi(s, i);
      if (o.bozulur) hedef = min(hedef, max(g, g * o.gun! * dukkanOmurKati * 0.7));
      final sinir = stokSiniri(s, i);
      if (sinir != null) hedef = sinir.$2;
      eksik[i] = max(0.0, hedef - s.urunStok.miktar(i) - yoldaUrun(s, i));
    }
    var kalan = adet;
    final te = eksik.values.fold(0.0, (t, x) => t + x);
    if (te > 0) {
      final k = min(1.0, kalan / te);
      for (final e in eksik.entries) {
        sonuc[e.key] = e.value * k;
      }
      kalan -= te * k;
    }
    if (kalan > 1e-9) {
      final aday = urunler.where((i) => !urunOmru(m, i).bozulur).toList();
      final l = aday.isEmpty ? urunler : aday;
      final tp = l.fold(0.0, (t, i) => t + urunPayi(s, i));
      for (final i in l) {
        sonuc[i] = sonuc[i]! + kalan * (tp <= 0 ? 1 / l.length : urunPayi(s, i) / tp);
      }
    }
    sonuc.removeWhere((_, v) => v <= 1e-9);
    return sonuc;
  }

  /// [izinli]: firmanın sattığı ürünler; dağılım yalnızca onlara yapılır.
  Stok _karisikParti(Hedef h, Meslek m, double adet, double maliyet, int kalite, {List<int>? izinli}) {
    var d = _karisikDagitim(h, m, adet);
    if (izinli != null) {
      d.removeWhere((u, _) => !izinli.contains(u));
      final t = d.values.fold(0.0, (t, x) => t + x);
      if (t <= 1e-9) {
        final raf = h.sube?.raftakiler ?? _depoUrunleri(m.ad);
        final l = izinli.where(raf.contains).toList();
        final secim = l.isEmpty ? izinli : l;
        d = {for (final u in secim) u: adet / secim.length};
      } else {
        d = {for (final e in d.entries) e.key: e.value * adet / t};
      }
    }
    return Stok([for (final e in d.entries) Parti(e.key, e.value, maliyet, kalite: kalite, gun: bugun)]);
  }

  bool _sogukGerekli(Meslek m, int? urun) => urun != null ? urunOmru(m, urun).soguk : sogukUrunVar(m);

  // --- Tedarikçi teklifleri ---

  /// Ürünün sektör birimiyle (stok birimi) toptan alış fiyatı: ürünün kendi arzı ve şehri dahil.
  /// G01'deki urunAlisFiyati'nın stok birimindeki karşılığıdır.
  double urunAlisSektor(Meslek m, int urun, int plaka) => urunAlisFiyati(m, urun, plaka) / urunleri(m)[urun].fiyat * m.sektor.fiyat;

  TedarikciIliskisi iliski(String firma) => tedarikIliskileri.putIfAbsent(firma, TedarikciIliskisi.new);

  /// Bir firmanın teklifi. [sabitAlis] verilirse (anlaşma) birim fiyat odur.
  Teklif firmaTeklifi(Tedarikci f, Meslek m, {int? urun, required int hedefPlaka, required double adet, int vade = 0, bool? soguk, double? sabitAlis}) {
    adet = max(1, adet);
    final palet = adet / m.sektor.paletBasi;
    final sadakat = tedarikIliskileri[f.id]?.indirim ?? 0;
    final toplu = f.topluIndirimi(palet);
    final liste = urun != null ? urunAlisSektor(m, urun, f.plaka) : piyasaAlis(m) * bolgeCarpani(m, f.plaka);
    final birim = sabitAlis ?? liste * kaliteMaliyetCarpani[f.kalite] * f.fiyat * (1 - toplu) * (1 - sadakat);
    final sg = (soguk ?? true) && f.soguk && _sogukGerekli(m, urun);
    final n = nakliyeHesapla(palet, mesafe(f.plaka, hedefPlaka),
        endeks: endeks,
        ucretCarpani: _nakliyeUcretCarpani * f.nakliyeCarpani * lojistikCarpani(f.plaka, hedefPlaka) * (sg ? 1 + frigorifikFarki : 1),
        sureCarpani: _nakliyeSureCarpani,
        hazirlik: f.hazirlik);
    return Teklif(m, f.plaka, hedefPlaka, adet, birim, sabitAlis != null ? anlasmaIndirimi : toplu + sadakat, n,
        firma: f, urun: urun, kalite: f.kalite, vade: vade, vadeOrani: vadeFarkiOrani(vade, banka.etkinPolitika), soguk: sg, sadakat: sadakat);
  }

  /// Siparişin neden verilemeyeceği; verilebilirse null.
  String? teklifSorunu(Teklif t, Hedef h) {
    final m = t.meslek;
    if (t.adet < 1) return 'Miktar seç';
    if (t.hedefPlaka != h.plaka) return 'Teklif başka bir yer için';
    if (h.sube != null && h.sube!.meslekAdi != m.ad) return 'Bu dükkan bu malı satmıyor';
    if (t.adet > bosYer(h, m) + 0.5) return 'Yeterli boş yer yok';
    if (t.urun != null && h.sube != null && t.adet > urunBosYer(h.sube!, t.urun!) + 0.5) return 'Ürünün en çok stoğu aşılıyor';
    final f = t.firma;
    if (f != null) {
      if (!f.satar(t.urun)) return 'Bu ürünü satmıyor';
      if (t.adet < f.minAdet(m) - 0.5) return 'En az ${f.minAdet(m).round()} ${m.sektor.urun}';
      if (t.adet > f.maksAdet(m) + 0.5) return 'En çok ${f.maksAdet(m).round()} ${m.sektor.urun}';
      if (t.vade > f.enUzunVade) return f.enUzunVade == 0 ? 'Yalnızca peşin satar' : 'En çok ${f.enUzunVade} dk vade';
      if (t.vade > 0 && iliski(f.id).geciken > 0) return 'Geciken borcun var, vadeli satmıyor';
    } else if (t.vade > 0) {
      return 'Toptancı yalnızca peşin satar';
    }
    if (t.vade > 0 && ticariBorcToplam + t.toplamBorc > ticariBorcLimiti) return 'Ticari borç limitin yetmiyor';
    if (para < t.pesinOdeme && !_veresiye && !hesabaYazilir(t)) return 'Para yetmiyor';
    return null;
  }

  /// Vadeli alımlardan tedarikçilere olan toplam borç.
  double get ticariBorcToplam => ticariBorclar.fold(0.0, (t, b) => t + b.tutar);

  /// Tedarikçilerin toplamda vereceği vadeli mal sınırı.
  double get ticariBorcLimiti => max(150000 * endeks, (deger + ticariBorcToplam) * 0.35).roundToDouble();

  /// Siparişte ürün arzı azalır: büyük alım toptan fiyatı biraz yükseltir (G01 piyasası).
  void _arzEtkisi(Meslek m, Stok parti) {
    for (final u in parti.urunler) {
      final palet = parti.miktar(u) / m.sektor.paletBasi;
      final p = urunPazari(m, u);
      p.arz = max(0.5, p.arz - min(0.03, palet * 0.0006));
    }
  }

  // --- Teslim ---

  void _teslimIsle(Sevkiyat v) {
    final m = meslekBul(v.urun);
    Sube? s;
    Depo? d;
    if (v.hedefSube != null && v.hedefSube! < subeler.length) {
      s = subeler[v.hedefSube!];
      _stokEsitle(s);
    } else if (v.hedefDepo != null && v.hedefDepo! < depolar.length) {
      d = depolar[v.hedefDepo!];
      _depoEsitle(d);
    } else {
      return;
    }
    final h = s != null ? Hedef.sube(s) : Hedef.depo(d!);
    final parti = v.parti ?? _karisikParti(h, m, v.adet, v.birimMaliyet, 1);
    var fireAdet = 0.0, fireDeger = 0.0;
    final fireUrun = <int, double>{};
    // Eksik teslimat: eksik malın parası iade edilir ya da borçtan düşülür.
    if (v.teslimOrani < 1) {
      final eksik = parti.toplam * (1 - v.teslimOrani);
      for (final p in parti.partiler) {
        p.miktar *= v.teslimOrani;
      }
      final iade = eksik * v.iadeBirim;
      kdvIndirilecek -= iade - iade / (1 + m.sektor.kdv);
      // Eksik malın nakliyesi boşa ödendi.
      merkez.last.smm += max(0.0, eksik * (v.birimMaliyet - v.iadeBirim / (1 + m.sektor.kdv)));
      final b = ticariBorclar.where((x) => x.id == v.borc).firstOrNull;
      if (b != null) {
        final dus = min(b.tutar, iade);
        b.tutar -= dus;
        para += iade - dus;
        if (b.tutar < 1) ticariBorclar.remove(b);
      } else {
        para += iade;
      }
      if (v.firma != null) iliski(v.firma!).eksik++;
      _haber('📉', '${v.kaynak} siparişin ${_sayi(eksik)} ${m.sektor.urun} eksik geldi. ${tl(iade)} iade edildi.');
    }
    if (v.gecikme > 0 && v.firma != null) iliski(v.firma!).gecikme++;
    // Soğuk zincir olmadan taşınan soğuk ürün yolda bozulur.
    final saat = v.sure / gunSuresi * 24;
    for (final p in parti.partiler) {
      final o = urunOmru(m, p.urun);
      var kayip = 0.0;
      if (!v.soguk && o.soguk) kayip = p.miktar * min(0.5, saat * sogutmasizFireSaat);
      if (o.bozulur && p.tazelik <= 1e-6) kayip = p.miktar;
      if (kayip > 0) {
        p.miktar -= kayip;
        fireAdet += kayip;
        fireDeger += kayip * p.maliyet;
        fireUrun[p.urun] = (fireUrun[p.urun] ?? 0) + kayip;
      }
    }
    final hedefStok = s?.urunStok ?? d!.urunStok.putIfAbsent(m.ad, Stok.new);
    for (final p in parti.partiler) {
      if (p.miktar > 1e-9) hedefStok.ekle(p);
    }
    if (s != null) {
      _subeStokGuncelle(s);
      s.buAy.smm += fireDeger;
      for (final e in fireUrun.entries) {
        s.istatistik.putIfAbsent(e.key, UrunIstatistik.new).fire += e.value;
      }
    } else {
      _depoStokGuncelle(d!, m.ad);
      merkez.last.smm += fireDeger;
    }
    if (fireAdet >= 1) _haber('🧊', '${h.ad}: soğuk zincir olmadan gelen ${_sayi(fireAdet)} ${m.sektor.urun} bozuldu (${tl(fireDeger)}).');
  }

  static String _sayi(double a) => tl(a).substring(1);

  // --- Transfer (depo ↔ depo, depo → dükkan, dükkan ↔ dükkan) ---

  Nakliye transferNakliyesi(int a, int b, double adet, Meslek m, {bool soguk = false}) =>
      nakliye(a, b, adet / m.sektor.paletBasi, tedarik: false, carpan: soguk ? 1 + frigorifikFarki : 1);

  /// Kaynaktaki malın soğuk zincir isteyip istemediği.
  bool transferSogukMu(Hedef k, Meslek m, {int? urun}) {
    if (urun != null) return urunOmru(m, urun).soguk;
    final st = k.sube?.urunStok ?? k.depo!.urunStok[m.ad];
    if (st == null || st.bos) return sogukUrunVar(m);
    return st.urunler.any((u) => urunOmru(m, u).soguk);
  }

  /// Kaynakta transfer edilebilecek mal.
  double transferEdilebilir(Hedef k, Meslek m, {int? urun}) {
    if (k.sube != null) {
      _stokEsitle(k.sube!);
      return urun == null ? k.sube!.stok : k.sube!.urunStok.miktar(urun);
    }
    _depoEsitle(k.depo!);
    return urun == null ? k.depo!.adet(m.ad) : (k.depo!.urunStok[m.ad]?.miktar(urun) ?? 0);
  }

  /// Malı kendi aracınla bir yerden ötekine gönderir. Nakliye peşin ödenir, maliyete eklenir.
  bool transferEt(Hedef k, Hedef h, Meslek m, double adet, {int? urun, bool? soguk, bool otomatik = false}) => _yazarak(() => _kalemle('nakliye', () {
    adet = adet.floorToDouble();
    if (k == h) return false;
    if (h.sube != null && h.sube!.meslekAdi != m.ad) return false;
    if (k.sube != null && k.sube!.meslekAdi != m.ad) return false;
    final mevcut = transferEdilebilir(k, m, urun: urun);
    if (adet < 1 || adet > mevcut + 1e-6 || adet > bosYer(h, m) + 0.5) return false;
    if (urun != null && h.sube != null && adet > urunBosYer(h.sube!, urun) + 0.5) return false;
    final sg = soguk ?? transferSogukMu(k, m, urun: urun);
    final n = transferNakliyesi(k.plaka, h.plaka, adet, m, soguk: sg);
    final tutar = n.ucret * (1 + nakliyeKdv);
    if (para < tutar) return false;
    final st = k.sube?.urunStok ?? k.depo!.urunStok[m.ad]!;
    final List<Parti> alinan;
    if (urun != null) {
      alinan = st.cek(urun, adet);
    } else {
      final w = h.sube != null ? _karisikDagitim(h, m, adet) : <int, double>{};
      alinan = st.cekKarisik(adet, w);
    }
    final cikan = alinan.fold(0.0, (t, p) => t + p.miktar);
    if (k.sube != null) {
      _subeStokGuncelle(k.sube!);
    } else {
      _depoStokGuncelle(k.depo!, m.ad);
    }
    if (cikan < 1e-6) return false;
    para -= tutar;
    kdvIndirilecek += n.ucret * nakliyeKdv;
    for (final p in alinan) {
      p.maliyet += n.ucret / cikan;
    }
    final parti = Stok(alinan);
    sevkiyatlar.add(Sevkiyat(m.ad, cikan, parti.ortMaliyet, k.ad, n.araclar, n.sure,
        hedefDepo: h.depo == null ? null : depolar.indexOf(h.depo!), hedefSube: h.sube == null ? null : subeler.indexOf(h.sube!), parti: parti, soguk: sg));
    sevkSayisi++;
    if (!otomatik) _bildir();
    return true;
  }));

  // --- Otomatik sipariş (müdür) ---

  bool _kuralVar(Sube s) => s.stokAyarlari.isNotEmpty || (zincirAyarlari[s.meslekAdi]?.urunler.isNotEmpty ?? false);

  /// Ürün kurallarına göre: en az stoğun altına düşen ürünü en çok stoğa tamamlar.
  /// Önce depodan, sonra tercih edilen firmadan, o da olmazsa en ucuz toptancıdan.
  void _kuralliSiparis(Sube s) {
    final m = s.meslek;
    final h = Hedef.sube(s);
    for (final i in s.raftakiler) {
      final sinir = stokSiniri(s, i);
      if (sinir == null) continue;
      final (mn, mx) = sinir;
      final mevcut = s.urunStok.miktar(i) + yoldaUrun(s, i);
      if (mevcut >= mn && mevcut >= 1) continue;
      final ihtiyac = min(mx - mevcut, bosYer(h, m)).floorToDouble();
      if (ihtiyac < 1) continue;
      final depolu = depolar.where((d) => (d.urunStok[m.ad]?.miktar(i) ?? 0) >= min(ihtiyac, s.paletBasi)).toList()
        ..sort((a, b) => mesafe(a.plaka, s.plaka).compareTo(mesafe(b.plaka, s.plaka)));
      if (depolu.isNotEmpty) {
        final d = depolu.first;
        if (sevkEt(d, s, min(ihtiyac, d.urunStok[m.ad]!.miktar(i)).floorToDouble(), otomatik: true, urun: i)) continue;
      }
      final (firmaId, vade) = siparisTercihi(s, i);
      final f = tedarikciBul(firmaId);
      if (f != null && f.satar(i)) {
        final a = max(ihtiyac, f.minAdet(m));
        final t = firmaTeklifi(f, m, urun: i, hedefPlaka: s.plaka, adet: a, vade: min(vade, f.enUzunVade));
        if (teklifSorunu(t, h) == null && siparisVer(t, h, otomatik: true)) continue;
      }
      for (final t in teklifler(m, s.plaka, ihtiyac, adetSiniri: 3, urun: i)) {
        if (siparisVer(t, h, otomatik: true)) break;
      }
    }
  }

  // --- Günlük ve aylık işler ---

  void _stokGunu() {
    // 1) Bozulma: ömrü biten mal fire olur.
    var fireToplam = 0.0;
    for (final s in subeler) {
      _stokEsitle(s);
      final m = s.meslek;
      final fire = s.urunStok.gunGecti((u) => urunOmru(m, u), (o) => omurCarpani(o, sogukOrtam: true, dukkan: true));
      if (fire.isEmpty) continue;
      for (final f in fire) {
        s.buAy.smm += f.deger;
        fireToplam += f.deger;
        s.istatistik.putIfAbsent(f.urun, UrunIstatistik.new).fire += f.miktar;
      }
      _subeStokGuncelle(s);
    }
    for (final d in depolar) {
      _depoEsitle(d);
      for (final k in [...d.urunStok.keys]) {
        final m = meslekBul(k);
        final fire = d.urunStok[k]!.gunGecti((u) => urunOmru(m, u), (o) => omurCarpani(o, sogukOrtam: d.soguk));
        if (fire.isEmpty) continue;
        for (final f in fire) {
          merkez.last.smm += f.deger;
          fireToplam += f.deger;
        }
        _depoStokGuncelle(d, k);
      }
    }
    for (final v in sevkiyatlar) {
      final m = meslekBul(v.urun);
      v.parti?.yaslan((u) => urunOmru(m, u), (o) => omurCarpani(o, sogukOrtam: v.soguk));
    }
    if (fireToplam >= 1) _haber('🗑️', 'Son kullanma tarihi geçen ${tl(fireToplam)} değerinde mal fire oldu.');

    // 2) Vadesi gelen ticari borçlar ödenir; ödenemezse gecikme faizi, sonra icra.
    for (final b in [...ticariBorclar]..sort((a, b) => a.vadeGunu.compareTo(b.vadeGunu))) {
      if (bugun < b.vadeGunu) continue;
      final il = iliski(b.firma);
      // Fatura ve işletme giderleri kredili hesap sınırına kadar ödenir.
      final kalem = switch (b.firma) { 'fatura' => 'fatura', 'gider' => 'mekanik', _ => 'alim' };
      final ek = b.firma == 'fatura' || b.firma == 'gider' ? banka.kmhLimiti(deger) : 0.0;
      if (para + ek >= b.tutar) {
        _pesin(() => _kalemle(kalem, () => para -= b.tutar));
        ticariBorclar.remove(b);
        if (b.gecikenGun > 0) il.geciken = max(0, il.geciken - 1);
        continue;
      }
      if (b.gecikenGun == 0) {
        il.geciken++;
        _haber('⚠️', '${b.firmaAdi} borcu (${tl(b.tutar)}) ödenemedi. Gecikme faizi işliyor, vadeli satış durdu.');
      }
      b.gecikenGun++;
      final faiz = b.tutar * gecikmeFaiziGunluk;
      b.tutar += faiz;
      merkez.last.faiz += faiz;
      if (b.gecikenGun >= icraGunu) {
        // İcra: borç kredili hesaptan zorla tahsil edilir, kredi notu ve sadakat düşer.
        _pesin(() => para -= b.tutar);
        ticariBorclar.remove(b);
        il
          ..geciken = max(0, il.geciken - 1)
          ..alim *= 0.5;
        banka.krediNotu = max(0, banka.krediNotu - 60);
        _haber('⚖️', '${b.firmaAdi} icra yoluyla ${tl(b.tutar)} tahsil etti. Kredi notun düştü.');
      }
    }

    // 3) Anlaşmalar: günü gelen düzenli sipariş verilir.
    for (final a in [...anlasmalar]) {
      final f = a.tedarikci;
      if (f == null) {
        anlasmalar.remove(a);
        continue;
      }
      if (bugun >= a.bitis) {
        anlasmalar.remove(a);
        _haber('🤝', '${f.ad} ile anlaşma sona erdi (${a.teslim} teslimat).');
        continue;
      }
      if (bugun < a.sonraki) continue;
      a.sonraki += a.periyot;
      final h = anlasmaHedefi(a);
      final t = h == null ? null : anlasmaTeklifi(a, h);
      if (h != null && t != null && teklifSorunu(t, h) == null && siparisVer(t, h, otomatik: true)) {
        a.teslim++;
      } else {
        a.aksama++;
        if (a.aksama >= 3) {
          anlasmalar.remove(a);
          iliski(f.id).alim *= 0.7;
          _haber('🤝', '${f.ad} anlaşmayı feshetti: teslimat üç kez yapılamadı (yer ya da para yoktu).');
        } else {
          _haber('📦', '${f.ad} teslimatı yapılamadı: ${h == null ? 'hedef yok' : (t == null ? 'yer yok' : teklifSorunu(t, h))}.');
        }
      }
    }
  }

  void _stokAyi() {
    for (final s in subeler) {
      for (final i in s.istatistik.values) {
        i.ayKapat();
      }
      s.istatistik.removeWhere((u, i) => i.gAdet <= 0 && i.gFire <= 0 && s.urunStok.miktar(u) <= 0);
    }
    // Sadakat, alışveriş sürmezse yavaşça erir.
    for (final i in tedarikIliskileri.values) {
      i.alim *= 0.92;
    }
    tedarikIliskileri.removeWhere((k, i) => i.alim < 1000 && i.geciken == 0 && !anlasmalar.any((a) => a.firma == k) && !ticariBorclar.any((b) => b.firma == k));
  }

  // --- Ticari borç ---

  /// Borcu vadesinden önce öder.
  bool borcOde(TicariBorc b) => _kalemle('alim', () {
    if (!ticariBorclar.contains(b) || para < b.tutar) return false;
    para -= b.tutar;
    ticariBorclar.remove(b);
    if (b.gecikenGun > 0) {
      final il = iliski(b.firma);
      il.geciken = max(0, il.geciken - 1);
    }
    _bildir();
    return true;
  });

  // --- Uzun vadeli anlaşmalar ---

  static const enFazlaAnlasma = 40;

  Hedef? anlasmaHedefi(Anlasma a) {
    if (a.hedefTur == 's' && a.hedefNo < subeler.length) return Hedef.sube(subeler[a.hedefNo]);
    if (a.hedefTur == 'd' && a.hedefNo < depolar.length) return Hedef.depo(depolar[a.hedefNo]);
    return null;
  }

  /// Anlaşmanın bugünkü siparişi: fiyat imzadaki fiyatın enflasyonla güncellenmişi, miktar boş yere sığdırılır.
  Teklif? anlasmaTeklifi(Anlasma a, Hedef h) {
    final f = a.tedarikci;
    if (f == null) return null;
    final m = a.meslek;
    var adet = min(a.adet, bosYer(h, m));
    if (a.urun != null && h.sube != null) adet = min(adet, urunBosYer(h.sube!, a.urun!));
    adet = adet.floorToDouble();
    if (adet < max(1, f.minAdet(m))) return null;
    return firmaTeklifi(f, m, urun: a.urun, hedefPlaka: h.plaka, adet: adet, vade: a.vade, sabitAlis: a.birimAlis * endeks / a.endeks);
  }

  /// Anlaşma koşulları geçerli mi; değilse nedeni.
  String? anlasmaSorunu(Tedarikci f, Meslek m, int? urun, double adet, int vade, Hedef h) {
    if (anlasmalar.length >= enFazlaAnlasma) return 'En fazla $enFazlaAnlasma anlaşma yapılabilir';
    if (!f.satar(urun)) return 'Bu ürünü satmıyor';
    if (adet < f.minAdet(m) - 0.5) return 'Teslimat başına en az ${f.minAdet(m).round()}';
    if (adet > f.maksAdet(m) + 0.5) return 'Teslimat başına en çok ${f.maksAdet(m).round()}';
    if (vade > f.enUzunVade) return 'En çok ${f.enUzunVade} dk vade';
    if (vade > 0 && iliski(f.id).geciken > 0) return 'Geciken borcun var';
    if (h.sube != null && h.sube!.meslekAdi != m.ad) return 'Bu dükkan bu malı satmıyor';
    if (anlasmalar.any((a) => a.firma == f.id && a.urun == urun && anlasmaHedefi(a) == h)) return 'Bu firmayla aynı anlaşma zaten var';
    return null;
  }

  /// Uzun vadeli anlaşma: [periyot] günde bir [adet] mal, [sureAy] ay boyunca, imza fiyatından %4 indirimli.
  bool anlasmaYap(Tedarikci f, Meslek m, {int? urun, required double adet, required int periyot, required int sureAy, required Hedef h, int vade = 0}) {
    if (anlasmaSorunu(f, m, urun, adet, vade, h) != null || periyot < 1 || sureAy < 1) return false;
    final t = firmaTeklifi(f, m, urun: urun, hedefPlaka: h.plaka, adet: adet);
    anlasmalar.add(Anlasma(++_kimlikSayaci, f.id, m.ad, urun, adet.floorToDouble(), periyot, vade, h.sube != null ? 's' : 'd',
        h.sube != null ? subeler.indexOf(h.sube!) : depolar.indexOf(h.depo!), t.birimAlis * (1 - anlasmaIndirimi), endeks, bugun, bugun + sureAy * 30,
        sonraki: bugun));
    _haber('🤝', '${f.ad} ile $sureAy dönemlik anlaşma imzalandı.');
    _bildir();
    return true;
  }

  /// Erken bitirme cezası: bir teslimat bedelinin yarısı.
  double anlasmaCezasiTutar(Anlasma a) => a.kalanTeslim <= 0 ? 0 : (a.adet * a.birimAlis * endeks / a.endeks * anlasmaCezasi).roundToDouble();

  bool anlasmaIptal(Anlasma a) => _kalemle('alim', () {
    final c = anlasmaCezasiTutar(a);
    if (!anlasmalar.contains(a) || para < c) return false;
    para -= c;
    merkez.last.fatura += c;
    anlasmalar.remove(a);
    iliski(a.firma).alim *= 0.8;
    _bildir();
    return true;
  });

  // --- Toplu yönetim ---

  void otoSiparisAyarla(Sube s, bool acik) {
    s.otoSiparis = acik;
    _bildir();
  }

  /// Şubeye özel ürün kuralı (null: kaldır, zincir kuralı geçerli olur).
  void urunAyariYap(Sube s, int i, StokAyari? a) {
    if (a == null) {
      s.stokAyarlari.remove(i);
    } else {
      a.min = max(0, a.min).floorToDouble();
      a.max = max(a.min, min(a.max, s.kapasite.toDouble())).floorToDouble();
      s.stokAyarlari[i] = a;
    }
    _bildir();
  }

  /// Zincirin bütün şubelerine ürün kuralı uygular; şubelerin kendi ayarları silinir.
  int zincirKuraliUygula(Meslek m, int i, UrunKurali? k, {bool subeAyarlariniSil = true}) {
    final z = zincirAyarlari.putIfAbsent(m.ad, ZincirAyari.new);
    if (k == null) {
      z.urunler.remove(i);
    } else {
      k.minGun = k.minGun.clamp(0, 30).toDouble();
      k.maxGun = k.maxGun.clamp(max(0.5, k.minGun), 30).toDouble();
      z.urunler[i] = k;
    }
    if (z.urunler.isEmpty) zincirAyarlari.remove(m.ad);
    var n = 0;
    for (final s in subeler) {
      if (s.meslekAdi != m.ad) continue;
      n++;
      if (subeAyarlariniSil) s.stokAyarlari.remove(i);
    }
    _bildir();
    return n;
  }

  /// Zincirin bütün şubelerinde otomatik siparişi açar ya da kapar. [mudurAta]: müdürü olmayanlara müdür.
  /// Döndürdüğü: işe alınan müdür sayısı.
  int zincirOtomasyon(Meslek m, bool acik, {bool mudurAta = false}) {
    var n = 0;
    for (final s in subeler) {
      if (s.meslekAdi != m.ad) continue;
      s.otoSiparis = acik;
      if (acik && mudurAta && !s.var_('mudur')) {
        s.personel.add('mudur');
        n++;
      }
    }
    _bildir();
    return n;
  }

  /// Bir ürünün fiyatını zincirin bütün şubelerinde aynı yapar.
  int zincirFiyatUygula(Meslek m, int i, double carpan) {
    var n = 0;
    final c = carpan.clamp(enDusukCarpan, tavanCarpan).toDouble();
    for (final s in subeler) {
      if (s.meslekAdi != m.ad) continue;
      if ((s.carpan(i) - c).abs() > 0.001) fiyatDegisti = true;
      s.fiyatlar[i] = c;
      n++;
    }
    _bildir();
    return n;
  }

  // --- Soğuk hava deposu ---

  double sogukDepoUcreti(Depo d) => _bin(120000 * endeks * (0.7 + 0.3 * d.seviye));

  /// Soğuk hava deposunun elektrik gideri (30 dakikada).
  double depoEnerji(Depo d) => d.soguk ? sogukEnerjiGideri(d) : 0;
  double sogukEnerjiGideri(Depo d) => (6000 * endeks * (0.6 + 0.4 * d.seviye) * haberEtkisi.elektrik * sadeGider).roundToDouble();

  bool sogukDepoYap(Depo d) => _kalemle('yatirim', () {
    if (d.soguk) return false;
    final u = sogukDepoUcreti(d);
    if (!_ode(u)) return false;
    d
      ..soguk = true
      ..yatirim += u;
    _bildir();
    return true;
  });

  // --- Raporlar ---

  /// Ürün raporları: son 30 gün satış, ciro, kâr, fire; eldeki stok ve bekleme süresi.
  /// [meslek] verilirse yalnızca o zincir, [sube] verilirse yalnızca o şube.
  List<UrunRaporu> urunRaporlari({String? meslek, Sube? sube}) {
    final oran = aydaGecen / aySuresi;
    final l = <String, UrunRaporu>{};
    for (final s in sube != null ? [sube] : subeler) {
      if (meslek != null && s.meslekAdi != meslek) continue;
      for (var i = 0; i < urunSayisi; i++) {
        final ist = s.istatistik[i];
        final q = s.urunStok.miktar(i);
        if (ist == null && q <= 0 && !s.raftakiler.contains(i)) continue;
        final r = l.putIfAbsent(urunAnahtari(s.meslekAdi, i), () => UrunRaporu(s.meslek, i));
        r.subeSayisi++;
        if (ist != null) {
          r
            ..adet += ist.son30(ist.adet, ist.gAdet, oran)
            ..ciro += ist.son30(ist.ciro, ist.gCiro, oran)
            ..kar += ist.son30(ist.kar, ist.gKar, oran)
            ..fire += ist.son30(ist.fire, ist.gFire, oran)
            ..sonSatis = max(r.sonSatis, ist.sonSatis);
        }
        r
          ..stok += q
          ..stokDegeri += q * s.urunStok.maliyet(i)
          ..yasToplam += q * s.urunStok.yas(i, bugun);
      }
    }
    return l.values.toList();
  }

  /// Stoğu olduğu halde son 3 günde satılmayan ürünler.
  bool satilmiyor(UrunRaporu r) => r.stok >= 1 && (r.sonSatis < 0 || bugun - r.sonSatis >= 3);

  // --- Kayıt ---

  Map<String, dynamic> _stokKaydi() => {
        if (tedarikIliskileri.isNotEmpty) 'tedarik': {for (final e in tedarikIliskileri.entries) e.key: e.value.toJson()},
        if (ticariBorclar.isNotEmpty) 'tborc': [for (final b in ticariBorclar) b.toJson()],
        if (anlasmalar.isNotEmpty) 'anlasma': [for (final a in anlasmalar) a.toJson()],
        if (zincirAyarlari.isNotEmpty) 'zincirA': {for (final e in zincirAyarlari.entries) e.key: e.value.toJson()},
        'kimlik': _kimlikSayaci,
      };

  void _stokYukle(Map<String, dynamic> j) {
    for (final e in (j['tedarik'] as Map? ?? const {}).entries) {
      try {
        tedarikIliskileri[e.key as String] = TedarikciIliskisi.fromJson(e.value as List);
      } catch (_) {
        // Bozuk kayıt atlanır.
      }
    }
    for (final x in j['tborc'] as List? ?? const []) {
      try {
        ticariBorclar.add(TicariBorc.fromJson(x as List));
      } catch (_) {
        // Bozuk kayıt atlanır.
      }
    }
    for (final x in j['anlasma'] as List? ?? const []) {
      try {
        anlasmalar.add(Anlasma.fromJson(x as List));
      } catch (_) {
        // Bozuk kayıt atlanır.
      }
    }
    for (final e in (j['zincirA'] as Map? ?? const {}).entries) {
      try {
        zincirAyarlari[e.key as String] = ZincirAyari.fromJson(Map<String, dynamic>.from(e.value as Map));
      } catch (_) {
        // Bozuk kayıt atlanır.
      }
    }
    _kimlikSayaci = (j['kimlik'] as num?)?.toInt() ?? 0;
    for (final b in ticariBorclar) {
      _kimlikSayaci = max(_kimlikSayaci, b.id);
    }
    for (final a in anlasmalar) {
      _kimlikSayaci = max(_kimlikSayaci, a.id);
    }
    // Eski kayıt: ürün kırılımı yoksa toplam stok raftaki ürünlere paylaştırılır.
    for (final s in subeler) {
      _stokEsitle(s);
    }
    for (final d in depolar) {
      _depoEsitle(d);
    }
  }
}
