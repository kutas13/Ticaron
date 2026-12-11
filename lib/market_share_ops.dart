// G07: Pazar payı, oyun tarafı. Oyuncunun il x sektör özetini üretir (sunucuya gidecek),
// gerçek oyunculardan gelen önbelleği şubelerin müşteri payına (Sube.rakipEtki) uygular.
// Oyun sınıfının parçası.
part of 'game.dart';

extension PazarPayiOps on Oyun {
  /// Şubenin aylık satış hacmi (KDV hariç): geçen ayın tamamı, yoksa bu ayın gidişatı.
  double subeAylikSatis(Sube s) {
    if (s.hesaplar.length >= 2) return max(0.0, s.hesaplar[s.hesaplar.length - 2].gelir);
    final oran = max(1 / 30, aydaGecen / aySuresi);
    return max(0.0, s.buAy.gelir / oran);
  }

  /// Oyuncunun şubesi olan hücreler.
  Set<int> get pazarHucrelerim => {for (final s in subeler) hucreAnahtari(s.plaka, sektorNo(s.meslek.sektor))};

  /// Oyuncunun faaliyet gösterdiği sektörler (sektör numarası).
  Set<int> get pazarSektorlerim => {for (final s in subeler) sektorNo(s.meslek.sektor)};

  bool pazarIlLideri(int il, int sk) => ilLideriMi(pazar.hucre(il, sk));
  bool pazarTurkiyeLideri(int sk) => pazar.turkiye[sk]?.gercekLider ?? false;

  /// İl ve Türkiye liderlikleri (yalnızca gerçek rakip varken sayılır).
  int get pazarIlLiderlikSayisi => pazarHucrelerim.where((a) => ilLideriMi(pazar.hucreler[a])).length;
  int get pazarTurkiyeLiderlikSayisi => pazarSektorlerim.where(pazarTurkiyeLideri).length;

  /// Oyuncunun il x sektör özeti. Şube sayısı, satış hacmi, fiyat endeksi ve marka puanı; nakit, borç yok.
  List<PazarSatiri> pazarOzeti() {
    final gruplar = <int, List<Sube>>{};
    for (final s in subeler) {
      gruplar.putIfAbsent(hucreAnahtari(s.plaka, sektorNo(s.meslek.sektor)), () => []).add(s);
    }
    final zincir = <int, int>{};
    for (final s in subeler) {
      final sk = sektorNo(s.meslek.sektor);
      zincir[sk] = (zincir[sk] ?? 0) + 1;
    }
    final sonuc = <PazarSatiri>[];
    for (final e in gruplar.entries) {
      final l = e.value;
      final il = e.key ~/ 100, sk = e.key % 100;
      var satis = 0.0, fiyatT = 0.0, agirlik = 0.0, memT = 0.0, reklam = 0;
      for (final s in l) {
        final h = subeAylikSatis(s);
        satis += h;
        final w = max(1.0, h);
        fiyatT += ortCarpan(s) * s.mkFiyat * w;
        agirlik += w;
        memT += s.memnuniyet;
        if (reklamEtkisi(s) > 0 || s.kmpTalep > 1.02) reklam++;
      }
      final marka = markaPuani(
        memnuniyet: memT / l.length,
        reklamOrani: reklam / l.length,
        zincirSube: zincir[sk] ?? l.length,
        ilLideri: pazarIlLideri(il, sk),
        turkiyeLideri: pazarTurkiyeLideri(sk),
      );
      sonuc.add(PazarSatiri(il, sk, l.length, satis, fiyatT / agirlik, marka));
    }
    sonuc.sort((a, b) => hucreAnahtari(a.il, a.sk).compareTo(hucreAnahtari(b.il, b.sk)));
    return sonuc.take(400).toList();
  }

  /// Önbellekteki gerçek rakip verisini şubelere uygular (günde bir ve veri gelince).
  /// Önbellek boş ya da eskiyse bütün şubelerde etki 1,0.
  void rakipEtkileriniGuncelle([DateTime? simdi]) {
    final t = simdi ?? DateTime.now();
    if (!pazar.guncel(t)) {
      for (final s in subeler) {
        s.rakipEtki = 1;
      }
      return;
    }
    final ozet = {for (final r in pazarOzeti()) hucreAnahtari(r.il, r.sk): r};
    for (final s in subeler) {
      final sk = sektorNo(s.meslek.sektor);
      final r = ozet[hucreAnahtari(s.plaka, sk)];
      s.rakipEtki = rakipEtkisi(
        pazar.hucre(s.plaka, sk),
        benimSube: r?.sube ?? 1,
        benimFiyat: r?.fiyat ?? 1,
        benimMarka: r?.marka ?? 0,
        turkiyeLideri: pazarTurkiyeLideri(sk),
      );
    }
  }

  /// Sunucudan yeni pazar haritası geldi: önbelleği yeniler, yeni liderlikleri haber yapar.
  void pazarVerisiGeldi(Map<String, dynamic> j, [DateTime? simdi]) {
    final t = simdi ?? DateTime.now();
    final eskiIl = {for (final a in pazarHucrelerim) if (ilLideriMi(pazar.hucreler[a])) a};
    final eskiTr = {for (final sk in pazarSektorlerim) if (pazarTurkiyeLideri(sk)) sk};
    final ilkVeri = pazar.bos;
    final eskiHucreler = Map<int, PazarHucresi>.of(pazar.hucreler);
    pazar.sunucudan(j, t);
    if (!ilkVeri) {
      _gercekRakipHaberleri(eskiHucreler);
      for (final a in pazarHucrelerim) {
        if (ilLideriMi(pazar.hucreler[a]) && !eskiIl.contains(a)) {
          _haber('🏆', '${ilBul(a ~/ 100).ad} ${sektorler[a % 100].ad.toLowerCase()} pazarında lider oldun.');
        }
      }
      for (final sk in pazarSektorlerim) {
        if (pazarTurkiyeLideri(sk) && !eskiTr.contains(sk)) {
          _haber('🏆', 'Türkiye ${sektorler[sk].ad.toLowerCase()} sektörünün lideri sensin.');
        }
      }
    }
    rakipEtkileriniGuncelle(t);
    _bildir();
  }

  Map<String, dynamic> _pazarKaydi() {
    final k = pazar.kayit(pazarHucrelerim);
    return k == null ? const {} : {'pz': k};
  }

  void _pazarYukle(Map<String, dynamic> j) {
    pazar.kayittan(j['pz']);
    rakipEtkileriniGuncelle();
  }
}
