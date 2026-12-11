// G17: Risk, sigorta ve iflas, oyun tarafı (Oyun sınıfının parçası).
//
// * Olaylar tohumludur (risk.dart riskZar: oyun tohumu x gün x tür): çevrimdışı ilerleme çevrimiçiyle aynı sonucu verir.
//   Hasar parayla ve gerçek stokla işlenir: stok/parti azalır (SMM'ye), onarım kasadan (merkez fatura) ödenir; para
//   eksiye düşmez (kasa yetmezse onarım kısmen yapılır). Tavan: etkilenen varlığın %25'i, şirket değerinin %12'si
//   (hafif düzeyde yarısı), ayda toplam %20; olaylar arası en az 3 gün; yeni oyuncuda kapalı.
// * Sigorta: poliçe türü başına bir tane; prim ay sonunda merkez AyHesabi'ne (fatura), tazminat zararı düşürür
//   (SMM'den); bekleme (7 gün), askıya alma (prim ödenmezse), hasar yükü ve ayar kilidiyle kötüye kullanım sınırlanır.
// * Borç: yapılandırma (G14 krediYapilandir), varlık satışı (mevcut satış işlevleri), küçülme (seviye düşürme,
//   fabrika kapatma), otomatik satış (haciz zinciri, 2 sıkıntılı aydan sonra bir varlık) ve iflas = yeniden başlama:
//   varlıklar alacaklılara paylaştırılır, kalan borç silinir (finans gelirine), dükkânlar kalır, kredi notu düşer.
part of 'game.dart';

class _RHedef {
  /// 's' şube, 'd' depo, 'f' fabrika, 'a' araç, 'v' yol/ağ, 'g' genel.
  final String tip;
  final int a, b;
  final String ad;
  final double deger;
  const _RHedef(this.tip, this.a, this.b, this.ad, this.deger);
}

class VarlikSatisi {
  final String id, ad;
  final double net;
  const VarlikSatisi(this.id, this.ad, this.net);
}

extension RiskOps on Oyun {
  int get riskKademe => riskKademesi(enYuksekDeger);

  /// Kademeli açılış: 1,5 Mn değerden sonra (ya da poliçe/önlem/geçmişi olan oyuncuya).
  bool get riskAcik => riskKademe > 0 || !riskDurumu.bos;

  /// Aktif talep şoku çarpanı (1 = yok); Oyun.talep içinde ve e-ticarette kullanılır.
  double get riskTalep => riskDurumu.sokBitis > bugun ? riskDurumu.sokCarpan : 1.0;

  void riskTanit() {
    riskDurumu.tanitildi = true;
    _bildir();
  }

  void riskOtoSatisAyarla(bool acik) {
    riskDurumu.otoSatis = acik;
    _bildir();
  }

  // --- Varlık değerleri ---

  double _depoStokDegeri(Depo d) => d.stok.entries.fold(0.0, (t, e) => t + e.value * (d.maliyet[e.key] ?? 0));

  double _rkAracDegeri() {
    var t = 0.0;
    for (final s in subeler) {
      final d = s.mk;
      if (d is LojistikDurumu) t += d.araclar.fold(0.0, (u, a) => u + a.deger(bugun));
    }
    return t;
  }

  /// Poliçe türünün kapsadığı varlıkların toplam değeri (prim tabanı).
  double sigortaDegeri(SigortaTuru t) => switch (t) {
        SigortaTuru.isletme => subeler.fold(0.0, (u, s) => u + s.stok * s.birimMaliyet + s.yatirim),
        SigortaTuru.depo => depolar.fold(0.0, (u, d) => u + _depoStokDegeri(d) + d.yatirim),
        SigortaTuru.fabrika => fabrikalar.fold(0.0, (u, f) => u + f.stokDegeri + f.yatirim + f.havuz),
        SigortaTuru.arac => _rkAracDegeri(),
        SigortaTuru.nakliye =>
          depolar.fold(0.0, (u, d) => u + _depoStokDegeri(d)) * 0.2 + sevkiyatlar.fold(0.0, (u, v) => u + v.adet * v.birimMaliyet),
      };

  double sigortaPrimi(SigortaTuru t, {int? teminat, int? muafiyet}) {
    final p = riskDurumu.police(t);
    return sigortaAylikPrimi(
      tur: t,
      deger: sigortaDegeri(t),
      teminat: teminat ?? p?.teminat ?? 1,
      muafiyet: muafiyet ?? p?.muafiyet ?? 1,
      hasarsizAy: p?.hasarsizAy ?? 0,
      sonYildaHasar: p?.sonYildaHasar(bugun) ?? 0,
      kademe: riskKademe,
    );
  }

  // --- Önlemler ---

