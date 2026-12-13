import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ticaron/data.dart';
import 'package:ticaron/game.dart';
import 'package:ticaron/sound.dart';

void main() {
  setUp(() => Ses.acik = false);

  test('sade modda ham madde deponun %60\'ını geçmez; dolu depoda da üretim sürer', () {
    final o = Oyun.yeni('Deneme', 0, meslekBul('Bakkal'), ilBul(34), 'Yıldız Market', rastgele: Random(5))
      ..para = 5e9
      ..enYuksekDeger = 1e10
      ..sadeMod = true;
    final f = o.fabrikaKur(fabrikaTuruBul('tarim')!, ilBul(42))!;
    final r = f.aktifRecete;
    final girdi = r.girdi.keys.first;
    expect(o.fabrikaBosYer(f, girdi), lessThanOrEqualTo(f.kapasitePalet * fabrikaGirdiPayi * malPaletBasi(girdi) + 1));
    // Eski kayıt: depo tamamen ham maddeyle dolu.
    f.ekle(girdi, f.kapasitePalet * malPaletBasi(girdi), 400);
    expect(o.uretilebilirParti(f), greaterThan(0));
    expect(o.uretimEngeli(f), isNot(FabrikaDurumu.depoDolu));
    expect(o.fabrikaDepoyaCek(f), isNotNull, reason: 'henüz ürün yok');
    o.ilerle(f.turu.sure * 3);
    expect(f.adet(r.cikti), greaterThan(0));
  });
}
