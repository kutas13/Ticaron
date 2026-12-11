// G06: Türkiye ekonomisi, oyun tarafı. İl tablosunun (provinces.dart) oyun hesaplarına bağlandığı yer
// ve illerin yavaş değişen ekonomik büyümesi. Oyun sınıfının parçası.
part of 'game.dart';

/// Kayıtta küçük yer kaplar: yalnızca 1,0'dan ayrılan iller yazılır.
const ilEndeksiEn = 1.5, ilEndeksiAz = 0.75;

extension IlEkonomisiOps on Oyun {
  /// İlin birikmiş ekonomik büyüme endeksi (1: başlangıç). Talep, kira ve gayrimenkulü etkiler.
  double ilEndeksi(int plaka) => ilEndeksiTaban(plaka) * haberEtkisi.ilEndeksi(plaka);

  /// Olay etkisi olmadan, kayıtlı kalıcı endeks.
  double ilEndeksiTaban(int plaka) => ilEkonomiEndeksi[plaka] ?? 1.0;

  /// Şubenin ilinden gelen toplam talep çarpanı: müşteri potansiyeli, sektörel talep, rekabet, büyüme.
  double ilTalebi(Sube s) => ilTalebiSektor(s.il, s.meslek.sektor);

  double ilTalebiSektor(Il il, Sektor sk) => il.talep * il.sektorTalebi(sk) * il.rekabetCarpani * ilEndeksi(il.plaka);

  /// Bu ilde sektörün kârlılık skoru (0-100), büyüme endeksi dahil.
  double ilFirsatSkoru(Il il, Sektor sk) => il.firsatSkoru(sk, buyumeEndeksi: ilEndeksi(il.plaka));

  /// m² fiyatı: arsa ya da gayrimenkul (konut). Enflasyon ve il büyümesiyle artar. G11 (gayrimenkul) bunu kullanır.
  double ilMulkFiyati(int plaka, {bool arsa = false}) {
    final v = ilBul(plaka).veri;
    return (arsa ? v.arsa : v.gayrimenkul) * endeks * pow(ilEndeksi(plaka), 1.5) * haberEtkisi.mulk;
  }

  /// İlin bu yılki büyüme oranı (yüzde): tablo + olay etkisi.
  double ilBuyumeOrani(int plaka) => ilBul(plaka).veri.buyume + (ilBuyumeSokulari[plaka] ?? 0);

  /// Olay etkisi (G08): ilin büyüme oranına geçici puan ekler (yıllık güncellemede yarıya iner).
  void ilBuyumeSoku(int plaka, double puan) {
    ilBuyumeSokulari[plaka] = ((ilBuyumeSokulari[plaka] ?? 0) + puan).clamp(-8.0, 8.0).toDouble();
    _bildir();
  }

  /// Olay etkisi (G08): ilin ekonomi endeksini hemen kaydırır (ör. deprem -0,05, yatırım +0,02).
  void ilEndeksiKaydir(int plaka, double oran) {
    ilEkonomiEndeksi[plaka] = (ilEndeksiTaban(plaka) * (1 + oran)).clamp(ilEndeksiAz, ilEndeksiEn).toDouble();
    _bildir();
  }

  /// İki il arası nakliye ücret çarpanı: liman, havalimanı ve otoyolu iyi uçlar ucuz.
  double lojistikCarpani(int a, int b) => (ilBul(a).nakliyeCarpani + ilBul(b).nakliyeCarpani) / 2;

  /// Yılda bir: her il (büyüme - ülke ortalaması) kadar öne geçer, endeks ortalamaya doğru yavaşça çekilir.
  /// Her yeni yılda bir kez çağrılır (aynı yıl için ikinci çağrı bir sonraki yılı uygular; tekrar işlem yok).
  void ilYillikGuncelle() {
    final yil = max(tarih.yil, ilEkonomiYili + 1);
    for (final il in iller) {
      final p = il.plaka;
      final r = Random(yil * 131 + p);
      final fark = (ilBuyumeOrani(p) - ortalamaBuyume) / 100;
      final eski = ilEndeksiTaban(p);
      final yeni = (eski * (1 + 0.8 * fark + (r.nextDouble() - 0.5) * 0.006) + (1 - eski) * 0.03).clamp(ilEndeksiAz, ilEndeksiEn).toDouble();
      if ((yeni - 1).abs() < 0.0005) {
        ilEkonomiEndeksi.remove(p);
      } else {
        ilEkonomiEndeksi[p] = yeni;
      }
    }
    for (final p in ilBuyumeSokulari.keys.toList()) {
      final y = ilBuyumeSokulari[p]! * 0.5;
      if (y.abs() < 0.1) {
        ilBuyumeSokulari.remove(p);
      } else {
        ilBuyumeSokulari[p] = y;
      }
    }
    ilEkonomiYili = yil;
    _bildir();
  }

  Map<String, dynamic> _ilKaydi() => {
        if (ilEkonomiEndeksi.isNotEmpty || ilBuyumeSokulari.isNotEmpty)
          'ile': {
            // Endeks binde bir, şok onda bir hassasiyetle tam sayı olarak saklanır.
            if (ilEkonomiEndeksi.isNotEmpty) 'e': {for (final e in ilEkonomiEndeksi.entries) '${e.key}': (e.value * 1000).round()},
            if (ilBuyumeSokulari.isNotEmpty) 's': {for (final e in ilBuyumeSokulari.entries) '${e.key}': (e.value * 10).round()},
            'y': ilEkonomiYili,
          },
      };

  void _ilYukle(Map<String, dynamic> j) {
    final x = j['ile'];
    if (x is! Map) return;
    final y = x['y'];
    ilEkonomiYili = y is num ? y.toInt() : 0;
    final e = x['e'], s = x['s'];
    if (e is Map) {
      for (final k in e.entries) {
        final p = int.tryParse('${k.key}'), v = k.value;
        if (p == null || p < 1 || p > 81 || v is! num) continue;
        ilEkonomiEndeksi[p] = (v / 1000).clamp(ilEndeksiAz, ilEndeksiEn).toDouble();
      }
    }
    if (s is Map) {
      for (final k in s.entries) {
        final p = int.tryParse('${k.key}'), v = k.value;
        if (p == null || p < 1 || p > 81 || v is! num) continue;
        ilBuyumeSokulari[p] = (v / 10).clamp(-8.0, 8.0).toDouble();
      }
    }
  }
}
