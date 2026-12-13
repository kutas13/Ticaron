// Fabrikalar: kurulum, üretim, birim maliyet, tedarik, sevk, toptan satış, geliştirme, kapanış ve kayıt.
// Oyun sınıfının parçası (aynı kütüphane): game.dart yalnızca alanları ve kancaları tutar.
//
// Muhasebe: işçilik, elektrik, bakım, kira ve amortisman saniye saniye tahakkuk eder ve "havuz"a
// (yarı mamul) girer. Biten her parti havuzdan standart dönüşüm giderini alır; ham madde maliyetiyle
// birlikte ürünün stok maliyeti olur ve ürün satılınca SMM'ye yazılır. Gün sonunda nakit gider ödenir,
// boşta geçen kapasitenin (ham madde yok, eksik işçi, durdurma) havuzda kalan fazlası o ayın
// giderine yazılır. Böylece para, stok değeri ve şirket değeri her an tutarlıdır.
part of 'game.dart';

/// Ham madde teklifi: hangi ilden, birim alış (KDV hariç) ve nakliye.
class HamMaddeTeklifi {
  final String mal;
  final int kaynak;
  final double adet, birimAlis;
  final Nakliye nakliye;
  const HamMaddeTeklifi(this.mal, this.kaynak, this.adet, this.birimAlis, this.nakliye);

  double get birimMaliyet => birimAlis + (adet <= 0 ? 0 : nakliye.ucret / adet);

  /// Kasadan çıkacak tutar (KDV dahil).
  double get odenecek => birimAlis * adet * (1 + malKdv(mal)) + nakliye.ucret * (1 + nakliyeKdv);
}

/// Bir birim ürünün maliyet dökümü (KDV hariç).
class BirimMaliyet {
  final double hamMadde, iscilik, elektrik, bakim, kira, amortisman;
  const BirimMaliyet(this.hamMadde, this.iscilik, this.elektrik, this.bakim, this.kira, this.amortisman);
  double get donusum => iscilik + elektrik + bakim + kira + amortisman;
  double get toplam => hamMadde + donusum;
}

String fabrikaDurumYazi(FabrikaDurumu d) => switch (d) {
      FabrikaDurumu.calisiyor => 'Üretimde',
      FabrikaDurumu.hammaddeYok => 'Ham madde yok',
      FabrikaDurumu.depoDolu => 'Depo dolu',
      FabrikaDurumu.isciYok => 'İşçi yok',
      FabrikaDurumu.durduruldu => 'Durduruldu',
      FabrikaDurumu.receteYok => 'Reçete yok',
    };

/// Sade modda ham maddenin fabrika deposunda kaplayabileceği en büyük pay.
const fabrikaGirdiPayi = 0.6;

extension FabrikaYonetimi on Oyun {
  // --- Bulma ---

  Fabrika? fabrikaBul(int id) {
    for (final f in fabrikalar) {
      if (f.id == id) return f;
    }
    return null;
  }

  // --- Fiyatlar ---

  /// Malın bir ildeki toptan piyasa değeri (KDV hariç, birim). Dükkân ürünü G01 piyasasından
  /// (ürünün arzı ve il farkı dahil), ara mal sektörün toptan fiyat seviyesinden gelir.
  double malDegeri(String mal, int plaka) {
    final u = malUrunu(mal);
    if (u != null) return urunAlisSektor(u.$1, u.$2, plaka);
    final a = araMal(mal);
    if (a == null) return 0;
    return a.fiyat * endeks * (piyasa[a.sektor] ?? 1.0) * _olayAraMal(a) * (a.iller.contains(plaka) ? 0.9 : 1.0);
  }

  /// Kuraklık gibi olaylar tarımsal ara malları pahalılaştırır.
  double _olayAraMal(AraMal a) => olaylar.fold(1.0, (t, o) => t * o.alisSektor(a.sektor));

  /// Toptancıya satış fiyatı (KDV hariç, birim).
  double toptanSatisFiyati(Fabrika f, String mal) => malDegeri(mal, f.plaka) * toptanSatisOrani;

  bool _malSoguk(String mal) {
    final u = malUrunu(mal);
    return u != null && urunOmru(u.$1, u.$2).soguk;
  }

  Nakliye fabrikaNakliyesi(int a, int b, String mal, double adet, {bool tedarik = false}) =>
      nakliye(a, b, adet / malPaletBasi(mal), tedarik: tedarik, carpan: _malSoguk(mal) ? 1 + frigorifikFarki : 1);

  /// En ucuz teslim maliyetli ham madde tedarikçisi: fabrikanın ili, büyük merkezler ve üretim bölgeleri.
  HamMaddeTeklifi hamMaddeTeklifi(Fabrika f, String mal, double adet) {
    adet = max(1.0, adet);
    final palet = adet / malPaletBasi(mal);
    final u = malUrunu(mal);
    final adaylar = <int>{
      f.plaka,
      ...merkezIller,
      if (u != null) ...?uretimBolgeleri[u.$1.ad],
      if (u == null) ...?araMal(mal)?.iller,
    };
    HamMaddeTeklifi? en;
    for (final p in adaylar) {
      final t = HamMaddeTeklifi(mal, p, adet, malDegeri(mal, p) * (1 - topluIndirim(palet)), fabrikaNakliyesi(p, f.plaka, mal, adet, tedarik: true));
      if (en == null || t.birimMaliyet < en.birimMaliyet) en = t;
    }
    return en!;
  }

