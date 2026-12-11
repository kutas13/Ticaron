// Çok oyunculu özelliklerin açık/kapalı bayrakları.

class Ozellikler {
  /// Ticaret pazarı (G09) açık: Lojistik sekmesinde kademeli görünür (lib/trade_ui.dart, supabase/ticaret.sql).
  static const ticaret = true;
  /// Şirket satın alma, ortaklık, holding ve halka arz (G15) açık: Finans sekmesinde kademeli görünür (lib/ownership*.dart).
  static const ortaklik = true;
  /// İhaleler (G10) açık: Lojistik sekmesinde kademeli görünür (lib/tender.dart, tender_ops.dart, tender_ui.dart).
  static const ihale = true;

  /// İthalat ve ihracat (G13) açık: Lojistik sekmesinde kademeli görünür (lib/trade_intl*.dart).
  static const disTicaret = true;
}

// Oyuncular arası ticaret G09'da açıldı: lib/trade.dart, lib/trade_ui.dart, supabase/ticaret.sql.
// Ortaklık G15'te açıldı: lib/ownership.dart, lib/ownership_ops.dart, lib/ownership_ui.dart, supabase/ortaklik.sql.
