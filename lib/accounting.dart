// G14: Merkezi muhasebe (saf mantık, arayüzden bağımsız).
//
// * Nakit defteri: kasadaki (Oyun.para) HER değişim, o anki "kalem" bağlamıyla tek yerden (Oyun.para ayarlayıcısı)
//   deftere yazılır. Bu yüzden bir ayın nakit kalemlerinin toplamı kasa değişimine her zaman eşittir; hangi kaynaktan
//   geldiği belli olmayan para "Diğer" kalemine düşer (testler oyunun kendi akışlarında Diğer'in boş kaldığını doğrular).
// * Gelir tablosu: şube ve merkez AyHesabi kalemleri (tahakkuk esaslı); dönem raporu ay kapanırken özetlenir.
// * Dönem raporları sınırlı tutulur: son 12 ay ve son 5 yıl, sıfır kalemler yazılmaz (bulut kaydı 200 bin karakter).
// * Vergi: KDV (mevcut), gelir vergisi (şahıs işletmesi, dilimli) ve kurumlar vergisi (şirketleşince); oyun içi sade.
import 'dart:math';

import 'economy.dart';

enum NakitBolumu { faaliyet, yatirim, finansman, diger }

const nakitBolumAdlari = {
  NakitBolumu.faaliyet: 'İşletme faaliyetleri',
  NakitBolumu.yatirim: 'Yatırım faaliyetleri',
  NakitBolumu.finansman: 'Finansman faaliyetleri',
  NakitBolumu.diger: 'Ödül ve diğer',
};

class NakitKalemi {
  final String id, ad;
  final NakitBolumu bolum;
  const NakitKalemi(this.id, this.ad, this.bolum);
}

const nakitKalemleri = <NakitKalemi>[
  NakitKalemi('satis', 'Dükkân satışları', NakitBolumu.faaliyet),
  NakitKalemi('mekanik', 'Meslek işleri', NakitBolumu.faaliyet),
  NakitKalemi('fabrika', 'Fabrikalar', NakitBolumu.faaliyet),
  NakitKalemi('alim', 'Mal alımı ve tedarikçi', NakitBolumu.faaliyet),
  NakitKalemi('nakliye', 'Nakliye ve transfer', NakitBolumu.faaliyet),
  NakitKalemi('personel', 'Maaş ve personel', NakitBolumu.faaliyet),
  NakitKalemi('kira', 'Kira', NakitBolumu.faaliyet),
  NakitKalemi('fatura', 'Elektrik, su, internet', NakitBolumu.faaliyet),
  NakitKalemi('pazarlama', 'Reklam ve pazarlama', NakitBolumu.faaliyet),
  NakitKalemi('ihale', 'İhaleler', NakitBolumu.faaliyet),
  NakitKalemi('distic', 'İthalat ve ihracat', NakitBolumu.faaliyet),
  NakitKalemi('franchise', 'Franchise', NakitBolumu.faaliyet),
  NakitKalemi('eticaret', 'E-ticaret', NakitBolumu.faaliyet),
  NakitKalemi('sigorta', 'Sigorta primi ve tazminat', NakitBolumu.faaliyet),
  NakitKalemi('risk', 'Hasar, onarım ve önlem', NakitBolumu.faaliyet),
  NakitKalemi('kdv', 'KDV', NakitBolumu.faaliyet),
  NakitKalemi('vergi', 'Vergi ve cezalar', NakitBolumu.faaliyet),
  NakitKalemi('faiz', 'Faiz', NakitBolumu.faaliyet),
  NakitKalemi('yatirim', 'Şube, depo, fabrika yatırımı', NakitBolumu.yatirim),
  NakitKalemi('gayrimenkul', 'Gayrimenkul ve inşaat', NakitBolumu.yatirim),
  NakitKalemi('menkul', 'Mevduat ve yatırım araçları', NakitBolumu.yatirim),
  NakitKalemi('ticaret', 'Oyuncu ticaret hesabı', NakitBolumu.yatirim),
  NakitKalemi('kredi', 'Kredi kullanımı ve anapara', NakitBolumu.finansman),
  NakitKalemi('kart', 'Ticari kredi kartı', NakitBolumu.finansman),
  NakitKalemi('ulke', 'Ülkeler arası transfer', NakitBolumu.yatirim),
  NakitKalemi('servet', 'Kişisel servet', NakitBolumu.diger),
  NakitKalemi('odul', 'Ödül ve hediyeler', NakitBolumu.diger),
  NakitKalemi('diger', 'Diğer', NakitBolumu.diger),
];

