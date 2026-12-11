// G10: İhaleler ve ticari sözleşmeler, saf kurallar (Oyun'dan bağımsız, test edilebilir).
//
// İhaleler oyun tarihinden DETERMİNİSTİK üretilir: aynı gün herkes aynı ihaleleri görür (G08 news.dart gibi,
// sunucu gerekmez). Alıcı kurumlar kurgusaldır ve "oyun içi" diye işaretlenir. Yapay zekâ rakip firma YOKTUR:
// teklif, başka bir şirketle değil sabit bir puan eşiğiyle değerlendirilir (fiyat, güvenilirlik, kapasite,
// teslimat geçmişi). Para/stok işlemleri lib/tender_ops.dart'ta, ekran lib/tender_ui.dart'ta.
import 'dart:math';

import 'news.dart' show HaberTohumu;

/// Sözleşmenin nasıl yürütüldüğü: stoktan teslim ya da kapasiteyle günlük iş.
enum IhaleTuru { mal, filo, yemek, insaat }

class IhaleSablonu {
  final String id, ad, birim;
  final IhaleTuru tur;

  /// Stoktan teslim edilen mal ("Meslek:sıra" ya da ara mal); hizmet ihalesinde null.
  final String? mal;

  /// Ölçek seçenekleri (miktar) ve aynı sıradaki teslim süreleri (gün).
  final List<int> olcekler, sureler;
  const IhaleSablonu(this.id, this.ad, this.tur, this.mal, this.birim, this.olcekler, this.sureler);
}

/// 7 şablon: görevdeki örneklerin tam ölçeği en büyük seçenektir.
const ihaleSablonlari = <IhaleSablonu>[
  IhaleSablonu('ekmek', 'Ekmek teslimatı', IhaleTuru.mal, 'Fırın:0', 'adet', [10000, 30000, 100000], [12, 18, 30]),
  IhaleSablonu('un', 'Un tedariki', IhaleTuru.mal, 'un', 'çuval', [100, 300, 1000], [14, 20, 30]),
  IhaleSablonu('tekstil', 'Tekstil ürünü üretimi', IhaleTuru.mal, 'Tekstil atölyesi:0', 'adet', [20000, 100000, 1000000], [30, 60, 150]),
  IhaleSablonu('tasima', 'Araç taşıma sözleşmesi', IhaleTuru.filo, null, 'sefer', [40, 120, 400], [10, 18, 30]),
  IhaleSablonu('lojistik', 'Uzun süreli lojistik anlaşması', IhaleTuru.filo, null, 'sefer', [720, 1440, 2880], [360, 360, 360]),
  IhaleSablonu('yemek', 'Yemek organizasyonu', IhaleTuru.yemek, null, 'porsiyon', [1000, 3000, 10000], [8, 14, 25]),
  IhaleSablonu('insaat', 'Konut inşaat projesi', IhaleTuru.insaat, null, 'konut', [20, 100, 500], [150, 300, 540]),
];

IhaleSablonu? ihaleSablonu(String id) {
  for (final s in ihaleSablonlari) {
    if (s.id == id) return s;
  }
  return null;
}

/// Kurgusal alıcı kurumlar (oyun içi; gerçek kurum değildir).
const kamuAlicilar = [
  'Kuzeyova Belediyesi',
  'Bölge Sağlık Müdürlüğü',
  'Devlet Demiryolu İşletmesi',
  'Ulusal Eğitim Kurumu',
  'Kıyı Kalkınma Ajansı',
  'Merkez Hastane Birliği',
];
const ozelAlicilar = ['Altınova Gıda', 'Mavi Çarşı Marketleri', 'Zirve Yapı', 'Tuna Catering', 'Lale Moda', 'Kıta Lojistik', 'Pınarlı Perakende'];

/// Yeni bir ihale penceresi her 5 günde başlar; ihale açılıştan itibaren 7 gün (son gün dahil) teklif alır.
const ihalePencereGunu = 5;
const ihaleAcikGun = 7;
const pencereBasinaIhale = 3;

class Ihale {
  final int id, pencere, miktar, sure, acilis, kapanis;
  final IhaleSablonu sablon;
  final bool kamu;
  final String alici;

