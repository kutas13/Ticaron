// G12: Franchise, oyun tarafı (Oyun sınıfının parçası). Sunucu kuralları supabase/franchise.sql, ağ lib/franchise.dart.
//
// * Franchise şubesi normal bir Sube'dir; Sube.frz = sunucudaki sözleşme kimliği. Talebi markanın bilinirliği ve
//   itibarıyla artar (Sube.kmpTalep içinde, tek yerden). Şubeyi alan oyuncu kendi kasasından kurar.
// * Her oyun ayı kapanırken franchise şubesinin net cirosu, memnuniyeti ve seviyesi bildirim kuyruğuna yazılır;
//   ücret sunucuda ticaret hesabından tahsil edilir (cihazda para düşülmez, çifte ödeme yok).
// * Ödemeler sunucudan bir kez okunur (sonOdeme): gelen royalty merkez gelirine, giden ücret şubenin fatura
//   kalemine yazılır; teminat şirket değerine (franchiseDegeri) dahildir.
part of 'game.dart';

extension FranchiseOps on Oyun {
  /// Kademeli açılış: büyük şirketlere (5 Mn değer + 3 şube) ya da franchise ilişkisi olanlara görünür.
  bool get franchiseAcik =>
      !franchiseYerel.bos || subeler.any((s) => s.frz != null) || (enYuksekDeger >= frAlmaDegeri && subeler.length >= frAlmaSube);

  /// Franchise teminatları (sunucuda emanette, sözleşme bitince iade) şirket değerine dahildir.
  double get franchiseDegeri => franchiseYerel.baglar.values.fold(0.0, (t, b) => t + b.teminat);

  /// Bu meslekte franchise şubesi var mı (o meslekte kendi şubesi açılamaz; marka başkasının).
  bool franchiseMeslegi(Meslek m) => subeler.any((s) => s.meslekAdi == m.ad && s.frz != null);

  /// Franchise şubesinin talep çarpanı (markanın bilinirliği ve itibarı). Franchise değilse 1.
  double franchiseTalepCarpani(Sube s) {
    final id = s.frz;
    if (id == null) return 1;
    final b = franchiseYerel.baglar[id];
    return b == null ? 1 : franchiseMarkaBonusu(b.bilinirlik, b.itibar);
  }

  // --- Marka sahibi ---

  /// Zincirin marka istatistiği (bilinirlik: şubeli illerin ortalama bilinirliği, itibar, kendi şube sayısı).
  (double, double, int)? franchiseMarkaIstatistigi(String meslek) {
    final l = subeler.where((s) => s.meslekAdi == meslek && s.frz == null).toList();
    if (l.isEmpty) return null;
    final iller = {for (final s in l) s.plaka};
    final bil = iller.fold(0.0, (t, p) => t + pazarlama.ilBilinirligi(p)) / iller.length;
    return ((bil * 10).round() / 10, (pazarlama.itibar * 10).round() / 10, l.length);
  }

  /// Zinciri franchise vermeye uygun mu; değilse neden.
  String? franchiseVermeEngeli(Zincir z) {
    if (enYuksekDeger < frVermeDegeri) return 'Marka vermek için şirket değeri ${tl(frVermeDegeri)} olmalı.';
    if (z.subeler.any((s) => s.frz != null)) return 'Bu zincir başka bir markanın franchise\'ı.';
    final ist = franchiseMarkaIstatistigi(z.meslek.ad);
    if (ist == null || ist.$3 < frVermeSube) return 'Zincirde en az $frVermeSube kendi şuben olmalı.';
    if (ist.$2 < frVermeItibar) return 'Marka itibarı en az ${frVermeItibar.round()} olmalı (şu an ${ist.$2.round()}). Kaliteli hizmetle kampanya yap.';
    if (ist.$1 < frVermeBilinirlik) return 'Şubeli illerinde bilinirlik en az %${frVermeBilinirlik.round()} olmalı (şu an %${ist.$1.round()}).';
    return null;
  }

  /// Akıllı varsayılan koşullar: giriş ~ şube açılış bedelinin yarısı, aylık ~ şube aylık brüt kârının %5'i.
  FranchiseKosullari franchiseOnerisi(Zincir z) {
    final s = z.subeler.first;
    final acilis = subeUcreti(s.il, z.meslek);
    final aylikCiro = z.subeler.fold(0.0, (t, x) => t + subeAylikSatis(x)) / max(1, z.subeler.length);
    return FranchiseKosullari(
      giris: (acilis * 0.5 / 1000).roundToDouble() * 1000,
      aylik: max(1000.0, (aylikCiro * 0.02 / 100).roundToDouble() * 100),
    );
  }

  // --- Alan ---

  /// Franchise alınabilir mi; değilse neden (sunucu ayrıca doğrular).
  String? franchiseAlmaEngeli(FranchiseMarka m, int il) {
    if (!franchiseAcik) return 'Franchise henüz açılmadı.';
    if (!m.acik) return franchiseHataMesaji('marka_yok');
    if (!m.ilAcik(il)) return franchiseHataMesaji(m.bolgeler.isNotEmpty && !m.bolgeler.contains(il) ? 'bolge_disi' : 'il_dolu');
    final meslek = meslekBul(m.meslek);
    if (meslek.ad != m.meslek) return 'Bu meslek oyunda yok.';
    if (subeler.any((s) => s.meslekAdi == m.meslek && s.frz == null)) return 'Bu meslekte kendi zincirin var; aynı meslekte franchise alınamaz.';
    if (franchiseYerel.baglar.length >= frEnCokSozlesme) return franchiseHataMesaji('sozlesme_sinir');
    final gerek = max(0.0, m.giris + franchiseTeminati(m.aylik) - ticaretYerel.bakiye) + subeUcreti(ilBul(il), meslek);
    if (para < gerek) return 'Giriş, teminat ve şube kurulumu için kasada ${tl(gerek)} gerekiyor.';
    return null;
  }

