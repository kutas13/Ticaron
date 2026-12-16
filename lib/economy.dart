// Ekonominin sabitleri: takvim, mevsimler, olaylar, tedarikçiler, nakliye, reklam.
// Arayüzden ve Oyun sınıfından bağımsızdır.
import 'dart:math';

import 'data.dart';
import 'products.dart';
import 'provinces.dart';

/// Oyun gerçek dakikayla ilerler: içerideki "gün" 1 dakika, ödemelerin yapıldığı
/// "ay" (dönem) 30 dakikadır.
const aySuresi = 1800.0;
const gunSuresi = 60.0;

/// Dükkan çalışanı piyasa maaşının kaç katını kazandırır.
const elemanKazancCarpani = 2.0;

/// Ayın sabit ödeme günleri: maaşlar 5'inde, kiralar 15'inde kasadan çıkar.
const maasGunu = 5;
const kiraGunu = 15;

/// Sade modda mal alımları peşin değil, ayın bu gününde toplu ödenir.
const malGunu = 25;

/// Saniyeyi oyuncuya gösterilecek süreye çevirir: "40 sn", "12 dk", "2 sa 5 dk".
String sureYazi(double saniye) {
  if (saniye < 60) return '${max(1, saniye.round())} sn';
  final dk = (saniye / 60).round();
  if (dk < 60) return '$dk dk';
  return dk % 60 == 0 ? '${dk ~/ 60} sa' : '${dk ~/ 60} sa ${dk % 60} dk';
}

/// Oyunun başladığı yıl. Ayın ilk günü 1, son günü 30 sayılır.
const baslangicYili = 2027;

// --- Para (oyunun başındaki fiyatlarla; enflasyonla birlikte artar) ---

const baslangicParasi = 150000.0;

/// Başlangıç kademesinde, normal talepte bir dükkanın aylık brüt kârı.
const temelBrutKar = 220000.0;
const temelKira = 22000.0;
const temelFatura = 4500.0;
const temelSubeAcilis = 300000.0;
const ikinciSubeIndirimi = 0.7;

/// Depo, fabrika, borsa gibi ileri ekranlar ikinci şubeyle ya da bu değerde görünür.
/// İnternetten alınan gerçek kurlar: 1 birim kaç TL ('USD', 'EUR'). Boşsa oyun kendi kurunu kullanır.
final Map<String, double> gercekKurlar = {};

const ileriEkranDegeri = 1500000.0;

/// Her yeni şube bir öncekinden bu kat pahalıdır; arka arkaya şube açılamasın.
const subeZamKatsayisi = 1.3;
const temelBuyutme = 170000.0;

/// Dükkan boyu: küçük, orta, büyük. Büyük dükkan daha pahalıdır, daha çok satar, kirası yüksektir.
class DukkanBoyu {
  final String ad;
  final double fiyat, kazanc, kira;
  const DukkanBoyu(this.ad, this.fiyat, this.kazanc, this.kira);
}

const dukkanBoylari = [DukkanBoyu('Küçük', 1, 1, 1), DukkanBoyu('Orta', 1.9, 1.65, 1.5), DukkanBoyu('Büyük', 3.3, 2.5, 2.2)];

/// Sektörün karakteri: açılış fiyatı, satış gücü, kira ve fatura çarpanları.
class SektorKarakteri {
  final double fiyat, kazanc, kira, fatura;
  const SektorKarakteri(this.fiyat, this.kazanc, this.kira, this.fatura);
}

const _sektorKarakterleri = <String, SektorKarakteri>{
  'Perakende': SektorKarakteri(0.95, 1.05, 1.1, 0.9),
  'Yeme içme': SektorKarakteri(1.1, 1.15, 1.1, 1.5),
  'Tarım ve hayvancılık': SektorKarakteri(1.0, 1.05, 0.6, 0.8),
  'Hizmet': SektorKarakteri(0.9, 1.0, 1.0, 0.7),
  'Sanayi ve zanaat': SektorKarakteri(1.3, 1.25, 0.9, 1.6),
  'Otomotiv ve ulaşım': SektorKarakteri(1.35, 1.3, 1.2, 1.1),
  'İnşaat ve emlak': SektorKarakteri(1.2, 1.2, 0.9, 0.8),
  'Teknoloji': SektorKarakteri(1.15, 1.2, 1.0, 1.0),
  'Sağlık': SektorKarakteri(1.4, 1.3, 1.2, 1.1),
  'Turizm': SektorKarakteri(1.25, 1.2, 1.1, 1.3),
  'Eğitim': SektorKarakteri(1.0, 1.05, 1.0, 0.8),
  'Finans': SektorKarakteri(1.2, 1.15, 1.2, 0.7),
  'Medya ve eğlence': SektorKarakteri(1.1, 1.1, 1.1, 1.3),
  'Enerji ve maden': SektorKarakteri(1.6, 1.4, 1.0, 1.4),
};

