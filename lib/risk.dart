// G17: Risk, sigorta ve iflas. Oyun sınıfından bağımsız saf kurallar ve kayıt durumu (günlük akış: risk_ops.dart).
//
// * Rastgele olaylar TOHUMLU ve belirlidir: olay, (oyun tohumu, gün, olay türü) üçlüsünden üretilir; aynı oyunda
//   çevrimdışı ilerleme ile çevrimiçi ilerleme aynı sonucu verir.
// * Adalet: yeni oyuncuda riskler kapalı, sonra hafif (olasılık ve hasar yarım); tek olay şirket değerinin %12'sini,
//   etkilenen varlığın %25'ini geçemez; bir ayda toplam hasar şirket değerinin %20'sini geçemez; olaylar arası en az
//   3 gün vardır; önlemler olasılığı düşürür; sigorta zararı karşılar.
import 'dart:math';

import 'staff.dart' show tohumKar;

/// Risk olaylarının başladığı en yüksek şirket değeri ve tam risk düzeyi.
const riskAcilisDegeri = 1500000.0;
const riskNormalDegeri = 6000000.0;

/// 0 kapalı, 1 hafif, 2 normal.
int riskKademesi(double enYuksekDeger) => enYuksekDeger < riskAcilisDegeri ? 0 : (enYuksekDeger < riskNormalDegeri ? 1 : 2);

enum RiskTuru { yangin, hirsizlik, aracAriza, fabrikaAriza, urunHasari, bozulma, teslimatGecikme, talepDususu, kriz, krediZorlugu }

enum OnlemTuru { alarm, yanginSistemi, bakim, sogutmaYedegi, acilDurumPlani }

enum SigortaTuru { isletme, depo, fabrika, arac, nakliye }

class RiskBilgi {
  final String ad, aciklama;

  /// Bir hedef varlık için günlük olasılık (normal düzeyde).
  final double olasilik;

  /// Hedef varlığın değerinin ne kadarı zarar görür (alt, üst).
  final double hasarMin, hasarMax;

  /// Olasılığı azaltan önlem ve kalan oran (örn. 0,45: %55 azalır).
  final OnlemTuru? onlem;
  final double onlemKalan;

  /// Sigortayla karşılanır mı (hangi poliçeyle): null ise sigortalanamaz.
  final bool sigortali;
  const RiskBilgi(this.ad, this.aciklama, this.olasilik, this.hasarMin, this.hasarMax, this.onlem, this.onlemKalan, {this.sigortali = true});
}

const riskBilgileri = <RiskTuru, RiskBilgi>{
  RiskTuru.yangin: RiskBilgi('Yangın', 'Dükkân, depo ya da fabrikada yangın: mal ve tesis zarar görür.', 0.0004, 0.04, 0.10, OnlemTuru.yanginSistemi, 0.4),
  RiskTuru.hirsizlik: RiskBilgi('Hırsızlık', 'Stoktan mal kaybolur. Alarm ve güvenlik görevlisi azaltır.', 0.0016, 0.02, 0.05, OnlemTuru.alarm, 0.45),
  RiskTuru.aracAriza: RiskBilgi('Araç arızası', 'Bir filo aracı bozulur: onarım gideri, araç bakım yapılana kadar çalışmaz.', 0.0025, 0.03, 0.08, OnlemTuru.bakim, 0.55),
  RiskTuru.fabrikaAriza: RiskBilgi('Fabrika arızası', 'Makine arızası: onarım gideri ve yarı mamul kaybı.', 0.0025, 0.03, 0.07, OnlemTuru.bakim, 0.55),
  RiskTuru.urunHasari: RiskBilgi('Ürün hasarı', 'Depoda su baskını, çökme ya da taşıma sırasında mal zarar görür.', 0.0018, 0.03, 0.07, null, 1),
  RiskTuru.bozulma: RiskBilgi('Ürün bozulması', 'Soğutma arızası: bozulabilir mal çürür.', 0.0018, 0.08, 0.20, OnlemTuru.sogutmaYedegi, 0.3),
  RiskTuru.teslimatGecikme: RiskBilgi('Teslimat gecikmesi', 'Yoldaki mal ve internet siparişleri geç gelir, gecikme tazminatı doğar.', 0.0035, 0.01, 0.02, null, 1),
  RiskTuru.talepDususu: RiskBilgi('Talep düşüşü', 'Müşteriler birkaç dakika harcamayı kısar.', 0.0018, 0.05, 0.12, OnlemTuru.acilDurumPlani, 0.8, sigortali: false),
  RiskTuru.kriz: RiskBilgi('Ekonomik kriz', 'Uzun süren, hafif bir daralma: talep düşer, bankalar temkinli olur.', 0.0005, 0.08, 0.18, OnlemTuru.acilDurumPlani, 0.7, sigortali: false),
  RiskTuru.krediZorlugu: RiskBilgi('Kredi ödeme zorluğu', 'Bankalar kredi notunu düşürür.', 0.0012, 0, 0, OnlemTuru.acilDurumPlani, 0.5, sigortali: false),
};

