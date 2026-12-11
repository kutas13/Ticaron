// G08: Ekonomi haberleri ve dinamik olaylar, saf mantık (ağ ve arayüz yok).
//
// Küresel olaylar SUNUCUDAN değil, oyun tarihinden deterministik tohumla üretilir: aynı tarih her cihazda
// aynı olayları verir, böylece bütün oyuncular aynı küresel haberi aynı oyun gününde yaşar (online adalet).
// Kişisel/rastgele olaylar (viral, festival, kar...) economy.dart'taki eski rastgele akışta kalır.
// Bütün haberler KURGUSAL oyun içi olaylardır; gerçek kişi, kurum ya da rakam anlatmaz.
import 'data.dart';
import 'economy.dart';
import 'products.dart';
import 'provinces.dart';

/// Olay üretim penceresi (gün): her pencerede en çok bir küresel olay başlar. Pencere numarası "olay no"dur.
const haberPencere = 6;

/// Küresel olay başlama olasılığı (pencere başına).
const haberOlasiligi = 0.52;

/// Olay bitişinden sonra kayıtlı haber geçmişi üst sınırı.
const haberGecmisSiniri = 60;

/// Platformdan bağımsız küçük, tohumlu sayı üretici (32 bit LCG; Dart Random'un sürüm farklarına bağlı kalmaz).
class HaberTohumu {
  int _s;
  HaberTohumu(int a, int b) : _s = ((a * 73856093) ^ (b * 19349663) ^ 0x1F3D5B79) & 0xFFFFFFFF {
    for (var i = 0; i < 4; i++) {
      _adim();
    }
  }

  int _adim() => _s = (_s * 1664525 + 1013904223) & 0xFFFFFFFF;

  /// [0, 1)
  double d() => ((_adim() >> 8) & 0xFFFFFF) / 16777216.0;

  /// [0, n)
  int n(int n) => (d() * n).floor().clamp(0, n - 1);
}

List<OlayTipi> get _kureselTipler => [for (final t in olayTipleri) if (t.kuresel) t];

OlayTipi? _agirlikliSec(HaberTohumu r, List<OlayTipi> l) {
  if (l.isEmpty) return null;
  final toplam = l.fold(0.0, (t, x) => t + x.agirlik);
  var v = r.d() * toplam;
  for (final t in l) {
    v -= t.agirlik;
    if (v < 0) return t;
  }
  return l.last;
}

/// İlleri bir ölçüte göre sıralanmış en iyi [n] il (plaka).
List<int> _enIyiIller(int Function(IlVerisi) puan, int n) {
  final l = [...ilVerileri]..sort((a, b) {
      final c = puan(b).compareTo(puan(a));
      return c != 0 ? c : a.plaka.compareTo(b.plaka);
    });
  return [for (final v in l.take(n)) v.plaka];
}

final _tarimIlleri = _enIyiIller((v) => v.tarim, 18);
final _turizmIlleri = _enIyiIller((v) => v.turizm, 14);

/// Tekstil ihracatından etkilenen iller.
const tekstilIlleri = [16, 20, 27, 46, 34, 35];

/// Yatırım teşvikinden yararlanan iller (olayın başlangıç gününden deterministik, 6 il).
List<int> tesvikIlleri(int baslangic) {
  final r = HaberTohumu(baslangic, 77);
  // Küçük ve orta ölçekli illerden seçilir.
  final aday = [for (final il in iller) if (il.buyukluk < 2) il.plaka];
  final secilen = <int>[];
  while (secilen.length < 6 && secilen.length < aday.length) {
    final p = aday[r.n(aday.length)];
    if (!secilen.contains(p)) secilen.add(p);
  }
  return secilen..sort();
}

/// Olayın ekonomik olarak etkilediği iller.
List<int> olayIlleri(Olay o) {
  if (o.il != null && o.tip.ilBazli && o.id != 'viral') return [o.il!];
  return switch (o.id) {
    'tesvik' => tesvikIlleri(o.baslangic),
    'tekstil' => tekstilIlleri,
    _ => const [],
  };
}