/// Aynı sektördeki meslekler de birbirinden ayrılır (yalnız açılış ve büyütme fiyatı).
const _meslekFiyati = <String, double>{
  'Bakkal': 1.0, 'Manav': 0.8, 'Kırtasiye': 0.9, 'Telefoncu': 1.25, 'Butik': 1.15, 'Kuyumcu': 1.8,
  'Simitçi': 0.65, 'Çiğ köfteci': 0.7, 'Fırın': 1.1, 'Dönerci': 1.0, 'Kafe': 1.2, 'Kebapçı': 1.25,
  'Berber': 0.85, 'Kuaför': 1.0, 'Terzi': 0.8, 'Oto yıkama': 1.45, 'Düğün salonu': 1.6, 'Spor salonu': 1.4,
  'Çiftçi': 1.1, 'Boyacı': 0.7, 'Kurye': 0.75, 'Özel ders': 0.65, 'Taksici': 1.1, 'Oto galerici': 1.7,
};

SektorKarakteri sektorKarakteri(Meslek m) => _sektorKarakterleri[m.sektor.ad] ?? const SektorKarakteri(1, 1, 1, 1);

/// Mesleğe özel açılış fiyatı çarpanı (sektör x meslek).
double meslekFiyatCarpani(Meslek m) => sektorKarakteri(m).fiyat * (_meslekFiyati[m.ad] ?? 1.0);

/// Kâr vergisi yükünü yumuşatır (dilim ve kurumlar vergisi tutarının bu kadarı ödenir).
const vergiKatsayisi = 0.5;

/// Muhasebecisiz dükkana denetimde kesilen ceza (aylık cironun oranı).
const denetimCezaOrani = 0.01;

const depoAcilisUcreti = 250000.0;
const depoKirasi = 24000.0;
const depocuMaasi = 34000.0;
const lojistikUzmaniMaasi = 45000.0;
const depoPaleti = 60.0;

const kurumlarVergisi = 0.25;
const nakliyeKdv = 0.20;
const alisKdvVarsayilan = 0.10;

/// Mülkün fiyatı yıllık kiranın bu katıdır (kira çarpanı).
const mulkKiraCarpani = 15.0;

// --- Takvim ---

const ayAdlari = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

class Tarih {
  final int yil, ay, gun;
  const Tarih(this.yil, this.ay, this.gun);

  /// Oyunun başından beri geçen gün (0'dan başlar).
  factory Tarih.gunden(int mutlakGun) {
    final ayNo = mutlakGun ~/ 30;
    return Tarih(baslangicYili + ayNo ~/ 12, ayNo % 12 + 1, mutlakGun % 30 + 1);
  }

  /// 0: kış, 1: ilkbahar, 2: yaz, 3: sonbahar.
  int get mevsim => const [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0][ay - 1];
  String get mevsimAdi => const ['Kış', 'İlkbahar', 'Yaz', 'Sonbahar'][mevsim];

  /// Yılın kaçıncı günü (0-359).
  int get yilinGunu => (ay - 1) * 30 + gun - 1;

  @override
  String toString() => '$gun ${ayAdlari[ay - 1]} $yil';
}

/// Bayramlar her yıl yaklaşık 11 gün öne gelir. 2027 için tahmini başlangıç günleri.
int _bayramGunu(int yil, int y2027) => ((y2027 - (yil - 2027) * 11) % 360 + 360) % 360;
int ramazanBayrami(int yil) => _bayramGunu(yil, 68); // 9 Mart civarı
int kurbanBayrami(int yil) => _bayramGunu(yil, 135); // 16 Mayıs civarı

// --- Mevsimler: [kış, ilkbahar, yaz, sonbahar] talep çarpanları ---

const _mevsimsel = <String, List<double>>{
  'Dondurmacı': [0.45, 1.0, 1.7, 0.85],
  'Kafe': [1.2, 1.0, 0.85, 1.05],
  'Tüpçü': [1.6, 0.9, 0.6, 1.1],
  'Kamp alanı': [0.2, 0.9, 2.0, 0.7],
  'Pansiyon': [0.5, 1.0, 1.8, 0.9],
  'Tur rehberi': [0.5, 1.1, 1.7, 1.0],
  'Hediyelik eşyacı': [0.7, 1.0, 1.5, 0.9],
  'Balıkçı': [1.35, 0.95, 0.7, 1.1],
  'Halı saha': [0.7, 1.1, 1.3, 1.0],
  'Oto yıkama': [0.8, 1.2, 1.1, 1.0],
  'Lastikçi': [1.3, 1.0, 0.8, 1.2],
  'Çiçekçi': [1.0, 1.3, 0.9, 0.9],
  'Çiftçi': [0.6, 1.1, 1.3, 1.1],
  'Arıcı': [0.6, 0.9, 1.3, 1.2],
  'Fındıkçı': [0.8, 0.8, 1.4, 1.1],
  'Çay üreticisi': [0.5, 1.3, 1.3, 0.9],
  'Zeytinci': [1.3, 0.8, 0.7, 1.3],
  'Spor salonu': [1.0, 1.3, 1.0, 0.9],
  'Kırtasiye': [1.0, 0.8, 0.6, 1.5],
  'Etüt merkezi': [1.1, 1.1, 0.6, 1.2],
  'Dil kursu': [1.1, 1.0, 0.8, 1.2],
  'Sürücü kursu': [0.9, 1.1, 1.2, 0.9],
  'Düğün salonu': [0.6, 1.1, 1.6, 1.0],
  'Organizasyoncu': [0.8, 1.1, 1.3, 1.0],
  'Akaryakıt istasyonu': [0.9, 1.0, 1.15, 1.0],
  'Eczane': [1.3, 1.0, 0.85, 1.0],
};

