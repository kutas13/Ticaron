// G15: Şirket satın alma, ortaklık, birleşme, holding, temettü ve halka arz (çok oyunculu).
// Hedef şirket, alıcı, ortak ve borsa yatırımcısı GERÇEK oyunculardır; yapay zekâ şirket yoktur.
// Kurallar supabase/ortaklik.sql'de doğrulanır (bu dosyadaki formüller onun aynısıdır). Para yalnız sunucudaki
// ticaret hesabı (G09) ve teklif emaneti üzerinden akar.
//
// Model: her oyuncunun şirketi kendi cihazında işler; sunucu şirketin hisse defterini tutar (1.000.000 hisse).
// Pay almak hedef oyuncunun kaydına dokunmaz: o oynamaya devam eder, satışı kendisi onaylar ve ortaklarına
// her oyun ayı kârından temettü öder. Şirket değerinde paylar özkaynak yöntemiyle (pay x hedefin doğrulanmış değeri)
// bir kez sayılır; kurucunun değerinden dış ortakların payı düşülür (toplam servet korunur, çifte sayım yok).
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'data.dart';
import 'game.dart';
import 'trade.dart';

// --- Saf kurallar (supabase/ortaklik.sql ile aynı) ---

/// Bir şirketin başlangıç hisse adedi.
const ortHisseAdedi = 1000000;

/// Kademeli açılış: ekran 25 Mn en yüksek değer + 3 şubede görünür. Sunucu sınırları: pay almak 20 Mn, hedef 5 Mn,
/// borsadan almak 5 Mn, halka arz 100 Mn + 5 şube.
const ortAcilisDegeri = 25000000.0, ortAcilisSube = 3;
const ortAlimDegeri = 20000000.0, ortHedefDegeri = 5000000.0, ortBorsaDegeri = 5000000.0, ortArzDegeri = 100000000.0, ortArzSube = 5;

/// Temettü oranı sınırı ve varsayılanı.
const ortEnCokTemettu = 0.6, ortVarsayilanTemettu = 0.3;

/// Değerleme = net değer + min(aylık kâr x 24, net değer x 1,5).
double ortDegerleme(double deger, double aylikKar) {
  final d = max(0.0, deger);
  return _yuvarla(d + min(max(0.0, aylikKar) * 24, d * 1.5));
}

/// Sunucunun doğruladığı değer: bildirilen, hesap yaşı tavanı (10 Mn x 2^(gün/3)) ve önceki değerden zaman tavanı
/// (günde en çok %25, en az 1 Mn tabandan) değerlerinin en küçüğü. Düşüş hemen kabul edilir.
double ortDogrula(double bildirilen, double? onceki, double saat, double yasGun) {
  final yas = 10000000 * pow(2, yasGun.clamp(0.0, 90.0) / 3);
  final zaman = onceki == null ? double.infinity : max(onceki, 1000000.0) * (1 + 0.25 * max(0.0, saat) / 24);
  return _yuvarla(max(0.0, [max(0.0, bildirilen), yas.toDouble(), zaman].reduce(min)));
}

/// İşlem sonrası hisse fiyatı: alış yükseltir, satış düşürür (etki = min(%15, 8 x adet / toplam)).
double ortIslemFiyati(double fiyat, num adet, num toplam, {required bool alis}) =>
    _yuvarla4(fiyat * (1 + (alis ? 1 : -1) * min(0.15, 8 * adet / max(1, toplam))));

/// Performans: değerleme değişince fiyat kısmen tepki verir (üs 0,6) ve %10 adile çekilir.
double ortPerformans(double fiyat, double eskiAdil, double yeniAdil) {
  if (eskiAdil <= 0 || fiyat <= 0) return _yuvarla4(yeniAdil);
  return _yuvarla4(0.9 * fiyat * pow(max(yeniAdil, 0.0001) / eskiAdil, 0.6) + 0.1 * yeniAdil);
}

/// Fiyat adil fiyatın 0,25-4 katında kalır.
double ortFiyatSinirla(double fiyat, double adil) => _yuvarla4(min(max(fiyat, adil * 0.25), max(adil * 4, 0.0001)));

/// Pay teklifinde izin verilen fiyat aralığı (adil fiyatın %50'si - 3 katı).
(double, double) ortFiyatBandi(double adil) => (adil * 0.5, adil * 3);

/// Pay oranına göre ilişki türü.
String ortaklikTuru(double pay) => pay > 0.5 ? 'Bağlı ortaklık' : (pay >= 0.2 ? 'İştirak' : 'Finansal yatırım');