/// İlk ham seçim: pencerenin olayı (zincir ve tekrar önleme olmadan).
({OlayTipi tip, int bas, HaberTohumu r})? _temel(int donem) {
  if (donem < 0) return null;
  final r = HaberTohumu(donem, 1);
  if (r.d() >= haberOlasiligi) return null;
  final bas = donem * haberPencere + r.n(haberPencere - 1);
  final mevsim = Tarih.gunden(bas).mevsim;
  final tip = _agirlikliSec(r, [for (final t in _kureselTipler) if (t.mevsimler.isEmpty || t.mevsimler.contains(mevsim)) t]);
  return tip == null ? null : (tip: tip, bas: bas, r: r);
}

/// Tekrar önleme olmadan pencerenin olayı. Kuraklıktan sonra çoğunlukla buğday üretimi düşer (zincir).
Olay? _ham(int donem) {
  final t = _temel(donem);
  if (t == null) return null;
  var tip = t.tip;
  final onceki = _temel(donem - 1);
  if (onceki != null && onceki.tip.id == 'kuraklik' && t.r.d() < 0.75) tip = olayTipi('bugday');
  final r = t.r;
  final sure = (tip.sure * (0.9 + 0.2 * r.d())).round();
  final siddet = ((0.8 + 0.4 * r.d()) * 20).round() / 20;
  int? il;
  String? urun;
  if (tip.ilBazli) {
    final l = tip.id == 'kuraklik' ? _tarimIlleri : _turizmIlleri;
    il = l[r.n(l.length)];
  }
  if (tip.id == 'arzSikintisi') {
    final m = tumMeslekler[r.n(tumMeslekler.length)];
    urun = '${m.ad}:${r.n(urunleri(m).length)}';
  }
  return Olay(tip.id, t.bas, t.bas + sure, il: il, siddet: siddet, urun: urun);
}

/// [donem] penceresinde başlayan küresel olay (yoksa null). Aynı tipin etkisi sürerken tekrar başlamaz.
Olay? kuresselOlay(int donem) {
  final o = _ham(donem);
  if (o == null) return null;
  for (var k = 1; k <= 9; k++) {
    final e = _ham(donem - k);
    if (e != null && e.id == o.id && e.bitis > o.baslangic) return null;
  }
  return o;
}

/// Bu oyun gününde başlayan küresel olaylar.
List<Olay> kuresselOlaylar(int gun) {
  if (gun < 0) return const [];
  final o = kuresselOlay(gun ~/ haberPencere);
  return o != null && o.baslangic == gun ? [o] : const [];
}

/// Bu gün etkisi süren (başlamış, bitmemiş) küresel olaylar.
List<Olay> aktifKuresel(int gun) {
  final l = <Olay>[];
  for (var d = gun ~/ haberPencere; d >= 0 && d >= gun ~/ haberPencere - 9; d--) {
    final o = kuresselOlay(d);
    if (o != null && o.baslangic <= gun && o.bitis > gun) l.add(o);
  }
  return l..sort((a, b) => a.baslangic.compareTo(b.baslangic));
}

/// Kademeli etki gücü (0-1): ilk %20'de yükselir, son %30'da söner. Küresel olmayan olaylar tam güçte.
double olayGucu(Olay o, int bugun) {
  if (!o.tip.kuresel) return 1;
  final sure = (o.bitis - o.baslangic).clamp(1, 1 << 30);
  final giris = (sure * 0.2).clamp(2.0, 8.0), cikis = (sure * 0.3).clamp(3.0, 12.0);
  final yas = bugun - o.baslangic + 1, kalan = o.bitis - bugun;
  if (yas <= 0 || kalan <= 0) return 0;
  return [1.0, yas / giris, kalan / cikis].reduce((a, b) => a < b ? a : b).clamp(0.0, 1.0).toDouble();
}

// --- Birleşik etki ---

