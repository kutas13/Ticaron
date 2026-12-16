import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

import 'accounting_test.dart' show herSeyli;

void main() {
  test('parça parça çevrimdışı hesap, tek seferlik hesapla aynı sonucu verir', () async {
    Ses.etkin = false;
    final o = herSeyli()..sadeMod = true;
    final kayit = o.kaydet(DateTime(2026, 1, 1));
    final (a, _) = Oyun.yukle(kayit);
    final (b, _) = Oyun.yukle(kayit);
    final ra = a.cevrimdisi(const Duration(hours: 2));
    final rb = await b.cevrimdisiParcali(const Duration(hours: 2));
    // Her yükleme kendi rastgele sayılarıyla başlar; sonuçlar yakın olmalı.
    expect(rb.ciro, greaterThan(0));
    expect(rb.ciro, closeTo(ra.ciro, ra.ciro * 0.15));
    expect(rb.gun, ra.gun);
    expect(b.muhasebe.kasaBasi + b.muhasebe.defter.toplamNet, closeTo(b.para, 1e-3));
  });
}
