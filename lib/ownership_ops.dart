// G15: Ortaklık, oyun tarafı (Oyun sınıfının parçası). Sunucu kuralları supabase/ortaklik.sql, ağ lib/ownership.dart.
//
// * Şirket değeri: elde tutulan paylar özkaynak yöntemiyle (pay x hedefin sunucuda doğrulanmış değeri) EKLENİR,
//   dış ortakların kendi şirketimdeki payı ((1 - kendi payım) x doğrulanmış değerim) DÜŞÜLÜR. Sunucuya bildirilen
//   değer işletme değeridir (bu ikisi hariç), böylece hiçbir şirket iki kez sayılmaz.
// * Temettü: alınan temettü merkez gelir tablosunun "finans" kalemine (vergi matrahına girmez: iştirak kazancı) bir
//   kez yazılır (sonHareket); dağıtılan temettü gider değildir (kâr dağıtımı), yalnız ticaret hesabından çıkar.
//   Pay alım/satımı da özkaynak hareketidir: gelir tablosuna girmez, ticaret hesabı ve pay değeri değişir.
// * Ay kapanışında dış ortak varsa net kâr (finans hariç) temettü kuyruğuna yazılır; oran ve dağıtım sunucuda.
part of 'game.dart';

extension OrtaklikOps on Oyun {
  /// Kademeli açılış: büyük şirketlere (25 Mn en yüksek değer + 3 şube) ya da ortaklık ilişkisi olanlara görünür.
  bool get ortaklikAcik => !ortaklikYerel.bos || (enYuksekDeger >= ortAcilisDegeri && subeler.length >= ortAcilisSube);

  /// Sunucuyla eşitleme: ekran açık olmasa da 5 Mn üstü şirketler değerleme bildirir ve gelen teklifleri alır.
  bool get ortaklikEsitlensin => ortaklikAcik || enYuksekDeger >= ortHedefDegeri;

  /// Elde tutulan payların değeri (şirket değerine dahil).
  double get ortaklikVarligi => ortaklikYerel.paylarDegeri;

  /// Dış ortakların payı (şirket değerinden düşülür).
  double get disOrtakPayi => ortaklikYerel.disOrtakPayi;

  /// Kapanmış bir ayın şirket geneli net kârı (temettü/finans geliri hariç).
  double ortAyNeti(int ayNo) {
    var t = 0.0;
    for (final l in [...subeler.map((s) => s.hesaplar), merkez]) {
      for (final h in l) {
        if (h.ay == ayNo) t += h.net - h.finans;
      }
    }
    return t;
  }

  /// Sunucuya giden değerleme verisi: (işletme değeri, aylık ciro, aylık kâr (son 3 ay ort.), borç, şube, sektör).
  (double, double, double, double, int, int) get ortaklikBildirimi {
    final isletme = max(0.0, deger - ortaklikVarligi + disOrtakPayi);
    final aylar = [for (var i = 1; i <= 3; i++) if (ay - i >= 1) ay - i];
    final kar = aylar.isEmpty ? ortAyNeti(ay) : aylar.fold(0.0, (t, a) => t + ortAyNeti(a)) / aylar.length;
    final gecen = aylar.isEmpty ? ay : aylar.first;
    var ciro = 0.0;
    for (final l in [...subeler.map((s) => s.hesaplar), merkez]) {
      for (final h in l) {
        if (h.ay == gecen) ciro += h.gelir;
      }
    }
    final sektor = {for (final s in subeler) s.meslekAdi}.length + (fabrikalar.isEmpty ? 0 : 1) + (gayrimenkul.mulkler.isEmpty ? 0 : 1);
    return (
      isletme.roundToDouble(),
      max(0.0, ciro).roundToDouble(),
      kar.roundToDouble(),
      (banka.toplamBorc + ticariBorcToplam).roundToDouble(),
      subeler.length,
      sektor,
    );
  }

