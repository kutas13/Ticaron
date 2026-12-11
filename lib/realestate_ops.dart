// G11: Gayrimenkul ve inşaat, oyun tarafı (Oyun sınıfının parçası).
//
// * Değer canlı hesaplanır: m² x il m² fiyatı (G06 ilMulkFiyati: enflasyon, il büyümesi, G08 olayları) x tür/il faktörü.
//   Kira da değerle ve ilin talebiyle (G06) ve G08 kira etkisiyle değişir.
// * Muhasebe TEK yerden akar: _gmGelir (kira, ön satış teslimi) ve _gmGider (bakım, vergi/harç, komisyon) merkez AyHesabi'na yazar.
//   Alış bedeli gider değildir (varlık); harç/komisyon giderdir. Satışta gelir = satış bedeli, SMM = defter maliyeti.
// * Şirket değerine (deger) dahil: gayrimenkullerin piyasa değeri + inşaat halindeki projelerin maliyeti - ön satış avansı. Sube.mulk
//   (dükkânın kendi binası) ve fabrika arsası AYRI kalır (çifte sayım yok); kendi gayrimenkulünü kullanan işletme kira ödemez.
// * İnşaat: arsa piyasa değeriyle projeye aktarılır; her gün ilerleme için malzeme önce fabrika/depo/şube rafı stoğundan gerçekten
//   düşülür (G02/G03), eksik piyasadan alınır; işçilik nakit ödenir. Para ya da malzeme yoksa şantiye durur, hiçbir şey negatife düşmez.
// * Kendi müteahhit şubesi (G04) işçiliği ucuzlatır ve işi hızlandırır; G10 inşaat ihaleleri aynı kapasiteyi paylaşır.
part of 'game.dart';

/// Gayrimenkul bölümünün görünmeye başladığı en yüksek şirket değeri; inşaat sekmesi için ikinci eşik.
const gmAcilisDegeri = 2500000.0, gmInsaatAcilisi = 10000000.0;

extension GayrimenkulOps on Oyun {
  // --- Açılış ---

  /// Kademeli açılış: yeni oyuncuya görünmez; bir kez mülkü/projesi olan oyuncuya hep açık.
  bool get gayrimenkulAcik => gayrimenkul.mulkler.isNotEmpty || gayrimenkul.projeler.isNotEmpty || enYuksekDeger >= gmAcilisDegeri;
  bool get insaatAcik => gayrimenkul.projeler.isNotEmpty || enYuksekDeger >= gmInsaatAcilisi;
  bool turAcik(MulkTuru t) => enYuksekDeger >= t.bilgi.acilis || gayrimenkul.mulkler.any((m) => m.tur == t);

  /// Eşzamanlı proje sınırı: şirket büyüdükçe artar.
  int get gmProjeSiniri => min(enFazlaProje, 1 + (enYuksekDeger >= 50000000 ? 1 : 0) + (enYuksekDeger >= 300000000 ? 1 : 0) + (enYuksekDeger >= 2000000000 ? 1 : 0));

  // --- Değer ve kira ---

  double _ilKent(int plaka) => min(1.0, sqrt(ilBul(plaka).veri.nufusBin / 6000));

  double _faktor(MulkTuru t, int plaka) {
    final v = ilBul(plaka).veri;
    return ilDegerFaktoru(t, turizm: v.turizm, sanayi: v.sanayi, tarim: v.tarim, lojistik: v.lojistik, alimGucu: v.alimGucu);
  }

  /// Bu türün bu ildeki m² piyasa fiyatı (kalite ve durum hariç).
  double mulkM2Fiyati(MulkTuru t, int plaka) {
    final b = t.bilgi;
    return ilMulkFiyati(plaka, arsa: b.arsaTabanli) * b.fiyat * _faktor(t, plaka) * pow(ilEndeksi(plaka), b.duyarlilik);
  }

  double _durumCarpani(Mulk m) => m.bilgi.yapi ? 0.82 + 0.18 * m.durum : 1.0;

  /// Gayrimenkulün güncel piyasa değeri (tüm birimler).
  double mulkDegeri(Mulk m) => m.m2 * mulkM2Fiyati(m.tur, m.plaka) * m.kalite * _durumCarpani(m);