  /// Önlemin koruduğu varlıkların değeri (fiyat bununla orantılı).
  double _onlemTabani(OnlemTuru t) => switch (t) {
        OnlemTuru.alarm => sigortaDegeri(SigortaTuru.isletme) + sigortaDegeri(SigortaTuru.depo),
        OnlemTuru.yanginSistemi => sigortaDegeri(SigortaTuru.isletme) + sigortaDegeri(SigortaTuru.depo) + sigortaDegeri(SigortaTuru.fabrika),
        OnlemTuru.bakim => sigortaDegeri(SigortaTuru.arac) + sigortaDegeri(SigortaTuru.fabrika),
        OnlemTuru.sogutmaYedegi => sigortaDegeri(SigortaTuru.depo),
        OnlemTuru.acilDurumPlani => deger * 0.1,
      };

  double onlemFiyati(OnlemTuru t) => (max(t.bilgi.taban * endeks, _onlemTabani(t) * t.bilgi.oran) / 100).roundToDouble() * 100;

  bool onlemVar(OnlemTuru t) => riskDurumu.onlemler.contains(t.index);

  bool onlemAl(OnlemTuru t) => _kalemle('risk', () {
    if (onlemVar(t) || !riskAcik) return false;
    final f = onlemFiyati(t);
    if (!_odeNakit(f)) return false;
    merkez.last.fatura += f;
    riskDurumu.onlemler.add(t.index);
    _haber('🛡️', '${t.bilgi.ad} kuruldu.');
    _bildir();
    return true;
  });

  // --- Risk düzeyi ve olay seçimi ---

  List<_RHedef> _rkAdaylar(RiskTuru t) {
    final l = <_RHedef>[];
    final esik = 15000 * endeks;
    switch (t) {
      case RiskTuru.yangin:
        for (var i = 0; i < subeler.length; i++) {
          final s = subeler[i];
          final v = s.stok * s.birimMaliyet + s.yatirim;
          if (v >= esik) l.add(_RHedef('s', i, 0, s.ad, v));
        }
        for (var i = 0; i < depolar.length; i++) {
          final v = _depoStokDegeri(depolar[i]) + depolar[i].yatirim;
          if (v >= esik) l.add(_RHedef('d', i, 0, depolar[i].ad, v));
        }
        for (var i = 0; i < fabrikalar.length; i++) {
          final v = fabrikalar[i].stokDegeri + fabrikalar[i].yatirim;
          if (v >= esik) l.add(_RHedef('f', i, 0, fabrikalar[i].ad, v));
        }
      case RiskTuru.hirsizlik:
        for (var i = 0; i < subeler.length; i++) {
          final v = subeler[i].stok * subeler[i].birimMaliyet;
          if (v >= esik) l.add(_RHedef('s', i, 0, subeler[i].ad, v));
        }
        for (var i = 0; i < depolar.length; i++) {
          final v = _depoStokDegeri(depolar[i]);
          if (v >= esik) l.add(_RHedef('d', i, 0, depolar[i].ad, v));
        }
        for (var i = 0; i < fabrikalar.length; i++) {
          final v = fabrikalar[i].stokDegeri;
          if (v >= esik) l.add(_RHedef('f', i, 0, fabrikalar[i].ad, v));
        }
      case RiskTuru.aracAriza:
        for (var i = 0; i < subeler.length; i++) {
          final d = subeler[i].mk;
          if (d is! LojistikDurumu) continue;
          for (var j = 0; j < d.araclar.length; j++) {
            final a = d.araclar[j];
            if (!a.arizali && a.deger(bugun) >= esik * 0.5) l.add(_RHedef('a', i, j, subeler[i].ad, a.deger(bugun)));
          }
        }
      case RiskTuru.fabrikaAriza:
        for (var i = 0; i < fabrikalar.length; i++) {
          final v = fabrikalar[i].yatirim + fabrikalar[i].havuz * 0.5;
          if (v >= esik) l.add(_RHedef('f', i, 0, fabrikalar[i].ad, v));
        }
      case RiskTuru.urunHasari:
        for (var i = 0; i < depolar.length; i++) {
          final v = _depoStokDegeri(depolar[i]);
          if (v >= esik) l.add(_RHedef('d', i, 0, depolar[i].ad, v));
        }
      case RiskTuru.bozulma:
        for (var i = 0; i < depolar.length; i++) {
          final v = _bozulabilirDeger(depolar[i]);
          if (v >= esik * 0.5) l.add(_RHedef('d', i, 0, depolar[i].ad, v));
        }
      case RiskTuru.teslimatGecikme:
        final nv = sigortaDegeri(SigortaTuru.nakliye) + (eMagaza.acik ? eMagaza.dunCiro * 5 : 0);
        if ((sevkiyatlar.isNotEmpty || eMagaza.acik) && nv >= esik) l.add(_RHedef('v', 0, 0, 'Nakliye', nv));
      case RiskTuru.talepDususu:
      case RiskTuru.kriz:
        if (riskDurumu.sokBitis <= bugun && subeler.isNotEmpty) l.add(const _RHedef('g', 0, 0, 'Piyasa', 0));
      case RiskTuru.krediZorlugu:
        if (banka.krediler.isNotEmpty && banka.krediNotu > 350) l.add(const _RHedef('g', 0, 0, 'Bankalar', 0));
    }
    return l;
  }

