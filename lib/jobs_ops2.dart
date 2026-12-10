// Mesleklere özel oynanış (G04): kalan arketiplerin kuralları. Oyun sınıfının parçası.
part of 'game.dart';

extension MeslekMekanigi2 on Oyun {
  void _mkEtki2(Sube s) {}

  bool _mkTedarikGerekmez2(Sube s) => false;

  double _mkVarlik2(Sube s) => 0;

  void _mekanikGunu2(Sube s, MeslekDurumu d) {}

  void _mekanikAyi2(Sube s, MeslekDurumu d) {}
}