  /// Yıllık kira getirisi (değer oranı): türün tabanı x ilin talebi.
  double kiraGetirisi(MulkTuru t, int plaka) {
    final v = ilBul(plaka).veri;
    final talep = ilKiraTalebi(t, turizm: v.turizm, sanayi: v.sanayi, tarim: v.tarim, lojistik: v.lojistik, alimGucu: v.alimGucu, kent: _ilKent(plaka));
    return t.bilgi.getiri * (0.8 + 0.4 * talep);
  }

  /// Doluluk: ilin müşteri talebine (G06) bağlı; otelde mevsim de etkiler.
  double mulkDoluluk(MulkTuru t, int plaka) {
    final taban = (0.70 + 0.25 * ilBul(plaka).talep).clamp(0.72, 0.97);
    if (t != MulkTuru.otel) return taban;
    return taban * mevsimCarpani(meslekBul('Pansiyon'), plaka, tarih.mevsim).clamp(0.6, 1.5);
  }

  /// Hepsi kiradaymış gibi aylık brüt kira (KDV hariç): değer x getiri / 12 x doluluk x bakım durumu x G08 kira etkisi.
  double mulkTamKira(Mulk m) {
    final k = kiraGetirisi(m.tur, m.plaka) * mulkDoluluk(m.tur, m.plaka) * (m.bilgi.yapi ? 0.7 + 0.3 * m.durum : 1.0) * haberEtkisi.kiraIl(m.plaka);
    return mulkDegeri(m) * k / 12;
  }

  /// Kiraya verilen ve kendi işletmen tarafından kullanılmayan pay (0-1).
  double mulkKiraOrani(Mulk m) {
    final kullanilan = min(1.0, m.kullanan.length / m.bilgi.kapasite);
    return (m.kiradaAdet / m.adet) * (1 - kullanilan);
  }

  /// Şu anki aylık net kira geliri (KDV hariç).
  double mulkAylikKira(Mulk m) => mulkTamKira(m) * mulkKiraOrani(m);

  double mulkAylikBakim(Mulk m) => mulkDegeri(m) * m.bilgi.bakim / 12;
  double mulkAylikVergi(Mulk m) => mulkDegeri(m) * m.bilgi.vergi / 12;

  /// İşletmenin bu gayrimenkulü kullanıp kira ödemeyip ödemediği (şube 's...', depo 'd<plaka>', fabrika 'f<id>').
  bool gmKullaniliyor(String anahtar) => gayrimenkul.kullanilanlar.contains(anahtar);
  String gmSubeAnahtari(Sube s) => 's${s.plaka}.${s.meslekAdi}.${s.no}';

  // --- Toplamlar (şirket değeri) ---

  double get gmMulkDegeri {
    var t = 0.0;
    for (final m in gayrimenkul.mulkler) {
      t += mulkDegeri(m);
    }
    return t;
  }

  /// İnşaat halindeki projelerin maliyeti (arsa + malzeme + işçilik).
  double get gmInsaatDegeri => gayrimenkul.projeler.fold(0.0, (t, p) => t + p.maliyet);

  /// Ön satışta tahsil edilen, teslime kadar borç sayılan avans.
  double get gmOnSatisBorcu => gayrimenkul.projeler.fold(0.0, (t, p) => t + p.onTutar);

  /// Şirket değerine katkı (deger).
  double get gayrimenkulDegeri => gayrimenkul.bos ? 0 : gmMulkDegeri + gmInsaatDegeri - gmOnSatisBorcu;

  double get gmAylikKira => gayrimenkul.mulkler.fold(0.0, (t, m) => t + mulkAylikKira(m));
  double get gmAylikGider => gayrimenkul.mulkler.fold(0.0, (t, m) => t + mulkAylikBakim(m) + mulkAylikVergi(m));

  // --- Muhasebe (tek yer) ---

  void _gmGelir(double net, double kdvOrani) => _kalemle('gayrimenkul', () {
    if (net <= 0 || !net.isFinite) return;
    final kdv = net * kdvOrani;
    para += net + kdv;
    kdvHesaplanan += kdv;
    merkez.last.gelir += net;
  });

  /// Gider: harç ve vergi -> vergi kalemi; bakım, komisyon -> fatura kalemi. Kasadan düşer (kontrol çağıranda).
  void _gmGider({double vergi = 0, double fatura = 0}) => _kalemle('gayrimenkul', () {
    if (vergi + fatura <= 0) return;
    para -= vergi + fatura;
    merkez.last
      ..vergi += vergi
      ..fatura += fatura;
  });