  // --- Giderler (aylık = 30 dakika) ---

  double isciMaasi(Fabrika f) => (fabrikaIsciMaasi * endeks * f.il.veri.maas * (1 + f.isciZam) * haberEtkisi.maas * sadeMaasCarpani).roundToDouble();
  double fabrikaMaasi(Fabrika f) => f.isci * isciMaasi(f);

  /// Tam çalışırken; dururken %15'i (bekleme), durdurulmuşsa %5'i yanar.
  double fabrikaElektrigi(Fabrika f) =>
      (f.turu.elektrik * f.hat * (1 + 0.12 * f.otomasyon) * (1 + 0.08 * (f.seviye - 1)) * endeks * haberEtkisi.elektrik * sadeGider).roundToDouble();
  double fabrikaBakimi(Fabrika f) => (f.turu.bakim * f.hat * (1 + 0.1 * f.otomasyon) * (1 + 0.1 * (f.seviye - 1)) * endeks * sadeGider).roundToDouble();
  double fabrikaKiraBrut(Fabrika f) => (f.turu.kira * (0.5 + 0.5 * f.il.kira) * (1 + 0.25 * (f.seviye - 1)) * endeks * haberEtkisi.kiraIl(f.plaka) * sadeGider).roundToDouble();
  double fabrikaKirasi(Fabrika f) => f.arsa || gayrimenkul.kullanilanlar.contains('f${f.id}') ? 0 : fabrikaKiraBrut(f);

  /// Makine ve bina 72 ayda (36 saat) yatırımın %60'ı kadar eskir; defter değeri %40'ın altına inmez.
  double fabrikaAmortismani(Fabrika f) => f.yatirim > f.toplamYatirim * 0.4 + 1e-6 ? f.toplamYatirim / 72 : 0;

  /// Tam çalışırken aylık toplam gider (amortisman dahil).
  double fabrikaAylikGider(Fabrika f) => fabrikaMaasi(f) + fabrikaElektrigi(f) + fabrikaBakimi(f) + fabrikaKirasi(f) + fabrikaAmortismani(f);

  /// Eldeki kadroyla bu mevsim ayda kaç parti üretilir.
  double aylikParti(Fabrika f) => f.hiz(tarih.mevsim) * aySuresi;

  /// Bir partiye yüklenen dönüşüm gideri: aylık gider / aylık parti.
  double standartPartiGideri(Fabrika f) {
    final n = aylikParti(f);
    return n <= 1e-9 ? 0 : fabrikaAylikGider(f) / n;
  }

  /// Reçetenin bir biriminin tahmini maliyeti. Ham madde eldeyse kendi maliyetiyle, yoksa piyasa fiyatıyla.
  BirimMaliyet birimMaliyet(Fabrika f, [Recete? recete]) {
    final r = recete ?? f.aktifRecete;
    var ham = 0.0;
    for (final e in r.girdi.entries) {
      final double m = f.adet(e.key) >= 1 ? (f.maliyet[e.key] ?? 0.0) : malDegeri(e.key, f.plaka);
      ham += e.value * m;
    }
    final n = aylikParti(f);
    final b = n <= 1e-9 ? 0.0 : 1 / (n * r.miktar);
    return BirimMaliyet(ham / r.miktar, fabrikaMaasi(f) * b, fabrikaElektrigi(f) * b, fabrikaBakimi(f) * b, fabrikaKirasi(f) * b, fabrikaAmortismani(f) * b);
  }

  /// Tahmini aylık kâr: üretimin piyasa değeri eksi ham madde ve bütün giderler.
  double fabrikaAylikKar(Fabrika f) {
    final r = f.aktifRecete;
    final calisir = f.durum == FabrikaDurumu.calisiyor || (f.otoTedarik && f.aktif && f.isci > 0);
    var girdi = 0.0;
    for (final e in r.girdi.entries) {
      girdi += e.value * malDegeri(e.key, f.plaka);
    }
    final kar = calisir ? aylikParti(f) * (r.miktar * malDegeri(r.cikti, f.plaka) - girdi) : 0.0;
    return kar - fabrikaAylikGider(f);
  }

  // --- Yer ---

  double fabrikaYolda(Fabrika f, [String? mal]) =>
      fabrikaSevkleri.where((v) => v.hedef == f.id && (mal == null || v.mal == mal)).fold(0.0, (t, v) => t + v.adet);

  double _fabrikaYoldaPalet(Fabrika f) => fabrikaSevkleri.where((v) => v.hedef == f.id).fold(0.0, (t, v) => t + v.adet / malPaletBasi(v.mal));

  /// Bu maldan fabrikaya daha ne kadar sığar (yoldakiler dahil).
  double fabrikaBosYer(Fabrika f, String mal) {
    var yer = f.kapasitePalet - f.doluPalet - _fabrikaYoldaPalet(f);
    // Sade mod: ham madde deponun en çok %60'ını kaplar; kalan yer üretilen mala ayrılır.
    if (sadeMod && f.girdiMi(mal)) {
      final girdi = f.stok.entries.where((e) => f.girdiMi(e.key)).fold(0.0, (t, e) => t + e.value / malPaletBasi(e.key));
      yer = min(yer, f.kapasitePalet * fabrikaGirdiPayi - girdi - _fabrikaYoldaPalet(f));
    }
    return max(0.0, yer * malPaletBasi(mal)).floorToDouble();
  }

