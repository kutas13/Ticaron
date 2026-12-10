// Küfür filtresi. Sunucudaki supabase/sohbet.sql ile aynı kurallar:
// buradaki anında uyarır, sunucudaki asıl engeli koyar.

const _sadelestir = {
  'ç': 'c', 'ş': 's', 'ğ': 'g', 'ö': 'o', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u', //
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '@': 'a', r'$': 's',
};

final _baglanti = RegExp(r'(https?://|www\.|\.(com|net|org|xyz)\b)', caseSensitive: false);
final _telefon = RegExp(r'(\d[\s.-]?){10,}');

// Kelimenin başında geçmesi yeterli olanlar (ı/i farkı gözetilmez).
final _kokler = RegExp(r'(^| )(orospu|orosbu|orspu|siktir|yarak|amcik|aminak|pezevenk|kahpe|ibne|gavat|kaltak|yavsak|serefsiz|gerizekali|fuck|bitch)');
// ı/i ayrımı önemli olanlar ("sıkışık" küfür değildir).
final _ayrimli = RegExp(r'(^| )(sikey|siker|sikik|sikis|sikti|ananı|anani)');
// Yalnızca tek başına kelime olduğunda yasak olanlar.
final _kelimeler = RegExp(r'(^| )(am|amk|amq|aq|mk|oc|pic|picler|got|gotun|gotune|sik|sikim|sikin|salak|aptal|mal herif)(?= |$)');

/// Metin küfür, bağlantı ya da telefon numarası içeriyor mu.
bool uygunsuzMu(String metin) {
  if (_baglanti.hasMatch(metin) || _telefon.hasMatch(metin)) return true;
  var x = metin.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  x = x.split('').map((h) => _sadelestir[h] ?? h).join();
  x = x.replaceAll(RegExp('[^a-zı]+'), ' ').trim();
  // "s i k t i r" gibi harf harf yazılanları birleştir.
  final kelimeler = <String>[];
  var harfler = '';
  for (final k in x.split(' ')) {
    if (k.length == 1) {
      harfler += k;
    } else {
      if (harfler.isNotEmpty) kelimeler.add(harfler);
      harfler = '';
      kelimeler.add(k);
    }
  }
  if (harfler.isNotEmpty) kelimeler.add(harfler);
  // Uzatmaları kısalt: "siiiktir" -> "siktir".
  x = kelimeler.join(' ').replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  return _kokler.hasMatch(x.replaceAll('ı', 'i')) || _ayrimli.hasMatch(x) || _kelimeler.hasMatch(x);
}