  bool _bozulur(String meslek, Parti p) {
    try {
      return urunOmru(meslekBul(meslek), p.urun).bozulur;
    } catch (_) {
      return false;
    }
  }

  double _bozulabilirDeger(Depo d) {
    var t = 0.0;
    for (final e in d.urunStok.entries) {
      for (final p in e.value.partiler) {
        if (_bozulur(e.key, p)) t += p.miktar * p.maliyet;
      }
    }
    return t;
  }

  /// Bir olay türünün günlük olasılığı (önlem, düzey ve varlık sayısı dahil); aday yoksa 0.
  double riskOlasiligi(RiskTuru t) {
    final k = riskKademe;
    if (k == 0 || (t == RiskTuru.kriz && k < 2)) return 0;
    final n = _rkAdaylar(t).length;
    if (n == 0) return 0;
    final b = t.bilgi;
    var p = b.olasilik * (k == 1 ? 0.5 : 1.0) * sqrt(min(n, 16).toDouble());
    if (b.onlem != null && riskDurumu.onlemler.contains(b.onlem!.index)) p *= b.onlemKalan;
    return p;
  }

  /// 0 düşük, 1 orta, 2 yüksek: aylık olay ihtimaline göre.
  int riskSeviyesi(RiskTuru t) {
    final p = riskOlasiligi(t);
    final ay = 1 - pow(1 - p, 30).toDouble();
    return ay <= 0 ? 0 : (ay < 0.05 ? 0 : (ay < 0.12 ? 1 : 2));
  }

  // --- Günlük akış ---

  void _riskGunu() {
    final r = riskDurumu;
    if (r.tohum == 0) r.tohum = riskTohumuUret(sirketAdi, logo);
    final gun = bugun;
    if (r.sonGun == gun) return;
    r.sonGun = gun;
    final kademe = riskKademe;
    if (kademe == 0 || subeler.isEmpty || gun - r.sonOlayGunu < 3) return;
    if (r.ayHasar >= 0.2 * max(1.0, deger)) return;
    for (final t in RiskTuru.values) {
      final p = riskOlasiligi(t);
      if (p <= 0 || riskZar(r.tohum, gun, t.index) >= p) continue;
      final ad = _rkAdaylar(t);
      final h = ad[min(ad.length - 1, (riskZar(r.tohum, gun, t.index, 1) * ad.length).floor())];
      final b = t.bilgi;
      final siddet = b.hasarMin + (b.hasarMax - b.hasarMin) * riskZar(r.tohum, gun, t.index, 2);
      _rkUygula(t, gun, h, siddet);
      r.sonOlayGunu = gun;
      break;
    }
  }

  /// Kasadan onarım gideri (para eksiye düşmez); ödenen tutarı döndürür.
  double _rkOnarim(double x) => _kalemle('risk', () {
    final y = min(max(0.0, x), max(0.0, para));
    if (y <= 0) return 0;
    para -= y;
    merkez.last.fatura += y;
    return y;
  });

  /// Partilerden [oran] kadarını (tam birim) düşer; kaybın maliyet değerini döndürür.
  double _rkStokKaybi(Stok st, double oran, {bool Function(Parti)? sec}) {
    var deger = 0.0;
    for (final p in [...st.partiler]) {
      if (sec != null && !sec(p)) continue;
      final kayip = min(p.miktar, (p.miktar * oran).roundToDouble());
      if (kayip <= 0) continue;
      p.miktar -= kayip;
      deger += kayip * p.maliyet;
      if (p.miktar < 1e-6) st.partiler.remove(p);
    }
    return deger;
  }

  double _rkSubeStok(Sube s, double oran) {
    _stokEsitle(s);
    final z = _rkStokKaybi(s.urunStok, oran);
    _subeStokGuncelle(s);
    s.buAy.smm += z;
    return z;
  }

  double _rkDepoStok(Depo d, double oran, {bool sadeceBozulan = false}) {
    _depoEsitle(d);
    var z = 0.0;
    for (final e in [...d.urunStok.entries]) {
      z += _rkStokKaybi(e.value, oran, sec: sadeceBozulan ? (p) => _bozulur(e.key, p) : null);
      _depoStokGuncelle(d, e.key);
    }
    merkez.last.smm += z;
    return z;
  }