/// Temettü dağıtımı (sunucuyla aynı): dış ortakların payı (+ eski borç) kurucunun bakiyesinden ödenebildiği kadar,
/// pay oranıyla ve kuruşa aşağı yuvarlanarak ödenir. Dönüş: (ortak → tutar, yeni temettü borcu).
(Map<String, double>, double) ortTemettuDagilimi(double toplam, Map<String, int> adetler, int toplamAdet, String kurucu, double bakiye, double borc) {
  final dis = {for (final e in adetler.entries) if (e.key != kurucu && e.value > 0) e.key: e.value};
  final disAdet = dis.values.fold(0, (t, x) => t + x);
  if (disAdet <= 0) return (const {}, 0.0);
  final gereken = _yuvarla(max(0.0, toplam) * disAdet / max(1, toplamAdet)) + max(0.0, borc);
  final odenecek = min(max(0.0, bakiye), gereken);
  final out = <String, double>{};
  var odenen = 0.0;
  for (final k in dis.keys.toList()..sort()) {
    final x = (odenecek * dis[k]! / disAdet * 100).floorToDouble() / 100;
    if (x > 0) {
      out[k] = x;
      odenen += x;
    }
  }
  return (out, _yuvarla(gereken - odenen));
}

/// Birleşmede kurucuya verilecek yeni hisse: A hisse adedi x (B değerlemesi x (1 + prim) x kurucunun B payı) / A değerlemesi.
int ortBirlesmeAdedi(int aToplam, double aBilesik, double bBilesik, double prim, double kurucuPayi) =>
    (aToplam * bBilesik * (1 + prim.clamp(0.0, 0.3)) * kurucuPayi.clamp(0.0, 1.0) / max(1.0, aBilesik)).round();

double _yuvarla(double x) => (x * 100).roundToDouble() / 100;
double _yuvarla4(double x) => (x * 10000).roundToDouble() / 10000;

String ortHataMesaji(String kod) => switch (kod) {
      'giris_yok' => 'Ortaklık işlemleri için giriş yapmalısın.',
      'engelli' => 'Hesabın engellenmiş.',
      'sirket_yok' => 'Şirket sunucuda bulunamadı (biraz oynayınca değerleme bildirimi gider).',
      'veri_gecersiz' => 'Değerleme verisi geçersiz.',
      'kendine' => 'Kendi şirketinle işlem yapamazsın.',
      'payDegeriyetersiz' => 'Şirket değerin bu işlem için yetmiyor.',
      'yeni_hesap' => 'Hesabın çok yeni; 3 gün sonra tekrar dene.',
      'hedef_yeni' => 'Şirket sunucuda henüz yeni (en az 3 gün, halka arz için 7 gün).',
      'hedef_kucuk' => 'Hedef şirketin değeri en az 5 Mn olmalı.',
      'adet_gecersiz' => 'Hisse adedi geçersiz.',
      'pay_yetersiz' => 'Satıcının bu kadar hissesi yok.',
      'fiyat_bandi' => 'Fiyat izin verilen aralığın dışında.',
      'dongusel' => 'Bu şirket zaten (dolaylı) senin ortağın; döngüsel sahiplik yapılamaz.',
      'bekleme' => 'Bu şirketin kontrolü yakında el değiştirdi; 3 gün beklemelisin.',
      'teklif_sinir' => 'En çok 5 açık teklifin olabilir.',
      'zaten_var' => 'Bu işlem için zaten açık bir kaydın var.',
      'bakiye_yetersiz' => 'Ticaret hesabında yeterli para yok.',
      'gunluk_sinir' => 'Bugünkü alım sınırına ulaştın.',
      'yetki_yok' => 'Bu işlem için yetkin yok.',
      'teklif_kapali' => 'Teklif artık açık değil.',
      'kilitli' => 'Yeni alınan hisseler 24 saat satılamaz.',
      'birlesme_sart' => 'Birleşme için hedefte başka ortak ya da borsada satış olmamalı.',
      'birlesme_oran' => 'Birleşme oranı hesaplanamadı.',
      'prim_gecersiz' => 'Prim %0-30 olmalı.',
      'sube_yetersiz' => 'Halka arz için en az $ortArzSube şube gerekir.',
      'temettu_borcu' => 'Önce ödenmemiş temettüyü öde.',
      'kosul_gecersiz' => 'Koşullar sınırların dışında.',
      'halka_acik_degil' => 'Şirket borsada değil.',
      'emir_yok' => 'Bu fiyattan satışta hisse yok.',
      'emir_sinir' => 'En çok 5 satış emrin olabilir.',
      'erken' => 'Bu ayın temettüsü zaten dağıtıldı.',
      'holding_sinir' => 'Holdinge en çok 30 şirket bağlanabilir.',
      'pay_tutarsiz' => 'Hisse defteri tutarsız; işlem yapılmadı.',
      'anahtar_gecersiz' || 'anahtar_cakisma' => 'İşlem anahtarı geçersiz; tekrar dene.',
      'metin_uzun' => 'Mesaj çok uzun.',
      'uygunsuz' => 'Mesaj uygunsuz.',
      _ => 'İşlem yapılamadı ($kod).',
    };