  /// Alıcının ödeyeceği en yüksek birim fiyat, referans fiyatın bu katıdır.
  final double butceCarpani;
  const Ihale(this.id, this.pencere, this.sablon, this.miktar, this.sure, this.acilis, this.kapanis, this.kamu, this.alici, this.butceCarpani);

  IhaleTuru get tur => sablon.tur;
  String? get mal => sablon.mal;
  String get birim => sablon.birim;

  /// Günde yapılması gereken iş (sefer, porsiyon, konut) ya da teslim temposu.
  double get gunlukYuk => miktar / sure;

  String get baslik => ihaleBasligi(this);
}

String _say(num x) {
  final s = x.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

String ihaleBasligi(Ihale i) {
  final m = i.miktar;
  return switch (i.sablon.id) {
    'ekmek' => '${_say(m)} ekmek teslimatı',
    'un' => '${_say(m * 50 ~/ 1000)} ton un tedariki',
    'tekstil' => m >= 1000000 ? '1 milyon tekstil ürünü üretimi' : '${_say(m)} tekstil ürünü üretimi',
    'tasima' => '${_say(m ~/ 2)} araçlık taşıma sözleşmesi',
    'lojistik' => 'Uzun süreli lojistik anlaşması (dakikada ${(m / 360).round()} sefer)',
    'yemek' => '${_say(m)} kişilik yemek organizasyonu',
    'insaat' => '${_say(m)} konutluk inşaat projesi',
    _ => i.sablon.ad,
  };
}

/// Bir pencerenin ihaleleri (3 adet, farklı şablon). Yalnızca pencere numarasından üretilir.
List<Ihale> ihaleleriUret(int pencere) {
  final r = HaberTohumu(pencere, 1013);
  final kullanilan = <int>{};
  final l = <Ihale>[];
  for (var slot = 0; slot < pencereBasinaIhale; slot++) {
    var si = r.n(ihaleSablonlari.length);
    while (kullanilan.contains(si)) {
      si = (si + 1) % ihaleSablonlari.length;
    }
    kullanilan.add(si);
    final sb = ihaleSablonlari[si];
    final o = r.n(sb.olcekler.length);
    final kamu = r.d() < 0.5;
    final alicilar = kamu ? kamuAlicilar : ozelAlicilar;
    final alici = alicilar[r.n(alicilar.length)];
    final butce = kamu ? 1.18 + 0.12 * r.d() : 1.25 + 0.2 * r.d();
    final acilis = pencere * ihalePencereGunu;
    l.add(Ihale(pencere * 10 + slot, pencere, sb, sb.olcekler[o], sb.sureler[o], acilis, acilis + ihaleAcikGun - 1, kamu, alici, butce));
  }
  return l;
}

/// Kimliğinden ihale (kayıttan yüklerken ve sonuçlandırırken); bozuk kimlik null.
Ihale? ihaleBul(int id) {
  if (id < 0 || id % 10 >= pencereBasinaIhale) return null;
  final l = ihaleleriUret(id ~/ 10);
  return l[id % 10];
}

/// Bugün teklife açık ihaleler (en yakın kapanış önce).
List<Ihale> acikIhaleler(int bugun) {
  final son = bugun ~/ ihalePencereGunu;
  final ilk = max(0, (bugun - ihaleAcikGun + 1 + ihalePencereGunu - 1) ~/ ihalePencereGunu);
  final l = <Ihale>[];
  for (var p = ilk; p <= son; p++) {
    for (final i in ihaleleriUret(p)) {
      if (i.acilis <= bugun && bugun <= i.kapanis) l.add(i);
    }
  }
  l.sort((a, b) => a.kapanis != b.kapanis ? a.kapanis.compareTo(b.kapanis) : a.id.compareTo(b.id));
  return l;
}

// --- Değerlendirme ---

/// Alt sınır: referansın bu oranının altı "aşırı düşük" sayılır ve elenir.
const ihaleEnDusukOran = 0.65;

/// Kapasite oranı bunun altındaysa teslim edilemeyeceği için elenir.
const ihaleEnAzKapasite = 0.5;

/// Kamu ihalesine girmek için en düşük itibar.
const kamuEnAzItibar = 25.0;

class IhaleSonucu {
  /// Değerlendirmeye girebildi mi; girmediyse [red] nedeni.
  final bool girdi;
  final String? red;
  final double fiyat, guven, kapasite, gecmis, toplam, esik;
  const IhaleSonucu(this.girdi, this.red, this.fiyat, this.guven, this.kapasite, this.gecmis, this.toplam, this.esik);
  bool get kazandi => girdi && toplam >= esik;
}

/// Sabit kural: ağırlıklı puan, eşik (kamu 60, özel 58). Başka bir şirketle yarışılmaz.
/// [referans]: piyasa birim fiyatı; [itibar] 0-100; [krediNotu] 0-1900; [kapasiteOrani] 0-1 (teslim edilebilen oran).
IhaleSonucu ihaleDegerlendir(Ihale i,
    {required double referans, required double teklif, required double itibar, required double krediNotu, required double kapasiteOrani, required int tamam, required int basarisiz}) {
  final butce = referans * i.butceCarpani;
  final guven = (0.7 * itibar.clamp(0.0, 100.0) + 0.3 * (krediNotu / 1900 * 100).clamp(0.0, 100.0));
  final gecmis = (tamam + 2) / (tamam + basarisiz + 4) * 100;
  final kap = kapasiteOrani.clamp(0.0, 1.0) * 100;
  final fiyat = butce - 0.8 * referans <= 0 ? 0.0 : ((butce - teklif) / (butce - 0.8 * referans)).clamp(0.0, 1.0) * 100;
  final esik = i.kamu ? 60.0 : 58.0;
  final w = i.kamu ? const [0.40, 0.25, 0.20, 0.15] : const [0.35, 0.25, 0.25, 0.15];
  final toplam = fiyat * w[0] + guven * w[1] + kap * w[2] + gecmis * w[3];
  String? red;
  if (!(teklif.isFinite) || teklif <= 0) {
    red = 'Geçerli bir fiyat gir.';
  } else if (teklif > butce + 1e-9) {
    red = 'Teklif alıcının bütçesini aşıyor.';
  } else if (teklif < referans * ihaleEnDusukOran) {
    red = 'Aşırı düşük teklif: zararına çalışma riski nedeniyle elendi.';
  } else if (kapasiteOrani < ihaleEnAzKapasite) {
    red = 'Kapasite yetersiz: bu işi zamanında teslim edemezsin.';
  } else if (i.kamu && itibar < kamuEnAzItibar) {
    red = 'İtibarın düşük: kamu ihalelerine giremezsin.';
  }
  return IhaleSonucu(red == null, red, fiyat, guven, kap, gecmis, toplam, esik);
}

/// Aynı anda yürütülebilecek ihale sözleşmesi sayısı (aşamayla artar).
int ihaleSozlesmeSiniri(int asama) => 3 + asama;

// --- Sözleşme ve geçmiş ---

class IhaleSozlesmesi {
  final int id, baslangic, termin;

  /// Birim fiyat (KDV hariç) ve miktar.
  final double birimFiyat, miktar;

  /// Teslim edilen miktar, tahsil edilen net gelir ve gerçekleşen maliyet.
  double ilerleme, gelir, maliyet;

  /// Mal sözleşmesinde her gün eldeki stoktan kendiliğinden teslim (varsayılan açık).
  bool oto;
  IhaleSozlesmesi(this.id, this.miktar, this.baslangic, this.termin, this.birimFiyat, {this.ilerleme = 0, this.gelir = 0, this.maliyet = 0, this.oto = true});

  double get kalan => max(0.0, miktar - ilerleme);
  bool get bitti => kalan <= 1e-6;
  double get oran => miktar <= 0 ? 1 : (ilerleme / miktar).clamp(0.0, 1.0);

  static double _y(double v) => (v * 100).round() / 100;
  List<num> toJson() => [id, miktar, baslangic, termin, _y(birimFiyat), _y(ilerleme), _y(gelir), _y(maliyet), oto ? 1 : 0];

  static IhaleSozlesmesi? fromJson(dynamic j) {
    if (j is! List || j.length < 9 || j.any((x) => x is! num)) return null;
    double d(int i) => (j[i] as num).toDouble().isFinite ? (j[i] as num).toDouble() : 0;
    final id = (j[0] as num).toInt();
    if (ihaleBul(id) == null || d(1) <= 0 || d(4) <= 0) return null;
    return IhaleSozlesmesi(id, d(1), (j[2] as num).toInt(), (j[3] as num).toInt(), d(4),
        ilerleme: max(0.0, min(d(1), d(5))), gelir: max(0.0, d(6)), maliyet: max(0.0, d(7)), oto: j[8] == 1);
  }
}

/// Tamamlanan (ya da tamamlanamayan) sözleşmenin kısa kaydı; en çok [IhaleDurumu.enFazlaGecmis] tane tutulur.
class IhaleKaydi {
  final int id, bitis;
  final double gelir, net;
  final bool zamaninda;
  const IhaleKaydi(this.id, this.gelir, this.net, this.zamaninda, this.bitis);

  List<num> toJson() => [id, gelir.round(), net.round(), zamaninda ? 1 : 0, bitis];
  static IhaleKaydi? fromJson(dynamic j) {
    if (j is! List || j.length < 5 || j.any((x) => x is! num)) return null;
    final id = (j[0] as num).toInt();
    if (ihaleBul(id) == null) return null;
    return IhaleKaydi(id, (j[1] as num).toDouble(), (j[2] as num).toDouble(), j[3] == 1, (j[4] as num).toInt());
  }
}

/// İhale sisteminin oyuncuya ait kalıcı durumu. İtibar (0-100) ayrıca ihracat sözleşmelerini ve kredi notunu etkiler.
class IhaleDurumu {
  static const enFazlaGecmis = 50;
  static const enFazlaTeklif = 12;
  static const baslangicItibari = 50.0;
  double itibar = baslangicItibari;
  bool tanitildi = false;
  int tamam = 0, basarisiz = 0;

  /// Verilen ama sonuçlanmamış teklifler (ihale kimliği → birim fiyat).
  final Map<int, double> teklifler = {};
  final List<IhaleSozlesmesi> sozlesmeler = [];
  final List<IhaleKaydi> gecmis = [];

  bool get bos => itibar == baslangicItibari && !tanitildi && tamam == 0 && basarisiz == 0 && teklifler.isEmpty && sozlesmeler.isEmpty && gecmis.isEmpty;

  void itibarDegis(double d) => itibar = (itibar + d).clamp(0.0, 100.0);

  void kayitEkle(IhaleKaydi k) {
    gecmis.add(k);
    while (gecmis.length > enFazlaGecmis) {
      gecmis.removeAt(0);
    }
  }

  Map<String, dynamic> toJson() => {
        if (itibar != baslangicItibari) 'i': (itibar * 100).round() / 100,
        if (tanitildi) 't': 1,
        if (tamam > 0 || basarisiz > 0) 'c': [tamam, basarisiz],
        if (teklifler.isNotEmpty) 'b': {for (final e in teklifler.entries) '${e.key}': (e.value * 100).round() / 100},
        if (sozlesmeler.isNotEmpty) 's': [for (final s in sozlesmeler) s.toJson()],
        if (gecmis.isNotEmpty) 'g': [for (final k in gecmis) k.toJson()],
      };

  void yukle(dynamic j) {
    itibar = baslangicItibari;
    tanitildi = false;
    tamam = basarisiz = 0;
    teklifler.clear();
    sozlesmeler.clear();
    gecmis.clear();
    if (j is! Map) return;
    final i = j['i'];
    if (i is num && i.isFinite) itibar = i.toDouble().clamp(0.0, 100.0);
    tanitildi = j['t'] == 1;
    if (j['c'] case [final a, final b]) {
      tamam = a is num ? max(0, a.toInt()) : 0;
      basarisiz = b is num ? max(0, b.toInt()) : 0;
    }
    final b = j['b'];
    if (b is Map) {
      for (final e in b.entries) {
        final id = int.tryParse('${e.key}');
        final v = e.value;
        if (id != null && v is num && v.isFinite && v > 0 && ihaleBul(id) != null && teklifler.length < enFazlaTeklif) teklifler[id] = v.toDouble();
      }
    }
    for (final x in (j['s'] as List? ?? const [])) {
      final s = IhaleSozlesmesi.fromJson(x);
      if (s != null && sozlesmeler.length < 12 && !sozlesmeler.any((e) => e.id == s.id)) sozlesmeler.add(s);
    }
    for (final x in (j['g'] as List? ?? const [])) {
      final k = IhaleKaydi.fromJson(x);
      if (k != null) kayitEkle(k);
    }
  }
}
