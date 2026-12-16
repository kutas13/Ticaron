// G09: Oyuncular arası ticaret, oyun tarafı (Oyun sınıfının parçası).
//
// Para ve stok cihazdaki kayıtta durur; ticaret ise sunucudaki "ticaret hesabı" (sanal TL) ve il bazında
// "ticaret stoğu" (emanet mal) üzerinden yapılır (supabase/ticaret.sql). Bu dosya cihaz tarafını tutar:
// * Yatırırken para/mal ÖNCE buradan düşülür ve bekleyen işlem kuyruğuna yazılır; sunucu kabul edince silinir,
//   kesin reddederse iade edilir, ağ koparsa aynı idempotency anahtarıyla yeniden denenir (para kaybolmaz/çoğalmaz).
// * Çekerken sunucu önce düşer; sonuç gelince buraya eklenir, işlem "uygulandı" olarak kayda geçer ve sunucuya
//   onay gönderilir. Eski bir kayıt geri yüklenirse sunucu "zaten onaylandı" der, ikinci kez eklenmez.
// * Sunucudaki bakiye, emanet ve mallar şirket değerine (deger) dahildir; satışlar gelir/SMM olarak işlenir.
// Karşı taraflar GERÇEK oyunculardır; burada hiçbir ilan ya da oyuncu üretilmez.
part of 'game.dart';

final Set<String> _ticaretMalSeti = {
  for (final a in araMallar) a.id,
  for (final t in fabrikaTurleri)
    if (t.id != 'petrol') // akaryakıt sunucudaki ticaret_mal tablosunda yok
      for (final r in t.receteler) ...[r.cikti, ...r.girdi.keys],
};

/// Ticarete açık mallar: ara mallar ve fabrika reçetelerinin girdi/çıktısı olan dükkân ürünleri.
/// supabase/ticaret.sql'deki ticaret_mal tablosuyla aynı liste (52 mal).
final List<String> ticaretMallari = _ticaretMalSeti.toList()..sort((a, b) => malAdi(a).compareTo(malAdi(b)));

bool ticaretMaliMi(String mal) => _ticaretMalSeti.contains(mal);

String ticaretAnahtari(String mal, int kalite) => '$mal|$kalite';

/// Sunucuya ulaşmamış (yatırma) ya da cihaza işlenip onayı gitmemiş (çekme) para/mal hareketi.
class BekleyenIslem {
  final String anahtar;

  /// 'yatir' ya da 'cek'.
  final String tur;

  /// Para tutarı (mal hareketinde 0).
  final double tutar;
  final String? mal;
  final int kalite;
  final int? il;
  final double miktar;

  /// Yatırmada malın çıktığı, çekmede gideceği yer: `f<id>` fabrika, `d<plaka>` depo.
  final String? yer;

  /// Yatırılan malın cihazdaki birim maliyeti (iade ve şirket değeri için).
  final double birimMaliyet;

  /// Çekme cihaza işlendi, sunucuya onay bekleniyor.
  bool uygulandi;
  int deneme;

  BekleyenIslem(this.anahtar, this.tur,
      {this.tutar = 0, this.mal, this.kalite = 1, this.il, this.miktar = 0, this.yer, this.birimMaliyet = 0, this.uygulandi = false, this.deneme = 0});

  bool get para => mal == null;

  Map<String, dynamic> toJson() => {
        'a': anahtar,
        't': tur,
        if (tutar > 0) 'p': tutar,
        if (mal != null) 'm': mal,
        if (kalite != 1) 'k': kalite,
        if (il != null) 'i': il,
        if (miktar > 0) 'n': miktar,
        if (yer != null) 'y': yer,
        if (birimMaliyet > 0) 'b': (birimMaliyet * 100).round() / 100,
        if (uygulandi) 'u': true,
        if (deneme > 0) 'd': deneme,
      };

