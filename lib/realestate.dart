// G11: Gayrimenkul ve inşaat, saf veri ve kurallar (oyun durumuna bağlanan kısım lib/realestate_ops.dart'ta).
//
// * 13 gayrimenkul türü; her birinin değeri, kira getirisi, bakım gideri ve il duyarlılığı farklıdır.
// * Değer kayıtlı değildir: m² x il m² fiyatı (G06 ilMulkFiyati: enflasyon, il endeksi, G08 olayları) canlı hesaplanır.
// * İnşaat projesi: arsa -> ruhsat -> günlük ilerleme (malzeme stoktan, işçilik nakit) -> bitmiş bina.
import 'dart:math';

enum MulkTuru { arsa, tarla, dukkan, depo, fabrika, apartman, villa, site, avm, otel, plaza, isMerkezi, holding }

/// Gayrimenkulün işletmeye verebileceği yer (kira yerine kendi binasını kullanma).
enum MulkKullanim { yok, sube, depo, fabrika }

class TurBilgisi {
  final String ad, aciklama;

  /// Değer arsa m² fiyatından mı (arsa, tarla) konut m² fiyatından mı hesaplanır.
  final bool arsaTabanli;

  /// Konut: daire/villa adedi vardır, kira KDV'sizdir. Yapı: bakım durumu değeri etkiler.
  final bool konut, yapi;

  /// Fiyat oranı (m² fiyatı x oran), yıllık kira getirisi, bakım ve emlak vergisi oranı (değer üzerinden).
  final double fiyat, getiri, bakim, vergi;

  /// İl ekonomi endeksine ek duyarlılık (üs): arsa il büyüdükçe hızlı, tarla yavaş değerlenir.
  final double duyarlilik;

  /// Kira KDV'si, açılış için gereken en yüksek şirket değeri.
  final double kdv, acilis;

  /// Satın alma m² seçenekleri, konutta bir birimin brüt m²'si.
  final List<double> boyutlar;
  final double birimM2;
  final MulkKullanim kullanim;
  final int kapasite;

  /// İnşaat: emsal (arsa m² x emsal = brüt), maliyet çarpanı, en küçük arsa, temel süre ve ruhsat günü.
  final bool insa;
  final double emsal, maliyet, minArsa;
  final int sure, ruhsat;
  const TurBilgisi(this.ad, this.aciklama,
      {this.arsaTabanli = false,
      this.konut = false,
      this.yapi = true,
      required this.fiyat,
      required this.getiri,
      required this.bakim,
      required this.vergi,
      this.duyarlilik = 0,
      this.kdv = 0.2,
      required this.acilis,
      required this.boyutlar,
      this.birimM2 = 0,
      this.kullanim = MulkKullanim.yok,
      this.kapasite = 1,
      this.insa = false,
      this.emsal = 0,
      this.maliyet = 1,
      this.minArsa = 0,
      this.sure = 0,
      this.ruhsat = 0});
}