/// Sahil illerinde yaz turizmi daha güçlüdür.
const sahilIlleri = {7, 48, 35, 9, 10, 17, 33, 31, 1, 22, 59, 61, 55};

double mevsimCarpani(Meslek m, int plaka, int mevsim) {
  var c = _mevsimsel[m.ad]?[mevsim] ?? (m.sektor.ad == 'Turizm' ? const [0.6, 1.0, 1.6, 0.9][mevsim] : 1.0);
  if (m.sektor.ad == 'Turizm') {
    // Turizm yoğunluğu yüksek ilde yaz çok hareketli, diğer mevsimler sönüktür (G06).
    final t = plaka >= 1 && plaka <= 81 ? ilBul(plaka).turizmOrani : 0.3; // -1: ülke geneli
    c *= mevsim == 2 ? 0.9 + 0.6 * t : 1.0 - 0.18 * t;
  }
  return c;
}

// --- Olaylar ---

class OlayTipi {
  final String id, ad, ikon, aciklama;
  final int sure;

  /// Etkilenen meslekler ya da sektörler; ikisi de boşsa herkes etkilenir.
  final Map<String, double> meslekler, sektorler;
  final double genelTalep, alis, nakliye, nakliyeSuresi;

  /// Takvim olayı mı (her yıl aynı dönemde) yoksa rastgele mi.
  final bool takvim;

  /// Rastgele olayın görülebileceği mevsimler; boşsa her mevsim.
  final Set<int> mevsimler;
  final Set<String> alisSektorleri;

  /// Olay belli bir ilde mi geçer (festival gibi).
  final bool ilBazli;

  /// G08: küresel haber olayı mı. Tarihten deterministik üretilir (news.dart), herkes aynı gün yaşar.
  final bool kuresel;

  /// Küresel olayın seçilme ağırlığı ve gelecek dönemde görünen olasılıklı ipucu cümlesi.
  final double agirlik;
  final String ipucu;

  /// Tepe etkiler (olayın şiddeti ve kademesiyle ölçeklenir): maaş, kira (ilBazlıysa yalnız ilde), elektrik giderleri,
  /// mülk fiyatı çarpanı; faiz (politika faizine puan), enflasyon (yıllık orana puan); il ekonomi endeksi oranı ve fabrika
  /// kurulum çarpanı (etkilenen illerde); ürün arzı çarpanı (meslek bazında ya da tek üründe).
  final double maas, kira, elektrik, mulk, faiz, enflasyon, ilEndeks, kurulum, arz, ulkeEtkisi, buyume;
  final Map<String, double> arzMeslekleri;
  const OlayTipi(
    this.id,
    this.ad,
    this.ikon,
    this.aciklama, {
    this.sure = 5,
    this.meslekler = const {},
    this.sektorler = const {},
    this.genelTalep = 1,
    this.alis = 1,
    this.alisSektorleri = const {},
    this.nakliye = 1,
    this.nakliyeSuresi = 1,
    this.takvim = false,
    this.mevsimler = const {},
    this.ilBazli = false,
    this.kuresel = false,
    this.agirlik = 1,
    this.ipucu = '',
    this.maas = 1,
    this.kira = 1,
    this.elektrik = 1,
    this.mulk = 1,
    this.faiz = 0,
    this.enflasyon = 0,
    this.ilEndeks = 0,
    this.kurulum = 1,
    this.arz = 1,
    this.ulkeEtkisi = 0,
    this.buyume = 0,
    this.arzMeslekleri = const {},
  });

  /// Maaş, kira, elektrik, faiz ya da enflasyonu etkiliyor mu (herkesi ilgilendiren makro etki).
  bool get makro => maas != 1 || kira != 1 || elektrik != 1 || faiz != 0 || enflasyon != 0;
}