  double _rkFabrikaStok(Fabrika f, double oran) {
    var z = 0.0;
    for (final mal in [...f.stok.keys]) {
      final m = f.maliyet[mal] ?? 0.0;
      final al = f.cek(mal, (f.adet(mal) * oran).roundToDouble());
      z += al * m;
    }
    merkez.last.smm += z;
    return z;
  }

  /// Sigorta tazminatı (varsa): kasaya girer, zararı (SMM) düşürür. Ödenen tutarı döndürür.
  double _rkTazminat(SigortaTuru? sig, RiskTuru t, double zarar, double varlik) => _kalemle('sigorta', () {
    if (sig == null || zarar <= 0) return 0;
    final p = riskDurumu.police(sig);
    if (p == null || !p.gecerli(bugun) || !sig.bilgi.kapsam.contains(t)) return 0;
    final x = sigortaTazminati(zarar: zarar, varlikDegeri: varlik, teminat: p.teminat, muafiyet: p.muafiyet).roundToDouble();
    if (x <= 0) return 0;
    para += x;
    merkez.last.smm -= x;
    p.hasarlar.add(bugun);
    if (p.hasarlar.length > 6) p.hasarlar.removeAt(0);
    p.hasarsizAy = 0;
    riskDurumu.toplamTazminat += x;
    return x;
  });

  void _rkKaydet(RiskTuru t, _RHedef h, double zarar, double tazminat) {
    final r = riskDurumu;
    r
      ..ayHasar += zarar
      ..toplamHasar += zarar
      ..gecmiseEkle(RiskKaydi(bugun, t.index, h.ad, zarar, tazminat));
    final b = t.bilgi;
    final tutar = zarar > 0 ? ' Zarar ${tl(zarar)}${tazminat > 0 ? ', sigorta ${tl(tazminat)} ödedi' : ''}.' : '';
    _haber('⚠️', '${b.ad}: ${h.ad}.$tutar');
    _bildir();
  }

  void _rkUygula(RiskTuru t, int gun, _RHedef h, double siddet) {
    final r = riskDurumu;
    final dv = max(1.0, deger);
    final onlemli = t.bilgi.onlem != null && r.onlemler.contains(t.bilgi.onlem!.index);
    // Parasal olmayan olaylar.
    switch (t) {
      case RiskTuru.talepDususu:
      case RiskTuru.kriz:
        {
        final plan = r.onlemler.contains(OnlemTuru.acilDurumPlani.index);
        final sure = t == RiskTuru.kriz ? 20 + (riskZar(r.tohum, gun, t.index, 3) * 20).floor() : 7 + (riskZar(r.tohum, gun, t.index, 3) * 8).floor();
        final dusus = siddet * (plan ? 0.6 : 1.0) * (riskKademe <= 1 ? 0.6 : 1.0);
        r
          ..sokBitis = gun + sure
          ..sokCarpan = (1 - dusus).clamp(0.7, 1.0).toDouble()
          ..sokAd = t.bilgi.ad;
        if (t == RiskTuru.kriz) banka.krediNotu = max(350, banka.krediNotu - 30);
        _rkKaydet(t, h, 0, 0);
        return;
        }
      case RiskTuru.krediZorlugu:
        {
        final dusus2 = 20 + (riskZar(r.tohum, gun, t.index, 3) * 30).floor();
        banka.krediNotu = max(350, banka.krediNotu - dusus2);
        _rkKaydet(t, h, 0, 0);
        return;
        }
      default:
        break;
    }
    // Parasal olaylar: zarar tavana kırpılır.
    final ham = siddet * h.deger;
    var zarar = min(ham, hasarTavani(varlik: h.deger, sirketDegeri: dv, kademe: riskKademe));
    zarar = min(zarar, max(0.0, 0.2 * dv - r.ayHasar));
    if (zarar < 50 * endeks || h.deger <= 0) return;
    final oran = zarar / h.deger;
    var gerceklesen = 0.0;
    SigortaTuru? sig;
    switch (t) {
      case RiskTuru.yangin:
        if (h.tip == 's') {
          final s = subeler[h.a];
          gerceklesen = _rkSubeStok(s, oran) + _rkOnarim(oran * s.yatirim);
          sig = SigortaTuru.isletme;
        } else if (h.tip == 'd') {
          final d = depolar[h.a];
          gerceklesen = _rkDepoStok(d, oran) + _rkOnarim(oran * d.yatirim);
          sig = SigortaTuru.depo;
        } else {
          final f = fabrikalar[h.a];
          gerceklesen = _rkFabrikaStok(f, oran) + _rkOnarim(oran * f.yatirim);
          sig = SigortaTuru.fabrika;
        }
      case RiskTuru.hirsizlik:
        if (h.tip == 's') {
          gerceklesen = _rkSubeStok(subeler[h.a], oran);
          sig = SigortaTuru.isletme;
        } else if (h.tip == 'd') {
          gerceklesen = _rkDepoStok(depolar[h.a], oran);
          sig = SigortaTuru.depo;
        } else {
          gerceklesen = _rkFabrikaStok(fabrikalar[h.a], oran);
          sig = SigortaTuru.fabrika;
        }
      case RiskTuru.aracAriza:
        {
          final d = subeler[h.a].mk;
          if (d is! LojistikDurumu || h.b >= d.araclar.length) return;
          d.araclar[h.b].arizali = true;
          gerceklesen = _rkOnarim(zarar);
          sig = SigortaTuru.arac;
        }
      case RiskTuru.fabrikaAriza:
        {
          final f = fabrikalar[h.a];
          final havuzKaybi = min(f.havuz, oran * 0.5 * f.havuz);
          f.havuz -= havuzKaybi;
          merkez.last.smm += havuzKaybi;
          gerceklesen = havuzKaybi + _rkOnarim(oran * f.yatirim);
          sig = SigortaTuru.fabrika;
        }
      case RiskTuru.urunHasari:
        gerceklesen = _rkDepoStok(depolar[h.a], oran);
        sig = SigortaTuru.depo;
      case RiskTuru.bozulma:
        gerceklesen = _rkDepoStok(depolar[h.a], oran, sadeceBozulan: true);
        sig = SigortaTuru.depo;
      case RiskTuru.teslimatGecikme:
        {
          final gun2 = 1 + (riskZar(r.tohum, gun, t.index, 3) * 3).floor();
          for (final v in sevkiyatlar) {
            v.kalan += gun2 * gunSuresi;
          }
          if (eMagaza.acik) {
            eMagaza
              ..gecikmeBitis = bugun + 5
              ..gecikmeEk = gun2.toDouble();
          }
          gerceklesen = _rkOnarim(zarar);
          sig = SigortaTuru.nakliye;
        }
      default:
        return;
    }
    if (gerceklesen <= 0 && t != RiskTuru.aracAriza && t != RiskTuru.teslimatGecikme) {
      _rkKaydet(t, h, 0, 0);
      return;
    }
    final tazminat = _rkTazminat(sig, t, gerceklesen, h.deger);
    if (onlemli) _haber('🛡️', 'Önlemin zararı sınırladı.');
    _rkKaydet(t, h, gerceklesen, tazminat);
  }