extension RiskTuruBilgi on RiskTuru {
  RiskBilgi get bilgi => riskBilgileri[this]!;
}

class OnlemBilgi {
  final String ad, aciklama;

  /// Taban fiyat (TL, endeks 1) ve ilgili varlık değerine oran (büyük >=).
  final double taban, oran;
  const OnlemBilgi(this.ad, this.aciklama, this.taban, this.oran);
}

const onlemBilgileri = <OnlemTuru, OnlemBilgi>{
  OnlemTuru.alarm: OnlemBilgi('Alarm ve kamera sistemi', 'Hırsızlık olasılığını %55 azaltır.', 25000, 0.004),
  OnlemTuru.yanginSistemi: OnlemBilgi('Yangın söndürme sistemi', 'Yangın olasılığını %60 azaltır.', 40000, 0.005),
  OnlemTuru.bakim: OnlemBilgi('Bakım sözleşmesi', 'Araç ve fabrika arıza olasılığını %45 azaltır.', 30000, 0.006),
  OnlemTuru.sogutmaYedegi: OnlemBilgi('Yedek soğutma ve jeneratör', 'Mal bozulması olasılığını %70 azaltır.', 35000, 0.005),
  OnlemTuru.acilDurumPlani: OnlemBilgi('Acil durum planı', 'Talep şoklarını yumuşatır, kredi zorluğu olasılığını yarıya indirir.', 30000, 0.003),
};

extension OnlemTuruBilgi on OnlemTuru {
  OnlemBilgi get bilgi => onlemBilgileri[this]!;
}

class SigortaBilgi {
  final String ad, aciklama;
  final Set<RiskTuru> kapsam;

  /// Yıllık prim oranı (teminat değeri üzerinden).
  final double prim;
  const SigortaBilgi(this.ad, this.aciklama, this.kapsam, this.prim);
}

const sigortaBilgileri = <SigortaTuru, SigortaBilgi>{
  SigortaTuru.isletme: SigortaBilgi('İşletme sigortası', 'Dükkânlarda yangın ve hırsızlık.', {RiskTuru.yangin, RiskTuru.hirsizlik}, 0.012),
  SigortaTuru.depo: SigortaBilgi('Depo sigortası', 'Depolarda yangın, hırsızlık, ürün hasarı ve bozulma.',
      {RiskTuru.yangin, RiskTuru.hirsizlik, RiskTuru.urunHasari, RiskTuru.bozulma}, 0.014),
  SigortaTuru.fabrika: SigortaBilgi('Fabrika sigortası', 'Fabrikada yangın, hırsızlık ve makine arızası.',
      {RiskTuru.yangin, RiskTuru.hirsizlik, RiskTuru.fabrikaAriza}, 0.016),
  SigortaTuru.arac: SigortaBilgi('Araç sigortası', 'Filo araçlarının arıza onarımı.', {RiskTuru.aracAriza}, 0.03),
  SigortaTuru.nakliye: SigortaBilgi('Nakliye sigortası', 'Yoldaki mal ve internet siparişlerinde gecikme tazminatı.', {RiskTuru.teslimatGecikme}, 0.02),
};

extension SigortaTuruBilgi on SigortaTuru {
  SigortaBilgi get bilgi => sigortaBilgileri[this]!;
}

/// Teminat: hasarın karşılanan üst sınırı (varlık değerinin oranı). Muafiyet: hasarın sigortalıda kalan payı.
const teminatOranlari = [0.5, 0.75, 1.0];
const muafiyetOranlari = [0.20, 0.10, 0.05];
const muafiyetPrimCarpani = [0.70, 0.85, 1.0];

/// Kötü kullanıma karşı: yeni poliçede bekleme, hasardan sonra ayar kilidi (gün), hasar yılı.
const sigortaBeklemeGunu = 7;
const sigortaAyarKilidi = 30;
const hasarYili = 360;

/// Bir poliçe: tür başına en çok bir tane.
class Police {
  final SigortaTuru tur;
  int teminat, muafiyet, baslangic;
  bool askida;

  /// Son hasar günleri (en çok 6), hasarsız geçen ay sayısı.
  final List<int> hasarlar = [];
  int hasarsizAy;
  Police(this.tur, this.teminat, this.muafiyet, this.baslangic, {this.askida = false, this.hasarsizAy = 0});

  double get teminatOrani => teminatOranlari[teminat.clamp(0, 2)];
  double get muafiyetOrani => muafiyetOranlari[muafiyet.clamp(0, 2)];

