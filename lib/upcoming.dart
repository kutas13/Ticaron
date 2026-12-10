// Güncellemeyle açılacak özelliklerin altyapısı: ortaklıklar ve ihaleler. Kurallar hazır; bayraklar
// kapalı olduğu için oyunda "yakında" olarak görünür ve hiçbir işlem yapılamaz.

class Ozellikler {
  /// Ticaret pazarı (G09) açık: Lojistik sekmesinde kademeli görünür (lib/trade_ui.dart, supabase/ticaret.sql).
  static const ticaret = true;
  static const ortaklik = false;
  static const ihale = false;
}

// Oyuncular arası ticaret G09'da açıldı: lib/trade.dart, lib/trade_ui.dart, supabase/ticaret.sql.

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