  /// Sınama için: türü ilk uygun hedefte verilen şiddetle hemen uygular (tavan, önlem ve sigorta kuralları aynen geçerli).
  @visibleForTesting
  RiskKaydi? riskOlayiZorla(RiskTuru t, {double siddet = 1.0}) {
    final ad = _rkAdaylar(t);
    if (ad.isEmpty) return null;
    final once = riskDurumu.gecmis.isEmpty ? null : riskDurumu.gecmis.first;
    _kalemle('risk', () => _rkUygula(t, bugun, ad.first, siddet));
    final k = riskDurumu.gecmis.isEmpty ? null : riskDurumu.gecmis.first;
    return identical(k, once) ? null : k;
  }

  // --- Poliçeler ---

  /// Poliçe alınabilir mi: kapsanan varlık değeri olmalı. Hata yazısı ya da null.
  String? policeSorunu(SigortaTuru t) {
    if (!riskAcik) return 'Sigorta henüz açılmadı.';
    if (riskDurumu.police(t) != null) return 'Bu poliçe zaten var.';
    if (sigortaDegeri(t) < 5000 * endeks) return 'Sigortalanacak varlık yok.';
    return null;
  }

  String? policeAl(SigortaTuru t, int teminat, int muafiyet) {
    final s = policeSorunu(t);
    if (s != null) return s;
    riskDurumu.policeler.add(Police(t, teminat.clamp(0, 2), muafiyet.clamp(0, 2), bugun));
    _haber('📄', '${t.bilgi.ad} yaptırıldı. Kapsam $sigortaBeklemeGunu gün sonra başlar.');
    _bildir();
    return null;
  }

  /// Teminat ve muafiyeti değiştirir (hasardan sonra 30 gün kilitli, bekleme yeniden başlar).
  String? policeDegistir(SigortaTuru t, int teminat, int muafiyet) {
    final p = riskDurumu.police(t);
    if (p == null) return 'Poliçe yok.';
    if (p.kilitli(bugun)) return 'Hasardan sonra $sigortaAyarKilidi gün ayar değişmez.';
    if (p.teminat == teminat && p.muafiyet == muafiyet) return null;
    if (teminat > p.teminat || muafiyet > p.muafiyet) p.baslangic = bugun;
    p
      ..teminat = teminat.clamp(0, 2)
      ..muafiyet = muafiyet.clamp(0, 2);
    _bildir();
    return null;
  }