  /// Eldeki ham maddeyle kaç parti üretilebilir.
  int uretilebilirParti(Fabrika f) {
    final r = f.aktifRecete;
    if (r.girdi.isEmpty) return 0;
    return r.girdi.entries.map((e) => (f.adet(e.key) / e.value + 1e-9).floor()).reduce(min);
  }

  /// Üretilen malı en uygun depoya gönderir ve sonrakiler için otomatik hedef yapar. Sorun varsa açıklaması döner.
  String? fabrikaDepoyaCek(Fabrika f) {
    final mal = f.aktifRecete.cikti;
    if (f.adet(mal) < 1) return 'Henüz üretilmiş ${malAdi(mal).toLowerCase()} yok';
    final depolar = [for (final h in fabrikaHedefleri(mal)) if (h.depo != null) h];
    if (depolar.isEmpty) return 'Bu malı alabilecek bir depon yok. Depo sayfasından depo kur.';
    depolar.sort((a, b) => fabrikadanSevkEdilebilir(f, mal, b).compareTo(fabrikadanSevkEdilebilir(f, mal, a)));
    final h = depolar.first;
    final a = fabrikadanSevkEdilebilir(f, mal, h);
    if (a < 1) return 'Depolarında yer yok';
    if (!fabrikadanSevk(f, mal, h, a)) return 'Nakliye parası yetmiyor';
    f.hedef ??= 'd${h.depo!.plaka}';
    return null;
  }

  // --- Kurulum ---

  bool fabrikaTuruAcik(FabrikaTuru t) => enYuksekDeger >= t.gerekenDeger;
  int get fabrikaLimiti => fabrikaSiniri[asama.clamp(0, fabrikaSiniri.length - 1)];

  double fabrikaKurulumUcreti(FabrikaTuru t, Il il) => _bin(t.kurulum * (0.75 + 0.25 * il.kira) * il.fabrikaMaliyeti * endeks * haberEtkisi.kurulumIl(il.plaka));

  String? fabrikaKurSorunu(FabrikaTuru t, Il il) {
    if (!ilAcik(il)) return 'Önce haritadan ${il.ad} ilini aç';
    if (!fabrikaTuruAcik(t)) return 'Şirket değeri ${tl(t.gerekenDeger)} olunca açılır';
    if (fabrikalar.length >= fabrikaLimiti) return '${asamalar[asama].ad} aşamasında en çok $fabrikaLimiti fabrika';
    if (para < fabrikaKurulumUcreti(t, il)) return 'Para yetmiyor';
    return null;
  }

  Fabrika? fabrikaKur(FabrikaTuru t, Il il) => _kalemle('yatirim', () {
    if (fabrikaKurSorunu(t, il) != null) return null;
    final u = fabrikaKurulumUcreti(t, il);
    para -= u;
    final ayni = fabrikalar.where((f) => f.tur == t.id && f.plaka == il.plaka).length;
    final f = Fabrika(
        id: ++_kimlikSayaci,
        tur: t.id,
        plaka: il.plaka,
        ad: '${il.ad} ${t.ad}${ayni > 0 ? ' ${ayni + 1}' : ''}',
        yatirim: u,
        toplamYatirim: u);
    f.isci = f.gerekenIsci;
    fabrikalar.add(f);
    _haber('🏭', '${f.ad} kuruldu.');
    _bildir();
    return f;
  });

  // --- Geliştirme ---

  double fabrikaBuyutmeUcreti(Fabrika f) => _bin(f.turu.kurulum * 0.5 * pow(1.7, f.seviye - 1) * endeks);
  double makineUcreti(Fabrika f) => _bin(f.turu.kurulum * 0.45 * pow(1.15, f.hat - 1) * endeks);
  double otomasyonUcreti(Fabrika f) => _bin(f.turu.kurulum * 0.4 * (f.otomasyon + 1) * endeks);

  void _yatir(Fabrika f, double u) {
    f
      ..yatirim += u
      ..toplamYatirim += u;
  }

  /// Bina büyür: depolama artar, yeni makine hattına yer açılır, verim biraz artar.
  bool fabrikaBuyut(Fabrika f) => _kalemle('yatirim', () {
    if (f.seviye >= enFazlaFabrikaSeviyesi) return false;
    final u = fabrikaBuyutmeUcreti(f);
    if (!_ode(u)) return false;
    f.seviye++;
    _yatir(f, u);
    _bildir();
    return true;
  });

  /// Yeni üretim makinesi (hat): kapasite bir hat kadar artar, kadro ve elektrik de artar.
  bool makineAl(Fabrika f) => _kalemle('yatirim', () {
    if (f.hat >= f.enFazlaHat) return false;
    final u = makineUcreti(f);
    if (!_ode(u)) return false;
    f.hat++;
    _yatir(f, u);
    _bildir();
    return true;
  });

  /// Otomasyon: gereken işçi %22 azalır (fazlası ayrılır), verim %8 artar, elektrik ve bakım biraz artar.
  bool otomasyonKur(Fabrika f) => _kalemle('yatirim', () {
    if (f.otomasyon >= enFazlaOtomasyon) return false;
    final u = otomasyonUcreti(f);
    if (!_ode(u)) return false;
    f.otomasyon++;
    f.isci = min(f.isci, f.gerekenIsci);
    _yatir(f, u);
    _bildir();
    return true;
  });

  /// Çıkarılan her işçiye yarım aylık tazminat ödenir.
  double isciTazminati(Fabrika f, int yeni) => max(0, f.isci - yeni) * isciMaasi(f) * 0.5;