double _n(dynamic x) => x is num ? (x.isFinite ? x.toDouble() : 0) : (x is String ? double.tryParse(x) ?? 0 : 0);
int _t(dynamic x) => _n(x).round();
String _s(dynamic x) => x is String ? x : '';

// --- Sunucu verisi (kaydedilmez) ---

class OrtOrtak {
  final String id, ad;
  final int adet;
  const OrtOrtak(this.id, this.ad, this.adet);
}

class OrtEmir {
  final int id, adet;
  final double fiyat;
  final bool arz, benim;
  final String sirket, sirketAd;
  const OrtEmir(this.id, this.adet, this.fiyat, this.arz, this.benim, {this.sirket = '', this.sirketAd = ''});
  factory OrtEmir.fromJson(Map j) =>
      OrtEmir(_t(j['id']), _t(j['adet']), _n(j['fiyat']), j['arz'] == true, j['benim'] == true, sirket: _s(j['sirket']), sirketAd: _s(j['sirket_ad']));
}

class OrtSirket {
  final String id, ad, kontrol, kontrolAd, holding, holdingAd;
  final int il, toplamAdet, kurucuAdet, benimAdet, sube, sektor, satista;
  final double deger, degerleme, bilesik, adil, fiyat, ciro, kar, borc, temettuOrani, temettuBorcu, toplamTemettu, temettu30, degisim, yasGun;
  final double? enUcuz;
  final bool halkaAcik, uygun;
  final DateTime? kilit, kontrolBekleme;
  final List<OrtOrtak> ortaklar;
  final List<double> gecmis;
  final List<OrtEmir> emirler;
  const OrtSirket(this.id, this.ad, this.kontrol, this.kontrolAd, this.holding, this.holdingAd, this.il, this.toplamAdet, this.kurucuAdet, this.benimAdet,
      this.sube, this.sektor, this.satista, this.deger, this.degerleme, this.bilesik, this.adil, this.fiyat, this.ciro, this.kar, this.borc, this.temettuOrani,
      this.temettuBorcu, this.toplamTemettu, this.temettu30, this.degisim, this.yasGun, this.enUcuz, this.halkaAcik, this.uygun, this.kilit, this.kontrolBekleme,
      this.ortaklar, this.gecmis, this.emirler);

  double get benimPay => toplamAdet <= 0 ? 0 : benimAdet / toplamAdet;
  double get kurucuPay => toplamAdet <= 0 ? 0 : kurucuAdet / toplamAdet;
  double get piyasaDegeri => fiyat * toplamAdet;

  factory OrtSirket.fromJson(Map j) => OrtSirket(
        _s(j['id']),
        _s(j['ad']),
        _s(j['kontrol']),
        _s(j['kontrol_ad']),
        _s(j['holding']),
        _s(j['holding_ad']),
        _t(j['il']),
        max(1, _t(j['toplam_adet'])),
        _t(j['kurucu_adet']),
        _t(j['benim_adet']),
        _t(j['sube']),
        _t(j['sektor']),
        _t(j['satista']),
        _n(j['deger']),
        _n(j['degerleme']),
        _n(j['bilesik']) > 0 ? _n(j['bilesik']) : _n(j['degerleme']),
        _n(j['adil']),
        _n(j['fiyat']),
        _n(j['ciro']),
        _n(j['kar']),
        _n(j['borc']),
        _n(j['temettu_orani']),
        _n(j['temettu_borcu']),
        _n(j['toplam_temettu']),
        _n(j['temettu_30']),
        _n(j['degisim']),
        _n(j['yas_gun']),
        j['en_ucuz'] == null ? null : _n(j['en_ucuz']),
        j['halka_acik'] == true,
        j['uygun'] == true,
        DateTime.tryParse(_s(j['kilit'])),
        DateTime.tryParse(_s(j['kontrol_bekleme'])),
        [for (final x in (j['ortaklar'] as List? ?? const [])) if (x is Map) OrtOrtak(_s(x['id']), _s(x['ad']), _t(x['adet']))],
        [for (final x in (j['gecmis'] as List? ?? const [])) _n(x)],
        [for (final x in (j['emirler'] as List? ?? const [])) if (x is Map) OrtEmir.fromJson(x)],
      );
}

