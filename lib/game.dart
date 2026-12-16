// Oyunun kuralları. Arayüzden bağımsız; test edilebilir.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'accounting.dart';
import 'board.dart';
import 'data.dart';
import 'ecommerce.dart';
import 'economy.dart';
import 'factory.dart';
import 'finance.dart';
import 'franchise.dart';
import 'ownership.dart';
import 'jobs.dart';
import 'market.dart';
import 'market_share.dart';
import 'marketing.dart';
import 'news.dart';
import 'products.dart';
import 'provinces.dart';
import 'realestate.dart';
import 'risk.dart';
import 'sound.dart';
import 'staff.dart';
import 'stock.dart';
import 'suppliers.dart';
import 'servet.dart';
import 'tender.dart';
import 'trade_intl.dart';
import 'ulke.dart';

export 'accounting.dart';
export 'board.dart';
export 'economy.dart';
export 'factory.dart';
export 'finance.dart';
export 'jobs.dart';
export 'market.dart';
export 'market_share.dart';
export 'news.dart';
export 'products.dart';
export 'provinces.dart';
export 'staff.dart';
export 'stock.dart';
export 'suppliers.dart';
export 'tender.dart';
export 'trade_intl.dart';

part 'accounting_ops.dart';
part 'board_ops.dart';
part 'kapat_ops.dart';
part 'odeme_ops.dart';
part 'daily_ops.dart';
part 'ecommerce_ops.dart';
part 'factory_ops.dart';
part 'finance_ops.dart';
part 'franchise_ops.dart';
part 'jobs_ops.dart';
part 'jobs_ops2.dart';
part 'jobs_ops3.dart';
part 'jobs_ops4.dart';
part 'market_share_ops.dart';
part 'marketing_ops.dart';
part 'news_ops.dart';
part 'ownership_ops.dart';
part 'provinces_ops.dart';
part 'realestate_ops.dart';
part 'risk_ops.dart';
part 'staff_ops.dart';
part 'stock_ops.dart';
part 'tender_ops.dart';
part 'trade_ops.dart';
part 'trade_intl_ops.dart';
part 'servet_ops.dart';
part 'ulke_ops.dart';

/// Bir dükkanın (ya da merkezin) bir aylık gelir tablosu. Tutarlar KDV hariç.
/// G14: amortisman (filo gibi duran varlıkların eskimesi) ve finans (gerçekleşen yatırım kâr/zararı: hisse, fon,
/// döviz, altın, tahvil; stopajla vergilendiği için kurumlar vergisi matrahına girmez).
class AyHesabi {
  final int ay;

  /// gelir: net satış; smm: satılan malın maliyeti (alış + nakliye).
  double gelir, smm, kira, maas, fatura, reklam, faiz, vergi, amortisman, finans;
  AyHesabi(this.ay,
      {this.gelir = 0,
      this.smm = 0,
      this.kira = 0,
      this.maas = 0,
      this.fatura = 0,
      this.reklam = 0,
      this.faiz = 0,
      this.vergi = 0,
      this.amortisman = 0,
      this.finans = 0});

  double get gider => smm + kira + maas + fatura + reklam + faiz + vergi + amortisman;
  double get net => gelir + finans - gider;
  double get brutKar => gelir - smm;

  /// gelirTablosuAdlari sırasıyla.
  List<double> get kalemler => [gelir, smm, kira, maas, fatura, reklam, faiz, vergi, amortisman, finans];

  List<num> toJson() => [ay, gelir, smm, kira, maas, fatura, reklam, faiz, vergi, if (amortisman != 0 || finans != 0) ...[amortisman, finans]];

  /// Eski kayıtlarda 5 alan vardı (ay, gelir, mal, kira, maaş); k ile ölçeklenir.
  factory AyHesabi.fromJson(List<dynamic> j, [double k = 1]) {
    double d(int i) => i < j.length ? (j[i] as num).toDouble() * k : 0;
    return AyHesabi(j[0], gelir: d(1), smm: d(2), kira: d(3), maas: d(4), fatura: d(5), reklam: d(6), faiz: d(7), vergi: d(8), amortisman: d(9), finans: d(10));
  }
}

class Sube {
  final String meslekAdi;
  final int plaka;

  /// Zincirin adı ve bu şubenin zincirdeki sırası (1, 2, 3...).
  String zincir;
  int no;
  int seviye;

  /// Raftaki ürün adedi ve ortalama birim maliyeti (alış + nakliye, KDV hariç).
  double stok, birimMaliyet;

  /// Satış fiyatı = piyasa fiyatı x fiyatCarpani.
  double fiyatCarpani;
  double yatirim;

  /// 1 ile 5 arası müşteri memnuniyeti.
  double memnuniyet;
  bool mulk;
  double mulkDegeri;
  String? reklam;
  int reklamBitis;

  /// Çalışanlar (G05): tek tek kişiler. Eski kodlar için [personel] rol kümesi gibi davranır.
  final List<Kisi> kadro;
  late final Set<String> personel = PersonelKumesi(() => kadro, (r) => kadroEkle(Kisi.eski(r, tohumKar([plaka, no, kadro.length, roller.indexWhere((x) => x.id == r)]))), ikYenile);
  IkEtki? _ik;
  int _ikSeviye = 0;

  /// Holdingdeki yönetim yükünün bu şubeye etkisi (1 = yok); günlük hesaplanır, kaydedilmez.
  double ikYonetim = 1;

  /// Oyuncunun rafa koyduğu ürünler (urunleri listesindeki sıra); null: ilk ürünler.
  List<int>? raf;

  /// Tek tek fiyatı değiştirilen ürünler: sıra → piyasanın kaç katı.
  final Map<int, double> fiyatlar;

  /// Dün ürün başına satılan adet (sıra → adet) ve bugün biriken satış.
  Map<int, double> gunSatis;
  final Map<int, double> _gunBirikim = {};

  /// Eskiden yeniye aylık hesaplar; sonuncusu içinde bulunulan ay.
  final List<AyHesabi> hesaplar;
  double _bekleyen = 0, _bosSure = 0, _otoSayac = 0;

  /// Son günün kaçta kaçında raf boştu.
  double bosOrani = 0;

  /// Stoğun ürün kırılımı (partiler); toplamı her zaman [stok]a eşittir.
  final Stok urunStok;

  /// Şubeye özel ürün kuralları (en az / en çok stok, tedarikçi, vade).
  final Map<int, StokAyari> stokAyarlari;

  /// Ürün başına bu ay ve geçen ayın satış, kâr ve fire özeti.
  final Map<int, UrunIstatistik> istatistik;

  /// Müdür otomatik sipariş versin mi.
  bool otoSiparis;

  /// Sade modda yükseltme sürüyorsa kalan süre (oyun saniyesi); bitince seviye artar.
  double yukseltmeKalan = 0;

  /// Mesleğe özel oynanışın durumu (G04, kayıtta 'mk'); ilk kullanımda oluşur.
  MeslekDurumu? mk;

  /// Gerçek rakip oyuncuların müşteri payına etkisi (G07, 0,75-1,25; veri yoksa 1). Kayda yazılmaz.
  double rakipEtki = 1;

  /// Arketipin satış akışına günlük hesaplanan etkileri (kaydedilmez).
  double mkTalep = 1, mkKapasite = 1, mkFiyat = 1, mkStokKapasite = 1, mkMemnuniyet = 0;

  /// G12: pazarlama (kampanya + marka + franchise markası) talep ve indirim fiyat çarpanı; günlük hesaplanır, kaydedilmez.
  double kmpTalep = 1, kmpFiyat = 1;

  /// Dükkan boyu: 0 küçük, 1 orta, 2 büyük (bkz. [dukkanBoylari]).
  final int boyut;

  /// Oyunun başında bedelsiz verilen dükkanın açılış değeri; devirde geri ödenmez.
  double hediye = 0;
  DukkanBoyu get boy => dukkanBoylari[boyut];

  /// G12: franchise şubesiyse sunucudaki sözleşme kimliği (kayıtta 'fz').
  int? frz;

  Sube({
    required this.meslekAdi,
    required this.plaka,
    this.zincir = '',
    this.no = 1,
    this.boyut = 0,
    this.seviye = 1,
    this.stok = 0,
    this.birimMaliyet = 0,
    this.fiyatCarpani = 1.0,
    this.yatirim = temelSubeAcilis,
    this.memnuniyet = 3.5,
    this.mulk = false,
    this.mulkDegeri = 0,
    this.reklam,
    this.reklamBitis = 0,
    this.raf,
    Map<int, double>? fiyatlar,
    Map<int, double>? gunSatis,
    Set<String>? personel,
    List<Kisi>? kadro,
    List<AyHesabi>? hesaplar,
    int ay = 1,
    Stok? urunStok,
    Map<int, StokAyari>? stokAyarlari,
    Map<int, UrunIstatistik>? istatistik,
    this.otoSiparis = true,
    this.mk,
  })  : fiyatlar = fiyatlar ?? {},
        gunSatis = gunSatis ?? {},
        kadro = kadro ?? [],
        hesaplar = hesaplar ?? [AyHesabi(ay)],
        urunStok = urunStok ?? Stok(),
        stokAyarlari = stokAyarlari ?? {},
        istatistik = (istatistik ?? {}) {
    // Eski kayıt: sabit çalışan kimlikleri kişilere dönüşür (maaş ve etkiler aynı kalır).
    if (personel != null && this.kadro.isEmpty) {
      for (final id in personel) {
        this.personel.add(id);
      }
    }
  }

  /// Kadro etkileri (önbellekli); kadro ya da mutluluk değişince [ikYenile].
  IkEtki get ik {
    if (_ik == null || _ikSeviye != seviye) {
      _ik = IkEtki.hesapla(kadro, seviye: seviye, serbest: kadroSerbest);
      _ikSeviye = seviye;
    }
    return _ik!;
  }

  void ikYenile() => _ik = null;

  /// Sade modda açıktır (bkz. [Oyun.sadeMod]).
  bool kadroSerbest = false;

  void kadroEkle(Kisi k) {
    kadro.add(k);
    _ik = null;
  }

  /// Tabelada yazan ad: ilk şube zincirin adı, sonrakiler "Ad 2", "Ad 3".
  String get ad => no <= 1 ? zincir : '$zincir $no';

  Meslek get meslek => meslekBul(meslekAdi);
  Il get il => ilBul(plaka);
  bool var_(String id) => ik.var_(rolKimligi(id));

  /// Bir ürünün fiyatı piyasanın kaç katı.
  double carpan(int urun) => fiyatlar[urun] ?? fiyatCarpani;

  /// Rafta duran ürünlerin sıra numaraları.
  List<int> get raftakiler => raf ?? [for (var i = 0; i < rafSayisi(seviye); i++) i];
  AyHesabi get buAy => hesaplar.last;

  /// Normal talepte saniyede satılan ürün (fiyat ve enflasyondan bağımsız).
  double get temelAdet {
    final s = meslek.sektor;
    final aylikCiro = temelBrutKar / (1 - s.maliyet) * meslek.kademeBilgisi.gelir * sektorKarakteri(meslek).kazanc * boy.kazanc;
    return aylikCiro / (s.fiyat / (1 + s.kdv)) / aySuresi;
  }

  /// Dükkanın kendi deposuna (raf ve arka oda) sığan ürün: yaklaşık 12 dakikalık satış.
  int get kapasite => max(20, (temelAdet * gunSuresi * 12 * (1 + 0.4 * (seviye - 1)) * mkStokKapasite).round());

  /// Dükkanın saniyede en fazla hizmet verebileceği müşteri.
  double get hizmetKapasitesi => temelAdet * (1 + 0.3 * (seviye - 1)) * ik.kapasite * ikYonetim * mkKapasite;

  double get paletBasi => meslek.sektor.paletBasi;

  Map<String, dynamic> toJson() => {
        'm': meslekAdi,
        'p': plaka,
        'z': zincir,
        'n': no,
        if (boyut > 0) 'bo': boyut,
        if (hediye > 0) 'hd': hediye,
        's': seviye,
        'st': stok,
        'bm': birimMaliyet,
        'f': fiyatCarpani,
        'y': yatirim,
        'me': memnuniyet,
        'mu': mulk,
        'md': mulkDegeri,
        'r': reklam,
        'rb': reklamBitis,
        'rf': raf,
        'uf': {for (final e in fiyatlar.entries) '${e.key}': e.value},
        'gs': {for (final e in gunSatis.entries) '${e.key}': (e.value * 10).round() / 10},
        'c': personel.toList(),
        if (kadro.isNotEmpty) 'k': [for (final k in kadro) k.toJson()],
        'h': [for (final h in hesaplar) h.toJson()],
        if (!urunStok.bos) 'us': urunStok.toJson(),
        if (stokAyarlari.isNotEmpty) 'sa': {for (final e in stokAyarlari.entries) '${e.key}': e.value.toJson()},
        if (istatistik.isNotEmpty) 'ui': {for (final e in istatistik.entries) '${e.key}': e.value.toJson()},
        if (!otoSiparis) 'os': false,
        if (mk != null && mk!.toJson().isNotEmpty) 'mk': mk!.toJson(),
        if (frz != null) 'fz': frz,
        if (yukseltmeKalan > 0) 'yk': yukseltmeKalan,
      };

  factory Sube.fromJson(Map<String, dynamic> j, [double k = 1]) => Sube(
        meslekAdi: j['m'],
        plaka: j['p'],
        zincir: j['z'] ?? '',
        no: j['n'] ?? 0,
        boyut: ((j['bo'] ?? 0) as int).clamp(0, 2),
        seviye: j['s'],
        stok: (j['st'] as num).toDouble(),
        birimMaliyet: (j['bm'] as num?)?.toDouble() ?? 0,
        fiyatCarpani: (j['f'] as num).toDouble(),
        yatirim: (j['y'] as num).toDouble() * k,
        memnuniyet: (j['me'] as num?)?.toDouble() ?? 3.5,
        mulk: j['mu'] ?? false,
        mulkDegeri: (j['md'] as num?)?.toDouble() ?? 0,
        reklam: j['r'],
        reklamBitis: j['rb'] ?? 0,
        raf: j['rf'] == null ? null : List<int>.from(j['rf']),
        fiyatlar: {for (final e in ((j['uf'] ?? {}) as Map).entries) int.parse(e.key as String): (e.value as num).toDouble()},
        gunSatis: {for (final e in ((j['gs'] ?? {}) as Map).entries) int.parse(e.key as String): (e.value as num).toDouble()},
        personel: j['k'] == null ? Set<String>.from(j['c'] ?? const []) : null,
        kadro: j['k'] == null ? null : [for (final x in j['k']) ?Kisi.fromJson(x)],
        hesaplar: j['h'] == null ? null : [for (final h in j['h']) AyHesabi.fromJson(h, k)],
        urunStok: Stok.fromJson(j['us']),
        stokAyarlari: {for (final e in ((j['sa'] ?? {}) as Map).entries) int.parse(e.key as String): StokAyari.fromJson(e.value as List)},
        istatistik: {for (final e in ((j['ui'] ?? {}) as Map).entries) int.parse(e.key as String): UrunIstatistik.fromJson(e.value as List)},
        otoSiparis: j['os'] ?? true,
        mk: j['mk'] == null ? null : MeslekDurumu.fromJson(meslekBul(j['m']), j['mk']),
      )
        ..frz = j['fz'] is int ? j['fz'] as int : null
        ..hediye = (j['hd'] as num?)?.toDouble() ?? 0
        ..yukseltmeKalan = (j['yk'] as num?)?.toDouble() ?? 0;
}

/// Aynı mesleğin şubeleri: bir zincir.
class Zincir {
  final String ad;
  final Meslek meslek;
  final List<Sube> subeler;
  const Zincir(this.ad, this.meslek, this.subeler);
}