const turBilgileri = <MulkTuru, TurBilgisi>{
  MulkTuru.arsa: TurBilgisi('Arsa', 'Üzerine proje yapılabilir. Kira getirisi çok düşük, il büyüdükçe hızlı değerlenir.',
      arsaTabanli: true, yapi: false, fiyat: 1.0, getiri: 0.008, bakim: 0.001, vergi: 0.003, duyarlilik: 0.6, kdv: 0, acilis: 2500000, boyutlar: [250, 500, 1000, 2500, 5000]),
  MulkTuru.tarla: TurBilgisi('Tarla', 'Tarım arazisi. Düşük ama istikrarlı kira; tarımı güçlü illerde daha değerli.',
      arsaTabanli: true, yapi: false, fiyat: 0.12, getiri: 0.025, bakim: 0.004, vergi: 0.001, duyarlilik: -0.3, kdv: 0, acilis: 2500000, boyutlar: [5000, 20000, 50000, 100000]),
  MulkTuru.dukkan: TurBilgisi('Dükkân', 'Kendi şubende kullanırsan kira ödemezsin, değilse kiraya verirsin.',
      fiyat: 1.1, getiri: 0.065, bakim: 0.010, vergi: 0.004, duyarlilik: 0.1, acilis: 2500000, boyutlar: [60, 120, 250],
      kullanim: MulkKullanim.sube, insa: true, emsal: 1.0, maliyet: 0.95, minArsa: 100, sure: 90, ruhsat: 20),
  MulkTuru.depo: TurBilgisi('Depo', 'Lojistik gücü yüksek illerde değerli. Aynı ildeki deponda kira yerine kullanılır.',
      fiyat: 0.70, getiri: 0.08, bakim: 0.012, vergi: 0.004, acilis: 5000000, boyutlar: [500, 1500, 4000],
      kullanim: MulkKullanim.depo, insa: true, emsal: 1.0, maliyet: 0.55, minArsa: 600, sure: 80, ruhsat: 20),
  MulkTuru.fabrika: TurBilgisi('Fabrika binası', 'Sanayi illerinde değerli. Aynı ildeki fabrikanda kira yerine kullanılır.',
      fiyat: 0.85, getiri: 0.085, bakim: 0.020, vergi: 0.004, duyarlilik: -0.1, acilis: 50000000, boyutlar: [1500, 5000, 12000],
      kullanim: MulkKullanim.fabrika, insa: true, emsal: 0.8, maliyet: 0.7, minArsa: 3000, sure: 150, ruhsat: 40),
  MulkTuru.apartman: TurBilgisi('Apartman', 'Daireler tek tek satılır ya da kiraya verilir. Konut kirası KDV\'sizdir.',
      konut: true, fiyat: 0.88, getiri: 0.05, bakim: 0.013, vergi: 0.002, duyarlilik: 0.2, kdv: 0, acilis: 15000000, boyutlar: [1500, 3000, 6000], birimM2: 125,
      insa: true, emsal: 1.6, maliyet: 1.0, minArsa: 500, sure: 120, ruhsat: 25),
  MulkTuru.villa: TurBilgisi('Villa', 'Pahalı ve az bulunur; düşük getirili ama değerli.',
      konut: true, fiyat: 1.8, getiri: 0.035, bakim: 0.016, vergi: 0.002, duyarlilik: 0.3, kdv: 0, acilis: 15000000, boyutlar: [250, 400, 600], birimM2: 250,
      insa: true, emsal: 0.5, maliyet: 1.35, minArsa: 1000, sure: 110, ruhsat: 20),
  MulkTuru.site: TurBilgisi('Konut sitesi', 'Çok daireli, sosyal tesisli; yüksek bakım gideri.',
      konut: true, fiyat: 0.98, getiri: 0.055, bakim: 0.018, vergi: 0.002, duyarlilik: 0.2, kdv: 0, acilis: 50000000, boyutlar: [8000, 20000], birimM2: 140,
      insa: true, emsal: 0.9, maliyet: 1.1, minArsa: 4000, sure: 220, ruhsat: 45),
  MulkTuru.avm: TurBilgisi('AVM', 'Büyük kentlerde yüksek kira getirir; birden çok şubeni barındırabilir.',
      fiyat: 1.15, getiri: 0.08, bakim: 0.025, vergi: 0.004, duyarlilik: 0.1, acilis: 150000000, boyutlar: [8000, 20000, 50000],
      kullanim: MulkKullanim.sube, kapasite: 6, insa: true, emsal: 1.2, maliyet: 1.5, minArsa: 8000, sure: 300, ruhsat: 60),
  MulkTuru.otel: TurBilgisi('Otel', 'Turizm illerinde yazın çok kazandırır, kışın düşer.',
      fiyat: 1.0, getiri: 0.09, bakim: 0.032, vergi: 0.004, duyarlilik: 0.1, acilis: 150000000, boyutlar: [3000, 8000, 20000],
      insa: true, emsal: 2.0, maliyet: 1.7, minArsa: 2500, sure: 280, ruhsat: 55),
  MulkTuru.plaza: TurBilgisi('Plaza', 'Büyük şehirde ofis kirası; şubelerini yönetim katlarında toplayabilirsin.',
      fiyat: 1.0, getiri: 0.075, bakim: 0.020, vergi: 0.004, duyarlilik: 0.15, acilis: 250000000, boyutlar: [2000, 6000, 15000],
      kullanim: MulkKullanim.sube, kapasite: 8, insa: true, emsal: 3.0, maliyet: 1.8, minArsa: 2000, sure: 320, ruhsat: 60),
  MulkTuru.isMerkezi: TurBilgisi('İş merkezi', 'Orta ölçekli ofis binası; küçük firmalara kiralanır.',
      fiyat: 0.95, getiri: 0.07, bakim: 0.018, vergi: 0.004, duyarlilik: 0.15, acilis: 250000000, boyutlar: [3000, 8000],
      kullanim: MulkKullanim.sube, kapasite: 4, insa: true, emsal: 1.5, maliyet: 1.4, minArsa: 2500, sure: 240, ruhsat: 45),
  MulkTuru.holding: TurBilgisi('Holding binası', 'Şirketinin sembolü; çok sayıda şubeni içine alır.',
      fiyat: 1.0, getiri: 0.065, bakim: 0.015, vergi: 0.004, duyarlilik: 0.1, acilis: 1000000000, boyutlar: [10000, 25000],
      kullanim: MulkKullanim.sube, kapasite: 10, insa: true, emsal: 4.0, maliyet: 2.0, minArsa: 2500, sure: 420, ruhsat: 90),
};