  void policeIptal(SigortaTuru t) {
    riskDurumu.policeler.removeWhere((p) => p.tur == t);
    _bildir();
  }

  // --- Ay sonu ---

  /// Ay sonu: primler, hasar sayacı, uyarı ve borç sıkıntısı. [gecikti]: bu ay kredi taksiti ödenemedi.
  void _riskAyi(bool gecikti) {
    final r = riskDurumu;
    r.ayHasar = 0;
    for (final p in r.policeler) {
      final prim = sigortaPrimi(p.tur).roundToDouble();
      if (prim <= 0) continue;
      if (para >= prim) {
        _nakit('sigorta', -prim);
        merkez.last.fatura += prim;
        if (p.askida) {
          p
            ..askida = false
            ..baslangic = bugun;
          _haber('📄', '${p.tur.bilgi.ad} yeniden başladı; kapsam $sigortaBeklemeGunu gün sonra.');
        }
        p.hasarsizAy++;
      } else if (!p.askida) {
        p.askida = true;
        _haber('⚠️', '${p.tur.bilgi.ad} primi ödenemedi: poliçe askıya alındı.');
      }
    }
    if (riskKademe > 0) {
      final yuksek = [for (final t in RiskTuru.values) if (riskSeviyesi(t) == 2 && t.bilgi.onlem != null && !onlemVar(t.bilgi.onlem!)) t];
      if (yuksek.isNotEmpty) _haber('🔔', '${yuksek.first.bilgi.ad} riski yüksek: ${yuksek.first.bilgi.onlem!.bilgi.ad} düşün.');
    }
    _rkBorcAyi(gecikti);
  }

  // --- Borç sıkıntısı, varlık satışı, küçülme, iflas ---

  double get borcToplami => banka.toplamBorc + ticariBorcToplam;
  double get likitVarlik => max(0.0, para) + banka.mevduat + borsa.toplam;

  /// 0 yok, 1 uyarı (gecikme ya da eksi kasa), 2 ağır (art arda sıkıntı), 3 iflas koşulu.
  int get borcSikintisiSeviyesi {
    final r = riskDurumu;
    final var1 = para < 0 || banka.krediler.any((k) => k.gecikme > 0) || banka.kartGecikme > 0 || ticariBorclar.any((b) => b.gecikenGun > 0);
    if (iflasUygun) return 3;
    if (r.sikintiAy >= 2) return 2;
    return var1 || r.sikintiAy >= 1 ? 1 : 0;
  }

  void _rkBorcAyi(bool gecikti) {
    final r = riskDurumu;
    final sikinti = gecikti || para < 0 || ticariBorclar.any((b) => b.gecikenGun > 0) || banka.kartGecikme > 0;
    if (!sikinti) {
      r.sikintiAy = 0;
      return;
    }
    r.sikintiAy++;
    if (r.sikintiAy == 1) {
      _haber('⚠️', 'Ödeme sıkıntısı: Finans > Risk ve sigorta > Borç bölümünden yapılandırma ya da varlık satışı seçebilirsin.');
    }
    if (r.otoSatis && r.sikintiAy >= 2) _rkHaciz();
  }

  /// Aylık taksit yükü eksi mevcut nakit: otomatik satış bu kadarını karşılamaya çalışır.
  double get _borcAcigi => max(0.0, banka.krediler.fold(0.0, (t, k) => t + k.taksit) - max(0.0, para) - 0.0) + max(0.0, -para);

  /// Haciz zinciri: en küçük yeterli varlık (yoksa en büyük) satılır, gelir gecikmiş borca mahsup edilir. Ayda en çok bir varlık.
  void _rkHaciz() {
    final acik = _borcAcigi;
    if (acik <= 0) return;
    final l = varlikSatisListesi(fabrika: false)..sort((a, b) => a.net.compareTo(b.net));
    if (l.isEmpty) return;
    final yeterli = l.where((v) => v.net >= acik).toList();
    final v = yeterli.isNotEmpty ? yeterli.first : l.last;
    if (varlikSat(v.id) != null) return;
    final odenen = riskBorcOde(acik);
    _haber('🏚️', 'Ödenmeyen borç için ${v.ad} satıldı; ${tl(odenen)} borca mahsup edildi.');
  }