/// İl deposu: tedarikçiden toplu alınan mal burada durur, şubelere buradan dağıtılır.
class Depo {
  final int plaka;
  int seviye;
  double yatirim;

  /// Açıksa lojistik uzmanı depoyu kendisi doldurur.
  bool otomatik;

  /// Soğuk hava deposu: bozulabilir mal daha uzun dayanır.
  bool soguk;

  /// Meslek başına toplam adet ve ortalama maliyet; ürün kırılımı [urunStok]ta.
  final Map<String, double> stok, maliyet;
  final Map<String, Stok> urunStok;
  Depo(this.plaka,
      {this.seviye = 1,
      this.yatirim = depoAcilisUcreti,
      this.otomatik = false,
      this.soguk = false,
      Map<String, double>? stok,
      Map<String, double>? maliyet,
      Map<String, Stok>? urunStok})
      : stok = stok ?? {},
        maliyet = maliyet ?? {},
        urunStok = urunStok ?? {};

  Il get il => ilBul(plaka);
  String get ad => '${il.ad} deposu';
  double get kapasitePalet => depoPaleti * seviye;
  double get doluPalet => stok.entries.fold(0.0, (t, e) => t + e.value / meslekBul(e.key).sektor.paletBasi);
  double adet(String urun) => stok[urun] ?? 0;

  Map<String, dynamic> toJson() => {
        'p': plaka,
        's': seviye,
        'y': yatirim,
        'o': otomatik,
        'st': stok,
        'm': maliyet,
        if (soguk) 'sg': true,
        if (urunStok.isNotEmpty) 'us': {for (final e in urunStok.entries) e.key: e.value.toJson()},
      };
  factory Depo.fromJson(Map<String, dynamic> j) => Depo(j['p'],
      seviye: j['s'],
      yatirim: (j['y'] as num).toDouble(),
      otomatik: j['o'] ?? false,
      soguk: j['sg'] ?? false,
      stok: {for (final e in (j['st'] as Map).entries) e.key as String: (e.value as num).toDouble()},
      maliyet: {for (final e in (j['m'] as Map).entries) e.key as String: (e.value as num).toDouble()},
      urunStok: {for (final e in ((j['us'] ?? {}) as Map).entries) e.key as String: Stok.fromJson(e.value)});
}

/// Yoldaki mal. hedefDepo ya da hedefSube dolu olur.
class Sevkiyat {
  /// urun: mesleğin adı (malın türü); ürün kırılımı [parti]de.
  final String urun, kaynak, araclar;
  final double adet, birimMaliyet, sure;
  final int? hedefDepo;
  int? hedefSube;
  double kalan;

  /// Yoldaki partiler (eski kayıtlarda yok: teslimde rafa göre paylaştırılır).
  final Stok? parti;

  /// Soğutmalı araçla mı taşınıyor.
  final bool soguk;

  /// Tedarikçi firma, vadeli alımın borcu, gelecek malın oranı, eksik birim başına iade ve gecikme (sn).
  final String? firma;
  final int? borc;
  final double teslimOrani, iadeBirim, gecikme;
  Sevkiyat(this.urun, this.adet, this.birimMaliyet, this.kaynak, this.araclar, this.sure,
      {this.hedefDepo,
      this.hedefSube,
      double? kalan,
      this.parti,
      this.soguk = false,
      this.firma,
      this.borc,
      this.teslimOrani = 1,
      this.iadeBirim = 0,
      this.gecikme = 0})
      : kalan = kalan ?? sure;

  double get ilerleme => sure <= 0 ? 1 : (1 - kalan / sure).clamp(0.0, 1.0);

  /// Söz verilen süre geçti ama mal hâlâ yolda.
  bool get gecikiyor => gecikme > 0 && kalan < gecikme;

  Map<String, dynamic> toJson() => {
        'u': urun,
        'a': adet,
        'b': birimMaliyet,
        'k': kaynak,
        'r': araclar,
        's': sure,
        'd': hedefDepo,
        'h': hedefSube,
        'l': kalan,
        if (parti != null) 'pt': parti!.toJson(),
        if (soguk) 'sg': true,
        if (firma != null) 'fi': firma,
        if (borc != null) 'bo': borc,
        if (teslimOrani < 1) 'to': teslimOrani,
        if (iadeBirim > 0) 'ib': iadeBirim,
        if (gecikme > 0) 'gk': gecikme,
      };
  factory Sevkiyat.fromJson(Map<String, dynamic> j) => Sevkiyat(j['u'], (j['a'] as num).toDouble(), (j['b'] as num).toDouble(), j['k'], j['r'],
      (j['s'] as num).toDouble(),
      hedefDepo: j['d'],
      hedefSube: j['h'],
      kalan: (j['l'] as num).toDouble(),
      parti: j['pt'] == null ? null : Stok.fromJson(j['pt']),
      soguk: j['sg'] ?? false,
      firma: j['fi'],
      borc: j['bo'],
      teslimOrani: (j['to'] as num?)?.toDouble() ?? 1,
      iadeBirim: (j['ib'] as num?)?.toDouble() ?? 0,
      gecikme: (j['gk'] as num?)?.toDouble() ?? 0);
}

/// Bir tedarikçinin fiyat teklifi: alış, toplu indirim ve nakliye dahil.
/// Toptancıdan (il piyasası, peşin, standart kalite) ya da bir tedarikçi firmadan ([firma]) teklif.
class Teklif {
  final Meslek meslek;
  final int kaynak, hedefPlaka;
  final double adet, birimAlis, indirim;
  final Nakliye nakliye;

  /// null: il toptancısı.
  final Tedarikci? firma;

  /// null: karışık (rafa göre paylaştırılır).
  final int? urun;
  final int kalite, vade;

  /// Vade farkı oranı (peşinde 0).
  final double vadeOrani;

  /// Soğutmalı araçla taşınır.
  final bool soguk;

  /// Fiyata dahil sadakat indirimi.
  final double sadakat;
  const Teklif(this.meslek, this.kaynak, this.hedefPlaka, this.adet, this.birimAlis, this.indirim, this.nakliye,
      {this.firma, this.urun, this.kalite = 1, this.vade = 0, this.vadeOrani = 0, this.soguk = false, this.sadakat = 0});

  String get tedarikci => firma?.ad ?? '${ilBul(kaynak).ad} ${tedarikciAdi(meslek)}';

  /// Listede seçim için tekil anahtar.
  String get anahtar => firma?.id ?? 'il$kaynak';
  double get alisToplam => birimAlis * adet;
  double get birimNakliye => adet <= 0 ? 0 : nakliye.ucret / adet;
  double get birimMaliyet => birimAlis + birimNakliye;

  /// Mal ve nakliye bedeli (KDV dahil, vade farkı hariç).
  double get odenecek => alisToplam * (1 + meslek.sektor.kdv) + nakliye.ucret * (1 + nakliyeKdv);
  double get vadeFarki => (odenecek * vadeOrani).roundToDouble();

  /// Sipariş anında kasadan çıkan ve vadede ödenecek tutar.
  double get pesinOdeme => vade == 0 ? odenecek : 0;
  double get toplamBorc => vade == 0 ? 0 : odenecek + vadeFarki;
}

/// Siparişin ya da sevkiyatın gideceği yer.
class Hedef {
  final Depo? depo;
  final Sube? sube;
  const Hedef.depo(Depo this.depo) : sube = null;
  const Hedef.sube(Sube this.sube) : depo = null;
  int get plaka => depo?.plaka ?? sube!.plaka;
  String get ad => depo?.ad ?? sube!.ad;
  @override
  bool operator ==(Object other) => other is Hedef && other.depo == depo && other.sube == sube;
  @override
  int get hashCode => Object.hash(depo, sube);
}

class Gorev {
  final String ikon, ad, ipucu;
  final double hedef, odul;
  final double Function(Oyun) durum;
  const Gorev(this.ikon, this.ad, this.ipucu, this.hedef, this.odul, this.durum);
}

double _enYuksekSeviye(Oyun o) => o.subeler.map((s) => s.seviye).reduce(max).toDouble();
double _personelVar(Oyun o, String id) => o.subeler.any((s) => s.var_(id)) ? 1 : 0;

/// Sırayla verilen görevler; oyuna yeni başlayana ne yapacağını anlatır.
final gorevler = <Gorev>[
  Gorev('📦', 'İlk siparişini ver', 'Stok azalınca mal kendiliğinden gelir; birazdan tamamlanır.', 1, 4000, (o) => o.siparisSayisi.toDouble()),
  Gorev('🏷️', 'Satış fiyatını ayarla', 'Birim maliyetine bak, kârlı bir fiyat seç.', 1, 2500, (o) => o.fiyatDegisti ? 1 : 0),
  Gorev('🧑‍💼', 'Bir kasiyer işe al', 'Yönetim sayfasından İnsan Kaynakları müdürü al; kasiyeri o alır.', 1, 5000,
      (o) => o.kurulSayisi('ik') > 0 ? 1 : _personelVar(o, 'kasiyer')),
  Gorev('⬆️', 'Dükkanını 2. seviyeye büyüt', 'Dükkanına girip "Dükkanı büyüt"e bas.', 2, 40000, _enYuksekSeviye),
  Gorev('💰', 'Toplam ₺1 milyon ciro yap', 'Raflar boş kalmasın.', 1000000, 15000, (o) => o.toplamSatis),
  Gorev('👔', 'Bir müdür işe al', 'Yönetim sayfasından sektör müdürü al; siparişi o verir.', 1, 12500, (o) => o.subeler.any(o.mudurVar) ? 1 : 0),
  Gorev('🏭', 'İlk deponu aç', 'Depo bölümünden. Tırla toplu alım daha ucuz.', 1, 20000, (o) => o.depolar.length.toDouble()),
  Gorev('🚚', 'Depodan dükkana sevkiyat yap', 'Depo kartındaki SEVK ET ile.', 1, 7500, (o) => o.sevkSayisi.toDouble()),
  Gorev('🗺️', 'İkinci şubeni aç', 'Ana ekranda "Yeni işletme aç"a dokun.', 2, 37500, (o) => o.subeler.length.toDouble()),
  Gorev('🏦', 'Mevduat aç ya da fon al', 'Banka bölümünden. Boşta duran para eriyor.', 1, 5000,
      (o) => o.banka.mevduat > 0 || o.borsa.toplam > 0 ? 1 : 0),
  Gorev('🔓', 'Şirket değerini ₺1,5 milyon yap', 'Yeni meslekler açılacak.', 1500000, 50000, (o) => o.deger),
  Gorev('🏬', '3 şubeye ulaş', 'Zincir işletme ol.', 3, 75000, (o) => o.subeler.length.toDouble()),
  Gorev('🌍', '3 farklı ilde şube aç', 'Türkiye\'ye yayıl.', 3, 100000, (o) => o.ilSayisi.toDouble()),
  Gorev('💎', 'Şirket değerini ₺5 milyon yap', 'Usta işletmeler açılacak.', 5000000, 187500, (o) => o.deger),
];

class Basarim {
  final String id, ikon, ad, aciklama;
  final double odul;
  final bool Function(Oyun) kosul;
  const Basarim(this.id, this.ikon, this.ad, this.aciklama, this.odul, this.kosul);
}

final basarimlar = <Basarim>[
  Basarim('siparis', '📦', 'İlk sipariş', 'Tedarikçiden ilk malını al.', 2500, (o) => o.siparisSayisi > 0),
  Basarim('depo', '🏭', 'Depo sahibi', 'İlk deponu aç.', 6000, (o) => o.depolar.isNotEmpty),
  Basarim('ag', '🕸️', 'Lojistik ağı', '3 ilde depon olsun.', 37500, (o) => o.depolar.length >= 3),
  Basarim('ciro1', '💰', 'İlk milyon', '₺1 milyon ciroya ulaş.', 5000, (o) => o.toplamSatis >= 1e6),
  Basarim('ciro100', '💎', 'Dev ciro', '₺100 milyon ciroya ulaş.', 125000, (o) => o.toplamSatis >= 1e8),
  Basarim('yildiz', '⭐', 'Beş yıldız', 'Bir dükkanda memnuniyet 4,8 olsun.', 7500, (o) => o.subeler.any((s) => s.memnuniyet >= 4.8)),
  Basarim('mulk', '🏠', 'Mülk sahibi', 'Bir dükkanın binasını satın al.', 12500, (o) => o.subeler.any((s) => s.mulk)),
  Basarim('kadro', '👥', 'Tam kadro', 'Bir dükkanda dört çalışan da olsun.', 10000,
      (o) => o.subeler.any((s) => calisanlar.every((c) => s.var_(c.id)))),
  Basarim('yil', '📅', 'Eski toprak', '6 saat oyna.', 15000, (o) => o.ay > 12),
  Basarim('borsa', '📈', 'Borsacı', 'İlk hisseni al.', 2500, (o) => o.borsa.hisseler.any((h) => h.adet > 0)),
  Basarim('borc', '✅', 'Borcunu kapattın', 'Bir krediyi tamamen öde.', 6000, (o) => o.banka.kapatilanKredi > 0),
  Basarim('il5', '🗺️', 'Beş il', '5 farklı ilde şuben olsun.', 25000, (o) => o.ilSayisi >= 5),
  Basarim('bolge7', '🇹🇷', 'Yedi bölge', 'Türkiye\'nin 7 bölgesinde de şuben olsun.', 250000,
      (o) => o.subeler.map((s) => s.il.bolge).toSet().length >= 7),
  Basarim('gece', '🦉', 'Gece kuşu', 'Gece saatlerinde 5.000 ürün sat.', 4000, (o) => o.geceSatis >= 5000),
  Basarim('viral', '🔥', 'Viral', 'Bir dükkanın sosyal medyada patlasın.', 5000, (o) => o.viralOldu),
  Basarim('deger10', '🏆', 'On milyonluk şirket', 'Şirket değerini ₺10 milyona çıkar.', 25000, (o) => o.deger >= 1e7),
  Basarim('fabrika', '🏭', 'Fabrikatör', 'İlk fabrikanı kur.', 30000, (o) => o.fabrikalar.isNotEmpty),
  Basarim('sanayi', '⚙️', 'Sanayici', '5 fabrikan olsun.', 150000, (o) => o.fabrikalar.length >= 5),
];

/// Her ay yenilenen hedefler.
class AylikHedef {
  final String tip;
  final double hedef, baslangic, odul;
  bool alindi;
  AylikHedef(this.tip, this.hedef, this.baslangic, this.odul, {this.alindi = false});

  String get ikon => const {'ciro': '💰', 'kar': '📊', 'islem': '🚚', 'memnuniyet': '⭐', 'reklam': '📣', 'yatirim': '🏦'}[tip]!;

  String get ad => switch (tip) {
        'ciro' => '30 dakikada ${tl(hedef)} ciro yap',
        'kar' => '30 dakikada ${tl(hedef)} kâr et',
        'islem' => '30 dakikada ${hedef.round()} sipariş ya da sevkiyat yap',
        'memnuniyet' => 'Bir dükkanda ${hedef.toStringAsFixed(1).replaceAll('.', ',')} yıldıza çık',
        'reklam' => 'Bir reklam kampanyası başlat',
        _ => 'Borsada ya da fonda işlem yap',
      };

  double durum(Oyun o) => switch (tip) {
        'ciro' => o.subeler.fold(0.0, (t, s) => t + s.buAy.gelir),
        'kar' => o.subeler.fold(0.0, (t, s) => t + s.buAy.net),
        'islem' => (o.siparisSayisi + o.sevkSayisi) - baslangic,
        'memnuniyet' => o.subeler.map((s) => s.memnuniyet).reduce(max),
        'reklam' => o.reklamSayisi - baslangic,
        _ => o.yatirimIslemi - baslangic,
      };

  bool tamam(Oyun o) => durum(o) >= hedef;

  List<dynamic> toJson() => [tip, hedef, baslangic, odul, alindi];
  factory AylikHedef.fromJson(List<dynamic> j) =>
      AylikHedef(j[0], (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num).toDouble(), alindi: j[4]);
}

