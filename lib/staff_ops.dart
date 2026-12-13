// Personel kuralları (G05): işe alım, çıkarma, zam, terfi, eğitim, prim, bordro ve yönetici otomasyonları.
// Oyun sınıfının parçası (aynı kütüphane): game.dart yalnızca alanları ve kancaları tutar.
part of 'game.dart';

/// Bir kişinin çalıştığı yer: şube, fabrika ya da merkez (holding).
class KadroYeri {
  final Sube? sube;
  final Fabrika? fabrika;
  const KadroYeri.sube(Sube this.sube) : fabrika = null;
  const KadroYeri.fabrika(Fabrika this.fabrika) : sube = null;
  const KadroYeri.merkez()
      : sube = null,
        fabrika = null;

  int get tip => sube != null ? yerSube : (fabrika != null ? yerFabrika : yerMerkez);
  bool get merkezMi => sube == null && fabrika == null;
  String get ad => sube?.ad ?? fabrika?.ad ?? 'Merkez';
  int? get plaka => sube?.plaka ?? fabrika?.plaka;
}

/// Bir otomasyon görevlisinin bu turdaki iş kapasitesi.
class _OtoGorev {
  final String kapsam;
  final int tercih;
  int kalan;
  _OtoGorev(this.kapsam, this.tercih, this.kalan);
}

const _otoRolleri = {'satinalma', 'depo', 'pazarlama', 'bolge', 'genel', 'finans'};

/// Bir yönetici kaç şubeye bakar (etkinle çarpılır).
const bolgeSubeSayisi = 25, genelSubeSayisi = 200, serbestSubeSayisi = 25, satinalmaSubeSayisi = 40, depoSubeSayisi = 30, pazarlamaSubeSayisi = 30;

extension PersonelYonetimi on Oyun {
  // --- Temel ---

  int get ikTohum => _ikTohumu ??= tohumKar([...sirketAdi.codeUnits, 7]);

  double kisiMaasi(Kisi k) => (k.maas * endeks * haberEtkisi.maas).roundToDouble();
  double kadroMaasi(Iterable<Kisi> l) => l.fold(0.0, (t, k) => t + kisiMaasi(k));
  double get merkezMaasi => kadroMaasi(merkezKadro);
  double fabrikaKadroMaasi(Fabrika f) => kadroMaasi(f.kadro);

  /// Bütün kadronun (şube, fabrika, merkez) aylık maaşı: ay sonu bordrosuyla aynı rakam.
  double get ikToplamMaas =>
      subeler.fold(0.0, (t, s) => t + aylikMaas(s)) + merkezMaasi + fabrikalar.fold(0.0, (t, f) => t + fabrikaKadroMaasi(f));

  int get ikToplamKisi => subeler.fold(0, (t, s) => t + s.kadro.length) + merkezKadro.length + fabrikalar.fold(0, (t, f) => t + f.kadro.length);

  IkEtki get merkezIk => _merkezIk ??= IkEtki.hesapla(merkezKadro);

  List<Kisi> kadroListesi(KadroYeri y) => y.sube?.kadro ?? y.fabrika?.kadro ?? merkezKadro;

  int yerPlaka(KadroYeri y) => y.plaka ?? (subeler.isNotEmpty ? subeler.first.plaka : 34);

  /// Bütün kadro: (yer, kişi).
  Iterable<(KadroYeri, Kisi)> tumKadro() sync* {
    for (final s in subeler) {
      final y = KadroYeri.sube(s);
      for (final k in s.kadro) {
        yield (y, k);
      }
    }
    for (final f in fabrikalar) {
      final y = KadroYeri.fabrika(f);
      for (final k in f.kadro) {
        yield (y, k);
      }
    }
    for (final k in merkezKadro) {
      yield (const KadroYeri.merkez(), k);
    }
  }

  void _kadroDegisti(KadroYeri y) {
    y.sube?.ikYenile();
    y.fabrika?.ikYenile();
    if (y.merkezMi) _merkezIk = null;
    _yonetimiHesapla();
    _bildir();
  }

  /// Gider, yerin kendi gelir tablosuna "maaş" kalemiyle yazılır.
  void _ikGider(KadroYeri y, double tutar) {
    (y.sube?.buAy ?? merkez.last).maas += tutar;
  }

  Set<int> _alinanTohumlar() => {for (final (_, k) in tumKadro()) k.tohum};

  // --- İşe alım ---

  /// Aday havuzu: il ve role göre, bu ay için sabit; [adaylariYenile] ile başka adaylar gelir.
  List<Kisi> adaylar(KadroYeri y, String rol, {int? plaka, int adet = 6}) =>
      adayHavuzu(ikTohum, plaka ?? yerPlaka(y), rol, ay, ikYenileme, adet: adet, alinanlar: _alinanTohumlar());