  bool isciAyarla(Fabrika f, int yeni) => _kalemle('personel', () {
    yeni = yeni.clamp(0, f.gerekenIsci * 2);
    final t = isciTazminati(f, yeni);
    if (t > 0) {
      if (!_ode(t)) return false;
      merkez.last.maas += t;
    }
    f.isci = yeni;
    _bildir();
    return true;
  });

  void receteSec(Fabrika f, int i) {
    if (i < 0 || i >= f.turu.receteler.length || i == f.recete) return;
    f
      ..recete = i
      ..ilerleme = 0;
    _bildir();
  }

  void fabrikaCalistir(Fabrika f, bool acik) {
    f.aktif = acik;
    _bildir();
  }

  void otoTedarikAyarla(Fabrika f, bool acik) {
    f.otoTedarik = acik;
    _bildir();
  }

  void fabrikaHedefi(Fabrika f, String? hedef) {
    f.hedef = hedef;
    _bildir();
  }

  double arsaFiyati(Fabrika f) => _bin(fabrikaKiraBrut(f) * 12 * 6 * f.il.arsaCarpani * pow(ilEndeksi(f.plaka), 1.5));

  /// Arsa ve binayı satın al: kira biter, arsa değeri enflasyonla artar.
  bool arsaAl(Fabrika f) => _kalemle('yatirim', () {
    if (f.arsa) return false;
    final u = arsaFiyati(f);
    if (!_ode(u)) return false;
    f
      ..arsa = true
      ..arsaDegeri = u;
    _bildir();
    return true;
  });

  // --- Ham madde ---

  String? hamMaddeSorunu(Fabrika f, HamMaddeTeklifi t) {
    if (!fabrikalar.contains(f)) return 'Fabrika yok';
    if (t.adet < 1) return 'Miktar seç';
    if (t.adet > fabrikaBosYer(f, t.mal) + 0.5) return 'Fabrikada yer yok';
    if (para < t.odenecek) return 'Para yetmiyor';
    return null;
  }

  /// Piyasadan ham madde: para hemen çıkar, mal nakliye süresi sonunda gelir.
  bool hamMaddeAl(Fabrika f, String mal, double adet, {bool otomatik = false}) => _yazarak(() => _kalemle('fabrika', () {
    adet = adet.floorToDouble();
    if (adet < 1 || !gecerliMal(mal)) return false;
    final t = hamMaddeTeklifi(f, mal, adet);
    if (hamMaddeSorunu(f, t) != null) return false;
    para -= t.odenecek;
    kdvIndirilecek += t.birimAlis * t.adet * malKdv(mal) + t.nakliye.ucret * nakliyeKdv;
    fabrikaSevkleri.add(FabrikaSevki(mal, t.adet, t.birimMaliyet, '${ilBul(t.kaynak).ad} toptancısı', t.nakliye.araclar, t.nakliye.sure, f.id));
    final u = malUrunu(mal);
    if (u != null) _arzEtkisi(u.$1, Stok([Parti(u.$2, t.adet, t.birimMaliyet)]));
    siparisSayisi++;
    if (!otomatik) {
      Ses.al();
      _bildir();
    }
    return true;
  }));

  /// Depodaki maldan (ör. buğday) fabrikaya.
  double depodanFabrikayaEnCok(Depo d, Fabrika f, String mal) {
    final u = malUrunu(mal);
    if (u == null) return 0;
    _depoEsitle(d);
    final double var_ = d.urunStok[u.$1.ad]?.miktar(u.$2) ?? 0.0;
    return min(var_, fabrikaBosYer(f, mal)).floorToDouble();
  }

  bool depodanFabrikaya(Depo d, Fabrika f, String mal, double adet, {bool otomatik = false}) => _yazarak(() => _kalemle('nakliye', () {
    final u = malUrunu(mal);
    if (u == null || !fabrikalar.contains(f)) return false;
    adet = adet.floorToDouble();
    if (adet < 1 || adet > depodanFabrikayaEnCok(d, f, mal) + 1e-6) return false;
    final n = fabrikaNakliyesi(d.plaka, f.plaka, mal, adet);
    final tutar = n.ucret * (1 + nakliyeKdv);
    if (para < tutar) return false;
    final st = d.urunStok[u.$1.ad];
    if (st == null) return false;
    final alinan = st.cek(u.$2, adet);
    _depoStokGuncelle(d, u.$1.ad);
    final cikan = alinan.fold(0.0, (t, p) => t + p.miktar);
    if (cikan < 1e-6) return false;
    final deger = alinan.fold(0.0, (t, p) => t + p.miktar * p.maliyet);
    para -= tutar;
    kdvIndirilecek += n.ucret * nakliyeKdv;
    fabrikaSevkleri.add(FabrikaSevki(mal, cikan, (deger + n.ucret) / cikan, d.ad, n.araclar, n.sure, f.id));
    sevkSayisi++;
    if (!otomatik) _bildir();
    return true;
  }));

  // --- Ürünün gidişi ---

  /// Ürünün gidebileceği şube ve depolar (yalnızca dükkân ürünleri).
  List<Hedef> fabrikaHedefleri(String mal) {
    final m = malMeslegi(mal);
    return m == null ? const [] : hedeflerFor(meslekBul(m));
  }