  List<VarlikSatisi> varlikSatisListesi({bool fabrika = true}) {
    final l = <VarlikSatisi>[];
    for (var i = 0; i < subeler.length; i++) {
      final s = subeler[i];
      if (s.mulk) l.add(VarlikSatisi('m$i', '${s.ad} binası', mulkSatisTutari(s)));
    }
    for (final m in gayrimenkul.mulkler) {
      l.add(VarlikSatisi('g${m.id}', '${m.tur.bilgi.ad} (${tl(mulkDegeri(m))})', mulkSatisNet(m)));
    }
    if (fabrika) {
      for (final f in fabrikalar) {
        if (fabrikaKapatSorunu(f) == null) l.add(VarlikSatisi('f${f.id}', '${f.ad} (kapatma)', fabrikaKapanisTutari(f)));
      }
    }
    return l;
  }

  /// Seçilen varlığı satar; hata yazısı ya da null.
  String? varlikSat(String id) {
    final no = int.tryParse(id.substring(1));
    if (no == null) return 'Geçersiz varlık.';
    switch (id[0]) {
      case 'm':
        if (no < 0 || no >= subeler.length || !subeler[no].mulk) return 'Bu bina artık satılık değil.';
        mulkSat(subeler[no]);
        return null;
      case 'g':
        final m = gayrimenkul.mulkler.where((x) => x.id == no).firstOrNull;
        if (m == null) return 'Bu gayrimenkul artık yok.';
        return gayrimenkulSat(m);
      case 'f':
        final f = fabrikaBul(no);
        if (f == null) return 'Bu fabrika artık yok.';
        return fabrikaKapat(f) ? null : (fabrikaKapatSorunu(f) ?? 'Fabrika kapatılamadı.');
    }
    return 'Geçersiz varlık.';
  }

  /// Küçülme: şubenin son yükseltmesini geri alır (maliyetin yarısı iade). Hata yazısı ya da null.
  String? subeKucult(Sube s) => _kalemle('yatirim', () {
    if (!subeler.contains(s) || s.seviye <= 1) return 'Şube zaten en küçük boyutta.';
    final u = _bin(temelBuyutme * s.meslek.kademeBilgisi.maliyet * pow(1.8, s.seviye - 2) * endeks);
    s.seviye--;
    if (s.stok > s.kapasite) {
      s.seviye++;
      return 'Önce stoğu azalt: mal yeni kapasiteyi aşıyor.';
    }
    final dus = min(s.yatirim, u), iade = (u * 0.5).roundToDouble();
    s.yatirim -= dus;
    para += iade;
    s.buAy.smm += max(0.0, dus - iade);
    _haber('📉', '${s.ad} küçültüldü: ${tl(iade)} iade.');
    _bildir();
    return null;
  });

  String? depoKucult(Depo d) => _kalemle('yatirim', () {
    if (!depolar.contains(d) || d.seviye <= 1) return 'Depo zaten en küçük boyutta.';
    if (d.doluPalet > depoPaleti * (d.seviye - 1)) return 'Önce depoyu boşalt: mal yeni kapasiteyi aşıyor.';
    final u = _bin(200000 * endeks * pow(1.5, d.seviye - 2));
    d.seviye--;
    final dus = min(d.yatirim, u), iade = (u * 0.5).roundToDouble();
    d.yatirim -= dus;
    para += iade;
    merkez.last.smm += max(0.0, dus - iade);
    _haber('📉', '${d.ad} küçültüldü: ${tl(iade)} iade.');
    _bildir();
    return null;
  });

  /// Yapılandırılabilir (henüz yapılandırılmamış) kredi sayısı.
  int get yapilandirilabilirKredi => banka.krediler.where((k) => !k.yapilandi).length;

  /// Tüm uygun kredileri yapılandırır (vade +12 ay); sayısını döndürür.
  int borcYapilandir() {
    var n = 0;
    for (final k in [...banka.krediler]) {
      if (krediYapilandir(k, 12)) n++;
    }
    return n;
  }

  /// Kredi anaparasına kısmi ödeme (erken kapatma ücreti yok); ödenen tutarı döndürür.
  double _rkKrediOde(Kredi k, double x) => _kalemle('kredi', () {
    x = min(min(x, k.kalan), max(0.0, para));
    if (x <= 0) return 0;
    final eskiTaksit = k.taksit;
    para -= x;
    k.kalan -= x;
    if (k.kalan < 1) {
      banka.krediler.remove(k);
      banka.kapatilanKredi++;
    } else {
      k.taksit = Kredi.taksitHesapla(k.kalan, k.faiz, max(1, k.kalanAy));
    }
    if (x >= eskiTaksit) k.gecikme = 0;
    return x;
  });

