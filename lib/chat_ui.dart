// Canlı sohbet: Türkiye ve il odaları, küfür filtresi, şikayet ve engelleme.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'filter.dart';
import 'game.dart';
import 'onboarding.dart' show GirisButonlari;
import 'online.dart';
import 'parts.dart';
import 'theme.dart';

const _engelAnahtari = 'ticaron_engellenen';
const _kuralAnahtari = 'ticaron_sohbet_kurallari';

const _gorulenAnahtari = 'ticaron_sohbet_gorulen';

/// Sohbet kapalıyken gelen mesajları sayar (Türkiye ve il odası).
class SohbetBildirimi {
  static final okunmamis = ValueNotifier<int>(0);
  static final _odalar = <int, List<Mesaj>>{};
  static final _abonelikler = <StreamSubscription<List<Mesaj>>>[];
  static StreamSubscription<bool>? _giris;
  static int? _il, _gorulen;
  static bool _acik = false;

  static int say(Iterable<Mesaj> l, int gorulen, Set<String> engelli) =>
      l.where((m) => m.id > gorulen && !m.benim && !m.gizli && !engelli.contains(m.kullaniciId)).length;

  static void baslat(int il) {
    _giris ??= Online.girisDegisimi.listen((_) => _baglan());
    if (_il == il && _abonelikler.isNotEmpty) return;
    _il = il;
    _baglan();
  }

  static void _baglan() {
    for (final a in _abonelikler) {
      a.cancel();
    }
    _abonelikler.clear();
    _odalar.clear();
    okunmamis.value = 0;
    if (!Online.girisYapildi || _il == null) return;
    for (final oda in {0, _il!}) {
      _abonelikler.add(Online.mesajlar(oda).listen((l) {
        _odalar[oda] = l;
        _guncelle();
      }, onError: (_) {}));
    }
  }

  static Future<void> _guncelle() async {
    final p = await SharedPreferences.getInstance();
    final tum = [for (final l in _odalar.values) ...l];
    final enSon = tum.fold(0, (t, m) => m.id > t ? m.id : t);
    _gorulen ??= p.getInt(_gorulenAnahtari);
    // İlk kurulumda ya da sohbet açıkken gelenler okunmuş sayılır.
    if (_acik || (_gorulen == null && _odalar.length == {0, _il}.length)) {
      if (enSon > (_gorulen ?? 0)) {
        _gorulen = enSon;
        await p.setInt(_gorulenAnahtari, enSon);
      }
    }
    if (_gorulen == null) return;
    okunmamis.value = say(tum, _gorulen!, (p.getStringList(_engelAnahtari) ?? []).toSet());
  }

  static void sohbetAcik(bool acik) {
    _acik = acik;
    _guncelle();
  }
}

class SohbetSayfasi extends StatefulWidget {
  final Oyun o;
  const SohbetSayfasi(this.o, {super.key});

  @override
  State<SohbetSayfasi> createState() => _SohbetSayfasiState();
}

class _SohbetSayfasiState extends State<SohbetSayfasi> {
  final _yazi = TextEditingController();
  late final int _il = widget.o.subeler.first.plaka;
  int _oda = 0;
  Stream<List<Mesaj>>? _akis;
  Set<String> _engelli = {};
  bool _gonderiliyor = false;