extension MulkTuruBilgi on MulkTuru {
  TurBilgisi get bilgi => turBilgileri[this]!;
  String get ad => bilgi.ad;
}

/// Kalite düzeyi (inşaat): maliyet, değer ve süre çarpanı.
const insaatKaliteAdlari = ['Ekonomik', 'Standart', 'Lüks'];
const insaatKaliteMaliyet = [0.82, 1.0, 1.3];
const insaatKaliteDeger = [0.93, 1.0, 1.18];
const insaatKaliteSure = [0.95, 1.0, 1.15];

/// Brüt m² başına inşaat malzemesi (temel miktar; tür maliyet çarpanı ve kaliteyle çarpılır).
/// Kimlikler fabrika/ticaret mal kimlikleridir: Nalbur:3 çimento, Nalbur:1 boya (dükkân ürünleri sektör birimiyle, ~2.500 TL/birim; çelik ton, kum ton, kereste m³).
const insaatMalzemesi = <String, double>{'Nalbur:3': 1.0, 'celik': 0.25, 'kum': 8.0, 'kereste': 0.35, 'Nalbur:1': 0.15};

/// Brüt m² başına işçilik ve diğer giderler (proje, ruhsat, ekipman, taşeron payı), oyun başı TL.
const insaatIscilikM2 = 6600.0, insaatDigerM2 = 2500.0;

/// Alıcı ve satıcı için tapu harcı ve emlakçı komisyonu (her biri değer üzerinden).
const tapuHarci = 0.02, emlakKomisyonu = 0.02;

/// Gayrimenkul sayısı sınırı (kayıt boyutu ve performans) ve eş zamanlı proje sınırı.
const enFazlaMulk = 60, enFazlaProje = 5;

/// Yeni yapının ilk satışında KDV'li sayıldığı süre (gün).
const yeniYapiGunu = 720;

/// Kısmen sabit ilan kalitesi: hafta, il ve türe göre deterministik (0,95-1,05).
double ilanKalitesi(int hafta, int plaka, MulkTuru t, double m2) {
  var h = (hafta * 73856093) ^ (plaka * 19349663) ^ (t.index * 83492791) ^ (m2.round() * 2654435761);
  h = (h ^ (h >> 13)) & 0x7fffffff;
  return 0.95 + 0.10 * ((h % 1000) / 999);
}

/// İlin özelliğine göre değer çarpanı ve kira talebi (0-1).
/// [turizm], [sanayi], [tarim], [lojistik], [alimGucu]: 0-100; [kent]: 0-1.
double ilDegerFaktoru(MulkTuru t, {required int turizm, required int sanayi, required int tarim, required int lojistik, required int alimGucu}) => switch (t) {
      MulkTuru.otel => 0.9 + 0.3 * turizm / 100,
      MulkTuru.tarla => 0.75 + 0.5 * tarim / 100,
      MulkTuru.depo => 0.92 + 0.16 * lojistik / 100,
      MulkTuru.fabrika => 0.92 + 0.16 * sanayi / 100,
      MulkTuru.avm || MulkTuru.plaza || MulkTuru.isMerkezi || MulkTuru.holding => 0.97 + 0.06 * min(1.0, alimGucu / 100),
      _ => 1.0,
    };

double ilKiraTalebi(MulkTuru t, {required int turizm, required int sanayi, required int tarim, required int lojistik, required int alimGucu, required double kent}) {
  final a = alimGucu / 100;
  return switch (t) {
    MulkTuru.otel => turizm / 100,
    MulkTuru.tarla => tarim / 100,
    MulkTuru.depo => lojistik / 100,
    MulkTuru.fabrika => sanayi / 100,
    MulkTuru.apartman || MulkTuru.villa || MulkTuru.site => 0.6 * a + 0.4 * kent,
    MulkTuru.arsa => 0.5,
    _ => 0.5 * a + 0.5 * kent,
  };
}

