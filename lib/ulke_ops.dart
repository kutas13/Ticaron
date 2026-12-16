// Yabancı ülke şirketleri: açma, ülkeler arası para transferi.
part of 'game.dart';

extension UlkeOps on Oyun {
  /// Yabancı şirketlerin toplam değeri (ana şirket değerine eklenir).
  double get yanSirketDegeri {
    var t = 0.0;
    for (final e in yanSirketler.entries) {
      t += ulkedeCalis(e.key, () => e.value.deger);
    }
    return t;
  }

  /// Bu ülkede şirket var mı (ana şirketin ülkesi her zaman açık).
  bool ulkeAcik(String kod) => kod == ulke || yanSirketler.containsKey(kod);

  /// [kod] ülkesindeki şirket; yoksa null.
  Oyun? ulkeSirketi(String kod) => kod == ulke ? this : yanSirketler[kod];

  /// Açık ülkeler, ana şirket önce.
  List<String> get acikUlkeler => [ulke, ...yanSirketler.keys];

  /// Ülke açılamıyorsa nedeni; açılabiliyorsa null.
  String? ulkeAcmaEngeli(PazarUlkesi u) {
    if (ulkeAcik(u.kod)) return '${u.ad} zaten açık.';
    if (patronSeviyesi < u.seviye) return 'Seviye ${u.seviye} gerekli (şu an ${patronSeviyesi}).';
    if (deger < u.deger) return 'Şirket değerin en az ${tl(u.deger)} olmalı.';
    if (para < u.bedel) return 'Açılış için kasada ${tl(u.bedel)} gerekli.';
    return null;
  }

  /// Ülkeyi açar: bedel ödenir, o ülkede ilk dükkanıyla yeni bir şirket kurulur.
  /// Bedelin bir kısmı yeni şirkete başlangıç sermayesi olarak geçer.
  bool ulkeAc(PazarUlkesi u, Meslek meslek, Il il) {
    if (ulkeAcmaEngeli(u) != null || bolgeUlkesi(il.plaka) != u.kod) return false;
    _pesin(() => _nakit('ulke', -u.bedel));
    final sermaye = (u.bedel * 0.25).roundToDouble();
    final y = ulkedeCalis(u.kod, () {
      final y = Oyun.yeni(sirketAdi, logo, meslek, il, sube.zincir, rastgele: Random(_r.nextInt(1 << 31)));
      y
        ..ulke = u.kod
        ..sadeMod = true
        ..canliEtkinlik = false
        ..kasaZamani = DateTime.now().millisecondsSinceEpoch;
      y.banka.endeks = banka.endeks;
      y._para = sermaye;
      y.muhasebe.kasaBasi = sermaye;
      y.enYuksekDeger = y.deger;
      y.degerGecmisi
        ..clear()
        ..add(y.deger);
      return y;
    });
    yanSirketler[u.kod] = y;
    _haber(u.bayrak, '${u.ad} şirketin kuruldu. İlk dükkanın ${il.ad}\'da açıldı.');
    _bildir();
    return true;
  }

  /// [kaynak] ülkeden [hedef] ülkeye [tutar] (TL karşılığı) gönderir. Hedefe masraf düşülerek geçer.
  /// Hata varsa nedenini döndürür.
  String? paraGonder(String kaynak, String hedef, double tutar) {
    final a = ulkeSirketi(kaynak), b = ulkeSirketi(hedef);
    if (a == null || b == null || kaynak == hedef) return 'Geçersiz ülke.';
    if (tutar < 1000) return 'Tutar çok küçük.';
    if (a.para < tutar) return 'Kasada yeterli para yok.';
    final masraf = transferMasrafi(kaynak, hedef, tutar);
    ulkedeCalis(kaynak, () => a._pesin(() => a._nakit('ulke', -tutar)));
    ulkedeCalis(hedef, () => b._pesin(() => b._nakit('ulke', tutar - masraf)));
    a._bildir();
    b._bildir();
    return null;
  }

  /// Transfer masrafı: yabancı ülke tarafının banka ve kur masrafı.
  double transferMasrafi(String kaynak, String hedef, double tutar) =>
      (tutar * max(pazarUlkesi(kaynak).transferMasrafi, pazarUlkesi(hedef).transferMasrafi)).roundToDouble();
}
