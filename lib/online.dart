// Online altyapı: Google/Apple girişi, bulut kaydı, sıralama (Supabase).
//
// Publishable key uygulamanın içine konmak için tasarlanmıştır; verileri
// veritabanındaki satır güvenliği korur. Secret key asla buraya yazılmaz.
// Başka bir sunucu için: --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'game.dart';

const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://pflywjnxzhqefpyludzf.supabase.co');
const _anahtar =
    String.fromEnvironment('SUPABASE_KEY', defaultValue: 'sb_publishable_mUmicBbh9PxzK7M1Wz8U2w_Yh6DTwOc');
const _donusAdresi = 'com.ticaron.ticaron://login-callback';

class Skor {
  final String ad;
  final int logo;
  final double deger;
  final bool ben;

  /// Saniyelik büyüme (TL): liste açıkken değer bununla canlı ilerler.
  final double hiz;
  const Skor(this.ad, this.logo, this.deger, this.ben, {this.hiz = 0});

  /// [alindi]'dan bu yana geçen süreye göre canlı değer.
  double simdi(DateTime alindi) => deger + hiz * DateTime.now().difference(alindi).inMilliseconds / 1000;
}

/// Oyuncu haberi: sunucu "X şirketi yeni dükkan açtı" gibi metinleri kurar ve herkese gösterir.
class OyuncuHaberi {
  final int id;
  final String tur, metin;
  final DateTime zaman;
  const OyuncuHaberi(this.id, this.tur, this.metin, this.zaman);
}

class Mesaj {
  final int id, logo;
  final String kullaniciId, kod, ad, metin;
  final bool gizli, benim;
  final DateTime zaman;
  const Mesaj(this.id, this.kullaniciId, this.kod, this.ad, this.logo, this.metin, this.zaman, {this.gizli = false, this.benim = false});
}

/// Her oyuncunun değişmeyen ID'si (TC-XXXXXXXX). Misafirken cihazda üretilir;
/// giriş yapınca sunucuya kaydedilir ve hesaba bağlanır.
class Kimlik {
  static const _anahtar = 'ticaron_id';
  static const _harfler = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final kod = ValueNotifier<String>('');

  /// Sunucunun bu oyuncuya verdiği hız (supabase/hiz.sql); yoksa 1.
  static double hiz = 1;
  static const _hizAnahtari = 'ticaron_hiz';

  static String uret([Random? r]) {
    final x = r ?? Random.secure();
    return 'TC-${List.generate(8, (_) => _harfler[x.nextInt(_harfler.length)]).join()}';
  }

  static Future<void> yukle() async {
    final p = await SharedPreferences.getInstance();
    var k = p.getString(_anahtar);
    if (k == null) {
      k = uret();
      await p.setString(_anahtar, k);
    }
    kod.value = k;
    hiz = p.getDouble(_hizAnahtari) ?? 1;
  }

  /// Eski ID'yi bırakıp yenisini alır; giriş yapılmışsa sunucudaki ilerleme de silinir.
  static Future<void> yenile() async {
    final yeni = Online.girisYapildi ? await Online.hesabiSifirla() : uret();
    kod.value = yeni;
    final p = await SharedPreferences.getInstance();
    await p.setString(_anahtar, yeni);
  }

  /// Hesabın sunucudaki ID'sini alır (yoksa cihazdakiyle oluşturur).
  static Future<void> esitle() async {
    if (!Online.girisYapildi) return;
    try {
      if (kod.value.isEmpty) await yukle();
      final k = await Online.profilKodu(kod.value);
      kod.value = k;
      final p = await SharedPreferences.getInstance();
      await p.setString(_anahtar, k);
    } catch (e) {
      debugPrint('Oyuncu ID eşitlenemedi: $e');
    }
    try {
      hiz = await Online.hizim();
      await (await SharedPreferences.getInstance()).setDouble(_hizAnahtari, hiz);
    } catch (e) {
      debugPrint('Hız alınamadı: $e');
    }
  }
}

class Online {
  static bool _hazir = false;

  /// Hesap silinince cihazdaki kaydı temizleyen işlev; main.dart bağlar.
  static Future<void> Function() hesapSilindi = () async {};

  /// Sunucu ayarlanmış ve bağlantı kurulmuş mu.
  static bool get hazir => _hazir;

  static SupabaseClient get _db => Supabase.instance.client;
  static User? get kullanici => _hazir ? _db.auth.currentUser : null;
  static bool get girisYapildi => kullanici != null;

  static Future<void> baslat() async {
    if (_url.isEmpty || _anahtar.isEmpty || _hazir) return;
    try {
      // Yavaş ağda açılış takılmasın: oturum kurtarma uzun sürerse beklemeden devam edilir.
      await Supabase.initialize(url: _url, publishableKey: _anahtar).timeout(const Duration(seconds: 8));
      _hazir = true;
    } on TimeoutException {
      // initialize arka planda bitebilir; istemci oluştuysa hazır sayılır.
      try {
        Supabase.instance.client;
        _hazir = true;
      } catch (_) {}
      debugPrint('Sunucu yavaş yanıt verdi.');
    } catch (e) {
      debugPrint('Sunucuya bağlanılamadı: $e');
    }
  }