  /// Eldeki nakitle borca ödeme: önce gecikmiş krediler, sonra kart, vadesi geçen ticari borç, kalan krediler.
  double riskBorcOde(double tutar) {
    var kalan = min(max(0.0, tutar), max(0.0, para));
    var odenen = 0.0;
    final krediler = [...banka.krediler]..sort((a, b) => b.gecikme.compareTo(a.gecikme));
    for (final k in krediler.where((k) => k.gecikme > 0)) {
      final x = _rkKrediOde(k, min(kalan, k.kalan));
      kalan -= x;
      odenen += x;
    }
    if (banka.kartBorcu > 0 && kalan > 0) {
      final x = min(kalan, banka.kartBorcu);
      _nakit('kart', -x);
      banka.kartBorcu -= x;
      if (banka.kartBorcu < 1) banka.kartGecikme = 0;
      kalan -= x;
      odenen += x;
    }
    for (final b in [...ticariBorclar].where((b) => b.gecikenGun > 0)) {
      final x = min(kalan, b.tutar);
      if (x <= 0) continue;
      _nakit('alim', -x);
      b.tutar -= x;
      if (b.tutar < 1) ticariBorclar.remove(b);
      kalan -= x;
      odenen += x;
    }
    for (final k in krediler.where((k) => k.gecikme == 0 && banka.krediler.contains(k))) {
      if (kalan <= 0) break;
      final x = _rkKrediOde(k, min(kalan, k.kalan));
      kalan -= x;
      odenen += x;
    }
    if (odenen > 0) _bildir();
    return odenen;
  }

  /// İflas başvurusu mümkün mü: borç, likit ve satılabilir varlığın %75'ini aşıyor, sıkıntı sürüyor, soğuma bitti.
  bool get iflasUygun {
    final r = riskDurumu;
    if (borcToplami <= 0 || ay - r.sonIflasAy < iflasSogumaAyi) return false;
    if (r.sikintiAy < 1 && para >= 0) return false;
    final satilabilir = varlikSatisListesi().fold(0.0, (t, v) => t + v.net);
    return borcToplami > (likitVarlik + satilabilir) * 0.75;
  }

  /// Yeniden başlama: varlıklar likide edilir, alacaklılara paylaştırılır, kalan borç silinir. Dükkânlar kalır.
  String? iflasEt() {
    if (!iflasUygun) return 'İflas şartları oluşmadı.';
    final r = riskDurumu;
    // 1. Varlıkları likide et (fabrikalar, gayrimenkul, binalar, mevduat ve yatırımlar).
    for (final v in varlikSatisListesi()) {
      varlikSat(v.id);
    }
    _kalemle('menkul', () {
      para += banka.mevduat;
      banka.mevduat = 0;
    });
    for (final h in borsa.hisseler) {
      if (h.adet > 0) hisseSat(h, h.adet);
    }
    for (final f in borsa.fonlar) {
      if (f.pay > 0) fonSat(f, f.deger);
    }
    // 2. Alacaklılara paylaştır: geçim payı kasada kalır.
    final rezerv = yenidenBaslamaSermayesi(endeks, r.iflasSayisi) * 0.5;
    final odenebilir = max(0.0, para - rezerv);
    final ticari = [...ticariBorclar], krediler = [...banka.krediler];
    final borclar = [for (final b in ticari) b.tutar, for (final k in krediler) k.kalan, banka.kartBorcu];
    final pay = alacakliPaylari(odenebilir, borclar);
    final toplamBorc = borclar.fold(0.0, (t, b) => t + b);
    final odenen = pay.fold(0.0, (t, b) => t + b);
    _nakit('kredi', -odenen);
    // 3. Kalan borç silinir (finans geliri; vergi matrahına girmez).
    merkez.last.finans += max(0.0, toplamBorc - odenen);
    ticariBorclar.clear();
    banka.krediler.clear();
    banka.kartBorcu = 0;
    banka.kartGecikme = 0;
    banka.kartAcik = false;
    banka.krediNotu = min(banka.krediNotu, 250);
    banka.takipBitis = max(banka.takipBitis, ay + iflasKrediYasagiAyi);
    ihaleDurumu.itibar = ihaleDurumu.itibar * 0.5;
    pazarlama.itibar = min(pazarlama.itibar, 35.0);
    r.iflasSayisi++;
    r
      ..sonIflasAy = ay
      ..sikintiAy = 0;
    // 4. Yeniden başlama sermayesi.
    final sermaye = yenidenBaslamaSermayesi(endeks, r.iflasSayisi - 1);
    if (para < sermaye) _nakit('odul', sermaye - para);
    _haber('🔁', 'Yeniden başlama: borçlar tasfiye edildi, dükkânların duruyor. Kredi notun düştü, $iflasKrediYasagiAyi ay kredi verilmez.');
    _bildir();
    return null;
  }

  // --- Kayıt ---

  Map<String, dynamic> _riskKaydi() => riskDurumu.bos ? const {} : {'rk': riskDurumu.toJson()};

  void _riskYukle(Map<String, dynamic> j) => riskDurumu.yukle(j['rk']);
}
