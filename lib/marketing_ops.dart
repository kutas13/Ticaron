// G12: Pazarlama ve kampanyalar, oyun tarafı (Oyun sınıfının parçası).
//
// * Talep tek yerden: Oyun.talep içindeki Sube.kmpTalep (kampanya etkileri x kalıcı marka değerleri x franchise
//   markası) ve satisFiyati içindeki Sube.kmpFiyat (indirimler). Bu çarpanlar G06 il talebi (ilTalebi) ve G07 rakip
//   etkisiyle (rakipEtki) aynı formülde çarpılır; kaydedilmez, günde bir ve kampanya başlayıp bitince yenilenir.
// * Gider tek yerden: _kmpGider → kasadan düşer, merkez AyHesabi.reklam (KDV hariç) + indirilecek KDV.
//   Kasada o günün bütçesi yoksa kampanya durur; para hiçbir zaman kampanya yüzünden eksiye düşmez.
// * ROI: her gün önceki günün satışından kampanyaya düşen ek satış (kapasite sınırı dahil) ve indirimle verilen ciro
//   tahmin edilir; kampanya bitince geçmişe (en çok 20) özet yazılır.
// * Hiç kampanya yapmayan oyuncuda bütün çarpanlar tam 1'dir (eski kayıtların dengesi değişmez).
part of 'game.dart';

/// Pazarlama ekranının açıldığı en yüksek şirket değeri (ya da ikinci şube / ilk reklam).
const pazarlamaAcilisDegeri = 1000000.0;

extension PazarlamaOps on Oyun {
  /// Kademeli açılış: ilk reklamdan, ikinci şubeden ya da 1 Mn değerden sonra görünür.
  bool get pazarlamaAcik => !pazarlama.bos || reklamSayisi > 0 || subeler.length >= 2 || enYuksekDeger >= pazarlamaAcilisDegeri;
  void pazarlamaTanit() {
    pazarlama.tanitildi = true;
    _bildir();
  }

  bool pazarlamaTuruAcik(KampanyaTuru t) => enYuksekDeger >= t.bilgi.acilis;

  double pazarlamaEnAz(KampanyaTuru t) => (t.bilgi.enAzGunluk * endeks).roundToDouble();

  bool _kmpUygun(KampanyaTuru t, Sube s) => t != KampanyaTuru.acilisIndirimi || s.hesaplar.length <= 2;

  /// Kampanyanın ulaştığı şubeler.
  List<Sube> pazarlamaSubeleri(KampanyaTuru t, int plaka, int sektor) => [
        for (final s in subeler)
          if ((plaka == 0 || s.plaka == plaka) && (sektor < 0 || sektorNo(s.meslek.sektor) == sektor) && _kmpUygun(t, s)) s,
      ];

  double _kmpGunlukCiro(Sube s) => satisHizi(s) * netFiyat(s) * gunSuresi;

  /// Hedef şubelerin günlük net cirosu (bütçe referansı).
  double pazarlamaOlcegi(List<Sube> l) => max(1.0, l.fold(0.0, (t, s) => t + _kmpGunlukCiro(s)));

  /// Akıllı varsayılan günlük bütçe: gücün ~%50 olduğu nokta (azalan getiri başlamadan).
  double pazarlamaOnerilenGunluk(KampanyaTuru t, List<Sube> l) =>
      max(pazarlamaEnAz(t), (pazarlamaOlcegi(l) * t.bilgi.referans * 0.7 / 100).roundToDouble() * 100);

  /// Türkiye geneli bilinirlik: illerin nüfus ağırlıklı ortalaması.
  double get turkiyeBilinirligi {
    final p = pazarlama;
    if (p.bilinirlik.isEmpty && p.ulusal == 0) return 0;
    var t = 0.0, n = 0.0;
    for (final il in iller) {
      final w = il.veri.nufusBin.toDouble();
      t += w * p.ilBilinirligi(il.plaka);
      n += w;
    }
    return n <= 0 ? 0 : t / n;
  }

  /// En bilinen iller (il, bilinirlik).
  List<(int, double)> enBilinenIller([int n = 5]) {
    final l = [for (final il in iller) (il.plaka, pazarlama.ilBilinirligi(il.plaka))]..sort((a, b) => b.$2.compareTo(a.$2));
    return l.where((x) => x.$2 >= 0.5).take(n).toList();
  }

  /// Ciro ağırlıklı ortalama memnuniyet.
  double _kmpMemnuniyet(List<Sube> l) {
    var t = 0.0, w = 0.0;
    for (final s in l) {
      final x = max(1.0, _kmpGunlukCiro(s));
      t += s.memnuniyet * x;
      w += x;
    }
    return w <= 0 ? 3 : t / w;
  }