final Map<String, NakitKalemi> _kalemHaritasi = {for (final k in nakitKalemleri) k.id: k};
NakitKalemi nakitKalemi(String id) => _kalemHaritasi[id] ?? nakitKalemleri.last;

/// Kasa ekstresinin bir satırı: aynı oyun gününde aynı kalemden gelen hareketler tek satırda toplanır.
class KasaHareketi {
  static const enCok = 120;
  final int ay, gun;
  final String kalem;
  final double tutar, bakiye;
  const KasaHareketi(this.ay, this.gun, this.kalem, this.tutar, this.bakiye);

  String get ad => nakitKalemi(kalem).ad;

  /// [liste] eskiden yeniye sıralıdır; yeni hareket (ya da büyüyen satır) sona geçer.
  static void ekle(List<KasaHareketi> liste, int ay, int gun, String kalem, double fark, double bakiye) {
    var tutar = fark;
    for (var i = liste.length - 1; i >= 0 && liste[i].ay == ay && liste[i].gun == gun; i--) {
      if (liste[i].kalem == kalem && (liste[i].tutar > 0) == (fark > 0)) {
        tutar += liste.removeAt(i).tutar;
        break;
      }
    }
    liste.add(KasaHareketi(ay, gun, kalem, tutar, bakiye));
    if (liste.length > enCok) liste.removeAt(0);
  }

  List<dynamic> toJson() => [ay, gun, kalem, tutar.round(), bakiye.round()];

  static KasaHareketi? dene(dynamic j) => j is List && j.length >= 5 && j[0] is num && j[1] is num && j[2] is String && j[3] is num && j[4] is num
      ? KasaHareketi((j[0] as num).toInt(), (j[1] as num).toInt(), j[2] as String, (j[3] as num).toDouble(), (j[4] as num).toDouble())
      : null;
}

/// Bir dönemin kalem bazında nakit girişleri ve çıkışları.
class NakitDefteri {
  final Map<String, double> giris = {}, cikis = {};

  void kaydet(String kalem, double fark) {
    if (fark > 0) {
      giris[kalem] = (giris[kalem] ?? 0) + fark;
    } else if (fark < 0) {
      cikis[kalem] = (cikis[kalem] ?? 0) - fark;
    }
  }

  double net(String kalem) => (giris[kalem] ?? 0) - (cikis[kalem] ?? 0);
  double get toplamGiris => giris.values.fold(0.0, (t, v) => t + v);
  double get toplamCikis => cikis.values.fold(0.0, (t, v) => t + v);
  double get toplamNet => toplamGiris - toplamCikis;
  Set<String> get kalemler => {...giris.keys, ...cikis.keys};

  double bolumNet(NakitBolumu b) => kalemler.where((k) => nakitKalemi(k).bolum == b).fold(0.0, (t, k) => t + net(k));

  void ekle(NakitDefteri d) {
    d.giris.forEach((k, v) => giris[k] = (giris[k] ?? 0) + v);
    d.cikis.forEach((k, v) => cikis[k] = (cikis[k] ?? 0) + v);
  }

  void temizle() {
    giris.clear();
    cikis.clear();
  }

  /// {kalem: [giriş, çıkış]} tam sayıya yuvarlanmış, sıfırlar yazılmaz.
  Map<String, List<num>> toJson() => {
        for (final k in kalemler)
          if ((giris[k] ?? 0).abs() >= 0.5 || (cikis[k] ?? 0).abs() >= 0.5) k: [(giris[k] ?? 0).round(), (cikis[k] ?? 0).round()],
      };

  /// Tam hassasiyetle (içinde bulunulan ay; tutarlılık kontrolü yuvarlamadan etkilenmesin).
  Map<String, List<double>> toJsonTam() => {
        for (final k in kalemler) k: [giris[k] ?? 0, cikis[k] ?? 0],
      };

  static NakitDefteri fromJson(dynamic j) {
    final d = NakitDefteri();
    if (j is! Map) return d;
    for (final e in j.entries) {
      final v = e.value;
      if (e.key is! String || v is! List || v.length < 2 || v[0] is! num || v[1] is! num) continue;
      if ((v[0] as num) > 0) d.giris[e.key as String] = (v[0] as num).toDouble();
      if ((v[1] as num) > 0) d.cikis[e.key as String] = (v[1] as num).toDouble();
    }
    return d;
  }
}