  void adaylariYenile() {
    ikYenileme++;
    _bildir();
  }

  /// Bu yere bu rol alınamıyorsa nedeni.
  String? iseAlmaSorunu(KadroYeri y, String rol) {
    final r = rolBul(rol);
    if (!r.yerde(y.tip)) return '${r.ad} burada çalışamaz';
    final l = kadroListesi(y);
    if (y.sube != null && l.length >= 14) return 'Şube kadrosu dolu (en çok 14)';
    if (y.fabrika != null && l.length >= 40) return 'Fabrika kadrosu dolu (en çok 40)';
    if (y.merkezMi && l.length >= 80) return 'Merkez kadrosu dolu (en çok 80)';
    if ((rol == 'mudur' || rol == 'fmudur') && l.any((k) => k.rol == rol)) return 'Zaten bir ${r.ad.toLowerCase()} var';
    if (rol == 'genel' && merkezKadro.any((k) => k.rol == 'genel')) return 'Holdingin zaten bir genel müdürü var';
    return null;
  }

  /// İşe alım masrafı: aylık maaşın %25'i (yöneticide %50'si).
  double iseAlimMasrafi(Kisi aday) => (kisiMaasi(aday) * (aday.rolu.rutbe == 1 ? 0.5 : 0.25)).roundToDouble();

  bool kisiIseAl(KadroYeri y, Kisi aday) => _kalemle('personel', () {
    if (iseAlmaSorunu(y, aday.rol) != null) return false;
    if (_alinanTohumlar().contains(aday.tohum)) return false;
    final m = iseAlimMasrafi(aday);
    if (!_ode(m)) return false;
    _ikGider(y, m);
    aday.mutluluk = 70;
    if (aday.rol == 'bolge') aday.kapsam = 'b:${(y.sube ?? subeler.first).il.bolge}';
    kadroListesi(y).add(aday);
    if (aday.rol == 'fmudur' && y.fabrika != null) y.fabrika!.otoTedarik = true;
    _kadroDegisti(y);
    return true;
  });

  /// İşten çıkarma: yarım aylık tazminat.
  double tazminat(Kisi k) => (kisiMaasi(k) * 0.5).roundToDouble();

  bool kisiCikar(KadroYeri y, Kisi k) => _kalemle('personel', () {
    final l = kadroListesi(y);
    if (!l.contains(k)) return false;
    final t = tazminat(k);
    if (!_ode(t)) return false;
    _ikGider(y, t);
    l.remove(k);
    // Kalanlar tedirgin olur.
    for (final x in l) {
      x.mutluluk = max(0, x.mutluluk - 3);
    }
    _kadroDegisti(y);
    return true;
  });

  // --- Maaş, terfi, eğitim, prim ---

  /// Zam: ayda bir kez, en çok %50. Maaş artar, mutluluk yükselir.
  bool maasArtir(KadroYeri y, Kisi k, double oran) {
    if (oran <= 0 || oran > 0.5 || k.sonZam == ay || !kadroListesi(y).contains(k)) return false;
    k
      ..maas = (k.maas * (1 + oran) * 100).round() / 100
      ..mutluluk = min(100, k.mutluluk + oran * 90)
      ..sonZam = ay;
    _kadroDegisti(y);
    return true;
  }

  String? terfiSorunu(KadroYeri y, Kisi k) {
    final hedef = terfiYolu[k.rol];
    if (hedef == null) return 'Üst görev yok';
    final r = rolBul(hedef);
    if (k.tecrube < r.minTecrube) return '${r.minTecrube} ay tecrübe gerekir';
    if (k.egitim < r.minEgitim) return '${egitimAdlari[r.minEgitim]} eğitimi gerekir';
    if (!r.yerde(y.tip)) {
      if (!r.yerde(yerMerkez)) return '${r.ad} burada çalışamaz';
      if (merkezKadro.length >= 80) return 'Merkez kadrosu dolu';
    } else if ((hedef == 'mudur' || hedef == 'fmudur') && kadroListesi(y).any((x) => x.rol == hedef)) {
      return 'Zaten bir ${r.ad.toLowerCase()} var';
    }
    if (hedef == 'genel' && merkezKadro.any((x) => x.rol == 'genel')) return 'Holdingin zaten bir genel müdürü var';
    return null;
  }