  /// Bekleme süresi doldu mu ve poliçe işleyebilir mi.
  bool gecerli(int gun) => !askida && gun - baslangic >= sigortaBeklemeGunu;

  int sonYildaHasar(int gun) => hasarlar.where((g) => gun - g <= hasarYili).length;

  /// Son hasardan beri ayar kilidi sürüyor mu.
  bool kilitli(int gun) => hasarlar.isNotEmpty && gun - hasarlar.last < sigortaAyarKilidi;

  List<dynamic> toJson() => [tur.index, teminat, muafiyet, baslangic, askida ? 1 : 0, hasarsizAy, hasarlar];
  static Police? oku(Object? j) {
    if (j is! List || j.length < 6) return null;
    int i(Object? x) => x is num ? x.toInt() : 0;
    final t = i(j[0]);
    if (t < 0 || t >= SigortaTuru.values.length) return null;
    final p = Police(SigortaTuru.values[t], i(j[1]).clamp(0, 2), i(j[2]).clamp(0, 2), i(j[3]), askida: i(j[4]) == 1, hasarsizAy: max(0, i(j[5])));
    if (j.length > 6 && j[6] is List) {
      for (final g in j[6] as List) {
        if (g is num && p.hasarlar.length < 6) p.hasarlar.add(g.toInt());
      }
    }
    return p;
  }
}

/// Yıllık prim (aylık): değer x teminat x oran / 12, muafiyet indirimi, hasarsızlık indirimi (en çok %25), hasar yükü.
double sigortaAylikPrimi({
  required SigortaTuru tur,
  required double deger,
  required int teminat,
  required int muafiyet,
  required int hasarsizAy,
  required int sonYildaHasar,
  int kademe = 2,
}) {
  final indirim = 1 - min(0.25, hasarsizAy * 0.01);
  final yuk = 1 + 0.12 * min(3, sonYildaHasar);
  final hafif = kademe <= 1 ? 0.85 : 1.0;
  return max(0.0, deger) * teminatOranlari[teminat.clamp(0, 2)] * tur.bilgi.prim / 12 * muafiyetPrimCarpani[muafiyet.clamp(0, 2)] * indirim * yuk * hafif;
}

/// Tazminat: zarar teminat sınırına (varlık değeri x teminat) kırpılır, muafiyet payı düşülür.
double sigortaTazminati({required double zarar, required double varlikDegeri, required int teminat, required int muafiyet}) {
  final limit = max(0.0, varlikDegeri) * teminatOranlari[teminat.clamp(0, 2)];
  return max(0.0, min(zarar, limit) * (1 - muafiyetOranlari[muafiyet.clamp(0, 2)]));
}

/// Hasar tavanı: etkilenen varlığın %25'i ve şirket değerinin %12'si; hafif düzeyde yarısı.
double hasarTavani({required double varlik, required double sirketDegeri, required int kademe}) =>
    min(max(0.0, varlik) * 0.25, max(0.0, sirketDegeri) * 0.12) * (kademe <= 1 ? 0.5 : 1.0);

/// Tohum, gün ve kanaldan [0, 1) sayı (belirli). Tohum oyunun kendi tohumudur.
double riskZar(int tohum, int gun, int kanal, [int ek = 0]) => (tohumKar([tohum, gun, kanal, ek, 0x5A17]) & 0xFFFFFF) / 16777216.0;