/// Gelir tablosu kalemlerinin sırası (AyHesabi ile aynı): gelir, smm, kira, maaş, fatura, reklam, faiz, vergi, amortisman, finans.
const gelirTablosuAdlari = ['Net satış', 'Satılan malın maliyeti', 'Kira', 'Personel', 'Elektrik, su, internet', 'Reklam', 'Faiz (net)', 'Vergi ve cezalar', 'Amortisman', 'Finansal gelir'];

/// Kapanmış bir ayın (ya da yılın) özeti.
class DonemRaporu {
  /// ay: oyun ayı (yıllık raporda o yılın son ayı); yil: takvim yılı.
  int ay, yil, aySayisi;

  /// gelirTablosuAdlari sırasıyla tutarlar.
  final List<double> gt;
  final NakitDefteri nakit;
  double kasaBasi, kasaSonu, varlik, borc, kdv, gelirVergisi;

  /// Tutarlılık farkı: nakit kalemleri toplamı ile kasa değişimi arasındaki fark (0 olmalı).
  double fark;
  bool kurumsal;
  DonemRaporu(this.ay, this.yil,
      {this.aySayisi = 1,
      List<double>? gt,
      NakitDefteri? nakit,
      this.kasaBasi = 0,
      this.kasaSonu = 0,
      this.varlik = 0,
      this.borc = 0,
      this.kdv = 0,
      this.gelirVergisi = 0,
      this.fark = 0,
      this.kurumsal = false})
      : gt = gt ?? List.filled(10, 0.0),
        nakit = nakit ?? NakitDefteri();

  double get ciro => gt[0];
  double get brutKar => gt[0] - gt[1];
  double get gider => gt[1] + gt[2] + gt[3] + gt[4] + gt[5] + gt[6] + gt[7] + gt[8];
  double get net => gt[0] + gt[9] - gider;
  double get ozkaynak => varlik - borc;
  double get kasaDegisimi => kasaSonu - kasaBasi;
  bool get tutarli => fark.abs() < 1;

  /// Yıllık rapora bir ay eklenir.
  void ekle(DonemRaporu a) {
    for (var i = 0; i < gt.length; i++) {
      gt[i] += a.gt[i];
    }
    nakit.ekle(a.nakit);
    if (aySayisi == 0) kasaBasi = a.kasaBasi;
    aySayisi++;
    ay = a.ay;
    kasaSonu = a.kasaSonu;
    varlik = a.varlik;
    borc = a.borc;
    kdv += a.kdv;
    gelirVergisi += a.gelirVergisi;
    fark += a.fark;
    kurumsal = a.kurumsal;
  }

  Map<String, dynamic> toJson() => {
        'a': ay,
        'y': yil,
        if (aySayisi != 1) 'n': aySayisi,
        'g': [for (final v in gt) v.round()],
        'c': nakit.toJson(),
        'k': [kasaBasi.round(), kasaSonu.round(), varlik.round(), borc.round(), kdv.round(), gelirVergisi.round()],
        if (fark.abs() >= 1) 'f': fark.round(),
        if (kurumsal) 'ks': 1,
      };

  static DonemRaporu? dene(dynamic j) {
    if (j is! Map || j['a'] is! num || j['y'] is! num) return null;
    double d(List? l, int i) => l != null && i < l.length && l[i] is num ? (l[i] as num).toDouble() : 0;
    final g = j['g'] is List ? j['g'] as List : null, k = j['k'] is List ? j['k'] as List : null;
    return DonemRaporu((j['a'] as num).toInt(), (j['y'] as num).toInt(),
        aySayisi: j['n'] is num ? (j['n'] as num).toInt() : 1,
        gt: [for (var i = 0; i < 10; i++) d(g, i)],
        nakit: NakitDefteri.fromJson(j['c']),
        kasaBasi: d(k, 0),
        kasaSonu: d(k, 1),
        varlik: d(k, 2),
        borc: d(k, 3),
        kdv: d(k, 4),
        gelirVergisi: d(k, 5),
        fark: j['f'] is num ? (j['f'] as num).toDouble() : 0,
        kurumsal: j['ks'] == 1);
  }
}

/// Oyunun muhasebe durumu: bu ayın nakit defteri, ay başı kasası, kapanmış ay ve yıl raporları, son 30 günün cirosu.
class Muhasebe {
  static const enCokAy = 12, enCokYil = 5, enCokGun = 30;

  final NakitDefteri defter = NakitDefteri();
  double kasaBasi = 0;
  final List<DonemRaporu> aylar = [], yillar = [];
  final List<double> gunlukCiro = [];