const olayTipleri = <OlayTipi>[
  // Takvim olayları
  OlayTipi('yilbasi', 'Yılbaşı alışverişi', '🎄', 'Hediye, pasta ve tatil talebi arttı.',
      sure: 11,
      takvim: true,
      meslekler: {'Pastane': 1.7, 'Hediyelik eşyacı': 1.9, 'Kuyumcu': 1.6, 'Çiçekçi': 1.4, 'Butik': 1.5, 'Şarküteri': 1.3},
      sektorler: {'Turizm': 1.3}),
  OlayTipi('sevgililer', 'Sevgililer Günü', '💝', 'Çiçekçi ve kuyumcuda yoğunluk.',
      sure: 5, takvim: true, meslekler: {'Çiçekçi': 3.0, 'Kuyumcu': 1.8, 'Pastane': 1.3, 'Kafe': 1.2}),
  OlayTipi('anneler', 'Anneler Günü', '💐', 'Hediye alışverişi hızlandı.',
      sure: 5, takvim: true, meslekler: {'Çiçekçi': 2.5, 'Butik': 1.4, 'Kuyumcu': 1.4, 'Pastane': 1.3}),
  OlayTipi('okul', 'Okullar açılıyor', '🎒', 'Kırtasiye, ayakkabı ve kurslara talep var.',
      sure: 15,
      takvim: true,
      meslekler: {'Kırtasiye': 3.0, 'Ayakkabıcı': 1.5, 'Butik': 1.3, 'Kreş': 1.4, 'Etüt merkezi': 1.5, 'Dil kursu': 1.4, 'Servisçi': 1.6}),
  OlayTipi('ramazan', 'Ramazan ayı', '🌙', 'İftar ve sahur alışverişi; pide fırınları dolu.',
      sure: 27, takvim: true, meslekler: {'Fırın': 1.4, 'Pideci': 1.6, 'Kebapçı': 1.2, 'Şarküteri': 1.25, 'Kafe': 0.8}),
  OlayTipi('ramazanBayrami', 'Ramazan Bayramı', '🍬', 'Bayramlık alışverişi ve tatil yolculukları.',
      sure: 6,
      takvim: true,
      meslekler: {'Pastane': 2.0, 'Şarküteri': 1.4, 'Butik': 1.6, 'Ayakkabıcı': 1.6, 'Kuaför': 1.4, 'Berber': 1.4},
      sektorler: {'Turizm': 1.4}),
  OlayTipi('kurban', 'Kurban Bayramı', '🐑', 'Kasap ve besicilerde yoğunluk, tatil bölgeleri dolu.',
      sure: 7, takvim: true, meslekler: {'Kasap': 2.5, 'Besici': 3.0, 'Kuaför': 1.3, 'Berber': 1.3}, sektorler: {'Turizm': 1.4}),
  // Küresel haber olayları (G08): tarihten deterministik üretilir, kademeli başlar ve söner.
  OlayTipi('akaryakit', 'Akaryakıta zam', '⛽', 'Akaryakıt fiyatları arttı: nakliye ücretleri yükseldi, mal biraz pahalıya geliyor.',
      sure: 20, kuresel: true, agirlik: 1.3, nakliye: 1.15, alis: 1.03, enflasyon: 0.015, ipucu: 'Petrol piyasasında fiyat baskısı sinyalleri var.'),
  OlayTipi('indirim', 'Akaryakıta indirim', '🛢️', 'Akaryakıt fiyatları düştü: nakliye ücretleri geriledi.',
      sure: 15, kuresel: true, agirlik: 0.7, nakliye: 0.92, ipucu: 'Rafineri çıkışında fiyat gevşemesi konuşuluyor.'),
  OlayTipi('kur', 'Döviz kuru yükseldi', '💱', 'Döviz yükseldi; ithal ürünlerin alış fiyatı ve kredi maliyeti arttı.',
      sure: 30,
      kuresel: true,
      alis: 1.12,
      faiz: 0.02,
      enflasyon: 0.015,
      alisSektorleri: {'Teknoloji', 'Otomotiv ve ulaşım', 'Enerji ve maden', 'Sağlık'},
      ipucu: 'Döviz piyasasında oynaklık artıyor.'),
  OlayTipi('kuraklik', 'Kuraklık', '🏜️', 'Bölgede kuraklık: tarım geliri düştü, ilin ekonomisi zayıfladı, tarım ürünleri pahalandı.',
      sure: 30,
      kuresel: true,
      ilBazli: true,
      agirlik: 0.8,
      mevsimler: {1, 2, 3},
      alis: 1.08,
      alisSektorleri: {'Tarım ve hayvancılık', 'Yeme içme'},
      sektorler: {'Tarım ve hayvancılık': 0.78, 'Yeme içme': 0.95},
      ilEndeks: -0.03,
      buyume: -1.2,
      ulkeEtkisi: 0.3,
      ipucu: 'Yağış ölçümleri mevsim normallerinin altında kalıyor.'),
  OlayTipi('bugday', 'Buğday üretimi düştü', '🌾', 'Buğday rekoltesi geriledi: un, ekmek ve tarım girdileri pahalandı, arz daralıyor.',
      sure: 28,
      kuresel: true,
      agirlik: 0.6,
      alis: 1.14,
      alisSektorleri: {'Tarım ve hayvancılık', 'Yeme içme'},
      arzMeslekleri: {'Çiftçi': 0.8, 'Fırın': 0.88, 'Simitçi': 0.88, 'Pideci': 0.9, 'Pastane': 0.92},
      ipucu: 'Hububat rekolte tahminleri aşağı yönlü revize ediliyor.'),
  OlayTipi('bereket', 'Bereketli hasat', '🌾', 'Hal fiyatları düştü: tarım ürünleri ucuzladı.',
      sure: 20, kuresel: true, agirlik: 0.8, alis: 0.85, alisSektorleri: {'Tarım ve hayvancılık'}, mevsimler: {2, 3}, ipucu: 'Hasat öncesi rekolte beklentileri olumlu.'),
  OlayTipi('turizm', 'Turizm sezonu başladı', '🏖️', 'İlde turizm sezonu açıldı: otel, yeme içme ve eğlence talebi arttı, kiralar yükseldi.',
      sure: 30,
      kuresel: true,
      ilBazli: true,
      agirlik: 1.1,
      mevsimler: {1, 2},
      sektorler: {'Turizm': 1.4, 'Yeme içme': 1.15, 'Medya ve eğlence': 1.15},
      kira: 1.08,
      ilEndeks: 0.025,
      buyume: 0.8,
      ulkeEtkisi: 0.25,
      ipucu: 'Yabancı turist rezervasyonlarında artış bekleniyor.'),
  OlayTipi('elektrik', 'Elektrik zammı', '💡', 'Elektrik tarifeleri arttı: fabrika, depo ve dükkân enerji giderleri yükseldi.',
      sure: 30, kuresel: true, agirlik: 1.1, elektrik: 1.3, nakliye: 1.02, enflasyon: 0.01, ipucu: 'Enerji tarifelerinde değişiklik gündemde.'),
  OlayTipi('tekstil', 'Tekstil ihracatı yükseldi', '🧵', 'Tekstil siparişleri arttı: atölyeler, butikler ve tekstil illeri canlandı.',
      sure: 25,
      kuresel: true,
      agirlik: 0.9,
      meslekler: {'Tekstil atölyesi': 1.35, 'Halıcı': 1.25, 'Terzi': 1.2, 'Butik': 1.1},
      alis: 1.05,
      alisSektorleri: {'Sanayi ve zanaat'},
      ilEndeks: 0.02,
      ipucu: 'Yurt dışı sipariş defterlerinde dolulaşma sinyali var.'),
  OlayTipi('insaat', 'İnşaat malzemesi zamlandı', '🧱', 'Çimento, demir ve yapı malzemeleri pahalandı; mülk fiyatları da hafif arttı.',
      sure: 28,
      kuresel: true,
      agirlik: 1,
      alis: 1.14,
      alisSektorleri: {'İnşaat ve emlak', 'Sanayi ve zanaat'},
      mulk: 1.03,
      ipucu: 'Yapı malzemesi üreticileri fiyat listelerini gözden geçiriyor.'),
  OlayTipi('asgari', 'Asgari ücret artırıldı', '💼', 'Asgari ücret yükseldi: maaşlar ve alım gücü arttı, maliyetler de yükseldi.',
      sure: 36, kuresel: true, agirlik: 0.9, maas: 1.16, genelTalep: 1.03, kira: 1.02, alis: 1.02, enflasyon: 0.015, ipucu: 'Ücret belirleme görüşmeleri sürüyor.'),
  OlayTipi('faizIndirimi', 'Oyun içi Merkez Bankası faiz indirdi', '🏦', 'Faizler düştü: krediler ucuzladı, mevduat getirisi azaldı, harcamalar canlandı.',
      sure: 30, kuresel: true, agirlik: 1, faiz: -0.05, genelTalep: 1.02, ipucu: 'Oyun içi Merkez Bankası\'nın gevşeme sinyali verdiği konuşuluyor.'),
  OlayTipi('faizArtisi', 'Oyun içi Merkez Bankası faiz artırdı', '🏦', 'Faizler yükseldi: krediler pahalandı, mevduat getirisi arttı, harcamalar yavaşladı.',
      sure: 30, kuresel: true, agirlik: 1, faiz: 0.05, genelTalep: 0.97, ipucu: 'Oyun içi Merkez Bankası\'nın sıkılaşma sinyali verdiği konuşuluyor.'),
  OlayTipi('enflasyon', 'Enflasyon yükseldi', '📈', 'Fiyat artışı hızlandı: mal ve hizmetler pahalandı, harcamalar yavaşladı.',
      sure: 30, kuresel: true, agirlik: 1, enflasyon: 0.07, alis: 1.03, genelTalep: 0.98, faiz: 0.01, ipucu: 'Öncü fiyat göstergeleri yukarı yönlü.'),
  OlayTipi('arzSikintisi', 'Arz sıkıntısı', '📦', 'Üründe tedarik daraldı: stok bulmak zorlaştı, fiyat yükseliyor.',
      sure: 15, kuresel: true, agirlik: 1.2, arz: 0.68, ipucu: 'Tedarik zincirinde aksama haberleri geliyor.'),
  OlayTipi('tesvik', 'Yeni yatırım teşvikleri', '🎯', 'Teşvik paketi açıklandı: bazı illerde yatırım ucuzladı, krediler hafif ucuzladı.',
      sure: 35,
      kuresel: true,
      agirlik: 0.9,
      faiz: -0.01,
      kurulum: 0.88,
      ilEndeks: 0.02,
      buyume: 1.0,
      ipucu: 'Yatırım teşvik paketi hazırlığı sürüyor.'),
  OlayTipi('durgunluk', 'Piyasada durgunluk', '📉', 'Tüketici harcamaları azaldı.',
      sure: 40, kuresel: true, agirlik: 0.8, genelTalep: 0.9, ipucu: 'Tüketici güven endeksi geriliyor.'),
  OlayTipi('canlanma', 'Piyasa canlandı', '📈', 'Tüketici güveni arttı, harcamalar yükseldi.',
      sure: 30, kuresel: true, agirlik: 0.8, genelTalep: 1.08, ipucu: 'Tüketici güveninde toparlanma işaretleri var.'),
  // Kişisel / rastgele olaylar (rastgele, yalnız bu oyuncuya)
  OlayTipi('festival', 'Şehir festivali', '🎪', 'Festival kalabalığı yemek, eğlence ve turizme yaradı.',
      sure: 5, ilBazli: true, sektorler: {'Yeme içme': 1.5, 'Turizm': 1.5, 'Medya ve eğlence': 1.6}),
  OlayTipi('yogunluk', 'Yollarda yoğunluk', '🚧', 'Sevkiyatlar iki kat yavaş.', sure: 7, nakliyeSuresi: 2),
  OlayTipi('kar', 'Yoğun kar yağışı', '❄️', 'Yollar kapandı; sıcak içecek ve tüp satışı arttı.',
      sure: 6, mevsimler: {0}, nakliyeSuresi: 1.6, nakliye: 1.1, meslekler: {'Kafe': 1.25, 'Tüpçü': 1.5, 'Dondurmacı': 0.6}),
  OlayTipi('sicak', 'Sıcak hava dalgası', '🌡️', 'Dondurma ve serinleme talebi patladı.',
      sure: 7, mevsimler: {2}, meslekler: {'Dondurmacı': 1.7, 'Kamp alanı': 0.8, 'Kafe': 0.9}),
  OlayTipi('grip', 'Grip sezonu', '🤧', 'Eczanelerde yoğunluk.', sure: 15, mevsimler: {0, 3}, meslekler: {'Eczane': 1.5}),
  OlayTipi('viral', 'Sosyal medyada viral oldun', '🔥', 'Bir dükkanın paylaşıldı, kuyruk oluştu.', sure: 5, ilBazli: true),
  OlayTipi('denetim', 'Vergi denetimi', '🧾', 'Muhasebecisi olmayan dükkanlara eksik belge cezası kesildi.', sure: 1),
];

