// G14: Finans sistemi, oyun tarafı (Oyun sınıfının parçası).
//
// * Bankalar ve kredi türleri: bankaKurumlari x KrediTuru teklifleri (faiz = politika + 7 puan + not riski + banka marjı
//   + tür marjı - yatırım teşviki). Teminatsız krediler ortak tavana (şirket değeri, kâr, kredi notu), teminatlı krediler
//   teminatın değerine (mülk, fabrika, araç, ekipman x LTV) bağlıdır. Not bankanın alt sınırının altındaysa kredi yok.
// * Kredi: eşit taksit, gecikmede faiz x1,3 + %2 ceza anaparaya eklenir, 3 üst üste gecikmede takip (mevduat mahsubu,
//   6 ay yeni kredi yok); yeniden yapılandırma bir kez. Para hareketleri kalem bağlamıyla merkezi nakit defterine yazılır.
// * Ticari kredi kartı: kasada para yetmezse ödeme karta alınır (açıksa ve otomatik ise); ay sonu ekstre tamamı ödenirse
//   faizsiz, değilse en az %20 ödenir ve kalan kart faiziyle büyür; ödenemezse ceza ve not düşer.
// * Vadeli mevduat, döviz (dolar/euro), altın, tahvil: değerleri şirket değerine (finansVarliklari) girer; gerçekleşen
//   kazanç/zarar merkez AyHesabi.finans'a, mevduat faizi faiz satırına yazılır. Kur tek kaynak: döviz fonu (G08 kur olayı).
// * Kredi notu her ay temel göstergelere doğru %10 yaklaşır: ödeme geçmişi, faaliyet nakit akışı, şirket değeri, G10 ihale
//   itibarı + G12 marka itibarı ve borçluluk (accounting.dart krediNotuHedefi). Olaylardaki anlık artış/düşüşler korunur.
part of 'game.dart';

/// Kademeli açılış: ticari kart, bankalar ve kredi türleri, yatırım araçları (vadeli, döviz, altın, tahvil).
const kartAcilisDegeri = 2e6, bankalarAcilisDegeri = 3e6, yatirimAraclariAcilisDegeri = 5e6;

/// Bir hesapta tutulabilecek en çok vadeli hesap ve tahvil (kayıt boyutu sınırlı).
const enCokVadeli = 8, enCokTahvil = 8;

class KrediTeklifi {
  final int banka;
  final KrediTuru tur;
  final double faiz, limit;
  final String? sorun;
  const KrediTeklifi(this.banka, this.tur, this.faiz, this.limit, this.sorun);
  bool get uygun => sorun == null;
}

extension FinansOps on Oyun {
  bool get kartAcilabilir => enYuksekDeger >= kartAcilisDegeri || banka.kartAcik || banka.kartBorcu > 0;
  bool get bankalarAcik => enYuksekDeger >= bankalarAcilisDegeri || banka.krediler.any((k) => k.banka != 0 || k.tur != KrediTuru.isletme);
  bool get yatirimAraclariAcik => enYuksekDeger >= yatirimAraclariAcilisDegeri || finansVarliklari > 0;

  void bankaTanit() {
    banka.tanitildi = true;
    _bildir();
  }

  /// G08 yatırım teşviki haberi sürerken yatırım ve fabrika kredisinde 2 puan indirim.
  double get yatirimTesviki => haberEtkisi.kurulum.isNotEmpty ? 0.02 : 0;

  // --- Teminat ve teklifler ---

  double get aracTeminati {
    var t = 0.0;
    for (final s in subeler) {
      final d = s.mk;
      if (d is LojistikDurumu) t += d.araclar.fold(0.0, (u, a) => u + a.deger(bugun));
      if (d is GaleriDurumu) t += d.araclar.fold(0.0, (u, a) => u + min(a.alis, aracPiyasaDegeri(a)));
    }
    return t;
  }

  /// Teminatlı kredi türünün dayandığı varlıkların değeri.
  double teminatDegeri(KrediTuru t) => switch (t) {
        KrediTuru.gayrimenkul => (gayrimenkul.bos ? 0.0 : gmMulkDegeri) + subeler.fold(0.0, (u, s) => u + (s.mulk ? s.mulkDegeri : 0)),
        KrediTuru.fabrika => fabrikaYatirimi + fabrikaArsalari,
        KrediTuru.arac => aracTeminati,
        KrediTuru.leasing => subeler.fold(0.0, (u, s) => u + s.yatirim) + depolar.fold(0.0, (u, d) => u + d.yatirim),
        _ => 0.0,
      };