  /// Gün sonu ciro hesabı için o ana kadarki ciro (ay kapanınca kapanan ayın cirosu düşülür).
  double gunOnceki = 0;

  /// Şahıs işletmesinden sermaye şirketine geçildi mi (kurumlar vergisi), muhasebe ekranı tanıtıldı mı,
  /// tutarsız kapanan ay sayısı.
  bool kurumsal = false, tanitildi = false;
  int tutarsiz = 0;

  void ayEkle(DonemRaporu r) {
    aylar.add(r);
    while (aylar.length > enCokAy) {
      aylar.removeAt(0);
    }
    if (!r.tutarli) tutarsiz++;
    var y = yillar.isNotEmpty && yillar.last.yil == r.yil ? yillar.last : null;
    if (y == null) {
      y = DonemRaporu(r.ay, r.yil, aySayisi: 0);
      yillar.add(y);
      while (yillar.length > enCokYil) {
        yillar.removeAt(0);
      }
    }
    y.ekle(r);
  }

  void gunEkle(double ciro) {
    gunlukCiro.add(max(0.0, ciro));
    while (gunlukCiro.length > enCokGun) {
      gunlukCiro.removeAt(0);
    }
  }

  Map<String, dynamic> toJson() => {
        'd': defter.toJsonTam(),
        'kb': kasaBasi,
        'go': gunOnceki,
        if (aylar.isNotEmpty) 'a': [for (final r in aylar) r.toJson()],
        if (yillar.isNotEmpty) 'y': [for (final r in yillar) r.toJson()],
        if (gunlukCiro.isNotEmpty) 'gc': [for (final v in gunlukCiro) v.round()],
        if (kurumsal) 'ks': 1,
        if (tanitildi) 'tn': 1,
        if (tutarsiz > 0) 'ts': tutarsiz,
      };

  /// Kayıttan okur; bozuk girdiler atlanır.
  void yukle(dynamic j) {
    if (j is! Map) return;
    defter.temizle();
    final d = NakitDefteri.fromJson(j['d']);
    defter.giris.addAll(d.giris);
    defter.cikis.addAll(d.cikis);
    if (j['kb'] is num) kasaBasi = (j['kb'] as num).toDouble();
    if (j['go'] is num) gunOnceki = (j['go'] as num).toDouble();
    aylar.clear();
    yillar.clear();
    gunlukCiro.clear();
    for (final x in j['a'] is List ? j['a'] as List : const []) {
      final r = DonemRaporu.dene(x);
      if (r != null) aylar.add(r);
    }
    for (final x in j['y'] is List ? j['y'] as List : const []) {
      final r = DonemRaporu.dene(x);
      if (r != null) yillar.add(r);
    }
    while (aylar.length > enCokAy) {
      aylar.removeAt(0);
    }
    while (yillar.length > enCokYil) {
      yillar.removeAt(0);
    }
    for (final x in j['gc'] is List ? j['gc'] as List : const []) {
      if (x is num) gunlukCiro.add(x.toDouble());
    }
    while (gunlukCiro.length > enCokGun) {
      gunlukCiro.removeAt(0);
    }
    kurumsal = j['ks'] == 1;
    tanitildi = j['tn'] == 1;
    tutarsiz = j['ts'] is num ? (j['ts'] as num).toInt() : 0;
  }
}

// --- Vergi (oyun içi, sade) ---

/// Şirket bu en yüksek değere ulaşınca şahıs işletmesinden limited şirkete geçer (kurumlar vergisi).
const sirketlesmeDegeri = 5e6;

/// Aylık gelir vergisi dilimleri (üst sınır, oran); sınırlar fiyat endeksiyle büyür.
const gelirVergisiDilimleri = <(double, double)>[(15000.0, 0.15), (35000.0, 0.20), (90000.0, 0.27), (300000.0, 0.35), (double.infinity, 0.40)];

/// Şahıs işletmesinin aylık gelir vergisi (dilimli).
double gelirVergisi(double matrah, double endeks) {
  if (matrah <= 0) return 0;
  var vergi = 0.0, alt = 0.0;
  for (final (ust, oran) in gelirVergisiDilimleri) {
    final u = ust * endeks;
    if (matrah <= alt) break;
    vergi += (min(matrah, u) - alt) * oran;
    alt = u;
  }
  return vergi;
}