  /// Sunucuda aktif sözleşmesi olan franchise şubesini kurar (kurulum bedeli kasadan). Hata metni ya da null.
  String? franchiseSubesiKur(FranchiseBagi b) => _kalemle('franchise', () {
    if (subeler.any((s) => s.frz == b.id)) return null;
    final m = meslekBul(b.meslek);
    if (m.ad != b.meslek) return 'Bu meslek oyunda yok.';
    if (subeler.any((s) => s.meslekAdi == m.ad && s.frz == null)) return 'Bu meslekte kendi zincirin var.';
    final u = subeUcreti(ilBul(b.il), m);
    if (!_ode(u)) return 'Şube kurulumu için kasada ${tl(u)} gerekiyor.';
    final no = subeler.where((s) => s.meslekAdi == m.ad).length + 1;
    subeler.add(Sube(meslekAdi: m.ad, plaka: b.il, zincir: b.marka, no: no, yatirim: u, ay: ay)
      ..frz = b.id
      ..kadroSerbest = sadeMod);
    aktif = subeler.length - 1;
    _kmpCarpanlar();
    _haber('🤝', '${b.marka} franchise şuben ${ilBul(b.il).ad} ilinde açıldı.');
    _bildir();
    return null;
  });

  /// Sözleşmesi olup şubesi kurulmamış franchise'lar (ör. uygulama kapanınca yarım kalan).
  List<FranchiseBagi> get kurulmamisFranchiselar => [
        for (final b in franchiseYerel.baglar.values)
          if (!subeler.any((s) => s.frz == b.id)) b,
      ];

  /// Sunucu durumunu işler: ödemeleri muhasebeye bir kez yazar, sözleşme özetlerini ve biten sözleşmeleri günceller.
  void franchiseDurumIsle(FranchiseDurumu d) {
    final y = franchiseYerel;
    ticaretYerel.bakiye = d.bakiye;
    y.markaVar = d.markalarim.any((m) => m.acik);
    for (final p in [...d.odemeler]..sort((a, b) => a.id.compareTo(b.id))) {
      if (p.id <= y.sonOdeme) continue;
      y.sonOdeme = p.id;
      if (!p.gelirGider || !(p.tutar > 0)) continue;
      if (p.gelen) {
        merkez.last.gelir += p.tutar;
        y.gelir += p.tutar;
      } else {
        Sube? s;
        for (final x in subeler) {
          if (x.frz == p.sozlesme) s = x;
        }
        (s?.buAy ?? merkez.last).fatura += p.tutar;
        y.gider += p.tutar;
      }
    }
    for (final s in d.alinanlar) {
      if (s.aktif) {
        final b = y.baglar[s.id];
        if (b == null) {
          if (y.baglar.length < frEnCokSozlesme * 2) y.baglar[s.id] = FranchiseBagi.sozlesmeden(s);
        } else {
          b.guncelle(s);
        }
        continue;
      }
      // Biten / feshedilen sözleşme: şube bağımsız işletmeye döner.
      if (y.baglar.remove(s.id) == null) continue;
      for (final x in subeler) {
        if (x.frz != s.id) continue;
        x.frz = null;
        final yeni = '$sirketAdi ${x.meslek.ad}';
        x.zincir = zincirAdiHatasi(yeni) == null ? yeni : '$sirketAdi ${x.meslek.ad} ${x.plaka}';
      }
      y.bekleyen.removeWhere((b) => b.sozlesme == s.id);
      _haber('🤝', '${s.marka} franchise sözleşmen sona erdi (${s.durum == 'bitti' ? 'süre doldu' : 'feshedildi'}); şube bağımsız devam ediyor.');
    }
    _kmpCarpanlar();
    _bildir();
  }

  /// Ay kapanırken: her franchise şubesinin bu ayki net cirosu bildirim kuyruğuna (ücret sunucuda tahsil edilir).
  void _franchiseAyi() {
    for (final s in subeler) {
      final id = s.frz;
      if (id == null || !franchiseYerel.baglar.containsKey(id)) continue;
      franchiseYerel.bildirimEkle(FranchiseBildirimi(FranchiseServisi.yeniAnahtar(), id, ay, max(0.0, s.buAy.gelir), s.memnuniyet, s.seviye));
    }
  }

  // --- Kayıt ---

  Map<String, dynamic> _franchiseKaydi() => franchiseYerel.bos ? const {} : {'fr': franchiseYerel.toJson()};

  void _franchiseYukle(Map<String, dynamic> j) {
    franchiseYerel.yukle(j['fr']);
    // Bağı olmayan şube bağımsız sayılır (bozuk/eski kayıt).
    for (final s in subeler) {
      if (s.frz != null && !franchiseYerel.baglar.containsKey(s.frz)) s.frz = null;
    }
  }
}
