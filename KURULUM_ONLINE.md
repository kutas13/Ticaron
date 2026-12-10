# Online sistemi açma

Kod hazır. Çalışması için senin adına açılması gereken hesaplar var; bunları yalnızca sen yapabilirsin.

## 1. Supabase (ücretsiz)

1. https://supabase.com adresinde hesap aç, **New project** ile `ticaron` projesini oluştur.
2. Soldan **SQL Editor** → `supabase/schema.sql` dosyasının tamamını yapıştır → **Run**.
3. **Project Settings → API Keys** sayfasından **Project URL** ve **Publishable key** değerlerini kopyala.
4. **Authentication → URL Configuration → Redirect URLs** listesine ekle:
   - `com.ticaron.ticaron://login-callback`
   - `http://localhost:8765`

## 2. Google ile giriş

1. https://console.cloud.google.com → yeni proje → **APIs & Services → Credentials**.
2. **Create credentials → OAuth client ID → Web application**.
3. *Authorized redirect URI* olarak Supabase'in **Authentication → Providers → Google** ekranında yazan adresi gir.
4. Google'ın verdiği Client ID ve Client Secret'ı Supabase'deki aynı ekrana yapıştır ve sağlayıcıyı aç.

## 3. Apple ile giriş

Apple Developer üyeliği gerekir (yıllık ücretli).

1. https://developer.apple.com → **Identifiers** → bir App ID (`com.ticaron.ticaron`) ve bir Services ID oluştur, **Sign in with Apple** özelliğini aç.
2. Bir **Key** oluştur.
3. Supabase **Authentication → Providers → Apple** ekranındaki adımları izleyip bilgileri gir.

## 4. Oyunu sunucuya bağlı derleme

```
flutter build web --dart-define=SUPABASE_URL=https://XXXX.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_XXXX
```

Publishable key uygulamanın içine konmak için tasarlanmıştır. **Secret key** değerini hiçbir yere yazma.

## Yayından önce yapılacak

Şirket değerini şu an telefon gönderiyor; hile yapılabilir. Sıralamada ödül dağıtmadan önce para hesapları sunucuya taşınmalı.