  /// Malı ham madde olarak kullanabilen diğer fabrikalar.
  List<Fabrika> malKullananlar(String mal, {Fabrika? haric}) => [
        for (final f in fabrikalar)
          if (f != haric && f.turu.girdiler.contains(mal)) f,
      ];

  double fabrikadanSevkEdilebilir(Fabrika f, String mal, Hedef h) {
    final u = malUrunu(mal);
    if (u == null) return 0;
    var enCok = min(f.adet(mal), bosYer(h, u.$1));
    if (h.sube != null) enCok = min(enCok, urunBosYer(h.sube!, u.$2));
    return max(0.0, enCok).floorToDouble();
  }

  /// Fabrikadan depoya ya da şubeye kendi aracınla sevk; nakliye ürünün maliyetine eklenir.
  bool fabrikadanSevk(Fabrika f, String mal, Hedef h, double adet, {bool otomatik = false}) => _kalemle('nakliye', () {
    final u = malUrunu(mal);
    if (u == null || !fabrikalar.contains(f)) return false;
    final m = u.$1;
    if (h.sube != null && h.sube!.meslekAdi != m.ad) return false;
    adet = adet.floorToDouble();
    if (adet < 1 || adet > fabrikadanSevkEdilebilir(f, mal, h) + 1e-6) return false;
    final n = fabrikaNakliyesi(f.plaka, h.plaka, mal, adet);
    final tutar = n.ucret * (1 + nakliyeKdv);
    if (para < tutar) return false;
    final double birim = (f.maliyet[mal] ?? 0.0) + n.ucret / adet;
    f.cek(mal, adet);
    para -= tutar;
    kdvIndirilecek += n.ucret * nakliyeKdv;
    sevkiyatlar.add(Sevkiyat(m.ad, adet, birim, f.ad, n.araclar, n.sure,
        hedefDepo: h.depo == null ? null : depolar.indexOf(h.depo!),
        hedefSube: h.sube == null ? null : subeler.indexOf(h.sube!),
        parti: Stok([Parti(u.$2, adet, birim, gun: bugun)]),
        soguk: _malSoguk(mal)));
    sevkSayisi++;
    if (!otomatik) _bildir();
    return true;
  });

  double fabrikaArasiEnCok(Fabrika k, Fabrika h, String mal) => max(0.0, min(k.adet(mal), fabrikaBosYer(h, mal))).floorToDouble();

  /// Bir fabrikanın ürününü başka bir fabrikaya ham madde olarak gönderir (ör. un → ekmek fabrikası).
  bool fabrikayaGonder(Fabrika k, Fabrika h, String mal, double adet, {bool otomatik = false}) => _yazarak(() => _kalemle('nakliye', () {
    if (k == h || !fabrikalar.contains(k) || !fabrikalar.contains(h)) return false;
    adet = adet.floorToDouble();
    if (adet < 1 || adet > fabrikaArasiEnCok(k, h, mal) + 1e-6) return false;
    final n = fabrikaNakliyesi(k.plaka, h.plaka, mal, adet);
    final tutar = n.ucret * (1 + nakliyeKdv);
    if (para < tutar) return false;
    final double birim = (k.maliyet[mal] ?? 0.0) + n.ucret / adet;
    k.cek(mal, adet);
    para -= tutar;
    kdvIndirilecek += n.ucret * nakliyeKdv;
    fabrikaSevkleri.add(FabrikaSevki(mal, adet, birim, k.ad, n.araclar, n.sure, h.id));
    sevkSayisi++;
    if (!otomatik) _bildir();
    return true;
  }));

  /// Toptancıya satış: gelir merkezin hesabına, satılan malın maliyeti SMM'ye yazılır.
  /// Ürünün piyasa arzı biraz artar. Kasaya giren tutarı (KDV dahil) döndürür.
  double fabrikaSat(Fabrika f, String mal, double adet, {double oran = toptanSatisOrani, bool otomatik = false}) => _kalemle('fabrika', () {
    adet = min(adet, f.adet(mal));
    if (adet <= 1e-9 || !fabrikalar.contains(f)) return 0;
    final net = malDegeri(mal, f.plaka) * oran * adet;
    final kdv = net * malKdv(mal);
    final double smm = adet * (f.maliyet[mal] ?? 0.0);
    f.cek(mal, adet);
    para += net + kdv;
    kdvHesaplanan += kdv;
    merkez.last
      ..gelir += net
      ..smm += smm;
    toplamSatis += net;
    f.buAy.gelir += net;
    final u = malUrunu(mal);
    if (u != null) {
      final p = urunPazari(u.$1, u.$2);
      p.arz = min(1.8, p.arz + min(0.03, adet / u.$1.sektor.paletBasi * 0.0006));
    }
    if (!otomatik) _bildir();
    return net + kdv;
  });

  /// Otomatik sevk hedefinin okunur adı.
  String fabrikaHedefAdi(String? h) {
    if (h == null || h.isEmpty) return 'Elde tut';
    final n = int.tryParse(h.substring(1));
    return switch (h[0]) {
      'p' => 'Toptancıya sat',
      'd' => depolar.where((d) => d.plaka == n).firstOrNull?.ad ?? 'Depo yok',
      's' => n != null && n >= 0 && n < subeler.length ? subeler[n].ad : 'Şube yok',
      'f' => n == null ? 'Fabrika yok' : (fabrikaBul(n)?.ad ?? 'Fabrika yok'),
      _ => 'Elde tut',
    };
  }