  // --- Tahmin ve öneriler ---

  /// Tahmini (ek brüt kâr, toplam maliyet = bütçe + indirimle verilen ciro).
  (double, double) pazarlamaTahmini(KampanyaTuru t, List<Sube> l, double gunluk, int gun) {
    final b = t.bilgi;
    final guc = kampanyaGucu(gunluk, pazarlamaOlcegi(l), b) * yorgunlukCarpani(pazarlama.yorgun(t));
    var kar = 0.0, indirim = 0.0;
    for (final s in l) {
      final a0 = satisHizi(s) * gunSuresi, c = s.hizmetKapasitesi * gunSuresi;
      final e = b.musteri * guc * kaliteCarpani(s.memnuniyet);
      final ek = max(min(a0 * (1 + e), max(a0, c)), 0.0) - a0;
      final nf = netFiyat(s);
      kar += ek * (nf * (1 - b.indirim) - tahminiMaliyet(s)) * gun;
      indirim += a0 * nf * b.indirim * gun;
    }
    return (kar, gunluk * gun + indirim);
  }

  /// En çok 3 akıllı varsayılan kampanya (tek dokunuşla başlar).
  List<KampanyaOnerisi> pazarlamaOnerileri() {
    if (subeler.isEmpty) return const [];
    final ciro = <int, double>{};
    for (final s in subeler) {
      ciro[s.plaka] = (ciro[s.plaka] ?? 0) + _kmpGunlukCiro(s);
    }
    final anaIl = ciro.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    final bosKapasite = subeler.where((s) => !kapasiteDolu(s)).length >= subeler.length / 2;
    final l = <KampanyaOnerisi>[];
    void ekle(KampanyaTuru t, int plaka, int gun, String neden) {
      if (!pazarlamaTuruAcik(t) || l.length >= 3) return;
      if (plaka == 0 && !t.bilgi.ulusal) plaka = anaIl;
      if (pazarlama.aktif.any((k) => k.tur == t && k.plaka == plaka)) return;
      final h = pazarlamaSubeleri(t, plaka, -1);
      if (h.isEmpty) return;
      final g = gun.clamp(t.bilgi.enAzGun, t.bilgi.enCokGun);
      final gunluk = pazarlamaOnerilenGunluk(t, h);
      final (kar, mal) = pazarlamaTahmini(t, h, gunluk, g);
      l.add(KampanyaOnerisi(t, plaka, -1, g, gunluk, neden, kar, mal));
    }

    final genis = ciro.length >= 3;
    ekle(KampanyaTuru.sosyalMedya, genis ? 0 : anaIl, 10, genis ? 'Bütün şubelerine müşteri çeker' : 'En çok satan ilinde müşteri çeker');
    if (bosKapasite) {
      ekle(KampanyaTuru.yuzdeIndirim, genis ? 0 : anaIl, 7, 'Kasaların boş: indirim boş kapasiteyi doldurur');
    } else {
      ekle(KampanyaTuru.billboard, anaIl, 14, 'Kapasiten dolu: kalıcı bilinirlik daha kârlı');
    }
    if (subeler.length >= 3) {
      ekle(KampanyaTuru.sadakatKarti, 0, 30, 'Zincir büyük: kalıcı müşteri sadakati');
    } else {
      ekle(KampanyaTuru.bolgesel, anaIl, 7, 'Ucuz yerel reklam');
    }
    return l;
  }

  /// Hizmet kalitesi kampanyaların ters tepeceği kadar düşük mü (ciro ağırlıklı memnuniyet < 2,7).
  bool get pazarlamaRiskli => subeler.isNotEmpty && _kmpMemnuniyet(subeler) < 2.7;

  // --- Başlat / durdur ---

