// G13: İthalat ve ihracat, oyun tarafı (Oyun sınıfının parçası).
//
// * İthal mal gelince depo/fabrika stoğuna girer (G02/G03; yer yoksa toptancıya satılır, mal kaybolmaz); ihracat malı
//   fabrika/depo stoğundan düşer (ticaretMalAyir). Yolda olan mal şirket değerine dahildir (disTicaretDegeri), bu yüzden
//   sipariş verince değer ani düşmez.
// * Gelir/gider tek yerden: ihracat geliri merkez.last (AyHesabi) gelirine, maliyeti (mal + nakliye + belge) SMM'ye yazılır;
//   ithalat maliyeti stok birim maliyetine girer ve mal satılınca SMM olur. Ödeme yetmezse sevkiyat gümrükte bekler, para
//   negatife düşmez. İthalat KDV'si indirilecek KDV'ye, ihracat KDV'siz.
// * Kur: oyunun reel dolar endeksi (kiymetliOrani; G08 "döviz kuru" olayı fon fiyatını fırlatır) x ülke parası dalgası.
// * G04 atölyesinin kendi ihracat siparişleri (jobs_ops4) AYRI kalır: onlar atölyenin yarı mamulünü kullanır, bu sistem yalnız
//   fabrika/depo stoğunu; aynı mal iki yerde sayılmaz. Dolar kuru her ikisinde de tek kaynaktan (fon) gelir.
part of 'game.dart';

/// Uluslararası ticaretin açıldığı en yüksek şirket değeri (Toptancı aşamasına doğru); ayrıca depo ya da fabrika gerekir.
const disTicaretAcilisDegeri = 12000000.0;

/// İthalat teklifi/ön izleme: maliyet dökümü ve sürecin tahmini.
class DisTeklif {
  final Ulke ulke;
  final String mal;
  final double miktar, birimTaban, kur, nakliye, malBedeli;
  final int konteyner, sure;
  final Tasima mod;

  /// Tahmini toplam maliyet (ithalat) ya da tahmini gelir (ihracat) ve siparişte ödenen.
  final double tutar, pesin, yerliFiyat;
  final IthalatMaliyeti? maliyet;
  final String? sorun;
  const DisTeklif(this.ulke, this.mal, this.miktar, this.mod, this.konteyner, this.sure, this.birimTaban, this.kur, this.malBedeli, this.nakliye, this.tutar, this.pesin, this.yerliFiyat, this.maliyet,
      this.sorun);
}

extension DisTicaretOps on Oyun {
  /// Kademeli açılış: depo ya da fabrikası olan ve [disTicaretAcilisDegeri]ne ulaşmış oyuncuya görünür; işi olana hep açık.
  bool get disTicaretAcik {
    final d = disTicaret;
    if (d.sevkiyatlar.isNotEmpty || d.sozlesmeler.isNotEmpty || d.gecmis.isNotEmpty) return true;
    return enYuksekDeger >= disTicaretAcilisDegeri && (fabrikalar.isNotEmpty || depolar.isNotEmpty);
  }

  /// Yoldaki mallar: ithalatta şimdiye kadar ödenen, ihracatta malın maliyeti + ödenen nakliye (satış gelince gelire döner).
  double get disTicaretDegeri {
    var t = 0.0;
    for (final s in disTicaret.sevkiyatlar) {
      t += s.ithalat ? s.odenen : s.miktar * s.birimMaliyet + s.odenen;
    }
    return t;
  }

  // --- Piyasa ---

  /// Oyunun reel dolar endeksi (enflasyondan arındırılmış; G08 kur şokunda artar).
  double get disKurOrani => kiymetliOrani(meslekBul('Döviz bürosu'));

  /// Bir ülkenin parasının güncel çarpanı (TL maliyet = birim taban x bu).
  double disKur(Ulke u, [int? gun]) => kurCarpani(u, gun ?? bugun, disKurOrani);