  // --- Satın alma ---

  /// Bir türün (m², il) bu haftaki ilan kalitesi ve fiyatı: kalite iyiyse fiyat da biraz yüksektir (değerinin yarısı kadar).
  double ilanKalitesiBu(MulkTuru t, int plaka, double m2) => ilanKalitesi(bugun ~/ 7, plaka, t, m2);

  double mulkAlisFiyati(MulkTuru t, int plaka, double m2) => (m2 * mulkM2Fiyati(t, plaka) * (1 + (ilanKalitesiBu(t, plaka, m2) - 1) * 0.5)).roundToDouble();
  double mulkAlisMasrafi(double fiyat) => (fiyat * (tapuHarci + emlakKomisyonu)).ceilToDouble();

  /// Satın alır; hata varsa nedenini yazı olarak döndürür (null: tamam).
  String? mulkSatinAl(MulkTuru t, int plaka, double m2) => _kalemle('gayrimenkul', () {
    final b = t.bilgi;
    if (!turAcik(t)) return 'Bu tür henüz açılmadı.';
    if (!b.boyutlar.contains(m2)) return 'Geçersiz boyut.';
    if (plaka < 1 || plaka > 81) return 'Geçersiz il.';
    if (gayrimenkul.mulkler.length >= enFazlaMulk) return 'Portföy dolu ($enFazlaMulk gayrimenkul). Birini sat.';
    final fiyat = mulkAlisFiyati(t, plaka, m2), masraf = mulkAlisMasrafi(fiyat);
    if (!fiyat.isFinite || fiyat <= 0) return 'Fiyat hesaplanamadı.';
    if (para < fiyat + masraf) return 'Yeterli paran yok.';
    final adet = b.konut ? max(1, (m2 / b.birimM2).floor()) : 1;
    final kalite = ilanKalitesiBu(t, plaka, m2);
    para -= fiyat;
    _gmGider(vergi: fiyat * tapuHarci, fatura: fiyat * emlakKomisyonu);
    final m = Mulk(++gayrimenkul.sayac, t, plaka, m2, adet, kalite: kalite, maliyet: fiyat, alisGunu: bugun, sonGun: bugun);
    if (t != MulkTuru.arsa) m.kiradaAdet = adet;
    gayrimenkul.mulkler.add(m);
    gayrimenkul.yenile();
    _haber('🏢', '${ilBul(plaka).ad}: ${b.ad.toLowerCase()} satın alındı (${tl(fiyat)}).');
    _bildir();
    return null;
  });

  // --- Satış ---

  bool _kdvliSatis(Mulk m) => m.yeni && m.bilgi.insa && bugun - m.alisGunu < yeniYapiGunu;
  double _satisKdv(Mulk m) => _kdvliSatis(m) ? (m.bilgi.konut ? 0.10 : 0.20) : 0;

  /// Satışta kasaya girecek tutar (masraflar düşülmüş) - [adet] birim için.
  double mulkSatisNet(Mulk m, [int? adet]) {
    final n = (adet ?? m.adet).clamp(1, m.adet);
    final v = mulkDegeri(m) * n / m.adet;
    return (v - v * (tapuHarci + emlakKomisyonu)).roundToDouble();
  }

  /// Satar (konutta [adet] birim). Gelir = satış bedeli (KDV hariç), SMM = defter maliyeti; hata yazısı ya da null.
  String? gayrimenkulSat(Mulk m, [int? adet]) => _kalemle('gayrimenkul', () {
    if (!gayrimenkul.mulkler.contains(m)) return 'Bu gayrimenkul artık yok.';
    final n = (adet ?? m.adet);
    if (n < 1 || n > m.adet) return 'Geçersiz adet.';
    _gmDonem(m, bugun);
    final oran = n / m.adet;
    final deger = mulkDegeri(m) * oran;
    final kdv = _satisKdv(m);
    final net = deger / (1 + kdv), masraf = deger * (tapuHarci + emlakKomisyonu);
    final smm = m.maliyet * oran;
    para += deger;
    kdvHesaplanan += deger - net;
    merkez.last
      ..gelir += net
      ..smm += smm;
    _gmGider(vergi: deger * tapuHarci, fatura: deger * emlakKomisyonu);
    gayrimenkul.satisKari += net - smm - masraf;
    if (n >= m.adet) {
      gayrimenkul.mulkler.remove(m);
    } else {
      m
        ..m2 *= 1 - oran
        ..maliyet -= smm
        ..adet -= n
        ..kiradaAdet = min(m.kiradaAdet, m.adet - n);
    }
    gayrimenkul.yenile();
    _bildir();
    return null;
  });