class Mulk {
  final int id;
  final MulkTuru tur;
  final int plaka;

  /// Toplam m² (arsa/tarla: alan, yapı: brüt) ve birim sayısı (daire, villa; diğerlerinde 1).
  double m2;
  int adet;

  /// Konum/yapı kalitesi (değeri çarpar), defter maliyeti, bakım durumu (0-1).
  double kalite, maliyet, durum;

  /// Alış ya da tamamlanma günü, kirada olan birim sayısı, son kira/gider hesabı günü.
  int alisGunu, kiradaAdet, sonGun;

  /// Yeni yapı (ilk satışta KDV'li).
  bool yeni;

  /// Bu gayrimenkulü kullanan işletmeler (kira ödemez): şube 's...', depo 'd<plaka>', fabrika 'f<id>'.
  final List<String> kullanan;
  Mulk(this.id, this.tur, this.plaka, this.m2, this.adet,
      {this.kalite = 1, this.maliyet = 0, this.durum = 1, this.alisGunu = 0, this.kiradaAdet = 0, this.sonGun = 0, this.yeni = false, List<String>? kullanan})
      : kullanan = kullanan ?? [];

  TurBilgisi get bilgi => tur.bilgi;

  Map<String, dynamic> toJson() => {
        'i': id,
        't': tur.index,
        'p': plaka,
        'm': (m2 * 10).round() / 10,
        'a': adet,
        'k': (kalite * 10000).round() / 10000,
        'c': maliyet.round(),
        'g': alisGunu,
        'd': (durum * 1000).round() / 1000,
        'r': kiradaAdet,
        's': sonGun,
        if (yeni) 'y': 1,
        if (kullanan.isNotEmpty) 'u': kullanan,
      };

  static Mulk? oku(dynamic x) {
    if (x is! Map) return null;
    int i(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;
    double f(dynamic v, [double d = 0]) => v is num && v.isFinite ? v.toDouble() : d;
    final t = i(x['t'], -1);
    if (t < 0 || t >= MulkTuru.values.length) return null;
    final tur = MulkTuru.values[t];
    final adet = max(1, i(x['a'], 1));
    final m = Mulk(i(x['i']), tur, i(x['p'], 34).clamp(1, 81), max(1.0, f(x['m'], 1)), adet,
        kalite: f(x['k'], 1).clamp(0.5, 2.0),
        maliyet: max(0.0, f(x['c'])),
        durum: f(x['d'], 1).clamp(0.0, 1.0),
        alisGunu: i(x['g']),
        kiradaAdet: i(x['r']).clamp(0, adet),
        sonGun: i(x['s']),
        yeni: x['y'] == 1);
    final u = x['u'];
    if (u is List) m.kullanan.addAll([for (final e in u) if (e is String && e.length < 40) e].take(tur.bilgi.kapasite));
    return m;
  }
}

/// Bir inşaat projesi: arsadan bitmiş binaya.
class GmProje {
  final int id;
  final MulkTuru tur;
  final int plaka;
  final double arsaM2, brut;
  final int adet, kalite, sure, baslangic;

  /// Planlanan toplam işçilik ve diğer gider, malzeme planı (birim) ve şimdiye kadar teslim edilen malzeme.
  final double iscilik, diger;
  final Map<String, double> malPlan, malTeslim;

  /// Ruhsat için kalan gün, ilerleme (0-1), şimdiye kadar harcanan/aktarılan toplam maliyet (arsa dahil).
  int ruhsat;
  double ilerleme, maliyet;

  /// Ön satış: satılan birim ve tahsil edilen tutar (teslime kadar borçtur).
  int onAdet;
  double onTutar;

  /// Son günlük durumun açıklaması (kaydedilmez).
  String durum = '';
  GmProje(this.id, this.tur, this.plaka, this.arsaM2, this.brut, this.adet, this.kalite, this.sure, this.baslangic, this.iscilik, this.diger, this.malPlan,
      {this.ruhsat = 0, this.ilerleme = 0, this.maliyet = 0, this.onAdet = 0, this.onTutar = 0, Map<String, double>? malTeslim})
      : malTeslim = malTeslim ?? {};

  bool get bitti => ilerleme >= 1 - 1e-9;
  bool get insaatta => ruhsat <= 0 && !bitti;