  KrediTeklifi krediTeklifi(int bankaNo, KrediTuru t) {
    final k = bankaKurumlari[bankaNo];
    final tesvik = t == KrediTuru.yatirim || t == KrediTuru.fabrika ? yatirimTesviki : 0.0;
    final faiz = banka.teklifFaizi(bankaNo, t, tesvik: tesvik);
    double limit;
    if (t.teminatli) {
      final mevcut = banka.krediler.where((x) => x.tur == t).fold(0.0, (u, x) => u + x.kalan);
      limit = max(0.0, teminatDegeri(t) * t.bilgi.ltv - mevcut);
    } else {
      final tavan = banka.krediTavani(deger, aylikKar) * (t == KrediTuru.yatirim ? 1.2 : 1);
      final bankada = banka.krediler.where((x) => x.banka == bankaNo && !x.tur.teminatli).fold(0.0, (u, x) => u + x.kalan);
      limit = min(max(0.0, tavan - banka.teminatsizBorc), max(0.0, tavan * k.limitPayi - bankada));
    }
    if (sadeMod && !t.teminatli) {
      final n = t.bilgi.vadeler.reduce(max), r = faiz / 12;
      limit = min(limit, r <= 0 ? taksitBosluk * n : taksitBosluk * (1 - pow(1 + r, -n)) / r);
    }
    limit = limit.floorToDouble();
    final String? sorun;
    if (banka.takipte(ay)) {
      sorun = 'Kredi takipte: ${banka.takipBitis - ay} ay yeni kredi verilmez';
    } else if (enYuksekDeger < t.bilgi.acilis) {
      sorun = '${tl(t.bilgi.acilis)} şirket değerinde açılır';
    } else if (banka.krediNotu < k.enAzNot) {
      sorun = '${k.kisa} en az ${k.enAzNot} kredi notu ister';
    } else if (t.teminatli && teminatDegeri(t) <= 0) {
      sorun = 'Teminat yok: ${switch (t) {
        KrediTuru.gayrimenkul => 'önce mülk edin',
        KrediTuru.fabrika => 'önce fabrika kur',
        KrediTuru.arac => 'filo ya da galeri aracı gerekir',
        _ => 'ekipman yatırımı gerekir',
      }}';
    } else if (limit < 1000) {
      sorun = 'Kullanılabilir limit yok';
    } else {
      sorun = null;
    }
    return KrediTeklifi(bankaNo, t, faiz, limit, sorun);
  }

  /// Bir tür için en düşük faizli uygun teklif (yoksa ana bankanınki).
  KrediTeklifi enIyiTeklif(KrediTuru t) {
    KrediTeklifi? en;
    for (var b = 0; b < bankaKurumlari.length; b++) {
      final x = krediTeklifi(b, t);
      if (x.uygun && (en == null || x.faiz < en.faiz)) en = x;
    }
    return en ?? krediTeklifi(0, t);
  }

  // --- Kredi ---

  bool krediCek(double tutar, int vade, {KrediTuru tur = KrediTuru.isletme, int bankaNo = 0}) => _kalemle('kredi', () {
        final t = krediTeklifi(bankaNo, tur);
        if (!t.uygun || tutar < 1000 || tutar > t.limit || !tur.bilgi.vadeler.contains(vade)) return false;
        if (sadeMod && !tur.teminatli && Kredi.taksitHesapla(tutar, t.faiz, vade) > taksitBosluk + 1) return false;
        final k = banka.krediAc(tutar, vade, tur: tur, banka: bankaNo, faiz: t.faiz);
        para += tutar;
        _haber('🏦', '${k.kurum.kisa}: ${tl(tutar)} ${tur.bilgi.ad.toLowerCase()} çekildi. $vade taksit, yıllık faiz ${yuzde(k.faiz)}.');
        _bildir();
        return true;
      });

  /// Erken kapatma: kalan anapara + erken ödeme ücreti (faiz gideri). Kart kullanılmaz.
  bool krediKapat(Kredi k) {
    final t = banka.kapatmaTutari(k);
    if (para < t || !banka.krediler.contains(k)) return false;
    _nakit('kredi', -k.kalan);
    _nakit('faiz', -(t - k.kalan));
    merkez.last.faiz += t - k.kalan;
    banka.krediKapat(k);
    _bildir();
    return true;
  }

  /// Taksidi ay sonunu beklemeden öder; kasada taksit kadar para gerekir (kredili hesap kullanılmaz).
  bool krediTaksitiOde(Kredi k) {
    final t = k.taksit;
    if (para < t || !banka.krediler.contains(k) || k.odenenAy == ay) return false;
    final faiz = banka.taksitOde(k, ay);
    if (faiz == null) return false;
    final faizOdenen = min(faiz, t);
    _nakit('kredi', -(t - faizOdenen));
    _nakit('faiz', -faizOdenen);
    merkez.last.faiz += faiz;
    _bildir();
    return true;
  }

  /// Yeniden yapılandırma (bir kez): %1 ücret borca eklenir (faiz gideri), vade uzar, faiz 2 puan artar.
  bool krediYapilandir(Kredi k, int ekAy) {
    final once = k.kalan;
    final y = banka.yapilandir(k, ekAy);
    if (y == null) return false;
    merkez.last.faiz += y.kalan - once;
    _haber('🔁', '${y.kurum.kisa} kredisi yapılandırıldı: ${y.kalanAy} taksit, 30 dakikada ${tl(y.taksit)}.');
    _bildir();
    return true;
  }

  // --- Ticari kredi kartı ---

  double get kartLimiti => banka.kartLimiti(deger);
  double get kartKullanilabilir => max(0.0, kartLimiti - banka.kartBorcu);

  bool kartAc() {
    if (!kartAcilabilir || banka.kartAcik || banka.takipte(ay)) return false;
    banka.kartAcik = true;
    _bildir();
    return true;
  }

  bool kartKapat() {
    if (!banka.kartAcik || banka.kartBorcu > 0.5) return false;
    banka
      ..kartAcik = false
      ..kartBorcu = 0;
    _bildir();
    return true;
  }

  void kartOtomatik(bool acik) {
    banka.kartOtomatik = acik;
    _bildir();
  }

  /// Kasada para yetmeyen ödemenin eksiğini karttan kasaya alır (yalnız _ode yolundaki alımlar).
  bool _kartlaTamamla(double tutar) {
    if (!banka.kartAcik || !banka.kartOtomatik || banka.takipte(ay) || banka.kartGecikme > 0) return false;
    final eksik = tutar - para;
    if (eksik <= 0 || eksik > kartKullanilabilir) return false;
    banka.kartBorcu += eksik;
    _nakit('kart', eksik);
    return true;
  }

  bool kartBorcuOde(double t) {
    t = min(t, banka.kartBorcu);
    if (t < 1 || para < t) return false;
    _nakit('kart', -t);
    banka.kartBorcu -= t;
    if (banka.kartBorcu < 0.5) banka.kartBorcu = 0;
    _bildir();
    return true;
  }

  // --- Vadeli mevduat ---

  double vadeliFaizi(int bankaNo, int gun) => banka.mevduatFaizi + (vadeliVadeler[gun] ?? 0) + bankaKurumlari[bankaNo].mevduatPrimi;

  bool vadeliAc(int bankaNo, double tutar, int gun) => _kalemle('menkul', () {
        if (!vadeliVadeler.containsKey(gun) || tutar < 1000 || para < tutar || banka.vadeliler.length >= enCokVadeli) return false;
        para -= tutar;
        banka.vadeliler.add(VadeliHesap(bankaNo, tutar, vadeliFaizi(bankaNo, gun), bugun, gun));
        yatirimIslemi++;
        _bildir();
        return true;
      });

  /// Vadesinden önce bozulursa yalnız anapara döner (faiz yanar).
  bool vadeliBoz(VadeliHesap v) => _kalemle('menkul', () {
        if (!banka.vadeliler.remove(v)) return false;
        para += v.tutar;
        _bildir();
        return true;
      });

  // --- Döviz ve altın ---

  /// 0: dolar, 1: euro. Dolar döviz fonundan (G08 kur olayı), euro dolardan yavaş dalgayla.
  double dovizKuru(int i) => i == 0 ? dolarKuru() : dolarKuru() * 1.08 * (1 + 0.03 * sin(bugun / 37));
  double get altinGramFiyati => kiymetliTaban('Kuyumcu') * borsa.fon('altin').fiyat;
  double get dovizDegeri => banka.doviz[0] * dovizKuru(0) + banka.doviz[1] * dovizKuru(1);
  double get altinDegeri => banka.altinGram * altinGramFiyati;

  bool dovizAl(int i, double tutar) => _kalemle('menkul', () {
        if (tutar < 100 || para < tutar) return false;
        para -= tutar;
        banka.doviz[i] += tutar / (dovizKuru(i) * (1 + dovizMakasi));
        banka.dovizMaliyet[i] += tutar;
        yatirimIslemi++;
        _bildir();
        return true;
      });

  /// Döviz satışı; kasaya giren TL'yi döndürür. Kur farkı (maliyete göre) finans kâr/zararıdır.
  double dovizSat(int i, double miktar) => _kalemle('menkul', () {
        final b = banka;
        if (miktar <= 0 || b.doviz[i] <= 0) return 0.0;
        miktar = min(miktar, b.doviz[i]);
        final oran = miktar / b.doviz[i];
        final tutar = miktar * dovizKuru(i) * (1 - dovizMakasi);
        final maliyet = b.dovizMaliyet[i] * oran;
        b.doviz[i] -= miktar;
        b.dovizMaliyet[i] -= maliyet;
        if (b.doviz[i] < 1e-6) {
          b.doviz[i] = 0;
          b.dovizMaliyet[i] = 0;
        }
        para += tutar;
        merkez.last.finans += tutar - maliyet;
        yatirimIslemi++;
        _bildir();
        return tutar;
      });

  bool altinAl(double tutar) => _kalemle('menkul', () {
        if (tutar < 100 || para < tutar) return false;
        para -= tutar;
        banka.altinGram += tutar / (altinGramFiyati * (1 + altinMakasi));
        banka.altinMaliyet += tutar;
        yatirimIslemi++;
        _bildir();
        return true;
      });

  double altinSat(double gram) => _kalemle('menkul', () {
        final b = banka;
        if (gram <= 0 || b.altinGram <= 0) return 0.0;
        gram = min(gram, b.altinGram);
        final oran = gram / b.altinGram;
        final tutar = gram * altinGramFiyati * (1 - altinMakasi);
        final maliyet = b.altinMaliyet * oran;
        b.altinGram -= gram;
        b.altinMaliyet -= maliyet;
        if (b.altinGram < 1e-6) {
          b.altinGram = 0;
          b.altinMaliyet = 0;
        }
        para += tutar;
        merkez.last.finans += tutar - maliyet;
        yatirimIslemi++;
        _bildir();
        return tutar;
      });

  // --- Tahvil ---

  double tahvilFaizi(int gun) => max(0.02, banka.etkinPolitika + (tahvilVadeleri[gun] ?? 0));
  double tahvilDegeri(Tahvil t) => t.deger(bugun, tahvilFaizi(t.gun));
  double get tahvilToplami => banka.tahviller.fold(0.0, (u, t) => u + tahvilDegeri(t));

  /// Tahvil başa baş (nominal = tutar) alınır; kupon bugünkü faize sabitlenir.
  bool tahvilAl(int gun, double tutar) => _kalemle('menkul', () {
        if (!tahvilVadeleri.containsKey(gun) || tutar < 1000 || para < tutar || banka.tahviller.length >= enCokTahvil) return false;
        para -= tutar;
        banka.tahviller.add(Tahvil(tutar, tahvilFaizi(gun), tutar, bugun, gun));
        yatirimIslemi++;
        _bildir();
        return true;
      });

  /// Vadesinden önce piyasa fiyatından (%0,2 komisyon) satılır; kazançtan stopaj kesilir.
  double tahvilSat(Tahvil t) => _kalemle('menkul', () {
        if (!banka.tahviller.contains(t)) return 0.0;
        final v = tahvilDegeri(t) * (1 - Borsa.komisyon);
        return _tahvilKapat(t, v);
      });

  double _tahvilKapat(Tahvil t, double brut) {
    banka.tahviller.remove(t);
    final net = brut - max(0.0, brut - t.maliyet) * tahvilStopaji;
    para += net;
    merkez.last.finans += net - t.maliyet;
    _bildir();
    return net;
  }

  /// Şirket değerine giren finans varlıkları (vadeli, döviz, altın, tahvil). Mevduat ve borsa ayrıca sayılır.
  double get finansVarliklari {
    final b = banka;
    if (b.vadeliler.isEmpty && b.tahviller.isEmpty && b.altinGram <= 0 && b.doviz[0] <= 0 && b.doviz[1] <= 0) return 0;
    return b.vadeliToplam + dovizDegeri + altinDegeri + tahvilToplami;
  }

  // --- Günlük ve aylık kancalar ---

  /// Vadesi gelen vadeli hesap ve tahviller kasaya döner.
  void _finansGunu2() {
    for (final v in [...banka.vadeliler]) {
      if (bugun < v.bitis) continue;
      banka.vadeliler.remove(v);
      para += v.tutar + v.netFaiz;
      merkez.last.faiz -= v.netFaiz;
      _haber('🏦', '${bankaKurumlari[v.banka].kisa} vadeli hesabın doldu: ${tl(v.tutar + v.netFaiz)} kasana geçti (net faiz ${tl(v.netFaiz)}).');
    }
    for (final t in [...banka.tahviller]) {
      if (bugun < t.bitis) continue;
      final net = _tahvilKapat(t, t.odeme);
      _haber('📜', 'Tahvilin vadesi doldu: ${tl(net)} kasana geçti.');
    }
  }

  /// Ay sonu: kart ekstresi, döviz hesabı faizi, kredi notunun temel göstergelere yaklaşması.
  void _finansAyi(double kmh) {
    final b = banka;
    if (b.kartBorcu > 0.5) {
      final borc = b.kartBorcu;
      if (para >= borc) {
        _nakit('kart', -borc);
        b
          ..kartBorcu = 0
          ..kartGecikme = 0;
      } else {
        final asgari = (borc * 0.2).ceilToDouble();
        var ceza = 0.0;
        if (para >= asgari) {
          final ode = asgari;
          _nakit('kart', -ode);
          b
            ..kartBorcu -= ode
            ..kartGecikme = 0;
        } else {
          ceza = borc * 0.03;
          b
            ..kartGecikme += 1
            ..krediNotu = max(0, b.krediNotu - 40);
          _haber('💳', 'Kredi kartı asgari ödemesi yapılamadı: ${tl(ceza)} gecikme cezası, kredi notun düştü.');
        }
        final faiz = b.kartBorcu * b.kartFaizi / 12 + ceza;
        b.kartBorcu += faiz;
        merkez.last.faiz += faiz;
      }
    }
    for (var i = 0; i < 2; i++) {
      if (b.doviz[i] <= 0) continue;
      final f = b.doviz[i] * dovizFaizi[i] / 12;
      final tutar = f * dovizKuru(i);
      b.doviz[i] += f;
      b.dovizMaliyet[i] += tutar;
      merkez.last.finans += tutar;
    }
    _krediNotuAyi();
  }

  /// Bu ayın faaliyet nakit akışının faaliyet girişlerine oranı (-1..1).
  double get faaliyetNakitOrani {
    final d = muhasebe.defter;
    var giris = 0.0;
    for (final k in d.giris.keys) {
      if (nakitKalemi(k).bolum == NakitBolumu.faaliyet) giris += d.giris[k]!;
    }
    final net = d.bolumNet(NakitBolumu.faaliyet);
    return (net / max(100000 * endeks, giris)).clamp(-1.0, 1.0);
  }

  int get krediNotuHedef {
    final bl = bilanco;
    return krediNotuHedefi(
      odemeOrani: banka.odemeOrani,
      nakitOrani: faaliyetNakitOrani,
      deger: deger,
      itibar: (ihaleDurumu.itibar + pazarlama.itibar) / 2,
      kaldirac: bl.toplamVarlik <= 0 ? 1 : bl.toplamBorc / bl.toplamVarlik,
    );
  }

  void _krediNotuAyi() {
    final h = krediNotuHedef;
    banka.krediNotu = (banka.krediNotu + ((h - banka.krediNotu) * 0.1).round()).clamp(0, 1900);
  }
}