class OrtTeklif {
  final int id, adet, toplamAdet;
  final String tur, sirket, sirketAd, alici, aliciAd, satici, saticiAd, durum, mesaj;
  final double fiyat, prim, emanet;
  final double? karsiFiyat;
  final bool gelen;
  final DateTime? son;
  const OrtTeklif(this.id, this.adet, this.toplamAdet, this.tur, this.sirket, this.sirketAd, this.alici, this.aliciAd, this.satici, this.saticiAd, this.durum,
      this.mesaj, this.fiyat, this.prim, this.emanet, this.karsiFiyat, this.gelen, this.son);

  bool get acik => durum == 'bekliyor' || durum == 'karsi';
  bool get birlesme => tur == 'birlesme';
  double get pay => adet / max(1, toplamAdet);

  /// Bu oyuncunun şimdi yanıt vermesi gereken teklif mi (gelen bekleyen ya da giden karşı teklif).
  bool get yanitBekliyor => (gelen && durum == 'bekliyor') || (!gelen && durum == 'karsi');

  factory OrtTeklif.fromJson(Map j) => OrtTeklif(
        _t(j['id']),
        _t(j['adet']),
        max(1, _t(j['toplam_adet'])),
        _s(j['tur']),
        _s(j['sirket']),
        _s(j['sirket_ad']),
        _s(j['alici']),
        _s(j['alici_ad']),
        _s(j['satici']),
        _s(j['satici_ad']),
        _s(j['durum']),
        _s(j['mesaj']),
        _n(j['fiyat']),
        _n(j['prim']),
        _n(j['emanet']),
        j['karsi_fiyat'] == null ? null : _n(j['karsi_fiyat']),
        j['gelen'] == true,
        DateTime.tryParse(_s(j['son'])),
      );
}

class OrtHareket {
  final int id, adet;
  final String tur, sirket, sirketAd, karsiAd;
  final double tutar, fiyat;
  final bool gelen;
  const OrtHareket(this.id, this.adet, this.tur, this.sirket, this.sirketAd, this.karsiAd, this.tutar, this.fiyat, this.gelen);

  bool get temettu => tur == 'temettu' || tur == 'zorunlu_temettu';

  factory OrtHareket.fromJson(Map j) =>
      OrtHareket(_t(j['id']), _t(j['adet']), _s(j['tur']), _s(j['sirket']), _s(j['sirket_ad']), _s(j['karsi_ad']), _n(j['tutar']), _n(j['fiyat']), j['gelen'] == true);
}

class OrtaklikDurumu {
  final double bakiye;
  final OrtSirket? sirketim;
  final List<OrtSirket> paylarim;
  final List<OrtTeklif> teklifler;
  final List<OrtEmir> emirlerim;
  final List<OrtHareket> hareketler;
  const OrtaklikDurumu(this.bakiye, this.sirketim, this.paylarim, this.teklifler, this.emirlerim, this.hareketler);

  int get yanitBekleyen => teklifler.where((t) => t.acik && t.yanitBekliyor).length;

  factory OrtaklikDurumu.fromJson(Map j) => OrtaklikDurumu(
        _n(j['bakiye']),
        j['sirketim'] is Map ? OrtSirket.fromJson(j['sirketim'] as Map) : null,
        [for (final x in (j['paylarim'] as List? ?? const [])) if (x is Map) OrtSirket.fromJson(x)],
        [for (final x in (j['teklifler'] as List? ?? const [])) if (x is Map) OrtTeklif.fromJson(x)],
        [for (final x in (j['emirlerim'] as List? ?? const [])) if (x is Map) OrtEmir.fromJson(x)],
        [for (final x in (j['hareketler'] as List? ?? const [])) if (x is Map) OrtHareket.fromJson(x)],
      );
}

// --- Cihaz kaydı ('ok') ---

/// Elde tutulan bir payın cihazdaki özeti (şirket değeri ve holding ekranı bundan hesaplanır).
class OrtPayi {
  final String id;
  String ad;
  int adet, toplam, sube, sektor, il;
  double deger, kar, temettu30;
  bool kontrol, holding, halkaAcik;
  OrtPayi(this.id, this.ad,
      {this.adet = 0,
      this.toplam = ortHisseAdedi,
      this.sube = 0,
      this.sektor = 0,
      this.il = 34,
      this.deger = 0,
      this.kar = 0,
      this.temettu30 = 0,
      this.kontrol = false,
      this.holding = false,
      this.halkaAcik = false});

