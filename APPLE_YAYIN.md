# App Store'a yayınlama

Kod tarafı hazır. Aşağıdakiler senin hesabınla yapılır.

## 1. Sohbeti açmak (5 dakika, hemen yapılabilir)

Supabase paneli → **SQL Editor** → `supabase/sohbet.sql` dosyasının tamamını yapıştır → **Run**.
Oyuncu ID'si, sohbet, şikayet ve hesap silme bununla çalışır.
Ardından aynı şekilde `supabase/sifirlama.sql` dosyasını da çalıştır (hesap sıfırlama).

Birini sohbetten engellemek için: `update public.profiles set banned = true where code = 'TC-XXXXXXXX';`

## 2. Apple Developer üyeliği (yıllık 99 USD)

1. https://developer.apple.com/programs → üye ol.
2. **Identifiers** → App ID: `com.ticaron.ticaron`. Özelliklerden **Sign in with Apple** açık olsun.
3. Supabase → **Authentication → Providers → Apple** → aç, **Client IDs** alanına `com.ticaron.ticaron` yaz.

## 3. App Store Connect

1. https://appstoreconnect.apple.com → **My Apps** → yeni uygulama (Ticaron, `com.ticaron.ticaron`).
3. Oyunda gerçek parayla satın alma yok; gelir yalnızca reklamdan gelir. In-App Purchase ürünü oluşturma, ücretsiz uygulama olarak yayınla.

## 4. Reklam (AdMob) — kimlikler koda eklendi

| Ne | Kimlik |
|---|---|
| iOS uygulaması | `ca-app-pub-1723084284646020~6781695335` |
| Geçiş reklamı | `ca-app-pub-1723084284646020/9671582558` |
| Ödüllü reklam | `ca-app-pub-1723084284646020/2201779937` |

- AdMob'da **Ödemeler** bilgilerini tamamla.
- Yeni reklam birimlerinde reklamın gelmeye başlaması birkaç saati, bazen birkaç günü bulabilir.
- TestFlight'ta denerken reklamlara **tıklama**; AdMob hesabı kapatılabilir. Telefonunu AdMob → **Ayarlar → Test cihazları** listesine ekle.
- Uygulama App Store'da yayınlanınca AdMob'da uygulamayı mağaza kaydına bağla.
- Android'i yayınlayacağın zaman AdMob'da ayrı bir Android uygulaması açman gerekir.

## 5. Derleme (Codemagic, Mac gerekmez)

iOS uygulaması Windows'ta derlenemez; Codemagic bulutta derleyip TestFlight'a yükler.
Önce 2. adım (Apple Developer üyeliği) ve App Store Connect'te uygulama kaydı (3. adım) bitmiş olmalı.

1. **Kod GitHub'da olmalı:** https://github.com/kutas13/Ticaron
2. **Apple API anahtarı:** App Store Connect → **Users and Access → Integrations → App Store Connect API** → **+**.
   İsim `Codemagic`, yetki **App Manager**. `.p8` dosyasını indir (yalnızca bir kez indirilebilir),
   **Key ID** ve **Issuer ID** değerlerini not al. Bu dosyayı kimseyle paylaşma, GitHub'a koyma.
3. https://codemagic.io → **Sign up with GitHub** → **Add application** → `Ticaron` deposunu seç → proje türü **Flutter**.
4. Codemagic → **Team settings → Team integrations → Developer Portal → Connect**:
   anahtarın adını tam olarak `ticaron_asc` yaz, Issuer ID, Key ID ve `.p8` dosyasını ver.
5. **Team settings → codemagic.yaml settings → Code signing identities**:
   - **iOS certificates → Generate certificate** → tür **Apple Distribution**, anahtar `ticaron_asc`.
   - https://developer.apple.com → **Profiles → +** → **App Store Connect** → App ID `com.ticaron.ticaron` → az önceki sertifika → oluştur.
   - Codemagic'e dön: **iOS provisioning profiles → Fetch profiles** → oluşturduğunu seç.
6. Uygulama sayfasında **Start new build** → dal `main`, iş akışı **Ticaron iOS (TestFlight)** → başlat.
7. Yaklaşık 15-25 dakika sonra uygulama App Store Connect → **TestFlight** altında görünür.
   iPhone'una **TestFlight** uygulamasını kurup oyunu dene.

Derleme hata verirse Codemagic'teki kırmızı adımın çıktısını kopyalayıp gönder.

## 6. İncelemeye göndermeden önce

- [ ] Gizlilik politikasını bir web adresinde yayınla ve App Store Connect'e o adresi gir (oyun içindeki "Gizlilik" metni taslak olarak kullanılabilir).
- [ ] **App Privacy** formunda e-posta, kullanıcı içeriği (sohbet), cihaz kimliği (reklam) ve (satın alma yok).
- [ ] Yaş derecelendirmesinde sohbet (kullanıcı içeriği) ve reklam olduğunu belirt.
- [ ] Ekran görüntüleri (6,9" iPhone) ve bir destek adresi ekle.
- [ ] Oyun girişsiz açılmıyor. Apple "girişe gerek olmayan özellikler için hesap zorunlu tutulmasın" diyerek reddedebilir (kural 5.1.1). Notta oyunun bulut kaydı, sıralama ve sohbet üzerine kurulu olduğunu yaz.
- [ ] İncelemeciye notta: sohbette küfür filtresi, şikayet, engelleme ve hesap silme olduğunu yaz.
- [ ] TestFlight ile gerçek telefonda dene: Apple girişi, satın alma (sandbox), reklamlar, sohbet.

## Bilinen eksik

Satın almalar telefonda teslim ediliyor, sunucuda doğrulanmıyor. Gelir büyürse makbuz doğrulaması bir Supabase Edge Function'a taşınmalı.