  /// Ürün için seçilebilecek otomatik sevk hedefleri (kod, ad).
  List<(String, String)> fabrikaHedefSecenekleri(Fabrika f) {
    final mal = f.aktifRecete.cikti;
    return [
      ('p', 'Toptancıya sat'),
      for (final h in fabrikaHedefleri(mal))
        if (h.depo != null) ('d${h.depo!.plaka}', h.depo!.ad) else ('s${subeler.indexOf(h.sube!)}', h.sube!.ad),
      for (final k in malKullananlar(mal, haric: f)) ('f${k.id}', k.ad),
    ];
  }

  // --- Kapanış ---

  String? fabrikaKapatSorunu(Fabrika f) => fabrikaSevkleri.any((v) => v.hedef == f.id) ? 'Yolda gelen mal var, gelmesini bekle' : null;

  /// Kapanışta kasaya girecek tahmini tutar: stok (%70), makine-bina (defter değerinin yarısı), arsa; eksi tazminat ve borç.
  double fabrikaKapanisTutari(Fabrika f) {
    var t = 0.0;
    for (final e in f.stok.entries) {
      final net = malDegeri(e.key, f.plaka) * kapanisStokOrani * e.value;
      t += net * (1 + malKdv(e.key));
    }
    t += f.yatirim * kapanisHurdaOrani;
    if (f.arsa) t += (f.arsaDegeri * 0.97).roundToDouble();
    return t - f.isci * isciMaasi(f) * 0.5 - fabrikaKadroMaasi(f) * 0.5 - f.odenecek;
  }

  bool fabrikaKapat(Fabrika f) => _kalemle('yatirim', () {
    if (!fabrikalar.contains(f) || fabrikaKapatSorunu(f) != null) return false;
    // Tahakkuk eden gider ödenir; yarı mamul gidere yazılır.
    para -= f.odenecek;
    f.buAy.gider += f.odenecek;
    f.odenecek = 0;
    merkez.last.smm += f.havuz;
    f.havuz = 0;
    for (final mal in [...f.stok.keys]) {
      fabrikaSat(f, mal, f.adet(mal), oran: kapanisStokOrani, otomatik: true);
    }
    final tazminat = f.isci * isciMaasi(f) * 0.5 + fabrikaKadroMaasi(f) * 0.5;
    para -= tazminat;
    merkez.last.maas += tazminat;
    final hurda = f.yatirim * kapanisHurdaOrani;
    para += hurda;
    merkez.last.smm += f.yatirim - hurda;
    if (f.arsa) {
      final a = (f.arsaDegeri * 0.97).roundToDouble();
      para += a;
      merkez.last.smm += f.arsaDegeri - a;
    }
    fabrikalar.remove(f);
    for (final x in fabrikalar) {
      if (x.hedef == 'f${f.id}') x.hedef = null;
    }
    _haber('🏚️', '${f.ad} kapatıldı.');
    _bildir();
    return true;
  });

  // --- Şirket değeri ---

  double get fabrikaStokDegeri =>
      fabrikalar.fold(0.0, (t, f) => t + f.stokDegeri) + fabrikaSevkleri.fold(0.0, (t, v) => t + v.adet * v.birimMaliyet);
  double get fabrikaYatirimi => fabrikalar.fold(0.0, (t, f) => t + f.yatirim);
  double get fabrikaArsalari => fabrikalar.fold(0.0, (t, f) => t + (f.arsa ? f.arsaDegeri : 0));

  /// Yarı mamul (havuz) eksi ödenmemiş tahakkuk.
  double get fabrikaYariMamul => fabrikalar.fold(0.0, (t, f) => t + f.havuz - f.odenecek);

  // --- Saniye, gün, ay ---

  void _fabrikaAdim(double sn) {
    if (fabrikaSevkleri.isNotEmpty) {
      for (final v in [...fabrikaSevkleri]) {
        v.kalan -= sn;
        if (v.kalan <= 0) {
          fabrikaSevkleri.remove(v);
          _fabrikaTeslim(v);
        }
      }
    }
    if (fabrikalar.isEmpty) return;
    final mevsim = tarih.mevsim;
    final oran = sn / aySuresi;
    for (final f in fabrikalar) {
      _fabrikaCalisir(f, sn, oran, mevsim);
    }
    _fabrikaOtoSayac += sn;
    if (_fabrikaOtoSayac >= 10) {
      _fabrikaOtoSayac = 0;
      for (final f in [...fabrikalar]) {
        if (f.otoTedarik && f.aktif) _otoTedarik(f);
        if (f.hedef != null) _otoSevk(f);
      }
    }
  }

  void _fabrikaTeslim(FabrikaSevki v) {
    final f = fabrikaBul(v.hedef);
    if (f == null) {
      // Fabrika kapanmış: mal kayıptır.
      merkez.last.smm += v.adet * v.birimMaliyet;
      return;
    }
    f.ekle(v.mal, v.adet, v.birimMaliyet);
  }

  /// Üretimi ne durduruyor; çalışabiliyorsa null.
  FabrikaDurumu? uretimEngeli(Fabrika f) {
    if (!f.aktif) return FabrikaDurumu.durduruldu;
    if (f.isci <= 0) return FabrikaDurumu.isciYok;
    final r = f.aktifRecete;
    for (final e in r.girdi.entries) {
      if (f.adet(e.key) < e.value - 1e-9) return FabrikaDurumu.hammaddeYok;
    }
    var net = r.miktar / malPaletBasi(r.cikti);
    for (final e in r.girdi.entries) {
      net -= e.value / malPaletBasi(e.key);
    }
    // Sade modda elde bir partiden az ürün varken depo dolu olsa da üretir (ham madde yer açar).
    final azUrun = sadeMod && f.adet(r.cikti) < r.miktar;
    if (!azUrun && f.doluPalet + max(0.0, net) > f.kapasitePalet + 1e-9) return FabrikaDurumu.depoDolu;
    return null;
  }