  double get pay => toplam <= 0 ? 0 : (adet / toplam).clamp(0.0, 1.0);

  /// Özkaynak yöntemi: pay x hedefin sunucuda doğrulanmış değeri.
  double get payDegeri => pay * deger;

  factory OrtPayi.sirketten(OrtSirket s, String benim) => OrtPayi(s.id, s.ad,
      adet: s.benimAdet,
      toplam: s.toplamAdet,
      sube: s.sube,
      sektor: s.sektor,
      il: s.il.clamp(1, 81),
      deger: s.deger,
      kar: s.kar,
      temettu30: s.temettu30,
      kontrol: s.kontrol == benim && benim.isNotEmpty,
      holding: s.holding == benim && benim.isNotEmpty,
      halkaAcik: s.halkaAcik);

  List<Object> toJson() => [id, ad, adet, toplam, sube, sektor, il, deger.round(), kar.round(), temettu30.round(), (kontrol ? 1 : 0) | (holding ? 2 : 0) | (halkaAcik ? 4 : 0)];

  static OrtPayi? fromJson(dynamic j) {
    if (j is! List || j.length < 11 || j[0] is! String || j[1] is! String) return null;
    final adet = max(0, _t(j[2])), toplam = max(1, _t(j[3]));
    if (adet <= 0 || adet > toplam) return null;
    final b = _t(j[10]);
    return OrtPayi(j[0], j[1],
        adet: adet,
        toplam: toplam,
        sube: max(0, _t(j[4])),
        sektor: max(0, _t(j[5])),
        il: _t(j[6]).clamp(1, 81),
        deger: max(0.0, _n(j[7])),
        kar: _n(j[8]),
        temettu30: max(0.0, _n(j[9])),
        kontrol: b & 1 != 0,
        holding: b & 2 != 0,
        halkaAcik: b & 4 != 0);
  }
}

/// Ay sonunda sunucuya gidecek temettü bildirimi (net kâr; oran ve dağıtım sunucuda).
class OrtTemettuBildirimi {
  final String anahtar;
  final int ay;
  final double net;
  const OrtTemettuBildirimi(this.anahtar, this.ay, this.net);
  List<Object> toJson() => [anahtar, ay, net.round()];
  static OrtTemettuBildirimi? fromJson(dynamic j) {
    if (j is! List || j.length < 3 || j[0] is! String) return null;
    return OrtTemettuBildirimi(j[0], _t(j[1]), _n(j[2]));
  }
}

class OrtaklikYerel {
  static const enFazlaPay = 40, enFazlaBekleyen = 6;
  final Map<String, OrtPayi> paylar = {};
  final List<OrtTemettuBildirimi> bekleyen = [];

  /// Kendi şirketimdeki payım (1 = tamamı benim), sunucuda doğrulanmış değerim, hisse adedi, temettü oranı.
  double kendiPay = 1, kendiDeger = 0, temettuOrani = ortVarsayilanTemettu, temettuBorcu = 0;
  int toplamAdet = ortHisseAdedi;
  bool halkaAcik = false;

  /// Benim şirketimin kontrolü başkasında mı (bağlı ortaklık olduk) ve kimde.
  String kontrolAd = '', holdingAd = '';

  /// Muhasebeye işlenen son sunucu olayı; toplam temettü geliri / dağıtılan / pay satış geliri; yanıt bekleyen teklif.
  int sonHareket = 0, bekleyenTeklif = 0;
  double temettuGeliri = 0, dagitilan = 0, satisGeliri = 0, alimGideri = 0;
  bool tanitildi = false;

  /// Dış ortakların payı (şirket değerinden düşülür).
  double get disOrtakPayi => (1 - kendiPay).clamp(0.0, 1.0) * max(0.0, kendiDeger);

  /// Elde tutulan payların değeri (özkaynak yöntemi).
  double get paylarDegeri => paylar.values.fold(0.0, (t, p) => t + p.payDegeri);

  bool get disOrtakVar => kendiPay < 1 - 1e-9;

  bool get bos =>
      paylar.isEmpty && bekleyen.isEmpty && !disOrtakVar && sonHareket == 0 && temettuGeliri == 0 && dagitilan == 0 && satisGeliri == 0 && !tanitildi && !halkaAcik;

  void bildirimEkle(OrtTemettuBildirimi b) {
    bekleyen.add(b);
    if (bekleyen.length > enFazlaBekleyen) bekleyen.removeAt(0);
  }

