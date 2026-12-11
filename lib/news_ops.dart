// G08: Ekonomi haberleri ve dinamik olaylar, oyun tarafı. Küresel olaylar tarihten deterministik üretilir (news.dart),
// burada oyuna bağlanır: başlangıç etkileri, kademeli güç, birleşik etki önbelleği, haber geçmişi, kayıt.
// Oyun sınıfının parçası.
part of 'game.dart';

extension HaberOps on Oyun {
  /// Aktif olayların kademeli gücünü ve birleşik etkiyi (maaş, kira, elektrik, faiz, il endeksi...) yeniler.
  /// Günde bir ve olay listesi değişince çağrılır; bitince etkiler kendiliğinden normale döner.
  void haberEtkisiniYenile() {
    for (final o in olaylar) {
      o.guc = olayGucu(o, bugun);
    }
    haberEtkisi = HaberEtkisi.hesapla(olaylar);
    banka
      ..olayFaizi = haberEtkisi.faiz
      ..olayEnflasyon = haberEtkisi.enflasyon;
  }

  /// Bugün başlayan küresel olayları listeye ekler (aynı tipten süren olay varsa eklenmez).
  void _kuresselOlaylariAl(List<Olay> yeni) {
    for (final o in kuresselOlaylar(bugun)) {
      if (olaylar.any((x) => x.id == o.id) || yeni.any((x) => x.id == o.id)) continue;
      yeni.add(o);
    }
  }

  /// Küresel olay başladığında bir kez çalışır: haber geçmişine yazar, borsaya/ekonomiye tek seferlik etkiler uygular.
  /// Döndürdüğü değer borsa piyasa şoku; sektör etkileri [sektorEtkisi]'ne yazılır.
  double _haberBaslangici(Olay o, Map<String, double> sektorEtkisi) {
    final s = o.siddet;
    if (o.tip.kuresel) {
      haberGecmisi.insert(0, HaberKaydi(bugun, 0, o.id, bitis: o.bitis, il: o.il ?? -1, urun: o.urun ?? '', siddet: s));
      while (haberGecmisi.length > haberGecmisSiniri) {
        haberGecmisi.removeLast();
      }
    }
    var soku = 0.0;
    switch (o.id) {
      case 'kur':
        banka.sok(0.025 * s, 0.03 * s);
        borsa.kurSoku();
        soku -= 0.04;
      case 'enflasyon':
        banka.sok(0, 0.02 * s);
        soku -= 0.02 * s;
      case 'durgunluk':
        soku -= 0.03;
      case 'canlanma':
        soku += 0.02;
      case 'kuraklik':
        sektorEtkisi['Tarım ve hayvancılık'] = -0.04;
        if (o.il != null) ilBuyumeSoku(o.il!, o.tip.buyume * s);
      case 'bugday':
        sektorEtkisi['Tarım ve hayvancılık'] = -0.03;
        sektorEtkisi['Yeme içme'] = -0.015;
      case 'bereket':
        sektorEtkisi['Tarım ve hayvancılık'] = 0.03;
      case 'akaryakit':
        sektorEtkisi['Otomotiv ve ulaşım'] = -0.03;
        sektorEtkisi['Enerji ve maden'] = 0.04;
      case 'elektrik':
        sektorEtkisi['Enerji ve maden'] = 0.03;
      case 'turizm':
        sektorEtkisi['Turizm'] = 0.03;
        if (o.il != null) ilBuyumeSoku(o.il!, o.tip.buyume * s);
      case 'tekstil':
        sektorEtkisi['Sanayi ve zanaat'] = 0.02;
      case 'insaat':
        sektorEtkisi['İnşaat ve emlak'] = -0.02;
      case 'asgari':
        sektorEtkisi['Perakende'] = 0.01;
      case 'faizIndirimi':
        soku += 0.02;
        sektorEtkisi['Finans'] = -0.01;
      case 'faizArtisi':
        soku -= 0.02;
        sektorEtkisi['Finans'] = 0.015;
      case 'tesvik':
        sektorEtkisi['İnşaat ve emlak'] = 0.02;
        for (final il in olayIlleri(o)) {
          ilBuyumeSoku(il, o.tip.buyume * s);
        }
      case 'yilbasi' || 'ramazanBayrami':
        sektorEtkisi['Perakende'] = 0.02;
        sektorEtkisi['Turizm'] = 0.02;
      case 'viral':
        viralOldu = true;
      case 'denetim':
        _denetim();
    }
    return soku;
  }