  /// Ülke parasının TL karşılığı (gösterim): dolar kuru x ülke dalgası.
  double ulkeParasiTl(Ulke u) => dolarKuru() * ulkeKuru(u, bugun);

  /// Malın yerli nötr piyasa fiyatı: ara malda sektör taban fiyatı x enflasyon, ürün malında G01 piyasası.
  double disTaban(String mal) {
    final a = araMal(mal);
    return a != null ? a.fiyat * endeks : malDegeri(mal, 34);
  }

  /// Mal/ülke için bugünkü ithalat birim bedeli (TL, güncel kurla).
  double ithalatBirimFiyati(Ulke u, String mal) => ithalatBirimTaban(u, mal, bugun, disTaban(mal)) * disKur(u);

  /// Ülkenin bu mala bugün ödeyeceği ihracat birim fiyatı (TL, güncel kurla); talep yoksa null.
  double? ihracatBirimFiyati(Ulke u, String mal) {
    final t = ihracatBirimTaban(u, mal, bugun, disTaban(mal));
    return t == null ? null : t * disKur(u);
  }

  int get disPencere => bugun ~/ dtPencereGunu;

  // --- Yerler ---

  /// İthal malın konabileceği fabrika/depolar (tüm illerde).
  List<TicaretHedefi> disHedefleri(String mal) {
    final iller = <int>{for (final f in fabrikalar) f.plaka, for (final d in depolar) d.plaka};
    final l = <TicaretHedefi>[];
    for (final p in iller) {
      l.addAll(ticaretHedefleri(mal, p));
    }
    return l;
  }

  /// Akıllı varsayılan hedef: yeri yetenler arasında nakliyesi en ucuz (liman/lojistik avantajlı) olan.
  TicaretHedefi? disVarsayilanHedef(String mal, double miktar, Tasima mod) {
    TicaretHedefi? en;
    var enMaliyet = double.infinity;
    for (final h in disHedefleri(mal)) {
      if (h.bosYer < miktar) continue;
      final c = ilLojistikCarpani(ilBul(h.plaka).veri, mod) + (h.kullanir ? 0 : 0.01);
      if (c < enMaliyet) {
        enMaliyet = c;
        en = h;
      }
    }
    return en;
  }

  double _disNakliye(Ulke u, String mal, double miktar, Tasima mod, int plaka) =>
      konteynerSayisi(mal, miktar, mod) * konteynerUcreti(mod, u.mesafe, endeks) * ilLojistikCarpani(ilBul(plaka).veri, mod);

  // --- İthalat ---

  /// İthalat ön izlemesi (para çıkmaz). [plaka]: malın gideceği il.
  DisTeklif ithalatTeklifi(Ulke u, String mal, double miktar, Tasima mod, int plaka, {bool kilit = false}) {
    miktar = miktar.floorToDouble();
    final n = miktar < 1 ? 0 : konteynerSayisi(mal, miktar, mod);
    final taban = ithalatBirimTaban(u, mal, bugun, disTaban(mal));
    final k = disKur(u);
    final nakliye = miktar < 1 ? 0.0 : _disNakliye(u, mal, miktar, mod, plaka);
    final bedel = miktar * taban * k;
    final m = ithalatMaliyeti(ulke: u, mal: mal, miktar: miktar, malBedeli: bedel, nakliye: nakliye, endeks: endeks, kilit: kilit);
    String? sorun;
    if (!disTicaretMaliMi(mal)) {
      sorun = 'Bu mal uluslararası ticarete açık değil.';
    } else if (!u.yol(mod)) {
      sorun = '${u.ad} için ${tasimaTipleri[mod]!.ad.toLowerCase()} yok.';
    } else if (miktar < 1) {
      sorun = 'Miktar en az 1 olmalı.';
    } else if (n > 10) {
      sorun = 'Tek siparişte en çok 10 ${tasimaTipleri[mod]!.birim}.';
    }
    final pesin = pesinOrani * bedel + nakliye + m.prim;
    return DisTeklif(u, mal, miktar, mod, n, miktar < 1 ? 0 : tasimaSuresi(mod, u.mesafe, ilBul(plaka).veri), taban, k, bedel, nakliye, m.toplam, pesin, malDegeri(mal, plaka), m, sorun);
  }