  void _fabrikaCalisir(Fabrika f, double sn, double oran, int mevsim) {
    final engel = uretimEngeli(f);
    f.durum = engel ?? FabrikaDurumu.calisiyor;
    final calisiyor = engel == null;
    // Giderler tahakkuk eder: işçi ve kira her durumda; elektrik ve bakım çalışırken tam.
    final maas = fabrikaMaasi(f) * oran;
    final el = fabrikaElektrigi(f) * (calisiyor ? 1.0 : (f.aktif ? 0.15 : 0.05)) * oran;
    final bakim = fabrikaBakimi(f) * (calisiyor ? 1.0 : 0.5) * oran;
    final kira = fabrikaKirasi(f) * oran;
    final amort = min(max(0.0, f.yatirim - f.toplamYatirim * 0.4), fabrikaAmortismani(f) * oran);
    f.yatirim -= amort;
    final nakit = maas + el + bakim + kira;
    f.odenecek += nakit;
    f.havuz += nakit + amort;
    final b = f.bugun;
    b[0] += maas;
    b[1] += el;
    b[2] += bakim;
    b[3] += kira;
    b[4] += amort;
    if (!calisiyor) return;
    f.ilerleme += f.hiz(mevsim) * sn;
    while (f.ilerleme >= 1) {
      if (!_partiUret(f)) {
        f.ilerleme = 1;
        break;
      }
      f.ilerleme -= 1;
    }
  }

  /// Bir parti üretir: girdiler stoktan düşer, ürün ham madde + dönüşüm gideriyle stoğa girer.
  bool _partiUret(Fabrika f) {
    if (uretimEngeli(f) != null) return false;
    final r = f.aktifRecete;
    var girdi = 0.0;
    for (final e in r.girdi.entries) {
      final double m = f.maliyet[e.key] ?? 0.0;
      girdi += e.value * m;
      f.cek(e.key, e.value);
    }
    final pay = min(f.havuz, standartPartiGideri(f));
    f.havuz -= pay;
    final toplam = girdi + pay;
    f.ekle(r.cikti, r.miktar, toplam / r.miktar);
    f.buAy
      ..uretim += 1
      ..uretimDegeri += toplam;
    if (bagliMal(r.cikti)) gunlukUretim[r.cikti] = (gunlukUretim[r.cikti] ?? 0.0) + r.miktar;
    return true;
  }

  /// Gün sonu: tahakkuk eden giderler ödenir, boşta kalan kapasitenin gideri yazılır, bozulabilir mal eskir.
  void _fabrikaGunu() {
    if (fabrikalar.isEmpty) return;
    final kmh = banka.kmhLimiti(deger);
    var fireToplam = 0.0;
    for (final f in fabrikalar) {
      final b = f.bugun;
      // 1) Ödeme: maaş KDV'siz, elektrik, bakım ve kira KDV'li. Maaş ödenemezse işçiler ayrılır.
      final kdvli = b[1] + b[2] + b[3];
      final odeme = f.odenecek + kdvli * 0.2;
      if (!sadeMod && f.isci > 0 && para - odeme < -kmh) {
        _haber('⚠️', '${f.ad}: maaşlar ödenemedi, ${f.isci} işçi ayrıldı. Üretim durdu.');
        f.isci = 0;
      }
      para -= odeme;
      kdvIndirilecek += kdvli * 0.2;
      f.buAy.gider += f.odenecek;
      f.odenecek = 0;
      // 2) Havuzda bir partilik gideri aşan kısım boşta geçen kapasitedir: gidere yazılır.
      final fazla = f.havuz - standartPartiGideri(f);
      if (fazla > 1e-6) {
        final t = b.fold(0.0, (x, y) => x + y);
        if (t > 1e-9) {
          merkez.last
            ..maas += fazla * b[0] / t
            ..fatura += fazla * (b[1] + b[2]) / t
            ..kira += fazla * b[3] / t
            ..smm += fazla * b[4] / t;
        } else {
          merkez.last.smm += fazla;
        }
        f.havuz -= fazla;
        f.buAy.bos += fazla;
      }
      for (var i = 0; i < b.length; i++) {
        b[i] = 0;
      }
      // 3) Bozulabilir ürünler eskir (fabrikanın soğuk deposunda ömrün 1,6 katı dayanır).
      for (final mal in [...f.stok.keys]) {
        final u = malUrunu(mal);
        if (u == null) continue;
        final o = urunOmru(u.$1, u.$2);
        if (!o.bozulur) continue;
        final double m = f.maliyet[mal] ?? 0.0;
        final kayip = f.cek(mal, f.adet(mal) / (o.gun! * 1.6));
        final d = kayip * m;
        merkez.last.smm += d;
        f.buAy.fire += d;
        fireToplam += d;
      }
    }
    if (fireToplam >= 1) _haber('🗑️', 'Fabrikalarda bekleyen ${tl(fireToplam)} değerinde ürün bozuldu.');
  }