  Map<String, dynamic> toJson() => {
        if (paylar.isNotEmpty) 'p': [for (final p in paylar.values) p.toJson()],
        if (bekleyen.isNotEmpty) 'q': [for (final b in bekleyen) b.toJson()],
        if (disOrtakVar || kendiDeger > 0) 'k': [(kendiPay * 1e6).round(), kendiDeger.round(), toplamAdet, (temettuOrani * 1000).round(), temettuBorcu.round(), halkaAcik ? 1 : 0],
        if (kontrolAd.isNotEmpty) 'ka': kontrolAd,
        if (holdingAd.isNotEmpty) 'ha': holdingAd,
        if (sonHareket > 0) 's': sonHareket,
        if (bekleyenTeklif > 0) 'bt': bekleyenTeklif,
        if (temettuGeliri > 0) 'g': temettuGeliri.round(),
        if (dagitilan > 0) 'd': dagitilan.round(),
        if (satisGeliri > 0) 'sg': satisGeliri.round(),
        if (alimGideri > 0) 'ag': alimGideri.round(),
        if (tanitildi) 't': 1,
      };

  void yukle(dynamic j) {
    paylar.clear();
    bekleyen.clear();
    kendiPay = 1;
    kendiDeger = temettuBorcu = 0;
    temettuOrani = ortVarsayilanTemettu;
    toplamAdet = ortHisseAdedi;
    halkaAcik = false;
    kontrolAd = holdingAd = '';
    sonHareket = bekleyenTeklif = 0;
    temettuGeliri = dagitilan = satisGeliri = alimGideri = 0;
    tanitildi = false;
    if (j is! Map) return;
    for (final x in (j['p'] is List ? j['p'] as List : const [])) {
      final p = OrtPayi.fromJson(x);
      if (p != null && paylar.length < enFazlaPay) paylar[p.id] = p;
    }
    for (final x in (j['q'] is List ? j['q'] as List : const [])) {
      final b = OrtTemettuBildirimi.fromJson(x);
      if (b != null && bekleyen.length < enFazlaBekleyen) bekleyen.add(b);
    }
    final k = j['k'];
    if (k is List && k.length >= 6) {
      kendiPay = (_n(k[0]) / 1e6).clamp(0.0, 1.0);
      kendiDeger = max(0.0, _n(k[1]));
      toplamAdet = max(1, _t(k[2]));
      temettuOrani = (_n(k[3]) / 1000).clamp(0.0, ortEnCokTemettu);
      temettuBorcu = max(0.0, _n(k[4]));
      halkaAcik = k[5] == 1;
    }
    kontrolAd = _s(j['ka']);
    holdingAd = _s(j['ha']);
    sonHareket = max(0, _t(j['s']));
    bekleyenTeklif = max(0, _t(j['bt']));
    temettuGeliri = max(0.0, _n(j['g']));
    dagitilan = max(0.0, _n(j['d']));
    satisGeliri = max(0.0, _n(j['sg']));
    alimGideri = max(0.0, _n(j['ag']));
    tanitildi = j['t'] == 1;
  }
}

// --- Sunucu erişimi (G09 ticaret arka ucunu paylaşır; testte bellek içi sahte sunucu) ---

enum OrtBaglanti { kapali, kurulumYok, hata, hazir }

class _OrtHata implements Exception {
  final String kod;
  const _OrtHata(this.kod);
}

class _OrtKurulumYok implements Exception {
  const _OrtKurulumYok();
}

class _OrtAg implements Exception {
  const _OrtAg();
}

class OrtaklikServisi {
  static final baglanti = ValueNotifier<OrtBaglanti>(OrtBaglanti.kapali);
  static final veri = ValueNotifier<OrtaklikDurumu?>(null);
  static Duration okumaAraligi = const Duration(minutes: 3), bildirimAraligi = const Duration(minutes: 5);
  static DateTime? _sonOkuma, _sonBildirim;
  static bool _calisiyor = false;

  static void sifirla() {
    _sonOkuma = _sonBildirim = null;
    _calisiyor = false;
    baglanti.value = OrtBaglanti.kapali;
    veri.value = null;
  }

  static bool get acik => TicaretServisi.acik;

  static bool kurulumHatasi(Object e) {
    final m = e.toString();
    return m.contains('PGRST202') ||
        m.contains('42883') ||
        m.contains('42P01') ||
        m.contains('Could not find the function') ||
        ((m.contains('ortaklik_') || m.contains('ort_') || m.contains('borsa_') || m.contains('temettu_')) && m.contains('does not exist'));
  }