  /// İthalat siparişi: peşinat + nakliye kasadan düşer, mal yola çıkar. Hata varsa nedeni (null: tamam).
  String? ithalatSiparisVer(Ulke u, String mal, double miktar, Tasima mod, String yer, {bool kilit = false}) => _yazarak(() => _kalemle('distic', () {
    final d = disTicaret;
    miktar = miktar.floorToDouble();
    final hedef = disHedefleri(mal).where((h) => h.yer == yer).firstOrNull;
    if (hedef == null) return 'Hedef depo/fabrika bulunamadı.';
    final t = ithalatTeklifi(u, mal, miktar, mod, hedef.plaka, kilit: kilit);
    if (t.sorun != null) return t.sorun;
    if (d.sevkiyatlar.length >= DisTicaretDurumu.enFazlaSevkiyat) return 'Yolda çok fazla sevkiyatın var.';
    if (hedef.bosYer < miktar) return 'Hedefte yer yok (boş: ${hedef.bosYer.floor()}).';
    if (para + 1e-6 < t.pesin) return 'Peşinat ve nakliye için ${tl(t.pesin)} gerekli.';
    final id = ++d.sayac;
    final gecikme = gecikmeGunu(id, u, mod, ihaleDurumu.itibar);
    final varis = bugun + t.sure + gecikme;
    para -= t.pesin;
    d.sevkiyatlar.add(DisSevkiyat(id, true, u.id, mal, miktar, t.konteyner, mod, bugun, hedef.plaka, t.birimTaban, t.kur, kilit, yer, -1, 0, bugun + t.sure, varis, t.pesin));
    _haber('🚢', '${u.ad}\'dan ${malAdi(mal).toLowerCase()} siparişi verildi (${t.konteyner} ${tasimaTipleri[mod]!.birim}, tahmini ${t.sure} dk).');
    _bildir();
    return null;
  }));

  // --- İhracat ---

  /// Bu mal için ihracata hazır stok (fabrika ve depo).
  List<TicaretKaynagi> disKaynaklari(String mal) => ticaretKaynaklari(mal: mal);

  /// İhracat ön izlemesi: tahmini gelir, maliyet (mal + nakliye + belge) ve süre. [sozlesme]: sözleşmeli ihracat.
  DisTeklif ihracatTeklifi(Ulke u, String mal, double miktar, Tasima mod, TicaretKaynagi kaynak, {int sozlesme = -1}) {
    miktar = miktar.floorToDouble();
    final n = miktar < 1 ? 0 : konteynerSayisi(mal, miktar, mod);
    final sz = sozlesme < 0 ? null : disTicaret.sozlesmeler.where((c) => c.id == sozlesme).firstOrNull;
    final taban = sz?.birimTaban ?? ihracatBirimTaban(u, mal, bugun, disTaban(mal)) ?? 0;
    final k = disKur(u);
    final nakliye = miktar < 1 ? 0.0 : _disNakliye(u, mal, miktar, mod, kaynak.plaka);
    final belge = beyanUcreti(false, endeks);
    final gelir = miktar * taban * k;
    final masraf = nakliye + belge;
    String? sorun;
    if (!disTicaretMaliMi(mal)) {
      sorun = 'Bu mal uluslararası ticarete açık değil.';
    } else if (ihracatFaktoru(u, mal) == null) {
      sorun = '${u.ad} bu ürüne talep göstermiyor.';
    } else if (!u.yol(mod)) {
      sorun = '${u.ad} için ${tasimaTipleri[mod]!.ad.toLowerCase()} yok.';
    } else if (miktar < 1) {
      sorun = 'Miktar en az 1 olmalı.';
    } else if (miktar > kaynak.miktar) {
      sorun = 'Stokta yalnız ${kaynak.miktar.floor()} var.';
    } else if (n > 10) {
      sorun = 'Tek sevkiyatta en çok 10 ${tasimaTipleri[mod]!.birim}.';
    } else if (sz == null && miktar > disTicaret.kalanTalep(u, mal, disPencere)) {
      sorun = '${u.ad} bu pencerede en çok ${disTicaret.kalanTalep(u, mal, disPencere).floor()} daha alır.';
    } else if (sz != null && (sz.ulke != u.id || sz.mal != mal)) {
      sorun = 'Sözleşme başka ülke/ürün için.';
    } else if (sz != null && miktar > sz.kalan + 1e-6) {
      sorun = 'Sözleşmede kalan ${sz.kalan.floor()}.';
    }
    return DisTeklif(u, mal, miktar, mod, n, miktar < 1 ? 0 : tasimaSuresi(mod, u.mesafe, ilBul(kaynak.plaka).veri), taban, k, gelir, nakliye, gelir - miktar * kaynak.birimMaliyet - masraf, masraf, malDegeri(mal, kaynak.plaka), null,
        sorun);
  }