  void _fabrikaAyi() {
    for (final f in fabrikalar) {
      f
        ..gecenAy = f.buAy
        ..buAy = FabrikaAy();
      if (f.arsa) f.arsaDegeri *= 1 + banka.etkinEnflasyon / 12 + 0.004;
    }
  }

  // --- Otomasyon (her 10 saniyede) ---

  /// Ham maddeler azalınca: önce kendi fabrikalarından, sonra depolardan, en son piyasadan.
  void _otoTedarik(Fabrika f) {
    final r = f.aktifRecete;
    final pay = f.kapasitePalet * 0.5 / max(1, r.girdi.length);
    for (final e in r.girdi.entries) {
      final mal = e.key;
      final hedef = max(e.value * 4, pay * malPaletBasi(mal));
      final mevcut = f.adet(mal) + fabrikaYolda(f, mal);
      if (mevcut >= max(e.value * 2, hedef * 0.4)) continue;
      var ihtiyac = min(hedef - mevcut, fabrikaBosYer(f, mal)).floorToDouble();
      if (ihtiyac < 1) continue;
      final kaynaklar = [
        for (final k in fabrikalar)
          if (k != f && k.adet(mal) >= 1 && !k.girdiMi(mal)) k,
      ]..sort((a, b) => mesafe(a.plaka, f.plaka).compareTo(mesafe(b.plaka, f.plaka)));
      for (final k in kaynaklar) {
        if (ihtiyac < 1) break;
        final a = min(ihtiyac, k.adet(mal)).floorToDouble();
        if (a >= 1 && fabrikayaGonder(k, f, mal, a, otomatik: true)) ihtiyac -= a;
      }
      final u = malUrunu(mal);
      if (ihtiyac >= 1 && u != null) {
        final depolu = depolar.where((d) => (d.urunStok[u.$1.ad]?.miktar(u.$2) ?? 0) >= 1).toList()
          ..sort((a, b) => mesafe(a.plaka, f.plaka).compareTo(mesafe(b.plaka, f.plaka)));
        for (final d in depolu) {
          if (ihtiyac < 1) break;
          final a = min(ihtiyac, depodanFabrikayaEnCok(d, f, mal)).floorToDouble();
          if (a >= 1 && depodanFabrikaya(d, f, mal, a, otomatik: true)) ihtiyac -= a;
        }
      }
      if (ihtiyac >= 1) hamMaddeAl(f, mal, ihtiyac, otomatik: true);
    }
  }

  /// Ürünü seçilen hedefe gönderir; küçük parçalarla nakliye boşa harcanmasın diye eşik vardır.
  void _otoSevk(Fabrika f) {
    final mal = f.aktifRecete.cikti;
    final h = f.hedef!;
    final eldeki = f.adet(mal);
    if (eldeki < 1 || h.isEmpty) return;
    final n = int.tryParse(h.substring(1));
    switch (h[0]) {
      case 'p':
        fabrikaSat(f, mal, eldeki.floorToDouble(), otomatik: true);
      case 'd':
        {
          final d = depolar.where((x) => x.plaka == n).firstOrNull;
          final u = malUrunu(mal);
          if (d == null || u == null) return;
          final a = fabrikadanSevkEdilebilir(f, mal, Hedef.depo(d));
          if (a >= max(1.0, min(eldeki, d.kapasitePalet * u.$1.sektor.paletBasi * 0.1)) - 1e-6) fabrikadanSevk(f, mal, Hedef.depo(d), a, otomatik: true);
        }
      case 's':
        {
          if (n == null || n < 0 || n >= subeler.length) return;
          final s = subeler[n];
          if (malMeslegi(mal) != s.meslekAdi) return;
          final a = fabrikadanSevkEdilebilir(f, mal, Hedef.sube(s));
          if (a >= max(1.0, min(eldeki, s.kapasite * 0.3)) - 1e-6) fabrikadanSevk(f, mal, Hedef.sube(s), a, otomatik: true);
        }
      case 'f':
        {
          final k = n == null ? null : fabrikaBul(n);
          if (k == null || !k.girdiMi(mal)) return;
          final a = fabrikaArasiEnCok(f, k, mal);
          if (a >= max(1.0, min(eldeki, k.aktifRecete.girdi[mal]!)) - 1e-6) fabrikayaGonder(f, k, mal, a, otomatik: true);
        }
    }
  }

  // --- Kayıt ---

  Map<String, dynamic> _fabrikaKaydi() => {
        if (fabrikalar.isNotEmpty) 'fabrika': [for (final f in fabrikalar) f.toJson()],
        if (fabrikaSevkleri.isNotEmpty) 'fsevk': [for (final v in fabrikaSevkleri) v.toJson()],
      };

  void _fabrikaYukle(Map<String, dynamic> j) {
    for (final x in j['fabrika'] as List? ?? const []) {
      try {
        final f = Fabrika.fromJson(x);
        if (f != null && !fabrikalar.any((y) => y.id == f.id)) fabrikalar.add(f);
      } catch (_) {
        // Bozuk fabrika kaydı atlanır.
      }
    }
    for (final x in j['fsevk'] as List? ?? const []) {
      try {
        final v = FabrikaSevki.fromJson(x);
        if (v != null) fabrikaSevkleri.add(v);
      } catch (_) {
        // Bozuk sevk kaydı atlanır.
      }
    }
    for (final f in fabrikalar) {
      _kimlikSayaci = max(_kimlikSayaci, f.id);
      f.durum = uretimEngeli(f) ?? FabrikaDurumu.calisiyor;
    }
  }
}
