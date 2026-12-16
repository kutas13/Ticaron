// Her gün geri döndüren sistemler: dolan kasa, günlük görevler, sandık ve patron seviyesi.
part of 'game.dart';

/// Birinci seviye bir dükkanın kasaya bir saatte biriktirdiği para.
const kasaSaatlik = 15000.0;

/// Kasa bu kadar saatte dolar; sonrası birikmez.
const kasaDolmaSaati = 8;

const unvanlar = ['Çırak', 'Esnaf', 'Tüccar', 'İş İnsanı', 'Patron', 'Sanayici', 'Holding Sahibi', 'Ticaron Efsanesi'];

class GunlukGorev {
  final String ikon, ad;
  final double durum, hedef;
  const GunlukGorev(this.ikon, this.ad, this.durum, this.hedef);
  bool get tamam => durum >= hedef;
}

extension GunlukSistem on Oyun {
  // --- Kasa ---

  /// Saatlik kasa kazancı: her dükkan seviyesiyle birlikte daha çok biriktirir.
  double get kasaHizi => subeler.fold(0.0, (t, s) => t + kasaSaatlik * (1 + 0.5 * (s.seviye - 1))) * endeks;

  double get kasaSiniri => kasaHizi * kasaDolmaSaati;

  /// Kasanın doluluk oranı (0–1).
  double kasaDoluluk(DateTime simdi) =>
      ((simdi.millisecondsSinceEpoch - kasaZamani) / (kasaDolmaSaati * 3600000)).clamp(0.0, 1.0);

  double kasaBirikimi(DateTime simdi) => sadeMod ? 0 : (kasaSiniri * kasaDoluluk(simdi) / 100).floorToDouble() * 100;

  /// Kasanın tamamen dolmasına kalan süre.
  Duration kasaKalan(DateTime simdi) =>
      Duration(milliseconds: ((1 - kasaDoluluk(simdi)) * kasaDolmaSaati * 3600000).round());

  /// Biriken parayı alır. Birkaç dakikalık birikim yoksa 0 döner.
  double kasaTopla(DateTime simdi) => _kalemle('odul', () {
    final tutar = kasaBirikimi(simdi);
    if (tutar < 1000) return 0.0;
    gunuYenile(simdi);
    para += tutar;
    kasaZamani = simdi.millisecondsSinceEpoch;
    kasaSayisi++;
    _bildir();
    return tutar;
  });

  // --- Günlük görevler ve sandık ---

  int get _toplamSeviye => subeler.fold<int>(0, (t, s) => t + s.seviye);

  /// Yeni güne girildiyse görev sayaçlarını sıfırdan başlatır.
  void gunuYenile(DateTime simdi) {
    final gun = _gunNo(simdi);
    if (gunBasi.length == 5 && gunBasi[0] == gun) return;
    // Satış hedefi: yaklaşık beş dakikalık satış.
    final bes = subeler.fold(0.0, (t, s) => t + satisHizi(s) * netFiyat(s) * 300);
    gunBasi = [gun, siparisSayisi, sadeMod ? _toplamSeviye : kasaSayisi, toplamSatis, max(2.0, (bes / 10000).roundToDouble()) * 10000];
  }

  List<GunlukGorev> gunlukGorevler(DateTime simdi) {
    gunuYenile(simdi);
    return [
      GunlukGorev('📦', 'Rafa 2 kez mal al', (siparisSayisi - gunBasi[1]).toDouble(), 2),
      if (sadeMod)
        GunlukGorev('⬆️', 'Bir işletmeni yükselt', (_toplamSeviye - gunBasi[2]).toDouble(), 1)
      else
        GunlukGorev('💰', 'Kasayı 2 kez topla', (kasaSayisi - gunBasi[2]).toDouble(), 2),
      GunlukGorev('🛒', '${_kisaPara(gunBasi[4].toDouble())} satış yap', toplamSatis - gunBasi[3], gunBasi[4].toDouble()),
    ];
  }

  bool sandikAlindi(DateTime simdi) => sandikGunu == _gunNo(simdi);

  bool sandikHazir(DateTime simdi) => !sandikAlindi(simdi) && gunlukGorevler(simdi).every((g) => g.tamam);