  /// Kampanya başlatır; ilk günün bütçesi hemen ödenir. Hata metni ya da null.
  String? pazarlamaBaslat(KampanyaTuru t, {int plaka = 0, int sektor = -1, double? gunluk, int? gun}) {
    final b = t.bilgi;
    final p = pazarlama;
    if (!pazarlamaAcik) return 'Pazarlama henüz açılmadı.';
    if (!pazarlamaTuruAcik(t)) return '${b.ad}, şirket değeri ${tl(b.acilis)} olunca açılır.';
    if (plaka < 0 || plaka > 81) return 'Geçersiz il.';
    if (plaka == 0 && !b.ulusal) return '${b.ad} yalnız bir ile yapılır.';
    if (plaka != 0 && !b.yerel) return '${b.ad} yalnız Türkiye geneli yapılır.';
    if (p.aktif.length >= enFazlaKampanya) return 'Aynı anda en çok $enFazlaKampanya kampanya yürütülebilir.';
    if (p.aktif.any((k) => k.tur == t && k.plaka == plaka && k.sektor == sektor)) return 'Bu kampanya zaten sürüyor.';
    final l = pazarlamaSubeleri(t, plaka, sektor);
    if (l.isEmpty) return t == KampanyaTuru.acilisIndirimi ? 'Hedefte yeni açılmış şuben yok.' : 'Hedefte şuben yok.';
    final g = (gun ?? b.enAzGun * 2).clamp(b.enAzGun, b.enCokGun);
    final gl = (gunluk ?? pazarlamaOnerilenGunluk(t, l)).roundToDouble();
    if (!gl.isFinite || gl < pazarlamaEnAz(t)) return 'Dakikalık bütçe en az ${tl(pazarlamaEnAz(t))} olmalı.';
    if (gl > max(pazarlamaEnAz(t) * 200, pazarlamaOlcegi(l) * 3)) return 'Dakikalık bütçe hedefin cirosuna göre çok yüksek.';
    if (para < gl) return 'Kasada ilk günün bütçesi (${tl(gl)}) yok.';
    final k = Kampanya(++p.sayac, t, plaka: plaka, sektor: sektor, gunluk: gl, baslangic: bugun, bitis: bugun + g);
    p.aktif.add(k);
    p.tanitildi = true;
    _kmpGider(gl);
    k
      ..harcanan += gl
      ..gun = 1;
    _kmpGuncelle(k, l);
    _kmpCarpanlar();
    reklamSayisi++;
    _bildir();
    return null;
  }

  /// Kampanyayı erken durdurur (ödenen günler geri gelmez).
  void pazarlamaDurdur(Kampanya k) {
    if (!pazarlama.aktif.contains(k)) return;
    _kmpBitir(k, 'durduruldu', haber: false);
    _kmpCarpanlar();
    _bildir();
  }

  void _kmpBitir(Kampanya k, String neden, {bool haber = true}) {
    pazarlama.aktif.remove(k);
    pazarlama.gecmiseEkle(KampanyaOzeti.kampanyadan(k, bugun, neden));
    if (haber) {
      final r = k.roi;
      _haber(r >= 0 ? '📣' : '📉', '${k.bilgi.ad} bitti ($neden). Getiri ${r >= 0 ? '+' : ''}${(r * 100).round()}%, harcama ${tl(k.harcanan + k.indirimMaliyeti)}.');
    }
  }

  // --- Muhasebe (tek yer) ---

  /// Kampanya bütçesi: kasadan düşer, merkez gelir tablosunun reklam kalemine (KDV hariç) yazılır.
  void _kmpGider(double brut) => _kalemle('pazarlama', () {
    if (!(brut > 0)) return;
    para -= brut;
    kdvIndirilecek += brut - brut / 1.2;
    merkez.last.reklam += brut / 1.2;
  });

  // --- Günlük ---

  /// Kampanyanın bugünkü gücünü ve kalıcı marka değerlerine etkisini işler.
  void _kmpGuncelle(Kampanya k, List<Sube> l) {
    final b = k.bilgi;
    final p = pazarlama;
    final guc = kampanyaGucu(k.gunluk, pazarlamaOlcegi(l), b) * yorgunlukCarpani(p.yorgun(k.tur));
    final kalite = kaliteCarpani(_kmpMemnuniyet(l));
    if (kalite < 0 && k.kalite >= 0 && k.gun > 1) {
      _haber('📉', '${b.ad} ters tepiyor: hizmet kalitesi düşük, müşteri kaçıyor ve marka itibarı düşüyor.');
    }
    k
      ..guc = guc
      ..kalite = kalite;
    final yayilim = kalite > 0 ? 1.0 : 0.6;
    if (b.bilinirlik > 0) {
      if (k.plaka == 0) {
        p.ulusal = min(100.0, p.ulusal + (100 - p.ulusal) * b.bilinirlik * guc * 0.6 * yayilim);
      } else {
        final v = p.bilinirlik[k.plaka] ?? 0;
        p.bilinirlik[k.plaka] = min(100.0, v + (100 - v) * b.bilinirlik * guc * yayilim);
      }
    }
    p.itibar = (p.itibar + b.itibar * guc * (kalite - 0.45) * 1.5).clamp(0.0, 100.0);
    if (b.sadakat > 0 && kalite > 0) p.sadakat = min(100.0, p.sadakat + (100 - p.sadakat) * b.sadakat * guc * kalite);
    if (b.yorgunluk > 0) p.yorgunluk[k.tur] = min(1.0, p.yorgun(k.tur) + b.yorgunluk * guc);
  }

