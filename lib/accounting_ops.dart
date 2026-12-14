// G14: Merkezi muhasebe, oyun tarafı (Oyun sınıfının parçası).
//
// * Tek kalem tablosu: kasadaki her değişim Oyun.para ayarlayıcısında o anki kalemle (Oyun._kalemle) nakit defterine
//   yazılır. Günlük/aylık kancalar (game.dart) ve önceki paketlerin para giriş-çıkış işlevleri (stok, fabrika, meslek,
//   personel, ihale, gayrimenkul, pazarlama, dış ticaret, oyuncu ticareti, franchise, banka) kendi kalemleriyle sarılıdır.
// * Gelir tablosu: şube ve merkez AyHesabi (tahakkuk); bilanço: Oyun.deger'in bileşenleri (varlık - borç = şirket değeri).
// * Ay kapanışı: dönem raporu (gelir tablosu, nakit akışı, kasa başı/sonu, varlık/borç, KDV ve kâr vergisi) ve tutarlılık
//   kontrolü (nakit kalemleri toplamı = kasa değişimi). Son 12 ay ve 5 yıl saklanır.
// * Amortisman: G04 lojistik filosunun değer kaybı gelir tablosuna da yazılır (şirket değerinde zaten düşüyordu).
//   Fabrika amortismanı G03'te üretim maliyetine (SMM) dahil olduğu için ayrıca yazılmaz (çifte sayım yok).
part of 'game.dart';

/// Kademeli açılış: nakit akışı ve kırılımlar; bilanço, vergi, yıllık raporlar, tutarlılık ve risk.
const muhasebeDetayDegeri = 2e6, gelismisMuhasebeDegeri = 5e6;

class BilancoKalemi {
  final String ad;
  final double tutar;
  const BilancoKalemi(this.ad, this.tutar);
}

class Bilanco {
  final List<BilancoKalemi> varliklar, borclar;
  const Bilanco(this.varliklar, this.borclar);
  double get toplamVarlik => varliklar.fold(0.0, (t, k) => t + k.tutar);
  double get toplamBorc => borclar.fold(0.0, (t, k) => t + k.tutar);
  double get ozkaynak => toplamVarlik - toplamBorc;
}

/// Ürün bazında kârlılık (tüm şubelerde toplam).
class UrunKarlilik {
  final String ad, meslek;
  double adet = 0, ciro = 0, kar = 0, gCiro = 0, gKar = 0;
  UrunKarlilik(this.ad, this.meslek);
  double get marj => ciro <= 0 ? 0 : kar / ciro;
}

/// İl bazında şube sonuçları.
class IlKarlilik {
  final int plaka;
  int sube = 0;
  double gelir = 0, net = 0, gGelir = 0, gNet = 0;
  IlKarlilik(this.plaka);
}

extension MuhasebeOps on Oyun {
  bool get muhasebeDetayAcik => enYuksekDeger >= muhasebeDetayDegeri || subeler.length >= 2;
  bool get gelismisMuhasebeAcik => enYuksekDeger >= gelismisMuhasebeDegeri;

  void muhasebeTanit() {
    muhasebe.tanitildi = true;
    _bildir();
  }

  String get vergiTuruAdi => muhasebe.kurumsal ? 'Limited şirket • kurumlar vergisi %12,5' : 'Şahıs işletmesi • dilimli gelir vergisi';

  /// Ay sonunda ödenecek kâr vergisinin tahmini (bu ayın kârı ve geçmiş zarar).
  double get karVergisiTahmini {
    final kar = subeler.fold(0.0, (t, s) => t + s.buAy.net) + merkez.last.net - merkez.last.finans;
    final mo = subeler.isEmpty ? 0.0 : _muhasebeliler().length / subeler.length;
    return (karVergisi(kar - zararDevri, kurumsal: muhasebe.kurumsal, endeks: endeks, muhasebeOrani: mo) * vergiKatsayisi).roundToDouble();
  }