  /// Yeni bir 6 günlük pencerede, o pencerenin en güçlü ön haberini (kesin olmayan sinyal) haber akışına yazar.
  void _ongoruHaberi() {
    final d = bugun ~/ haberPencere;
    if (d == _haberDonemi) return;
    _haberDonemi = d;
    final l = ongoruler(bugun, ufuk: 1).where((x) => x.olasilik >= 55).toList();
    if (l.isEmpty) return;
    l.sort((a, b) => b.olasilik.compareTo(a.olasilik));
    final x = l.first;
    _haber('🔮', 'Ön haber (oyun içi, kesin değil): ${x.ipucu} Olasılık %${x.olasilik}: ${x.tip.ad.toLowerCase()}.');
  }

  /// Bu ay sonuna kadar etkisi süren haber sayısı (küresel).
  int get aktifHaberSayisi => olaylar.where((o) => o.tip.kuresel).length;

  /// Gerçek oyuncu verisinden türeyen haber: bir pazar hücresindeki rakipler artık görünmüyor (iflas, kapanış ya da
  /// uzun süredir faaliyet yok). Yalnızca gerçek veri varsa üretilir; yapay zekâ rakip yoktur.
  void _gercekRakipHaberleri(Map<int, PazarHucresi> eski) {
    for (final a in pazarHucrelerim) {
      final e = eski[a], y = pazar.hucreler[a];
      if (e == null || !e.rakipVar || (y != null && y.rakipVar)) continue;
      final il = a ~/ 100, sk = a % 100;
      final ad = !e.benLider && e.lider != null && e.lider!.isNotEmpty ? e.lider! : 'Bir rakip oyuncu';
      final metin =
          '$ad (gerçek oyuncu), ${ilBul(il).ad} ${sektorler[sk].ad.toLowerCase()} pazarından çekildi: iflas, kapanış ya da uzun süredir faaliyet yok. Bu pazarda rekabet gevşedi.';
      if (haberGecmisi.any((h) => h.tur == 1 && h.gun == bugun && h.metin == metin)) continue;
      haberGecmisi.insert(0, HaberKaydi(bugun, 1, 'rakip', il: il, metin: metin));
      _haber('🏚️', metin);
    }
    while (haberGecmisi.length > haberGecmisSiniri) {
      haberGecmisi.removeLast();
    }
  }

  Map<String, dynamic> _haberKaydi() => {
        'g8': {
          'o': [for (final o in olaylar) if (o.tip.kuresel) o.toJson()],
          'h': [for (final h in haberGecmisi.take(haberGecmisSiniri)) h.toJson()],
          'd': _haberDonemi,
        },
      };

  void _haberYukle(Map<String, dynamic> j) {
    final x = j['g8'];
    if (x is Map) {
      for (final e in (x['o'] as List? ?? const [])) {
        final o = e is List ? Olay.dene(e) : null;
        if (o != null && !olaylar.any((k) => k.id == o.id)) olaylar.add(o);
      }
      for (final e in (x['h'] as List? ?? const [])) {
        final k = HaberKaydi.dene(e);
        if (k != null && haberGecmisi.length < haberGecmisSiniri) haberGecmisi.add(k);
      }
      final d = x['d'];
      _haberDonemi = d is int ? d : -1;
    } else {
      // G08'den önceki kayıt: o gün etkisi süren küresel olaylar tarihten yakalanır.
      for (final o in aktifKuresel(bugun)) {
        if (!olaylar.any((k) => k.id == o.id)) olaylar.add(o);
      }
    }
    olaylar.removeWhere((o) => o.bitis <= bugun && o.tip.kuresel);
    haberEtkisiniYenile();
  }
}

extension HaberGostergeleri on Oyun {
  /// Aktif olayların toplam nakliye ücreti çarpanı.
  double get nakliyeEtkisi => olaylar.fold(1.0, (t, o) => t * o.nakliyeUcreti);

  /// Bu olaydan etkilenen dükkân sayısı.
  int olaydanEtkilenenSube(Olay x) => [for (var i = 0; i < subeler.length; i++) if (x.ilgili(subeler[i].meslek, subeler[i].plaka, i)) i].length;
}
