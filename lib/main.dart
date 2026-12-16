import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads.dart';
import 'data.dart';
import 'summary_ui.dart';
import 'franchise.dart';
import 'game.dart';
import 'home.dart';
import 'countries.dart';
import 'intro.dart';
import 'ulke_ui.dart';
import 'simutra.dart';
import 'market_sync.dart';
import 'onboarding.dart';
import 'ownership.dart';
import 'notifications.dart';
import 'online.dart';
import 'parts.dart';
import 'sound.dart';
import 'store.dart';
import 'theme.dart';
import 'trade.dart';

const _anahtar = 'ticaron_kayit';
// Bu cihazın en son hangi hesaba, ne zaman kayıt gönderdiği.
const _hesapAnahtari = 'ticaron_hesap';
const _gonderimAnahtari = 'ticaron_gonderim';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Online.baslat();
  try {
    await Kimlik.yukle().timeout(const Duration(seconds: 5));
  } catch (e) {
    // Kayıt okunamasa da uygulama beyaz ekranda kalmasın.
    debugPrint('Oyuncu ID okunamadı: $e');
  }
  runApp(const Ticaron(ipuclu: true));
  // Reklam izni penceresi uygulama göründükten sonra sorulur.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    ReklamServisi.baslat();
    Magaza.baslat();
    Bildirim.baslat();
    // Gerçek dolar ve euro kuru (kayıtlıysa hemen, değilse internetten).
    KurServisi.ornek.baslat();
  });
}

class Ticaron extends StatelessWidget {
  /// Oyuna girmek için hesap şart. Yalnızca testler kapatır.
  final bool girisGerekli;
  /// Açılışta logolu ipucu ekranı gösterilsin mi.
  final bool ipuclu;
  const Ticaron({super.key, this.girisGerekli = true, this.ipuclu = false});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ticaron',
        navigatorKey: ReklamServisi.navigator,
        debugShowCheckedModeBanner: false,
        theme: ticaronTemasi(),
        // Geniş ekranda (bilgisayar) oyunu telefon genişliğinde ortalar.
        builder: (context, child) => ColoredBox(
          color: const Color(0xFF03050C),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child)),
        ),
        home: ipuclu ? _Perdeli(Kok(girisGerekli: girisGerekli)) : Kok(girisGerekli: girisGerekli),
      );
}

/// Önce ipucu ekranını, sonra oyunu gösterir.
class _Perdeli extends StatefulWidget {
  final Widget child;
  const _Perdeli(this.child);

  @override
  State<_Perdeli> createState() => _PerdeliState();
}

class _PerdeliState extends State<_Perdeli> {
  // 0: Simutra logosu, 1: ipucu ekranı, 2: oyun.
  int _adim = 0;

  @override
  Widget build(BuildContext context) => switch (_adim) {
        0 => SimutraAcilisi(onBitti: () => setState(() => _adim = 1)),
        1 => IpucuEkrani(onBitti: () {
            setState(() => _adim = 2);
            // Oyun açılınca yeni sürüm var mı diye bakılır.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) Guncelleme.sor(context);
            });
          }),
        _ => widget.child,
      };
}

enum _Ekran { yukleniyor, internetYok, acilis, baglanti, kurulum, oyun }

class Kok extends StatefulWidget {
  final bool girisGerekli;
  const Kok({super.key, this.girisGerekli = true});

  @override
  State<Kok> createState() => _KokState();
}

class _KokState extends State<Kok> with WidgetsBindingObserver {
  _Ekran ekran = _Ekran.yukleniyor;
  Oyun? oyun;
  Timer? _saat;
  DateTime _son = DateTime.now();
  int _sayac = 0;
  StreamSubscription<bool>? _giris;
  bool _esitlendi = false, _esitleniyor = false, _arkaHesap = false;

