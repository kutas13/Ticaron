// G07: Pazar özetinin sunucuya gönderilmesi ve pazar haritasının okunması.
// Ağ hatası, SQL kurulmamış sunucu, çevrimdışı ya da misafir mod oyunu hiçbir zaman durdurmaz:
// hata yutulur, durum "çevrimiçi rakip verisi yok" olur ve rakip etkisi 1,0 kalır.
import 'package:flutter/foundation.dart';

import 'game.dart';
import 'online.dart';

enum PazarDurumu {
  /// Giriş yapılmamış ya da sunucu bağlı değil (misafir / çevrimdışı).
  kapali,

  /// Sunucuda pazar.sql kurulu değil.
  kurulumYok,

  /// Geçici ağ hatası.
  hata,

  /// Veri alındı.
  hazir,
}

/// Sunucu erişimi (testte sahtesiyle değiştirilir; sahte RAKİP üretmez, yalnız ağ cevabını taklit eder).
abstract class PazarArka {
  bool get acik;
  Future<String> gonder(List<PazarSatiri> satirlar, String anahtar);
  Future<Map<String, dynamic>> harita();
  Future<Map<String, dynamic>> detay(int? il, int sk);
  Future<Map<String, dynamic>?> profil(String id);
}

class SupabasePazarArka implements PazarArka {
  const SupabasePazarArka();
  @override
  bool get acik => Online.girisYapildi;
  @override
  Future<String> gonder(List<PazarSatiri> satirlar, String anahtar) => Online.pazarOzetiGonder(satirlar, anahtar);
  @override
  Future<Map<String, dynamic>> harita() => Online.pazarHaritasi();
  @override
  Future<Map<String, dynamic>> detay(int? il, int sk) => Online.pazarDetay(il, sk);
  @override
  Future<Map<String, dynamic>?> profil(String id) => Online.sirketProfili(id);
}

class PazarEsitleme {
  static PazarArka arka = const SupabasePazarArka();
  static final durum = ValueNotifier<PazarDurumu>(PazarDurumu.kapali);
  static DateTime? _sonGonderim, _sonOkuma;
  static bool _calisiyor = false;

  /// Testler için başlangıç durumuna döner.
  static void sifirla() {
    _sonGonderim = null;
    _sonOkuma = null;
    _calisiyor = false;
    durum.value = PazarDurumu.kapali;
  }

  /// Sunucu hatası pazar.sql'in kurulmadığını mı gösteriyor.
  static bool kurulumHatasi(Object e) {
    final m = e.toString();
    return m.contains('PGRST202') ||
        m.contains('42883') ||
        m.contains('42P01') ||
        m.contains('Could not find the function') ||
        (m.contains('pazar_') && m.contains('does not exist'));
  }

  static void _hataIsle(Object e) {
    debugPrint('Pazar verisi: $e');
    durum.value = kurulumHatasi(e) ? PazarDurumu.kurulumYok : PazarDurumu.hata;
  }

  /// Tekrar gönderimi önleyen anahtar: aynı gün ve aynı özet aynı anahtarı verir.
  static String anahtar(Oyun o, List<PazarSatiri> l) {
    var h = 17;
    for (final s in l) {
      h = (h * 31 + s.il * 1000 + s.sk * 10 + s.sube) & 0x3fffffff;
      h = (h * 31 + (s.satis / 1000).round()) & 0x3fffffff;
    }
    return '${o.bugun}-${l.length}-$h';
  }

  /// Zamanı gelmişse özeti gönderir ve haritayı okur. Hiçbir zaman hata fırlatmaz.
  /// [zorla]: okuma aralığını beklemeden okur (gönderim yine aralığa ve sunucu sınırına uyar).
  static Future<void> calis(Oyun o, {DateTime? simdi, bool zorla = false}) async {
    final t = simdi ?? DateTime.now();
    if (_calisiyor) return;
    try {
      if (!arka.acik) {
        durum.value = PazarDurumu.kapali;
        return;
      }
    } catch (e) {
      durum.value = PazarDurumu.kapali;
      return;
    }
    _calisiyor = true;
    try {
      if (_sonGonderim == null || t.difference(_sonGonderim!) >= PazarAyari.gonderimAraligi) {
        final l = o.pazarOzeti();
        _sonGonderim = t;
        final c = await arka.gonder(l, anahtar(o, l));
        if (c == 'cok_sik') _sonGonderim = t.subtract(PazarAyari.gonderimAraligi - const Duration(minutes: 5));
      }
      if (zorla || _sonOkuma == null || t.difference(_sonOkuma!) >= PazarAyari.okumaAraligi) {
        final j = await arka.harita();
        _sonOkuma = t;
        o.pazarVerisiGeldi(j, t);
        durum.value = PazarDurumu.hazir;
      }
    } catch (e) {
      _hataIsle(e);
    } finally {
      _calisiyor = false;
    }
  }

  /// Ekranlar için: hata durumunda null döner, durum güncellenir.
  static Future<Map<String, dynamic>?> detay(int? il, int sk) async {
    try {
      if (!arka.acik) return null;
      return await arka.detay(il, sk);
    } catch (e) {
      _hataIsle(e);
      return null;
    }
  }

  static Future<Map<String, dynamic>?> profil(String id) async {
    try {
      if (!arka.acik) return null;
      return await arka.profil(id);
    } catch (e) {
      _hataIsle(e);
      return null;
    }
  }

  /// Oyuncuya gösterilecek açıklama (veri yokken).
  static String aciklama() => switch (durum.value) {
        PazarDurumu.kapali => Online.hazir
            ? 'Çevrimiçi rakip verisi yok. Gerçek oyuncularla pazar payı için Holding sekmesinden giriş yap.'
            : 'Çevrimiçi rakip verisi yok. Sunucuya bağlı değilsin; oyunun tek oyunculu kısmı etkilenmez.',
        PazarDurumu.kurulumYok => 'Çevrimiçi rakip verisi yok: sunucuda pazar kurulumu gerekli (supabase/pazar.sql).',
        PazarDurumu.hata => 'Çevrimiçi rakip verisi şu an alınamadı. İnternetini kontrol et.',
        PazarDurumu.hazir => '',
      };
}