  /// Pay teklifi verilebilir mi; değilse neden (sunucu ayrıca doğrular).
  String? ortaklikAlimEngeli(OrtSirket s, int adet, double fiyat) {
    if (enYuksekDeger < ortAlimDegeri) return 'Pay almak için şirket değerin en az ${tl(ortAlimDegeri)} olmalı.';
    if (!s.uygun) return s.deger < ortHedefDegeri ? ortHataMesaji('hedef_kucuk') : ortHataMesaji('hedef_yeni');
    if (adet < 1 || adet > s.toplamAdet) return ortHataMesaji('adet_gecersiz');
    final (alt, ust) = ortFiyatBandi(s.adil);
    if (fiyat < alt || fiyat > ust) return 'Fiyat ${tl(alt)} - ${tl(ust)} arasında olmalı (hisse başı).';
    final gerek = adet * fiyat - ticaretYerel.bakiye;
    if (gerek > 0 && para < gerek) return 'Teklif tutarı için kasada ${tl(gerek)} gerekiyor.';
    return null;
  }

  /// Halka arz için engel (sunucu ayrıca doğrular).
  String? get halkaArzEngeli {
    final y = ortaklikYerel;
    if (y.halkaAcik) return 'Şirketin zaten borsada.';
    if (enYuksekDeger < ortArzDegeri) return 'Halka arz için şirket değeri en az ${tl(ortArzDegeri)} olmalı.';
    if (subeler.length < ortArzSube) return 'Halka arz için en az $ortArzSube şube gerekir.';
    if (y.temettuBorcu > 0) return ortHataMesaji('temettu_borcu');
    return null;
  }

  /// Holdingin sektör kırılımı: kendi şubelerinin meslekleri + bağlı ortaklık/iştiraklerin değeri (tek merkez).
  Map<String, double> get holdingDagilimi {
    final m = <String, double>{};
    for (final s in subeler) {
      m[s.meslekAdi] = (m[s.meslekAdi] ?? 0) + s.yatirim + s.stok * s.birimMaliyet;
    }
    if (fabrikalar.isNotEmpty) m['Fabrikalar'] = fabrikaYatirimi + fabrikaStokDegeri;
    final gm = gayrimenkulDegeri;
    if (gm > 0) m['Gayrimenkul'] = gm;
    for (final p in ortaklikYerel.paylar.values) {
      final k = '${ortaklikTuru(p.pay)}: ${p.ad}';
      m[k] = (m[k] ?? 0) + p.payDegeri;
    }
    return m;
  }

  /// Sunucu durumunu işler: payları ve kendi hisse yapımı günceller; yeni olayları (temettü, satış, teklif) bir kez işler.
  void ortaklikDurumIsle(OrtaklikDurumu d) {
    final y = ortaklikYerel;
    ticaretYerel.bakiye = d.bakiye;
    final ben = d.sirketim?.id ?? '';
    final s = d.sirketim;
    if (s != null) {
      y
        ..kendiPay = s.kurucuPay.clamp(0.0, 1.0)
        ..kendiDeger = s.deger
        ..toplamAdet = s.toplamAdet
        ..temettuOrani = s.temettuOrani.clamp(0.0, ortEnCokTemettu)
        ..temettuBorcu = s.temettuBorcu
        ..halkaAcik = s.halkaAcik
        ..kontrolAd = s.kontrol.isNotEmpty && s.kontrol != ben ? s.kontrolAd : ''
        ..holdingAd = s.holding.isNotEmpty ? s.holdingAd : '';
    }
    y.paylar.clear();
    for (final p in d.paylarim) {
      if (p.benimAdet > 0 && y.paylar.length < OrtaklikYerel.enFazlaPay) y.paylar[p.id] = OrtPayi.sirketten(p, ben);
    }
    y.bekleyenTeklif = d.yanitBekleyen;
    for (final h in [...d.hareketler]..sort((a, b) => a.id.compareTo(b.id))) {
      if (h.id <= y.sonHareket) continue;
      y.sonHareket = h.id;
      _ortaklikOlayi(h, h.sirket == ben);
    }
    _bildir();
  }