  /// İhracat sevkiyatı: mal stoktan düşer, nakliye + belge ödenir; bedel gelişte güncel kurla tahsil edilir.
  String? ihracatSevkEt(Ulke u, String mal, double miktar, Tasima mod, TicaretKaynagi kaynak, {int sozlesme = -1}) => _kalemle('distic', () {
    final d = disTicaret;
    miktar = miktar.floorToDouble();
    final t = ihracatTeklifi(u, mal, miktar, mod, kaynak, sozlesme: sozlesme);
    if (t.sorun != null) return t.sorun;
    if (d.sevkiyatlar.length >= DisTicaretDurumu.enFazlaSevkiyat) return 'Yolda çok fazla sevkiyatın var.';
    if (para + 1e-6 < t.pesin) return 'Nakliye ve belge için ${tl(t.pesin)} gerekli.';
    final ayr = ticaretMalAyir(kaynak.yer, mal, kaynak.kalite, miktar);
    if (ayr == null) return 'Mal stoktan ayrılamadı.';
    final adet = ayr.$1;
    para -= t.pesin;
    final id = ++d.sayac;
    final gecikme = gecikmeGunu(id, u, mod, ihaleDurumu.itibar);
    if (sozlesme >= 0) {
      d.sozlesmeler.firstWhere((c) => c.id == sozlesme).kalan -= adet;
    } else {
      d.talepEkle(u.id, mal, disPencere, adet);
    }
    d.sevkiyatlar.add(DisSevkiyat(id, false, u.id, mal, adet, t.konteyner, mod, bugun, kaynak.plaka, t.birimTaban, t.kur, false, null, sozlesme, ayr.$2, bugun + t.sure, bugun + t.sure + gecikme, t.pesin));
    _haber('📦', '${malAdi(mal)} ihracatı yola çıktı: ${u.ad}, ${t.konteyner} ${tasimaTipleri[mod]!.birim}, tahmini ${t.sure} dk.');
    _bildir();
    return null;
  });

  // --- İhracat sözleşmeleri ---

  /// İtibara göre sözleşme fiyatına ±%6'ya kadar katkı.
  double _disItibarPrimi() => 1 + 0.06 * (ihaleDurumu.itibar - 50) / 50;

  /// Sözleşmenin bugünkü kur=1 birim fiyatı (kabulde kilitlenir): ülke talep fiyatı x sözleşme primi x itibar.
  double ihracatSozlesmeFiyati(IhracatTeklifi t) =>
      (ihracatBirimTaban(ulkeBul(t.ulke), t.mal, bugun, disTaban(t.mal)) ?? 0) * t.prim * _disItibarPrimi();

