// Yaklaşan ödemeler ve sade modda mal alımının aylık hesaba yazılması.
part of 'game.dart';

/// [kalan]: kaç oyun günü (1 gün = 1 gerçek dakika) sonra ödeneceği.
class YaklasanOdeme {
  final String ad;
  final double tutar;
  final int kalan;
  const YaklasanOdeme(this.ad, this.tutar, this.kalan);
}

extension OdemeOps on Oyun {
  /// Peşin sipariş sade modda tedarikçi hesabına yazılır; limit dolduysa kasadan ödenir.
  bool hesabaYazilir(Teklif t) => sadeMod && t.vade == 0 && ticariBorcToplam + t.pesinOdeme <= ticariBorcLimiti;

  /// Mal ödemesinin yapılacağı sıradaki gün ([bugun] cinsinden).
  int get siradakiMalGunu {
    final g = (ay - 1) * 30 + malGunu - 1;
    return g > bugun ? g : g + 30;
  }

  /// Sade modda gün içinde kasadan para çıkmaz: tutar hesaba yazıldıysa true döner.
  bool _yazildi(double t) {
    if (!sadeMod) return false;
    if (_ayKapaniyor) {
      _faturaBekleyen += t;
      return true;
    }
    if (!_yazKipi || !Oyun._yazilirKalemler.contains(_kalem)) return false;
    // Kasa ve limitin karşılayamayacağı kadar borç birikmesin.
    if (ticariBorcToplam + _giderBekleyen + t > ticariBorcLimiti + max(0.0, _para)) return false;
    _giderBekleyen += t;
    return true;
  }

  /// Bekleyen giderleri sıradaki ödeme gününe borç olarak yazar.
  void _hesabiIsle() {
    if (_giderBekleyen > 0) _hesabaYaz('gider', _giderBekleyen);
    if (_faturaBekleyen > 0) _hesabaYaz('fatura', _faturaBekleyen);
    _giderBekleyen = _faturaBekleyen = 0;
  }

  /// [f] içindeki mal ve nakliye giderleri peşin ödenmez, hesaba yazılır.
  T _yazarak<T>(T Function() f) {
    final onceki = _yazKipi;
    _yazKipi = true;
    try {
      return f();
    } finally {
      _yazKipi = onceki;
      if (!onceki) _hesabiIsle();
    }
  }

  /// Ödeme günü gelen tutarlar: [f] kasadan gerçekten öder.
  void _pesin(void Function() f) {
    final (y, k) = (_yazKipi, _ayKapaniyor);
    _yazKipi = _ayKapaniyor = false;
    try {
      f();
    } finally {
      _yazKipi = y;
      _ayKapaniyor = k;
    }
  }

  /// Aynı firmanın aynı gündeki alımları tek borçta toplanır.
  int _hesabaYaz(String firma, double tutar) {
    final vade = siradakiMalGunu;
    for (final b in ticariBorclar) {
      if (b.firma == firma && b.vadeGunu == vade && b.gecikenGun == 0) {
        b.tutar += tutar;
        return b.id;
      }
    }
    final id = ++_kimlikSayaci;
    ticariBorclar.add(TicariBorc(id, firma, tutar, vade));
    return id;
  }

  /// Sıradaki ödemeler, en yakını başta.
  List<YaklasanOdeme> yaklasanOdemeler() {
    int gunSonra(int gun, bool odendi) => gun - ayGunu + (odendi || gun < ayGunu ? 30 : 0);
    final aySonu = 31 - ayGunu;
    final maas = maasBorcu +
        subeler.fold(0.0, (t, s) => t + aylikMaas(s)) +
        merkezMaasi +
        fabrikalar.fold(0.0, (t, f) => t + fabrikaKadroMaasi(f)) +
        depolar.fold(0.0, (t, d) => t + depoMaas(d));
    final kira = subeler.fold(0.0, (t, s) => t + aylikKira(s)) + depolar.fold(0.0, (t, d) => t + depoKira(d));
    final fatura = subeler.fold(0.0, (t, s) => t + aylikFatura(s)) + depolar.fold(0.0, (t, d) => t + depoEnerji(d));
    final taksit = banka.krediler.where((k) => k.odenenAy != ay).fold(0.0, (t, k) => t + k.taksit);
    final hesap = <(String, int), double>{};
    for (final b in ticariBorclar) {
      final ad = switch (b.firma) { 'fatura' => 'Fatura, vergi, taksit', 'gider' => 'İşletme giderleri', _ => 'Mal ödemesi' };
      hesap[(ad, b.vadeGunu)] = (hesap[(ad, b.vadeGunu)] ?? 0) + b.tutar;
    }
    // Ay sonunda çıkan fatura ve taksit, sonraki ayın ödeme gününde ödenir.
    final faturaGunu = sadeMod ? aySonu + malGunu - 1 : aySonu;
    return [
      if (gecikenMaas > 0) YaklasanOdeme('Ödenmemiş maaş', gecikenMaas, 0),
      YaklasanOdeme('Maaşlar', maas, gunSonra(maasGunu, maasAyi == ay)),
      YaklasanOdeme('Kiralar', kira, gunSonra(kiraGunu, kiraAyi == ay)),
      for (final e in hesap.entries) YaklasanOdeme(e.key.$1, e.value, max(0, e.key.$2 - bugun)),
      YaklasanOdeme('Gelecek faturalar (+ vergi)', fatura, faturaGunu),
      YaklasanOdeme('Gelecek kredi taksiti', taksit, faturaGunu),
    ].where((x) => x.tutar >= 1).toList()
      ..sort((a, b) => a.kalan.compareTo(b.kalan));
  }
}