  /// Terfi: yeni görev (gerekirse merkeze geçiş), en az %12 zam, daha yüksek mutluluk.
  bool terfiEt(KadroYeri y, Kisi k) {
    if (!kadroListesi(y).contains(k) || terfiSorunu(y, k) != null) return false;
    final r = rolBul(terfiYolu[k.rol]!);
    final bolge = y.sube?.il.bolge ?? y.fabrika?.il.bolge;
    k
      ..rol = r.id
      ..maas = max(k.maas * 1.12, (piyasaMaasi(r.id, yerPlaka(y)) * k.kalite / 100).round() * 100.0)
      ..mutluluk = min(100, k.mutluluk + 10)
      ..verim = min(1.6, k.verim + 0.02)
      ..sonZam = ay
      ..ayar = 0
      ..kapsam = r.id == 'bolge' && bolge != null ? 'b:$bolge' : '';
    if (!r.yerde(y.tip)) {
      kadroListesi(y).remove(k);
      merkezKadro.add(k);
      _merkezIk = null;
    }
    if (r.id == 'fmudur' && y.fabrika != null) y.fabrika!.otoTedarik = true;
    _kadroDegisti(y);
    _haber('🎖️', '${k.ad} ${r.ad} oldu.');
    return true;
  }

  double kisiEgitimUcreti(Kisi k) => (kisiMaasi(k) * 1.2 / 100).round() * 100.0;

  String? egitimSorunu(Kisi k) {
    if (k.egitimde) return 'Bu ay zaten eğitimde';
    if (k.yet.every((y) => y >= 5) && k.egitim >= 4 && k.verim >= 1.5) return 'Öğrenecek bir şey kalmadı';
    return null;
  }

  /// Eğitim: asıl yetenek (doluysa en düşük) +1, verim +0,02, her 3 eğitimde bir eğitim seviyesi; ay sonuna kadar yarı verimle çalışır.
  bool egitimVer(KadroYeri y, Kisi k) => _kalemle('personel', () {
    if (!kadroListesi(y).contains(k) || egitimSorunu(k) != null) return false;
    final u = kisiEgitimUcreti(k);
    if (!_ode(u)) return false;
    _ikGider(y, u);
    var i = k.rolu.yetenek.clamp(0, 2);
    if (k.yet[i] >= 5) {
      i = k.yet.indexOf(k.yet.reduce(min));
    }
    if (k.yet[i] < 5) k.yet[i]++;
    k
      ..verim = min(1.5, k.verim + 0.02)
      ..egitimSayisi += 1
      ..egitimde = true
      ..mutluluk = min(100, k.mutluluk + 6);
    if (k.egitimSayisi % 3 == 0 && k.egitim < 4) k.egitim++;
    _kadroDegisti(y);
    return true;
  });

  double primTutari(Kisi k, double maasKati) => (kisiMaasi(k) * maasKati).roundToDouble();

  /// Prim: [maasKati] aylık maaş kadar; mutluluk hemen yükselir, etkisi birkaç gün sürer.
  bool primVer(KadroYeri y, Kisi k, double maasKati) => _kalemle('personel', () {
    if (maasKati <= 0 || maasKati > 3 || !kadroListesi(y).contains(k)) return false;
    final t = primTutari(k, maasKati);
    if (!_ode(t)) return false;
    _ikGider(y, t);
    k
      ..mutluluk = min(100, k.mutluluk + 14 * maasKati)
      ..prim += 10 * maasKati;
    _kadroDegisti(y);
    return true;
  });

  // --- Toplu işlemler (yüzlerce şube için) ---

  /// Verilen kişilere prim verir; para bitince durur. Döndürdüğü: prim alan sayısı.
  int topluPrim(Iterable<(KadroYeri, Kisi)> l, double maasKati) => _kalemle('personel', () {
    var n = 0;
    for (final (y, k) in [...l]) {
      final t = primTutari(k, maasKati);
      if (!_ode(t)) break;
      _ikGider(y, t);
      k
        ..mutluluk = min(100, k.mutluluk + 14 * maasKati)
        ..prim += 10 * maasKati;
      y.sube?.ikYenile();
      y.fabrika?.ikYenile();
      n++;
    }
    _kadroDegisti(const KadroYeri.merkez());
    return n;
  });

  int topluMaasArtir(Iterable<(KadroYeri, Kisi)> l, double oran) {
    var n = 0;
    for (final (y, k) in [...l]) {
      if (oran <= 0 || oran > 0.5 || k.sonZam == ay) continue;
      k
        ..maas = (k.maas * (1 + oran) * 100).round() / 100
        ..mutluluk = min(100, k.mutluluk + oran * 90)
        ..sonZam = ay;
      y.sube?.ikYenile();
      n++;
    }
    _kadroDegisti(const KadroYeri.merkez());
    return n;
  }

  /// Rolü eksik şubelere, kendi ilinin havuzundan en iyi (etkin/maaş) adayı alır. Döndürdüğü: işe alınan sayısı.
  int eksikRolAta(Iterable<Sube> hedefler, String rol) {
    var n = 0;
    for (final s in [...hedefler]) {
      final y = KadroYeri.sube(s);
      if (s.ik.var_(rol) || iseAlmaSorunu(y, rol) != null) continue;
      final l = adaylar(y, rol)
        ..sort((a, b) => (b.etkin / b.maas).compareTo(a.etkin / a.maas));
      for (final a in l) {
        if (kisiIseAl(y, a)) {
          n++;
          break;
        }
      }
    }
    return n;
  }