OlayTipi olayTipi(String id) => olayTipleri.firstWhere((t) => t.id == id);

/// G08'den önceki kayıtlarda olay tipi sıra numarasıyla saklanırdı; bu liste eski sırayı korur.
const _eskiOlaySirasi = [
  'yilbasi', 'sevgililer', 'anneler', 'okul', 'ramazan', 'ramazanBayrami', 'kurban', 'akaryakit', 'indirim', 'kur', 'kuraklik',
  'bereket', 'festival', 'yogunluk', 'kar', 'sicak', 'grip', 'durgunluk', 'canlanma', 'viral', 'denetim',
];

class Olay {
  final String id;
  final int baslangic, bitis;

  /// İl bazlı olaylarda il; viral olayda dükkanın sırası.
  final int? il;
  int? sube;

  /// G08: olayın şiddeti (1 = tip değeri), arz sıkıntısında etkilenen ürün ("Meslek:sıra").
  final double siddet;
  final String? urun;

  /// Kademeli başlama ve sönme (0-1). Oyun her gün günceller (news.dart olayGucu); kaydedilmez.
  double guc = 1;
  Olay(this.id, this.baslangic, this.bitis, {this.il, this.sube, this.siddet = 1, this.urun});

  OlayTipi get tip => olayTipi(id);