  /// Kiradaki birim sayısını ayarlar (kullanımdaki pay otomatik düşer).
  void mulkKiraAyarla(Mulk m, int adet) {
    if (!gayrimenkul.mulkler.contains(m)) return;
    _gmDonem(m, bugun);
    m.kiradaAdet = adet.clamp(0, m.adet);
    _bildir();
  }

  // --- Kendi işletmende kullanma (kira gideri düşer) ---

  /// Bu gayrimenkulü kullanabilecek, aynı ildeki, henüz bir gayrimenkul kullanmayan işletmeler: (anahtar, ad).
  List<(String, String)> kullanilabilirIsletmeler(Mulk m) {
    final l = <(String, String)>[];
    if (m.kullanan.length >= m.bilgi.kapasite) return l;
    switch (m.bilgi.kullanim) {
      case MulkKullanim.sube:
        for (final s in subeler) {
          final a = gmSubeAnahtari(s);
          if (s.plaka == m.plaka && !s.mulk && !gmKullaniliyor(a)) l.add((a, '${s.ad} • kira / 30 dk ${tl(kiraBrut(s))}'));
        }
      case MulkKullanim.depo:
        for (final d in depolar) {
          if (d.plaka == m.plaka && !gmKullaniliyor('d${d.plaka}')) l.add(('d${d.plaka}', '${d.ad} • kira / 30 dk ${tl(depoKira(d))}'));
        }
      case MulkKullanim.fabrika:
        for (final f in fabrikalar) {
          if (f.plaka == m.plaka && !f.arsa && !gmKullaniliyor('f${f.id}')) l.add(('f${f.id}', '${f.ad} • kira / 30 dk ${tl(fabrikaKiraBrut(f))}'));
        }
      case MulkKullanim.yok:
        break;
    }
    return l;
  }

  bool mulkKullan(Mulk m, String anahtar) {
    if (!gayrimenkul.mulkler.contains(m) || !kullanilabilirIsletmeler(m).any((e) => e.$1 == anahtar)) return false;
    _gmDonem(m, bugun);
    m.kullanan.add(anahtar);
    gayrimenkul.yenile();
    _bildir();
    return true;
  }

  void mulkKullanimiBirak(Mulk m, String anahtar) {
    _gmDonem(m, bugun);
    if (m.kullanan.remove(anahtar)) {
      gayrimenkul.yenile();
      _bildir();
    }
  }

  /// İşletmenin gayrimenkulü kullandığı yerin adı (yoksa null); arayüz için.
  String? gmKullanilanYer(String anahtar) {
    for (final m in gayrimenkul.mulkler) {
      if (m.kullanan.contains(anahtar)) return '${ilBul(m.plaka).ad} ${m.tur.ad.toLowerCase()}';
    }
    return null;
  }

  // --- Dönem hesabı (kira geliri, bakım, vergi): ay sonunda ve satış/ayar öncesi ---

  /// [son] gününe kadar olan kira, bakım ve emlak vergisini işler. Bakım nakit yoksa yapılmaz ve yapı eskir.
  void _gmDonem(Mulk m, int son) {
    final gun = min(30, son - m.sonGun);
    if (gun <= 0) return;
    m.sonGun = son;
    final f = gun / 30;
    final kira = (mulkAylikKira(m) * f).roundToDouble();
    if (kira > 0) {
      _gmGelir(kira, m.bilgi.konut || !m.bilgi.yapi ? 0.0 : 0.2);
      gayrimenkul.kiraToplami += kira;
    }
    final vergi = (mulkAylikVergi(m) * f).roundToDouble();
    if (vergi > 0) _gmGider(vergi: vergi);
    final bakim = (mulkAylikBakim(m) * f).roundToDouble();
    if (bakim > 0) {
      if (para >= bakim) {
        _gmGider(fatura: bakim);
        m.durum = min(1.0, m.durum + 0.04 * f);
      } else if (m.bilgi.yapi) {
        m.durum = max(0.0, m.durum - 0.06 * f);
      }
    }
  }

