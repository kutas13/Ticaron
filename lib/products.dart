// Her mesleğin rafında (menüsünde, hizmet listesinde) duran ürünler.
// Stok tek kalemdir; ürün seçimi yalnızca müşteri sayısını ve satış yazılarını etkiler.
import 'dart:math';

import 'data.dart';

class RafUrunu {
  final String ad, ikon;

  /// Piyasa fiyatı (TL, oyunun başındaki fiyatlarla).
  final double fiyat;

  /// En çok arandığı mevsim (0 kış, 1 ilkbahar, 2 yaz, 3 sonbahar); null: her mevsim aynı.
  final int? mevsim;
  const RafUrunu(this.ad, this.ikon, this.fiyat, [this.mevsim]);
}

const enAzRaf = 3;

/// Bir ürünün fiyatı piyasanın en az / en çok kaç katı olabilir.
const enDusukCarpan = 0.7;
const tavanCarpan = 1.5;

/// Fiyata göre müşterinin isteği (piyasa fiyatında 1). Pahalandıkça hızla düşer.
/// [hassasiyet] 1 standart; temel ihtiyaçta (<1) düşüş yavaş, lüks üründe (>1) hızlıdır.
double istek(double carpan, [double hassasiyet = 1]) {
  if (carpan <= 1) return 1 + (1 - carpan) * 1.2 * hassasiyet;
  final x = (carpan - 1) * hassasiyet;
  return max(0.06, pow(max(0.0, (0.6 - x) / 0.6), 1.5).toDouble());
}
const urunSayisi = 6;

/// Dükkan seviyesine göre raf sayısı: 3'ten başlar, her seviyede bir artar.
int rafSayisi(int seviye) => (enAzRaf + seviye - 1).clamp(enAzRaf, urunSayisi);

/// Sektöre göre "raf" yerine kullanılan söz: (başlık, tekil).
(String, String) rafSozu(Sektor s) => switch (s.ad) {
      'Perakende' => ('Raflar', 'raf'),
      'Yeme içme' => ('Menü', 'çeşit'),
      'Tarım ve hayvancılık' || 'Sanayi ve zanaat' || 'Enerji ve maden' => ('Ürünler', 'ürün'),
      _ => ('Hizmetler', 'hizmet'),
    };

final _onbellek = <String, List<RafUrunu>>{};

List<RafUrunu> urunleri(Meslek m) => _onbellek.putIfAbsent(m.ad, () {
      return [
        for (final u in _veri[m.ad]!.split(','))
          () {
            final p = u.split(':');
            return RafUrunu(p[0], p[1], double.parse(p[2]), p.length > 3 ? const {'K': 0, 'I': 1, 'Y': 2, 'S': 3}[p[3]] : null);
          }()
      ];
    });