  static Future<Map<String, dynamic>> _rpc(String ad, Map<String, dynamic> p) async {
    if (!acik) {
      baglanti.value = OrtBaglanti.kapali;
      throw const _OrtHata('giris_yok');
    }
    try {
      final r = await TicaretServisi.arka.rpc(ad, p);
      return r is Map ? Map<String, dynamic>.from(r) : {'sonuc': r};
    } catch (e) {
      final k = RegExp(r'(?:ort|tic):([a-z_]+)').firstMatch(e.toString());
      if (k != null) throw _OrtHata(k[1]!);
      if (kurulumHatasi(e)) {
        baglanti.value = OrtBaglanti.kurulumYok;
        throw const _OrtKurulumYok();
      }
      debugPrint('Ortaklık ($ad): $e');
      if (baglanti.value == OrtBaglanti.hazir) baglanti.value = OrtBaglanti.hata;
      throw const _OrtAg();
    }
  }

  static String _mesaj(Object e) => switch (e) {
        _OrtHata h => ortHataMesaji(h.kod),
        _OrtKurulumYok _ => 'Sunucu kurulumu gerekli (supabase/ortaklik.sql).',
        _ => 'Bağlantı kurulamadı; tekrar dene.',
      };

  /// Değerleme bildirimi, bekleyen temettüler ve durum okuma. Hata fırlatmaz.
  static Future<void> calis(Oyun o, {DateTime? simdi, bool zorla = false}) async {
    final t = simdi ?? DateTime.now();
    if (_calisiyor) return;
    if (!acik) {
      baglanti.value = OrtBaglanti.kapali;
      return;
    }
    final y = o.ortaklikYerel;
    final okuma = zorla || _sonOkuma == null || t.difference(_sonOkuma!) >= okumaAraligi || y.bekleyen.isNotEmpty;
    final bildirim = zorla || _sonBildirim == null || t.difference(_sonBildirim!) >= bildirimAraligi;
    if (!okuma && !bildirim) return;
    _calisiyor = true;
    try {
      if (bildirim) {
        final v = o.ortaklikBildirimi;
        await _rpc('ortaklik_bildir', {'p_deger': v.$1, 'p_ciro': v.$2, 'p_kar': v.$3, 'p_borc': v.$4, 'p_sube': v.$5, 'p_sektor': v.$6});
        _sonBildirim = t;
      }
      await temettuleriGonder(o);
      await yenile(o);
      _sonOkuma = t;
    } catch (_) {
      // Durum zaten ayarlandı; oyun etkilenmez.
    } finally {
      _calisiyor = false;
    }
  }

  /// Ay sonu temettüleri: dış ortakların payı kadar para ticaret hesabında yoksa eksik kasadan yatırılır.
  static Future<void> temettuleriGonder(Oyun o) async {
    final y = o.ortaklikYerel;
    for (final b in [...y.bekleyen]) {
      final gerek = (y.temettuOrani * max(0.0, b.net) * (1 - y.kendiPay) + y.temettuBorcu).ceilToDouble();
      final eksik = gerek - o.ticaretYerel.bakiye;
      if (eksik >= 1 && o.para > eksik) await TicaretServisi.paraYatir(o, eksik);
      try {
        final r = await _rpc('temettu_dagit', {'p_anahtar': b.anahtar, 'p_net_kar': b.net});
        y.bekleyen.remove(b);
        if (r['bakiye'] != null) o.ticaretYerel.bakiye = _n(r['bakiye']);
        if (r['borc'] != null) y.temettuBorcu = _n(r['borc']);
      } on _OrtHata catch (h) {
        if (h.kod == 'erken' || h.kod == 'giris_yok') break;
        y.bekleyen.remove(b);
      } catch (_) {
        break;
      }
    }
  }

  static Future<OrtaklikDurumu?> yenile(Oyun o) async {
    try {
      final j = await _rpc('ortaklik_durum', {'p_sonra': o.ortaklikYerel.sonHareket});
      final d = OrtaklikDurumu.fromJson(j);
      o.ortaklikDurumIsle(d);
      veri.value = d;
      baglanti.value = OrtBaglanti.hazir;
      return d;
    } catch (_) {
      return null;
    }
  }

  static String yeniAnahtar() => 'o${TicaretServisi.yeniAnahtar()}';

  static Future<String?> _islem(Oyun o, String ad, Map<String, dynamic> p) async {
    final anahtar = yeniAnahtar();
    for (var deneme = 0; deneme < 2; deneme++) {
      try {
        await _rpc(ad, {'p_anahtar': anahtar, ...p});
        await yenile(o);
        return null;
      } on _OrtAg {
        if (deneme == 1) return _mesaj(const _OrtAg());
      } catch (e) {
        return _mesaj(e);
      }
    }
    return null;
  }