  void _ortaklikOlayi(OrtHareket h, bool benimSirketim) {
    final y = ortaklikYerel;
    final pay = y.toplamAdet > 0 ? h.adet / (benimSirketim ? y.toplamAdet : (y.paylar[h.sirket]?.toplam ?? ortHisseAdedi)) : 0.0;
    switch (h.tur) {
      case 'temettu' || 'zorunlu_temettu':
        if (!(h.tutar > 0)) return;
        if (h.gelen) {
          // Tek yer: temettü geliri merkezin finans kalemine (iştirak kazancı, vergi matrahına girmez).
          merkez.last.finans += h.tutar;
          y.temettuGeliri += h.tutar;
          _haber('💰', '${h.sirketAd} ortaklığından ${tl(h.tutar)} temettü geldi.');
        } else {
          y.dagitilan += h.tutar;
          if (h.tur == 'zorunlu_temettu') _haber('⚖️', 'Uzun süre temettü bildirilmediği için ${h.karsiAd} ortağına ${tl(h.tutar)} zorunlu temettü ödendi.');
        }
      case 'pay_satis' || 'borsa':
        if (h.gelen) {
          y.alimGideri += h.tutar;
          _haber('🤝', '${h.sirketAd} şirketinden ${h.adet} hisse aldın (${tl(h.tutar)}).');
        } else {
          y.satisGeliri += h.tutar;
          _haber('🤝', '${h.karsiAd}, ${h.sirketAd} şirketinden ${h.adet} hisseni ${tl(h.tutar)} karşılığında aldı.');
        }
      case 'teklif' when h.gelen:
        _haber('📩', h.tutar > 0
            ? '${h.karsiAd}, ${h.sirketAd} şirketinden %${(pay * 100).toStringAsFixed(1)} pay için ${tl(h.tutar)} teklif etti. Finans > Ortaklık.'
            : '${h.karsiAd} şirketinle birleşme önerdi. Finans > Ortaklık.');
      case 'karsi' when h.gelen:
        _haber('📩', '${h.karsiAd} teklifine ${tl(h.tutar)} karşı teklif verdi.');
      case 'ret' when h.gelen:
        _haber('✖️', '${h.karsiAd}, ${h.sirketAd} teklifini reddetti; emanet ticaret hesabına döndü.');
      case 'sure' when h.gelen:
        _haber('⌛', '${h.sirketAd} teklifinin süresi doldu; emanet ticaret hesabına döndü.');
      case 'kontrol' when h.gelen && benimSirketim:
        _haber('🏛️', 'Şirketinin çoğunluk payı ${h.karsiAd} şirketine geçti; artık onun bağlı ortaklığısın. Oyununu sen yönetmeye devam edersin.');
      case 'kontrol' when h.gelen:
        _haber('🏛️', '${h.sirketAd} artık bağlı ortaklığın (çoğunluk sende).');
      case 'birlesme':
        _haber('🔗', h.gelen ? '${h.sirketAd} birleşmesi tamamlandı: ${h.adet} hisse hesabına geçti.' : '${h.sirketAd} birleşmesi tamamlandı.');
      case 'holding' when h.gelen:
        _haber('🏢', h.adet > 0 ? 'Şirketin ${h.karsiAd} holdingine bağlandı.' : 'Şirketin ${h.karsiAd} holdinginden çıkarıldı.');
      case 'oran' when h.gelen:
        _haber('📊', '${h.karsiAd} temettü oranını %${(h.fiyat * 100).round()} yaptı.');
      case 'kapandi' when h.gelen:
        _haber('📉', '${h.sirketAd} sıfırlandı; o şirketteki hisselerin sona erdi.');
      default:
        break;
    }
  }

  /// Ay kapanırken: dış ortak varsa bu ayın net kârı (finans hariç) temettü kuyruğuna.
  void _ortaklikAyi() {
    final y = ortaklikYerel;
    if (!y.disOrtakVar) return;
    y.bildirimEkle(OrtTemettuBildirimi(OrtaklikServisi.yeniAnahtar(), ay, ortAyNeti(ay).roundToDouble()));
  }

  // --- Kayıt ---

  Map<String, dynamic> _ortaklikKaydi() => ortaklikYerel.bos ? const {} : {'ok': ortaklikYerel.toJson()};

  void _ortaklikYukle(Map<String, dynamic> j) => ortaklikYerel.yukle(j['ok']);
}