  /// Bozuk ya da bilinmeyen kayıt satırı atlanır (null).
  static BekleyenIslem? fromJson(dynamic j) {
    if (j is! Map || j['a'] is! String || (j['t'] != 'yatir' && j['t'] != 'cek')) return null;
    final mal = j['m'];
    if (mal != null && (mal is! String || !ticaretMaliMi(mal))) return null;
    double d(dynamic x) => x is num && x.isFinite ? max(0.0, x.toDouble()) : 0;
    final tutar = d(j['p']), miktar = d(j['n']);
    if (mal == null ? tutar <= 0 : miktar <= 0) return null;
    final il = j['i'];
    return BekleyenIslem(j['a'], j['t'],
        tutar: tutar,
        mal: mal as String?,
        kalite: (j['k'] is num ? (j['k'] as num).toInt() : 1).clamp(0, 2),
        il: il is num ? il.toInt().clamp(1, 81) : null,
        miktar: miktar,
        yer: j['y'] is String ? j['y'] : null,
        birimMaliyet: d(j['b']),
        uygulandi: j['u'] == true,
        deneme: j['d'] is num ? (j['d'] as num).toInt() : 0);
  }
}

/// Sunucudaki ticaret hesabının cihazdaki özeti (son okunan durum) ve bekleyen işlem kuyruğu.
class TicaretYerel {
  static const enFazlaKuyruk = 40;

  /// Ticaret hesabındaki serbest bakiye ve ilan/teklif/sözleşmede emanetteki para.
  double bakiye = 0, emanetPara = 0;

  /// Sunucudaki mallar ('mal|kalite' → miktar): emanet stok + satış ilanı + teklif emaneti + gelen yoldaki mal.
  final Map<String, double> mallar = {};

  /// Malların cihazdaki birim maliyeti (yatırılan malın maliyeti, alınan malın bedel + nakliyesi).
  final Map<String, double> maliyet = {};
  final List<BekleyenIslem> kuyruk = [];

  /// Muhasebeye işlenen son sunucu işlem kimliği.
  int sonIslem = 0;

  /// Oyuncu ticaret pazarının kısa tanıtımını gördü.
  bool tanitildi = false;

  bool get bos => bakiye == 0 && emanetPara == 0 && mallar.isEmpty && maliyet.isEmpty && kuyruk.isEmpty && sonIslem == 0 && !tanitildi;

  Map<String, dynamic> toJson() => {
        if (bakiye != 0) 'b': (bakiye * 100).round() / 100,
        if (emanetPara != 0) 'e': (emanetPara * 100).round() / 100,
        if (mallar.isNotEmpty) 'm': {for (final e in mallar.entries) e.key: (e.value * 1000).round() / 1000},
        if (maliyet.isNotEmpty) 'c': {for (final e in maliyet.entries) e.key: (e.value * 100).round() / 100},
        if (kuyruk.isNotEmpty) 'q': [for (final b in kuyruk) b.toJson()],
        if (sonIslem > 0) 's': sonIslem,
        if (tanitildi) 't': 1,
      };

  void yukle(dynamic j) {
    bakiye = emanetPara = 0;
    mallar.clear();
    maliyet.clear();
    kuyruk.clear();
    sonIslem = 0;
    tanitildi = false;
    if (j is! Map) return;
    double d(dynamic x) => x is num && x.isFinite ? max(0.0, x.toDouble()) : 0;
    bakiye = d(j['b']);
    emanetPara = d(j['e']);
    for (final (hedef, ad) in [(mallar, 'm'), (maliyet, 'c')]) {
      final x = j[ad];
      if (x is! Map) continue;
      for (final e in x.entries) {
        final k = '${e.key}';
        final v = d(e.value);
        if (v > 0 && ticaretMaliMi(k.split('|').first)) hedef[k] = v;
      }
    }
    for (final q in (j['q'] as List? ?? const [])) {
      final b = BekleyenIslem.fromJson(q);
      if (b != null && kuyruk.length < enFazlaKuyruk) kuyruk.add(b);
    }
    sonIslem = j['s'] is num ? (j['s'] as num).toInt() : 0;
    tanitildi = j['t'] == 1;
  }
}

/// Ticaret hesabına mal yatırılabilecek bir kaynak (fabrika ya da depo stoğu).
class TicaretKaynagi {
  final String yer, ad, mal;
  final int plaka, kalite;
  final double miktar, birimMaliyet;
  const TicaretKaynagi(this.yer, this.ad, this.plaka, this.mal, this.kalite, this.miktar, this.birimMaliyet);
}