  double get sandikOdulu => _bin((30000 + 10000 * (subeler.length - 1)) * endeks);

  double sandikAc(DateTime simdi) => _kalemle('odul', () {
    if (!sandikHazir(simdi)) return 0.0;
    final odul = sandikOdulu;
    para += odul;
    sandikGunu = _gunNo(simdi);
    sandikSayisi++;
    _bildir();
    return odul;
  });

  // --- Patron seviyesi ---

  /// Deneyim puanı yapılan işlerden hesaplanır; ayrıca saklanmaz.
  int get xp {
    final ham = _hamXp, baz = hizBazi;
    return hiz == 1 || baz == null ? ham : ham + (max(0, ham - baz) * (hiz - 1)).floor();
  }

  /// Oyuncuya özel hız (sunucudaki profiles.hiz). Yalnız bundan sonra kazanılan puan çarpılır.
  void hizAyarla(double h) {
    if (h == hiz || h <= 0) return;
    hiz = h;
    if (h != 1) hizBazi ??= _hamXp;
  }

  int get _hamXp =>
      kaliciXp +
      siparisSayisi * 10 +
      kasaSayisi * 20 +
      sandikSayisi * 100 +
      subeler.fold<int>(0, (t, s) => t + (s.seviye - 1) * 60) +
      (subeler.length - 1) * 200 +
      // Satış puanı ciroyla birlikte yavaşlar (karekök): büyük şirket seviyeleri uçurmasın.
      (sqrt(max(0.0, toplamSatis)) / 8).floor();

  /// n. seviyeye gereken toplam puan.
  static int seviyeEsigi(int n) => 80 * n * (n - 1);

  /// Sade modda yalnızca açılmış illerde şube açılır; diğer modlarda her il açıktır.
  bool ilAcik(Il il) => !sadeMod || acikIller.contains(il.plaka);

  /// Yeni bir ilin açılış bedeli; açılan il sayısıyla artar, büyük ve pahalı iller daha pahalıdır.
  double ilAcmaUcreti(Il il) =>
      _bin(80000 * (0.6 + 0.4 * il.kira) * pow(1.3, max(0, acikIller.length - 1)) * endeks * sadeYatirim * (firsatTuru(saatKaynagi()) == 2 ? 0.7 : 1.0));

  /// İl açma süresi (saniye): ilk il 5 dakika, her yeni il iki katı, en çok 3 saat.
  double ilAcmaSuresi() => min(10800.0, 300.0 * pow(2, max(0, acikIller.length - 1) + ilAciliyor.length));

  /// Bir dükkanın bir üst seviyeye yükselme süresi (saniye): 2 dk, 10 dk, 30 dk, 1 sa, 2 sa, sonra 4 sa.
  double yukseltmeSuresi(Sube s) => const [120.0, 600.0, 1800.0, 3600.0, 7200.0][min(s.seviye - 1, 4)] * (s.seviye > 5 ? 2 : 1) / hiz;

  /// İlin açılması başladı ya da sürüyor mu.
  bool ilAciliyorMu(Il il) => ilAciliyor.containsKey(il.plaka);

  bool ilAc(Il il) => _kalemle('yatirim', () {
    if (ilAcik(il) || ilAciliyorMu(il) || !_ode(ilAcmaUcreti(il))) return false;
    if (sadeMod) {
      ilAciliyor[il.plaka] = ilAcmaSuresi();
    } else {
      acikIller.add(il.plaka);
    }
    _bildir();
    return true;
  });

  /// Reklam ödülü: süren bir yükseltmeyi ya da il açılışını kısaltır.
  void hizlandir({Sube? sube, Il? il, double sn = 1800}) {
    if (sube != null && sube.yukseltmeKalan > 0) sube.yukseltmeKalan = max(0.5, sube.yukseltmeKalan - sn);
    if (il != null && ilAciliyor.containsKey(il.plaka)) ilAciliyor[il.plaka] = max(0.5, ilAciliyor[il.plaka]! - sn);
    _bildir();
  }

  // --- Süreli fırsatlar ---