  /// Çarpanı olayın şiddeti ve o günkü gücüne göre 1'e doğru çeker.
  double olcek(double x) => 1 + (x - 1) * guc * siddet;

  String get baslik {
    final t = tip;
    if (t.id == 'arzSikintisi' && urun != null) return '${urunAdiOlay(urun!)}: ${t.ad.toLowerCase()}';
    return il != null && t.ilBazli && t.id != 'viral' ? '${ilBul(il!).ad}: ${t.ad}' : t.ad;
  }

  /// Bildirim ve haber akışı metni; küresel olaylar kurgusal oyun içi haberdir.
  String get haberMetni => '${tip.kuresel ? 'Oyun içi haber • ' : ''}$baslik: ${tip.aciklama}';

  double talep(Meslek m, int plaka, int? subeNo) {
    final t = tip;
    if (t.id == 'viral') return subeNo == sube ? 2.0 : 1.0;
    final ham = t.genelTalep * (t.meslekler[m.ad] ?? t.sektorler[m.sektor.ad] ?? 1);
    if (t.ilBazli && plaka != il) return plaka == -1 && t.ulkeEtkisi > 0 ? 1 + (ham - 1) * t.ulkeEtkisi * guc * siddet : 1;
    return olcek(ham);
  }

  double alis(Meslek m) => tip.alisSektorleri.isEmpty || tip.alisSektorleri.contains(m.sektor.ad) ? olcek(tip.alis) : 1;

  /// Ara mal ve ham madde için sektör bazında alış çarpanı.
  double alisSektor(String sektorAdi) => tip.alisSektorleri.isEmpty || tip.alisSektorleri.contains(sektorAdi) ? olcek(tip.alis) : 1;

  double get nakliyeUcreti => olcek(tip.nakliye);
  double get nakliyeSuresi => olcek(tip.nakliyeSuresi);

  /// Ürünün arz hedefine çarpan (arz sıkıntısı, buğday üretimi düşüşü gibi).
  double arz(Meslek m, int urunNo) {
    var a = 1.0;
    if (urun != null && urun == '${m.ad}:$urunNo') a *= olcek(tip.arz);
    final x = tip.arzMeslekleri[m.ad];
    if (x != null) a *= olcek(x);
    return a;
  }

  /// Bu olay bir mesleği etkiliyor mu (arayüzde göstermek için).
  bool ilgili(Meslek m, int plaka, int? subeNo) =>
      (talep(m, plaka, subeNo) - 1).abs() > 0.01 ||
      (alis(m) - 1).abs() > 0.01 ||
      tip.nakliye != 1 ||
      tip.nakliyeSuresi != 1 ||
      (tip.makro && (!tip.ilBazli || plaka == il)) ||
      (arz(m, 0) - 1).abs() > 0.01 ||
      (urun != null && urun!.startsWith('${m.ad}:'));