  /// Kapsamdaki şubeler için merkezde yönetici ataması: kapsam ve ayar değişir.
  void yoneticiAyarla(Kisi k, {String? kapsam, int? ayar}) {
    if (kapsam != null) k.kapsam = kapsam;
    if (ayar != null) k.ayar = ayar;
    _merkezIk = null;
    _bildir();
  }

  // --- Kapsam ---

  bool _kapsamda(String kapsam, Sube s) {
    if (kapsam.isEmpty) return true;
    if (kapsam.startsWith('m:')) return s.meslekAdi == kapsam.substring(2);
    if (kapsam.startsWith('b:')) return s.il.bolge == kapsam.substring(2);
    return true;
  }

  /// Kapsama giren şubeler.
  List<Sube> kapsamSubeleri(String kapsam) => [
        for (final s in subeler)
          if (_kapsamda(kapsam, s)) s
      ];

  // --- Yönetim yükü: küçük dükkân ile holding farkı ---

  /// Yöneticilerin toplam şube kapasitesi: sahibi 25 şubeye bakar; her bölge müdürü +25, genel müdür +200 (etkinle çarpılır).
  double get yonetimKapasitesi {
    var k = serbestSubeSayisi.toDouble();
    for (final x in merkezKadro) {
      if (x.rol == 'bolge') k += bolgeSubeSayisi * min(1.2, x.etkin);
      if (x.rol == 'genel') k += genelSubeSayisi * min(1.2, x.etkin);
    }
    return k;
  }

  double get yonetimYuku => (subeler.length + 3 * fabrikalar.length).toDouble();

  void _yonetimiHesapla() {
    final yuk = yonetimYuku, kap = yonetimKapasitesi;
    ikAsim = yuk <= kap ? 0 : (yuk - kap) / yuk;
    for (final s in subeler) {
      s.ikYonetim = max(0.6, 1 - 0.4 * ikAsim * (s.ik.var_('mudur') || magazaMudurlu(s) ? 0.5 : 1));
    }
    _ikOtoVar = merkezKadro.any((k) => _otoRolleri.contains(k.rol)) ||
        subeler.any((s) => s.ik.var_('satinalma') || s.ik.var_('depo') || s.ik.var_('pazarlama'));
  }

  /// Merkez ya da yerel muhasebecisi olan şubeler (merkez muhasebecisi 30 şubeye bakar).
  Set<Sube> _muhasebeliler() {
    final r = <Sube>{for (final s in subeler) if (s.ik.var_('muhasebeci')) s, ...kurulSubeleri('mali')};
    for (final k in merkezKadro) {
      if (k.rol != 'muhasebeci') continue;
      var kalan = (30 * min(1.2, k.etkin)).ceil();
      for (final s in subeler) {
        if (kalan <= 0) break;
        if (!r.contains(s) && _kapsamda(k.kapsam, s)) {
          r.add(s);
          kalan--;
        }
      }
    }
    return r;
  }

  /// Şoförlerin teslimat süresini kısaltması: her şoför %4 (en çok %20).
  double get soforSureCarpani {
    var e = merkezIk.e('sofor');
    for (final s in subeler) {
      e += s.ik.e('sofor');
    }
    return 1 - min(0.2, 0.04 * e);
  }

  // --- Günlük hesap ---

  double _mutlulukHedefi(Kisi k, int plaka, {required bool yetersiz, required bool yonetici}) {
    final oran = (k.maas / max(1.0, k.beklenenMaas(plaka))).clamp(0.5, 1.5);
    var h = 70 + 80 * (oran - 1).clamp(-0.5, 0.5) + k.prim;
    if (yetersiz) h -= 8;
    if (yonetici && k.rolu.rutbe == 0) h += 3;
    return h.clamp(0.0, 100.0);
  }

  /// Kişinin günü: mutluluk hedefe yaklaşır; uzun süre mutsuzsa istifa eder. Döndürdüğü: istifa etti mi.
  bool _kisiGunu(Kisi k, int plaka, {required bool yetersiz, required bool yonetici}) {
    final hedef = _mutlulukHedefi(k, plaka, yetersiz: yetersiz, yonetici: yonetici);
    k.mutluluk = (k.mutluluk + (hedef - k.mutluluk) * 0.06).clamp(0.0, 100.0);
    k.prim *= 0.92;
    if (k.mutluluk < 30) {
      k.mutsuzGun++;
    } else {
      k.mutsuzGun = max(0, k.mutsuzGun - 2);
    }
    return k.mutsuzGun >= 10 && (k.mutluluk < 15 || _ikR.nextDouble() < 0.3);
  }