  /// Dünün satışından kampanyalara düşen ek ciro/kâr ve indirim maliyeti (ROI raporu için tahmin).
  void _kmpAtfet() {
    final p = pazarlama;
    for (final s in subeler) {
      final sk = sektorNo(s.meslek.sektor);
      final etkiler = <Kampanya, double>{};
      for (final k in p.aktif) {
        if (k.gun > 0 && k.hedefler(s.plaka, sk) && _kmpUygun(k.tur, s)) etkiler[k] = k.bilgi.musteri * k.guc * k.kalite;
      }
      if (etkiler.isEmpty) continue;
      final u = birlesikEtki(etkiler.values);
      final t = talep(s), sh = satisHizi(s);
      final kap = sh < t - 1e-12 ? sh : double.infinity;
      final s0 = min(t / max(0.05, 1 + u), kap);
      final nf = netFiyat(s);
      final ekAdet = (sh - s0) * gunSuresi;
      final ekCiro = ekAdet * nf, ekKar = ekAdet * (nf - tahminiMaliyet(s));
      final kayip = s.kmpFiyat < 1 ? s0 * gunSuresi * nf * (1 / s.kmpFiyat - 1) : 0.0;
      final mutlak = etkiler.values.fold(0.0, (a, e) => a + e.abs());
      final indirimT = etkiler.keys.fold(0.0, (a, k) => a + k.bilgi.indirim);
      for (final e in etkiler.entries) {
        final pay = mutlak <= 0 ? 1 / etkiler.length : e.value.abs() / mutlak;
        e.key
          ..ekCiro += ekCiro * pay
          ..ekKar += ekKar * pay;
        if (indirimT > 0) e.key.indirimMaliyeti += kayip * e.key.bilgi.indirim / indirimT;
      }
    }
  }

  void _kmpGunu() {
    final p = pazarlama;
    if (p.aktif.isNotEmpty) _kmpAtfet();
    if (!p.bos) p.son();
    for (final k in [...p.aktif]) {
      if (k.bitis <= bugun) {
        _kmpBitir(k, 'süre doldu');
        continue;
      }
      final l = pazarlamaSubeleri(k.tur, k.plaka, k.sektor);
      if (l.isEmpty) {
        _kmpBitir(k, 'hedefte şube kalmadı');
        continue;
      }
      if (para < k.gunluk) {
        _kmpBitir(k, 'kasada bütçe yok');
        continue;
      }
      _kmpGider(k.gunluk);
      k
        ..harcanan += k.gunluk
        ..gun += 1;
      _kmpGuncelle(k, l);
    }
    _kmpCarpanlar();
  }

  /// Şubelerin talep ve fiyat çarpanları (tek yer). Kampanya yoksa ve marka nötrse tam 1.
  void _kmpCarpanlar() {
    final p = pazarlama;
    final fr = franchiseYerel.baglar.isNotEmpty;
    if (p.notr && !fr) {
      for (final s in subeler) {
        s
          ..kmpTalep = 1
          ..kmpFiyat = 1;
      }
      return;
    }
    for (final s in subeler) {
      final sk = sektorNo(s.meslek.sektor);
      final etkiler = <double>[];
      var fiyat = 1.0;
      for (final k in p.aktif) {
        if (k.gun <= 0 || !k.hedefler(s.plaka, sk) || !_kmpUygun(k.tur, s)) continue;
        etkiler.add(k.bilgi.musteri * k.guc * k.kalite);
        if (k.bilgi.indirim > 0) fiyat *= 1 - k.bilgi.indirim;
      }
      final marka = p.notr ? 1.0 : markaTalepCarpani(bilinirlik: p.ilBilinirligi(s.plaka), itibar: p.itibar, sadakat: p.sadakat);
      s
        ..kmpTalep = (1 + birlesikEtki(etkiler)) * marka * franchiseTalepCarpani(s)
        ..kmpFiyat = max(enDusukKampanyaFiyati, fiyat);
    }
  }

  /// Eski şube reklamı (Dükkân > Reklam) da o ilde bilinirliği biraz artırır.
  void _kmpReklamIzi(Sube s, Reklam r) {
    final v = pazarlama.bilinirlik[s.plaka] ?? 0;
    pazarlama.bilinirlik[s.plaka] = min(100.0, v + (100 - v) * r.etki * 0.05);
  }

  // --- Kayıt ---

  Map<String, dynamic> _pazarlamaKaydi() => pazarlama.bos ? const {} : {'pzl': pazarlama.toJson()};

  void _pazarlamaYukle(Map<String, dynamic> j) {
    pazarlama.yukle(j['pzl']);
    _kmpCarpanlar();
  }
}