  void _gayrimenkulAyi() {
    if (gayrimenkul.mulkler.isEmpty) return;
    final son = ay * 30; // _ayiKapat çağrıldığında ay henüz artmamıştır; ayın bitişi
    for (final m in gayrimenkul.mulkler) {
      _gmDonem(m, son);
    }
    // Artık var olmayan şube/depo/fabrikaları kullanımdan çıkar.
    final mevcut = {for (final s in subeler) gmSubeAnahtari(s), for (final d in depolar) 'd${d.plaka}', for (final f in fabrikalar) 'f${f.id}'};
    for (final m in gayrimenkul.mulkler) {
      m.kullanan.removeWhere((a) => !mevcut.contains(a));
    }
    gayrimenkul.yenile();
  }

  // --- İnşaat ---

  /// Kendi müteahhit şuben (G04) varsa işçilik ucuzlar, iş hızlanır.
  int get gmMuteahhitSayisi => subeler.where((s) => mekanik(s) is InsaatDurumu).length;
  double get gmIscilikCarpani => gmMuteahhitSayisi > 0 ? 0.9 : 1.15;

  /// İnşaat hızı: müteahhitsiz taşeronla yavaş; G10 inşaat ihaleleri aynı kapasiteyi paylaşır.
  double get gmInsaatHizi {
    final n = gmMuteahhitSayisi;
    var h = n == 0 ? 0.75 : 1.0 + min(0.3, 0.1 * (n - 1));
    if (n > 0) {
      var kap = 0.0;
      for (final s in subeler) {
        kap += ihaleSubeKapasitesi(s, IhaleTuru.insaat);
      }
      final yuk = _ihaleToplamYuk(IhaleTuru.insaat);
      if (kap > 0 && yuk > 0) h *= 1 - 0.4 * min(1.0, yuk / kap);
    }
    return h;
  }

  /// Aktif projelerin G10 inşaat ihale kapasitesinden aldığı pay (günlük yük birimi).
  double get gmInsaatYuku => gayrimenkul.projeler.where((p) => p.insaatta).length * 0.25;

  /// Arsadan projeye aktarılacak plan (yalnızca hesap; kayıt oluşturmaz).
  GmPlan insaatPlani(MulkTuru t, double arsaM2, int plaka, int kalite) {
    final b = t.bilgi;
    final k = kalite.clamp(0, 2);
    final brut = (arsaM2 * b.emsal / 10).floor() * 10.0;
    final adet = b.konut ? max(1, (brut / b.birimM2).floor()) : 1;
    final v = ilBul(plaka).veri;
    final olcek = brut * b.maliyet * insaatKaliteMaliyet[k];
    final mal = {for (final e in insaatMalzemesi.entries) e.key: (e.value * olcek).ceilToDouble()};
    final isc = olcek * insaatIscilikM2 * v.maas * endeks * haberEtkisi.maas * gmIscilikCarpani;
    final dgr = olcek * insaatDigerM2 * (0.9 + 0.1 * ilBul(plaka).kira) * endeks;
    final sure = ((b.sure + sqrt(brut) * 0.9) * insaatKaliteSure[k]).round();
    final arsaDegeri = arsaM2 * mulkM2Fiyati(MulkTuru.arsa, plaka);
    var malTutar = 0.0;
    for (final e in mal.entries) {
      malTutar += e.value * malDegeri(e.key, plaka) * 1.10;
    }
    final beklenen = brut * mulkM2Fiyati(t, plaka) * insaatKaliteDeger[k];
    return GmPlan(brut, adet, sure, b.ruhsat, mal, isc.roundToDouble(), dgr.roundToDouble(), arsaDegeri, malTutar, beklenen);
  }

  /// Ruhsat ve proje harcı: yapı bedelinin %1'i, projeye eklenir.
  double insaatRuhsatHarci(GmPlan p) => ((p.iscilik + p.diger + p.malzemeTutari) * 0.01).roundToDouble();