  void _istifalar(KadroYeri y, String ad) {
    final l = kadroListesi(y);
    final gidenler = <Kisi>[];
    final yetersiz = y.sube != null && y.sube!.ik.eksik > 0;
    final yonetici = l.any((k) => k.rol == 'mudur' || k.rol == 'fmudur');
    final plaka = yerPlaka(y);
    for (final k in l) {
      if (_kisiGunu(k, plaka, yetersiz: yetersiz, yonetici: yonetici)) gidenler.add(k);
    }
    if (gidenler.isEmpty) return;
    for (final k in gidenler) {
      l.remove(k);
      _haber('🚪', '${k.ad} (${gorevAdi(k.rol, y.sube?.meslek)}, $ad) mutsuzluktan istifa etti.');
    }
    y.sube?.ikYenile();
    y.fabrika?.ikYenile();
    if (y.merkezMi) _merkezIk = null;
  }

  void _ikGunu() {
    for (final s in subeler) {
      if (s.kadro.isNotEmpty) _istifalar(KadroYeri.sube(s), s.ad);
      s.ikYenile();
      _hirsizlik(s);
    }
    for (final f in fabrikalar) {
      if (f.kadro.isNotEmpty) _istifalar(KadroYeri.fabrika(f), f.ad);
      _fabrikaIkGunu(f);
    }
    if (merkezKadro.isNotEmpty) _istifalar(const KadroYeri.merkez(), 'merkez');
    _merkezIk = null;
    _yonetimiHesapla();
    if (!_ikOtoVar) return;
    _pazarlamaGunu();
    _depoGorevlileriGunu();
    _finansGunu();
    if (bugun % 7 == 0) _bolgeFiyatGunu();
  }

  /// Fabrika işçilerinin günü: zam/prim/kadro eksikliği mutluluğu belirler; mutsuzlar ayrılır; üretime etkisi hesaplanır.
  void _fabrikaIkGunu(Fabrika f) {
    var h = 70 + 60 * f.isciZam.clamp(0.0, 0.5) + f.isciPrim;
    if (f.isci < f.gerekenIsci) h -= 6;
    if (f.ik.var_('fmudur')) h += 4;
    f.isciMutluluk = (f.isciMutluluk + (h.clamp(0.0, 100.0) - f.isciMutluluk) * 0.06).clamp(0.0, 100.0);
    f.isciPrim *= 0.92;
    if (f.isciMutluluk < 25 && f.isci > 0) {
      final gidenSayi = max(1, (f.isci * 0.03).floor());
      f.isci = max(0, f.isci - gidenSayi);
      _haber('🚪', '${f.ad}: mutsuz $gidenSayi işçi istifa etti.');
    }
    _fabrikaIkVerimi(f);
  }

  /// Üretime etkisi: işçi mutluluğu, usta işçiler, fabrika müdürü, güvenlik.
  void _fabrikaIkVerimi(Fabrika f) {
    f.ikYenile();
    final usta = f.ik.e('uretim');
    f.ikVerim = mutlulukCarpani(f.isciMutluluk) *
        (1 + min(0.25, 0.04 * usta)) *
        (1 + 0.06 * min(1.2, f.ik.enIyi['fmudur'] ?? 0)) *
        (f.ik.var_('guvenlik') ? 1.01 : 1.0);
  }

  /// Fabrika işçilerine zam: standart maaşın üstüne oran eklenir (kalıcı), mutluluk yükselir.
  bool fabrikaZam(Fabrika f, double oran) {
    if (oran <= 0 || f.isciZam + oran > 0.5 + 1e-9) return false;
    f.isciZam += oran;
    f.isciMutluluk = min(100, f.isciMutluluk + oran * 90);
    _bildir();
    return true;
  }

  double fabrikaPrimTutari(Fabrika f, double maasKati) => (f.isci * isciMaasi(f) * maasKati).roundToDouble();

  bool fabrikaPrim(Fabrika f, double maasKati) => _kalemle('personel', () {
    final t = fabrikaPrimTutari(f, maasKati);
    if (t <= 0 || !_ode(t)) return false;
    merkez.last.maas += t;
    f.isciMutluluk = min(100, f.isciMutluluk + 14 * maasKati);
    f.isciPrim += 10 * maasKati;
    _bildir();
    return true;
  });