  /// Açılış takılırsa (ağ yanıt vermezse) oyuncu bekletilmez, bağlantı ekranı gelir.
  Timer? _bekci;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Magaza.oyun = () => oyun;
    Magaza.kaydet = _kaydet;
    Online.hesapSilindi = _yereliSil;
    _yukle().then((_) {
      _giris = Online.girisDegisimi.listen((girdi) {
        if (!girdi) {
          _esitlendi = false;
          if (widget.girisGerekli) _giriseDon();
        } else if (!_esitlendi) {
          _esitle();
        }
      }, onError: (Object e) => debugPrint('Oturum: $e'));
    });
  }

  /// Çıkış yapılınca oyun durur ve giriş ekranı gelir.
  void _giriseDon() {
    if (!mounted || ekran == _Ekran.acilis) return;
    _saat?.cancel();
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() {
      oyun = null;
      ekran = _Ekran.acilis;
    });
  }

  /// Giriş yapılınca buluttaki kayıtla bu cihazdakini uzlaştırır.
  Future<void> _esitle() async {
    if (_esitleniyor) return;
    _esitleniyor = true;
    try {
      await Kimlik.esitle().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('Kimlik eşitlenemedi: $e');
    }
    try {
      var bulut = await Online.bulutKaydiniGetir().timeout(const Duration(seconds: 12));
      if (bulut != null && Oyun.eskiSezon(bulut)) bulut = null;
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (bulut != null) {
        final (uzak, zaman) = Oyun.yukle(bulut);
        final ayniHesap = p.getString(_hesapAnahtari) == Online.kullanici?.id;
        // Başka cihaz ya da başka hesap kaydı değiştirmişse oyuncuya sor.
        final baskaYerde = !ayniHesap || zaman.millisecondsSinceEpoch > (p.getInt(_gonderimAnahtari) ?? 0) + 2000;
        if (oyun == null || (baskaYerde && await _hangiKayit(uzak))) {
          _baslat(uzak);
        }
      } else if (oyun == null && !await _yereliAc()) {
        // İlk kez giriş yapan oyuncu şirketini kurmaya geçer.
        setState(() => ekran = _Ekran.kurulum);
      }
      _esitlendi = true;
      await _buluta();
    } catch (e) {
      debugPrint('Bulut kaydı alınamadı: $e');
      // Cihazda kayıt yokken yeni oyun açtırmak buluttakini ezebilir.
      if (mounted && oyun == null && !await _yereliAc()) setState(() => ekran = _Ekran.baglanti);
    } finally {
      _esitleniyor = false;
    }
  }

  /// true: buluttaki kayıt kullanılsın.
  Future<bool> _hangiKayit(Oyun uzak) async {
    final yerel = oyun!;
    final cevap = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        backgroundColor: kart,
        title: const Text('Hangi kayıtla devam edelim?'),
        content: Text('Bulutta: ${uzak.sirketAdi} (${tl(uzak.deger)})\n'
            'Bu cihazda: ${yerel.sirketAdi} (${tl(yerel.deger)})\n\n'
            'Seçmediğin kaydın üzerine yazılır.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bu cihaz')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bulut')),
        ],
      ),
    );
    return cevap ?? false;
  }

  Future<void> _buluta() async {
    final o = oyun;
    if (o == null || !_esitlendi || !Online.girisYapildi) return;
    await Online.gonder(o);
    // G07: pazar özeti ve gerçek oyuncu pazar payları (kendi aralığıyla; hata oyunu etkilemez).
    await PazarEsitleme.calis(o);
    // G09: ticaret pazarı bekleyen işlem kuyruğu ve durum (yalnız pazar açıksa; hata oyunu etkilemez).
    if (o.ticaretAcik) await TicaretServisi.calis(o);
    // G12: franchise ay sonu bildirimleri ve sözleşme durumu (yalnız franchise açıksa; hata oyunu etkilemez).
    if (o.franchiseAcik) await FranchiseServisi.calis(o);
    // G15: değerleme bildirimi, ay sonu temettüleri, gelen teklifler (5 Mn üstü; hata oyunu etkilemez).
    if (o.ortaklikEsitlensin) await OrtaklikServisi.calis(o);
    final p = await SharedPreferences.getInstance();
    await p.setString(_hesapAnahtari, Online.kullanici?.id ?? '');
    await p.setInt(_gonderimAnahtari, DateTime.now().millisecondsSinceEpoch);
  }

  @override
  void dispose() {
    _saat?.cancel();
    _bekci?.cancel();
    _giris?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _yukle() async {
    if (widget.girisGerekli) {
      // Oyuna internetsiz girilmez.
      if (!await Online.erisimVar()) {
        if (mounted) setState(() => ekran = _Ekran.internetYok);
        return;
      }
      if (!mounted) return;
      if (!Online.girisYapildi) {
        setState(() => ekran = _Ekran.acilis);
        return;
      }
      _bekci?.cancel();
      _bekci = Timer(const Duration(seconds: 20), () {
        if (mounted && ekran == _Ekran.yukleniyor) setState(() => ekran = _Ekran.baglanti);
      });
      // Oturum olayını beklemeden bulut kaydına bakılır.
      if (!_esitlendi) unawaited(_esitle());
    }
    // Cihazda kayıt yoksa buluttaki beklenir (_esitle).
    if (!await _yereliAc() && !widget.girisGerekli) setState(() => ekran = _Ekran.kurulum);
  }

  /// Cihazdaki kaydı açar. Kayıt yoksa ya da başka hesabınsa false.
  Future<bool>? _acilis;

  /// Aynı anda iki yerden çağrılırsa kayıt bir kez açılır.
  Future<bool> _yereliAc() => _acilis ??= _yereliAcIc().whenComplete(() => _acilis = null);

  Future<bool> _yereliAcIc() async {
    final p = await SharedPreferences.getInstance();
    final veri = p.getString(_anahtar);
    final sahibi = p.getString(_hesapAnahtari);
    final baskasinin = Online.girisYapildi && sahibi != null && sahibi != Online.kullanici?.id;
    if (veri != null && Oyun.eskiSezon(veri)) {
      // Yeni sezon: önceki sezonun şirketi telefondan silinir, oyuncu baştan başlar.
      await p.remove(_anahtar);
      await p.remove(_hesapAnahtari);
      await p.remove(_gonderimAnahtari);
      return false;
    }
    if (veri == null || baskasinin || !mounted) return false;
    if (oyun != null) return true;
    try {
      final (o, zaman) = Oyun.yukle(veri);
      final gecen = DateTime.now().difference(zaman);
      o.hizAyarla(Kimlik.hiz);
      // Parça parça hesaplanır: açılışta ekran donmaz.
      final rapor = await o.cevrimdisiParcali(o.cevrimdisiSuresi(gecen));
      if (!mounted) return false;
      _baslat(o);
      if (gecen.inMinutes >= 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _hosGeldin(rapor));
      }
      return true;
    } catch (e) {
      debugPrint('Kayıt okunamadı: $e');
      return false;
    }
  }

  /// Oyuncu yokken olanları özetler.
  void _hosGeldin(CevrimdisiRapor r) {
    final o = oyun;
    if (!mounted || o == null) return;
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kart,
        title: const Text('Hoş geldin patron!', textAlign: TextAlign.center),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Sen yokken dükkanların', style: TextStyle(color: soluk)),
          FittedBox(child: Text(tl(r.ciro), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: altin))),
          const Text('satış yaptı', style: TextStyle(color: soluk)),
          if (r.nakit != null) ...[const SizedBox(height: 14), GelirGiderOzeti(r.nakit!)],
          if (r.sinirlandi)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('Şirket sen yokken en fazla 4 saat çalışır. Daha sık gelirsen daha çok kazanırsın.',
                  textAlign: TextAlign.center, style: TextStyle(color: kirmizi, fontSize: 12.5, height: 1.35)),
            ),
        ]),
        actions: [
          SizedBox(
            width: double.infinity,
            child: OyunButonu(renk: altin, onTap: () => Navigator.pop(c), child: const Text('DEVAM ET')),
          ),
        ],
      ),
    );
  }

  void _baslat(Oyun o) {
    _son = DateTime.now();
    _saat?.cancel();
    Ses.acik = o.sesAcik;
    o.haberVer = Online.haberYaz;
    _saat = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_arkaHesap) return;
      final simdi = DateTime.now();
      final gecen = simdi.difference(_son);
      _son = simdi;
      o.hizAyarla(Kimlik.hiz);
      // Uygulama uyuduysa aradaki süre çevrimdışı kazanç olarak işlenir (parça parça, ekran donmadan).
      if (gecen.inSeconds > 5) {
        _arkaHesap = true;
        o.cevrimdisiParcali(o.cevrimdisiSuresi(gecen)).then((rapor) {
          _arkaHesap = false;
          _son = DateTime.now();
          if (gecen.inMinutes >= 5) _hosGeldin(rapor);
        });
        return;
      } else {
        o.ilerle(gecen.inMicroseconds / 1e6);
        ReklamServisi.sureEkle(gecen.inMicroseconds / 1e6);
      }
      if (++_sayac % 12 == 0) _kaydet();
      if (_sayac % 240 == 0) _buluta();
    });
    setState(() {
      oyun = o;
      ekran = _Ekran.oyun;
    });
    _kaydet();
    Magaza.bekleyenleriIsle();
  }

  Future<void> _kaydet() async {
    final o = oyun;
    if (o == null) return;
    final p = await SharedPreferences.getInstance();
    if (oyun != o) return;
    await p.setString(_anahtar, o.kaydet(DateTime.now()));
  }

  Future<void> _yereliSil() async {
    _saat?.cancel();
    oyun = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_anahtar);
    await p.remove(_hesapAnahtari);
    await p.remove(_gonderimAnahtari);
  }

  /// Yıldız kazanıp aynı şirketle yeni şehirde baştan başlar.
  void _yeniSehir(Il il) {
    final eski = oyun;
    if (eski == null || eski.yildizHakki < 1) return;
    final yeni = eski.yeniSehir(il: il);
    _baslat(yeni);
    Online.haberYaz('yildiz', '${yeni.yildiz}');
    _buluta();
  }

  /// Hesabı sıfırlar: eski ID ve ilerleme silinir, yeni ID ile baştan başlanır.
  Future<void> _sifirla() async {
    final eski = oyun;
    if (eski == null) return;
    // Sıfırlama sürerken eski oyun buluta tekrar yazılmasın.
    _saat?.cancel();
    try {
      await Kimlik.yenile();
    } catch (e) {
      debugPrint('Hesap sıfırlanamadı: $e');
      if (!mounted) return;
      _baslat(eski);
      bildir(context, 'Hesap sıfırlanamadı. İnternetini kontrol edip tekrar dene.', ikon: Icons.error_rounded, renk: kirmizi);
      return;
    }
    await _yereliSil();
    if (mounted) setState(() => ekran = _Ekran.kurulum);
  }

  Widget _internetYok() => Arkaplan(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.wifi_off_rounded, size: 56, color: soluk),
              const SizedBox(height: 16),
              const Text('İnternet bağlantısı gerekli', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Ticaron çevrimiçi bir oyun. Bağlanınca tekrar dene.', textAlign: TextAlign.center, style: TextStyle(color: soluk)),
              const SizedBox(height: 20),
              OyunButonu(
                key: const ValueKey('internetTekrar'),
                onTap: () {
                  setState(() => ekran = _Ekran.yukleniyor);
                  _yukle();
                },
                child: const Text('TEKRAR DENE'),
              ),
            ]),
          ),
        ),
      );

  Widget _baglantiYok() => Arkaplan(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, size: 56, color: soluk),
              const SizedBox(height: 16),
              const Text('Kaydın alınamadı. İnternetini kontrol et.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              OyunButonu(
                onTap: () {
                  setState(() => ekran = _Ekran.yukleniyor);
                  _yukle();
                },
                child: const Text('TEKRAR DENE'),
              ),
              const TextButton(onPressed: Online.cikis, child: Text('Çıkış yap')),
            ]),
          ),
        ),
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _kaydet();
      _buluta();
      // Arka plana geçerken sıradaki hatırlatmalar kurulur (yükseltme bitişi, fırsat, ödül).
      final o = oyun;
      if (o != null) Bildirim.planla(o);
    } else {
      Bildirim.iptalHepsi();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: zemin,
        body: Material(
        color: zemin,
        child: switch (ekran) {
          _Ekran.yukleniyor => const Arkaplan(child: Center(child: TicaronLogo(boyut: 84))),
          _Ekran.acilis => const AcilisEkrani(),
          _Ekran.baglanti => _baglantiYok(),
          _Ekran.internetYok => _internetYok(),
          _Ekran.kurulum => KurulumEkrani(onBitti: _baslat, onGeri: Online.cikis),
          // Anahtar: buluttan başka bir oyun yüklenince ekran baştan kurulur.
          _Ekran.oyun => UlkeKabugu(key: ObjectKey(oyun), ana: oyun!, onSifirla: _sifirla, onYeniSehir: _yeniSehir),
        },
      ));
}