/// Aktif olayların maaş, kira, elektrik, faiz, enflasyon, il endeksi ve kurulum üzerindeki toplam etkisi.
/// Oyun her gün yeniden hesaplar; kaydedilmez, olay bitince kendiliğinden 1'e (0'a) döner.
class HaberEtkisi {
  final double maas, elektrik, kira, mulk, faiz, enflasyon;
  final Map<int, double> ilKira, ilEndeks, kurulum;
  const HaberEtkisi(
      {this.maas = 1,
      this.elektrik = 1,
      this.kira = 1,
      this.mulk = 1,
      this.faiz = 0,
      this.enflasyon = 0,
      this.ilKira = const {},
      this.ilEndeks = const {},
      this.kurulum = const {}});

  static const yok = HaberEtkisi();

  factory HaberEtkisi.hesapla(Iterable<Olay> olaylar) {
    var maas = 1.0, elektrik = 1.0, kira = 1.0, mulk = 1.0, faiz = 0.0, enf = 0.0;
    final ilKira = <int, double>{}, ilEndeks = <int, double>{}, kurulum = <int, double>{};
    for (final o in olaylar) {
      final t = o.tip;
      if (!t.kuresel) continue;
      maas *= o.olcek(t.maas);
      elektrik *= o.olcek(t.elektrik);
      mulk *= o.olcek(t.mulk);
      faiz += t.faiz * o.guc * o.siddet;
      enf += t.enflasyon * o.guc * o.siddet;
      if (t.kira != 1) {
        if (t.ilBazli && o.il != null) {
          ilKira[o.il!] = (ilKira[o.il!] ?? 1) * o.olcek(t.kira);
        } else {
          kira *= o.olcek(t.kira);
        }
      }
      for (final il in olayIlleri(o)) {
        if (t.ilEndeks != 0) ilEndeks[il] = (ilEndeks[il] ?? 1) * (1 + t.ilEndeks * o.guc * o.siddet);
        if (t.kurulum != 1) kurulum[il] = (kurulum[il] ?? 1) * o.olcek(t.kurulum);
      }
    }
    return HaberEtkisi(
        maas: maas,
        elektrik: elektrik,
        kira: kira,
        mulk: mulk,
        faiz: faiz.clamp(-0.12, 0.12).toDouble(),
        enflasyon: enf.clamp(-0.05, 0.2).toDouble(),
        ilKira: ilKira,
        ilEndeks: ilEndeks,
        kurulum: kurulum);
  }

  double kiraIl(int plaka) => kira * (ilKira[plaka] ?? 1);
  double ilEndeksi(int plaka) => ilEndeks[plaka] ?? 1;
  double kurulumIl(int plaka) => kurulum[plaka] ?? 1;
}

// --- Etiketler ve etki özeti ---

String _yz(double c) {
  final p = ((c - 1) * 100).round();
  return '${p >= 0 ? '+' : '-'}%${p.abs()}';
}

/// Haberin etkilediği ürün, sektör, il ve maliyet kalemleri (arayüzdeki etiketler).
List<String> olayEtiketleri(Olay o) {
  final t = o.tip;
  final l = <String>[];
  void ekle(String x) {
    if (!l.contains(x)) l.add(x);
  }

  for (final il in olayIlleri(o).take(6)) {
    ekle(ilBul(il).ad);
  }
  if (o.urun != null) ekle(urunAdiOlay(o.urun!));
  for (final m in t.meslekler.keys) {
    ekle(m);
  }
  for (final m in t.arzMeslekleri.keys.take(3)) {
    ekle(m);
  }
  for (final s in {...t.sektorler.keys, ...t.alisSektorleri}) {
    ekle(s);
  }
  if (t.nakliye != 1 || t.nakliyeSuresi != 1) ekle('Nakliye');
  if (t.maas != 1) ekle('Maaşlar');
  if (t.kira != 1) ekle('Kiralar');
  if (t.elektrik != 1) ekle('Elektrik');
  if (t.faiz != 0) ekle('Faizler');
  if (t.enflasyon != 0) ekle('Enflasyon');
  if (t.genelTalep != 1) ekle('Müşteri talebi');
  if (t.alis != 1 && t.alisSektorleri.isEmpty) ekle('Mal fiyatları');
  if (t.mulk != 1) ekle('Gayrimenkul');
  if (t.kurulum != 1) ekle('Yatırım maliyeti');
  if (t.ilEndeks != 0 && olayIlleri(o).isNotEmpty) ekle('İl ekonomisi');
  if (t.arz != 1 || t.arzMeslekleri.isNotEmpty) ekle('Arz');
  return l;
}