  Map<String, dynamic> toJson() => {
        'i': id,
        't': tur.index,
        'p': plaka,
        'a': arsaM2.round(),
        'b': brut.round(),
        'n': adet,
        'k': kalite,
        's': sure,
        'g': baslangic,
        'w': iscilik.round(),
        'o': diger.round(),
        'mp': {for (final e in malPlan.entries) e.key: (e.value * 10).round() / 10},
        'mt': {for (final e in malTeslim.entries) e.key: e.value.round()},
        'r': ruhsat,
        'l': (ilerleme * 10000).round(),
        'c': maliyet.round(),
        if (onAdet > 0) 'oa': onAdet,
        if (onTutar > 0) 'ot': onTutar.round(),
      };

  static GmProje? oku(dynamic x, bool Function(String) gecerliMal) {
    if (x is! Map) return null;
    int i(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;
    double f(dynamic v, [double d = 0]) => v is num && v.isFinite ? v.toDouble() : d;
    final t = i(x['t'], -1);
    if (t < 0 || t >= MulkTuru.values.length || !MulkTuru.values[t].bilgi.insa) return null;
    Map<String, double> harita(dynamic m) => {
          if (m is Map)
            for (final e in m.entries)
              if (e.key is String && e.value is num && gecerliMal(e.key as String)) e.key as String: max(0.0, (e.value as num).toDouble()),
        };
    final adet = max(1, i(x['n'], 1));
    final p = GmProje(i(x['i']), MulkTuru.values[t], i(x['p'], 34).clamp(1, 81), max(1.0, f(x['a'], 1)), max(1.0, f(x['b'], 1)), adet, i(x['k'], 1).clamp(0, 2),
        max(1, i(x['s'], 1)), i(x['g']), max(0.0, f(x['w'])), max(0.0, f(x['o'])), harita(x['mp']),
        ruhsat: max(0, i(x['r'])),
        ilerleme: (f(x['l']) / 10000).clamp(0.0, 1.0),
        maliyet: max(0.0, f(x['c'])),
        onAdet: i(x['oa']).clamp(0, adet),
        onTutar: max(0.0, f(x['ot'])),
        malTeslim: harita(x['mt']));
    if (p.onAdet == 0) p.onTutar = 0;
    return p;
  }
}

/// Oyuncunun gayrimenkul portföyü ve projeleri. Kayıt: 'gm'.
class GayrimenkulDurumu {
  final List<Mulk> mulkler = [];
  final List<GmProje> projeler = [];
  int sayac = 0;
  bool tanitildi = false;

  /// Şimdiye kadar tahsil edilen net kira ve satış/teslim kârı (özet gösterim).
  double kiraToplami = 0, satisKari = 0;

  /// Kullanımdaki gayrimenkul anahtarları (kira hesabı hızlı bakar); [yenile] ile güncellenir.
  final Set<String> kullanilanlar = {};

  bool get bos => mulkler.isEmpty && projeler.isEmpty && !tanitildi && sayac == 0;

  void yenile() {
    kullanilanlar
      ..clear()
      ..addAll([for (final m in mulkler) ...m.kullanan]);
  }

  Map<String, dynamic> toJson() => {
        'n': sayac,
        if (tanitildi) 't': 1,
        if (kiraToplami > 0) 'kt': kiraToplami.round(),
        if (satisKari != 0) 'sk': satisKari.round(),
        if (mulkler.isNotEmpty) 'm': [for (final m in mulkler) m.toJson()],
        if (projeler.isNotEmpty) 'p': [for (final p in projeler) p.toJson()],
      };

  void yukle(dynamic j, bool Function(String) gecerliMal) {
    mulkler.clear();
    projeler.clear();
    sayac = 0;
    tanitildi = false;
    kiraToplami = 0;
    satisKari = 0;
    if (j is! Map) return yenile();
    sayac = j['n'] is num ? (j['n'] as num).toInt() : 0;
    tanitildi = j['t'] == 1;
    kiraToplami = j['kt'] is num ? (j['kt'] as num).toDouble() : 0;
    satisKari = j['sk'] is num ? (j['sk'] as num).toDouble() : 0;
    final m = j['m'], p = j['p'];
    if (m is List) {
      for (final x in m.take(enFazlaMulk + enFazlaProje)) {
        final k = Mulk.oku(x);
        if (k != null) mulkler.add(k);
      }
    }
    if (p is List) {
      for (final x in p.take(enFazlaProje)) {
        final k = GmProje.oku(x, gecerliMal);
        if (k != null) projeler.add(k);
      }
    }
    for (final k in [...mulkler.map((e) => e.id), ...projeler.map((e) => e.id)]) {
      sayac = max(sayac, k);
    }
    yenile();
  }
}