  /// Büyük şubelerde güvenlik yoksa ara sıra hırsızlık olur: mal stoktan düşer, değeri satılan malın maliyetine yazılır.
  void _hirsizlik(Sube s) {
    if (s.seviye < 2 || s.stok < 50) return;
    final olasilik = s.ik.var_('guvenlik') ? 0.008 : 0.03 * (s.seviye - 1);
    if (_ikR.nextDouble() >= olasilik) return;
    final adet = (s.stok * (0.01 + 0.02 * _ikR.nextDouble())).floorToDouble();
    if (adet < 1) return;
    _stokEsitle(s);
    final raf = s.raftakiler.toSet();
    final w = <int, double>{
      for (final i in raf)
        if (s.urunStok.miktar(i) > 1e-9) i: 1.0
    };
    final alinan = s.urunStok.cekKarisik(adet, w, izinli: raf);
    final zarar = alinan.fold(0.0, (t, p) => t + p.miktar * p.maliyet);
    if (zarar <= 0) return;
    s.buAy.smm += zarar;
    _subeStokGuncelle(s);
    if (zarar > 20000 * endeks) _haber('🕵️', '${s.ad}: hırsızlık, ${tl(zarar)} değerinde mal kayboldu. Güvenlik görevlisi bunu azaltır.');
  }

  // --- Otomasyon (5 saniyede bir) ---

  void _ikOto(double sn) {
    _ikOtoSayac += sn;
    if (_ikOtoSayac < 5) return;
    _ikOtoSayac = 0;
    if (!_ikOtoVar || subeler.isEmpty) return;
    final gorevler = <_OtoGorev>[];
    // Satın alma uzmanının ayarı tedarik tercihidir; bölge müdürünün ayarı fiyat politikasıdır (siparişte en ucuz seçilir).
    for (final k in merkezKadro) {
      if (k.rol == 'satinalma') gorevler.add(_OtoGorev(k.kapsam, k.ayar, (satinalmaSubeSayisi * min(1.2, k.etkin)).ceil()));
    }
    for (final k in merkezKadro) {
      if (k.rol == 'bolge') gorevler.add(_OtoGorev(k.kapsam, 0, (bolgeSubeSayisi * min(1.2, k.etkin)).ceil()));
    }
    final genel = merkezKadro.where((k) => k.rol == 'genel').toList();
    for (final g in genel) {
      gorevler.add(_OtoGorev('', 0, (genelSubeSayisi * min(1.2, g.etkin)).ceil()));
    }
    final n = subeler.length;
    _ikImlec = (_ikImlec + 1) % max(1, n);
    for (var j = 0; j < n; j++) {
      final s = subeler[(j + _ikImlec) % n];
      if (!s.otoSiparis || s.ik.var_('mudur')) continue;
      if (s.ik.var_('satinalma')) {
        _satinalmaCalisir(s, s.kadro.firstWhere((k) => k.rol == 'satinalma').ayar);
        continue;
      }
      if (s.ik.var_('depo')) _depodanSevk(s);
      for (final g in gorevler) {
        if (g.kalan <= 0 || !_kapsamda(g.kapsam, s)) continue;
        g.kalan--;
        _satinalmaCalisir(s, g.tercih);
        break;
      }
    }
  }

  /// Depodan dükkâna sevk (stok azaldıysa).
  bool _depodanSevk(Sube s) {
    final yolda = yoldaSube(s);
    if (s.stok + yolda >= s.kapasite * 0.35) return false;
    final ihtiyac = (s.kapasite - s.stok - yolda).floorToDouble();
    if (ihtiyac < 1) return false;
    final depolu = depolar.where((d) => d.adet(s.meslekAdi) >= min(ihtiyac, s.paletBasi)).toList()
      ..sort((a, b) => mesafe(a.plaka, s.plaka).compareTo(mesafe(b.plaka, s.plaka)));
    return depolu.isNotEmpty && sevkEt(depolu.first, s, min(ihtiyac, depolu.first.adet(s.meslekAdi)), otomatik: true);
  }

  /// Satın alma uzmanı: tercih 0 en ucuz (müdürle aynı), 1 en güvenilir firma, 2 en kaliteli firma. Önce depodan.
  void _satinalmaCalisir(Sube s, int tercih) {
    if (tercih <= 0 || _kuralVar(s)) {
      _mudurCalisir(s);
      return;
    }
    if (!s.otoSiparis || mkTedarikGerekmez(s)) return;
    final yolda = yoldaSube(s);
    if (s.stok + yolda >= s.kapasite * 0.35) return;
    if (_depodanSevk(s)) return;
    final ihtiyac = (s.kapasite - s.stok - yolda).floorToDouble();
    if (ihtiyac < 1) return;
    final m = s.meslek;
    final h = Hedef.sube(s);
    final firmalar = tedarikcileri(m).toList()
      ..sort((a, b) {
        final c = tercih == 1 ? b.guvenilirlik.compareTo(a.guvenilirlik) : b.kalite.compareTo(a.kalite);
        return c != 0 ? c : b.guvenilirlik.compareTo(a.guvenilirlik);
      });
    for (final f in firmalar.take(3)) {
      final a = ihtiyac.clamp(f.minAdet(m), max(f.minAdet(m), f.maksAdet(m))).floorToDouble();
      final t = firmaTeklifi(f, m, hedefPlaka: s.plaka, adet: a);
      if (teklifSorunu(t, h) == null && siparisVer(t, h, otomatik: true)) return;
    }
    _mudurCalisir(s);
  }