  /// Yeni kayıt: tip kimliği yazı olarak. Eski sürümler tamsayı sırasıyla yazardı (fromJson ikisini de okur).
  List<Object> toJson() => [id, baslangic, bitis, il ?? -1, sube ?? -1, (siddet * 100).round(), urun ?? ''];

  /// Bozuk ya da bilinmeyen tipte null döner (kayıt açılışı çökmez).
  static Olay? dene(List<dynamic> j) {
    try {
      final k = j[0];
      final id = k is int ? (k >= 0 && k < _eskiOlaySirasi.length ? _eskiOlaySirasi[k] : null) : (k is String ? k : null);
      if (id == null || !olayTipleri.any((t) => t.id == id)) return null;
      final sd = j.length > 5 && j[5] is num ? (j[5] as num) / 100 : 1.0;
      final u = j.length > 6 && j[6] is String && (j[6] as String).isNotEmpty ? j[6] as String : null;
      return Olay(id, (j[1] as num).toInt(), (j[2] as num).toInt(),
          il: (j[3] as num) < 0 ? null : (j[3] as num).toInt(),
          sube: (j[4] as num) < 0 ? null : (j[4] as num).toInt(),
          siddet: sd.clamp(0.3, 2.0).toDouble(),
          urun: u);
    } catch (_) {
      return null;
    }
  }

  factory Olay.fromJson(List<dynamic> j) => dene(j) ?? Olay('denetim', 0, 0);
}

/// "Meslek:sıra" anahtarından ürün adı ("Fırın: Ekmek").
String urunAdiOlay(String anahtar) {
  final i = anahtar.lastIndexOf(':');
  if (i <= 0) return anahtar;
  final m = meslekBul(anahtar.substring(0, i));
  final n = int.tryParse(anahtar.substring(i + 1)) ?? 0;
  final l = urunleri(m);
  return n >= 0 && n < l.length ? l[n].ad : m.ad;
}

/// Belirli bir günde başlaması gereken takvim olayları.
List<Olay> takvimOlaylari(int mutlakGun) {
  final t = Tarih.gunden(mutlakGun);
  final g = t.yilinGunu;
  final l = <Olay>[];
  void ekle(String id, int baslangicGunu) {
    if (g == baslangicGunu) l.add(Olay(id, mutlakGun, mutlakGun + olayTipi(id).sure));
  }

  ekle('yilbasi', 11 * 30 + 19); // 20 Aralık
  ekle('sevgililer', 30 + 9); // 10 Şubat
  ekle('anneler', 4 * 30 + 5); // 6 Mayıs
  ekle('okul', 8 * 30); // 1 Eylül
  final rb = ramazanBayrami(t.yil);
  ekle('ramazan', (rb - 30 + 360) % 360);
  ekle('ramazanBayrami', (rb - 3 + 360) % 360);
  ekle('kurban', (kurbanBayrami(t.yil) - 3 + 360) % 360);
  return l;
}

// --- Tedarikçiler ve bölgesel fiyatlar ---

/// Mesleğin malı nereden alınır.
String tedarikciAdi(Meslek m) =>
    const {
      'Manav': 'Hal',
      'Seracı': 'Tarım kooperatifi',
      'Çiftçi': 'Tarım kooperatifi',
      'Balıkçı': 'Balık hali',
      'Kasap': 'Et kombinası',
      'Besici': 'Yem fabrikası',
      'Tavukçu': 'Yem fabrikası',
      'Süt üreticisi': 'Yem fabrikası',
      'Fırın': 'Un fabrikası',
      'Simitçi': 'Un fabrikası',
      'Pideci': 'Un fabrikası',
      'Pastane': 'Un ve şeker toptancısı',
      'Kuyumcu': 'Kapalıçarşı toptancısı',
      'Akaryakıt istasyonu': 'Rafineri dağıtım',
      'Tüpçü': 'Gaz dolum tesisi',
      'Eczane': 'Ecza deposu',
      'Nalbur': 'Hırdavat toptancısı',
      'Telefoncu': 'Distribütör',
    }[m.ad] ??
    switch (m.sektor.ad) {
      'Perakende' => 'Toptancı',
      'Yeme içme' => 'Gıda toptancısı',
      'Tarım ve hayvancılık' => 'Tarım kooperatifi',
      'Sanayi ve zanaat' => 'Ham madde tedarikçisi',
      'Otomotiv ve ulaşım' => 'Yedek parça toptancısı',
      'İnşaat ve emlak' => 'Yapı market toptancısı',
      'Teknoloji' => 'Distribütör',
      'Sağlık' => 'Medikal toptancı',
      'Enerji ve maden' => 'Enerji dağıtım',
      _ => 'Malzeme toptancısı',
    };

