// Dükkanı kapatıp devretmek: paranın tamamı geri gelmez. Oyun sınıfının parçası.
part of 'game.dart';

/// Devirde dükkana yapılan yatırımın (açılış + büyütmeler) bu kadarı geri döner.
const devirOrani = 0.6;

/// Devirde raftaki malın maliyetinin bu kadarı geri döner.
const devirStokOrani = 0.5;

class DevirHesabi {
  final double bedel, stok, bina, tazminat, kira, maas;
  const DevirHesabi(this.bedel, this.stok, this.bina, this.tazminat, this.kira, this.maas);
  double get net => bedel + stok + bina - tazminat - kira - maas;
}

extension KapatOps on Oyun {
  /// Dükkan neden devredilemiyor; sorun yoksa null.
  String? devirSorunu(Sube s) {
    if (subeler.length <= 1) return 'Son dükkanını kapatamazsın.';
    if (s.frz != null) return 'Franchise dükkanı Franchise ekranından yönetilir.';
    return null;
  }

  DevirHesabi devirHesabi(Sube s) {
    // Oyunun başında hediye edilen ilk dükkanın açılış bedeli geri ödenmez.
    final yatirim = max(0.0, s.yatirim - (s.hediye ? temelSubeAcilis : 0));
    return DevirHesabi(
      (yatirim * devirOrani).roundToDouble(),
      (s.stok * s.birimMaliyet * devirStokOrani).roundToDouble(),
      s.mulk ? mulkSatisTutari(s) : 0,
      s.kadro.fold(0.0, (t, k) => t + tazminat(k)),
      kiraAyi == ay ? 0 : aylikKira(s),
      maasAyi == ay ? 0 : aylikMaas(s),
    );
  }

  bool subeDevret(Sube s) {
    final i = subeler.indexOf(s);
    if (i < 0 || devirSorunu(s) != null) return false;
    final h = devirHesabi(s);
    _nakit('yatirim', h.bedel + h.stok + h.bina);
    _nakit('personel', -(h.tazminat + h.maas));
    _nakit('kira', -h.kira);
    // Bu ayın gelir gideri şirket hesabında kalır.
    final a = s.buAy;
    merkez.last
      ..gelir += a.gelir
      ..smm += a.smm
      ..kira += a.kira + h.kira
      ..maas += a.maas + h.maas + h.tazminat
      ..fatura += a.fatura
      ..reklam += a.reklam;

    // Dükkanlar sıra numarasıyla anılan kayıtlar düzeltilir.
    sevkiyatlar.removeWhere((v) => v.hedefSube == i);
    for (final v in sevkiyatlar) {
      if (v.hedefSube != null && v.hedefSube! > i) v.hedefSube = v.hedefSube! - 1;
    }
    anlasmalar.removeWhere((x) => x.hedefTur == 's' && x.hedefNo == i);
    for (final x in anlasmalar) {
      if (x.hedefTur == 's' && x.hedefNo > i) x.hedefNo--;
    }
    olaylar.removeWhere((o) => o.sube == i);
    for (final o in olaylar) {
      if (o.sube != null && o.sube! > i) o.sube = o.sube! - 1;
    }

    subeler.removeAt(i);
    if (aktif > i || aktif >= subeler.length) aktif = max(0, aktif - 1);
    _haber('🏷️', '${s.ad} devredildi.');
    notifyListeners();
    return true;
  }
}