  /// Arsa gayrimenkulünden proje başlatır; hata yazısı ya da null.
  String? insaatBaslat(Mulk arsa, MulkTuru t, int kalite) => _kalemle('gayrimenkul', () {
    final b = t.bilgi;
    if (!insaatAcik) return 'İnşaat henüz açılmadı.';
    if (!gayrimenkul.mulkler.contains(arsa) || arsa.tur != MulkTuru.arsa) return 'Önce bir arsa seç.';
    if (!b.insa) return 'Bu tür inşa edilemez.';
    if (!turAcik(t)) return 'Bu tür henüz açılmadı.';
    if (arsa.kullanan.isNotEmpty) return 'Arsa kullanımda.';
    if (arsa.m2 < b.minArsa) return 'Bu proje için arsa en az ${b.minArsa.round()} m² olmalı.';
    if (gayrimenkul.projeler.where((p) => !p.bitti).length >= gmProjeSiniri) return 'Eşzamanlı proje sınırına ulaştın ($gmProjeSiniri).';
    final plan = insaatPlani(t, arsa.m2, arsa.plaka, kalite);
    final harc = insaatRuhsatHarci(plan);
    final gunluk = (plan.iscilik + plan.diger) / max(1, plan.sure);
    if (para < harc + gunluk * 10) return 'Ruhsat harcı ve ilk 10 dakikanın işçiliği için yeterli paran yok (${tl(harc + gunluk * 10)}).';
    final arsaDegeri = mulkDegeri(arsa);
    para -= harc;
    final p = GmProje(++gayrimenkul.sayac, t, arsa.plaka, arsa.m2, plan.brut, plan.adet, kalite.clamp(0, 2), plan.sure, bugun, plan.iscilik, plan.diger, plan.malzeme,
        ruhsat: plan.ruhsat, maliyet: arsaDegeri + harc);
    gayrimenkul.mulkler.remove(arsa);
    gayrimenkul.projeler.add(p);
    gayrimenkul.yenile();
    _haber('📐', '${ilBul(arsa.plaka).ad}: ${b.ad.toLowerCase()} projesi için ruhsat süreci başladı.');
    _bildir();
    return null;
  });

  /// Ön satışta bir birimin fiyatı (KDV dahil): piyasa değerinin %92'si.
  double onSatisBirimFiyati(GmProje p) => (p.brut * mulkM2Fiyati(p.tur, p.plaka) * insaatKaliteDeger[p.kalite] / p.adet * 0.92).roundToDouble();

  /// Ön satışa açılabilecek en çok birim (konut türleri, ruhsat sonrası, toplamın %60'ı).
  int onSatisEnCok(GmProje p) {
    if (!p.tur.bilgi.konut || p.ruhsat > 0 || p.bitti) return 0;
    return max(0, (p.adet * 0.6).floor() - p.onAdet);
  }

  /// Ön satış yapar: avans hemen kasaya girer (teslime kadar borç), teslimde gelir olur.
  String? onSatisYap(GmProje p, int adet) => _kalemle('gayrimenkul', () {
    if (!gayrimenkul.projeler.contains(p)) return 'Proje yok.';
    if (adet < 1 || adet > onSatisEnCok(p)) return 'En fazla ${onSatisEnCok(p)} birim ön satışa açılabilir.';
    final tutar = onSatisBirimFiyati(p) * adet;
    p
      ..onAdet += adet
      ..onTutar += tutar;
    para += tutar;
    _bildir();
    return null;
  });

  /// Günlük proje işlemi (_gunGecti'den).
  void _gayrimenkulGunu() {
    if (gayrimenkul.projeler.isEmpty) return;
    for (final p in [...gayrimenkul.projeler]) {
      _gmProjeGunu(p);
    }
  }