class Haber {
  final int gun;
  final String ikon, metin;
  const Haber(this.gun, this.ikon, this.metin);
  List<dynamic> toJson() => [gun, ikon, metin];
}

/// Ay sonunda ödenenlerin özeti.
class AySonu {
  final int ay;
  double kira = 0, maas = 0, fatura = 0, depo = 0, taksit = 0, faiz = 0, kdv = 0, vergi = 0, mevduatFaizi = 0;
  int geciken = 0;
  String? karar;
  AySonu(this.ay);
  double get toplam => kira + maas + fatura + depo + taksit + faiz + kdv + vergi;
}

/// Oyuncu yokken olanların özeti.
class CevrimdisiRapor {
  final double gun, ciro, paraFarki, degerFarki;
  final int ay, siparis;

  /// Oyuncu sınırdan uzun süre yoktu; fazlası çalışmadı.
  final bool sinirlandi;
  const CevrimdisiRapor(this.gun, this.ciro, this.paraFarki, this.degerFarki, this.ay, this.siparis, {this.sinirlandi = false, this.nakit});

  /// Kalem kalem para girişi ve çıkışı.
  final NakitDefteri? nakit;
}

/// Üst üste girilen günlere göre günlük ödül.
const gunlukOduller = <double>[5000, 8000, 12000, 16000, 22000, 30000, 60000];