/// Tepe etkilerin okunur özeti (olayın şiddetiyle).
List<String> etkiOzeti(Olay o) {
  final t = o.tip;
  final s = o.siddet;
  double c(double x) => 1 + (x - 1) * s;
  final l = <String>[];
  if (t.genelTalep != 1) l.add('Müşteri talebi ${_yz(c(t.genelTalep))}');
  for (final e in t.meslekler.entries) {
    l.add('${e.key} talebi ${_yz(c(e.value))}');
  }
  if (t.meslekler.isEmpty) {
    for (final e in t.sektorler.entries) {
      l.add('${e.key} talebi ${_yz(c(e.value))}${t.ilBazli ? ' (ilde)' : ''}');
    }
  }
  if (t.alis != 1) {
    l.add('Toptan alış fiyatı ${_yz(c(t.alis))}${t.alisSektorleri.isEmpty ? '' : ' (${t.alisSektorleri.join(', ')})'}');
  }
  if (t.nakliye != 1) l.add('Nakliye ücreti ${_yz(c(t.nakliye))}');
  if (t.nakliyeSuresi != 1) l.add('Sevkiyat süresi ${_yz(c(t.nakliyeSuresi))}');
  if (t.maas != 1) l.add('Maaş giderleri ${_yz(c(t.maas))}');
  if (t.kira != 1) l.add('Kiralar ${_yz(c(t.kira))}${t.ilBazli ? ' (ilde)' : ''}');
  if (t.elektrik != 1) l.add('Elektrik giderleri ${_yz(c(t.elektrik))}');
  if (t.faiz != 0) l.add('Faizler ${t.faiz > 0 ? '+' : '-'}${(t.faiz.abs() * s * 100).toStringAsFixed(1).replaceAll('.', ',')} puan');
  if (t.enflasyon != 0) l.add('Yıllık enflasyon +${(t.enflasyon * s * 100).toStringAsFixed(1).replaceAll('.', ',')} puan');
  if (t.mulk != 1) l.add('Gayrimenkul fiyatı ${_yz(c(t.mulk))}');
  if (t.kurulum != 1) l.add('Fabrika kurulumu ${_yz(c(t.kurulum))} (teşvikli illerde)');
  if (t.ilEndeks != 0 && olayIlleri(o).isNotEmpty) {
    l.add('İl ekonomisi ${t.ilEndeks > 0 ? '+' : '-'}%${(t.ilEndeks.abs() * s * 100).toStringAsFixed(1).replaceAll('.', ',')}');
  }
  if (o.urun != null && t.arz != 1) l.add('${urunAdiOlay(o.urun!)} arzı ${_yz(c(t.arz))}');
  for (final e in t.arzMeslekleri.entries.take(3)) {
    l.add('${e.key} arzı ${_yz(c(e.value))}');
  }
  return l;
}

// --- Öngörü (ön haber) ---

/// Gelecek dönem için olasılıklı ipucu. Kesin değildir: gerçekleşecek bir olayın sinyali daha güçlüdür
/// ama yanlış alarmlar da çıkar. Aynı tarih herkese aynı ipuçlarını verir.
class Ongoru {
  final String tipId;

  /// Bölge ipucu (kesin il değil) ve sektör ipucu.
  final String? bolge, sektor;

  /// Olayın başlayabileceği gün aralığı ve tahmini olasılık (yüzde).
  final int enErken, enGec, olasilik;
  const Ongoru(this.tipId, this.enErken, this.enGec, this.olasilik, {this.bolge, this.sektor});

