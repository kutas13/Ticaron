// Güncellemeyle açılacak özelliklerin altyapısı: oyuncular arası ticaret,
// ortaklıklar ve ihaleler. Kurallar hazır; bayraklar kapalı olduğu için
// oyunda "yakında" olarak görünür ve hiçbir işlem yapılamaz.

class Ozellikler {
  static const ticaret = false;
  static const ortaklik = false;
  static const ihale = false;
}

// --- Oyuncular arası ticaret ---

/// Kim kime ne satar: satıcı meslek → (ürün, alıcı meslekler).
const tedarikZinciri = <String, (String, List<String>)>{
  'Çiftçi': ('Buğday', ['Fırın', 'Simitçi', 'Pideci', 'Pastane']),
  'Süt üreticisi': ('Süt', ['Pastane', 'Dondurmacı', 'Şarküteri', 'Kafe']),
  'Besici': ('Et', ['Kasap', 'Dönerci', 'Kebapçı']),
  'Tavukçu': ('Yumurta', ['Fırın', 'Pastane', 'Bakkal']),
  'Seracı': ('Sebze', ['Manav', 'Bakkal', 'Çiğ köfteci']),
  'Arıcı': ('Bal', ['Bakkal', 'Şarküteri', 'Pastane']),
  'Marangoz': ('Mobilya', ['Kafe', 'Pansiyon', 'Kreş']),
  'Tekstil atölyesi': ('Kumaş', ['Terzi', 'Butik']),
  'Nakliyeci': ('Taşıma', ['Bakkal', 'Nalbur', 'Züccaciye']),
};

class TicaretTeklifi {
  final String saticiId, urun;
  final int adet;
  final double birimFiyat;
  const TicaretTeklifi({required this.saticiId, required this.urun, required this.adet, required this.birimFiyat});

  double get toplam => adet * birimFiyat;

  bool gecerliAlici(String saticiMeslek, String aliciMeslek) =>
      tedarikZinciri[saticiMeslek]?.$2.contains(aliciMeslek) ?? false;

  Map<String, dynamic> toJson() => {'seller_id': saticiId, 'item': urun, 'quantity': adet, 'unit_price': birimFiyat};
}

// --- Ortaklık ---

class Ortaklik {
  static const enFazlaUye = 30;
  final String ad;
  final double hedef;

  /// Üye kimliği → koyduğu para.
  final Map<String, double> katkilar = {};
  Ortaklik(this.ad, this.hedef);

  double get toplanan => katkilar.values.fold(0, (a, b) => a + b);
  bool get tamamlandi => toplanan >= hedef;

  bool katkiYap(String uye, double tutar) {
    if (tutar <= 0 || tamamlandi) return false;
    if (!katkilar.containsKey(uye) && katkilar.length >= enFazlaUye) return false;
    katkilar[uye] = (katkilar[uye] ?? 0) + tutar;
    return true;
  }

  /// Kazanç, konan parayla orantılı paylaşılır.
  double pay(String uye, double kazanc) => toplanan == 0 ? 0 : kazanc * (katkilar[uye] ?? 0) / toplanan;
}

// --- İhale ---

class Ihale {
  final String ad;
  final double acilis;
  final DateTime bitis;
  String? lider;
  double teklif = 0;
  Ihale(this.ad, this.acilis, this.bitis);

  double get enAzTeklif => lider == null ? acilis : teklif * 1.05;

  bool teklifVer(String oyuncu, double tutar, DateTime simdi) {
    if (!simdi.isBefore(bitis) || tutar < enAzTeklif) return false;
    lider = oyuncu;
    teklif = tutar;
    return true;
  }
}