/// Ham maddenin üretildiği, en ucuz alındığı iller.
const uretimBolgeleri = <String, Set<int>>{
  'Manav': {7, 33, 35, 1, 16},
  'Seracı': {7, 33},
  'Balıkçı': {61, 55, 35, 17, 52, 53},
  'Fındıkçı': {52, 28, 61, 81, 14},
  'Çay üreticisi': {53, 61, 8},
  'Zeytinci': {35, 9, 10, 17, 48, 31},
  'Kasap': {25, 36, 4, 49, 65},
  'Besici': {42, 25, 36, 3},
  'Süt üreticisi': {10, 16, 3, 20},
  'Fırın': {42, 26, 21, 63},
  'Simitçi': {42, 26},
  'Pideci': {42, 55},
  'Kebapçı': {27, 63, 1},
  'Dondurmacı': {46},
  'Kuyumcu': {34},
  'Butik': {34, 16, 27},
  'Tekstil atölyesi': {16, 20, 27, 46},
  'Halıcı': {20, 64, 27},
  'Ayakkabıcı': {34, 42},
  'Marangoz': {38, 16, 34},
  'Demirci': {41, 80, 78},
  'Camcı': {41, 34},
  'Akaryakıt istasyonu': {41, 35, 31},
  'Tüpçü': {41, 35},
};

const merkezIller = {34, 6, 35, 16, 7, 1, 33, 27, 42, 41};

/// Tedarikçinin bu ildeki fiyat çarpanı: üretim bölgeleri ve büyük merkezler ucuzdur.
double bolgeCarpani(Meslek m, int plaka) {
  if (uretimBolgeleri[m.ad]?.contains(plaka) ?? false) return 0.84;
  if (merkezIller.contains(plaka)) return 0.94;
  return ilBul(plaka).buyukluk == 1 ? 1.0 : 1.07;
}

String bolgeNotu(Meslek m, int plaka) {
  if (uretimBolgeleri[m.ad]?.contains(plaka) ?? false) return 'Üretim bölgesi';
  if (merkezIller.contains(plaka)) return 'Büyük merkez';
  return ilBul(plaka).buyukluk == 1 ? 'Orta ölçek' : 'Küçük tedarikçi';
}

/// Toplu alım indirimi (palet sayısına göre).
double topluIndirim(double palet) => palet >= 99 ? 0.08 : (palet >= 33 ? 0.05 : (palet >= 8 ? 0.02 : 0));

// --- Nakliye ---

/// İki il arası tahmini karayolu mesafesi (km). Aynı il içinde 15 km.
double mesafe(int a, int b) {
  if (a == b) return 15;
  final x = ilBul(a), y = ilBul(b);
  const r = 6371.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(y.enlem - x.enlem), dLon = rad(y.boylam - x.boylam);
  final h = pow(sin(dLat / 2), 2) + cos(rad(x.enlem)) * cos(rad(y.enlem)) * pow(sin(dLon / 2), 2);
  return (2 * r * asin(sqrt(h)) * 1.3).roundToDouble();
}

class Nakliye {
  final int tir, kamyonet;
  final double km, ucret, saat;
  const Nakliye(this.tir, this.kamyonet, this.km, this.ucret, this.saat);

  String get araclar => [if (tir > 0) '$tir tır', if (kamyonet > 0) '$kamyonet kamyonet'].join(' + ');

  /// Gerçek saniye cinsinden yol süresi.
  double get sure => saat / 24 * gunSuresi;
}

const _tirPalet = 33.0, _tirSabit = 3000.0, _tirKm = 42.0;
const _kamyonetPalet = 8.0, _kamyonetSabit = 900.0, _kamyonetKm = 22.0;

/// En ucuz araç karışımı. hazirlik: yükleme ve tedarikçinin hazırlık süresi (saat).
Nakliye nakliyeHesapla(double palet, double km, {double endeks = 1, double ucretCarpani = 1, double sureCarpani = 1, double hazirlik = 6}) {
  if (palet <= 0) return Nakliye(0, 0, km, 0, 0);
  var tir = (palet / _tirPalet).floor();
  final kalan = palet - tir * _tirPalet;
  var kamyonet = 0;
  if (kalan > 0.001) {
    final k = (kalan / _kamyonetPalet).ceil();
    final kUcret = k * (_kamyonetSabit + km * _kamyonetKm);
    final tUcret = _tirSabit + km * _tirKm;
    if (kUcret <= tUcret) {
      kamyonet = k;
    } else {
      tir++;
    }
  }
  final ucret = (tir * (_tirSabit + km * _tirKm) + kamyonet * (_kamyonetSabit + km * _kamyonetKm)) * endeks * ucretCarpani;
  final saat = (hazirlik + km / 65) * sureCarpani;
  return Nakliye(tir, kamyonet, km, ucret.roundToDouble(), saat);
}

// --- Reklam ---

class Reklam {
  final String ad, ikon;
  final double ucret, etki;
  final int gun;
  const Reklam(this.ad, this.ikon, this.ucret, this.gun, this.etki);
}

const reklamlar = <Reklam>[
  Reklam('El ilanı', '📄', 6000, 5, 0.10),
  Reklam('Sosyal medya', '📱', 22000, 10, 0.20),
  Reklam('Yerel radyo', '📻', 55000, 15, 0.25),
  Reklam('Billboard', '🪧', 110000, 30, 0.35),
];

// --- Yardımcılar ---

/// Standart normal dağılımdan sayı (Box-Muller).
double normal(Random r) {
  final u = max(1e-12, r.nextDouble());
  return sqrt(-2 * log(u)) * cos(2 * pi * r.nextDouble());
}

String yuzde(double v, {int basamak = 1}) => '%${(v * 100).toStringAsFixed(basamak).replaceAll('.', ',')}';