  /// Bilanço: Oyun.deger'in bileşenleri. Eksi çıkan varlık borç tarafına, eksi kasa kredili mevduat borcuna yazılır;
  /// bu yüzden toplam varlık - toplam borç her zaman şirket değerine eşittir.
  Bilanco get bilanco {
    final gmBos = gayrimenkul.bos;
    final v = <BilancoKalemi>[];
    final b = <BilancoKalemi>[];
    void varlik(String ad, double t, [String? eksiAd]) {
      if (t > 0) {
        v.add(BilancoKalemi(ad, t));
      } else if (t < 0) {
        b.add(BilancoKalemi(eksiAd ?? ad, -t));
      }
    }

    void borc(String ad, double t) {
      if (t > 0) b.add(BilancoKalemi(ad, t));
      if (t < 0) v.add(BilancoKalemi(ad, -t));
    }

    varlik('Kasa', para, 'Kredili mevduat (eksi kasa)');
    varlik('Mevduat', banka.mevduat);
    varlik('Vadeli mevduat', banka.vadeliToplam);
    varlik('Döviz hesabı', dovizDegeri);
    varlik('Altın hesabı', altinDegeri);
    varlik('Tahviller', tahvilToplami);
    varlik('Hisse ve fonlar', borsa.toplam);
    varlik('Stoklar', stokDegeri);
    varlik('Yarı mamul (fabrika)', fabrikaYariMamul, 'Tahakkuk eden fabrika gideri');
    varlik('Dükkân, depo, fabrika yatırımı', yatirimToplami);
    varlik('Dükkân mülkü ve fabrika arsası', mulkToplami);
    varlik('Meslek varlıkları', mekanikDegeri);
    varlik('Gayrimenkul ve inşaat', gmBos ? 0 : gmMulkDegeri + gmInsaatDegeri);
    varlik('Ticaret hesabı (alacak)', ticaretDegeri);
    varlik('Yoldaki ithalat/ihracat', disTicaretDegeri);
    varlik('Franchise teminatı (alacak)', franchiseDegeri);
    varlik('İştirak ve bağlı ortaklık payları', ortaklikVarligi);
    borc('Banka kredileri', banka.krediBorcu);
    borc('Kredi kartı', banka.kartBorcu);
    borc('Ticari borçlar (tedarikçi)', ticariBorcToplam);
    borc('Ön satış avansları', gmBos ? 0 : gmOnSatisBorcu);
    borc('Dış ortak payları', disOrtakPayi);
    return Bilanco(v, b);
  }

  /// Ürün kârlılığı: bu ay ve geçen ay, tüm şubelerde.
  List<UrunKarlilik> get urunKarliligi {
    final m = <String, UrunKarlilik>{};
    for (final s in subeler) {
      final urunler = urunleri(s.meslek);
      s.istatistik.forEach((i, x) {
        if (i < 0 || i >= urunler.length) return;
        final u = m.putIfAbsent('${s.meslekAdi}:$i', () => UrunKarlilik(urunler[i].ad, s.meslekAdi));
        u
          ..adet += x.adet
          ..ciro += x.ciro
          ..kar += x.kar
          ..gCiro += x.gCiro
          ..gKar += x.gKar;
      });
    }
    return m.values.where((u) => u.ciro > 0 || u.gCiro > 0).toList()..sort((a, b) => (b.kar + b.gKar).compareTo(a.kar + a.gKar));
  }

  /// İl kârlılığı (şubelerin gelir tablosundan).
  List<IlKarlilik> get ilKarliligi {
    final m = <int, IlKarlilik>{};
    for (final s in subeler) {
      final x = m.putIfAbsent(s.plaka, () => IlKarlilik(s.plaka));
      final g = s.hesaplar.length > 1 ? s.hesaplar[s.hesaplar.length - 2] : null;
      x
        ..sube += 1
        ..gelir += s.buAy.gelir
        ..net += s.buAy.net
        ..gGelir += g?.gelir ?? 0
        ..gNet += g?.net ?? 0;
    }
    return m.values.toList()..sort((a, b) => (b.net + b.gNet).compareTo(a.net + a.gNet));
  }

