// Yönetim kurulu, oyun tarafı (Oyun sınıfının parçası).
part of 'game.dart';

extension KurulOps on Oyun {
  int kurulSayisi(String id) => kurul[id] ?? 0;

  KurulGorevi kurulGorevi(String id) => id.startsWith('magaza:')
      ? KurulGorevi(id, '${id.substring(7)} Müdürü', '${id.substring(7)} dükkanlarının siparişini yönetir, memnuniyeti artırır.', magazaMudurUcreti, magazaMudurKapasitesi)
      : kurulGorevleri.firstWhere((g) => g.id == id);

  /// Sabit görevler ve sahip olunan her sektörün mağaza müdürlüğü.
  List<KurulGorevi> get kurulListesi => [
        for (final m in {for (final s in subeler) s.meslekAdi}) kurulGorevi(magazaMudurKimligi(m)),
        ...kurulGorevleri,
      ];

  int kurulKapasitesi(String id) => kurulSayisi(id) * kurulGorevi(id).kapasite;
  double kurulUcreti(String id) => (kurulGorevi(id).ucret * endeks).roundToDouble();

  /// Müdürün baktığı dükkanlar (açılış sırasıyla, kapasite kadar).
  List<Sube> kurulSubeleri(String id) {
    final n = kurulKapasitesi(id);
    if (n <= 0) return const [];
    final meslek = id.startsWith('magaza:') ? id.substring(7) : null;
    return subeler.where((s) => meslek == null || s.meslekAdi == meslek).take(n).toList();
  }

  bool kurulBakar(String id, Sube s) => kurulSayisi(id) > 0 && kurulSubeleri(id).contains(s);
  bool magazaMudurlu(Sube s) => kurulBakar(magazaMudurKimligi(s.meslekAdi), s);

  /// Dükkanın kendi müdürü ya da Yönetim Kurulu'ndaki sektör müdürü.
  bool mudurVar(Sube s) => s.var_('mudur') || magazaMudurlu(s);

  /// Bir kez ödenir; aynı görevden yeniden tutmak kapasiteyi artırır.
  bool kurulaAl(String id) => _kalemle('personel', () {
    final u = kurulUcreti(id);
    if (!_ode(u)) return false;
    merkez.last.maas += u;
    kurul[id] = kurulSayisi(id) + 1;
    _yonetimiHesapla();
    _kurulGunu();
    _bildir();
    return true;
  });

  void _kurulGunu() {
    if (kurul.isEmpty) return;
    for (final s in kurulSubeleri('ik')) {
      for (final rol in ['kasiyer', if (s.seviye >= 2) 'satis', if (s.seviye >= 3) 'guvenlik']) {
        // Kasa ay sonu giderlerini karşılamıyorsa yeni maaş yükü alınmaz.
        if (para > aylikSabitGider && !s.ik.var_(rol)) eksikRolAta([s], rol);
      }
    }
    for (final s in kurulSubeleri('pazarlama')) {
      if (reklamEtkisi(s) > 0) continue;
      for (final r in reklamlar) {
        if (reklamKarliMi(s, r) && reklamVer(s, r)) break;
      }
    }
    if (kurulSayisi('depo') > 0) {
      for (final d in depolar) {
        if (!d.otomatik) _kalemle('alim', () => _depoCalisir(d));
      }
      for (final s in kurulSubeleri('depo')) {
        _kalemle('alim', () => _depodanSevk(s));
      }
    }
    for (final f in fabrikalar.take(kurulKapasitesi('uretim'))) {
      f.otoTedarik = true;
    }
  }

  /// Kasa darken küçük parti alır. Sade modda kasa yetmese de alınır: mal satıldıkça kasa toparlanır,
  /// oyun "para yok, mal yok, satış yok" döngüsünde tıkanmaz.
  void _darAlim(Sube s) {
    final yolda = yoldaSube(s);
    if (s.stok + yolda >= s.kapasite * 0.25) return;
    final adet = (s.kapasite * 0.4 - s.stok - yolda).floorToDouble();
    if (adet < 1 || _depodanSevk(s)) return;
    final h = Hedef.sube(s);
    _veresiye = sadeMod;
    try {
      for (final t in teklifler(s.meslek, s.plaka, adet, adetSiniri: 3)) {
        if (siparisVer(t, h, otomatik: true)) break;
      }
    } finally {
      _veresiye = false;
    }
  }
}