// Biçim: ad:simge:fiyat[:mevsim]. İlk üçü her mevsim satılır (yeni dükkan bunlarla açılır).
const _veri = <String, String>{
  // Perakende
  'Bakkal': 'Ekmek:🍞:15,Süt:🥛:45,Çikolata:🍫:35,Deterjan:🧴:180,Dondurma:🍦:40:Y,Çay:🍵:160:K',
  'Manav': 'Domates:🍅:50,Patates:🥔:30,Muz:🍌:90,Elma:🍎:55:S,Karpuz:🍉:120:Y,Portakal:🍊:45:K',
  'Kırtasiye': 'Defter:📓:60,Kalem:🖊️:20,Silgi:🧽:15,Okul çantası:🎒:650:S,Boya seti:🖍️:180,Ajanda:📔:150:K',
  'Telefoncu': 'Kılıf:📱:200,Şarj aleti:🔌:350,Kulaklık:🎧:700,Ekran koruyucu:🛡️:150,Akıllı saat:⌚:3500,Telefon:📲:15000',
  'Butik': 'Tişört:👕:350,Pantolon:👖:750,Elbise:👗:1200,Mont:🧥:2200:K,Mayo:🩱:600:Y,Çanta:👜:900',
  'Ayakkabıcı': 'Spor ayakkabı:👟:1500,Klasik ayakkabı:👞:1800,Terlik:🩴:250,Bot:🥾:2400:K,Sandalet:👡:700:Y,Çorap:🧦:60',
  'Kuyumcu': 'Gümüş kolye:📿:900,Çeyrek altın:🪙:7000,Alyans:💍:12000,Küpe:💎:4500,Bilezik:⭕:28000,Saat:⌚:5500',
  'Çiçekçi': 'Gül:🌹:80,Saksı çiçeği:🪴:300,Buket:💐:600,Orkide:🌸:850:I,Çelenk:🏵️:1500,Kokina:🎄:250:K',
  'Petshop': 'Kedi maması:🐱:350,Köpek maması:🐶:450,Kedi kumu:📦:200,Oyuncak:🧶:120,Akvaryum balığı:🐠:90,Kuş kafesi:🐦:700',
  'Züccaciye': 'Bardak seti:🥛:250,Tabak:🍽️:180,Tencere:🍲:1100,Çaydanlık:🫖:700,Termos:🧊:450:K,Piknik seti:🧺:600:Y',
  // Yeme içme
  'Fırın': 'Ekmek:🍞:15,Simit:🥨:20,Poğaça:🥐:25,Börek:🥟:90,Pide:🫓:40:K,Kurabiye:🍪:120',
  'Dönerci': 'Tavuk döner:🌯:130,Et döner:🥙:220,Ayran:🥛:30,İskender:🍛:380,Patates:🍟:90,Soğuk içecek:🥤:50:Y',
  'Kafe': 'Çay:🍵:40,Türk kahvesi:☕:90,Tost:🥪:130,Pasta dilimi:🍰:150,Limonata:🍋:100:Y,Salep:🥣:110:K',
  'Pastane': 'Yaş pasta:🎂:650,Baklava:🍯:450,Kurabiye:🍪:150,Sütlaç:🍮:100,Dondurma:🍨:80:Y,Aşure:🥣:110:K',
  'Çiğ köfteci': 'Dürüm:🌯:90,Porsiyon:🥗:140,Ayran:🥛:25,Acılı ezme:🌶️:40,Şalgam:🧃:35:K,Soğuk içecek:🥤:45:Y',
  'Pideci': 'Kıymalı pide:🫓:200,Kaşarlı pide:🧀:180,Lahmacun:🍕:90,Ayran:🥛:30,Çorba:🍜:90:K,Soğuk içecek:🥤:50:Y',
  'Kebapçı': 'Adana kebap:🍢:320,Tavuk şiş:🍗:250,Lahmacun:🫓:90,Künefe:🍮:160,Mercimek çorbası:🍜:90:K,Şalgam:🧃:40',
  'Simitçi': 'Simit:🥨:20,Açma:🥐:25,Çay:🍵:25,Peynirli simit:🧀:50,Sahlep:🥣:70:K,Ayran:🥛:25:Y',
  'Dondurmacı': 'Külah:🍦:70,Kase:🍨:120,Waffle:🧇:180,Milkshake:🥤:130:Y,Sıcak helva:🍯:140:K,Meyve tabağı:🍓:150',
  'Kasap': 'Kıyma:🥩:550,Kuşbaşı:🍖:600,Tavuk:🍗:180,Sucuk:🌭:450:K,Köfte:🧆:420:Y,Pirzola:🥓:750',
  'Şarküteri': 'Beyaz peynir:🧀:300,Zeytin:🫒:220,Sucuk:🌭:420,Bal:🍯:450,Turşu:🥒:120:K,Hazır meze:🥗:180:Y',
  // Tarım ve hayvancılık
  'Çiftçi': 'Buğday:🌾:250,Patates:🥔:300,Soğan:🧅:220,Mısır:🌽:350:Y,Kabak:🎃:280:S,Çilek:🍓:600:I',
  'Arıcı': 'Süzme bal:🍯:450,Petek bal:🐝:600,Balmumu:🕯️:200,Polen:🌼:350:I,Propolis:💧:500:K,Arı sütü:🥛:800',
  'Süt üreticisi': 'Süt:🥛:250,Yoğurt:🥣:300,Peynir:🧀:550,Tereyağı:🧈:600,Ayran:🧃:180:Y,Kaymak:🍮:450',
  'Balıkçı': 'Levrek:🐟:350,Çipura:🐠:330,Midye:🦪:250,Hamsi:🐡:180:K,Karides:🦐:600:Y,Palamut:🎣:280:S',
  'Tavukçu': 'Yumurta:🥚:200,Bütün tavuk:🐔:220,But:🍗:200,Göğüs eti:🥩:260,Kanat:🔥:240:Y,Hindi:🦃:500:K',
  'Besici': 'Dana:🐄:900,Kuzu:🐑:700,Saman:🌾:150,Gübre:🪣:120,Kurbanlık:🐏:1200:Y,Yapağı:🧶:200:I',
  'Seracı': 'Domates:🍅:350,Salatalık:🥒:280,Biber:🌶️:320,Marul:🥬:200,Çilek:🍓:600:K,Fide:🌱:150:I',
  'Zeytinci': 'Siyah zeytin:🫒:350,Yeşil zeytin:🟢:300,Zeytinyağı:🛢️:900,Zeytin ezmesi:🥣:250,Sabun:🧼:150,Yeni hasat yağ:🍶:1100:S',
  'Çay üreticisi': 'Siyah çay:🫖:350,Yeşil çay:🍵:450,Yaş çay:🌿:200,Bitki çayı:🌼:380:K,Beyaz çay:🤍:900:I,Soğuk çay:🧋:250:Y',
  'Fındıkçı': 'Kabuklu fındık:🌰:400,İç fındık:🥜:700,Fındık ezmesi:🥣:500,Fındık yağı:🛢️:600,Kavrulmuş fındık:🔥:750:K,Taze fındık:🌿:350:Y',
  // Hizmet
  'Berber': 'Saç kesimi:💇‍♂️:300,Sakal tıraşı:🪒:150,Çocuk tıraşı:👦:200,Cilt bakımı:🧖:350,Saç boyama:🎨:500,Damat tıraşı:🤵:900:Y',
  'Kuaför': 'Saç kesimi:✂️:450,Fön:💨:250,Boya:🎨:1200,Manikür:💅:350,Gelin başı:👰:3500:Y,Keratin bakımı:🧴:1500:K',
  'Oto yıkama': 'Dış yıkama:🚿:250,İç temizlik:🧽:350,Detaylı yıkama:✨:900,Pasta cila:🪞:1800,Motor yıkama:⚙️:400,Kışlık bakım:❄️:600:K',
  'Terzi': 'Paça:📏:150,Fermuar:🤐:180,Daraltma:🧵:250,Elbise dikimi:👗:1800,Perde dikimi:🪟:700:I,Mont tamiri:🧥:350:K',
  'Kuru temizlemeci': 'Gömlek ütü:👔:80,Takım elbise:🤵:350,Elbise:👗:300,Halı yıkama:🧶:600:I,Yorgan:🛏️:400:Y,Mont:🧥:350:S',
  'Çilingir': 'Anahtar kopyalama:🔑:100,Kapı açma:🚪:600,Kilit değişimi:🔒:900,Oto anahtarı:🚗:1500,Kasa açma:🧰:2000,Çelik kapı:🛡️:6000',
  'Fotoğrafçı': 'Vesikalık:🪪:150,Baskı:🖼️:80,Aile çekimi:👨‍👩‍👧:1200,Ürün çekimi:📦:1500,Düğün çekimi:💒:8000:Y,Yılbaşı konsepti:🎄:900:K',
  'Temizlik şirketi': 'Ev temizliği:🏠:1500,Ofis temizliği:🏢:2500,Cam silme:🪟:600,Koltuk yıkama:🛋️:900,İnşaat sonrası:🧱:4000,Bahar temizliği:🌸:2000:I',
  'Düğün salonu': 'Nişan:💍:25000,Kına gecesi:🕯️:20000,Düğün:💒:60000,Sünnet düğünü:🎈:30000:Y,Mezuniyet balosu:🎓:35000:I,Yılbaşı gecesi:🎆:40000:K',
  'Spor salonu': 'Aylık üyelik:🏋️:900,Günlük giriş:🎟️:200,Özel antrenör:💪:700,Pilates:🧘:500,Yüzme:🏊:400:Y,Protein bar:🍫:90',
  // Sanayi ve zanaat
  'Marangoz': 'Raf:🪵:600,Sandalye:🪑:900,Masa:🛠️:2500,Dolap:🚪:6000,Mutfak:🍳:25000,Bahçe mobilyası:🌳:4000:Y',
  'Demirci': 'Menteşe:🔩:150,Korkuluk:🚧:2500,Demir kapı:🚪:6000,Pencere demiri:🪟:1800,Soba borusu:🔥:400:K,Mangal:🍖:900:Y',
  'Tekstil atölyesi': 'Tişört:👕:150,İş önlüğü:🥼:250,Nevresim:🛏️:700,Okul forması:🎒:400:S,Kazak:🧶:450:K,Plaj havlusu:🏖️:250:Y',
  'Camcı': 'Cam kesimi:🔲:300,Ayna:🪞:700,Pencere camı:🪟:900,Duşakabin:🚿:4500,Isıcam:🧊:1800:K,Cam balkon:🏢:15000:I',
  'Bakırcı': 'Cezve:☕:350,Tepsi:🍽️:700,Tencere:🍲:1500,Sürahi:🏺:900,Semaver:🫖:2800:K,Süs eşyası:✨:500',
  'Halıcı': 'Paspas:🟫:200,Kilim:🧿:1200,Salon halısı:🟥:4500,Yolluk:➖:700,El dokuma halı:🧶:15000,Halı tamiri:🪡:600',
  'Matbaacı': 'Kartvizit:🪪:300,Broşür:📄:900,Kitap baskı:📚:3000,Tabela:🪧:2500,Davetiye:💌:1500:Y,Takvim:📅:800:K',
  'Plastik atölyesi': 'Kova:🪣:100,Saklama kabı:🥡:150,Kasa:📦:200,Sandalye:🪑:350:Y,Boru parçası:🔧:250,Oyuncak:🧸:180',
  // Otomotiv ve ulaşım
  'Oto tamirci': 'Yağ değişimi:🛢️:1800,Fren bakımı:🛑:2500,Genel bakım:🔧:4500,Motor tamiri:⚙️:15000,Klima bakımı:❄️:1500:Y,Akü değişimi:🔋:3500:K',
  'Taksici': 'Kısa mesafe:🚕:200,Şehir içi:🏙️:400,Havaalanı:✈️:1200,Şehirler arası:🛣️:4000,Gelin arabası:💐:3000:Y,Gece seferi:🌙:500',
  'Kurye': 'Evrak:✉️:150,Paket:📦:200,Yemek teslimi:🍔:120,Acil teslimat:⚡:400,Çiçek teslimi:💐:200,Şehir dışı:🛣️:900',
  'Nakliyeci': 'Parça eşya:📦:2500,Ev taşıma:🏠:12000,Ofis taşıma:🏢:18000,Asansörlü taşıma:🏗️:5000,Depolama:🏬:3000,Tayin dönemi:🚚:15000:Y',
  'Lastikçi': 'Lastik tamiri:🛞:300,Balans:⚖️:400,Rot ayarı:📐:700,Yeni lastik:⚫:3500,Kış lastiği:❄️:4000:K,Lastik oteli:🏨:900:Y',
  'Kaportacı': 'Boya rötuş:🖌️:1500,Göçük düzeltme:🔨:2500,Tampon:🚘:3500,Far parlatma:💡:600,Komple boya:🎨:25000,Dolu hasarı:🌨️:5000:I',
  'Servisçi': 'Personel servisi:👷:3500,Havaalanı transferi:✈️:1500,Maç servisi:⚽:2000,Okul servisi:🎒:2500:S,Tur transferi:🚌:5000:Y,Düğün konvoyu:💒:4000',
  'Oto galerici': 'Ekspertiz:🔍:2500,Takas işlemi:🔁:8000,İkinci el araç:🚗:450000,Sıfır araç:✨:1200000,Motosiklet:🏍️:120000:Y,Arazi aracı:🚙:900000:K',
  'Rent a car': 'Günlük ekonomik:🚗:1500,Haftalık:📅:8000,Aylık:🗓️:25000,Lüks araç:🏎️:6000,Minibüs:🚐:3500:Y,Kar zinciri:⛓️:300:K',
  // İnşaat ve emlak
  'Boyacı': 'Tek oda:🖌️:3000,Komple daire:🏠:15000,Kapı boyama:🚪:1200,Dekoratif boya:🎨:7000,Dış cephe:🏢:40000:Y,Rutubet yalıtımı:💧:6000:K',
  'Elektrikçi': 'Priz tamiri:🔌:400,Avize montajı:💡:600,Sigorta panosu:⚡:2500,Komple tesisat:🧰:25000,Klima hattı:❄️:1500:Y,Isıtıcı montajı:🔥:900:K',
  'Emlakçı': 'Kiralama:🔑:20000,Ekspertiz:🔍:4000,Arsa satışı:🌳:60000,Daire satışı:🏡:90000,Yazlık kiralama:🏖️:15000:Y,Öğrenci evi:🎓:15000:S',
  'Tesisatçı': 'Musluk tamiri:🚰:500,Tıkanıklık:🪠:900,Klozet montajı:🚽:1500,Su kaçağı:💧:2500,Kombi bakımı:🔥:1200:K,Güneş enerjisi:☀️:15000:Y',
  'Mimar': 'Danışmanlık:💬:3000,İç tasarım:🛋️:35000,Proje çizimi:📐:60000,3B görsel:🖥️:8000,Tadilat takibi:🔨:25000,Bahçe tasarımı:🌳:15000:I',
  'Nalbur': 'Vida:🔩:60,Boya:🪣:900,Matkap:🛠️:2500,Çimento:🧱:250,Bahçe hortumu:🚿:400:Y,Soba:🔥:3500:K',
  'Fayans ustası': 'Derz yenileme:🪥:1500,Mutfak arası:🍳:5000,Banyo:🛁:18000,Salon zemin:🟫:25000,Teras:☀️:12000:Y,Merdiven:🪜:8000',
  // Teknoloji
  'Bilgisayar tamircisi': 'Format:💾:500,Temizlik:🧹:400,Parça değişimi:🔧:1800,Ekran değişimi:🖥️:3500,Veri kurtarma:🗄️:4000,Bilgisayar toplama:🧩:2500',
  'Yazılımcı': 'Web sitesi:🌐:15000,Bakım:🔧:3000,Mobil uygulama:📱:80000,E-ticaret:🛒:40000,Otomasyon:🤖:25000,Danışmanlık:💬:5000',
  'İnternet kafe': 'Saatlik:🖥️:50,Oyun bileti:🎮:120,Tost:🥪:90,Gazlı içecek:🥤:45,Turnuva:🏆:200,Çıktı:🖨️:10',
  'Grafik tasarımcı': 'Logo:🎨:3500,Afiş:🪧:1200,Sosyal medya:📱:5000,Katalog:📖:8000,Ambalaj:📦:6000,Seçim afişi:🗳️:4000:I',
  'Oyun stüdyosu': 'Oyun içi satış:💎:150,Premium sürüm:⭐:300,Reklam geliri:📺:2500,Sipariş oyun:🕹️:90000,Lisans:📜:20000,Yılbaşı paketi:🎄:250:K',
  'Kamera kurulumcusu': 'Tek kamera:📹:1500,4’lü set:🎥:6500,Alarm:🚨:3500,Görüntülü diyafon:🚪:4000,Bakım:🔧:800,Yazlık ev güvenliği:🏖️:5000:Y',
  // Sağlık
  'Eczane': 'Ağrı kesici:💊:120,Vitamin:🍊:350,Bebek bezi:👶:450,Cilt kremi:🧴:500,Güneş kremi:☀️:600:Y,Grip ilacı:🤧:220:K',
  'Diş kliniği': 'Muayene:🔍:800,Dolgu:🦷:2500,Diş temizliği:🪥:1800,Kanal tedavisi:🩺:5000,İmplant:🔩:25000,Beyazlatma:✨:6000',
  'Optik': 'Gözlük camı:👓:1500,Çerçeve:🕶️:2000,Lens:👁️:700,Lens solüsyonu:💧:250,Güneş gözlüğü:😎:2200:Y,Kayak gözlüğü:🎿:1800:K',
  'Veteriner': 'Muayene:🩺:700,Aşı:💉:900,Mama:🦴:600,Kısırlaştırma:✂️:4000,Pire damlası:🐜:500:Y,Tıraş ve bakım:🛁:800',
  'Diyetisyen': 'İlk görüşme:💬:1500,Kontrol:⚖️:800,Aylık program:🥗:4000,Online takip:📱:2000,Yaza hazırlık:🏖️:5000:I,Vücut analizi:📊:600',
  'Laboratuvar': 'Kan tahlili:🩸:600,İdrar tahlili:🧪:300,Hormon testi:🔬:1200,Check-up:📋:4000,Alerji testi:🤧:2500:I,Genetik test:🧬:9000',
  // Turizm
  'Pansiyon': 'Tek oda:🛏️:1500,Çift oda:🛌:2500,Kahvaltı:🍳:350,Aile odası:👨‍👩‍👧:3800,Tekne turu:⛵:900:Y,Şömineli oda:🔥:3000:K',
  'Tur rehberi': 'Şehir turu:🏛️:900,Müze turu:🖼️:700,Günlük tur:🚌:1800,Özel rehber:🧭:4000,Yayla turu:⛰️:2500:Y,Kayak turu:🎿:3500:K',
  'Seyahat acentesi': 'Otobüs bileti:🚌:900,Uçak bileti:✈️:2500,Yurt içi tur:🗺️:8000,Yurt dışı tur:🌍:35000,Deniz tatili:🏖️:20000:Y,Kayak tatili:⛷️:18000:K',
  'Kamp alanı': 'Çadır yeri:⛺:600,Karavan yeri:🚐:1200,Odun:🪵:150,Kahvaltı:🍳:300,Kano:🛶:500:Y,Isıtıcı kiralama:🔥:250:K',
  'Hediyelik eşyacı': 'Magnet:🧲:80,Anahtarlık:🔑:100,Kupa:☕:250,Nazar boncuğu:🧿:150,Plaj çantası:👜:400:Y,Yılbaşı süsü:🎄:200:K',
  // Eğitim
  'Özel ders': 'Matematik:➗:700,İngilizce:🔤:700,Fen:🧪:650,Müzik:🎵:800,Sınav kampı:📝:1500:I,Yaz tekrarı:☀️:600:Y',
  'Kreş': 'Tam gün:🧸:1200,Yarım gün:🕛:750,Yemek:🍲:200,Oyun grubu:🎨:400,Yaz okulu:☀️:1000:Y,Servis:🚌:300',
  'Sürücü kursu': 'Teori dersi:📘:600,Direksiyon dersi:🚗:900,Sınav hazırlık:📝:500,Motosiklet:🏍️:800:Y,Ehliyet paketi:🪪:18000,İleri sürüş:🏁:2500:K',
  'Dil kursu': 'İngilizce:🇬🇧:900,Almanca:🇩🇪:1000,Konuşma kulübü:💬:400,Sınav hazırlık:📝:1500,Yaz kampı:🏕️:3000:Y,Çocuk sınıfı:🧒:800',
  'Etüt merkezi': 'Günlük etüt:📚:500,Deneme sınavı:📝:250,Birebir ders:👩‍🏫:900,Koçluk:🎯:700,Yarıyıl kampı:❄️:2000:K,Yaz programı:☀️:1500:Y',
  // Finans
  'Döviz bürosu': 'Dolar:💵:1500,Euro:💶:1500,Altın bozma:🪙:2500,Sterlin:💷:1800,Havale:🏦:500,Tatil dövizi:🏖️:2000:Y',
  'Sigortacı': 'Trafik sigortası:🚗:6000,Konut sigortası:🏠:2500,Sağlık sigortası:🩺:15000,Kasko:🛡️:18000,Seyahat sigortası:✈️:700:Y,DASK:🌍:900',
  'Muhasebe ofisi': 'Defter tutma:📒:3000,Beyanname:🧾:2000,Şirket kuruluşu:🏢:9000,Bordro:👥:1500,Danışmanlık:💬:2500,Yıl sonu kapanış:📅:6000:K',
  // Medya ve eğlence
  'Oyun salonu': 'Jeton:🪙:30,Bilardo:🎱:200,Konsol saati:🎮:150,Langırt:⚽:80,Gazoz:🥤:40,Doğum günü:🎂:2500',
  'Halı saha': 'Saatlik maç:⚽:1400,Forma kiralama:👕:100,Su:💧:15,Çay:🍵:25,Turnuva:🏆:3000:Y,Futbol okulu:🧒:900:Y',
  'Sinema': 'Bilet:🎟️:200,Mısır:🍿:150,İçecek:🥤:80,3D film:🕶️:250,VIP koltuk:🛋️:400,Çocuk filmi:🧸:150:K',
  'Organizasyoncu': 'Doğum günü:🎂:6000,Açılış:🎀:12000,Nişan:💍:20000,Kurumsal etkinlik:🏢:50000,Kır düğünü:🌿:60000:Y,Yılbaşı partisi:🎆:30000:K',
  'Reklam ajansı': 'Sosyal medya:📱:12000,Afiş kampanyası:🪧:8000,Tanıtım filmi:🎬:45000,Radyo spotu:📻:9000,Fuar standı:🎪:30000:I,Yılbaşı kampanyası:🎄:20000:K',
  // Enerji ve maden
  'Tüpçü': 'Mutfak tüpü:🔥:900,Küçük tüp:🧯:500,Su damacanası:💧:120,Hortum seti:🔧:200,Soba tüpü:♨️:1100:K,Piknik tüpü:🧺:350:Y',
  'Güneş paneli kurulumu': 'Panel bakımı:🧽:1500,Bağ evi seti:🏡:35000,Çatı sistemi:☀️:120000,Akü:🔋:18000,Tarımsal sulama:🚜:90000:Y,Su ısıtıcı:🚿:15000',
  'Taş ocağı': 'Mıcır:🪨:2500,Kum:⏳:2000,Kesme taş:🧱:6000,Mermer blok:⬜:15000,Yol dolgusu:🛣️:3500:Y,Peyzaj taşı:🌳:4500:I',
  'Akaryakıt istasyonu': 'Benzin:⛽:2500,Motorin:🛢️:3000,LPG:🔥:1200,Market:🏪:250,Oto yıkama:🚿:300,Antifriz:❄️:500:K',
};