  /// Finansal risk değerlendirmesi (son kapanan ayın rakamlarıyla; yoksa bu ay).
  FinansalRisk get finansalRisk {
    final bl = bilanco;
    final r = muhasebe.aylar.isNotEmpty ? muhasebe.aylar.last : null;
    final gt = r?.gt ?? buAyToplam.kalemler;
    final sabit = gt[2] + gt[3] + gt[4];
    final faaliyet = gt[0] - gt[1] - gt[2] - gt[3] - gt[4] - gt[5] - gt[8];
    final faiz = banka.krediler.fold(0.0, (t, k) => t + k.kalan * k.faiz / 12) + banka.kartBorcu * banka.kartFaizi / 12;
    final likit = max(0.0, para) + banka.mevduat + banka.vadeliToplam + dovizDegeri + altinDegeri + tahvilToplami + borsa.toplam;
    return riskDegerlendir(
        varlik: bl.toplamVarlik,
        borc: bl.toplamBorc,
        likit: likit,
        aylikSabitGider: sabit,
        aylikTaksit: banka.aylikTaksit,
        aylikFaaliyetKari: faaliyet,
        aylikFaiz: faiz,
        krediNotu: banka.krediNotu);
  }

  /// Nakit defteri ile kasanın bu ayki tutarlılık farkı (0 olmalı).
  double get kasaFarki => muhasebe.defter.toplamNet - (para - muhasebe.kasaBasi);

  // --- Kancalar ---

  void _muhasebeGunu() {
    final g = buAyToplam.gelir;
    muhasebe.gunEkle(g - muhasebe.gunOnceki);
    muhasebe.gunOnceki = g;
    for (final s in subeler) {
      final d = s.mk;
      if (d is! LojistikDurumu) continue;
      for (final a in d.araclar) {
        if (a.deger(bugun) > a.alis * 0.3 + 1e-6) s.buAy.amortisman += a.alis * 0.0004;
      }
    }
    if (!muhasebe.kurumsal && enYuksekDeger >= sirketlesmeDegeri) {
      muhasebe.kurumsal = true;
      _haber('🏢', 'Şirketin büyüdü: şahıs işletmesinden limited şirkete geçtin. Artık dilimli gelir vergisi yerine %12,5 kurumlar vergisi ödenir.');
    }
  }

  /// Ay kapanışı: dönem raporu ve tutarlılık kontrolü; yeni ayın defteri boş, kasa başı = şimdiki kasa.
  void _muhasebeAyi(AySonu o) {
    final m = muhasebe;
    final h = buAyToplam;
    final bl = bilanco;
    final r = DonemRaporu(ay, tarih.yil,
        gt: h.kalemler,
        nakit: NakitDefteri()..ekle(m.defter),
        kasaBasi: m.kasaBasi,
        kasaSonu: para,
        varlik: bl.toplamVarlik,
        borc: bl.toplamBorc,
        kdv: o.kdv,
        gelirVergisi: o.vergi,
        fark: kasaFarki,
        kurumsal: m.kurumsal);
    m.ayEkle(r);
    if (!r.tutarli) _haber('🧮', 'Muhasebe uyarısı: ${tl(r.fark.abs())} tutarında açıklanamayan kasa farkı.');
    m.defter.temizle();
    m.kasaBasi = para;
    m.gunOnceki -= h.gelir;
  }

  void _muhasebeYukle(Map<String, dynamic> j) {
    if (j['mh'] is Map) {
      muhasebe.yukle(j['mh']);
    } else {
      // Eski kayıt: defter bu andan başlar.
      muhasebe.kasaBasi = para;
      muhasebe.gunOnceki = buAyToplam.gelir;
    }
    final ey = (j['enYuksek'] as num?)?.toDouble() ?? 0;
    if (ey >= sirketlesmeDegeri || deger >= sirketlesmeDegeri) muhasebe.kurumsal = true;
  }
}