int _gunNo(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// Şirket değeri bu eşikleri geçince oyuncu haberi yazılır.
const haberEsikleri = [1e6, 2.5e6, 5e6, 1e7, 2.5e7, 5e7, 1e8, 2.5e8, 5e8, 1e9, 2.5e9, 5e9];

String haberEsikEtiketi(double v) {
  String f(double x) => (x == x.roundToDouble() ? x.round().toString() : x.toString()).replaceAll('.', ',');
  return v >= 1e9 ? '₺${f(v / 1e9)} Milyar' : '₺${f(v / 1e6)} Mn';
}

class Oyun extends ChangeNotifier {
  String sirketAdi;
  int logo;

  /// Kasa. G14: her değişim o anki kalem bağlamıyla merkezi nakit defterine yazılır (lib/accounting.dart).
  double _para;
  double get para => _para;
  set para(double v) {
    if (v < _para && _yazildi(_para - v)) return;
    final d = v - _para;
    if (d != 0) {
      muhasebe.defter.kaydet(_kalem, d);
      _izlenen?.kaydet(_kalem, d);
      KasaHareketi.ekle(ekstre, ay, ayGunu, _kalem, d, v);
    }
    _para = v;
  }

  /// Zaman ilerlerken (ve mal alırken) giderler hesaba yazılır; bkz. odeme_ops.
  bool _yazKipi = false, _ayKapaniyor = false;
  double _giderBekleyen = 0, _faturaBekleyen = 0;
  static const _yazilirKalemler = {'mekanik', 'fabrika', 'personel', 'nakliye', 'pazarlama', 'risk', 'eticaret', 'gayrimenkul', 'ihale', 'distic', 'vergi', 'alim', 'franchise'};

  /// Kasa ekstresi, eskiden yeniye.
  final List<KasaHareketi> ekstre = [];

  /// Oyuncu yokken olan nakit hareketleri (açılış özeti için).
  NakitDefteri? _izlenen;

  /// Nakit defterinin o anki kalemi; [_kalemle] ile kapsamlı değişir.
  String _kalem = 'diger';
  T _kalemle<T>(String kalem, T Function() f) {
    final e = _kalem;
    _kalem = kalem;
    try {
      return f();
    } finally {
      _kalem = e;
    }
  }

  void _nakit(String kalem, double fark) {
    if (fark == 0) return;
    _kalemle(kalem, () => para += fark);
  }

  /// Merkezi muhasebe (G14): nakit defteri, dönem raporları, vergi türü.
  final Muhasebe muhasebe = Muhasebe();

  /// Toplam net satış (KDV hariç ciro).
  double toplamSatis;
  final List<Sube> subeler;
  final List<Depo> depolar = [];
  final List<Sevkiyat> sevkiyatlar = [];
  int aktif = 0;

  int ay = 1;
  double aydaGecen = 0;

  /// Ayın kaçıncı günü (1-30).
  int get ayGunu => min(30, (aydaGecen / gunSuresi).floor() + 1);

  /// Maaşı ve kirası ödenmiş son ay; ay ortasında ödenenler ay sonu özetine taşınır.
  int maasAyi = 0, kiraAyi = 0;
  AySonu? _odenen;
  AySonu get _ayOzeti => _odenen ??= AySonu(ay);

  /// Meslek çalışanlarının (şoför, aşçı, usta) biriken, ayın 5'inde ödenecek maaşı.
  double maasBorcu = 0;

  /// Kasa yetmediği için ödenemeyen maaş; çalışanlar ayrılmaz, kasaya para girdikçe ödenir.
  double gecikenMaas = 0;

  /// Seviye atlama ve dükkan yükseltme hızı; [hizBazi] hız verildiği andaki puan.
  double hiz = 1;
  int? hizBazi;

  /// Maaşı kasadan öder; kredili hesap sınırını aşıyorsa borca yazar. Ödendiyse de borca yazıldıysa da gider sayılır.
  void _maasOde(double m, double kmh) => _pesin(() {
    if (para - m >= -kmh) {
      _nakit('personel', -m);
    } else {
      gecikenMaas += m;
    }
  });

  void _gecikenMaasiOde() {
    final t = min(gecikenMaas, max(0.0, para));
    if (t <= 0) return;
    _pesin(() => _nakit('personel', -t));
    gecikenMaas -= t;
  }
  int _sonGun = 0;

  /// Her oyun gününde bir kaydedilen şirket değeri.
  final List<double> degerGecmisi = [];

  /// Meslek kilitleri için: değer sonradan düşse de açılan meslek kapanmaz.
  double enYuksekDeger = 0;

  int gorevNo = 0;
  int siparisSayisi = 0, sevkSayisi = 0, reklamSayisi = 0, yatirimIslemi = 0;
  double geceSatis = 0;
  bool fiyatDegisti = false, viralOldu = false;

  int? sonOdulGunu;
  int odulSerisi = 0;

  /// Kasanın en son toplandığı an (milisaniye) ve kaç kez toplandığı.
  int kasaZamani = DateTime.now().millisecondsSinceEpoch;
  int kasaSayisi = 0;

  /// Bugünün görevleri için gün başındaki sayaçlar: gün, sipariş, kasa, satış, satış hedefi.
  List<num> gunBasi = [];
  int? sandikGunu;
  int sandikSayisi = 0;

  /// Ödülü alınmış en yüksek patron seviyesi.
  int odenenSeviye = 1;

  /// Sade mod: her işletme stoğunu kendisi yeniler, oyuncu büyütmeye bakar. Eski kayıtlar da bu moda geçer.
  bool get sadeMod => _sadeMod;
  set sadeMod(bool v) {
    _sadeMod = v;
    for (final s in subeler) {
      s
        ..kadroSerbest = v
        ..ikYenile();
    }
  }

  bool _sadeMod = false;

  /// Yönetim kurulu: görev kimliği -> tutulan müdür sayısı.
  final Map<String, int> kurul = {};

  /// Yalnız otomatik dar alım sırasında: kasa yetmese de peşin sipariş verilebilir.
  bool _veresiye = false;

  /// Franchise yıldızı: yeni şehirde baştan başlayınca kazanılan kalıcı gelir bonusu (her biri +%15 satış).
  int yildiz = 0;

  /// Franchise ile yeni şehre geçerken korunan deneyim puanı (seviye ve açılan bölümler kalır).
  int kaliciXp = 0;

  /// Sade modda şube açılabilen iller; yenileri parayla açılır ([ilAc]).
  final Set<int> acikIller = {};

  /// Bu şirketin ülkesi: 'TR' ana şirket, 'DE' Almanya şirketi.
  String ulke = 'TR';

  /// Yabancı ülkelerdeki şirketler (ülke kodu → şirket). Yalnız ana şirkette dolu; ana şirketle birlikte işler ve kaydedilir.
  final Map<String, Oyun> yanSirketler = {};

  /// Kişisel servet: patronun kendi aldığı ev, araba, yat. Yalnız ana şirkette tutulur.
  final List<ServetVarligi> servet = [];

  /// Açılmakta olan iller: plaka → kalan süre (oyun saniyesi).
  final Map<int, double> ilAciliyor = {};

  /// Süreli fırsatlar ve bildirimler gibi canlı etkinlikler açık mı (eski kayıtlar için açık).
  bool canliEtkinlik = false;

  /// Fırsat pencereleri için saat kaynağı (testte değiştirilir).
  DateTime Function() saatKaynagi = DateTime.now;
  bool sesAcik = true;

  Banka banka = Banka();
  Borsa borsa = Borsa();

  /// Sektör adına göre toptan fiyat çarpanı (0,8 - 1,2) ve son 30 günü.
  final Map<String, double> piyasa = {};
  final Map<String, List<double>> piyasaGecmisi = {};

  /// Ürün bazlı piyasa (arz, talep, fiyat geçmişi). Anahtar: "Meslek:sıra".
  final Map<String, UrunPiyasasi> urunPiyasalari = {};

  final List<Olay> olaylar = [];
  final List<Haber> haberler = [];

  /// G08: aktif olayların birleşik etkisi (günlük yenilenir, kaydedilmez), kısa haber geçmişi ve son öngörü penceresi.
  HaberEtkisi haberEtkisi = HaberEtkisi.yok;
  final List<HaberKaydi> haberGecmisi = [];
  int _haberDonemi = -1;
  final List<AyHesabi> merkez = [AyHesabi(1)];
  final Set<String> kazanilan = {};
  final List<AylikHedef> hedefler = [];

  /// KDV: satıştan hesaplanan, alışta ödenen ve bir sonraki aya devreden.
  double kdvHesaplanan = 0, kdvIndirilecek = 0, kdvDevreden = 0;

  /// Kurumlar vergisinde mahsup edilecek geçmiş zarar.
  double zararDevri = 0;

  /// Tedarikçi firmalarla geçmiş (sadakat), vadeli alım borçları, uzun vadeli anlaşmalar
  /// ve zincir bazında toplu stok kuralları.
  final Map<String, TedarikciIliskisi> tedarikIliskileri = {};
  final List<TicariBorc> ticariBorclar = [];
  final List<Anlasma> anlasmalar = [];
  final Map<String, ZincirAyari> zincirAyarlari = {};
  int _kimlikSayaci = 0;

  /// İllerin birikmiş ekonomik büyüme endeksi ve olay etkileri (G06); yalnızca 1'den ayrılanlar tutulur.
  final Map<int, double> ilEkonomiEndeksi = {}, ilBuyumeSokulari = {};
  int ilEkonomiYili = 0;

  /// Gerçek oyunculardan okunan il x sektör pazar payları (G07). Yapay zekâ rakip yok.
  final PazarOnbellegi pazar = PazarOnbellegi();

  /// Oyuncular arası ticaret (G09): sunucudaki ticaret hesabının cihazdaki özeti ve bekleyen işlem kuyruğu.
  final TicaretYerel ticaretYerel = TicaretYerel();

  /// İhaleler ve ticari sözleşmeler (G10): teklifler, sözleşmeler, itibar, geçmiş (lib/tender.dart).
  final IhaleDurumu ihaleDurumu = IhaleDurumu();
  final GayrimenkulDurumu gayrimenkul = GayrimenkulDurumu();

  /// Pazarlama ve kampanyalar (G12): aktif kampanyalar, ROI geçmişi, marka bilinirliği/itibarı (lib/marketing.dart).
  final PazarlamaDurumu pazarlama = PazarlamaDurumu();

  /// G16 internet mağazası ve G17 risk/sigorta/borç durumu.
  final EMagaza eMagaza = EMagaza();
  final RiskDurumu riskDurumu = RiskDurumu();

  /// Franchise (G12): sunucudaki sözleşmelerin cihazdaki özeti ve ay sonu bildirim kuyruğu (lib/franchise.dart).
  final FranchiseYerel franchiseYerel = FranchiseYerel();

  /// Ortaklık ve halka arz (G15): elde tutulan paylar, kendi hisse yapım, temettü kuyruğu (lib/ownership.dart).
  final OrtaklikYerel ortaklikYerel = OrtaklikYerel();

  /// İthalat ve ihracat (G13): yoldaki sevkiyatlar, ihracat sözleşmeleri, geçmiş (lib/trade_intl.dart).
  final DisTicaretDurumu disTicaret = DisTicaretDurumu();

  /// Fabrikalar (G03), fabrikalara giden ve fabrikalar arası yoldaki mal.
  final List<Fabrika> fabrikalar = [];
  final List<FabrikaSevki> fabrikaSevkleri = [];

  /// Bugün üretilen dükkân ürünleri ("Meslek:sıra" → adet): gün sonunda piyasa arzına eklenir.
  final Map<String, double> gunlukUretim = {};

  /// Başka üreticilerin (ör. ileride gerçek oyuncu ticareti, G09) günlük üretimi; aynı biçimde arza eklenir. Yapay zekâ şirketi yok.
  final List<ArzKaynagi> ekArzKaynaklari = [];
  double _fabrikaOtoSayac = 0;
  final Random _r;

  /// Merkez kadrosu (G05): bölge/genel/finans müdürü, merkez uzmanları. Şubelerin ve fabrikaların kadrosu kendi nesnelerinde.
  final List<Kisi> merkezKadro = [];
  IkEtki? _merkezIk;

  /// İşe alım havuzu tohumu (şirkete özel, kayda yazılır) ve bu ayki yenileme sayısı.
  int? _ikTohumu;
  int ikYenileme = 0;
  double _ikOtoSayac = 0;
  int _ikImlec = 0;
  bool _ikOtoVar = false;

  /// Holding yönetim yükü: şube sayısı yöneticilerin kapasitesini aşınca verim düşer (günlük hesaplanır).
  double ikAsim = 0;
  final Random _ikR;

  /// Meslek mekaniklerinin rastgeleliği (ana diziyi değiştirmesin diye ayrı).
  final Random _mkR;

  void _bildir() => notifyListeners();

  /// Satış olduğunda arayüzün animasyon göstermesi için (tutar).
  void Function(double tutar)? satisOldu;

  /// Ay bittiğinde ödenenleri bildirir.
  void Function(AySonu ozet)? ayBitti;
  void Function(Olay olay)? olayBasladi;
  void Function(Basarim b)? basarimKazanildi;

  /// Diğer oyunculara haber olacak gelişmeler (yeni şube, değer eşiği); main.dart sunucuya bağlar.
  void Function(String tur, String a, String b)? haberVer;

  Oyun({
    required this.sirketAdi,
    required this.logo,
    double para = baslangicParasi,
    this.toplamSatis = 0,
    required this.subeler,
    Random? rastgele,
  })  : _para = para,
        _r = rastgele ?? Random(),
        _mkR = rastgele == null ? Random() : Random(4242),
        _ikR = rastgele == null ? Random() : Random(5151) {
    for (final s in sektorler) {
      piyasa[s.ad] = 0.92 + _r.nextDouble() * 0.16;
      piyasaGecmisi[s.ad] = [piyasa[s.ad]!];
    }
    enYuksekDeger = deger;
    degerGecmisi.add(deger);
    muhasebe.kasaBasi = _para;
    _hedefleriYenile();
  }

  factory Oyun.yeni(String ad, int logo, Meslek meslek, Il il, String zincir, {Random? rastgele}) {
    final s = Sube(meslekAdi: meslek.ad, plaka: il.plaka, zincir: zincir.trim());
    final o = Oyun(sirketAdi: ad, logo: logo, subeler: [s], rastgele: rastgele);
    // Açılışta raf neredeyse dolu gelir: ilk 10 dakika oyunu tanımaya yeter.
    s
      ..yatirim = o._tamSubeUcreti(il, meslek)
      ..hediye = o._tamSubeUcreti(il, meslek)
      ..stok = (s.kapasite * 0.85).roundToDouble()
      ..birimMaliyet = o.tahminiMaliyet(s);
    o._stokEsitle(s);
    o.acikIller.add(il.plaka);
    o.enYuksekDeger = o.deger;
    o.degerGecmisi
      ..clear()
      ..add(o.deger);
    // İlk açılışta toplanacak bir şey olsun: kasa iki saatlik dolu başlar.
    o.kasaZamani -= 2 * 3600000;
    o._hedefleriYenile();
    return o;
  }

  Sube get sube => subeler[aktif];
  double get endeks => banka.endeks;

  /// Şubeler mesleğe göre zincirlerde toplanır (ilk açılış sırasıyla).
  List<Zincir> get zincirler {
    final m = <String, List<Sube>>{};
    for (final s in subeler) {
      m.putIfAbsent(s.meslekAdi, () => []).add(s);
    }
    return [for (final e in m.entries) Zincir(e.value.first.zincir, meslekBul(e.key), e.value)];
  }

  /// Oyunun başından beri geçen gün.
  int get bugun => (ay - 1) * 30 + min(29, (aydaGecen / gunSuresi).floor());
  Tarih get tarih => Tarih.gunden(bugun);

  /// Sahnedeki gün ışığı (0-1): her ay bir tam gün döner, ekran yavaşça kararıp aydınlanır.
  double get saat => (aydaGecen / aySuresi + 0.04) % 1.0;
  bool get gece => saat >= 0.74 && saat < 0.99;

  void _haber(String ikon, String metin) {
    haberler.insert(0, Haber(bugun, ikon, metin));
    if (haberler.length > 30) haberler.removeLast();
  }

  // --- Zincir adları ---

  /// Bu mesleğin zinciri varsa adı, yoksa null.
  String? zincirAdi(Meslek m) {
    for (final s in subeler) {
      if (s.meslekAdi == m.ad) return s.zincir;
    }
    return null;
  }

  /// Yeni zincir adı kullanılabilir mi (en az 3 harf, başka zincirde yok).
  String? zincirAdiHatasi(String ad) {
    final a = ad.trim();
    if (a.length < 3) return 'En az 3 harf olmalı';
    if (subeler.any((s) => sade(s.zincir) == sade(a))) return 'Bu isimde bir zincirin zaten var';
    return null;
  }

  // --- Fiyatlar ---

  /// Raftaki ürünlerin satışa göre ağırlıklı fiyat çarpanı (ucuz ürün daha çok satar).
  /// Yalnızca stoğu olan ürünler satılır; kalite algıyı değiştirir.
  double ortCarpan(Sube s) {
    var toplam = 0.0, agirlik = 0.0;
    for (final i in _satilanlar(s)) {
      final c = s.carpan(i), a = urunIstek(s, i);
      toplam += c * a;
      agirlik += a;
    }
    return agirlik <= 0 ? s.fiyatCarpani : toplam / agirlik;
  }

  /// Fiyatların (ve kalitenin) satış hızına etkisi (hepsi piyasa fiyatında, standart ve stoktaysa 1).
  /// Rafta olup stoğu biten ürünün müşterisinin çoğu gider.
  double fiyatEtkisi(Sube s) => s.raftakiler.fold(0.0, (t, i) => t + urunIstek(s, i) * (stokta(s, i) ? 1 : 0.3)) / s.raftakiler.length;

  /// Rafın ortalama satış fiyatı (stoktaki bir birim).
  double satisFiyati(Sube s) => s.meslek.sektor.fiyat * endeks * ortCarpan(s) * pazarEtkisi(s) * s.mkFiyat * s.kmpFiyat;
  double piyasaSatisFiyati(Meslek m) => m.sektor.fiyat * endeks;
  double netFiyat(Sube s) => satisFiyati(s) / (1 + s.meslek.sektor.kdv);

  // --- Ürün piyasası ---

  /// Ürünün piyasa kaydı; ilk bakışta oluşur, sonra her gün işler.
  UrunPiyasasi urunPazari(Meslek m, int urun) => urunPiyasalari.putIfAbsent(urunAnahtari(m.ad, urun), () => UrunPiyasasi.yeni(_r));

  /// Arz-talep kaynaklı fiyat çarpanı (kayıt yoksa 1).
  double pazarCarpani(Meslek m, int urun) => urunPiyasalari[urunAnahtari(m.ad, urun)]?.fiyat ?? 1.0;

  /// Mesleğin ürünlerinde arzın toptan fiyata yansıması (arz azalınca mal pahalıya gelir).
  double alisBaskisi(Meslek m) {
    final n = urunleri(m).length;
    var t = 0.0;
    for (var i = 0; i < n; i++) {
      t += urunPiyasalari[urunAnahtari(m.ad, i)]?.alisCarpani ?? 1.0;
    }
    return t / n;
  }

  /// Raftaki ürünlerin piyasa fiyatı ile bulunulan ilin fiyat farkı; satışa göre ağırlıklı.
  double pazarEtkisi(Sube s) {
    var t = 0.0, a = 0.0;
    for (final i in _satilanlar(s)) {
      final w = urunIstek(s, i);
      t += pazarCarpani(s.meslek, i) * w;
      a += w;
    }
    return (a <= 0 ? 1.0 : t / a) * ilFiyatFarki(s.il, s.meslek);
  }

  /// Ürünün bir ildeki tedarikçiden toptan alış fiyatı (KDV hariç, birim).
  double urunAlisFiyati(Meslek m, int urun, int plaka) {
    final s = m.sektor;
    return urunleri(m)[urun].fiyat /
        (1 + s.kdv) *
        s.maliyet *
        endeks *
        piyasa[s.ad]! *
        _olayAlis(m) *
        (urunPiyasalari[urunAnahtari(m.ad, urun)]?.alisCarpani ?? 1.0) *
        bolgeCarpani(m, plaka) *
        mekanikAlisCarpani(m) *
        sadeAlisCarpani;
  }

  /// Dükkanın ortalama birim maliyetinin ürünün fiyat ölçeğindeki karşılığı (KDV hariç).
  double urunStokMaliyeti(Sube s, int urun) {
    final m = s.meslek;
    final gercek = s.urunStok.maliyet(urun);
    if (gercek > 0) return gercek * urunleri(m)[urun].fiyat / m.sektor.fiyat;
    final taban = m.sektor.fiyat * endeks / (1 + m.sektor.kdv);
    final oran = taban <= 0 ? m.sektor.maliyet : tahminiMaliyet(s) / taban;
    return urunleri(m)[urun].fiyat * endeks / (1 + m.sektor.kdv) * oran;
  }

  /// Ürünün bir adedinden kalan kâr (KDV hariç).
  double urunBirimKari(Sube s, int urun) => urunFiyati(s, urun) / (1 + s.meslek.sektor.kdv) - urunStokMaliyeti(s, urun);

  /// Dün satılan adet.
  double urunGunlukSatis(Sube s, int urun) => s.gunSatis[urun] ?? 0;

  /// Her gün: şubesi olan mesleklerin ürünlerinde arz ve talep yeni dengeye gider.
  void _urunPiyasalariniGuncelle() {
    final mevsim = tarih.mevsim;
    final nakliye = pow(_nakliyeUcretCarpani, 0.4).toDouble();
    final uretim = gunlukUretimArzi(gunlukUretim, ekArzKaynaklari);
    gunlukUretim.clear();
    final uretilen = {
      for (final k in uretim.keys)
        if (k.lastIndexOf(':') > 0) k.substring(0, k.lastIndexOf(':')),
    };
    for (final ad in {for (final s in subeler) s.meslekAdi, ...uretilen}) {
      final m = meslekBul(ad);
      final liste = urunleri(m);
      var olayTalebi = 1.0;
      for (final ol in olaylar) {
        olayTalebi *= ol.talep(m, -1, null);
      }
      final genel = sqrt(mevsimCarpani(m, -1, mevsim) * olayTalebi);
      final arzHedefi = (1 / (_olayAlis(m) * nakliye)).clamp(0.6, 1.4).toDouble();
      for (var i = 0; i < liste.length; i++) {
        final katki = uretimArzKatkisi((uretim[urunAnahtari(m.ad, i)] ?? 0) / m.sektor.paletBasi);
        final olayArzi = olaylar.fold(1.0, (t, o) => t * o.arz(m, i));
        urunPazari(m, i).gunGecti(_r,
            talepHedefi: (genel * urunMevsimTalebi(liste[i], mevsim)).clamp(0.6, 1.8).toDouble(),
            arzHedefi: ((arzHedefi + katki) * olayArzi).clamp(0.6, 1.8).toDouble());
      }
    }
  }

  double _olayAlis(Meslek m) => olaylar.fold(1.0, (t, o) => t * o.alis(m));
  double get _nakliyeUcretCarpani => olaylar.fold(1.0, (t, o) => t * o.nakliyeUcreti) * sadeGider;
  double get _nakliyeSureCarpani => olaylar.fold(1.0, (t, o) => t * o.nakliyeSuresi);

  /// Ülke geneli toptan alış fiyatı (KDV hariç, birim).
  double piyasaAlis(Meslek m) {
    final s = m.sektor;
    return s.fiyat / (1 + s.kdv) * s.maliyet * endeks * piyasa[s.ad]! * _olayAlis(m) * alisBaskisi(m) * mekanikAlisCarpani(m) * sadeAlisCarpani;
  }

  /// Bir ildeki tedarikçinin birim fiyatı (toplu indirim dahil).
  double alisFiyati(Meslek m, int plaka, double palet) => piyasaAlis(m) * bolgeCarpani(m, plaka) * (1 - topluIndirim(palet));

  /// [carpan]: soğutmalı araç gibi ek ücret çarpanı.
  Nakliye nakliye(int a, int b, double palet, {bool tedarik = true, double carpan = 1}) => nakliyeHesapla(palet, mesafe(a, b),
      endeks: endeks, ucretCarpani: _nakliyeUcretCarpani * carpan * lojistikCarpani(a, b), sureCarpani: _nakliyeSureCarpani, hazirlik: tedarik ? 12 : 4);

  /// İl toptancısının teklifi: peşin, standart kalite. Soğuk ürün varsa soğutmalı araçla gelir.
  /// [urun] verilirse yalnızca o ürün, ürünün kendi arzına göre fiyatlanır.
  Teklif teklif(Meslek m, int kaynak, int hedefPlaka, double adet, {int? urun}) {
    final palet = adet / m.sektor.paletBasi;
    final sg = _sogukGerekli(m, urun);
    final birim = urun == null ? alisFiyati(m, kaynak, palet) : urunAlisSektor(m, urun, kaynak) * (1 - topluIndirim(palet));
    return Teklif(m, kaynak, hedefPlaka, adet, birim, topluIndirim(palet), nakliye(kaynak, hedefPlaka, palet, carpan: sg ? 1 + frigorifikFarki : 1),
        urun: urun, soguk: sg);
  }

  /// Teslim birim maliyetine göre en iyi il toptancıları; hedefin kendi ili her zaman listede.
  /// [firmalar] açıksa tedarikçi firmaların teklifleri de eklenir (vadeli alım, kalite seviyeleri).
  List<Teklif> teklifler(Meslek m, int hedefPlaka, double adet, {int adetSiniri = 6, int? urun, bool firmalar = false, int vade = 0}) {
    final l = [for (final il in iller) teklif(m, il.plaka, hedefPlaka, max(1, adet), urun: urun)]
      ..sort((a, b) => a.birimMaliyet.compareTo(b.birimMaliyet));
    final sonuc = l.take(adetSiniri).toList();
    if (!sonuc.any((t) => t.kaynak == hedefPlaka)) sonuc.add(l.firstWhere((t) => t.kaynak == hedefPlaka));
    if (!firmalar) return sonuc;
    return [
      ...sonuc,
      for (final f in tedarikcileri(m))
        if (f.satar(urun)) firmaTeklifi(f, m, urun: urun, hedefPlaka: hedefPlaka, adet: max(1, adet), vade: min(vade, f.enUzunVade)),
    ]..sort((a, b) => a.birimMaliyet.compareTo(b.birimMaliyet));
  }

  // --- Satış ve talep ---

  double _olayTalebi(Sube s) {
    final i = subeler.indexOf(s);
    return olaylar.fold(1.0, (t, o) => t * o.talep(s.meslek, s.plaka, i));
  }

  double reklamEtkisi(Sube s) => s.reklam != null && s.reklamBitis > bugun ? reklamlar.firstWhere((r) => r.ad == s.reklam).etki : 0;

  /// Raftaki çeşidin müşteri sayısına etkisi (1 = üç sıradan ürün).
  /// Her fazla çeşit +%5; mevsimindeki ürün +%8, mevsimi dışındaki -%4.
  double rafEtkisi(Sube s) {
    final l = urunleri(s.meslek);
    var e = 1 + 0.05 * (s.raftakiler.length - enAzRaf);
    for (final i in s.raftakiler) {
      final m = l[i].mevsim;
      if (m != null) e += m == tarih.mevsim ? 0.08 : -0.04;
    }
    return e;
  }

  /// Ürünü rafa koyar ya da kaldırır. Raf doluysa ya da son ürünse false.
  bool rafDegistir(Sube s, int urun) {
    final l = [...s.raftakiler];
    if (l.contains(urun)) {
      if (l.length <= 1) return false;
      l.remove(urun);
    } else {
      if (l.length >= rafSayisi(s.seviye)) return false;
      l.add(urun);
    }
    s.raf = l;
    notifyListeners();
    return true;
  }

  /// Bir ürünün bu dükkandaki etiket fiyatı.
  double urunFiyati(Sube s, int urun) => urunPiyasaFiyati(s, urun) * s.carpan(urun) * s.mkFiyat;
  double urunPiyasaFiyati(Sube s, int urun) =>
      urunleri(s.meslek)[urun].fiyat * endeks * pazarCarpani(s.meslek, urun) * ilFiyatFarki(s.il, s.meslek);
  double urunTavanFiyati(Sube s, int urun) => urunPiyasaFiyati(s, urun) * tavanCarpan;

  void urunFiyatAyarla(Sube s, int urun, double carpan) {
    final yeni = carpan.clamp(enDusukCarpan, tavanCarpan);
    if ((yeni - s.carpan(urun)).abs() > 0.001) fiyatDegisti = true;
    s.fiyatlar[urun] = yeni;
    notifyListeners();
  }

  /// Eldeki mal bu hızla kaç saniyede biter.
  double stokSuresi(Sube s) => s.stok < 1 ? 0 : s.stok / max(1e-9, satisHizi(s));

  /// Saniyede gelen talep (ürün adedi, kapasite sınırı olmadan).
  double talep(Sube s) {
    return s.temelAdet *
        ilTalebi(s) *
        (1 + 0.2 * (s.seviye - 1)) *
        fiyatEtkisi(s) *
        s.ik.talep *
        s.ikYonetim *
        (0.75 + 0.1 * s.memnuniyet) *
        mevsimCarpani(s.meslek, s.plaka, tarih.mevsim) *
        _olayTalebi(s) *
        (1 + reklamEtkisi(s)) *
        s.kmpTalep *
        rafEtkisi(s) *
        s.mkTalep *
        s.rakipEtki *
        riskTalep;
  }

  /// Saniyede satılan ürün (stok varken): talep ya da kapasite, hangisi azsa.
  /// Pahalı fiyat dolu dükkanda da satışı yavaşlatır.
  double satisHizi(Sube s) => min(talep(s), s.hizmetKapasitesi * min(1.0, fiyatEtkisi(s))) * yildizCarpani;
  bool kapasiteDolu(Sube s) => talep(s) > satisHizi(s) + 1e-9;

  /// Satılan ürünün tahmini birim maliyeti; raf boşsa yerel tedarikçi fiyatı.
  double tahminiMaliyet(Sube s) => s.birimMaliyet > 0
      ? s.birimMaliyet
      : alisFiyati(s.meslek, s.plaka, 1) + nakliye(s.plaka, s.plaka, 1).ucret / s.paletBasi;

  void _sat(Sube s, double adet) => _kalemle('satis', () {
    final brut = adet * satisFiyati(s);
    final net = brut / (1 + s.meslek.sektor.kdv);
    kdvHesaplanan += brut - net;
    final smm = _urunSat(s, adet, net);
    s.buAy
      ..gelir += net
      ..smm += smm;
    para += brut;
    toplamSatis += net;
    if (gece) geceSatis += adet;
  });

  // --- Giderler ---

  double kiraBrut(Sube s) => (temelKira * sektorKarakteri(s.meslek).kira * s.boy.kira * s.il.kira * pow(ilEndeksi(s.plaka), 0.8) * s.meslek.kademeBilgisi.gelir * (1 + 0.12 * (s.seviye - 1)) * endeks * haberEtkisi.kiraIl(s.plaka)).roundToDouble();
  double aylikKira(Sube s) => s.mulk || (gayrimenkul.kullanilanlar.isNotEmpty && gmKullaniliyor(gmSubeAnahtari(s))) ? 0 : kiraBrut(s) * sadeGider;
  double aylikFatura(Sube s) => (temelFatura * sektorKarakteri(s.meslek).fatura * s.boy.kira * s.meslek.kademeBilgisi.gelir * (1 + 0.1 * (s.seviye - 1)) * endeks * haberEtkisi.elektrik * sadeGider).roundToDouble();
  double maas(Calisan c) => (c.maas * endeks).roundToDouble();
  double aylikMaas(Sube s) => s.kadro.fold(0.0, (t, k) => t + kisiMaasi(k));

  /// Dükkan çalışanlarının 30 dakikada kazandırdığı: piyasa maaşlarının iki katı.
  /// Zamla büyümesin diye ödenen maaşa değil, kişinin piyasa değerine bağlıdır.
  double elemanKazanci(Sube s) => !s.kadroSerbest
      ? 0
      : s.kadro.fold(0.0, (t, k) => t + elemanKazancCarpani * k.beklenenMaas(s.plaka) * endeks * haberEtkisi.maas);
  double depoKira(Depo d) => gayrimenkul.kullanilanlar.contains('d${d.plaka}') ? 0 : (depoKirasi * d.il.kira * (0.6 + 0.4 * d.seviye) * endeks * haberEtkisi.kiraIl(d.plaka) * sadeGider).roundToDouble();
  double depoMaas(Depo d) => ((depocuMaasi * (1 + 0.5 * (d.seviye - 1)) + (d.otomatik ? lojistikUzmaniMaasi : 0)) * endeks * haberEtkisi.maas * sadeMaasCarpani).roundToDouble();
  double depoGideri(Depo d) => depoKira(d) + depoMaas(d) + depoEnerji(d);

  // --- Yolda ve boş yer ---

  double yoldaSube(Sube s) {
    final i = subeler.indexOf(s);
    return sevkiyatlar.where((v) => v.hedefSube == i).fold(0.0, (t, v) => t + v.adet);
  }

  double _yoldaDepoPalet(Depo d) {
    final i = depolar.indexOf(d);
    return sevkiyatlar.where((v) => v.hedefDepo == i).fold(0.0, (t, v) => t + v.adet / meslekBul(v.urun).sektor.paletBasi);
  }

  double yoldaDepo(Depo d, String urun) {
    final i = depolar.indexOf(d);
    return sevkiyatlar.where((v) => v.hedefDepo == i && v.urun == urun).fold(0.0, (t, v) => t + v.adet);
  }

  /// Hedefte bu ürün için kalan boş yer (adet).
  double bosYer(Hedef h, Meslek m) {
    if (h.sube != null) return max(0, h.sube!.kapasite - h.sube!.stok - yoldaSube(h.sube!)).floorToDouble();
    final d = h.depo!;
    return max(0, (d.kapasitePalet - d.doluPalet - _yoldaDepoPalet(d)) * m.sektor.paletBasi).floorToDouble();
  }

  /// Bu mesleğin malını alabilecek yerler: o mesleğin şubeleri ve tüm depolar.
  List<Hedef> hedeflerFor(Meslek m) => [
        for (final s in subeler)
          if (s.meslekAdi == m.ad) Hedef.sube(s),
        for (final d in depolar) Hedef.depo(d),
      ];

  // --- Sipariş ve sevkiyat ---

  /// Peşin alımda para hemen çıkar; vadeli alımda tedarikçiye borç yazılır, vade farkı gider olur.
  /// Firmadan alınan mal gecikebilir ya da eksik gelebilir (güvenilirlik).
  bool siparisVer(Teklif t, Hedef h, {bool otomatik = false}) {
    if (teklifSorunu(t, h) != null) return false;
    final m = t.meslek;
    final hesapta = hesabaYazilir(t);
    final pesin = hesapta ? 0.0 : t.pesinOdeme;
    final nak = pesin > 0 ? min(pesin, t.nakliye.ucret * (1 + nakliyeKdv)) : 0.0;
    _nakit('nakliye', -nak);
    _nakit('alim', -(pesin - nak));
    kdvIndirilecek += t.alisToplam * m.sektor.kdv + t.nakliye.ucret * nakliyeKdv;
    final f = t.firma;
    int? borc;
    if (hesapta) {
      borc = _hesabaYaz(f?.id ?? 'toptanci', t.pesinOdeme);
    } else if (t.vade > 0 && f != null) {
      borc = ++_kimlikSayaci;
      ticariBorclar.add(TicariBorc(borc, f.id, t.toplamBorc, bugun + t.vade));
      merkez.last.faiz += t.vadeFarki;
    }
    final parti = t.urun != null
        ? Stok([Parti(t.urun!, t.adet, t.birimMaliyet, kalite: t.kalite, gun: bugun)])
        : _karisikParti(h, m, t.adet, t.birimMaliyet, t.kalite, izinli: f?.urunler);
    var gecikme = 0.0, oran = 1.0;
    if (f != null) {
      if (_r.nextDouble() < f.gecikmeRiski) gecikme = t.nakliye.sure * (0.3 + _r.nextDouble() * 0.9);
      if (_r.nextDouble() < f.eksikRiski) oran = 0.7 + _r.nextDouble() * 0.25;
      iliski(f.id)
        ..alim += t.alisToplam / endeks
        ..siparis += 1;
    }
    sevkiyatlar.add(Sevkiyat(m.ad, t.adet, t.birimMaliyet, t.tedarikci, t.nakliye.araclar, (t.nakliye.sure + gecikme) * soforSureCarpani,
        hedefDepo: h.depo == null ? null : depolar.indexOf(h.depo!),
        hedefSube: h.sube == null ? null : subeler.indexOf(h.sube!),
        parti: parti,
        soguk: t.soguk,
        firma: f?.id,
        borc: borc,
        teslimOrani: oran,
        iadeBirim: t.birimAlis * (1 + m.sektor.kdv),
        gecikme: gecikme));
    _arzEtkisi(m, parti);
    siparisSayisi++;
    if (!otomatik) {
      Ses.al();
      notifyListeners();
    }
    return true;
  }

  /// Yeni oyuncuyu boğmamak için ileri bölümler şirket büyüyünce açılır.
  bool get ileriEkranlar => subeler.length >= 2 || depolar.isNotEmpty || fabrikalar.isNotEmpty || enYuksekDeger >= ileriEkranDegeri;

  /// Tek dokunuşla doldurmanın en iyi teklifi; para yetmiyorsa daha az adetli. null: verilemez.
  Teklif? dolumTeklifi(Sube s) {
    var adet = bosYer(Hedef.sube(s), s.meslek);
    while (adet >= max(1.0, s.kapasite * 0.05)) {
      for (final t in teklifler(s.meslek, s.plaka, adet, adetSiniri: 3)) {
        if (teklifSorunu(t, Hedef.sube(s)) == null) return t;
      }
      adet = (adet * 0.7).floorToDouble();
    }
    return null;
  }

  /// Rafı en ucuz tedarikçiden doldurur.
  bool rafiDoldur(Sube s) {
    final t = dolumTeklifi(s);
    return t != null && siparisVer(t, Hedef.sube(s));
  }

  Nakliye sevkNakliyesi(Depo d, Sube s, double adet, {bool soguk = false}) => transferNakliyesi(d.plaka, s.plaka, adet, s.meslek, soguk: soguk);

  /// Depodan dükkana sevk ([urun] verilirse yalnızca o ürün). Soğuk mal varsa soğutmalı araç gider.
  bool sevkEt(Depo d, Sube s, double adet, {bool otomatik = false, int? urun, bool? soguk}) =>
      transferEt(Hedef.depo(d), Hedef.sube(s), s.meslek, adet, urun: urun, soguk: soguk, otomatik: otomatik);

  void _teslimEt(Sevkiyat v) => _teslimIsle(v);

  /// Müdürü olan dükkan, stoğu azalınca önce depodan ister, yoksa en ucuz tedarikçiden alır.
  /// Ürün kuralları (şube ya da zincir) varsa her ürünü kendi en az / en çok stoğuna göre yönetir.
  void _mudurCalisir(Sube s) {
    if (!s.otoSiparis || mkTedarikGerekmez(s)) return;
    if (_kuralVar(s)) {
      _kuralliSiparis(s);
      return;
    }
    // Kasa bir aylık sabit gideri karşılamıyorsa: eksideyken (sade mod) ya da mali müdür bakıyorsa küçük parti al.
    if ((sadeMod && para <= 0) || (para < aylikSabitGider && kurulBakar('mali', s))) {
      _darAlim(s);
      return;
    }
    final yolda = yoldaSube(s);
    if (s.stok + yolda >= s.kapasite * 0.35) return;
    final ihtiyac = (s.kapasite - s.stok - yolda).floorToDouble();
    if (ihtiyac < 1) return;
    final depolu = depolar.where((d) => d.adet(s.meslekAdi) >= min(ihtiyac, s.paletBasi)).toList()
      ..sort((a, b) => mesafe(a.plaka, s.plaka).compareTo(mesafe(b.plaka, s.plaka)));
    if (depolu.isNotEmpty && sevkEt(depolu.first, s, min(ihtiyac, depolu.first.adet(s.meslekAdi)), otomatik: true)) return;
    final t = dolumTeklifi(s);
    if (t != null) {
      siparisVer(t, Hedef.sube(s), otomatik: true);
    } else if (sadeMod) {
      _darAlim(s);
    }
  }

  /// Otomatik depo: ürünler azalınca lojistik uzmanı yenisini sipariş eder.
  void _depoCalisir(Depo d) {
    final urunler = {...d.stok.keys, ...subeler.map((s) => s.meslekAdi)}.toList();
    if (urunler.isEmpty) return;
    final pay = d.kapasitePalet / urunler.length;
    for (final u in urunler) {
      final m = meslekBul(u);
      final mevcut = (d.adet(u) + yoldaDepo(d, u)) / m.sektor.paletBasi;
      if (mevcut >= pay * 0.35) continue;
      final adet = min((pay * 0.9 - mevcut) * m.sektor.paletBasi, bosYer(Hedef.depo(d), m)).floorToDouble();
      if (adet < 1) continue;
      siparisVer(teklifler(m, d.plaka, adet, adetSiniri: 1).first, Hedef.depo(d), otomatik: true);
    }
  }

  // --- Dükkan işlemleri ---

  bool _ode(double tutar) {
    if (para < tutar && !_kartlaTamamla(tutar)) return false;
    para -= tutar;
    return true;
  }

  /// Yalnız kasadan öder (kredi kartı kullanılmaz: mevduat, hisse, fon).
  bool _odeNakit(double tutar) {
    if (para < tutar) return false;
    para -= tutar;
    return true;
  }

  /// Uzantılardan (part dosyaları) dinleyicileri uyandırmak için.
  void degisti() => notifyListeners();

  double _bin(double v) => (v / 1000).roundToDouble() * 1000;

  double yukseltmeUcreti(Sube s) =>
      _bin(temelBuyutme * meslekFiyatCarpani(s.meslek) * s.boy.fiyat * s.meslek.kademeBilgisi.maliyet * pow(1.8, s.seviye - 1) * endeks * sadeYatirim * (firsatTuru(saatKaynagi()) == 1 ? 0.7 : 1.0));

  bool yukselt(Sube s) => _kalemle('yatirim', () {
    if (s.yukseltmeKalan > 0) return false;
    final u = yukseltmeUcreti(s);
    if (!_ode(u)) return false;
    s.yatirim += u;
    if (sadeMod) {
      // Sade modda yükseltme zaman alır; bitince seviye artar.
      s.yukseltmeKalan = yukseltmeSuresi(s);
      notifyListeners();
      return true;
    }
    s.seviye++;
    notifyListeners();
    return true;
  });

  /// İşe alım ücretsizdir; maaş ay sonunda ödenir.
  bool iseAl(Sube s, Calisan c) {
    if (s.var_(c.id)) return false;
    s.personel.add(c.id);
    notifyListeners();
    return true;
  }

  void istenCikar(Sube s, Calisan c) {
    if (s.personel.remove(c.id)) notifyListeners();
  }

  void fiyatAyarla(Sube s, double carpan) {
    final yeni = carpan.clamp(0.7, 1.5);
    if ((yeni - s.fiyatCarpani).abs() > 0.001) fiyatDegisti = true;
    s.fiyatCarpani = yeni;
    s.fiyatlar.clear();
    notifyListeners();
  }

  double reklamUcreti(Sube s, Reklam r) =>
      (r.ucret * endeks * sqrt(s.il.kira) * sqrt(s.meslek.kademeBilgisi.gelir) / 100).roundToDouble() * 100;

  bool reklamVer(Sube s, Reklam r) => _kalemle('pazarlama', () {
    if (reklamEtkisi(s) > 0) return false;
    final u = reklamUcreti(s, r);
    if (!_ode(u)) return false;
    // Reklamın KDV'si indirilir, gideri o ay yazılır.
    kdvIndirilecek += u - u / 1.2;
    s.buAy.reklam += u / 1.2;
    _kmpReklamIzi(s, r);
    s
      ..reklam = r.ad
      ..reklamBitis = bugun + r.gun;
    reklamSayisi++;
    notifyListeners();
    return true;
  });

  double mulkFiyati(Sube s) => _bin(kiraBrut(s) * 12 * mulkKiraCarpani);

  bool mulkAl(Sube s) => _kalemle('yatirim', () {
    if (s.mulk) return false;
    final f = mulkFiyati(s);
    if (!_ode(f)) return false;
    s
      ..mulk = true
      ..mulkDegeri = f;
    notifyListeners();
    return true;
  });

  /// Satarken %3 emlakçı ve tapu masrafı düşülür.
  double mulkSatisTutari(Sube s) => (s.mulkDegeri * 0.97).roundToDouble();

  void mulkSat(Sube s) => _kalemle('yatirim', () {
    if (!s.mulk) return;
    para += mulkSatisTutari(s);
    s
      ..mulk = false
      ..mulkDegeri = 0;
    notifyListeners();
  });

  void sesAyarla(bool acik) {
    sesAcik = acik;
    Ses.acik = acik;
    notifyListeners();
  }

  /// Müşteri yorumları: memnuniyeti etkileyen şeylerden üretilir. (yorum, olumlu mu)
  List<(String, bool)> yorumlar(Sube s) {
    final l = <(String, bool)>[];
    if (s.bosOrani > 0.3) l.add(('Raflar hep boş, aradığımı bulamıyorum.', false));
    if (ortCarpan(s) > 1.2) {
      l.add(('Fiyatlar biraz pahalı.', false));
    } else if (ortCarpan(s) < 0.92) {
      l.add(('Fiyatlar çok uygun, herkese tavsiye ederim.', true));
    }
    if (kapasiteDolu(s)) l.add(('Kuyruk çok uzun, beklemekten sıkıldım.', false));
    if (s.var_('kasiyer')) l.add(('Kasa hızlı, çalışanlar güler yüzlü.', true));
    if (s.seviye >= 4) l.add(('Geniş ve ferah bir yer.', true));
    if (mudurVar(s)) l.add(('Her şey düzenli, işini bilen bir müdür var.', true));
    if (bayatVar(s)) l.insert(0, ('Raftaki bazı ürünlerin tarihi geçmek üzere.', false));
    final kalite = kaliteMemnuniyetEtkisi(s);
    if (kalite > 0.12) l.insert(0, ('Ürünler çok kaliteli, fiyatına değer.', true));
    if (kalite < -0.12) l.insert(0, ('Ürünlerin kalitesi düşük.', false));
    if (l.isEmpty) l.add(('Fena değil, idare eder.', true));
    return l.take(3).toList();
  }

  // --- Depolar ---

  double depoUcreti(Il il) => _bin(depoAcilisUcreti * endeks * (0.7 + 0.3 * il.kira));

  bool depoAc(Il il) => _kalemle('yatirim', () {
    if (depolar.any((d) => d.plaka == il.plaka)) return false;
    final u = depoUcreti(il);
    if (!_ode(u)) return false;
    depolar.add(Depo(il.plaka, yatirim: u));
    notifyListeners();
    return true;
  });

  double depoBuyutmeUcreti(Depo d) => _bin(200000 * endeks * pow(1.5, d.seviye - 1));

  bool depoBuyut(Depo d) => _kalemle('yatirim', () {
    final u = depoBuyutmeUcreti(d);
    if (!_ode(u)) return false;
    d.seviye++;
    d.yatirim += u;
    notifyListeners();
    return true;
  });

  void depoOtomatik(Depo d, bool acik) {
    d.otomatik = acik;
    notifyListeners();
  }

  // --- Şubeler ---

  bool meslekAcik(Meslek m) => enYuksekDeger >= m.kademeBilgisi.gerekenDeger;

  /// İkinci şube indirimlidir: ilk büyüme anı ilk saat içinde gelsin.
  double subeUcreti(Il il, Meslek m, [int boyut = 0]) {
    final tam = _tamSubeUcreti(il, m) * meslekFiyatCarpani(m) * dukkanBoylari[boyut].fiyat * sadeYatirim;
    return _bin(subeler.length == 1 ? tam * ikinciSubeIndirimi : tam);
  }

  /// Açılmadan önce gösterilen tahmin: bu boyda bir dükkanın 30 dakikalık kazancı ve kirası (vergi öncesi).
  ({double kazanc, double kira}) subeTahmini(Il il, Meslek m, int boyut) {
    final s = Sube(meslekAdi: m.ad, plaka: il.plaka, boyut: boyut)..kadroSerbest = sadeMod;
    s.stok = s.kapasite.toDouble();
    return (kazanc: subeAylikKar(s), kira: aylikKira(s));
  }

  double _tamSubeUcreti(Il il, Meslek m) => _bin(temelSubeAcilis *
      m.kademeBilgisi.maliyet *
      (0.7 + 0.3 * il.kira) *
      pow(subeZamKatsayisi, max(0, subeler.length - 1)) *
      endeks);

  /// Zinciri olmayan meslekte yeni zincirin adı verilmelidir.
  bool subeAc(Meslek m, Il il, {String? yeniZincir, int boyut = 0}) => _kalemle('yatirim', () {
    if (!meslekAcik(m) || franchiseMeslegi(m) || !ilAcik(il)) return false;
    final mevcut = zincirAdi(m);
    if (mevcut == null && (yeniZincir == null || zincirAdiHatasi(yeniZincir) != null)) return false;
    final u = subeUcreti(il, m, boyut);
    if (!_ode(u)) return false;
    acikIller.add(il.plaka);
    final no = subeler.where((s) => s.meslekAdi == m.ad).fold(0, (t, s) => max(t, s.no)) + 1;
    subeler.add(Sube(meslekAdi: m.ad, plaka: il.plaka, zincir: mevcut ?? yeniZincir!.trim(), no: no, boyut: boyut, yatirim: u, ay: ay)..kadroSerbest = sadeMod);
    aktif = subeler.length - 1;
    haberVer?.call('sube', m.ad, il.ad);
    notifyListeners();
    return true;
  });

  void subeSec(int i) {
    aktif = i;
    notifyListeners();
  }

  // --- Banka ve borsa ---

  double get krediLimiti => banka.krediLimiti(deger, aylikKar);

  bool mevduatYatir(double t) => _kalemle('menkul', () {
    if (t < 1 || !_odeNakit(t)) return false;
    banka.mevduataYatir(t);
    yatirimIslemi++;
    notifyListeners();
    return true;
  });

  bool mevduatCek(double t) => _kalemle('menkul', () {
    if (t < 1 || t > banka.mevduat + 0.5) return false;
    t = min(t, banka.mevduat);
    banka.mevduattanCek(t);
    para += t;
    notifyListeners();
    return true;
  });

  bool hisseAl(Hisse h, int adet) => _kalemle('menkul', () {
    if (adet < 1) return false;
    final tutar = adet * h.fiyat * (1 + Borsa.komisyon);
    if (!_odeNakit(tutar)) return false;
    h.maliyet = (h.adet * h.maliyet + adet * h.fiyat) / (h.adet + adet);
    h.adet += adet;
    merkez.last.finans -= adet * h.fiyat * Borsa.komisyon;
    yatirimIslemi++;
    notifyListeners();
    return true;
  });

  bool hisseSat(Hisse h, int adet) => _kalemle('menkul', () {
    if (adet < 1 || adet > h.adet) return false;
    para += adet * h.fiyat * (1 - Borsa.komisyon);
    merkez.last.finans += adet * (h.fiyat * (1 - Borsa.komisyon) - h.maliyet);
    h.adet -= adet;
    if (h.adet == 0) h.maliyet = 0;
    yatirimIslemi++;
    notifyListeners();
    return true;
  });

  bool fonAl(Fon f, double tutar) => _kalemle('menkul', () {
    if (tutar < 100 || !_odeNakit(tutar)) return false;
    f.pay += tutar / f.fiyat;
    f.maliyet += tutar;
    yatirimIslemi++;
    notifyListeners();
    return true;
  });

  double fonStopaji(Fon f, double tutar) {
    if (f.deger <= 0) return 0;
    final oran = min(1.0, tutar / f.deger);
    return max(0.0, tutar - f.maliyet * oran) * f.stopaj;
  }

  /// Satılan kısmın kazancından stopaj kesilir. Kasaya giren tutarı döndürür.
  double fonSat(Fon f, double tutar) => _kalemle('menkul', () {
    if (tutar < 1 || f.pay <= 0) return 0;
    tutar = min(tutar, f.deger);
    final oran = tutar / f.deger;
    final vergi = fonStopaji(f, tutar);
    merkez.last.finans += tutar - vergi - f.maliyet * oran;
    f.pay -= f.pay * oran;
    f.maliyet -= f.maliyet * oran;
    if (f.pay < 1e-9) {
      f.pay = 0;
      f.maliyet = 0;
    }
    para += tutar - vergi;
    yatirimIslemi++;
    notifyListeners();
    return tutar - vergi;
  });

  // --- Şirketin durumu ---

  double get stokDegeri =>
      subeler.fold(0.0, (t, s) => t + s.stok * s.birimMaliyet) +
      depolar.fold(0.0, (t, d) => t + d.stok.entries.fold(0.0, (u, e) => u + e.value * (d.maliyet[e.key] ?? 0))) +
      sevkiyatlar.fold(0.0, (t, v) => t + v.adet * v.birimMaliyet) +
      fabrikaStokDegeri;

  double get mulkToplami => subeler.fold(0.0, (t, s) => t + (s.mulk ? s.mulkDegeri : 0)) + fabrikaArsalari;
  double get yatirimToplami => subeler.fold(0.0, (t, s) => t + s.yatirim) + depolar.fold(0.0, (t, d) => t + d.yatirim) + fabrikaYatirimi;

  /// Net varlık: nakit, mevduat, yatırımlar, stok, dükkan, fabrika ve mülkler eksi borçlar.
  double get deger => ulke == ulkeBaglami ? _degerHam : ulkedeCalis(ulke, () => _degerHam);

  double get _degerHam =>
      para +
      banka.mevduat +
      borsa.toplam +
      stokDegeri +
      mulkToplami +
      yatirimToplami +
      fabrikaYariMamul +
      yanSirketDegeri +
      mekanikDegeri +
      ticaretDegeri +
      disTicaretDegeri +
      gayrimenkulDegeri +
      franchiseDegeri +
      finansVarliklari +
      ortaklikVarligi -
      disOrtakPayi -
      banka.toplamBorc -
      ticariBorcToplam;

  int get ilSayisi => subeler.map((s) => s.plaka).toSet().length;

  int get asama {
    var a = 0;
    for (var i = 1; i < asamalar.length; i++) {
      final x = asamalar[i];
      if (subeler.length >= x.sube && ilSayisi >= x.il && deger >= x.deger) a = i;
    }
    return a;
  }

  /// Bir dükkanın tahmini aylık faaliyet kârı.
  double subeAylikKar(Sube s) {
    final aktifMi = s.stok >= 1 || s.var_('mudur') || magazaMudurlu(s) || sadeMod || yoldaSube(s) > 0;
    final satis = aktifMi ? satisHizi(s) * (netFiyat(s) - tahminiMaliyet(s)) * aySuresi : 0.0;
    return satis + elemanKazanci(s) - aylikKira(s) - aylikMaas(s) - aylikFatura(s) + (s.mk?.gunNet ?? 0) * 30;
  }

  /// Tahmini aylık kâr (vergi öncesi): dükkanlar, depolar, kredi faizi ve mevduat.
  double get aylikKar {
    var t = subeler.fold(0.0, (u, s) => u + subeAylikKar(s));
    t -= depolar.fold(0.0, (u, d) => u + depoGideri(d));
    t -= merkezMaasi + fabrikalar.fold(0.0, (u, f) => u + fabrikaKadroMaasi(f));
    t += fabrikalar.fold(0.0, (u, f) => u + fabrikaAylikKar(f));
    t -= banka.krediler.fold(0.0, (u, k) => u + k.kalan * k.faiz / 12);
    t += banka.mevduat * banka.mevduatFaizi / 12 * (1 - Banka.mevduatStopaji);
    return t;
  }

  /// Bu ayın şirket geneli gelir tablosu (dükkanlar + merkez).
  AyHesabi get buAyToplam {
    final h = AyHesabi(ay);
    for (final x in [...subeler.map((s) => s.buAy), merkez.last]) {
      h
        ..gelir += x.gelir
        ..smm += x.smm
        ..kira += x.kira
        ..maas += x.maas
        ..fatura += x.fatura
        ..reklam += x.reklam
        ..faiz += x.faiz
        ..vergi += x.vergi
        ..amortisman += x.amortisman
        ..finans += x.finans;
    }
    return h;
  }

  /// Ay sonunda ödenecek KDV tahmini.
  double get kdvTahmini => max(0, kdvHesaplanan - kdvIndirilecek - kdvDevreden);

  // --- Görevler, hedefler, başarımlar, günlük ödül ---

  Gorev? get gorev => gorevNo < gorevler.length ? gorevler[gorevNo] : null;
  bool get gorevTamam => gorev != null && gorev!.durum(this) >= gorev!.hedef;

  bool gorevOdulunuAl() => _kalemle('odul', () {
    if (!gorevTamam) return false;
    para += gorev!.odul;
    gorevNo++;
    notifyListeners();
    return true;
  });

  void _hedefleriYenile() {
    hedefler.clear();
    final tipler = ['ciro', 'kar', 'islem', 'memnuniyet', 'reklam', 'yatirim']..shuffle(_r);
    final ciro = subeler.fold(0.0, (t, s) => t + satisHizi(s) * netFiyat(s) * aySuresi);
    final odul = _bin(max(4000.0, aylikKar.abs() * 0.06) * (0.8 + subeler.length * 0.2));
    double yuvarla(double v) {
      final b = pow(10, max(0, v.abs().toStringAsFixed(0).length - 2)).toDouble();
      return (v / b).roundToDouble() * b;
    }

    for (final t in tipler.take(3)) {
      hedefler.add(switch (t) {
        'ciro' => AylikHedef(t, yuvarla(ciro * 0.95), 0, odul),
        'kar' => AylikHedef(t, yuvarla(max(20000 * endeks, aylikKar * 0.9)), 0, _bin(odul * 1.2)),
        'islem' => AylikHedef(t, 3, (siparisSayisi + sevkSayisi).toDouble(), _bin(odul * 0.6)),
        'memnuniyet' => AylikHedef(t, ((subeler.map((s) => s.memnuniyet).reduce(max) + 0.3) * 10).round().clamp(40, 48) / 10, 0, _bin(odul * 0.8)),
        'reklam' => AylikHedef(t, 1, reklamSayisi.toDouble(), _bin(odul * 0.5)),
        _ => AylikHedef(t, 1, yatirimIslemi.toDouble(), _bin(odul * 0.5)),
      });
    }
  }

  bool hedefOdulunuAl(AylikHedef h) => _kalemle('odul', () {
    if (h.alindi || !h.tamam(this)) return false;
    h.alindi = true;
    para += h.odul;
    notifyListeners();
    return true;
  });

  void _basarimlariKontrolEt() => _kalemle('odul', () {
    for (final b in basarimlar) {
      if (kazanilan.contains(b.id) || !b.kosul(this)) continue;
      kazanilan.add(b.id);
      para += b.odul;
      _haber(b.ikon, 'Başarım: ${b.ad} (+${tl(b.odul)})');
      basarimKazanildi?.call(b);
    }
  });

  bool odulHazir(DateTime simdi) => sonOdulGunu == null || _gunNo(simdi) > sonOdulGunu!;

  /// Bugün ödül alınırsa serinin kaçıncı günü olur (1'den başlar).
  int siradakiSeri(DateTime simdi) =>
      sonOdulGunu != null && _gunNo(simdi) - sonOdulGunu! == 1 ? odulSerisi + 1 : 1;

  double gunlukOdulAl(DateTime simdi) => _kalemle('odul', () {
    if (!odulHazir(simdi)) return 0;
    odulSerisi = siradakiSeri(simdi);
    sonOdulGunu = _gunNo(simdi);
    final odul = gunlukOduller[min(odulSerisi, gunlukOduller.length) - 1];
    para += odul;
    notifyListeners();
    return odul;
  });

  // --- Satın alma ve ödüllü reklam ---

  /// Bir ödüllü reklamın kazandırdığı para (enflasyonla artar).
  double get reklamOdulu => (5 * endeks).round() * 1000.0;

  void paraEkle(double tutar) => _kalemle('odul', () {
    para += tutar;
    notifyListeners();
  });

  /// Yoldaki bütün sevkiyatları (fabrikalara gelenler dahil) hemen teslim eder.
  void sevkiyatlariGetir() {
    final yolda = [...sevkiyatlar];
    sevkiyatlar.clear();
    yolda.forEach(_teslimEt);
    final fabrikaya = [...fabrikaSevkleri];
    fabrikaSevkleri.clear();
    fabrikaya.forEach(_fabrikaTeslim);
    notifyListeners();
  }

  // --- Zaman ---

  /// Zamanı ilerletir. Uzun süreler bir saniyelik adımlarla işlenir.
  void ilerle(double sn) {
    while (sn > 1e-9) {
      final d = min(1.0, sn);
      _adim(d);
      sn -= d;
    }
    notifyListeners();
    for (final y in yanSirketler.values) {
      y.notifyListeners();
    }
  }

  /// Bir adım: şirket kendi ülkesinin bağlamında işler (ekranda başka ülke açık olsa bile).
  void _adim(double sn) {
    final onceki = ulkeBaglami;
    ulkeBaglami = ulke;
    try {
      _yazKipi = true;
      _adimIslet(sn);
      _yazKipi = false;
      _hesabiIsle();
    } finally {
      ulkeBaglami = onceki;
    }
    for (final e in yanSirketler.entries) {
      ulkedeCalis(e.key, () => e.value._adim(sn));
    }
  }

  void _adimIslet(double sn) {
    for (final v in [...sevkiyatlar]) {
      v.kalan -= sn;
      if (v.kalan <= 0) {
        sevkiyatlar.remove(v);
        _kalemle('alim', () => _teslimEt(v));
      }
    }
    for (var i = 0; i < subeler.length; i++) {
      final s = subeler[i];
      if ((s.urunStok.toplam - s.stok).abs() > 1e-6) _stokEsitle(s);
      if (s.yukseltmeKalan > 0) {
        s.yukseltmeKalan -= sn;
        if (s.yukseltmeKalan <= 0) {
          s.yukseltmeKalan = 0;
          s.seviye++;
          _haber('⬆️', '${s.ad} Seviye ${s.seviye} oldu.');
        }
      }
      if (s.var_('mudur') || sadeMod || magazaMudurlu(s)) {
        s._otoSayac += sn;
        if (s._otoSayac >= 1) {
          s._otoSayac = 0;
          _kalemle('alim', () => _mudurCalisir(s));
        }
      }
      final ek = elemanKazanci(s) * sn / aySuresi;
      if (ek > 0) {
        _nakit('satis', ek);
        s.buAy.gelir += ek;
      }
      final satilir = satilabilir(s);
      if (satilir > 1e-6) {
        s._bekleyen += satisHizi(s) * sn;
        final n = min(s._bekleyen.floorToDouble(), satilir);
        if (n > 1e-6) {
          final fiyat = satisFiyati(s);
          s._bekleyen -= n;
          _sat(s, n);
          if (i == aktif) satisOldu?.call(n * fiyat);
        }
      } else {
        s._bekleyen = 0;
        s._bosSure += sn;
      }
    }
    if (ilAciliyor.isNotEmpty) {
      for (final p in ilAciliyor.keys.toList()) {
        final kalan = ilAciliyor[p]! - sn;
        if (kalan <= 0) {
          ilAciliyor.remove(p);
          acikIller.add(p);
          _haber('🗺️', '${ilBul(p).ad} ili açıldı. Artık burada şube kurabilirsin.');
        } else {
          ilAciliyor[p] = kalan;
        }
      }
    }
    _kalemle('fabrika', () => _fabrikaAdim(sn));
    _kalemle('personel', () => _ikOto(sn));
    aydaGecen += sn;
    if (maasAyi != ay && aydaGecen >= (maasOdemeGunu - 1) * gunSuresi - 1e-9) _maaslariOde();
    if (kiraAyi != ay && aydaGecen >= (kiraOdemeGunu - 1) * gunSuresi - 1e-9) _kiralariOde();
    if (aydaGecen >= aySuresi - 1e-9) {
      aydaGecen = max(0, aydaGecen - aySuresi);
      _ayiKapat();
    }
    if (bugun != _sonGun) {
      _sonGun = bugun;
      _gunGecti();
    }
    final onceki = enYuksekDeger;
    enYuksekDeger = max(enYuksekDeger, deger);
    if (haberVer != null) {
      for (final e in haberEsikleri) {
        if (onceki < e && enYuksekDeger >= e) haberVer!('deger', haberEsikEtiketi(e), '');
      }
    }
  }

  void _gunGecti() {
    // Toptan fiyatlar ortalamaya dönen rastgele yürüyüşle değişir.
    for (final s in sektorler) {
      final m = (piyasa[s.ad]! + (1 - piyasa[s.ad]!) * 0.12 + normal(_r) * 0.02).clamp(0.8, 1.2);
      piyasa[s.ad] = m;
      final g = piyasaGecmisi[s.ad]!..add(m);
      if (g.length > 30) g.removeAt(0);
    }
    // Memnuniyet yavaşça hedefe yaklaşır.
    for (final s in subeler) {
      s.gunSatis = Map.of(s._gunBirikim);
      s._gunBirikim.clear();
      s.bosOrani = (s._bosSure / gunSuresi).clamp(0.0, 1.0);
      s._bosSure = 0;
      final hedef = (3.3 +
              0.5 * min(1.2, s.ik.enIyi['kasiyer'] ?? 0) +
              0.2 * max(magazaMudurlu(s) ? 1.0 : 0.0, min(1.2, s.ik.enIyi['mudur'] ?? 0)) +
              s.ik.memnuniyet -
              0.08 * s.ik.eksik +
              min(0.6, 0.12 * (s.seviye - 1)) -
              2.4 * (ortCarpan(s) - 1) -
              2.5 * s.bosOrani -
              (kapasiteDolu(s) ? 0.4 : 0) +
              kaliteMemnuniyetEtkisi(s) +
              s.mkMemnuniyet -
              (bayatVar(s) ? 0.15 : 0))
          .clamp(1.0, 5.0);
      s.memnuniyet = (s.memnuniyet + (hedef - s.memnuniyet) * 0.15).clamp(1.0, 5.0);
      if (s.reklam != null && s.reklamBitis <= bugun) s.reklam = null;
    }
    // Olaylar: bitenler çıkar, takvim olayları ve rastgele olaylar başlar.
    olaylar.removeWhere((o) => o.bitis <= bugun);
    var piyasaSoku = 0.0;
    final sektorEtkisi = <String, double>{};
    final yeni = takvimOlaylari(bugun);
    _kuresselOlaylariAl(yeni);
    final rastgeleSayisi = olaylar.where((o) => !o.tip.takvim && !o.tip.kuresel).length;
    if (rastgeleSayisi < 2 && _r.nextDouble() < 0.06) {
      final m = tarih.mevsim;
      final adaylar = olayTipleri
          .where((t) => !t.takvim && !t.kuresel && (t.mevsimler.isEmpty || t.mevsimler.contains(m)) && !olaylar.any((o) => o.id == t.id))
          .toList();
      if (adaylar.isNotEmpty) {
        final t = adaylar[_r.nextInt(adaylar.length)];
        if (t.id == 'viral') {
          final i = _r.nextInt(subeler.length);
          yeni.add(Olay(t.id, bugun, bugun + t.sure, il: subeler[i].plaka, sube: i));
        } else if (t.id == 'festival') {
          final il = _r.nextBool() ? subeler[_r.nextInt(subeler.length)].plaka : iller[_r.nextInt(iller.length)].plaka;
          yeni.add(Olay(t.id, bugun, bugun + t.sure, il: il));
        } else {
          yeni.add(Olay(t.id, bugun, bugun + t.sure));
        }
      }
    }
    for (final o in yeni) {
      olaylar.add(o);
      _haber(o.tip.ikon, o.haberMetni);
      piyasaSoku += _haberBaslangici(o, sektorEtkisi);
      olayBasladi?.call(o);
    }
    haberEtkisiniYenile();
    _ongoruHaberi();
    _urunPiyasalariniGuncelle();
    _kalemle('fabrika', () => _fabrikaGunu());
    borsa.gun(_r, banka.etkinPolitika, banka.etkinEnflasyon, piyasaSoku: piyasaSoku, sektorEtkisi: sektorEtkisi);
    banka.gunlukFaiz();
    degerGecmisi.add(deger);
    if (degerGecmisi.length > 90) degerGecmisi.removeAt(0);
    _kalemle('alim', () => _stokGunu());
    _kalemle('mekanik', () => _mekanikGunu());
    _kalemle('ihale', () => _ihaleGunu());
    _kalemle('distic', () => _disTicaretGunu());
    _kalemle('gayrimenkul', () => _gayrimenkulGunu());
    _gecikenMaasiOde();
    _kalemle('personel', () => _ikGunu());
    _kurulGunu();
    _kalemle('pazarlama', () => _kmpGunu());
    _kalemle('risk', () => _riskGunu());
    _kalemle('eticaret', () => _eMagazaGunu());
    _kalemle('menkul', () => _finansGunu2());
    if (!pazar.bos) rakipEtkileriniGuncelle();
    _kalemle('alim', () {
      for (final d in depolar) {
        if (d.otomatik) _depoCalisir(d);
      }
    });
    _muhasebeGunu();
    _basarimlariKontrolEt();
  }

  /// Muhasebecisi olmayan dükkanlara, ayın cirosunun %1'i kadar ceza.
  void _denetim() => _kalemle('vergi', () {
    var ceza = 0.0;
    final muhasebeliler = _muhasebeliler();
    for (final s in subeler) {
      if (muhasebeliler.contains(s)) continue;
      final onceki = s.hesaplar.length > 1 ? s.hesaplar[s.hesaplar.length - 2].gelir : 0.0;
      ceza += max(s.buAy.gelir, onceki) * denetimCezaOrani;
    }
    ceza = ceza.roundToDouble();
    if (ceza <= 0) {
      _haber('🧾', 'Vergi denetimi sorunsuz geçti.');
      return;
    }
    para -= ceza;
    merkez.last.vergi += ceza;
    _haber('🧾', 'Vergi denetiminde ${tl(ceza)} ceza kesildi. Muhasebeci tutan dükkanlar ceza almaz.');
  });

  /// Ayın 15'i: dükkân ve depo kiraları.
  void _kiralariOde() => _pesin(() {
    kiraAyi = ay;
    final o = _ayOzeti;
    for (final s in subeler) {
      final kira = aylikKira(s);
      _nakit('kira', -kira);
      s.buAy.kira += kira;
      o.kira += kira;
    }
    for (final d in depolar) {
      final k = depoKira(d);
      _nakit('kira', -k);
      merkez.last.kira += k;
      o.depo += k;
    }
  });

  /// Ayın 5'i: dükkân, merkez, fabrika, depo ve meslek çalışanlarının maaşları.
  void _maaslariOde() {
    maasAyi = ay;
    final o = _ayOzeti;
    final kmh = banka.kmhLimiti(deger);
    if (maasBorcu > 0) {
      // Gider her gün yazıldı; burada yalnız kasadan çıkar.
      // Kasa yetmezse borca yazılır; çalışan ayrılmaz.
      _maasOde(maasBorcu, kmh);
      o.maas += maasBorcu;
      maasBorcu = 0;
    }
    final onceki = gecikenMaas;
    for (final s in subeler) {
      final m = aylikMaas(s);
      if (m <= 0) continue;
      _maasOde(m, kmh);
      s.buAy.maas += m;
      o.maas += m;
    }
    _kalemle('personel', () => _ikBordro(o, kmh));
    for (final d in depolar) {
      final m = depoMaas(d);
      _nakit('personel', -m);
      merkez.last.maas += m;
      o.depo += m;
    }
    if (gecikenMaas > onceki) {
      _haber('⚠️', 'Kasa maaşlara yetmedi: ${tl(gecikenMaas)} borç yazıldı. Çalışanlar işte; para gelince ödenecek.');
    }
  }

  /// Ay sonu: fatura, kredi, KDV ve kâr vergisi ödenir; muhasebe dönemi kapanır (G14).
  /// Kira ve maaş ayın sabit günlerinde ödenmiştir; ödenmediyse burada ödenir.
  void _ayiKapat() {
    if (kiraAyi != ay) _kiralariOde();
    if (maasAyi != ay) _maaslariOde();
    // Ay sonu giderleri de kasadan hemen çıkmaz; ödeme gününe yazılır.
    _ayKapaniyor = true;
    final o = _ayOzeti;
    _odenen = null;
    final kmh = banka.kmhLimiti(deger);
    for (final s in subeler) {
      final fatura = aylikFatura(s);
      _nakit('fatura', -fatura);
      s.buAy.fatura += fatura;
      o.fatura += fatura;
      kdvIndirilecek += fatura * 0.2;
    }
    for (final d in depolar) {
      final e = depoEnerji(d);
      _nakit('fatura', -e);
      merkez.last.fatura += e;
      o.depo += e;
    }
    _kalemle('gayrimenkul', () => _gayrimenkulAyi());
    final b = banka.ayKapat(para, kmh, _r, ay: ay);
    _nakit('kredi', -(b.taksit - b.faizOdenen));
    _nakit('faiz', -(b.faizOdenen + b.kmhFaizi));
    merkez.last.faiz += b.faizGideri + b.kmhFaizi - b.mevduatFaizi;
    o
      ..taksit = b.taksit
      ..faiz = b.faizGideri + b.kmhFaizi
      ..mevduatFaizi = b.mevduatFaizi
      ..geciken = b.geciken
      ..karar = b.karar;
    if (b.karar != null) _haber('🏛️', b.karar!);
    if (b.geciken > 0) {
      _haber('⚠️', '${b.geciken} kredi taksiti ödenemedi. Gecikme faizi ve %2 gecikme cezası işledi, kredi notun düştü.');
    }
    if (b.takip > 0) {
      _haber('⛔', 'Kredi takibe düştü: banka ${tl(b.mahsup)} mevduatı borca mahsup etti. 6 ay yeni kredi verilmez.');
    }
    _finansAyi(kmh);
    _kalemle('risk', () => _riskAyi(b.geciken > 0));
    // KDV: satıştan hesaplanan, alışlarda ödenen KDV'den düşülür; fazlası devreder.
    final kdv = sadeMod ? 0.0 : kdvHesaplanan - kdvIndirilecek - kdvDevreden;
    if (sadeMod) kdvDevreden = 0;
    if (kdv > 0) {
      _nakit('kdv', -kdv);
      o.kdv = kdv;
      kdvDevreden = 0;
    } else {
      kdvDevreden = -kdv;
    }
    kdvHesaplanan = 0;
    kdvIndirilecek = 0;
    // Kâr vergisi (G14): şahıs işletmesinde dilimli gelir vergisi, şirketleşince %25 kurumlar vergisi; geçmiş zararlar
    // düşülür, muhasebeci yükü azaltır. Gerçekleşen yatırım kazancı (finans) stopajla vergilendiği için matraha girmez.
    final kar = subeler.fold(0.0, (t, s) => t + s.buAy.net) + merkez.last.net - merkez.last.finans;
    final matrah = kar - zararDevri;
    if (matrah > 0) {
      final vergi = sadeMod ? (matrah * vergiOrani).roundToDouble() : (karVergisi(matrah, kurumsal: muhasebe.kurumsal, endeks: endeks, muhasebeOrani: _muhasebeliler().length / subeler.length) * vergiKatsayisi).roundToDouble();
      _nakit('vergi', -vergi);
      merkez.last.vergi += vergi;
      o.vergi = vergi;
      zararDevri = 0;
    } else {
      zararDevri = -matrah;
    }
    for (final s in subeler) {
      if (s.mulk) s.mulkDegeri *= 1 + banka.etkinEnflasyon / 12 + 0.004;
    }
    _kalemle('alim', () => _stokAyi());
    _kalemle('fabrika', () => _fabrikaAyi());
    _kalemle('mekanik', () => _mekanikAyi());
    _kalemle('personel', () => _ikAyi());
    _kalemle('franchise', () => _franchiseAyi());
    _kalemle('eticaret', () => _eMagazaAyi());
    _ortaklikAyi();
    _muhasebeAyi(o);
    _ayKapaniyor = false;
    ay++;
    for (final h in [...subeler.map((s) => s.hesaplar), merkez]) {
      h.add(AyHesabi(ay));
      if (h.length > 7) h.removeAt(0);
    }
    if (tarih.ay == 1) {
      if (tarih.yil > ilEkonomiYili) ilYillikGuncelle();
      _haber('🎆', 'Mutlu yıllar! ${tarih.yil} yılına girdik.');
    }
    _hedefleriYenile();
    ayBitti?.call(o);
  }

  /// Oyuncu yokken geçen süreyi işler (en fazla bir saat, yani 12 oyun ayı).
  /// Sade modda şirket oyuncu yokken en çok bu kadar (4 saat) çalışır; sınır "gelip topla" sebebi olur.
  static const cevrimdisiSiniriSn = 4 * 3600;

  CevrimdisiRapor cevrimdisi(Duration gecen) {
    final h = _cevrimdisiBasla(gecen);
    if (h == null) return const CevrimdisiRapor(0, 0, 0, 0, 0, 0);
    while (h.kalan > 0) {
      final x = min(1.0, h.kalan);
      _adim(x);
      h.kalan -= x;
    }
    return _cevrimdisiBitir(h);
  }

  /// [cevrimdisi] ile aynı hesap, ama parça parça: arada ekran donmaz (telefon "yanıt vermiyor" demez).
  Future<CevrimdisiRapor> cevrimdisiParcali(Duration gecen) async {
    final h = _cevrimdisiBasla(gecen);
    if (h == null) return const CevrimdisiRapor(0, 0, 0, 0, 0, 0);
    final sw = Stopwatch()..start();
    while (h.kalan > 0) {
      final x = min(1.0, h.kalan);
      _adim(x);
      h.kalan -= x;
      if (sw.elapsedMilliseconds > 30) {
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
    return _cevrimdisiBitir(h);
  }

  _CevrimdisiHesap? _cevrimdisiBasla(Duration gecen) {
    final sinir = sadeMod ? cevrimdisiSiniriSn : 3600;
    final sn = min(gecen.inSeconds, sinir).toDouble();
    if (sn <= 0) return null;
    final h = _CevrimdisiHesap(sn, gecen.inSeconds > sinir, toplamSatis, para, deger, ay, siparisSayisi,
        (satisOldu, ayBitti, olayBasladi, basarimKazanildi));
    satisOldu = null;
    ayBitti = null;
    olayBasladi = null;
    basarimKazanildi = null;
    _izlenen = h.hareket;
    return h;
  }

  CevrimdisiRapor _cevrimdisiBitir(_CevrimdisiHesap h) {
    // Güvence (sade mod): oyuncu yokken şirket değeri düşmez; açık kalan fark kasaya eklenir.
    if (sadeMod && deger < h.deger) _nakit('diger', h.deger - deger);
    _izlenen = null;
    final (a, b, c, d) = h.dinleyiciler;
    satisOldu = a;
    ayBitti = b;
    olayBasladi = c;
    basarimKazanildi = d;
    notifyListeners();
    return CevrimdisiRapor(h.sn / gunSuresi, toplamSatis - h.ciro, para - h.para, deger - h.deger, ay - h.ay, siparisSayisi - h.siparis,
        sinirlandi: sadeMod && h.asti, nakit: h.hareket);
  }

  // --- Kayıt ---

  static const surum = 3;

  /// Herkesin baştan başladığı sezon; bundan eski kayıtlar açılmaz (supabase/her_seyi_sil.sql ile birlikte).
  static const sezon = 2;

  /// Kayıt geçerli bir JSON ama önceki sezondan kalma.
  static bool eskiSezon(String veri) {
    try {
      final j = jsonDecode(veri);
      return j is Map && ((j['sz'] as num?) ?? 1) < sezon;
    } on FormatException {
      return false;
    }
  }

  String kaydet(DateTime simdi) => ulkedeCalis(ulke, () => _kaydet(simdi));

  String _kaydet(DateTime simdi) => jsonEncode({
        'surum': surum,
        'sz': sezon,
        'ad': sirketAdi,
        'logo': logo,
        'para': para,
        'satis': toplamSatis,
        'aktif': aktif,
        'zaman': simdi.millisecondsSinceEpoch,
        'subeler': [for (final s in subeler) s.toJson()],
        'depolar': [for (final d in depolar) d.toJson()],
        'sevkiyatlar': [for (final v in sevkiyatlar) v.toJson()],
        'ay': ay,
        'aydaGecen': aydaGecen,
        'degerler': degerGecmisi,
        'enYuksek': enYuksekDeger,
        'gorev': gorevNo,
        'gorevSurum': 3,
        'sayac': [siparisSayisi, sevkSayisi, reklamSayisi, yatirimIslemi],
        'gece': geceSatis,
        'viral': viralOldu,
        'fiyatDegisti': fiyatDegisti,
        'odulGunu': sonOdulGunu,
        'seri': odulSerisi,
        'kasa': [kasaZamani, kasaSayisi],
        'gunBasi': gunBasi,
        'sandik': [sandikGunu, sandikSayisi],
        'odenenSv': odenenSeviye,
        'sm': sadeMod,
        if (kurul.isNotEmpty) 'yk': kurul,
        if (yildiz > 0) 'yz': yildiz,
        if (kaliciXp > 0) 'kx': kaliciXp,
        'ai': acikIller.toList(),
        if (ulke != 'TR') 'ulke': ulke,
        if (yanSirketler.isNotEmpty) 'yan': {for (final e in yanSirketler.entries) e.key: ulkedeCalis(e.key, () => e.value.kaydet(simdi))},
        if (servet.isNotEmpty) 'servet': [for (final v in servet) v.toJson()],
        if (ilAciliyor.isNotEmpty) 'ia': {for (final e in ilAciliyor.entries) '${e.key}': e.value},
        'ce': canliEtkinlik,
        'ses': sesAcik,
        'banka': banka.toJson(),
        'borsa': borsa.toJson(),
        'piyasa': piyasa,
        'piyasaG': piyasaGecmisi,
        'urunP': {for (final e in urunPiyasalari.entries) e.key: e.value.toJson()},
        'olaylar': [for (final o in olaylar) if (!o.tip.kuresel) o.toJson()],
        'haberler': [for (final h in haberler.take(15)) h.toJson()],
        'merkez': [for (final h in merkez) h.toJson()],
        'basarim': kazanilan.toList(),
        'hedef': [for (final h in hedefler) h.toJson()],
        'kdv': [kdvHesaplanan, kdvIndirilecek, kdvDevreden],
        'od': [maasAyi, kiraAyi, _odenen?.kira ?? 0, _odenen?.maas ?? 0, _odenen?.depo ?? 0, 0, maasBorcu],
        'zarar': zararDevri,
        ..._stokKaydi(),
        ..._fabrikaKaydi(),
        ..._ikKaydi(),
        ..._ilKaydi(),
        ..._pazarKaydi(),
        ..._haberKaydi(),
        ..._ticaretKaydi(),
        ..._ihaleKaydi(),
        ..._disTicaretKaydi(),
        ..._gayrimenkulKaydi(),
        ..._pazarlamaKaydi(),
        ..._franchiseKaydi(),
        ..._ortaklikKaydi(),
        ..._eticaretKaydi(),
        ..._riskKaydi(),
        'mh': muhasebe.toJson(),
        if (gecikenMaas > 0) 'gm': gecikenMaas,
        if (hizBazi != null) 'hz': [hiz, hizBazi],
        'ek': [for (final h in ekstre) h.toJson()],
      });

  /// Eski sürümün kayıtlarında olmayan alanlar varsayılan değer alır.
  /// 3. sürümden önceki kayıtlardaki paralar yeni fiyatlara ölçeklenir.
  static (Oyun, DateTime) yukle(String veri) {
    final j = jsonDecode(veri) as Map<String, dynamic>;
    final eski = (j['surum'] ?? 0) < 3;
    final k = eski ? 30.0 : 1.0;
    double sayi(String a, [double v = 0]) => (j[a] as num?)?.toDouble() ?? v;
    final o = Oyun(
      sirketAdi: j['ad'],
      logo: j['logo'],
      para: sayi('para') * k,
      toplamSatis: sayi('satis') * k,
      subeler: [for (final s in j['subeler']) Sube.fromJson(s, k)],
    )
      ..aktif = j['aktif']
      ..ay = j['ay'] ?? 1
      ..aydaGecen = sayi('aydaGecen')
      ..gorevNo = (j['gorevSurum'] ?? 0) < 3 ? 0 : j['gorev']
      ..fiyatDegisti = j['fiyatDegisti'] ?? false
      ..sonOdulGunu = j['odulGunu']
      ..odulSerisi = j['seri'] ?? 0
      ..sesAcik = j['ses'] ?? true
      ..geceSatis = sayi('gece')
      ..viralOldu = j['viral'] ?? false
      ..zararDevri = sayi('zarar');
    o._sonGun = o.bugun;
    if (j['gm'] case final num gm) o.gecikenMaas = gm.toDouble();
    if (j['hz'] case [final num h, final int baz]) {
      o
        ..hiz = h.toDouble()
        ..hizBazi = baz;
    }
    if (j['ek'] case final List ek) {
      o.ekstre.addAll(ek.map(KasaHareketi.dene).nonNulls);
    }
    if (j['od'] case [final int ma, final int ka, final num kr, final num ms, final num dp, int _, final num borc]) {
      o
        ..maasAyi = ma
        ..kiraAyi = ka
        ..maasBorcu = borc.toDouble();
      if (ma == o.ay || ka == o.ay) {
        o._ayOzeti
          ..kira = kr.toDouble()
          ..maas = ms.toDouble()
          ..depo = dp.toDouble();
      }
    }
    // Eski kayıtlarda kasa, kaydın alındığı andan beri dolmuş sayılır.
    if (j['kasa'] case [final int z, final int n]) {
      o
        ..kasaZamani = z
        ..kasaSayisi = n;
    } else if (j['zaman'] case final int z) {
      o.kasaZamani = z;
    }
    o.gunBasi = [...?(j['gunBasi'] as List?)?.cast<num>()];
    if (j['sandik'] case [final int? g, final int n]) {
      o
        ..sandikGunu = g
        ..sandikSayisi = n;
    }
    if (j['sayac'] case [final int a, final int b, final int c, final int d]) {
      o
        ..siparisSayisi = a
        ..sevkSayisi = b
        ..reklamSayisi = c
        ..yatirimIslemi = d;
    }
    if (j['banka'] != null) o.banka = Banka.fromJson(j['banka']);
    if (j['borsa'] != null) o.borsa = Borsa.fromJson(j['borsa']);
    for (final d in j['depolar'] ?? const []) {
      o.depolar.add(Depo.fromJson(d));
    }
    for (final v in j['sevkiyatlar'] ?? const []) {
      o.sevkiyatlar.add(Sevkiyat.fromJson(v));
    }
    if (j['piyasa'] is Map) {
      for (final e in (j['piyasa'] as Map).entries) {
        if (o.piyasa.containsKey(e.key)) o.piyasa[e.key] = (e.value as num).toDouble();
      }
      for (final e in (j['piyasaG'] as Map? ?? const {}).entries) {
        if (o.piyasaGecmisi.containsKey(e.key)) o.piyasaGecmisi[e.key] = [for (final x in e.value) (x as num).toDouble()];
      }
    }
    for (final e in (j['urunP'] as Map? ?? const {}).entries) {
      try {
        o.urunPiyasalari[e.key as String] = UrunPiyasasi.fromJson(e.value as List);
      } catch (_) {
        // Bozuk kayıt: bu ürünün piyasası sıfırdan başlar.
      }
    }
    for (final x in j['olaylar'] ?? const []) {
      final ol = x is List ? Olay.dene(x) : null;
      if (ol != null) o.olaylar.add(ol);
    }
    for (final x in j['haberler'] ?? const []) {
      o.haberler.add(Haber(x[0], x[1], x[2]));
    }
    o.merkez
      ..clear()
      ..addAll(j['merkez'] == null ? [AyHesabi(o.ay)] : [for (final h in j['merkez']) AyHesabi.fromJson(h)]);
    o.kazanilan.addAll([for (final b in j['basarim'] ?? const []) b as String]);
    if (j['kdv'] case [final num a, final num b, final num c]) {
      o
        ..kdvHesaplanan = a.toDouble()
        ..kdvIndirilecek = b.toDouble()
        ..kdvDevreden = c.toDouble();
    }
    if (j['degerler'] != null) {
      o.degerGecmisi
        ..clear()
        ..addAll([for (final d in j['degerler']) (d as num).toDouble() * k]);
    }
    final sayac = <String, int>{};
    final adlar = <String, String>{};
    for (final s in o.subeler) {
      final n = sayac[s.meslekAdi] = (sayac[s.meslekAdi] ?? 0) + 1;
      if (s.zincir.isEmpty) {
        // Eski sürümde tabelada şirket adı yazıyordu; ilk meslek o adı alır.
        s.zincir = adlar.putIfAbsent(s.meslekAdi, () => adlar.isEmpty ? o.sirketAdi : '${o.sirketAdi} ${s.meslek.ad}');
      }
      if (s.no == 0) s.no = n;
      if (eski) {
        // Eski stok adetleri yeni ölçekte anlamsız; raf üçte bir dolu başlar.
        s.birimMaliyet = 0;
        s.stok = (s.kapasite * 0.35).roundToDouble();
        s.birimMaliyet = o.tahminiMaliyet(s);
      }
    }
    if (j['hedef'] != null) {
      o.hedefler
        ..clear()
        ..addAll([for (final h in j['hedef']) AylikHedef.fromJson(h)]);
    } else {
      o._hedefleriYenile();
    }
    o._stokYukle(j);
    o._fabrikaYukle(j);
    o._mekanikYukle();
    o._ikYukle(j);
    o._ilYukle(j);
    o._pazarYukle(j);
    o._haberYukle(j);
    o._ticaretYukle(j);
    o._ihaleYukle(j);
    o._disTicaretYukle(j);
    o._gayrimenkulYukle(j);
    o._franchiseYukle(j);
    o._ortaklikYukle(j);
    o._pazarlamaYukle(j);
    o._eticaretYukle(j);
    o._riskYukle(j);
    o.kurul.addAll({for (final e in (j['yk'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt()});
    o._muhasebeYukle(j);
    o.enYuksekDeger = max(o.deger, sayi('enYuksek') * k);
    // Seviye ödülü olmayan eski kayıtta geçmiş seviyeler toplu ödenmez.
    o.odenenSeviye = j['odenenSv'] ?? o.patronSeviyesi;
    o.sadeMod = j['sm'] ?? true;
    o.ulke = j['ulke'] ?? 'TR';
    for (final e in ((j['yan'] ?? {}) as Map).entries) {
      try {
        o.yanSirketler['${e.key}'] = ulkedeCalis('${e.key}', () => Oyun.yukle(e.value as String).$1..ulke = '${e.key}');
      } catch (_) {}
    }
    for (final v in (j['servet'] ?? const []) as List) {
      final x = ServetVarligi.fromJson(v);
      if (x != null) o.servet.add(x);
    }
    o.yildiz = j['yz'] ?? 0;
    o.kaliciXp = j['kx'] ?? 0;
    o.canliEtkinlik = j['ce'] ?? true;
    for (final e in ((j['ia'] ?? {}) as Map).entries) {
      o.ilAciliyor[int.parse(e.key as String)] = (e.value as num).toDouble();
    }
    o.acikIller
      ..addAll(List<int>.from(j['ai'] ?? const []))
      ..addAll(o.subeler.map((s) => s.plaka))
      ..addAll(o.depolar.map((d) => d.plaka));
    return (o, DateTime.fromMillisecondsSinceEpoch(j['zaman']));
  }
}

/// Süren bir çevrimdışı hesabın başlangıç durumu.
class _CevrimdisiHesap {
  final double sn;
  final bool asti;
  final double ciro, para, deger;
  final int ay, siparis;
  final (void Function(double)?, void Function(AySonu)?, void Function(Olay)?, void Function(Basarim)?) dinleyiciler;
  final hareket = NakitDefteri();
  double kalan;
  _CevrimdisiHesap(this.sn, this.asti, this.ciro, this.para, this.deger, this.ay, this.siparis, this.dinleyiciler) : kalan = sn;
}