  OlayTipi get tip => olayTipi(tipId);
  String get ipucu => tip.ipucu;
}

/// [bugun]'den sonra başlayabilecek olayların sinyalleri; en yakın ve en olası önce.
List<Ongoru> ongoruler(int bugun, {int ufuk = 3}) {
  final sonuc = <Ongoru>[];
  final d0 = bugun ~/ haberPencere;
  for (var k = 0; k <= ufuk; k++) {
    final d = d0 + k;
    final bas = d * haberPencere, son = bas + haberPencere - 1;
    if (son <= bugun) continue;
    final erken = bas > bugun ? bas : bugun + 1;
    final gercek = kuresselOlay(d);
    final r = HaberTohumu(d, 2);
    if (gercek != null && gercek.baslangic > bugun) {
      final p = (84 - 9 * k + r.n(11) - 5).clamp(45, 86);
      final il = gercek.il != null ? ilBul(gercek.il!) : null;
      final sektorAdi = gercek.urun != null ? meslekBul(gercek.urun!.substring(0, gercek.urun!.lastIndexOf(':'))).sektor.ad : null;
      sonuc.add(Ongoru(gercek.id, erken, son, p, bolge: il?.bolge, sektor: sektorAdi));
    }
    // Yanlış alarmlar: aynı kaynaktan, gerçekleşmeyecek tipler.
    final mevsim = Tarih.gunden(bas).mevsim;
    final aday = [
      for (final t in _kureselTipler)
        if (t.id != gercek?.id && (t.mevsimler.isEmpty || t.mevsimler.contains(mevsim))) t
    ];
    final adet = gercek == null ? (r.d() < 0.8 ? 1 + r.n(2) : 0) : (r.d() < 0.55 ? 1 : 0);
    final secilen = <String>{};
    for (var i = 0; i < adet && aday.isNotEmpty; i++) {
      final t = _agirlikliSec(r, aday);
      if (t == null || !secilen.add(t.id)) continue;
      sonuc.add(Ongoru(t.id, erken, son, 18 + r.n(25) - 3 * k > 12 ? 18 + r.n(25) - 3 * k : 12));
    }
  }
  sonuc.sort((a, b) {
    final c = a.enErken.compareTo(b.enErken);
    return c != 0 ? c : b.olasilik.compareTo(a.olasilik);
  });
  return sonuc;
}

// --- Haber geçmişi ---

/// Kısa haber geçmişi kaydı. tur: 0 küresel/olay haberi, 1 gerçek oyuncu verisinden türeyen rakip haberi.
class HaberKaydi {
  final int gun, tur, bitis, il;
  final String tipId, urun, metin;
  final double siddet;
  const HaberKaydi(this.gun, this.tur, this.tipId, {this.bitis = 0, this.il = -1, this.urun = '', this.metin = '', this.siddet = 1});

  /// Eski kayıtta olmayan ya da bilinmeyen tipli kayıt gösterilemez.
  bool get gecerli => tur == 1 || olayTipleri.any((t) => t.id == tipId);

  String get baslik {
    if (tur == 1) return metin;
    final o = Olay(tipId, gun, bitis, il: il < 0 ? null : il, urun: urun.isEmpty ? null : urun);
    return o.baslik;
  }

  OlayTipi? get tip => tur == 1 ? null : olayTipi(tipId);

  List<Object> toJson() => [gun, tur, tipId, bitis, il, (siddet * 100).round(), urun, tur == 1 ? metin : ''];

  static HaberKaydi? dene(Object? j) {
    try {
      final l = j as List;
      final k = HaberKaydi(
        (l[0] as num).toInt(),
        (l[1] as num).toInt(),
        l[2] as String,
        bitis: (l[3] as num).toInt(),
        il: (l[4] as num).toInt(),
        siddet: (l[5] as num) / 100,
        urun: l[6] as String,
        metin: l[7] as String,
      );
      return k.gecerli ? k : null;
    } catch (_) {
      return null;
    }
  }
}
