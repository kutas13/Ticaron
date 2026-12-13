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

  /// Sıradaki ödemeler, en yakını başta. Fatura ve vergi ay sonunda kesilir.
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
    final mal = <int, double>{};
    for (final b in ticariBorclar) {
      mal[b.vadeGunu] = (mal[b.vadeGunu] ?? 0) + b.tutar;
    }
    return [
      if (gecikenMaas > 0) YaklasanOdeme('Ödenmemiş maaş', gecikenMaas, 0),
      YaklasanOdeme('Maaşlar', maas, gunSonra(maasGunu, maasAyi == ay)),
      YaklasanOdeme('Kiralar', kira, gunSonra(kiraGunu, kiraAyi == ay)),
      for (final e in mal.entries) YaklasanOdeme('Mal ödemesi', e.value, max(0, e.key - bugun)),
      YaklasanOdeme('Faturalar (+ vergi)', fatura, aySonu),
      YaklasanOdeme('Kredi taksiti', taksit, aySonu),
    ].where((x) => x.tutar >= 1).toList()
      ..sort((a, b) => a.kalan.compareTo(b.kalan));
  }
}