  /// Gerçek oyuncu şirketleri (ya da yalnız borsadakiler). Dönüş: liste ya da hata metni.
  static Future<(List<OrtSirket>?, String?)> sirketler({String? arama, bool borsa = false}) async {
    try {
      final j = borsa ? await _rpc('borsa_listesi', const {}) : await _rpc('ortaklik_sirketler', {'p_arama': arama, 'p_halka': false});
      final l = [for (final x in (j['sirketler'] as List? ?? const [])) if (x is Map) OrtSirket.fromJson(x)];
      baglanti.value = OrtBaglanti.hazir;
      return (l, null);
    } catch (e) {
      return (null, _mesaj(e));
    }
  }

  static Future<(OrtSirket?, String?)> degerleme(String id) async {
    try {
      return (OrtSirket.fromJson(await _rpc('ortaklik_degerleme', {'p_sirket': id})), null);
    } catch (e) {
      return (null, _mesaj(e));
    }
  }

  /// Ticaret hesabında gereken para yoksa eksiği kasadan yatırır.
  static Future<String?> _paraHazirla(Oyun o, double gerek) async {
    final eksik = (gerek - o.ticaretYerel.bakiye).ceilToDouble();
    if (eksik < 1) return null;
    if (o.para < eksik) return 'Kasada ${tl(eksik)} gerekiyor.';
    return TicaretServisi.paraYatir(o, eksik);
  }

  static Future<String?> payTeklifi(Oyun o, OrtSirket s, String satici, int adet, double fiyat, {String mesaj = ''}) async {
    final engel = o.ortaklikAlimEngeli(s, adet, fiyat);
    if (engel != null) return engel;
    final e = await _paraHazirla(o, adet * fiyat);
    if (e != null) return e;
    return _islem(o, 'pay_teklif_ver', {'p_sirket': s.id, 'p_satici': satici, 'p_adet': adet, 'p_fiyat': fiyat, 'p_mesaj': mesaj});
  }

  static Future<String?> birlesmeTeklifi(Oyun o, OrtSirket s, double prim) =>
      _islem(o, 'birlesme_teklif', {'p_sirket': s.id, 'p_prim': prim.clamp(0.0, 0.3), 'p_mesaj': ''});

  static Future<String?> karsiTeklif(Oyun o, OrtTeklif t, double fiyat) => _islem(o, 'pay_teklif_karsi', {'p_teklif': t.id, 'p_fiyat': fiyat});

  static Future<String?> kabul(Oyun o, OrtTeklif t) async {
    if (!t.gelen && t.karsiFiyat != null) {
      final e = await _paraHazirla(o, o.ticaretYerel.bakiye + max(0.0, t.adet * t.karsiFiyat! - t.emanet));
      if (e != null) return e;
    }
    return _islem(o, 'pay_teklif_kabul', {'p_teklif': t.id});
  }

  static Future<String?> reddet(Oyun o, OrtTeklif t) => _islem(o, 'pay_teklif_reddet', {'p_teklif': t.id});

  static Future<String?> halkaArz(Oyun o, double oran, double carpan) {
    final engel = o.halkaArzEngeli;
    if (engel != null) return Future.value(engel);
    return _islem(o, 'halka_arz', {'p_oran': oran.clamp(0.1, 0.49), 'p_carpan': carpan.clamp(0.8, 1.2)});
  }

  static Future<String?> borsaAl(Oyun o, OrtSirket s, int adet, double azamiFiyat) async {
    if (o.enYuksekDeger < ortBorsaDegeri) return ortHataMesaji('payDegeriyetersiz');
    final e = await _paraHazirla(o, adet * azamiFiyat);
    if (e != null) return e;
    return _islem(o, 'borsa_al', {'p_sirket': s.id, 'p_adet': adet, 'p_azami_fiyat': azamiFiyat});
  }

  static Future<String?> borsaSat(Oyun o, OrtSirket s, int adet, double fiyat) => _islem(o, 'borsa_sat', {'p_sirket': s.id, 'p_adet': adet, 'p_fiyat': fiyat});
  static Future<String?> emirIptal(Oyun o, int emir) => _islem(o, 'borsa_emir_iptal', {'p_emir': emir});
  static Future<String?> temettuOrani(Oyun o, String sirket, double oran) =>
      _islem(o, 'temettu_orani', {'p_sirket': sirket, 'p_oran': oran.clamp(0.0, ortEnCokTemettu)});
  static Future<String?> holdingeEkle(Oyun o, String sirket) => _islem(o, 'holding_ekle', {'p_sirket': sirket});
  static Future<String?> holdingdenCikar(Oyun o, String sirket) => _islem(o, 'holding_cikar', {'p_sirket': sirket});
}