  void _gmProjeGunu(GmProje p) => _kalemle('gayrimenkul', () {
    if (p.ruhsat > 0) {
      p.ruhsat--;
      p.durum = p.ruhsat > 0 ? 'Ruhsat bekleniyor (${p.ruhsat} dk)' : 'Ruhsat çıktı';
      return;
    }
    final dp = min(1 - p.ilerleme, gmInsaatHizi / p.sure);
    final hedef = p.ilerleme + dp;
    // Bugünkü ilerleme için gereken malzeme (tam birim) ve eksiğin piyasa maliyeti.
    final gerek = <String, double>{};
    var nakit = (p.iscilik + p.diger) * dp;
    for (final e in p.malPlan.entries) {
      final n = max(0.0, (e.value * hedef - (p.malTeslim[e.key] ?? 0) - 1e-9).ceilToDouble());
      if (n <= 0) continue;
      gerek[e.key] = n;
      final eksik = max(0.0, n - ihaleMalStogu(e.key));
      nakit += eksik * malDegeri(e.key, p.plaka) * 1.10 * (1 + malKdv(e.key));
    }
    if (para < nakit) {
      p.durum = 'Durdu: nakit yetersiz (${tl(nakit)} gerekli)';
      return;
    }
    var maliyet = (p.iscilik + p.diger) * dp;
    para -= maliyet;
    for (final e in gerek.entries) {
      final (alinan, tutar) = _ihaleMalAl(e.key, e.value);
      maliyet += tutar;
      final eksik = e.value - alinan;
      if (eksik > 1e-9) {
        final net = eksik * malDegeri(e.key, p.plaka) * 1.10;
        para -= net * (1 + malKdv(e.key));
        kdvIndirilecek += net * malKdv(e.key);
        maliyet += net;
      }
      p.malTeslim[e.key] = (p.malTeslim[e.key] ?? 0) + e.value;
    }
    p.maliyet += maliyet;
    p.ilerleme = min(1.0, hedef);
    p.durum = 'İnşaat sürüyor';
    if (p.ilerleme >= 1 - 1e-9) _gmProjeBitir(p);
  });

  void _gmProjeBitir(GmProje p) => _kalemle('gayrimenkul', () {
    p.ilerleme = 1;
    final b = p.tur.bilgi;
    final kalan = p.adet - p.onAdet;
    // Ön satış teslimi: avans gelire döner (KDV ayrılır), maliyet payı SMM'ye yazılır; gecikmede ceza.
    if (p.onAdet > 0) {
      final kdvO = b.konut ? 0.10 : 0.20;
      final net = p.onTutar / (1 + kdvO);
      final smm = p.maliyet * p.onAdet / p.adet;
      merkez.last
        ..gelir += net
        ..smm += smm;
      kdvHesaplanan += p.onTutar - net;
      gayrimenkul.satisKari += net - smm;
      final gecikme = bugun - p.baslangic - b.ruhsat - p.sure;
      if (gecikme > 60) {
        final ceza = min(p.onTutar * 0.04, max(0.0, para));
        para -= ceza;
        merkez.last.smm += ceza;
        _haber('⚖️', '${ilBul(p.plaka).ad} projesi geç teslim edildi; ön satış alıcılarına ${tl(ceza)} gecikme tazminatı ödendi.');
      }
    }
    if (kalan > 0) {
      final oran = kalan / p.adet;
      final m = Mulk(++gayrimenkul.sayac, p.tur, p.plaka, p.brut * oran, kalan,
          kalite: insaatKaliteDeger[p.kalite], maliyet: p.maliyet * oran, alisGunu: bugun, sonGun: bugun, yeni: true)
        ..kiradaAdet = kalan;
      gayrimenkul.mulkler.add(m);
    }
    gayrimenkul.projeler.remove(p);
    gayrimenkul.yenile();
    _haber('🏗️', '${ilBul(p.plaka).ad}: ${b.ad.toLowerCase()} projesi tamamlandı${p.onAdet > 0 ? ' (${p.onAdet} birim ön satıştan teslim edildi)' : ''}.');
  });

  // --- Kayıt ---

  Map<String, dynamic> _gayrimenkulKaydi() => gayrimenkul.bos ? const {} : {'gm': gayrimenkul.toJson()};

  void _gayrimenkulYukle(Map<String, dynamic> j) => gayrimenkul.yukle(j['gm'], gecerliMal);
}

/// İnşaat planı özeti (arayüz önizlemesi ve proje başlatma).
class GmPlan {
  final double brut, iscilik, diger, arsaDegeri, malzemeTutari, beklenenDeger;
  final int adet, sure, ruhsat;
  final Map<String, double> malzeme;
  const GmPlan(this.brut, this.adet, this.sure, this.ruhsat, this.malzeme, this.iscilik, this.diger, this.arsaDegeri, this.malzemeTutari, this.beklenenDeger);

  double get toplamMaliyet => arsaDegeri + iscilik + diger + malzemeTutari;
  double get beklenenKar => beklenenDeger - toplamMaliyet;
}