/// Ay sonu kâr vergisi: şahısta gelir vergisi, şirkette kurumlar vergisi. muhasebeOrani: muhasebecili şube oranı
/// (vergi planlaması %15'e kadar azaltır, eski kural).
double karVergisi(double matrah, {required bool kurumsal, required double endeks, double muhasebeOrani = 0}) {
  if (matrah <= 0) return 0;
  final v = kurumsal ? matrah * kurumlarVergisi : gelirVergisi(matrah, endeks);
  return (v * (1 - 0.15 * muhasebeOrani.clamp(0.0, 1.0))).roundToDouble();
}

// --- Kredi notu ve finansal risk ---

/// Kredi notunun yöneldiği değer (300-1900): ödeme geçmişi, faaliyet nakit akışı, şirket değeri,
/// itibar (G10 ihale itibarı + G12 marka itibarı, 0-100) ve borçluluk.
int krediNotuHedefi({required double odemeOrani, required double nakitOrani, required double deger, required double itibar, required double kaldirac}) {
  final degerPuani = deger <= 0 ? 0.0 : ((log(deger) / ln10 - 5) / 4).clamp(0.0, 1.0); // 100 bin → 0, 1 milyar → 1
  final nakitPuani = (0.5 + nakitOrani.clamp(-1.0, 1.0) / 2);
  final borcPuani = (1 - kaldirac.clamp(0.0, 1.0) * 1.4).clamp(0.0, 1.0);
  return (300 + 500 * odemeOrani.clamp(0.0, 1.0) + 300 * nakitPuani + 300 * degerPuani + 200 * (itibar.clamp(0.0, 100.0) / 100) + 300 * borcPuani)
      .round()
      .clamp(0, 1900);
}

class FinansalRisk {
  /// kaldirac: borç / varlık; likidite: likit varlık / (3 aylık sabit gider + taksit); faizKarsilama: faaliyet kârı / faiz;
  /// borcYuku: borç / yıllık faaliyet kârı.
  final double kaldirac, likidite, faizKarsilama, borcYuku;

  /// 0 (çok riskli) - 100 (çok sağlam).
  final int puan;
  final List<String> uyarilar;
  const FinansalRisk(this.kaldirac, this.likidite, this.faizKarsilama, this.borcYuku, this.puan, this.uyarilar);

  String get seviye => puan >= 75
      ? 'Düşük risk'
      : puan >= 55
          ? 'Orta risk'
          : puan >= 35
              ? 'Yüksek risk'
              : 'Çok yüksek risk';
}

FinansalRisk riskDegerlendir(
    {required double varlik,
    required double borc,
    required double likit,
    required double aylikSabitGider,
    required double aylikTaksit,
    required double aylikFaaliyetKari,
    required double aylikFaiz,
    required int krediNotu}) {
  final kaldirac = varlik <= 0 ? (borc > 0 ? 1.0 : 0.0) : borc / varlik;
  final ihtiyac = max(1.0, 3 * aylikSabitGider + 3 * aylikTaksit);
  final likidite = likit / ihtiyac;
  final faizKarsilama = aylikFaiz <= 1 ? 99.0 : aylikFaaliyetKari / aylikFaiz;
  final borcYuku = borc <= 0 ? 0.0 : (aylikFaaliyetKari <= 0 ? 99.0 : borc / (aylikFaaliyetKari * 12));
  var p = 0.0;
  p += 30 * (1 - (kaldirac / 0.8).clamp(0.0, 1.0));
  p += 25 * (likidite / 1.5).clamp(0.0, 1.0);
  p += 20 * (faizKarsilama / 4).clamp(0.0, 1.0);
  p += 10 * (1 - (borcYuku / 5).clamp(0.0, 1.0));
  p += 15 * (krediNotu / 1900).clamp(0.0, 1.0);
  final u = <String>[
    if (kaldirac > 0.6) 'Borçlar varlıkların %${(kaldirac * 100).round()}\'i: yeni kredi yerine borç azalt.',
    if (likidite < 0.5) 'Nakit ve mevduat 3 dönemlik sabit gideri karşılamıyor: nakit tamponu oluştur.',
    if (faizKarsilama < 1.5 && aylikFaiz > 1) 'Faaliyet kârı faizi zor karşılıyor: pahalı krediyi kapat ya da yapılandır.',
    if (borcYuku > 4 && borc > 0) 'Borç, yıllık faaliyet kârının ${borcYuku >= 99 ? 'çok' : '${borcYuku.toStringAsFixed(1)} katı'} üstünde.',
    if (krediNotu < 1100) 'Kredi notu düşük: taksitleri zamanında öde, nakit akışını artı tut.',
  ];
  return FinansalRisk(kaldirac, likidite, faizKarsilama, borcYuku, p.round().clamp(0, 100), u);
}
