// Kişisel servet: ev, araba, yat, uçak alma ve satma. Alım o ülkedeki şirketin kasasından ödenir.
part of 'game.dart';

/// Satışta alıcıya verilen pay (komisyon ve pazarlık).
const servetSatisKesintisi = 0.06;

extension ServetOps on Oyun {
  /// İlanın bugünkü fiyatı (TL karşılığı).
  double servetFiyati(ServetUrunu u) => (u.ulke == 'DE' ? u.fiyat * avroKuru : u.fiyat * endeks).roundToDouble();

  /// Sahip olunan varlıkların bugünkü toplam değeri.
  double get servetDegeri => servet.fold(0.0, (t, v) => t + v.deger(bugun));

  /// Şirket değeri + kişisel servet: sıralamada kullanılan toplam.
  double get toplamServet => deger + servetDegeri;

  /// Bütün şirketlerin saniyelik tahmini kârı (TL): sıralama oyuncu yokken bununla ilerler.
  double get saniyelikKazanc {
    var t = 0.0;
    for (final k in acikUlkeler) {
      final s = ulkeSirketi(k)!;
      t += ulkedeCalis(k, () => s.subeler.fold(0.0, (a, x) => a + max(0.0, s.subeAylikKar(x))));
    }
    return t / aySuresi;
  }

  /// Alınamıyorsa nedeni.
  String? servetAlmaEngeli(ServetUrunu u) {
    final s = ulkeSirketi(u.ulke);
    if (s == null) return '${pazarUlkesi(u.ulke).ad}\'da şirketin yok.';
    if (s.para < servetFiyati(u)) return '${pazarUlkesi(u.ulke).ad} kasasında yeterli para yok.';
    return null;
  }

  bool servetAl(ServetUrunu u) {
    if (servetAlmaEngeli(u) != null) return false;
    final s = ulkeSirketi(u.ulke)!;
    final f = servetFiyati(u);
    ulkedeCalis(u.ulke, () => s._pesin(() => s._nakit('servet', -f)));
    servet.add(ServetVarligi(u.id, f, bugun));
    _haber('🛍️', '${u.ad} artık senin.');
    s._bildir();
    _bildir();
    return true;
  }

  /// Satınca o ülkedeki şirket kasasına geçecek tutar.
  double servetSatisBedeli(ServetVarligi v) => (v.deger(bugun) * (1 - servetSatisKesintisi)).roundToDouble();

  bool servetSat(ServetVarligi v) {
    final u = v.urun;
    if (u == null || !servet.contains(v)) return false;
    final s = ulkeSirketi(u.ulke) ?? this;
    final b = servetSatisBedeli(v);
    servet.remove(v);
    ulkedeCalis(s.ulke, () => s._pesin(() => s._nakit('servet', b)));
    s._bildir();
    _bildir();
    return true;
  }
}