  @override
  void initState() {
    super.initState();
    SohbetBildirimi.sohbetAcik(true);
    _baglan();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _engelli = (p.getStringList(_engelAnahtari) ?? []).toSet());
    });
    Kimlik.esitle();
  }

  void _baglan() {
    if (Online.girisYapildi) _akis = Online.mesajlar(_oda);
  }

  @override
  void dispose() {
    SohbetBildirimi.sohbetAcik(false);
    _yazi.dispose();
    super.dispose();
  }

  Future<void> _engelKaydet() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_engelAnahtari, _engelli.toList());
  }

  /// İlk mesajdan önce kurallar bir kez kabul edilir.
  Future<bool> _kurallar() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_kuralAnahtari) ?? false) return true;
    if (!mounted) return false;
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sohbet kuralları'),
        content: const Text(
          '• Küfür, hakaret ve nefret söylemi yasak.\n'
          '• Bağlantı, telefon numarası ve kişisel bilgi paylaşma.\n'
          '• Dolandırıcılık ve reklam yasak.\n\n'
          'Kurala uymayan oyuncu sohbetten engellenir. Rahatsız edici bir mesaja basılı tutarak şikayet edebilirsin.',
          style: TextStyle(color: soluk, height: 1.45),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kabul ediyorum')),
        ],
      ),
    );
    if (evet != true) return false;
    await p.setBool(_kuralAnahtari, true);
    return true;
  }

  Future<void> _gonder() async {
    final metin = _yazi.text.trim();
    if (metin.isEmpty || _gonderiliyor) return;
    if (uygunsuzMu(metin)) {
      bildir(context, 'Küfür, bağlantı ve telefon numarası yasak.', ikon: Icons.block_rounded, renk: kirmizi);
      return;
    }
    if (!await _kurallar() || !mounted) return;
    setState(() => _gonderiliyor = true);
    // Şirket adı sohbette görünsün diye önce sunucudaki şirket güncellenir.
    await Online.gonder(widget.o);
    final hata = await Online.mesajGonder(_oda, metin);
    if (!mounted) return;
    setState(() => _gonderiliyor = false);
    if (hata == null) {
      _yazi.clear();
    } else {
      bildir(context, hata, ikon: Icons.error_rounded, renk: kirmizi);
    }
  }

  void _secenekler(Mesaj m) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: zemin2,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text('${m.ad} • ${m.kod}', style: baslikStili)),
          ListTile(
            leading: const Icon(Icons.flag_rounded, color: turuncu),
            title: const Text('Mesajı şikayet et'),
            onTap: () async {
              Navigator.pop(c);
              try {
                await Online.sikayetEt(m.id);
                if (mounted) bildir(context, 'Şikayetin alındı. Teşekkürler.', ikon: Icons.flag_rounded, renk: turuncu);
              } catch (e) {
                if (mounted) bildir(context, 'Şikayet gönderilemedi.', ikon: Icons.error_rounded, renk: kirmizi);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.block_rounded, color: kirmizi),
            title: const Text('Bu oyuncuyu engelle'),
            onTap: () {
              Navigator.pop(c);
              setState(() => _engelli.add(m.kullaniciId));
              _engelKaydet();
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: const Text('Oyuncu ID\'sini kopyala'),
            onTap: () {
              Navigator.pop(c);
              Clipboard.setData(ClipboardData(text: m.kod));
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final il = ilBul(_il);
    return Scaffold(
      backgroundColor: zemin,
      body: Arkaplan(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(children: [
                IconButton(tooltip: 'Geri', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Canlı sohbet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    ValueListenableBuilder(valueListenable: Kimlik.kod, builder: (_, k, _) => Text('Senin ID: $k', style: bilgiStili)),
                  ]),
                ),
                if (_engelli.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      setState(() => _engelli = {});
                      _engelKaydet();
                    },
                    child: Text('Engelleri kaldır (${_engelli.length})'),
                  ),
              ]),
            ),
            if (!Online.girisYapildi)
              Expanded(child: _girisIste())
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Expanded(child: SecimCipi('🇹🇷 Türkiye', secili: _oda == 0, onTap: () => _odaSec(0))),
                  const SizedBox(width: 8),
                  Expanded(child: SecimCipi('📍 ${il.ad}', secili: _oda == _il, onTap: () => _odaSec(_il))),
                ]),
              ),
              Expanded(child: _liste()),
              _yazmaAlani(),
            ],
          ]),
        ),
      ),
    );
  }

  void _odaSec(int oda) => setState(() {
        _oda = oda;
        _baglan();
      });

  Widget _girisIste() => ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 40),
        const Center(child: Simge(Icons.forum_rounded, boyut: 72)),
        const SizedBox(height: 20),
        const Text('Sohbet için giriş yap', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Diğer patronlarla konuşmak için hesabınla giriş yapman gerekiyor. Böylece küfreden ve dolandıran engellenebiliyor.',
            textAlign: TextAlign.center, style: bilgiStili),
        const SizedBox(height: 24),
        const GirisButonlari(),
      ]);

  Widget _liste() => StreamBuilder<List<Mesaj>>(
        key: ValueKey(_oda),
        stream: _akis,
        builder: (context, a) {
          if (a.hasError) {
            return const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Sohbete bağlanılamadı.', style: bilgiStili)));
          }
          if (!a.hasData) return const Center(child: CircularProgressIndicator());
          final l = a.data!.where((m) => !m.gizli && !_engelli.contains(m.kullaniciId)).toList()..sort((x, y) => y.id.compareTo(x.id));
          if (l.isEmpty) return const Center(child: Text('Henüz mesaj yok. İlk selamı sen ver!', style: bilgiStili));
          return ListView.builder(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            itemCount: l.length,
            itemBuilder: (_, i) => MesajBalonu(l[i], onUzunBas: l[i].benim ? null : () => _secenekler(l[i])),
          );
        },
      );

  Widget _yazmaAlani() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _yazi,
              maxLength: 200,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _gonder(),
              decoration: const InputDecoration(hintText: 'Mesaj yaz…', counterText: ''),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: 'Gönder', onPressed: _gonderiliyor ? null : _gonder, icon: const Icon(Icons.send_rounded)),
        ]),
      );
}

class MesajBalonu extends StatelessWidget {
  final Mesaj m;
  final VoidCallback? onUzunBas;
  const MesajBalonu(this.m, {super.key, this.onUzunBas});

  @override
  Widget build(BuildContext context) {
    final saat = '${m.zaman.hour.toString().padLeft(2, '0')}:${m.zaman.minute.toString().padLeft(2, '0')}';
    final balon = Flexible(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: m.benim ? ana.withValues(alpha: 0.28) : kontur.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: m.benim ? ana.withValues(alpha: 0.5) : cizgi),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!m.benim) Text(m.ad, style: const TextStyle(color: altin, fontWeight: FontWeight.w800, fontSize: 12)),
          Text(m.metin, style: const TextStyle(fontSize: 14, height: 1.3)),
          const SizedBox(height: 2),
          Text(m.benim ? saat : '${m.kod} • $saat', style: const TextStyle(color: soluk, fontSize: 10)),
        ]),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GestureDetector(
        onLongPress: onUzunBas,
        child: Row(
          mainAxisAlignment: m.benim ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!m.benim) ...[Amblem(m.logo, boyut: 30), const SizedBox(width: 8)],
            if (m.benim) const SizedBox(width: 48),
            balon,
            if (!m.benim) const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}