/// Ticaret hesabından çekilen malın konabileceği yer.
class TicaretHedefi {
  final String yer, ad;
  final int plaka;
  final double bosYer;

  /// Fabrikanın reçetesi bu malı kullanıyor mu (depoda her zaman true).
  final bool kullanir;
  const TicaretHedefi(this.yer, this.ad, this.plaka, this.bosYer, this.kullanir);
}

/// Ticaret pazarının açıldığı en yüksek şirket değeri (Zincir işletme aşaması).
const ticaretAcilisDegeri = 3000000.0;

extension TicaretOps on Oyun {
  /// Kademeli açılış: pazar, satacak/alacak malın durabileceği bir depo ya da fabrikası olan ve
  /// [ticaretAcilisDegeri]ne ulaşmış oyuncuya görünür. Ticaret hesabında bir şeyi olan için hep açık kalır.
  bool get ticaretAcik {
    final t = ticaretYerel;
    if (t.kuyruk.isNotEmpty || t.bakiye > 0 || t.emanetPara > 0 || t.mallar.isNotEmpty || t.sonIslem > 0) return true;
    return enYuksekDeger >= ticaretAcilisDegeri && (fabrikalar.isNotEmpty || depolar.isNotEmpty);
  }

  /// Sunucudaki ticaret varlıklarının şirket değerine katkısı (bekleyen yatırmalar dahil).
  double get ticaretDegeri {
    final t = ticaretYerel;
    var d = t.bakiye + t.emanetPara;
    for (final e in t.mallar.entries) {
      final p = e.key.split('|');
      d += e.value * ticaretBirimMaliyet(p.first, int.tryParse(p.last) ?? 1);
    }
    for (final b in t.kuyruk) {
      if (b.tur == 'yatir') d += b.para ? b.tutar : b.miktar * b.birimMaliyet;
    }
    return d;
  }

  /// Sunucudaki malın birim maliyeti; bilinmiyorsa toptan piyasa değeri.
  double ticaretBirimMaliyet(String mal, int kalite) =>
      ticaretYerel.maliyet[ticaretAnahtari(mal, kalite)] ?? malDegeri(mal, 34) * kaliteMaliyetCarpani[kalite.clamp(0, 2)];

  // --- Yatırılabilecek mallar ---

  /// Fabrika ve depolardaki ticarete açık mallar (en az 1 birim). Fabrika stoğu standart kalite sayılır.
  List<TicaretKaynagi> ticaretKaynaklari({String? mal}) {
    final l = <TicaretKaynagi>[];
    for (final f in fabrikalar) {
      for (final e in f.stok.entries) {
        if (e.value < 1 || !ticaretMaliMi(e.key) || (mal != null && e.key != mal)) continue;
        l.add(TicaretKaynagi('f${f.id}', f.ad, f.plaka, e.key, 1, e.value.floorToDouble(), f.maliyet[e.key] ?? 0));
      }
    }
    for (final d in depolar) {
      _depoEsitle(d);
      for (final e in d.urunStok.entries) {
        final kume = <String, (double, double)>{};
        for (final p in e.value.partiler) {
          final id = '${e.key}:${p.urun}';
          if (!ticaretMaliMi(id) || (mal != null && id != mal)) continue;
          final k = '$id|${p.kalite}';
          final o = kume[k] ?? (0.0, 0.0);
          kume[k] = (o.$1 + p.miktar, o.$2 + p.miktar * p.maliyet);
        }
        for (final x in kume.entries) {
          if (x.value.$1 < 1) continue;
          final p = x.key.split('|');
          l.add(TicaretKaynagi('d${d.plaka}', d.ad, d.plaka, p.first, int.parse(p.last), x.value.$1.floorToDouble(), x.value.$2 / x.value.$1));
        }
      }
    }
    return l;
  }

  Depo? _ticaretDepo(String yer) {
    final p = int.tryParse(yer.substring(1));
    for (final d in depolar) {
      if (d.plaka == p) return d;
    }
    return null;
  }