/// Şirket adından kararlı tohum (String.hashCode sürümler arası değişebilir).
int riskTohumuUret(String ad, int logo) {
  var h = 17 + logo;
  for (final c in ad.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return max(1, h);
}

/// Bir risk kaydı (geçmiş listesi): gün, tür, hedef adı, zarar, tazminat.
class RiskKaydi {
  final int gun, tur;
  final String hedef;
  final double zarar, tazminat;
  const RiskKaydi(this.gun, this.tur, this.hedef, this.zarar, this.tazminat);
  RiskTuru get turu => RiskTuru.values[tur.clamp(0, RiskTuru.values.length - 1)];
  List<dynamic> toJson() => [gun, tur, hedef, zarar.round(), tazminat.round()];
  static RiskKaydi? oku(Object? j) {
    if (j is! List || j.length < 5) return null;
    double d(Object? x) => x is num ? x.toDouble() : 0;
    int i(Object? x) => x is num ? x.toInt() : 0;
    final t = i(j[1]);
    if (t < 0 || t >= RiskTuru.values.length) return null;
    return RiskKaydi(i(j[0]), t, '${j[2]}', d(j[3]), d(j[4]));
  }
}

const riskGecmisSiniri = 12;

class RiskDurumu {
  int tohum = 0;
  bool tanitildi = false;
  final List<Police> policeler = [];
  final Set<int> onlemler = {};
  final List<RiskKaydi> gecmis = [];

  /// Son olay günü, son işlenen gün.
  int sonOlayGunu = -99, sonGun = -1;

  /// Talep şoku: bitiş günü, çarpan, ad.
  int sokBitis = 0;
  double sokCarpan = 1;
  String sokAd = '';

  /// Bu ayın hasarı (ay sonunda sıfırlanır) ve toplamlar.
  double ayHasar = 0, toplamHasar = 0, toplamTazminat = 0;

  /// Borç sıkıntısı: art arda sıkıntılı ay, otomatik varlık satışı, iflas sayısı ve son iflas ayı.
  int sikintiAy = 0, iflasSayisi = 0, sonIflasAy = -99;
  bool otoSatis = true;

  bool get bos =>
      tohum == 0 && !tanitildi && policeler.isEmpty && onlemler.isEmpty && gecmis.isEmpty && toplamHasar == 0 && sikintiAy == 0 && iflasSayisi == 0;

  Police? police(SigortaTuru t) {
    for (final p in policeler) {
      if (p.tur == t) return p;
    }
    return null;
  }

  void gecmiseEkle(RiskKaydi k) {
    gecmis.insert(0, k);
    if (gecmis.length > riskGecmisSiniri) gecmis.removeRange(riskGecmisSiniri, gecmis.length);
  }

  Map<String, dynamic> toJson() => {
        't': tohum,
        if (tanitildi) 'ti': 1,
        if (policeler.isNotEmpty) 'p': [for (final p in policeler) p.toJson()],
        if (onlemler.isNotEmpty) 'o': onlemler.toList()..sort(),
        if (gecmis.isNotEmpty) 'g': [for (final k in gecmis) k.toJson()],
        'sg': sonGun,
        'so': sonOlayGunu,
        if (sokBitis > 0) 'sk': [sokBitis, (sokCarpan * 1000).round(), sokAd],
        'h': [ayHasar.round(), toplamHasar.round(), toplamTazminat.round()],
        'b': [sikintiAy, iflasSayisi, sonIflasAy, otoSatis ? 1 : 0],
      };

  void yukle(Object? j) {
    if (j is! Map) return;
    int i(Object? x, [int v = 0]) => x is num && x.isFinite ? x.toInt() : v;
    double d(Object? x) => x is num && x.isFinite ? x.toDouble() : 0;
    tohum = max(0, i(j['t']));
    tanitildi = j['ti'] == 1;
    final p = j['p'];
    if (p is List) {
      for (final x in p) {
        final k = Police.oku(x);
        if (k != null && policeler.length < SigortaTuru.values.length && police(k.tur) == null) policeler.add(k);
      }
    }
    final o = j['o'];
    if (o is List) {
      for (final x in o) {
        final k = i(x, -1);
        if (k >= 0 && k < OnlemTuru.values.length) onlemler.add(k);
      }
    }
    final g = j['g'];
    if (g is List) {
      for (final x in g) {
        final k = RiskKaydi.oku(x);
        if (k != null && gecmis.length < riskGecmisSiniri) gecmis.add(k);
      }
    }
    sonGun = i(j['sg'], -1);
    sonOlayGunu = i(j['so'], -99);
    if (j['sk'] case [final a, final b, final c]) {
      sokBitis = i(a);
      sokCarpan = (d(b) / 1000).clamp(0.5, 1.0).toDouble();
      sokAd = '$c';
    }
    if (j['h'] case [final a, final b, final c]) {
      ayHasar = d(a);
      toplamHasar = d(b);
      toplamTazminat = d(c);
    }
    if (j['b'] case [final a, final b, final c, final e]) {
      sikintiAy = max(0, i(a));
      iflasSayisi = max(0, i(b));
      sonIflasAy = i(c, -99);
      otoSatis = i(e, 1) != 0;
    }
  }
}

// --- İflas ve yeniden başlama (saf kurallar) ---

/// İflas sonrası en az bekleme (oyun ayı) ve kredi kısıtı.
const iflasSogumaAyi = 24;
const iflasKrediYasagiAyi = 12;

/// Yeniden başlama sermayesi: başlangıç sermayesi, her iflasta biraz azalır (en çok %40).
double yenidenBaslamaSermayesi(double endeks, int iflasSayisi) => (250000 * endeks * (1 - min(0.4, 0.1 * iflasSayisi))).roundToDouble();

/// Alacaklılara dağıtım: [odenebilir] tutar borçlara paylarıyla bölünür. Her borç için ödenen tutarı verir.
List<double> alacakliPaylari(double odenebilir, List<double> borclar) {
  final toplam = borclar.fold(0.0, (t, b) => t + b);
  if (toplam <= 0 || odenebilir <= 0) return List<double>.filled(borclar.length, 0);
  final oran = min(1.0, odenebilir / toplam);
  return [for (final b in borclar) b * oran];
}