  /// Sunucuya gerçekten ulaşılabiliyor mu (internet var mı)? En çok birkaç saniye bekler.
  /// Testler ağ olmadan çalışır; bunu değiştirerek bağlantı varmış ya da yokmuş gibi yaparlar.
  static Future<bool> Function()? erisimTesti;

  static Future<bool> erisimVar() async {
    if (erisimTesti != null) return erisimTesti!();
    if (_url.isEmpty) return false;
    try {
      final r = await http.get(Uri.parse('$_url/auth/v1/health'), headers: {'apikey': _anahtar}).timeout(const Duration(seconds: 6));
      if (r.statusCode >= 500) return false;
      if (!_hazir) await baslat();
      return _hazir;
    } catch (_) {
      return false;
    }
  }

  /// Giriş durumu değiştikçe haber verir.
  static Stream<bool> get girisDegisimi =>
      _hazir ? _db.auth.onAuthStateChange.map((e) => e.session != null) : const Stream.empty();

  /// Tarayıcıda Google giriş sayfasını açar.
  static Future<bool> googleIleGir() async {
    if (!_hazir) return false;
    return _db.auth.signInWithOAuth(OAuthProvider.google, redirectTo: kIsWeb ? Uri.base.origin : _donusAdresi);
  }

  /// iPhone'da Apple'ın kendi giriş penceresi, diğer yerlerde tarayıcı.
  static Future<bool> appleIleGir() async {
    if (!_hazir) return false;
    final yerli = !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);
    if (!yerli) {
      return _db.auth.signInWithOAuth(OAuthProvider.apple, redirectTo: kIsWeb ? Uri.base.origin : _donusAdresi);
    }
    final nonce = _db.auth.generateRawNonce();
    final AuthorizationCredentialAppleID kimlik;
    try {
      kimlik = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email],
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      // Oyuncu pencereyi kendisi kapattıysa hata gösterme.
      if (e.code == AuthorizationErrorCode.canceled) return true;
      rethrow;
    }
    final jeton = kimlik.identityToken;
    if (jeton == null) return false;
    await _db.auth.signInWithIdToken(provider: OAuthProvider.apple, idToken: jeton, nonce: nonce);
    return true;
  }

  static Future<String> profilKodu(String istenen) async => await _db.rpc('benim_profilim', params: {'istenen': istenen}) as String;

  /// Bir odanın son mesajları (en yeni başta); yenileri anında gelir.
  static Stream<List<Mesaj>> mesajlar(int oda) {
    if (!girisYapildi) return const Stream.empty();
    final benim = kullanici!.id;
    return _db.from('messages').stream(primaryKey: ['id']).eq('room', oda).order('id').limit(80).map((satirlar) => [
          for (final s in satirlar)
            Mesaj(s['id'], s['user_id'], s['code'], s['name'], s['logo'], s['body'], DateTime.parse(s['created_at']).toLocal(),
                gizli: s['hidden'] == true, benim: s['user_id'] == benim),
        ]);
  }

  /// Gönderilemezse oyuncuya gösterilecek açıklamayı döndürür.
  static Future<String?> mesajGonder(int oda, String metin) async {
    try {
      await _db.rpc('mesaj_gonder', params: {'oda': oda, 'metin': metin});
      return null;
    } on PostgrestException catch (e) {
      if (e.message.contains('cok_hizli')) return 'Çok hızlı yazıyorsun, biraz bekle.';
      if (e.message.contains('uygunsuz')) return 'Mesajında yasaklı ifade var.';
      if (e.message.contains('engelli')) return 'Sohbete yazman engellendi.';
      return 'Mesaj gönderilemedi. Sohbet sunucuda henüz kurulmamış olabilir.';
    } catch (e) {
      return 'Mesaj gönderilemedi. İnternetini kontrol et.';
    }
  }

  /// Haber yazar (supabase/haber.sql). Başarısız olursa oyun etkilenmez.
  static Future<void> haberYaz(String tur, [String a = '', String b = '']) async {
    if (!girisYapildi) return;
    try {
      await _db.rpc('haber_yaz', params: {'tur': tur, 'a': a, 'b': b});
    } catch (e) {
      debugPrint('Haber yazılamadı: $e');
    }
  }

  /// En yeni haberler başta; haber tablosu kurulu değilse null.
  static Future<List<OyuncuHaberi>?> haberler() async {
    if (!girisYapildi) return null;
    try {
      final satirlar = await _db.from('news').select('id, kind, body, created_at').order('id', ascending: false).limit(40);
      return [for (final s in satirlar) OyuncuHaberi(s['id'], s['kind'], s['body'], DateTime.parse(s['created_at']).toLocal())];
    } catch (e) {
      debugPrint('Haberler alınamadı: $e');
      return null;
    }
  }

  static Future<void> sikayetEt(int mesajId) => _db.rpc('mesaj_sikayet', params: {'mesaj': mesajId});

  /// İlerlemeyi siler ve yeni oyuncu ID'sini döndürür.
  static Future<String> hesabiSifirla() async => await _db.rpc('hesabimi_sifirla') as String;

  /// Hesabı ve sunucudaki tüm verileri kalıcı olarak siler.
  static Future<void> hesabiSil() async {
    await _db.rpc('hesabimi_sil');
    await hesapSilindi();
    await _db.auth.signOut(scope: SignOutScope.local);
  }

  static Future<void> cikis() async {
    if (_hazir) await _db.auth.signOut();
  }

  static Future<double> hizim() async {
    final u = kullanici;
    if (u == null) return 1;
    final satir = await _db.from('profiles').select('hiz').eq('user_id', u.id).maybeSingle();
    return (satir?['hiz'] as num?)?.toDouble() ?? 1;
  }

  static Future<String?> bulutKaydiniGetir() async {
    final u = kullanici;
    if (u == null) return null;
    final satir = await _db.from('saves').select('data').eq('user_id', u.id).maybeSingle();
    return satir?['data'] as String?;
  }

  /// Kaydı buluta yazar ve sıralamadaki şirket değerini günceller.
  static Future<void> gonder(Oyun o) async {
    final u = kullanici;
    if (u == null) return;
    try {
      final simdi = DateTime.now().toUtc().toIso8601String();
      await _db.from('saves').upsert({'user_id': u.id, 'data': o.kaydet(DateTime.now()), 'updated_at': simdi});
      final temel = {
        'user_id': u.id,
        'name': o.sirketAdi,
        'logo': o.logo,
        'province': o.subeler.first.plaka,
        'value': o.toplamServet.round(),
        'updated_at': simdi,
      };
      try {
        // Canlı sıralama alanları (supabase/siralama.sql). Sunucu henüz güncellenmediyse eski biçimle gönderilir.
        await _db.from('companies').upsert({
          ...temel,
          'rate': o.saniyelikKazanc,
          'countries': o.acikUlkeler,
          'country_values': {for (final k in o.acikUlkeler) k: o.ulkeSirketi(k)!.deger.round()},
        });
      } catch (_) {
        await _db.from('companies').upsert(temel);
      }
    } catch (e) {
      debugPrint('Buluta kaydedilemedi: $e');
    }
  }

  // --- G09: ticaret pazarı (supabase/ticaret.sql). Karşı taraf = gerçek oyuncular. ---

  /// Ticaret RPC'si; sunucu doğrular, hata 'tic:<kod>' biçiminde gelir.
  static Future<dynamic> rpc(String ad, Map<String, dynamic> parametreler) => _db.rpc(ad, params: parametreler);

  // --- G07: pazar payları (supabase/pazar.sql). Rakip = gerçek oyuncular. ---

  /// Kendi il x sektör özetini gönderir; sunucu doğrular ve sınırlar. Dönüş: tamam/sinirlandi/ayni/cok_sik.
  static Future<String> pazarOzetiGonder(List<PazarSatiri> satirlar, String anahtar) async =>
      await _db.rpc('pazar_ozet_gonder', params: {'satirlar': [for (final s in satirlar) s.toJson()], 'anahtar': anahtar}) as String;

  /// Bütün il x sektör hücreleri ve Türkiye sektör özetleri (yalnız herkese açık bilgi).
  static Future<Map<String, dynamic>> pazarHaritasi() async => Map<String, dynamic>.from(await _db.rpc('pazar_haritasi') as Map);

  /// Bir il (null: Türkiye) ve sektörün oyuncu listesi.
  static Future<Map<String, dynamic>> pazarDetay(int? il, int sk) async =>
      Map<String, dynamic>.from(await _db.rpc('pazar_detay', params: {'p_il': il, 'p_sk': sk}) as Map);

  /// Şirket profili önizlemesi (yalnız herkese açık bilgi); şirket yoksa null.
  static Future<Map<String, dynamic>?> sirketProfili(String id) async {
    final r = await _db.rpc('pazar_sirket', params: {'p_id': id});
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  /// En değerli 50 şirket, canlı. kapsam: 'dunya', 'ulke' ([ulke] ülkesi), 'il' ([plaka] ili).
  static Future<List<Skor>> siralama({String kapsam = 'dunya', int? plaka, String ulke = 'TR'}) async {
    try {
      final satirlar = await _db.rpc('siralama_canli', params: {'p_kapsam': kapsam, 'p_il': plaka, 'p_ulke': ulke}) as List;
      return [
        for (final s in satirlar)
          Skor(s['name'], s['logo'], (s['value'] as num).toDouble(), s['user_id'] == kullanici?.id, hiz: (s['rate'] as num?)?.toDouble() ?? 0),
      ];
    } catch (e) {
      // Sunucuda canlı sıralama henüz yoksa eski liste.
      debugPrint('Canlı sıralama alınamadı: $e');
      var sorgu = _db.from('companies').select('user_id, name, logo, value');
      if (kapsam == 'il' && plaka != null) sorgu = sorgu.eq('province', plaka);
      final satirlar = await sorgu.order('value', ascending: false).limit(50);
      return [
        for (final s in satirlar)
          Skor(s['name'], s['logo'], (s['value'] as num).toDouble(), s['user_id'] == kullanici?.id),
      ];
    }
  }
}