  /// Şu an açık fırsat: 0 yok, 1 yükseltmeler, 2 il açma. Öğlen 12:30 ve akşam 20:00'de ikişer saat.
  int firsatTuru(DateTime t) {
    if (!canliEtkinlik) return 0;
    final dk = t.hour * 60 + t.minute;
    if (dk >= 12 * 60 + 30 && dk < 14 * 60 + 30) return 1;
    if (dk >= 20 * 60 && dk < 22 * 60) return 2;
    return 0;
  }

  /// Sıradaki fırsat penceresi: (tür, başlangıç, bitiş). Şu an açıksa şimdikini verir.
  (int, DateTime, DateTime) siradakiFirsat(DateTime t) {
    final gun = DateTime(t.year, t.month, t.day);
    final pencereler = <(int, DateTime, DateTime)>[
      for (var d = 0; d < 2; d++) ...[
        (1, gun.add(Duration(days: d, hours: 12, minutes: 30)), gun.add(Duration(days: d, hours: 14, minutes: 30))),
        (2, gun.add(Duration(days: d, hours: 20)), gun.add(Duration(days: d, hours: 22))),
      ],
    ];
    return pencereler.firstWhere((p) => p.$3.isAfter(t));
  }

  double get yildizCarpani => 1 + 0.15 * yildiz;

  /// Şirket değerine göre ulaşılabilecek toplam yıldız; eldekinden fazlası yeni şehirde kazanılır.
  int get yildizHakki => max(0, sqrt(max(0, enYuksekDeger) / 2500000).floor() - yildiz);

  /// Yeni şehirde başlayınca her yıldız için verilen başlangıç parası.
  static const yildizBasiPara = 50000.0;

  double get yeniSehirParasi => yildizBasiPara * (yildiz + yildizHakki) * endeks;

  /// Aynı sektörde, seçilen ilde baştan başlar. Yıldızlar, seviye ve oyuncu ayarları kalır; her yıldız için başlangıç parası verilir.
  Oyun yeniSehir({Il? il, Random? rastgele}) {
    final ilk = subeler.first;
    final hedefIl = il ?? ilk.il;
    final kazanilan = yildizHakki;
    final y = Oyun.yeni(sirketAdi, logo, ilk.meslek, hedefIl, ilk.zincir, rastgele: rastgele);
    final seviye = patronSeviyesi;
    y
      ..sadeMod = true
      ..canliEtkinlik = true
      ..yildiz = yildiz + kazanilan
      ..sesAcik = sesAcik
      ..kaliciXp = xp
      ..odenenSeviye = seviye;
    y.para += yildizBasiPara * y.yildiz * y.endeks;
    return y;
  }

  /// Bölüm [seviye] gerektiriyorsa ve henüz açılmadıysa o seviyeyi, açıksa null döndürür.
  int? kilitSeviyesi(int seviye) => patronSeviyesi >= seviye ? null : seviye;

  int get patronSeviyesi => max(1, (1 + sqrt(1 + xp / 12.5)) ~/ 2);

  String get unvan => unvanlar[min((patronSeviyesi - 1) ~/ 3, unvanlar.length - 1)];

  bool get seviyeOduluVar => patronSeviyesi > odenenSeviye;

  double get seviyeOdulu => _bin((odenenSeviye + 1) * 7500 * endeks);

  double seviyeOduluAl() => _kalemle('odul', () {
    if (!seviyeOduluVar) return 0.0;
    final odul = seviyeOdulu;
    para += odul;
    odenenSeviye++;
    _bildir();
    return odul;
  });

  // --- Uygulama kapalıyken ---

  /// Müdür yoksa mal bitince dükkan bekler: boş rafa kira işleyip oyuncuyu eksiye düşürmeyiz.
  Duration cevrimdisiSuresi(Duration gecen) {
    if (sadeMod || subeler.any((s) => s.var_('mudur') || magazaMudurlu(s))) return gecen;
    final mal = subeler.fold(0.0, (t, s) => max(t, stokSuresi(s)));
    final sinir = Duration(seconds: mal.ceil());
    return gecen < sinir ? gecen : sinir;
  }
}

String _kisaPara(double v) => v >= 1e6
    ? '₺${(v / 1e6).toStringAsFixed(1).replaceAll('.', ',')} Mn'
    : '₺${(v / 1000).round()} bin';