  /// Depo görevlileri: merkezdekiler otomatik olmayan depoları doldurur; şubedekiler kendi dükkânına sevk eder.
  void _depoGorevlileriGunu() {
    var depoHakki = 0;
    for (final k in merkezKadro) {
      if (k.rol == 'depo') depoHakki += (3 * min(1.2, k.etkin)).ceil();
    }
    if (merkezKadro.any((k) => k.rol == 'genel')) depoHakki += 3;
    for (final d in depolar) {
      if (d.otomatik || depoHakki <= 0) continue;
      depoHakki--;
      _depoCalisir(d);
    }
    for (final k in merkezKadro) {
      if (k.rol != 'depo') continue;
      var kalan = (depoSubeSayisi * min(1.2, k.etkin)).ceil();
      for (final s in subeler) {
        if (kalan <= 0) break;
        if (!_kapsamda(k.kapsam, s) || s.ik.var_('depo')) continue;
        kalan--;
        _depodanSevk(s);
      }
    }
  }

  /// Pazarlama uzmanları: kapsamdaki şubelerde reklam bitince, getirisi maliyetini karşılıyorsa yenisini başlatır.
  void _pazarlamaGunu() {
    final gorevler = <_OtoGorev>[];
    for (final k in merkezKadro) {
      if (k.rol == 'pazarlama') gorevler.add(_OtoGorev(k.kapsam, k.ayar, (pazarlamaSubeSayisi * min(1.2, k.etkin)).ceil()));
    }
    for (final k in merkezKadro) {
      if (k.rol == 'genel') gorevler.add(_OtoGorev('', 0, (40 * min(1.2, k.etkin)).ceil()));
    }
    for (final s in subeler) {
      if (reklamEtkisi(s) > 0) continue;
      int? tercih;
      if (s.ik.var_('pazarlama')) {
        tercih = s.kadro.firstWhere((k) => k.rol == 'pazarlama').ayar;
      } else {
        for (final g in gorevler) {
          if (g.kalan > 0 && _kapsamda(g.kapsam, s)) {
            g.kalan--;
            tercih = g.tercih;
            break;
          }
        }
      }
      if (tercih == null) continue;
      final r = reklamlar[tercih.clamp(0, reklamlar.length - 1)];
      if (reklamKarliMi(s, r)) reklamVer(s, r);
    }
  }

  /// Reklamın süresince getireceği ek ciro maliyetinin %80'ini karşılıyor ve kasada maliyetin 3 katı var mı.
  bool reklamKarliMi(Sube s, Reklam r) {
    final u = reklamUcreti(s, r);
    final ek = satisHizi(s) * netFiyat(s) * r.gun * gunSuresi * r.etki;
    return ek >= u * 0.8 && para >= u * 3;
  }

  /// Bölge müdürleri haftada bir fiyatları talebe göre %2 oynatır (ürün bazlı özel fiyatı olmayan şubelerde).
  void _bolgeFiyatGunu() {
    final gorevler = <_OtoGorev>[];
    for (final k in merkezKadro) {
      if (k.rol == 'bolge' && k.ayar == 1) gorevler.add(_OtoGorev(k.kapsam, 1, (bolgeSubeSayisi * min(1.2, k.etkin)).ceil()));
    }
    if (gorevler.isEmpty) return;
    for (final s in subeler) {
      if (s.fiyatlar.isNotEmpty) continue;
      for (final g in gorevler) {
        if (g.kalan <= 0 || !_kapsamda(g.kapsam, s)) continue;
        g.kalan--;
        if (kapasiteDolu(s) && s.memnuniyet > 2.8) {
          s.fiyatCarpani = min(1.5, s.fiyatCarpani + 0.02);
        } else if (s.bosOrani > 0.15 || s.memnuniyet < 2.5) {
          s.fiyatCarpani = max(0.7, s.fiyatCarpani - 0.02);
        }
        break;
      }
    }
  }

  /// Aylık sabit gider tahmini (kira, fatura, maaş, depo, kredi taksiti).
  double get aylikSabitGider {
    var t = subeler.fold(0.0, (u, s) => u + aylikKira(s) + aylikFatura(s) + aylikMaas(s));
    t += depolar.fold(0.0, (u, d) => u + depoGideri(d));
    t += merkezMaasi + fabrikalar.fold(0.0, (u, f) => u + fabrikaKadroMaasi(f) + fabrikaMaasi(f) + fabrikaKirasi(f));
    return t + banka.aylikTaksit;
  }