  /// Kaynaktan malı düşer (yatırma için). Dönüş: çıkan miktar ve birim maliyeti; olmazsa null.
  (double, double)? ticaretMalAyir(String yer, String mal, int kalite, double miktar) {
    miktar = miktar.floorToDouble();
    if (miktar < 1 || yer.length < 2) return null;
    if (yer.startsWith('f')) {
      final f = fabrikaBul(int.tryParse(yer.substring(1)) ?? -1);
      if (f == null || kalite != 1 || f.adet(mal) + 1e-6 < miktar) return null;
      final birim = f.maliyet[mal] ?? 0.0;
      final cikan = f.cek(mal, miktar);
      _bildir();
      return (cikan, birim);
    }
    final d = _ticaretDepo(yer);
    final u = malUrunu(mal);
    if (d == null || u == null) return null;
    _depoEsitle(d);
    final st = d.urunStok[u.$1.ad];
    if (st == null) return null;
    final uygun = st.partiler.where((p) => p.urun == u.$2 && p.kalite == kalite).toList()
      ..sort((a, b) => a.tazelik != b.tazelik ? a.tazelik.compareTo(b.tazelik) : a.gun.compareTo(b.gun));
    if (uygun.fold(0.0, (t, p) => t + p.miktar) + 1e-6 < miktar) return null;
    var kalan = miktar, deger = 0.0;
    for (final p in uygun) {
      if (kalan <= 1e-9) break;
      final al = min(kalan, p.miktar);
      deger += al * p.maliyet;
      p.miktar -= al;
      kalan -= al;
      if (p.miktar <= 1e-6) st.partiler.remove(p);
    }
    _depoStokGuncelle(d, u.$1.ad);
    _bildir();
    return (miktar, deger / miktar);
  }

  /// Ticaret hesabına yatırılacak parayı kasadan düşer (kendi hesapları arası aktarım, gelir/gider değil).
  bool ticaretParaAyir(double tutar) => _kalemle('ticaret', () {
    if (tutar < 1 || para + 1e-6 < tutar) return false;
    para -= tutar;
    _bildir();
    return true;
  });

  // --- Çekilen malın gideceği yer ---

  /// Bir ildeki malın konabileceği fabrika ve depolar.
  List<TicaretHedefi> ticaretHedefleri(String mal, int il) {
    final u = malUrunu(mal);
    return [
      for (final f in fabrikalar)
        if (f.plaka == il) TicaretHedefi('f${f.id}', f.ad, f.plaka, fabrikaBosYer(f, mal), f.turu.girdiler.contains(mal) || f.aktifRecete.cikti == mal),
      if (u != null)
        for (final d in depolar)
          if (d.plaka == il) TicaretHedefi('d${d.plaka}', d.ad, d.plaka, bosYer(Hedef.depo(d), u.$1), true),
    ];
  }

  /// Sunucudan çekilen malı yerine koyar. Yer artık yoksa aynı ildeki başka bir fabrika/depoya, o da yoksa
  /// toptancıya satılır (mal kaybolmaz, ikinci kez de eklenmez).
  void ticaretMalKoy(String? yer, String mal, int kalite, int il, double miktar, double birim) => _kalemle('ticaret', () {
    if (miktar <= 1e-9) return;
    final u = malUrunu(mal);
    final om = u == null ? const Omur(null, false) : urunOmru(u.$1, u.$2);
    bool koy(String y) {
      if (y.startsWith('f')) {
        final f = fabrikaBul(int.tryParse(y.substring(1)) ?? -1);
        if (f == null) return false;
        f.ekle(mal, miktar, birim);
        return true;
      }
      final d = _ticaretDepo(y);
      if (d == null || u == null) return false;
      _depoEsitle(d);
      d.urunStok
          .putIfAbsent(u.$1.ad, Stok.new)
          .ekle(Parti(u.$2, miktar, birim, kalite: kalite.clamp(0, 2), gun: bugun, tazelik: om.bozulur ? 0.7 : 1));
      _depoStokGuncelle(d, u.$1.ad);
      return true;
    }

    if (yer != null && yer.length > 1 && koy(yer)) {
      _bildir();
      return;
    }
    for (final h in ticaretHedefleri(mal, il)) {
      if (koy(h.yer)) {
        _bildir();
        return;
      }
    }
    final net = malDegeri(mal, il) * toptanSatisOrani * miktar;
    para += net;
    merkez.last
      ..gelir += net
      ..smm += miktar * birim;
    toplamSatis += net;
    _haber('📦', 'Ticaret hesabından çekilen ${malAdi(mal).toLowerCase()} için ${ilBul(il).ad} ilinde yer yoktu; toptancıya satıldı.');
    _bildir();
  });