  String? ihracatSozlesmeKabul(int id) {
    final d = disTicaret;
    final t = ihracatTeklifBul(id);
    if (t == null || !acikIhracatTeklifleri(bugun).any((x) => x.id == id)) return 'Bu teklif artık açık değil.';
    if (d.kabul.contains(id)) return 'Bu teklifi zaten aldın.';
    if (d.sozlesmeler.length >= DisTicaretDurumu.enFazlaSozlesme) return 'En çok ${DisTicaretDurumu.enFazlaSozlesme} ihracat sözleşmesi yürütebilirsin.';
    if (ihaleDurumu.itibar < 20) return 'İtibarın düşük: sözleşme yapamazsın.';
    final fiyat = ihracatSozlesmeFiyati(t);
    if (fiyat <= 0) return 'Teklif şu an değerlendirilemiyor.';
    d.kabul.add(id);
    d.sozlesmeler.add(DisSozlesme(id, t.ulke, t.mal, t.miktar, fiyat, bugun, bugun + t.sure));
    _haber('📝', '${ulkeBul(t.ulke).ad} ile ${malAdi(t.mal).toLowerCase()} ihracat sözleşmesi imzalandı (${t.sure} dk içinde).');
    _bildir();
    return null;
  }

  // --- Günlük akış ---

  /// Her oyun günü: gelen sevkiyatları işler, sözleşme sürelerini kontrol eder. Çevrimdışı ilerleme de buradan geçer.
  void _disTicaretGunu() {
    final d = disTicaret;
    if (d.bos) return;
    for (final s in [...d.sevkiyatlar]) {
      if (bugun < s.varis) continue;
      if (s.ithalat) {
        _ithalatGeldi(s);
      } else {
        _ihracatGeldi(s);
      }
    }
    for (final c in [...d.sozlesmeler]) {
      final yolda = d.sevkiyatlar.any((s) => !s.ithalat && s.sozlesme == c.id);
      if (c.kalan <= 1e-6 && !yolda) {
        d.sozlesmeler.remove(c);
        ihaleDurumu.itibarDegis(3);
        banka.krediNotu = min(1900, banka.krediNotu + 5);
        _haber('✅', '${ulkeBul(c.ulke).ad} ihracat sözleşmesi tamamlandı: ${tl(c.gelir)} tahsil edildi, itibar arttı.');
      } else if (c.kalan > 1e-6 && bugun > c.termin) {
        d.sozlesmeler.remove(c);
        final ceza = 0.06 * c.kalan * c.birimTaban * disKur(ulkeBul(c.ulke));
        final odenen = _ihaleGider(ceza);
        ihaleDurumu.itibarDegis(-6 - (ceza <= 0 ? 0 : 3 * (1 - odenen / ceza)));
        _haber('⚠️', '${ulkeBul(c.ulke).ad} ihracat sözleşmesi süresinde tamamlanamadı: ${tl(odenen)} ceza, itibar düştü.');
      }
    }
    if (d.kabul.length > 8) {
      d.kabul.removeWhere((id) {
        final t = ihracatTeklifBul(id);
        return t == null || (t.pencere < disPencere - 1 && !d.sozlesmeler.any((c) => c.id == id));
      });
    }
  }