  /// Finans müdürü (yoksa genel müdür): nakit tamponu, fazla parayı mevduata, vade ve taksit için gerekeni mevduattan,
  /// pahalı krediyi erken kapatma. Ayar: tampon = (1 + ayar) aylık gider (genel müdürde 2).
  void _finansGunu() => _kalemle('menkul', () {
    final fm = merkezKadro.where((k) => k.rol == 'finans').toList();
    final gm = merkezKadro.where((k) => k.rol == 'genel').toList();
    if (fm.isEmpty && gm.isEmpty) return;
    final tamponAy = fm.isNotEmpty ? 1 + fm.first.ayar.clamp(0, 3) : 2;
    final gider = aylikSabitGider;
    final tampon = gider * tamponAy;
    // 1) Yaklaşan ticari borç ve ay sonu ödemeleri için mevduattan para çek.
    var gerek = 0.0;
    for (final b in ticariBorclar) {
      if (b.vadeGunu - bugun <= 2) gerek += b.tutar;
    }
    // Ödeme günlerinden (ayın 5'i, 15'i ve sonu) hemen önce.
    final g = bugun % 30;
    if (g >= 27 || g == 2 || g == 3 || g == 12 || g == 13) gerek += gider;
    if (gerek > para && banka.mevduat > 1) {
      mevduatCek(min(banka.mevduat, gerek - para + 1));
    }
    // 2) Fazla nakdi mevduata yatır.
    if (para > tampon * 2 && tampon > 0) {
      final t = (para - tampon * 1.5).floorToDouble();
      if (t >= 1000) {
        para -= t;
        banka.mevduataYatir(t);
      }
    }
    // 3) Mevduat bol ise, mevduat faizinden belirgin pahalı krediyi erken kapat.
    for (final k in [...banka.krediler]) {
      if (k.faiz < banka.mevduatFaizi + 0.05) continue;
      final t = banka.kapatmaTutari(k);
      if (para + banka.mevduat < t + tampon) continue;
      if (para < t) mevduatCek(t - para + 1);
      if (krediKapat(k)) break;
    }
  });

  // --- Bordro ve aylık ---

  /// Merkez ve fabrika kadrosunun maaşı ay sonunda merkezi gelir tablosuna yazılır (şubelerinki kendi tablosuna).
  void _ikBordro(AySonu o, double kmh) {
    final m = merkezMaasi;
    if (m > 0) {
      if (para - m >= -kmh) {
        para -= m;
        merkez.last.maas += m;
        o.maas += m;
      } else {
        o.ayrilan += merkezKadro.length;
        merkezKadro.clear();
        _merkezIk = null;
        _haber('⚠️', 'Merkez kadrosunun maaşı ödenemedi, yöneticiler ayrıldı.');
      }
    }
    for (final f in fabrikalar) {
      final x = fabrikaKadroMaasi(f);
      if (x <= 0) continue;
      if (para - x >= -kmh) {
        para -= x;
        merkez.last.maas += x;
        o.maas += x;
      } else {
        o.ayrilan += f.kadro.length;
        f.kadro.clear();
        f.ikYenile();
        _haber('⚠️', '${f.ad}: yönetici ve usta maaşları ödenemedi, ayrıldılar.');
      }
    }
  }

  void _ikAyi() {
    for (final (_, k) in tumKadro()) {
      k.tecrube++;
      k.egitimde = false;
    }
    ikYenileme = 0;
    for (final s in subeler) {
      s.ikYenile();
    }
    for (final f in fabrikalar) {
      f.ikYenile();
    }
    _merkezIk = null;
  }

  // --- Kayıt ---

  Map<String, dynamic> _ikKaydi() => {
        if (merkezKadro.isNotEmpty || _ikTohumu != null)
          'ik': {
            if (merkezKadro.isNotEmpty) 'mk': [for (final k in merkezKadro) k.toJson()],
            if (_ikTohumu != null) 'it': _ikTohumu,
            if (ikYenileme > 0) 'yn': ikYenileme,
          },
      };

  void _ikYukle(Map<String, dynamic> j) {
    final x = j['ik'];
    if (x is Map) {
      _ikTohumu = (x['it'] as num?)?.toInt();
      ikYenileme = (x['yn'] as num?)?.toInt() ?? 0;
      merkezKadro
        ..clear()
        ..addAll([for (final e in (x['mk'] as List? ?? const [])) ?Kisi.fromJson(e)]);
    }
    _merkezIk = null;
    for (final f in fabrikalar) {
      _fabrikaIkVerimi(f);
    }
    _yonetimiHesapla();
  }
}