  void ticaretParaKoy(double tutar) => _kalemle('ticaret', () {
    if (tutar <= 0) return;
    para += tutar;
    _bildir();
  });

  /// Yatırma kesin reddedildi: düşülen para/mal geri konur.
  void ticaretIadeEt(BekleyenIslem b) => _kalemle('ticaret', () {
    if (b.para) {
      para += b.tutar;
    } else {
      ticaretMalKoy(b.yer, b.mal!, b.kalite, b.il ?? 34, b.miktar, b.birimMaliyet);
    }
    _bildir();
  });

  /// Yatırılan malın maliyetini sunucudaki aynı malın maliyetiyle ağırlıklı ortalar.
  void ticaretMaliyetEkle(String mal, int kalite, double miktar, double birim) {
    final k = ticaretAnahtari(mal, kalite);
    final eldeki = ticaretYerel.mallar[k] ?? 0;
    final eski = ticaretYerel.maliyet[k] ?? birim;
    final t = eldeki + miktar;
    if (t > 0) ticaretYerel.maliyet[k] = (eldeki * eski + miktar * birim) / t;
    ticaretYerel.mallar[k] = t;
  }

  /// Sunucudan gelen özet: bakiye, emanet ve mallar.
  void ticaretOzetGuncelle(double bakiye, double emanetPara, Map<String, double> mallar) {
    final t = ticaretYerel
      ..bakiye = max(0.0, bakiye)
      ..emanetPara = max(0.0, emanetPara);
    t.mallar
      ..clear()
      ..addAll({
        for (final e in mallar.entries)
          if (e.value > 1e-6) e.key: e.value
      });
    t.maliyet.removeWhere((k, _) => !t.mallar.containsKey(k));
    _bildir();
  }

  /// Yeni sunucu işlemlerini muhasebeye işler (bir kez): satışta gelir ve SMM (+ komisyon, ödediyse nakliye),
  /// alışta malın birim maliyeti (bedel + ödediyse nakliye). Satır: [id, 's'|'a', mal, k, miktar, teslim, tutar, komisyon, nakliye, ödeyen].
  int ticaretIslemleriIsle(List<dynamic> yeni) {
    var sayi = 0;
    for (final x in yeni) {
      if (x is! List || x.length < 10) continue;
      final id = (x[0] as num).toInt();
      if (id <= ticaretYerel.sonIslem) continue;
      final mal = x[2] as String, k = (x[3] as num).toInt();
      final miktar = (x[4] as num).toDouble(), teslim = (x[5] as num).toDouble();
      final tutar = (x[6] as num).toDouble(), kom = (x[7] as num).toDouble(), nak = (x[8] as num).toDouble();
      final odeyen = x[9] as String;
      if (x[1] == 's') {
        final smm = miktar * ticaretBirimMaliyet(mal, k) + kom + (odeyen == 'satici' ? nak : 0);
        merkez.last
          ..gelir += tutar
          ..smm += smm;
        toplamSatis += tutar;
        _haber('🤝', '${malAdi(mal)} satışı: ${tl(tutar)} ticaret hesabına geçti.');
      } else {
        final kk = ticaretAnahtari(mal, k);
        final eldeki = ticaretYerel.mallar[kk] ?? 0;
        final maliyet = tutar + (odeyen == 'alici' ? nak : 0);
        final eski = ticaretYerel.maliyet[kk] ?? (teslim > 0 ? maliyet / teslim : 0);
        if (eldeki + teslim > 0) ticaretYerel.maliyet[kk] = (eldeki * eski + maliyet) / (eldeki + teslim);
        _haber('🚚', '${malAdi(mal)} alındı, yolda.');
      }
      ticaretYerel.sonIslem = id;
      sayi++;
    }
    if (sayi > 0) _bildir();
    return sayi;
  }

  Map<String, dynamic> _ticaretKaydi() => ticaretYerel.bos ? const {} : {'tc': ticaretYerel.toJson()};

  void _ticaretYukle(Map<String, dynamic> j) => ticaretYerel.yukle(j['tc']);
}