  void _ithalatGeldi(DisSevkiyat s) => _kalemle('distic', () {
    final d = disTicaret;
    final u = s.ulkeBilgisi;
    // Peşin kısım sipariş kuruyla ödenmişti; kalan bedel gelişte güncel kurla (kur sabitlemede sipariş kuruyla) ödenir.
    final kKalan = s.kilit ? s.kilitKur : disKur(u);
    final pesinMal = pesinOrani * s.miktar * s.birimTaban * s.kilitKur;
    final prim = s.kilit ? s.miktar * s.birimTaban * s.kilitKur * kurSabitlemePrimi : 0.0;
    final nakliye = max(0.0, s.odenen - pesinMal - prim);
    final kalanMal = (1 - pesinOrani) * s.miktar * s.birimTaban * kKalan;
    final bedel = pesinMal + kalanMal;
    final m = ithalatMaliyeti(ulke: u, mal: s.mal, miktar: s.miktar, malBedeli: bedel, nakliye: nakliye, endeks: endeks, kilit: s.kilit, demuraj: s.demuraj);
    final vadeli = kalanMal + m.gumruk + m.beyan + m.kdv + s.demuraj;
    if (para + 1e-6 < vadeli) {
      if (!s.bekliyor) _haber('🛃', '${malAdi(s.mal)} gümrüğe geldi; gümrük ve bakiye için ${tl(vadeli)} gerekli. Bekleme gideri işliyor.');
      s.bekliyor = true;
      s.demuraj = min(bedel * 0.2, s.demuraj + s.konteyner * 0.02 * konteynerUcreti(s.mod, u.mesafe, endeks));
      return;
    }
    para -= vadeli;
    kdvIndirilecek += m.kdv;
    final maliyet = m.toplam;
    final birim = s.miktar <= 0 ? 0.0 : maliyet / s.miktar;
    ticaretMalKoy(s.yer, s.mal, 1, s.il, s.miktar, birim);
    d.sevkiyatlar.remove(s);
    d.kayitEkle(DisKayit(true, s.ulke, s.mal, s.miktar, maliyet, s.miktar * malDegeri(s.mal, s.il) - maliyet, bugun));
    final gecikti = s.varis > s.tahmin;
    _haber('🚚', '${malAdi(s.mal)} ithalatı ulaştı${gecikti ? ' (${s.varis - s.tahmin} dk gecikmeli)' : ''}: ${s.miktar.floor()} ${malBirimi(s.mal)}, birim maliyet ${tl(birim)}.');
  });

  void _ihracatGeldi(DisSevkiyat s) => _kalemle('distic', () {
    final d = disTicaret;
    final u = s.ulkeBilgisi;
    var gelir = s.miktar * s.birimTaban * disKur(u);
    var gecikti = 0;
    DisSozlesme? sz;
    if (s.sozlesme >= 0) {
      sz = d.sozlesmeler.where((c) => c.id == s.sozlesme).firstOrNull;
      if (sz != null) gecikti = max(0, bugun - sz.termin);
      // Sözleşme süresi dolup kapandıysa da yoldaki mal gelir; gecikme indirimi yine uygulanır (termin kayıtlı değilse varis-tahmin).
      if (sz == null) gecikti = max(0, s.varis - s.tahmin);
      gelir *= 1 - min(0.3, 0.03 * gecikti);
    }
    para += gelir;
    merkez.last
      ..gelir += gelir
      ..smm += s.miktar * s.birimMaliyet + s.odenen;
    toplamSatis += gelir;
    if (sz != null) {
      sz.gelir += gelir;
      if (gecikti > 0) ihaleDurumu.itibarDegis(-4);
    }
    d.sevkiyatlar.remove(s);
    final net = gelir - s.miktar * s.birimMaliyet - s.odenen;
    d.kayitEkle(DisKayit(false, s.ulke, s.mal, s.miktar, gelir, net, bugun));
    _haber('🌍', '${malAdi(s.mal)} ihracatı ${u.ad}\'a ulaştı: ${tl(gelir)} tahsil edildi (${net >= 0 ? 'kâr' : 'zarar'} ${tl(net.abs())}).');
  });

  // --- Kayıt ---

  Map<String, dynamic> _disTicaretKaydi() => disTicaret.bos ? const {} : {'dt': disTicaret.toJson()};

  void _disTicaretYukle(Map<String, dynamic> j) => disTicaret.yukle(j['dt']);
}
