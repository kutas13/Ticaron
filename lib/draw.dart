// Çizim yardımcıları.
import 'package:flutter/material.dart';

void yazi(Canvas c, String s, Offset merkez, double boyut,
    {Color renk = Colors.white, FontWeight kalinlik = FontWeight.w900, double? enFazla}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontFamily: 'Jakarta', fontSize: boyut, color: renk, fontWeight: kalinlik, height: 1.1)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: enFazla ?? double.infinity);
  tp.paint(c, merkez - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}

Color koyu(Color r, double t) => Color.lerp(r, Colors.black, t)!;
Color acik(Color r, double t) => Color.lerp(r, Colors.white, t)!;
