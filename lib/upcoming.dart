// Güncellemeyle açılacak özelliklerin altyapısı: ortaklıklar. Kurallar hazır; bayrak kapalı olduğu için
// oyunda "yakında" olarak görünür ve hiçbir işlem yapılamaz.

class Ozellikler {
  /// Ticaret pazarı (G09) açık: Lojistik sekmesinde kademeli görünür (lib/trade_ui.dart, supabase/ticaret.sql).
  static const ticaret = true;
  static const ortaklik = false;
  /// İhaleler (G10) açık: Lojistik sekmesinde kademeli görünür (lib/tender.dart, tender_ops.dart, tender_ui.dart).
  static const ihale = true;

  /// İthalat ve ihracat (G13) açık: Lojistik sekmesinde kademeli görünür (lib/trade_intl*.dart).
  static const disTicaret = true;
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
