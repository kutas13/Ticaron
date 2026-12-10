-- Ticaron G09: oyuncular arası ticaret pazarı.
-- KARŞI TARAF = SUNUCUDAKİ GERÇEK OYUNCULAR. Sahte ilan / sahte oyuncu / yapay zekâ satıcı YOKTUR;
-- tablolar yalnızca oyuncuların kendi açtığı ilanları, tekliflerini ve işlemlerini tutar.
--
-- KURULUM SIRASI (Supabase panelinde SQL Editor, her dosya bir kez Run):
--   1) schema.sql   2) sohbet.sql   3) sifirlama.sql   4) pazar.sql   5) ticaret.sql (bu dosya)
-- Tekrar çalıştırmak zararsızdır (create if not exists / create or replace / on conflict / drop ... if exists).
-- sohbet.sql'deki profiles tablosu ve uygunsuz_mu() fonksiyonu, schema.sql'deki companies tablosu gerekir.
--
-- KONTROL SORGULARI (kurulumdan sonra ayrı ayrı çalıştır):
--   select count(*) from public.ticaret_mal;                    -- 52
--   select count(*) from public.ticaret_il;                     -- 81
--   select relname, relrowsecurity from pg_class where relname like 'ticaret_%' and relkind = 'r';  -- hepsi true
--   select has_table_privilege('authenticated', 'public.ticaret_hesap', 'select');                 -- false
--   select has_table_privilege('authenticated', 'public.ticaret_ilan', 'insert');                  -- false
--   select proname from pg_proc where proname in ('ilan_ac','ilan_iptal','satin_al','ilan_doldur','teklif_ver',
--     'teklif_karsi','teklif_kabul','teklif_reddet','teslim_al','degerlendir','ticaret_yatir','ticaret_cek',
--     'ticaret_onayla','ticaret_durum','ticaret_pazar','sozlesme_oner','sozlesme_yanit','sozlesme_iptal',
--     'ticaret_profili');                                         -- 19 satır
--   select public.tic_nakliye_ucret('un', 400, 42, 34);          -- Konya → İstanbul 400 çuval un nakliyesi (TL)
-- Uygulamadan deneme: giriş yapınca Lojistik > "Ticaret pazarı" kartı (depo/fabrika + 3 Mn değerle açılır)
-- "sunucu kurulumu gerekli" yerine pazarı gösterir.
--
-- TASARIM (sunucu otoritesi):
--   Oyunun parası ve stoğu oyuncunun cihazındaki kayıtta durur. Bu yüzden ticaret, sunucuda tutulan bir
--   "ticaret hesabı" (oyun içi sanal TL bakiyesi) ve "ticaret stoğu" (il bazında emanet mal) üzerinden yapılır:
--   * Oyuncu ticaret hesabına para/mal YATIRIR (ticaret_yatir) ve ÇEKER (ticaret_cek). Her hareket deftere
--     (ticaret_defter) çift taraflı yazılır: borçlu hesap ← alacaklı hesap.
--   * Satış ilanı açılınca mal stoktan ilana, alış ilanı açılınca para bakiyeden ilana EMANETE alınır;
--     teklif verenin parası/malı da teklifte emanettedir. İşlem anında iki taraf da sunucuda kilitlenip
--     (select ... for update) doğrulanır; mal ve para yalnızca bir yerden diğerine taşınır, yoktan oluşmaz.
--   * Satılan mal "yolda"dır (ticaret_islem.durum = 'yolda'); nakliye süresi il koordinatlarından hesaplanır
--     (1 oyun günü = 60 sn). Süre dolunca alıcının o ildeki ticaret stoğuna girer.
--   * Bozulabilir mal (raf ömrü) emanette soğuk depoda (ömür x1,6), yolda soğuk zincirli araçla (soğuk ürün,
--     nakliye %25 pahalı) ya da normal araçla erir: miktar x exp(-gün / ömür).
--   * Her yazma RPC'si bir idempotency anahtarı alır (ticaret_anahtar, birincil anahtar user_id+anahtar):
--     aynı anahtar ikinci kez gelirse işlem YAPILMAZ, ilk sonuç döner.
-- SINIRLAR (hile ve para aktarmaya karşı):
--   * Yatırma beyanına güvenilir ama sınırlıdır: günlük yatırma (para + mal piyasa değeri) en çok
--     max(1 mn, şirket değeri x %10) (yeni hesapta 300 bin); hesapta tutulabilecek toplam varlık en çok
--     max(5 mn, şirket değeri x %50). Şirket değeri companies.value (istemci gönderir; G15/G19'da sunucuya taşınacak).
--   * Günlük işlem hacmi (alış + satış) en çok max(2 mn, şirket değeri x %25) (yeni hesapta 500 bin).
--   * Fiyat bandı: referans fiyatın (son 30 gün işlemlerinin medyanı, 5 işlemden azsa oyunun taban fiyatı; taban x0,3
--     ile x6 arasına kıstırılır) %50'si ile 2,5 katı arası; yeni hesapta (3 günden genç) %75 - 1,5 kat.
--   * Kendine satış yok, eksi bakiye/stok yok (check kısıtları + kontroller), satıcıdan %1 pazar komisyonu.
--   * En çok 20 açık ilan, 10 bekleyen teklif, 10 bekleyen sözleşme önerisi. Sohbetten engelli (banned) oyuncu ticaret yapamaz.
-- GÜVEN SINIRI (sunucunun doğrulayamadığı, açıkça kabul edilen kısım):
--   * Oyunun kasası ve deposu cihazdaki kayıttadır. ticaret_yatir'da "şu kadar para/mal yatırıyorum" beyanı
--     istemciden gelir; sunucu yalnızca tutarı yukarıdaki günlük/toplam sınırlarla kırpar. Hileli bir istemci
--     sınır kadar yoktan para/mal yatırabilir; ama bu kendi kaydını değiştirmekten fazlasını sağlamaz.
--   * companies.value (şirket değeri) istemciden gelir; sınırlar buna bağlıdır. Tam doğrulama G15/G19'da Edge Function.
--   * Bir cihaz eski bir kaydı geri yüklerse, o kayıttan sonra yatırdığı para cihazda yeniden görünebilir
--     (sunucu cihaz kaydını bilmez). Çekmede bu olmaz: aynı anahtar "onaylandı" döner, ikinci kez eklenmez.
--   * Sunucu İÇİNDE (oyuncular arası) para/mal yoktan oluşmaz: her hareket bir hesaptan diğerine taşınır,
--     check kısıtları eksiye izin vermez, defter çift taraflıdır. Başka oyuncuya değer aktarımı fiyat bandı,
--     günlük hacim, yeni hesap ve kendine satış engelleriyle sınırlanır.

-- ------------------------------------------------------------------
-- Başvuru tabloları: ticarete açık mallar ve il koordinatları (oyunun lib/factory.dart, lib/data.dart verisi).
-- taban: oyunun başındaki toptan birim fiyat (KDV hariç); palet: bir palete sığan birim;
-- omur: raf ömrü (oyun günü, 0 bozulmaz); soguk: soğuk zincir ister.
-- ------------------------------------------------------------------
create table if not exists public.ticaret_mal (
  mal text primary key,
  taban numeric(14,2) not null check (taban > 0),
  palet numeric not null check (palet > 0),
  omur int not null default 0 check (omur >= 0),
  soguk boolean not null default false
);
alter table public.ticaret_mal enable row level security;
revoke all on public.ticaret_mal from anon, authenticated;

insert into public.ticaret_mal (mal, taban, palet, omur, soguk) values
  ('Bakkal:0', 31.09, 500.0, 3, false),
  ('Bakkal:1', 31.09, 500.0, 5, true),
  ('Bakkal:2', 31.09, 500.0, 120, false),
  ('Bakkal:4', 31.09, 500.0, 45, true),
  ('Besici:0', 190.59, 40.0, 0, false),
  ('Besici:1', 190.59, 40.0, 0, false),
  ('Bilgisayar tamircisi:5', 641.67, 200.0, 0, false),
  ('Butik:0', 31.09, 500.0, 0, false),
  ('Butik:1', 31.09, 500.0, 0, false),
  ('Dönerci:2', 58.91, 600.0, 7, true),
  ('Dönerci:5', 58.91, 600.0, 90, false),
  ('Fırın:0', 58.91, 600.0, 3, false),
  ('Fırın:1', 58.91, 600.0, 3, false),
  ('Fırın:5', 58.91, 600.0, 10, false),
  ('Kafe:4', 58.91, 600.0, 3, true),
  ('Lastikçi:3', 937.5, 40.0, 0, false),
  ('Marangoz:1', 412.5, 60.0, 0, false),
  ('Marangoz:2', 412.5, 60.0, 0, false),
  ('Marangoz:3', 412.5, 60.0, 0, false),
  ('Nalbur:1', 2500.0, 15.0, 0, false),
  ('Nalbur:3', 2500.0, 15.0, 0, false),
  ('Oto galerici:3', 937.5, 40.0, 0, false),
  ('Oto galerici:4', 937.5, 40.0, 0, false),
  ('Plastik atölyesi:3', 412.5, 60.0, 0, false),
  ('Simitçi:0', 58.91, 600.0, 3, false),
  ('Süt üreticisi:0', 190.59, 40.0, 5, true),
  ('Süt üreticisi:1', 190.59, 40.0, 10, true),
  ('Süt üreticisi:2', 190.59, 40.0, 45, true),
  ('Süt üreticisi:3', 190.59, 40.0, 45, true),
  ('Tekstil atölyesi:0', 412.5, 60.0, 0, false),
  ('Tekstil atölyesi:2', 412.5, 60.0, 0, false),
  ('Telefoncu:1', 31.09, 500.0, 0, false),
  ('Telefoncu:2', 31.09, 500.0, 0, false),
  ('Telefoncu:5', 31.09, 500.0, 0, false),
  ('ambalaj', 200.0, 100.0, 0, false),
  ('celik', 9000.0, 2.0, 0, false),
  ('cip', 2500.0, 50.0, 0, false),
  ('kereste', 1800.0, 12.0, 0, false),
  ('kum', 150.0, 60.0, 0, false),
  ('pamuk', 600.0, 20.0, 0, false),
  ('pancar', 120.0, 40.0, 0, false),
  ('plastik', 350.0, 40.0, 0, false),
  ('seker', 520.0, 40.0, 0, false),
  ('tohum', 150.0, 40.0, 0, false),
  ('un', 420.0, 40.0, 0, false),
  ('yem', 260.0, 40.0, 0, false),
  ('Çay üreticisi:0', 190.59, 40.0, 0, false),
  ('Çay üreticisi:5', 190.59, 40.0, 30, false),
  ('Çiftçi:0', 190.59, 40.0, 0, false),
  ('Çiftçi:1', 190.59, 40.0, 40, false),
  ('Çiftçi:3', 190.59, 40.0, 10, false),
  ('Şarküteri:0', 58.91, 600.0, 30, true)

on conflict (mal) do update set taban = excluded.taban, palet = excluded.palet, omur = excluded.omur, soguk = excluded.soguk;

create table if not exists public.ticaret_il (
  plaka int primary key check (plaka between 1 and 81),
  enlem double precision not null,
  boylam double precision not null
);
alter table public.ticaret_il enable row level security;
revoke all on public.ticaret_il from anon, authenticated;

insert into public.ticaret_il (plaka, enlem, boylam) values
  (1, 37.0, 35.3),
  (2, 37.8, 38.3),
  (3, 38.8, 30.5),
  (4, 39.7, 43.1),
  (5, 40.7, 35.8),
  (6, 39.9, 32.9),
  (7, 36.9, 30.7),
  (8, 41.2, 41.8),
  (9, 37.8, 27.8),
  (10, 39.6, 27.9),
  (11, 40.1, 30.0),
  (12, 38.9, 40.5),
  (13, 38.4, 42.1),
  (14, 40.7, 31.6),
  (15, 37.7, 30.3),
  (16, 40.2, 29.1),
  (17, 40.15, 26.4),
  (18, 40.6, 33.6),
  (19, 40.55, 34.95),
  (20, 37.8, 29.1),
  (21, 37.9, 40.2),
  (22, 41.7, 26.6),
  (23, 38.7, 39.2),
  (24, 39.75, 39.5),
  (25, 39.9, 41.3),
  (26, 39.75, 30.5),
  (27, 37.05, 37.4),
  (28, 40.9, 38.4),
  (29, 40.45, 39.5),
  (30, 37.6, 43.75),
  (31, 36.2, 36.15),
  (32, 37.75, 30.95),
  (33, 36.8, 34.6),
  (34, 41.05, 28.95),
  (35, 38.4, 27.15),
  (36, 40.6, 43.1),
  (37, 41.4, 33.8),
  (38, 38.7, 35.5),
  (39, 41.75, 27.2),
  (40, 39.15, 34.15),
  (41, 40.8, 29.9),
  (42, 37.9, 32.5),
  (43, 39.4, 29.9),
  (44, 38.35, 38.3),
  (45, 38.6, 27.45),
  (46, 37.6, 36.9),
  (47, 37.3, 40.75),
  (48, 37.2, 28.35),
  (49, 38.75, 41.5),
  (50, 38.6, 34.7),
  (51, 37.95, 34.7),
  (52, 40.95, 37.9),
  (53, 41.0, 40.5),
  (54, 40.75, 30.4),
  (55, 41.3, 36.35),
  (56, 37.9, 41.95),
  (57, 41.9, 35.15),
  (58, 39.75, 37.0),
  (59, 41.0, 27.5),
  (60, 40.3, 36.55),
  (61, 40.95, 39.7),
  (62, 39.1, 39.5),
  (63, 37.15, 38.8),
  (64, 38.7, 29.4),
  (65, 38.5, 43.4),
  (66, 39.8, 34.8),
  (67, 41.45, 31.8),
  (68, 38.4, 34.0),
  (69, 40.25, 40.2),
  (70, 37.2, 33.2),
  (71, 39.85, 33.5),
  (72, 37.9, 41.15),
  (73, 37.5, 42.45),
  (74, 41.65, 32.35),
  (75, 41.1, 42.7),
  (76, 39.9, 44.0),
  (77, 40.65, 29.25),
  (78, 41.2, 32.6),
  (79, 36.7, 37.1),
  (80, 37.1, 36.25),
  (81, 40.85, 31.15)

on conflict (plaka) do update set enlem = excluded.enlem, boylam = excluded.boylam;

-- ------------------------------------------------------------------
-- Oyuncu tabloları. RLS açık, politika yok, yetki geri alındı: istemci doğrudan okuyamaz/yazamaz;
-- her şey aşağıdaki security definer fonksiyonlarla olur.
-- ------------------------------------------------------------------

-- Ticaret hesabı: oyun içi sanal TL bakiyesi, günlük sayaçlar, herkese açık itibar (puan, işlem sayısı).
create table if not exists public.ticaret_hesap (
  user_id uuid primary key references auth.users on delete cascade,
  bakiye numeric(18,2) not null default 0 check (bakiye >= 0),
  gun date not null default current_date,
  gunluk_yatirma numeric(18,2) not null default 0 check (gunluk_yatirma >= 0),
  gunluk_hacim numeric(18,2) not null default 0 check (gunluk_hacim >= 0),
  puan_toplam int not null default 0 check (puan_toplam >= 0),
  puan_sayisi int not null default 0 check (puan_sayisi >= 0),
  islem_sayisi int not null default 0 check (islem_sayisi >= 0),
  created_at timestamptz not null default now()
);

-- Ticaret stoğu: oyuncunun bir ildeki emanet malı (kalite 0 ekonomik, 1 standart, 2 premium).
create table if not exists public.ticaret_stok (
  user_id uuid not null references auth.users on delete cascade,
  mal text not null references public.ticaret_mal,
  kalite smallint not null check (kalite between 0 and 2),
  il int not null check (il between 1 and 81),
  miktar numeric(18,3) not null check (miktar >= 0),
  guncellendi timestamptz not null default now(),
  primary key (user_id, mal, kalite, il)
);

-- İlan: 'sat' (mal emanette, kalan) ya da 'al' (para emanette, emanet_para).
create table if not exists public.ticaret_ilan (
  id bigserial primary key,
  user_id uuid not null,
  tur text not null check (tur in ('sat', 'al')),
  mal text not null references public.ticaret_mal,
  kalite smallint not null check (kalite between 0 and 2),
  il int not null check (il between 1 and 81),
  miktar numeric(18,3) not null check (miktar > 0),
  kalan numeric(18,3) not null check (kalan >= 0),
  fiyat numeric(14,2) not null check (fiyat > 0),
  en_az numeric(18,3) not null check (en_az > 0),
  emanet_para numeric(18,2) not null default 0 check (emanet_para >= 0),
  aciklama text not null default '' check (char_length(aciklama) <= 140),
  durum text not null default 'acik' check (durum in ('acik', 'doldu', 'iptal', 'suresi_doldu')),
  bitis timestamptz not null,
  created_at timestamptz not null default now(),
  guncellendi timestamptz not null default now()
);
create index if not exists ticaret_ilan_pazar on public.ticaret_ilan (durum, mal, il);
create index if not exists ticaret_ilan_sahip on public.ticaret_ilan (user_id, durum);

-- Teklif / pazarlık: veren tarafın parası (alıcıysa) ya da malı (satıcıysa) emanettedir.
create table if not exists public.ticaret_teklif (
  id bigserial primary key,
  ilan_id bigint not null references public.ticaret_ilan on delete cascade,
  veren uuid not null,
  miktar numeric(18,3) not null check (miktar > 0),
  fiyat numeric(14,2) not null check (fiyat > 0),
  il int not null check (il between 1 and 81),
  emanet_para numeric(18,2) not null default 0 check (emanet_para >= 0),
  emanet_mal numeric(18,3) not null default 0 check (emanet_mal >= 0),
  karsi_fiyat numeric(14,2) check (karsi_fiyat > 0),
  mesaj text not null default '' check (char_length(mesaj) <= 200),
  karsi_mesaj text not null default '' check (char_length(karsi_mesaj) <= 200),
  durum text not null default 'bekliyor' check (durum in ('bekliyor', 'karsi', 'kabul', 'red', 'geri', 'dustu')),
  created_at timestamptz not null default now(),
  guncellendi timestamptz not null default now()
);
create index if not exists ticaret_teklif_ilan on public.ticaret_teklif (ilan_id, durum);
create index if not exists ticaret_teklif_veren on public.ticaret_teklif (veren, durum);

-- Düzenli tedarik anlaşması / ticari sözleşme (toplam_teslim = 1 ise tek seferlik sözleşme).
create table if not exists public.ticaret_sozlesme (
  id bigserial primary key,
  oneren uuid not null,
  satici uuid not null,
  alici uuid not null check (alici <> satici),
  mal text not null references public.ticaret_mal,
  kalite smallint not null check (kalite between 0 and 2),
  miktar numeric(18,3) not null check (miktar > 0),
  fiyat numeric(14,2) not null check (fiyat > 0),
  periyot_gun int not null check (periyot_gun between 1 and 30),
  toplam_teslim int not null check (toplam_teslim between 1 and 60),
  yapilan int not null default 0 check (yapilan >= 0),
  kacan_satici int not null default 0,
  kacan_alici int not null default 0,
  erteleme int not null default 0,
  satici_il int not null check (satici_il between 1 and 81),
  alici_il int not null check (alici_il between 1 and 81),
  teminat numeric(18,2) not null check (teminat >= 0),
  teminat_satici numeric(18,2) not null default 0 check (teminat_satici >= 0),
  teminat_alici numeric(18,2) not null default 0 check (teminat_alici >= 0),
  mesaj text not null default '' check (char_length(mesaj) <= 200),
  durum text not null default 'teklif' check (durum in ('teklif', 'aktif', 'bitti', 'red', 'iptal', 'feshedildi')),
  sonraki timestamptz,
  son_olay text not null default '',
  created_at timestamptz not null default now(),
  guncellendi timestamptz not null default now()
);
create index if not exists ticaret_sozlesme_satici on public.ticaret_sozlesme (satici, durum);
create index if not exists ticaret_sozlesme_alici on public.ticaret_sozlesme (alici, durum);

-- Gerçekleşen işlem (ticaret geçmişi ve yoldaki mal).
create table if not exists public.ticaret_islem (
  id bigserial primary key,
  ilan_id bigint,
  teklif_id bigint,
  sozlesme_id bigint,
  satici uuid not null,
  alici uuid not null check (alici <> satici),
  mal text not null references public.ticaret_mal,
  kalite smallint not null check (kalite between 0 and 2),
  miktar numeric(18,3) not null check (miktar > 0),
  teslim_miktar numeric(18,3) not null check (teslim_miktar >= 0),
  fiyat numeric(14,2) not null check (fiyat > 0),
  tutar numeric(18,2) not null check (tutar >= 0),
  komisyon numeric(18,2) not null check (komisyon >= 0),
  nakliye numeric(18,2) not null check (nakliye >= 0),
  nakliye_odeyen text not null check (nakliye_odeyen in ('alici', 'satici')),
  cikis_il int not null,
  varis_il int not null,
  teslim_zamani timestamptz not null,
  durum text not null default 'yolda' check (durum in ('yolda', 'teslim')),
  created_at timestamptz not null default now()
);
create index if not exists ticaret_islem_satici on public.ticaret_islem (satici, id desc);
create index if not exists ticaret_islem_alici on public.ticaret_islem (alici, id desc);
create index if not exists ticaret_islem_yolda on public.ticaret_islem (alici, durum, teslim_zamani);
create index if not exists ticaret_islem_mal on public.ticaret_islem (mal, created_at desc);

-- Değerlendirme: yalnızca gerçek (gelmiş) bir işlemin tarafları, işlem başına bir kez.
create table if not exists public.ticaret_degerlendirme (
  id bigserial primary key,
  islem_id bigint not null references public.ticaret_islem on delete cascade,
  veren uuid not null,
  alan uuid not null,
  puan smallint not null check (puan between 1 and 5),
  yorum text not null default '' check (char_length(yorum) <= 200),
  created_at timestamptz not null default now(),
  unique (islem_id, veren)
);
create index if not exists ticaret_degerlendirme_alan on public.ticaret_degerlendirme (alan, id desc);

-- Defter (ledger): her para/mal hareketi çift taraflı. borclu = giren hesap, alacakli = çıkan hesap.
-- Hesap adları: oyun:<uid> (cihazdaki oyun kasası/deposu), hesap:<uid>, stok:<uid>, ilan:<id>, teklif:<id>,
-- sozlesme:<id>, yol:<islem>, nakliye, komisyon, bozulma.
create table if not exists public.ticaret_defter (
  id bigserial primary key,
  zaman timestamptz not null default now(),
  tur text not null,
  borclu text not null,
  alacakli text not null,
  birim text not null,
  miktar numeric(18,3) not null check (miktar >= 0),
  ref text not null default ''
);
create index if not exists ticaret_defter_borclu on public.ticaret_defter (borclu, id desc);
create index if not exists ticaret_defter_alacakli on public.ticaret_defter (alacakli, id desc);

-- Idempotency: aynı oyuncunun aynı anahtarı ikinci kez işlem yaptırmaz; ilk sonuç saklanır.
-- onay: istemci sonucu (para/mal çekme) cihazına işlediğini bildirdi.
create table if not exists public.ticaret_anahtar (
  user_id uuid not null references auth.users on delete cascade,
  anahtar text not null,
  islem text not null,
  sonuc jsonb,
  onay boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (user_id, anahtar)
);

do $$
declare t text;
begin
  foreach t in array array['ticaret_hesap','ticaret_stok','ticaret_ilan','ticaret_teklif','ticaret_sozlesme',
                           'ticaret_islem','ticaret_degerlendirme','ticaret_defter','ticaret_anahtar'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
revoke all on sequence public.ticaret_ilan_id_seq, public.ticaret_teklif_id_seq, public.ticaret_sozlesme_id_seq,
  public.ticaret_islem_id_seq, public.ticaret_degerlendirme_id_seq, public.ticaret_defter_id_seq from anon, authenticated;

-- ------------------------------------------------------------------
-- Yardımcılar (istemci çağıramaz; en altta yetkileri geri alınır).
-- ------------------------------------------------------------------

-- Kalitenin fiyat çarpanı (lib/stock.dart kaliteMaliyetCarpani).
create or replace function public.tic_kalite_carpani(k int)
returns numeric language sql immutable as $$
  select case k when 0 then 0.74 when 2 then 1.36 else 1.0 end::numeric
$$;

-- İki il arası karayolu km (lib/economy.dart mesafe ile aynı: büyük daire x 1,3; aynı il 15 km).
create or replace function public.tic_mesafe(a int, b int)
returns numeric language plpgsql stable set search_path = public as $$
declare
  x record;
  y record;
  dlat double precision;
  dlon double precision;
  h double precision;
begin
  if a = b then return 15; end if;
  select enlem, boylam into x from ticaret_il where plaka = a;
  select enlem, boylam into y from ticaret_il where plaka = b;
  if x is null or y is null then raise exception 'tic:il_gecersiz'; end if;
  dlat := radians(y.enlem - x.enlem);
  dlon := radians(y.boylam - x.boylam);
  h := power(sin(dlat / 2), 2) + cos(radians(x.enlem)) * cos(radians(y.enlem)) * power(sin(dlon / 2), 2);
  return round((2 * 6371.0 * asin(sqrt(h)) * 1.3)::numeric);
end $$;

-- Nakliye (lib/economy.dart nakliyeHesapla, taban fiyatlarla): en ucuz tır (33 palet) / kamyonet (8 palet)
-- karışımı; soğuk zincir isteyen mal frigorifik araçla %25 pahalı. Süre: 12 saat hazırlık + km/65 saat.
create or replace function public.tic_nakliye(p_mal text, p_miktar numeric, a int, b int, out ucret numeric, out saat numeric)
language plpgsql stable set search_path = public as $$
declare
  m record;
  km numeric;
  palet numeric;
  tir int;
  kalan numeric;
  k int;
  kamyonet int := 0;
begin
  select * into m from ticaret_mal where mal = p_mal;
  if not found then raise exception 'tic:mal_gecersiz'; end if;
  km := tic_mesafe(a, b);
  palet := p_miktar / m.palet;
  if palet <= 0 then
    ucret := 0; saat := 0; return;
  end if;
  tir := floor(palet / 33);
  kalan := palet - tir * 33;
  if kalan > 0.001 then
    k := ceil(kalan / 8);
    if k * (900 + km * 22) <= 3000 + km * 42 then kamyonet := k; else tir := tir + 1; end if;
  end if;
  ucret := round((tir * (3000 + km * 42) + kamyonet * (900 + km * 22)) * (case when m.soguk then 1.25 else 1 end));
  saat := 12 + km / 65;
end $$;

-- Kontrol sorgusu için kısa yol.
create or replace function public.tic_nakliye_ucret(p_mal text, p_miktar numeric, a int, b int)
returns numeric language sql stable set search_path = public as $$
  select (public.tic_nakliye(p_mal, p_miktar, a, b)).ucret
$$;

-- Bozulma: miktar x exp(-gün / (ömür x çarpan)). Emanet soğuk depo 1,6; soğuk zincirli araç 1,6; normal araç 1.
create or replace function public.tic_bozul(p_miktar numeric, p_mal text, p_sn numeric, p_carpan numeric)
returns numeric language plpgsql stable set search_path = public as $$
declare
  o int;
begin
  select omur into o from ticaret_mal where mal = p_mal;
  if o is null or o = 0 or p_sn <= 0 or p_miktar <= 0 then return p_miktar; end if;
  return round(p_miktar * exp(-(p_sn / 60.0) / (o * p_carpan)), 3);
end $$;

-- Defter kaydı.
create or replace function public.tic_defter(p_tur text, p_borclu text, p_alacakli text, p_birim text, p_miktar numeric, p_ref text)
returns void language sql set search_path = public as $$
  insert into ticaret_defter (tur, borclu, alacakli, birim, miktar, ref)
  select p_tur, p_borclu, p_alacakli, p_birim, p_miktar, coalesce(p_ref, '') where p_miktar > 0
$$;

-- Giriş, engel ve hesap satırı.
create or replace function public.tic_kim()
returns uuid language plpgsql stable set search_path = public as $$
declare
  kim uuid := auth.uid();
begin
  if kim is null then raise exception 'tic:giris_yok'; end if;
  if exists (select 1 from profiles where user_id = kim and banned) then raise exception 'tic:engelli'; end if;
  return kim;
end $$;

create or replace function public.tic_hesap_ac(kim uuid)
returns void language sql set search_path = public as $$
  insert into ticaret_hesap (user_id) values (kim) on conflict (user_id) do nothing
$$;

-- Hesap satırlarını kimlik sırasıyla kilitler (kilitlenme/deadlock önlemi) ve günlük sayaçları sıfırlar.
create or replace function public.tic_kilitle(a uuid, b uuid default null)
returns void language plpgsql set search_path = public as $$
begin
  perform tic_hesap_ac(a);
  if b is not null then perform tic_hesap_ac(b); end if;
  perform 1 from ticaret_hesap where user_id in (a, b) order by user_id for update;
  update ticaret_hesap set gun = current_date, gunluk_yatirma = 0, gunluk_hacim = 0
   where user_id in (a, b) and gun <> current_date;
end $$;

-- Şirket değeri (sıralamadaki değer). Şirketi olmayan ticaret yapamaz.
create or replace function public.tic_deger(kim uuid)
returns numeric language plpgsql stable set search_path = public as $$
declare
  v numeric;
begin
  select value into v from companies where user_id = kim;
  if v is null then raise exception 'tic:sirket_yok'; end if;
  return v;
end $$;

-- Yeni hesap: profil ya da ticaret hesabı 3 günden genç.
create or replace function public.tic_yeni(kim uuid)
returns boolean language sql stable set search_path = public as $$
  select coalesce((select created_at from ticaret_hesap where user_id = kim), now()) > now() - interval '3 days'
     and coalesce((select created_at from profiles where user_id = kim), now()) > now() - interval '3 days'
$$;

create or replace function public.tic_yatirma_siniri(deger numeric, yeni boolean)
returns numeric language sql immutable as $$
  select case when yeni then 300000 else greatest(1000000, deger * 0.10) end::numeric
$$;
create or replace function public.tic_tutma_siniri(deger numeric)
returns numeric language sql immutable as $$
  select greatest(5000000, deger * 0.5)::numeric
$$;
create or replace function public.tic_hacim_siniri(deger numeric, yeni boolean)
returns numeric language sql immutable as $$
  select case when yeni then 500000 else greatest(2000000, deger * 0.25) end::numeric
$$;

-- Fiyat bandı: referans (son 30 gün işlem medyanı kalite düzeltmeli, en az 5 işlem; yoksa taban) x kalite.
create or replace function public.tic_bant(p_mal text, p_kalite int, p_yeni boolean, out ref numeric, out alt numeric, out ust numeric)
language plpgsql stable set search_path = public as $$
declare
  t numeric;
  med numeric;
  n int;
begin
  select taban into t from ticaret_mal where mal = p_mal;
  if t is null then raise exception 'tic:mal_gecersiz'; end if;
  select percentile_cont(0.5) within group (order by (i.fiyat / tic_kalite_carpani(i.kalite))), count(*)
    into med, n
    from ticaret_islem i
   where i.mal = p_mal and i.created_at > now() - interval '30 days';
  ref := case when n >= 5 then greatest(t * 0.3, least(t * 6, med)) else t end;
  ref := round(ref * tic_kalite_carpani(p_kalite), 2);
  alt := round(ref * (case when p_yeni then 0.75 else 0.5 end), 2);
  ust := round(ref * (case when p_yeni then 1.5 else 2.5 end), 2);
end $$;

create or replace function public.tic_fiyat_kontrol(p_mal text, p_kalite int, p_fiyat numeric, p_yeni boolean)
returns void language plpgsql stable set search_path = public as $$
declare
  b record;
begin
  b := tic_bant(p_mal, p_kalite, p_yeni);
  if p_fiyat < b.alt or p_fiyat > b.ust then raise exception 'tic:fiyat_bandi'; end if;
end $$;

-- Girdi doğrulama.
create or replace function public.tic_dogrula(p_mal text, p_kalite int, p_il int, p_miktar numeric)
returns void language plpgsql stable set search_path = public as $$
begin
  if p_mal is null or not exists (select 1 from ticaret_mal where mal = p_mal) then raise exception 'tic:mal_gecersiz'; end if;
  if p_kalite is null or p_kalite not between 0 and 2 then raise exception 'tic:kalite_gecersiz'; end if;
  if p_il is null or p_il not between 1 and 81 then raise exception 'tic:il_gecersiz'; end if;
  if p_miktar is null or p_miktar <= 0 or p_miktar > 10000000 then raise exception 'tic:miktar_gecersiz'; end if;
end $$;

create or replace function public.tic_metin(p text, uzunluk int)
returns text language plpgsql stable set search_path = public as $$
declare
  x text := btrim(coalesce(p, ''));
begin
  if char_length(x) > uzunluk then raise exception 'tic:metin_uzun'; end if;
  if x <> '' and uygunsuz_mu(x) then raise exception 'tic:uygunsuz'; end if;
  return x;
end $$;

-- Idempotency: yeni anahtarsa ayırır ve null döner; aynı anahtar daha önce işlendiyse ilk sonucu döner.
-- İşlem hata verirse transaction geri alınır ve anahtar boşa çıkar (yeniden denenebilir).
create or replace function public.tic_anahtar(kim uuid, p_anahtar text, p_islem text)
returns jsonb language plpgsql set search_path = public as $$
declare
  r record;
begin
  if p_anahtar is null or p_anahtar !~ '^[A-Za-z0-9_.:-]{8,64}$' then raise exception 'tic:anahtar_gecersiz'; end if;
  insert into ticaret_anahtar (user_id, anahtar, islem) values (kim, p_anahtar, p_islem) on conflict do nothing;
  if found then return null; end if;
  select * into r from ticaret_anahtar where user_id = kim and anahtar = p_anahtar;
  if r.islem <> p_islem then raise exception 'tic:anahtar_cakisma'; end if;
  return coalesce(r.sonuc, '{}'::jsonb) || jsonb_build_object('tekrar', true, 'onaylandi', r.onay);
end $$;

create or replace function public.tic_anahtar_yaz(kim uuid, p_anahtar text, p_sonuc jsonb)
returns jsonb language sql set search_path = public as $$
  update ticaret_anahtar set sonuc = p_sonuc where user_id = kim and anahtar = p_anahtar;
  select p_sonuc;
$$;

-- Emanet stoğa mal ekler (önce bekleyen bozulmayı uygular); yeni miktarı döner.
create or replace function public.tic_stok_ekle(kim uuid, p_mal text, p_kalite int, p_il int, p_miktar numeric)
returns numeric language plpgsql set search_path = public as $$
declare
  s record;
  simdi numeric;
  yeni numeric;
begin
  insert into ticaret_stok (user_id, mal, kalite, il, miktar) values (kim, p_mal, p_kalite, p_il, 0) on conflict do nothing;
  select * into s from ticaret_stok where user_id = kim and mal = p_mal and kalite = p_kalite and il = p_il for update;
  simdi := tic_bozul(s.miktar, p_mal, extract(epoch from now() - s.guncellendi), 1.6);
  perform tic_defter('bozulma', 'bozulma', 'stok:' || kim, 'mal:' || p_mal || ':' || p_kalite, s.miktar - simdi, '');
  yeni := round(simdi + greatest(0, p_miktar), 3);
  update ticaret_stok set miktar = yeni, guncellendi = now()
   where user_id = kim and mal = p_mal and kalite = p_kalite and il = p_il;
  return yeni;
end $$;

-- Emanet stoktan mal alır; yetmezse hata. Kalan miktarı döner.
create or replace function public.tic_stok_al(kim uuid, p_mal text, p_kalite int, p_il int, p_miktar numeric)
returns numeric language plpgsql set search_path = public as $$
declare
  simdi numeric;
  kalan numeric;
begin
  simdi := tic_stok_ekle(kim, p_mal, p_kalite, p_il, 0);
  if p_miktar <= 0 or simdi + 0.0005 < p_miktar then raise exception 'tic:stok_yetersiz'; end if;
  kalan := greatest(0, round(simdi - p_miktar, 3));
  if kalan < 0.001 then
    delete from ticaret_stok where user_id = kim and mal = p_mal and kalite = p_kalite and il = p_il;
    kalan := 0;
  else
    update ticaret_stok set miktar = kalan where user_id = kim and mal = p_mal and kalite = p_kalite and il = p_il;
  end if;
  return kalan;
end $$;

-- Oyuncunun sunucudaki toplam varlığı (taban fiyatla): bakiye + emanet para + emanet/yoldaki mal.
create or replace function public.tic_varlik(kim uuid)
returns numeric language sql stable set search_path = public as $$
  select coalesce((select bakiye from ticaret_hesap where user_id = kim), 0)
       + coalesce((select sum(emanet_para) from ticaret_ilan where user_id = kim and durum = 'acik'), 0)
       + coalesce((select sum(emanet_para) from ticaret_teklif where veren = kim and durum in ('bekliyor', 'karsi')), 0)
       + coalesce((select sum(case when satici = kim then teminat_satici else teminat_alici end)
                     from ticaret_sozlesme where kim in (satici, alici) and durum in ('teklif', 'aktif')), 0)
       + coalesce((select sum(s.miktar * m.taban * tic_kalite_carpani(s.kalite)) from ticaret_stok s join ticaret_mal m using (mal)
                    where s.user_id = kim), 0)
       + coalesce((select sum(i.kalan * m.taban * tic_kalite_carpani(i.kalite)) from ticaret_ilan i join ticaret_mal m using (mal)
                    where i.user_id = kim and i.durum = 'acik' and i.tur = 'sat'), 0)
       + coalesce((select sum(t.emanet_mal * m.taban * tic_kalite_carpani(i.kalite)) from ticaret_teklif t
                     join ticaret_ilan i on i.id = t.ilan_id join ticaret_mal m on m.mal = i.mal
                    where t.veren = kim and t.durum in ('bekliyor', 'karsi')), 0)
       + coalesce((select sum(x.teslim_miktar * m.taban * tic_kalite_carpani(x.kalite)) from ticaret_islem x join ticaret_mal m using (mal)
                    where x.alici = kim and x.durum = 'yolda'), 0)
$$;

-- Satış ilanının emanetteki bozulabilir malını şimdiye getirir (ilan kilitliyken çağrılır).
create or replace function public.tic_ilan_tazele(p_id bigint)
returns void language plpgsql set search_path = public as $$
declare
  i record;
  yeni numeric;
begin
  select * into i from ticaret_ilan where id = p_id;
  if i.tur <> 'sat' or i.durum <> 'acik' then return; end if;
  yeni := tic_bozul(i.kalan, i.mal, extract(epoch from now() - i.guncellendi), 1.6);
  perform tic_defter('bozulma', 'bozulma', 'ilan:' || p_id, 'mal:' || i.mal || ':' || i.kalite, i.kalan - yeni, '');
  update ticaret_ilan set kalan = yeni, guncellendi = now() where id = p_id;
end $$;

-- ÇEKİRDEK: bir alım-satımı gerçekleştirir. Çağıran, alıcının parasını (kaynak hesaptan) ve satıcının malını
-- (emanetten) ÖNCEDEN düşmüş ve iki hesabı tic_kilitle ile kilitlemiş olmalıdır. Burada: fiyat bandı, günlük
-- hacim sınırları, satıcıya ödeme (komisyon ve gerekiyorsa nakliye düşülür), yoldaki mal kaydı ve defter.
create or replace function public.tic_yurut(p_ilan bigint, p_teklif bigint, p_sozlesme bigint, p_satici uuid, p_alici uuid,
  p_mal text, p_kalite int, p_miktar numeric, p_fiyat numeric, p_cikis int, p_varis int, p_odeyen text, p_kaynak text)
returns bigint language plpgsql set search_path = public as $$
declare
  kim uuid := auth.uid();
  yeni boolean;
  n record;
  m record;
  tutar numeric;
  kom numeric;
  net numeric;
  sn numeric;
  varan numeric;
  hs record;
  ha record;
  id_ bigint;
begin
  if p_satici = p_alici then raise exception 'tic:kendine_satis'; end if;
  if p_miktar <= 0 then raise exception 'tic:miktar_gecersiz'; end if;
  yeni := tic_yeni(p_satici) or tic_yeni(p_alici);
  perform tic_fiyat_kontrol(p_mal, p_kalite, p_fiyat, yeni);
  select * into m from ticaret_mal where mal = p_mal;
  n := tic_nakliye(p_mal, p_miktar, p_cikis, p_varis);
  tutar := round(p_miktar * p_fiyat, 2);
  kom := round(tutar * 0.01, 2);
  net := tutar - kom - (case when p_odeyen = 'satici' then n.ucret else 0 end);
  if net < 0 then raise exception 'tic:nakliye_karsilanamaz'; end if;

  select * into hs from ticaret_hesap where user_id = p_satici;
  select * into ha from ticaret_hesap where user_id = p_alici;
  if hs.gunluk_hacim + tutar > tic_hacim_siniri(tic_deger(p_satici), tic_yeni(p_satici)) then
    raise exception '%', case when kim = p_satici then 'tic:gunluk_islem_siniri' else 'tic:karsi_taraf_siniri' end;
  end if;
  if ha.gunluk_hacim + tutar > tic_hacim_siniri(tic_deger(p_alici), tic_yeni(p_alici)) then
    raise exception '%', case when kim = p_alici then 'tic:gunluk_islem_siniri' else 'tic:karsi_taraf_siniri' end;
  end if;

  update ticaret_hesap set gunluk_hacim = gunluk_hacim + tutar, islem_sayisi = islem_sayisi + 1 where user_id in (p_satici, p_alici);
  update ticaret_hesap set bakiye = bakiye + net where user_id = p_satici;

  -- Yolculuk: 1 oyun günü = 60 sn. Soğuk ürün frigorifikte (ömür x1,6), diğer bozulabilir mal normal araçta.
  sn := n.saat / 24 * 60;
  varan := tic_bozul(p_miktar, p_mal, sn, case when m.soguk then 1.6 else 1 end);
  insert into ticaret_islem (ilan_id, teklif_id, sozlesme_id, satici, alici, mal, kalite, miktar, teslim_miktar, fiyat, tutar,
                             komisyon, nakliye, nakliye_odeyen, cikis_il, varis_il, teslim_zamani)
  values (p_ilan, p_teklif, p_sozlesme, p_satici, p_alici, p_mal, p_kalite, p_miktar, varan, p_fiyat, tutar,
          kom, n.ucret, p_odeyen, p_cikis, p_varis, now() + make_interval(secs => sn::double precision))
  returning id into id_;

  perform tic_defter('satis', 'hesap:' || p_satici, p_kaynak, 'TL', tutar, 'islem:' || id_);
  perform tic_defter('komisyon', 'komisyon', 'hesap:' || p_satici, 'TL', kom, 'islem:' || id_);
  perform tic_defter('nakliye', 'nakliye', case when p_odeyen = 'satici' then 'hesap:' || p_satici else p_kaynak end, 'TL', n.ucret, 'islem:' || id_);
  perform tic_defter('sevk', 'yol:' || id_, 'satici:' || p_satici, 'mal:' || p_mal || ':' || p_kalite, p_miktar, 'islem:' || id_);
  perform tic_defter('bozulma', 'bozulma', 'yol:' || id_, 'mal:' || p_mal || ':' || p_kalite, p_miktar - varan, 'islem:' || id_);
  return id_;
end $$;

-- Teklifin emanetini verene iade eder (verenin hesabı kilitli olmalı).
create or replace function public.tic_teklif_iade(p_id bigint, p_durum text)
returns void language plpgsql set search_path = public as $$
declare
  t record;
  i record;
  mal_ numeric;
begin
  select * into t from ticaret_teklif where id = p_id;
  select * into i from ticaret_ilan where id = t.ilan_id;
  if t.emanet_para > 0 then
    update ticaret_hesap set bakiye = bakiye + t.emanet_para where user_id = t.veren;
    perform tic_defter('iade', 'hesap:' || t.veren, 'teklif:' || p_id, 'TL', t.emanet_para, '');
  end if;
  if t.emanet_mal > 0 then
    mal_ := tic_bozul(t.emanet_mal, i.mal, extract(epoch from now() - t.guncellendi), 1.6);
    perform tic_stok_ekle(t.veren, i.mal, i.kalite, t.il, mal_);
    perform tic_defter('iade', 'stok:' || t.veren, 'teklif:' || p_id, 'mal:' || i.mal || ':' || i.kalite, mal_, '');
  end if;
  update ticaret_teklif set emanet_para = 0, emanet_mal = 0, durum = p_durum, guncellendi = now() where id = p_id;
end $$;

-- İlanı kapatır (ilan kilitliyken): kalan emanet sahibine döner, bekleyen teklifler düşer ve iade edilir.
create or replace function public.tic_ilan_kapat(p_id bigint, p_durum text)
returns void language plpgsql set search_path = public as $$
declare
  i record;
  t record;
begin
  perform tic_ilan_tazele(p_id);
  select * into i from ticaret_ilan where id = p_id;
  if i.durum <> 'acik' then return; end if;
  -- Bütün ilgili hesaplar kimlik sırasıyla kilitlenir.
  perform tic_hesap_ac(i.user_id);
  perform 1 from ticaret_hesap
   where user_id = i.user_id
      or user_id in (select veren from ticaret_teklif where ilan_id = p_id and durum in ('bekliyor', 'karsi'))
   order by user_id for update;
  if i.tur = 'sat' and i.kalan > 0 then
    perform tic_stok_ekle(i.user_id, i.mal, i.kalite, i.il, i.kalan);
    perform tic_defter('iade', 'stok:' || i.user_id, 'ilan:' || p_id, 'mal:' || i.mal || ':' || i.kalite, i.kalan, '');
  end if;
  if i.emanet_para > 0 then
    update ticaret_hesap set bakiye = bakiye + i.emanet_para where user_id = i.user_id;
    perform tic_defter('iade', 'hesap:' || i.user_id, 'ilan:' || p_id, 'TL', i.emanet_para, '');
  end if;
  update ticaret_ilan set durum = p_durum, emanet_para = 0, guncellendi = now() where id = p_id;
  for t in select id from ticaret_teklif where ilan_id = p_id and durum in ('bekliyor', 'karsi') order by id for update loop
    perform tic_teklif_iade(t.id, 'dustu');
  end loop;
end $$;

-- Süresi gelen sevkiyatları alıcının o ildeki emanet stoğuna koyar.
create or replace function public.tic_teslimler(kim uuid)
returns int language plpgsql set search_path = public as $$
declare
  r record;
  mal_ numeric;
  sayi int := 0;
begin
  for r in select * from ticaret_islem
            where alici = kim and durum = 'yolda' and teslim_zamani <= now()
            order by id for update skip locked loop
    mal_ := tic_bozul(r.teslim_miktar, r.mal, extract(epoch from now() - r.teslim_zamani), 1.6);
    perform tic_stok_ekle(kim, r.mal, r.kalite, r.varis_il, mal_);
    perform tic_defter('teslim', 'stok:' || kim, 'yol:' || r.id, 'mal:' || r.mal || ':' || r.kalite, mal_, 'islem:' || r.id);
    update ticaret_islem set durum = 'teslim' where id = r.id;
    sayi := sayi + 1;
  end loop;
  return sayi;
end $$;

-- Sözleşmenin vadesi gelen teslimlerini işler (en çok 20). Satıcının o ildeki emanet stoğundan mal, alıcının
-- bakiyesinden bedel + nakliye çekilir. Yetmeyen taraf "kaçırdı" sayılır: teminatının yarısı karşı tarafa geçer,
-- ikinci kaçırmada sözleşme feshedilir. Günlük sınır gibi geçici engelde teslim ertelenir (3 ertelemede biter).
create or replace function public.tic_sozlesme_isle(p_id bigint)
returns void language plpgsql set search_path = public as $$
declare
  s record;
  n record;
  tutar numeric;
  var_ numeric;
  ha record;
  ceza numeric;
  dongu int := 0;
  kusurlu text;
  olay text := '';
begin
  select * into s from ticaret_sozlesme where id = p_id for update;
  if s is null or s.durum <> 'aktif' then return; end if;
  perform tic_kilitle(s.satici, s.alici);
  while s.durum = 'aktif' and s.sonraki <= now() and dongu < 20 loop
    dongu := dongu + 1;
    kusurlu := null;
    n := tic_nakliye(s.mal, s.miktar, s.satici_il, s.alici_il);
    tutar := round(s.miktar * s.fiyat, 2);
    var_ := tic_stok_ekle(s.satici, s.mal, s.kalite, s.satici_il, 0);
    select * into ha from ticaret_hesap where user_id = s.alici;
    if var_ + 0.0005 < s.miktar then
      kusurlu := 'satici';
    elsif ha.bakiye < tutar + n.ucret then
      kusurlu := 'alici';
    else
      begin
        perform tic_stok_al(s.satici, s.mal, s.kalite, s.satici_il, s.miktar);
        update ticaret_hesap set bakiye = bakiye - tutar - n.ucret where user_id = s.alici;
        perform tic_yurut(null, null, s.id, s.satici, s.alici, s.mal, s.kalite, s.miktar, s.fiyat, s.satici_il, s.alici_il,
                          'alici', 'hesap:' || s.alici);
        s.yapilan := s.yapilan + 1;
        s.erteleme := 0;
        olay := 'teslim';
      exception when others then
        s.erteleme := s.erteleme + 1;
        olay := 'ertelendi: ' || sqlerrm;
      end;
    end if;
    if kusurlu is not null then
      ceza := round(s.teminat / 2, 2);
      if kusurlu = 'satici' then
        s.kacan_satici := s.kacan_satici + 1;
        ceza := least(ceza, s.teminat_satici);
        s.teminat_satici := s.teminat_satici - ceza;
        update ticaret_hesap set bakiye = bakiye + ceza where user_id = s.alici;
        perform tic_defter('ceza', 'hesap:' || s.alici, 'sozlesme:' || s.id, 'TL', ceza, 'satici_kacirdi');
      else
        s.kacan_alici := s.kacan_alici + 1;
        ceza := least(ceza, s.teminat_alici);
        s.teminat_alici := s.teminat_alici - ceza;
        update ticaret_hesap set bakiye = bakiye + ceza where user_id = s.satici;
        perform tic_defter('ceza', 'hesap:' || s.satici, 'sozlesme:' || s.id, 'TL', ceza, 'alici_kacirdi');
      end if;
      olay := kusurlu || '_kacirdi';
      if s.kacan_satici >= 2 or s.kacan_alici >= 2 then
        s.durum := 'feshedildi';
      end if;
    end if;
    if s.durum = 'aktif' and s.yapilan >= s.toplam_teslim then s.durum := 'bitti'; end if;
    if s.durum = 'aktif' and s.erteleme >= 3 then s.durum := 'feshedildi'; olay := 'uc_kez_ertelendi'; end if;
    s.sonraki := s.sonraki + make_interval(secs => s.periyot_gun * 60);
  end loop;
  if s.durum <> 'aktif' then
    -- Kalan teminatlar: kusursuz taraf kendi teminatını, kusurlu tarafın kalanını da alır.
    if s.kacan_satici >= 2 then
      update ticaret_hesap set bakiye = bakiye + s.teminat_satici + s.teminat_alici where user_id = s.alici;
      perform tic_defter('ceza', 'hesap:' || s.alici, 'sozlesme:' || s.id, 'TL', s.teminat_satici, 'fesih');
      perform tic_defter('iade', 'hesap:' || s.alici, 'sozlesme:' || s.id, 'TL', s.teminat_alici, '');
    elsif s.kacan_alici >= 2 then
      update ticaret_hesap set bakiye = bakiye + s.teminat_satici + s.teminat_alici where user_id = s.satici;
      perform tic_defter('ceza', 'hesap:' || s.satici, 'sozlesme:' || s.id, 'TL', s.teminat_alici, 'fesih');
      perform tic_defter('iade', 'hesap:' || s.satici, 'sozlesme:' || s.id, 'TL', s.teminat_satici, '');
    else
      update ticaret_hesap set bakiye = bakiye + s.teminat_satici where user_id = s.satici;
      update ticaret_hesap set bakiye = bakiye + s.teminat_alici where user_id = s.alici;
      perform tic_defter('iade', 'hesap:' || s.satici, 'sozlesme:' || s.id, 'TL', s.teminat_satici, '');
      perform tic_defter('iade', 'hesap:' || s.alici, 'sozlesme:' || s.id, 'TL', s.teminat_alici, '');
    end if;
    s.teminat_satici := 0;
    s.teminat_alici := 0;
  end if;
  update ticaret_sozlesme
     set yapilan = s.yapilan, kacan_satici = s.kacan_satici, kacan_alici = s.kacan_alici, erteleme = s.erteleme,
         teminat_satici = s.teminat_satici, teminat_alici = s.teminat_alici, durum = s.durum, sonraki = s.sonraki,
         son_olay = left(case when olay = '' then son_olay else olay end, 120), guncellendi = now()
   where id = s.id;
end $$;

-- ------------------------------------------------------------------
-- İSTEMCİ RPC'LERİ. Hatalar 'tic:<kod>' biçimindedir (uygulama Türkçe açıklamaya çevirir).
-- Yazan her fonksiyon p_anahtar (idempotency) alır: aynı anahtarla ikinci çağrı ilk sonucu döner, işlem yapmaz.
-- ------------------------------------------------------------------

-- Ticaret hesabına para (p_mal null) ya da mal yatırma. Yatırılan para/mal istemcide önceden düşülmüştür.
create or replace function public.ticaret_yatir(p_anahtar text, p_tutar numeric default 0, p_mal text default null,
  p_kalite int default 1, p_miktar numeric default 0, p_il int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  h record;
  deger numeric;
  yeni boolean;
  tl numeric;
  mik numeric;
  kalan numeric;
begin
  v := tic_anahtar(kim, p_anahtar, 'yatir');
  if v is not null then return v; end if;
  deger := tic_deger(kim);
  perform tic_kilitle(kim);
  yeni := tic_yeni(kim);
  select * into h from ticaret_hesap where user_id = kim;
  if p_mal is null then
    if p_tutar is null or p_tutar < 1 or p_tutar > 1000000000000 then raise exception 'tic:tutar_gecersiz'; end if;
    tl := round(p_tutar, 2);
  else
    perform tic_dogrula(p_mal, p_kalite, p_il, p_miktar);
    mik := round(p_miktar, 3);
    select round(mik * taban * tic_kalite_carpani(p_kalite), 2) into tl from ticaret_mal where mal = p_mal;
  end if;
  if h.gunluk_yatirma + tl > tic_yatirma_siniri(deger, yeni) then raise exception 'tic:gunluk_yatirma_siniri'; end if;
  if tic_varlik(kim) + tl > tic_tutma_siniri(deger) then raise exception 'tic:hesap_siniri'; end if;
  update ticaret_hesap set gunluk_yatirma = gunluk_yatirma + tl where user_id = kim;
  if p_mal is null then
    update ticaret_hesap set bakiye = bakiye + tl where user_id = kim;
    perform tic_defter('yatir', 'hesap:' || kim, 'oyun:' || kim, 'TL', tl, p_anahtar);
    kalan := null;
  else
    kalan := tic_stok_ekle(kim, p_mal, p_kalite, p_il, mik);
    perform tic_defter('yatir', 'stok:' || kim, 'oyun:' || kim, 'mal:' || p_mal || ':' || p_kalite, mik, p_anahtar);
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object(
    'durum', 'tamam', 'tutar', case when p_mal is null then tl else 0 end, 'miktar', coalesce(mik, 0),
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim), 'stok', kalan));
end $$;

-- Ticaret hesabından para ya da mal çekme. İstemci sonucu cihazına ekler, sonra ticaret_onayla çağırır.
create or replace function public.ticaret_cek(p_anahtar text, p_tutar numeric default 0, p_mal text default null,
  p_kalite int default 1, p_miktar numeric default 0, p_il int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  h record;
  tl numeric := 0;
  mik numeric := 0;
  kalan numeric;
begin
  v := tic_anahtar(kim, p_anahtar, 'cek');
  if v is not null then return v; end if;
  perform tic_kilitle(kim);
  select * into h from ticaret_hesap where user_id = kim;
  if p_mal is null then
    if p_tutar is null or p_tutar <= 0 then raise exception 'tic:tutar_gecersiz'; end if;
    tl := round(p_tutar, 2);
    if h.bakiye < tl then raise exception 'tic:bakiye_yetersiz'; end if;
    update ticaret_hesap set bakiye = bakiye - tl where user_id = kim;
    perform tic_defter('cek', 'oyun:' || kim, 'hesap:' || kim, 'TL', tl, p_anahtar);
  else
    perform tic_dogrula(p_mal, p_kalite, p_il, p_miktar);
    mik := round(p_miktar, 3);
    kalan := tic_stok_al(kim, p_mal, p_kalite, p_il, mik);
    perform tic_defter('cek', 'oyun:' || kim, 'stok:' || kim, 'mal:' || p_mal || ':' || p_kalite, mik, p_anahtar);
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object(
    'durum', 'tamam', 'tutar', tl, 'mal', p_mal, 'kalite', p_kalite, 'il', p_il, 'miktar', mik,
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim), 'stok', kalan));
end $$;

-- İstemci çekilen parayı/malı cihazına işledi: aynı anahtarın tekrarında bir daha eklemez.
create or replace function public.ticaret_onayla(p_anahtar text)
returns boolean language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  update ticaret_anahtar set onay = true where user_id = kim and anahtar = p_anahtar;
  return found;
end $$;

-- İlan açma. 'sat': mal o ildeki emanet stoktan ilana geçer. 'al': miktar x fiyat bakiyeden ilana geçer
-- (il = teslim alınacak il; alış ilanında nakliyeyi satıcı öder, fiyat teslim fiyatıdır).
create or replace function public.ilan_ac(p_anahtar text, p_tur text, p_mal text, p_kalite int, p_il int,
  p_miktar numeric, p_fiyat numeric, p_en_az numeric default 1, p_gun int default 7, p_aciklama text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  h record;
  mik numeric;
  fiyat numeric;
  emanet numeric := 0;
  metin text;
  id_ bigint;
begin
  v := tic_anahtar(kim, p_anahtar, 'ilan_ac');
  if v is not null then return v; end if;
  if p_tur not in ('sat', 'al') then raise exception 'tic:tur_gecersiz'; end if;
  perform tic_dogrula(p_mal, p_kalite, p_il, p_miktar);
  perform tic_deger(kim);
  mik := round(p_miktar, 3);
  fiyat := round(p_fiyat, 2);
  if fiyat is null or fiyat <= 0 then raise exception 'tic:fiyat_gecersiz'; end if;
  if p_en_az is null or p_en_az <= 0 or p_en_az > mik then raise exception 'tic:en_az_gecersiz'; end if;
  if p_gun is null or p_gun not between 1 and 30 then raise exception 'tic:sure_gecersiz'; end if;
  metin := tic_metin(p_aciklama, 140);
  perform tic_kilitle(kim);
  perform tic_fiyat_kontrol(p_mal, p_kalite, fiyat, tic_yeni(kim));
  if (select count(*) from ticaret_ilan where user_id = kim and durum = 'acik') >= 20 then raise exception 'tic:ilan_siniri'; end if;
  if p_tur = 'sat' then
    perform tic_stok_al(kim, p_mal, p_kalite, p_il, mik);
  else
    emanet := round(mik * fiyat, 2);
    select * into h from ticaret_hesap where user_id = kim;
    if h.bakiye < emanet then raise exception 'tic:bakiye_yetersiz'; end if;
    update ticaret_hesap set bakiye = bakiye - emanet where user_id = kim;
  end if;
  insert into ticaret_ilan (user_id, tur, mal, kalite, il, miktar, kalan, fiyat, en_az, emanet_para, aciklama, bitis)
  values (kim, p_tur, p_mal, p_kalite, p_il, mik, mik, fiyat, round(p_en_az, 3), emanet, metin, now() + make_interval(days => p_gun))
  returning id into id_;
  if p_tur = 'sat' then
    perform tic_defter('emanet', 'ilan:' || id_, 'stok:' || kim, 'mal:' || p_mal || ':' || p_kalite, mik, p_anahtar);
  else
    perform tic_defter('emanet', 'ilan:' || id_, 'hesap:' || kim, 'TL', emanet, p_anahtar);
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'ilan', id_));
end $$;

create or replace function public.ilan_iptal(p_anahtar text, p_ilan bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  i record;
begin
  v := tic_anahtar(kim, p_anahtar, 'ilan_iptal');
  if v is not null then return v; end if;
  select * into i from ticaret_ilan where id = p_ilan for update;
  if i is null or i.user_id <> kim then raise exception 'tic:ilan_yok'; end if;
  if i.durum <> 'acik' then raise exception 'tic:ilan_kapali'; end if;
  perform tic_ilan_kapat(p_ilan, 'iptal');
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- İlanı (kısmen) doldurma. Satış ilanında çağıran ALICIDIR (p_il = teslim ili, nakliyeyi alıcı öder);
-- alış ilanında çağıran SATICIDIR (p_il = malın bulunduğu il, nakliyeyi satıcı öder).
create or replace function public.ilan_doldur(p_anahtar text, p_ilan bigint, p_miktar numeric, p_il int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  i record;
  h record;
  n record;
  mik numeric;
  tutar numeric;
  islem bigint;
begin
  v := tic_anahtar(kim, p_anahtar, 'ilan_doldur');
  if v is not null then return v; end if;
  select * into i from ticaret_ilan where id = p_ilan for update;
  if i is null then raise exception 'tic:ilan_yok'; end if;
  if i.user_id = kim then raise exception 'tic:kendine_satis'; end if;
  if i.durum <> 'acik' then raise exception 'tic:ilan_kapali'; end if;
  if i.bitis <= now() then
    perform tic_ilan_kapat(p_ilan, 'suresi_doldu');
    return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'suresi_doldu'));
  end if;
  perform tic_deger(kim);
  perform tic_dogrula(i.mal, i.kalite, p_il, p_miktar);
  perform tic_ilan_tazele(p_ilan);
  select * into i from ticaret_ilan where id = p_ilan;
  mik := least(round(p_miktar, 3), i.kalan);
  if mik <= 0 or mik + 0.0005 < least(i.en_az, i.kalan) then raise exception 'tic:miktar_gecersiz'; end if;
  perform tic_kilitle(kim, i.user_id);
  tutar := round(mik * i.fiyat, 2);
  if i.tur = 'sat' then
    n := tic_nakliye(i.mal, mik, i.il, p_il);
    select * into h from ticaret_hesap where user_id = kim;
    if h.bakiye < tutar + n.ucret then raise exception 'tic:bakiye_yetersiz'; end if;
    update ticaret_hesap set bakiye = bakiye - tutar - n.ucret where user_id = kim;
    update ticaret_ilan set kalan = round(kalan - mik, 3), guncellendi = now() where id = p_ilan;
    islem := tic_yurut(p_ilan, null, null, i.user_id, kim, i.mal, i.kalite, mik, i.fiyat, i.il, p_il, 'alici', 'hesap:' || kim);
  else
    perform tic_stok_al(kim, i.mal, i.kalite, p_il, mik);
    -- Bedel ilandaki emanetten; kuruş yuvarlama farkı varsa ilan sahibinin bakiyesinden (eksiye düşemez).
    if tutar > i.emanet_para then
      update ticaret_hesap set bakiye = bakiye - (tutar - i.emanet_para) where user_id = i.user_id;
    end if;
    update ticaret_ilan set kalan = round(kalan - mik, 3), emanet_para = greatest(0, emanet_para - tutar), guncellendi = now()
     where id = p_ilan;
    islem := tic_yurut(p_ilan, null, null, kim, i.user_id, i.mal, i.kalite, mik, i.fiyat, p_il, i.il, 'satici', 'ilan:' || p_ilan);
  end if;
  if (select kalan from ticaret_ilan where id = p_ilan) < 0.001 then
    perform tic_ilan_kapat(p_ilan, 'doldu');
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'islem', islem, 'miktar', mik,
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Satış ilanından satın alma (ilan_doldur'un alıcı tarafı).
create or replace function public.satin_al(p_anahtar text, p_ilan bigint, p_miktar numeric, p_il int)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from ticaret_ilan where id = p_ilan and tur = 'sat') then raise exception 'tic:ilan_yok'; end if;
  return ilan_doldur(p_anahtar, p_ilan, p_miktar, p_il);
end $$;

-- Teklif (pazarlık): satış ilanına alıcı teklifi (bedel + nakliye emanete), alış ilanına satıcı teklifi (mal emanete).
create or replace function public.teklif_ver(p_anahtar text, p_ilan bigint, p_miktar numeric, p_fiyat numeric, p_il int,
  p_mesaj text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  i record;
  h record;
  n record;
  mik numeric;
  fiyat numeric;
  metin text;
  emanet numeric := 0;
  id_ bigint;
begin
  v := tic_anahtar(kim, p_anahtar, 'teklif_ver');
  if v is not null then return v; end if;
  select * into i from ticaret_ilan where id = p_ilan for update;
  if i is null then raise exception 'tic:ilan_yok'; end if;
  if i.user_id = kim then raise exception 'tic:kendine_satis'; end if;
  if i.durum <> 'acik' or i.bitis <= now() then raise exception 'tic:ilan_kapali'; end if;
  perform tic_deger(kim);
  perform tic_dogrula(i.mal, i.kalite, p_il, p_miktar);
  perform tic_ilan_tazele(p_ilan);
  select * into i from ticaret_ilan where id = p_ilan;
  mik := round(p_miktar, 3);
  fiyat := round(p_fiyat, 2);
  if mik > i.kalan + 0.0005 or mik + 0.0005 < least(i.en_az, i.kalan) then raise exception 'tic:miktar_gecersiz'; end if;
  metin := tic_metin(p_mesaj, 200);
  perform tic_kilitle(kim);
  perform tic_fiyat_kontrol(i.mal, i.kalite, fiyat, tic_yeni(kim) or tic_yeni(i.user_id));
  if exists (select 1 from ticaret_teklif where ilan_id = p_ilan and veren = kim and durum in ('bekliyor', 'karsi')) then
    raise exception 'tic:teklif_var';
  end if;
  if (select count(*) from ticaret_teklif where veren = kim and durum in ('bekliyor', 'karsi')) >= 10 then
    raise exception 'tic:teklif_siniri';
  end if;
  if i.tur = 'sat' then
    n := tic_nakliye(i.mal, mik, i.il, p_il);
    emanet := round(mik * fiyat, 2) + n.ucret;
    select * into h from ticaret_hesap where user_id = kim;
    if h.bakiye < emanet then raise exception 'tic:bakiye_yetersiz'; end if;
    update ticaret_hesap set bakiye = bakiye - emanet where user_id = kim;
  else
    perform tic_stok_al(kim, i.mal, i.kalite, p_il, mik);
  end if;
  insert into ticaret_teklif (ilan_id, veren, miktar, fiyat, il, emanet_para, emanet_mal, mesaj)
  values (p_ilan, kim, mik, fiyat, p_il, emanet, case when i.tur = 'al' then mik else 0 end, metin)
  returning id into id_;
  if i.tur = 'sat' then
    perform tic_defter('emanet', 'teklif:' || id_, 'hesap:' || kim, 'TL', emanet, p_anahtar);
  else
    perform tic_defter('emanet', 'teklif:' || id_, 'stok:' || kim, 'mal:' || i.mal || ':' || i.kalite, mik, p_anahtar);
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'teklif', id_));
end $$;

-- Karşı teklif: ilan sahibi yeni bir fiyat önerir; teklifi veren kabul ederse o fiyattan işlem olur.
create or replace function public.teklif_karsi(p_anahtar text, p_teklif bigint, p_fiyat numeric, p_mesaj text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  ilan_ bigint;
  i record;
  t record;
  metin text;
begin
  v := tic_anahtar(kim, p_anahtar, 'teklif_karsi');
  if v is not null then return v; end if;
  select ilan_id into ilan_ from ticaret_teklif where id = p_teklif;
  if ilan_ is null then raise exception 'tic:teklif_yok'; end if;
  select * into i from ticaret_ilan where id = ilan_ for update;
  select * into t from ticaret_teklif where id = p_teklif for update;
  if i.user_id <> kim then raise exception 'tic:teklif_yok'; end if;
  if t.durum <> 'bekliyor' or i.durum <> 'acik' then raise exception 'tic:teklif_kapali'; end if;
  metin := tic_metin(p_mesaj, 200);
  perform tic_fiyat_kontrol(i.mal, i.kalite, round(p_fiyat, 2), tic_yeni(kim) or tic_yeni(t.veren));
  update ticaret_teklif set durum = 'karsi', karsi_fiyat = round(p_fiyat, 2), karsi_mesaj = metin, guncellendi = now()
   where id = p_teklif;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Teklif kabulü: 'bekliyor' teklifi ilan sahibi, 'karsi' teklifi teklifi veren kabul eder. İlanın kalanı
-- teklif miktarından azsa kısmi doldurulur ve artan emanet iade edilir.
create or replace function public.teklif_kabul(p_anahtar text, p_teklif bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  ilan_ bigint;
  i record;
  t record;
  n record;
  fiyat numeric;
  mik numeric;
  gerek numeric;
  emanet_mal numeric;
  ilandan numeric;
  islem bigint;
begin
  v := tic_anahtar(kim, p_anahtar, 'teklif_kabul');
  if v is not null then return v; end if;
  select ilan_id into ilan_ from ticaret_teklif where id = p_teklif;
  if ilan_ is null then raise exception 'tic:teklif_yok'; end if;
  select * into i from ticaret_ilan where id = ilan_ for update;
  select * into t from ticaret_teklif where id = p_teklif for update;
  if t.durum = 'bekliyor' and i.user_id = kim then
    fiyat := t.fiyat;
  elsif t.durum = 'karsi' and t.veren = kim then
    fiyat := t.karsi_fiyat;
  elsif t.durum in ('bekliyor', 'karsi') and kim in (t.veren, i.user_id) then
    raise exception 'tic:karsi_tarafi_bekle';
  else
    raise exception 'tic:teklif_kapali';
  end if;
  if i.durum <> 'acik' then raise exception 'tic:ilan_kapali'; end if;
  if i.bitis <= now() then
    perform tic_ilan_kapat(ilan_, 'suresi_doldu');
    return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'suresi_doldu'));
  end if;
  perform tic_ilan_tazele(ilan_);
  select * into i from ticaret_ilan where id = ilan_;
  perform tic_kilitle(i.user_id, t.veren);
  mik := least(t.miktar, i.kalan);
  if i.tur = 'sat' then
    -- Satıcı: ilan sahibi; alıcı: teklifi veren (para teklifte emanette).
    if mik <= 0 then raise exception 'tic:ilan_kapali'; end if;
    n := tic_nakliye(i.mal, mik, i.il, t.il);
    gerek := round(mik * fiyat, 2) + n.ucret;
    if gerek > t.emanet_para then
      if (select bakiye from ticaret_hesap where user_id = t.veren) < gerek - t.emanet_para then raise exception 'tic:bakiye_yetersiz'; end if;
      update ticaret_hesap set bakiye = bakiye - (gerek - t.emanet_para) where user_id = t.veren;
    else
      update ticaret_hesap set bakiye = bakiye + (t.emanet_para - gerek) where user_id = t.veren;
      perform tic_defter('iade', 'hesap:' || t.veren, 'teklif:' || p_teklif, 'TL', t.emanet_para - gerek, '');
    end if;
    update ticaret_teklif set emanet_para = 0, durum = 'kabul', guncellendi = now() where id = p_teklif;
    update ticaret_ilan set kalan = round(kalan - mik, 3), guncellendi = now() where id = ilan_;
    islem := tic_yurut(ilan_, p_teklif, null, i.user_id, t.veren, i.mal, i.kalite, mik, fiyat, i.il, t.il, 'alici', 'teklif:' || p_teklif);
  else
    -- Satıcı: teklifi veren (mal teklifte emanette); alıcı: ilan sahibi (para ilanda emanette).
    emanet_mal := tic_bozul(t.emanet_mal, i.mal, extract(epoch from now() - t.guncellendi), 1.6);
    mik := least(mik, emanet_mal);
    if mik <= 0 then raise exception 'tic:stok_yetersiz'; end if;
    if emanet_mal - mik > 0.0005 then
      perform tic_stok_ekle(t.veren, i.mal, i.kalite, t.il, emanet_mal - mik);
      perform tic_defter('iade', 'stok:' || t.veren, 'teklif:' || p_teklif, 'mal:' || i.mal || ':' || i.kalite, emanet_mal - mik, '');
    end if;
    gerek := round(mik * fiyat, 2);
    ilandan := least(i.emanet_para, round(mik * i.fiyat, 2));
    if gerek > ilandan then
      if (select bakiye from ticaret_hesap where user_id = i.user_id) < gerek - ilandan then raise exception 'tic:karsi_bakiye_yetersiz'; end if;
      update ticaret_hesap set bakiye = bakiye - (gerek - ilandan) where user_id = i.user_id;
    else
      update ticaret_hesap set bakiye = bakiye + (ilandan - gerek) where user_id = i.user_id;
      perform tic_defter('iade', 'hesap:' || i.user_id, 'ilan:' || ilan_, 'TL', ilandan - gerek, '');
    end if;
    update ticaret_teklif set emanet_mal = 0, durum = 'kabul', guncellendi = now() where id = p_teklif;
    update ticaret_ilan set kalan = round(kalan - mik, 3), emanet_para = emanet_para - ilandan, guncellendi = now() where id = ilan_;
    islem := tic_yurut(ilan_, p_teklif, null, t.veren, i.user_id, i.mal, i.kalite, mik, fiyat, t.il, i.il, 'satici', 'ilan:' || ilan_);
  end if;
  if (select kalan from ticaret_ilan where id = ilan_) < 0.001 then
    perform tic_ilan_kapat(ilan_, 'doldu');
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'islem', islem, 'miktar', mik));
end $$;

-- Teklifi reddetme (ilan sahibi) ya da geri çekme (teklifi veren); emanet iade edilir.
create or replace function public.teklif_reddet(p_anahtar text, p_teklif bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  ilan_ bigint;
  i record;
  t record;
begin
  v := tic_anahtar(kim, p_anahtar, 'teklif_reddet');
  if v is not null then return v; end if;
  select ilan_id into ilan_ from ticaret_teklif where id = p_teklif;
  if ilan_ is null then raise exception 'tic:teklif_yok'; end if;
  select * into i from ticaret_ilan where id = ilan_ for update;
  select * into t from ticaret_teklif where id = p_teklif for update;
  if kim not in (t.veren, i.user_id) then raise exception 'tic:teklif_yok'; end if;
  if t.durum not in ('bekliyor', 'karsi') then raise exception 'tic:teklif_kapali'; end if;
  perform tic_kilitle(t.veren);
  perform tic_teklif_iade(p_teklif, case when kim = t.veren then 'geri' else 'red' end);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Yolu biten malları teslim alır (ticaret_durum da kendiliğinden yapar).
create or replace function public.teslim_al(p_anahtar text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  return jsonb_build_object('durum', 'tamam', 'teslim', tic_teslimler(kim));
end $$;

-- Değerlendirme: yalnızca gelmiş (teslim zamanı geçmiş) gerçek bir işlemin tarafı, işlem başına bir kez.
create or replace function public.degerlendir(p_anahtar text, p_islem bigint, p_puan int, p_yorum text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  x record;
  alan_ uuid;
  metin text;
begin
  v := tic_anahtar(kim, p_anahtar, 'degerlendir');
  if v is not null then return v; end if;
  select * into x from ticaret_islem where id = p_islem;
  if x is null or kim not in (x.satici, x.alici) then raise exception 'tic:islem_yok'; end if;
  if x.teslim_zamani > now() then raise exception 'tic:teslim_bekleniyor'; end if;
  if p_puan is null or p_puan not between 1 and 5 then raise exception 'tic:puan_gecersiz'; end if;
  metin := tic_metin(p_yorum, 200);
  alan_ := case when kim = x.satici then x.alici else x.satici end;
  if exists (select 1 from ticaret_degerlendirme where islem_id = p_islem and veren = kim) then
    raise exception 'tic:zaten_degerlendirildi';
  end if;
  insert into ticaret_degerlendirme (islem_id, veren, alan, puan, yorum) values (p_islem, kim, alan_, p_puan, metin);
  perform tic_hesap_ac(alan_);
  update ticaret_hesap set puan_toplam = puan_toplam + p_puan, puan_sayisi = puan_sayisi + 1 where user_id = alan_;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Düzenli tedarik anlaşması önerisi. p_rol: önerenin rolü ('satici' ya da 'alici'). Teminat: toplam bedelin %10'u,
-- iki taraftan da alınır (öneren şimdi, karşı taraf kabulde); sözleşme bitince iade edilir.
create or replace function public.sozlesme_oner(p_anahtar text, p_karsi uuid, p_rol text, p_mal text, p_kalite int,
  p_miktar numeric, p_fiyat numeric, p_periyot_gun int, p_teslim int, p_satici_il int, p_alici_il int, p_mesaj text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  mik numeric;
  fiyat numeric;
  teminat numeric;
  metin text;
  id_ bigint;
begin
  v := tic_anahtar(kim, p_anahtar, 'sozlesme_oner');
  if v is not null then return v; end if;
  if p_karsi is null or p_karsi = kim then raise exception 'tic:kendine_satis'; end if;
  if p_rol not in ('satici', 'alici') then raise exception 'tic:tur_gecersiz'; end if;
  perform tic_deger(kim);
  perform tic_deger(p_karsi);
  perform tic_dogrula(p_mal, p_kalite, p_satici_il, p_miktar);
  perform tic_dogrula(p_mal, p_kalite, p_alici_il, p_miktar);
  if p_periyot_gun is null or p_periyot_gun not between 1 and 30 then raise exception 'tic:sure_gecersiz'; end if;
  if p_teslim is null or p_teslim not between 1 and 60 then raise exception 'tic:sure_gecersiz'; end if;
  mik := round(p_miktar, 3);
  fiyat := round(p_fiyat, 2);
  metin := tic_metin(p_mesaj, 200);
  perform tic_fiyat_kontrol(p_mal, p_kalite, fiyat, tic_yeni(kim) or tic_yeni(p_karsi));
  teminat := round(p_teslim * mik * fiyat * 0.10, 2);
  perform tic_kilitle(kim);
  if (select count(*) from ticaret_sozlesme where oneren = kim and durum = 'teklif') >= 10 then raise exception 'tic:teklif_siniri'; end if;
  if (select bakiye from ticaret_hesap where user_id = kim) < teminat then raise exception 'tic:bakiye_yetersiz'; end if;
  update ticaret_hesap set bakiye = bakiye - teminat where user_id = kim;
  insert into ticaret_sozlesme (oneren, satici, alici, mal, kalite, miktar, fiyat, periyot_gun, toplam_teslim, satici_il, alici_il,
                                teminat, teminat_satici, teminat_alici, mesaj)
  values (kim, case when p_rol = 'satici' then kim else p_karsi end, case when p_rol = 'alici' then kim else p_karsi end,
          p_mal, p_kalite, mik, fiyat, p_periyot_gun, p_teslim, p_satici_il, p_alici_il, teminat,
          case when p_rol = 'satici' then teminat else 0 end, case when p_rol = 'alici' then teminat else 0 end, metin)
  returning id into id_;
  perform tic_defter('teminat', 'sozlesme:' || id_, 'hesap:' || kim, 'TL', teminat, p_anahtar);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'sozlesme', id_));
end $$;

-- Karşı taraf öneriyi kabul eder (teminatını yatırır, ilk teslim hemen) ya da reddeder (önerenin teminatı döner).
create or replace function public.sozlesme_yanit(p_anahtar text, p_sozlesme bigint, p_kabul boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  s record;
begin
  v := tic_anahtar(kim, p_anahtar, 'sozlesme_yanit');
  if v is not null then return v; end if;
  select * into s from ticaret_sozlesme where id = p_sozlesme for update;
  if s is null or kim not in (s.satici, s.alici) or kim = s.oneren then raise exception 'tic:sozlesme_yok'; end if;
  if s.durum <> 'teklif' then raise exception 'tic:sozlesme_kapali'; end if;
  perform tic_kilitle(s.satici, s.alici);
  if not p_kabul then
    update ticaret_hesap set bakiye = bakiye + s.teminat_satici + s.teminat_alici where user_id = s.oneren;
    perform tic_defter('iade', 'hesap:' || s.oneren, 'sozlesme:' || s.id, 'TL', s.teminat_satici + s.teminat_alici, '');
    update ticaret_sozlesme set durum = 'red', teminat_satici = 0, teminat_alici = 0, guncellendi = now() where id = s.id;
    return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
  end if;
  perform tic_deger(kim);
  perform tic_fiyat_kontrol(s.mal, s.kalite, s.fiyat, tic_yeni(s.satici) or tic_yeni(s.alici));
  if (select bakiye from ticaret_hesap where user_id = kim) < s.teminat then raise exception 'tic:bakiye_yetersiz'; end if;
  update ticaret_hesap set bakiye = bakiye - s.teminat where user_id = kim;
  perform tic_defter('teminat', 'sozlesme:' || s.id, 'hesap:' || kim, 'TL', s.teminat, p_anahtar);
  update ticaret_sozlesme
     set durum = 'aktif', sonraki = now(), guncellendi = now(),
         teminat_satici = case when kim = satici then s.teminat else teminat_satici end,
         teminat_alici = case when kim = alici then s.teminat else teminat_alici end
   where id = s.id;
  perform tic_sozlesme_isle(s.id);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- İptal: öneri aşamasında öneren geri çeker (teminat döner). Aktif sözleşmeyi feshetmek teminatı karşı tarafa bırakır.
create or replace function public.sozlesme_iptal(p_anahtar text, p_sozlesme bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  v jsonb;
  s record;
  diger uuid;
  benim numeric;
  onun numeric;
begin
  v := tic_anahtar(kim, p_anahtar, 'sozlesme_iptal');
  if v is not null then return v; end if;
  select * into s from ticaret_sozlesme where id = p_sozlesme for update;
  if s is null or kim not in (s.satici, s.alici) then raise exception 'tic:sozlesme_yok'; end if;
  if s.durum not in ('teklif', 'aktif') then raise exception 'tic:sozlesme_kapali'; end if;
  perform tic_kilitle(s.satici, s.alici);
  if s.durum = 'aktif' then perform tic_sozlesme_isle(s.id); end if;
  select * into s from ticaret_sozlesme where id = p_sozlesme;
  if s.durum not in ('teklif', 'aktif') then
    return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', s.durum));
  end if;
  diger := case when kim = s.satici then s.alici else s.satici end;
  benim := case when kim = s.satici then s.teminat_satici else s.teminat_alici end;
  onun := case when kim = s.satici then s.teminat_alici else s.teminat_satici end;
  if s.durum = 'teklif' then
    update ticaret_hesap set bakiye = bakiye + s.teminat_satici + s.teminat_alici where user_id = s.oneren;
    perform tic_defter('iade', 'hesap:' || s.oneren, 'sozlesme:' || s.id, 'TL', s.teminat_satici + s.teminat_alici, '');
    update ticaret_sozlesme set durum = case when kim = s.oneren then 'iptal' else 'red' end,
           teminat_satici = 0, teminat_alici = 0, guncellendi = now() where id = s.id;
  else
    update ticaret_hesap set bakiye = bakiye + benim + onun where user_id = diger;
    perform tic_defter('ceza', 'hesap:' || diger, 'sozlesme:' || s.id, 'TL', benim, 'fesih');
    perform tic_defter('iade', 'hesap:' || diger, 'sozlesme:' || s.id, 'TL', onun, '');
    update ticaret_sozlesme set durum = 'feshedildi', son_olay = 'feshedildi', teminat_satici = 0, teminat_alici = 0,
           guncellendi = now() where id = s.id;
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- ------------------------------------------------------------------
-- OKUMA. Oyuncunun kendi durumu (yalnız kendisi görür) ve pazar (yalnız herkese açık bilgi).
-- ------------------------------------------------------------------

-- Kendi ticaret durumum. Önce bekleyenleri işler: gelen sevkiyat, süresi biten ilan, vadesi gelen sözleşme teslimi.
-- p_sonra: istemcinin muhasebeye işlediği son işlem kimliği; daha yeni işlemler 'yeni' listesinde döner.
create or replace function public.ticaret_durum(p_sonra bigint default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r record;
  h record;
  deger numeric;
  yeni boolean;
  sonuc jsonb;
begin
  perform tic_hesap_ac(kim);
  perform tic_teslimler(kim);
  -- Süresi biten ilanlar: benim ilanlarım ve teklif verdiğim ilanlar (emanetler iade edilir).
  for r in select distinct i.id from ticaret_ilan i
            where i.durum = 'acik' and i.bitis <= now()
              and (i.user_id = kim or exists (select 1 from ticaret_teklif t where t.ilan_id = i.id and t.veren = kim
                                               and t.durum in ('bekliyor', 'karsi')))
            order by i.id loop
    perform 1 from ticaret_ilan where id = r.id and durum = 'acik' for update;
    perform tic_ilan_kapat(r.id, 'suresi_doldu');
  end loop;
  for r in select id from ticaret_sozlesme where kim in (satici, alici) and durum = 'aktif' and sonraki <= now() order by id loop
    perform tic_sozlesme_isle(r.id);
  end loop;
  delete from ticaret_anahtar where user_id = kim and created_at < now() - interval '30 days';
  update ticaret_hesap set gun = current_date, gunluk_yatirma = 0, gunluk_hacim = 0 where user_id = kim and gun <> current_date;

  select * into h from ticaret_hesap where user_id = kim;
  select value into deger from companies where user_id = kim;
  yeni := tic_yeni(kim);
  select jsonb_build_object(
    'kurulu', true,
    'hesap', jsonb_build_object(
      'bakiye', h.bakiye,
      'puan', case when h.puan_sayisi > 0 then round(h.puan_toplam::numeric / h.puan_sayisi, 2) else 0 end,
      'puan_sayisi', h.puan_sayisi,
      'islem_sayisi', h.islem_sayisi,
      'yeni', yeni,
      'sirket', deger is not null,
      'yatirma_kalan', case when deger is null then 0 else greatest(0, tic_yatirma_siniri(deger, yeni) - h.gunluk_yatirma) end,
      'hacim_kalan', case when deger is null then 0 else greatest(0, tic_hacim_siniri(deger, yeni) - h.gunluk_hacim) end,
      'tutma_kalan', case when deger is null then 0 else greatest(0, tic_tutma_siniri(deger) - tic_varlik(kim)) end,
      'komisyon', 0.01),
    'emanet_para',
      coalesce((select sum(emanet_para) from ticaret_ilan where user_id = kim and durum = 'acik'), 0)
      + coalesce((select sum(emanet_para) from ticaret_teklif where veren = kim and durum in ('bekliyor', 'karsi')), 0)
      + coalesce((select sum(case when satici = kim then teminat_satici else teminat_alici end)
                    from ticaret_sozlesme where kim in (satici, alici) and durum in ('teklif', 'aktif')), 0),
    'stok', coalesce((select jsonb_agg(jsonb_build_array(s.mal, s.kalite, s.il,
                        tic_bozul(s.miktar, s.mal, extract(epoch from now() - s.guncellendi), 1.6)) order by s.mal, s.kalite, s.il)
                      from ticaret_stok s where s.user_id = kim and s.miktar > 0), '[]'::jsonb),
    'ilanlar', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', i.id, 'tur', i.tur, 'mal', i.mal, 'k', i.kalite, 'il', i.il, 'miktar', i.miktar,
                  'kalan', case when i.tur = 'sat' and i.durum = 'acik'
                                then tic_bozul(i.kalan, i.mal, extract(epoch from now() - i.guncellendi), 1.6) else i.kalan end,
                  'fiyat', i.fiyat, 'en_az', i.en_az, 'emanet_para', i.emanet_para, 'durum', i.durum, 'bitis', i.bitis,
                  'aciklama', i.aciklama,
                  'teklif', (select count(*) from ticaret_teklif t where t.ilan_id = i.id and t.durum in ('bekliyor', 'karsi')))
                  order by i.id desc)
                from (select * from ticaret_ilan where user_id = kim
                       order by (durum = 'acik') desc, id desc limit 40) i), '[]'::jsonb),
    'gelen_teklif', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', t.id, 'ilan', t.ilan_id, 'tur', i.tur, 'mal', i.mal, 'k', i.kalite, 'ilan_fiyat', i.fiyat,
                  'miktar', t.miktar, 'fiyat', t.fiyat, 'karsi_fiyat', t.karsi_fiyat, 'il', t.il, 'mesaj', t.mesaj,
                  'karsi_mesaj', t.karsi_mesaj, 'durum', t.durum, 'zaman', t.created_at,
                  'kimden', c.name, 'kimden_id', t.veren,
                  'puan', case when hv.puan_sayisi > 0 then round(hv.puan_toplam::numeric / hv.puan_sayisi, 2) else 0 end,
                  'islem_sayisi', coalesce(hv.islem_sayisi, 0))
                  order by t.id desc)
                from ticaret_teklif t join ticaret_ilan i on i.id = t.ilan_id
                left join companies c on c.user_id = t.veren
                left join ticaret_hesap hv on hv.user_id = t.veren
               where i.user_id = kim and t.durum in ('bekliyor', 'karsi')), '[]'::jsonb),
    'giden_teklif', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', t.id, 'ilan', t.ilan_id, 'tur', i.tur, 'mal', i.mal, 'k', i.kalite, 'ilan_fiyat', i.fiyat,
                  'miktar', t.miktar, 'fiyat', t.fiyat, 'karsi_fiyat', t.karsi_fiyat, 'il', t.il, 'mesaj', t.mesaj,
                  'karsi_mesaj', t.karsi_mesaj, 'durum', t.durum, 'zaman', t.created_at,
                  'emanet_para', t.emanet_para, 'emanet_mal', t.emanet_mal,
                  'kime', c.name, 'kime_id', i.user_id)
                  order by t.id desc)
                from (select * from ticaret_teklif where veren = kim
                       order by (durum in ('bekliyor', 'karsi')) desc, id desc limit 30) t
                join ticaret_ilan i on i.id = t.ilan_id
                left join companies c on c.user_id = i.user_id), '[]'::jsonb),
    'sozlesmeler', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', s.id, 'rol', case when s.satici = kim then 'satici' else 'alici' end, 'oneren_benim', s.oneren = kim,
                  'karsi', c.name, 'karsi_id', case when s.satici = kim then s.alici else s.satici end,
                  'mal', s.mal, 'k', s.kalite, 'miktar', s.miktar, 'fiyat', s.fiyat, 'periyot', s.periyot_gun,
                  'toplam', s.toplam_teslim, 'yapilan', s.yapilan, 'kacan_satici', s.kacan_satici, 'kacan_alici', s.kacan_alici,
                  'satici_il', s.satici_il, 'alici_il', s.alici_il, 'teminat', s.teminat,
                  'benim_teminat', case when s.satici = kim then s.teminat_satici else s.teminat_alici end,
                  'durum', s.durum, 'sonraki', s.sonraki, 'son_olay', s.son_olay, 'mesaj', s.mesaj)
                  order by s.id desc)
                from (select * from ticaret_sozlesme where kim in (satici, alici)
                       order by (durum in ('teklif', 'aktif')) desc, id desc limit 30) s
                left join companies c on c.user_id = case when s.satici = kim then s.alici else s.satici end), '[]'::jsonb),
    'gecmis', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', x.id, 'rol', case when x.satici = kim then 'satici' else 'alici' end,
                  'karsi', c.name, 'karsi_id', case when x.satici = kim then x.alici else x.satici end,
                  'mal', x.mal, 'k', x.kalite, 'miktar', x.miktar, 'teslim_miktar', x.teslim_miktar, 'fiyat', x.fiyat,
                  'tutar', x.tutar, 'komisyon', x.komisyon, 'nakliye', x.nakliye, 'odeyen', x.nakliye_odeyen,
                  'cikis', x.cikis_il, 'varis', x.varis_il, 'zaman', x.created_at, 'teslim_zamani', x.teslim_zamani,
                  'durum', x.durum, 'sozlesme', x.sozlesme_id,
                  'degerlendirdim', exists (select 1 from ticaret_degerlendirme d where d.islem_id = x.id and d.veren = kim))
                  order by x.id desc)
                from (select * from ticaret_islem where satici = kim or alici = kim order by id desc limit 60) x
                left join companies c on c.user_id = case when x.satici = kim then x.alici else x.satici end), '[]'::jsonb),
    'yeni', coalesce((select jsonb_agg(jsonb_build_array(x.id, case when x.satici = kim then 's' else 'a' end, x.mal, x.kalite,
                  x.miktar, x.teslim_miktar, x.tutar, x.komisyon, x.nakliye, x.nakliye_odeyen) order by x.id)
                from (select * from ticaret_islem where (satici = kim or alici = kim) and id > coalesce(p_sonra, 0)
                       order by id limit 200) x), '[]'::jsonb),
    'fiyatlar', coalesce((select jsonb_object_agg(m.mal, jsonb_build_array(b.ref, b.alt, b.ust))
                from ticaret_mal m cross join lateral tic_bant(m.mal, 1, yeni) b), '{}'::jsonb)
  ) into sonuc;
  return sonuc;
end $$;

-- Pazar: açık ilanlar (filtreli). Satıcının şirket adı, merkez ili, puanı ve işlem sayısı görünür; bakiye/nakit/borç DÖNMEZ.
create or replace function public.ticaret_pazar(p_tur text default null, p_mal text default null, p_il int default null,
  p_kalite int default null, p_fiyat_max numeric default null, p_puan_min numeric default null, p_sira text default 'fiyat')
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  sonuc jsonb;
begin
  with l as (
    select i.*, c.name as sirket, c.logo, c.province as merkez,
           coalesce(h.puan_sayisi, 0) as puan_sayisi, coalesce(h.islem_sayisi, 0) as islem_sayisi,
           case when coalesce(h.puan_sayisi, 0) > 0 then round(h.puan_toplam::numeric / h.puan_sayisi, 2) else 0 end as puan,
           case when i.tur = 'sat' then tic_bozul(i.kalan, i.mal, extract(epoch from now() - i.guncellendi), 1.6) else i.kalan end as guncel
      from ticaret_ilan i
      join companies c on c.user_id = i.user_id
      left join ticaret_hesap h on h.user_id = i.user_id
     where i.durum = 'acik' and i.bitis > now()
       and (p_tur is null or i.tur = p_tur)
       and (p_mal is null or i.mal = p_mal)
       and (p_il is null or i.il = p_il)
       and (p_kalite is null or i.kalite = p_kalite)
       and (p_fiyat_max is null or i.fiyat <= p_fiyat_max)
  ), s as (
    select * from l
     where (p_puan_min is null or p_puan_min <= 0 or l.puan >= p_puan_min) and l.guncel >= 0.001
     order by case when p_sira = 'puan' then -l.puan when p_sira = 'yeni' then -extract(epoch from l.created_at)::numeric
                   when l.tur = 'al' then -l.fiyat else l.fiyat end, l.id desc
     limit 100
  )
  select jsonb_build_object('ilanlar', coalesce(jsonb_agg(jsonb_build_object(
           'id', s.id, 'tur', s.tur, 'mal', s.mal, 'k', s.kalite, 'il', s.il, 'miktar', s.miktar, 'kalan', s.guncel,
           'fiyat', s.fiyat, 'en_az', s.en_az, 'aciklama', s.aciklama, 'bitis', s.bitis, 'zaman', s.created_at,
           'sahip', s.user_id, 'sirket', s.sirket, 'logo', s.logo, 'merkez', s.merkez,
           'puan', s.puan, 'puan_sayisi', s.puan_sayisi, 'islem_sayisi', s.islem_sayisi, 'benim', s.user_id = kim)), '[]'::jsonb))
    into sonuc from s;
  return sonuc;
end $$;

-- Şirketin herkese açık ticaret profili: ad, logo, merkez ili, puan, işlem sayısı, açık ilan sayısı, son yorumlar.
create or replace function public.ticaret_profili(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  c record;
  h record;
begin
  select user_id, name, logo, province into c from companies where user_id = p_id;
  if c is null then return null; end if;
  select * into h from ticaret_hesap where user_id = p_id;
  return jsonb_build_object(
    'id', c.user_id, 'ad', c.name, 'logo', c.logo, 'merkez', c.province, 'ben', p_id = kim,
    'puan', case when coalesce(h.puan_sayisi, 0) > 0 then round(h.puan_toplam::numeric / h.puan_sayisi, 2) else 0 end,
    'puan_sayisi', coalesce(h.puan_sayisi, 0),
    'islem_sayisi', coalesce(h.islem_sayisi, 0),
    'acik_ilan', (select count(*) from ticaret_ilan where user_id = p_id and durum = 'acik' and bitis > now()),
    'yorumlar', coalesce((select jsonb_agg(jsonb_build_object('puan', d.puan, 'yorum', d.yorum, 'kimden', vc.name,
                                  'zaman', d.created_at, 'rol', case when x.satici = p_id then 'satici' else 'alici' end)
                                  order by d.id desc)
                            from (select * from ticaret_degerlendirme where alan = p_id order by id desc limit 10) d
                            join ticaret_islem x on x.id = d.islem_id
                            left join companies vc on vc.user_id = d.veren), '[]'::jsonb));
end $$;

-- ------------------------------------------------------------------
-- Hesap sıfırlanınca (companies satırı silinince): oyuncunun açık ilanları kapanır, ilanlarındaki BAŞKALARININ
-- teklif emanetleri iade edilir, sözleşmelerde karşı tarafın teminatı döner; kendi emanetleri ve stoğu silinir.
-- ------------------------------------------------------------------
create or replace function public.tic_sirket_silindi()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  u uuid := old.user_id;
  r record;
begin
  for r in select id from ticaret_ilan where user_id = u and durum = 'acik' order by id for update loop
    perform 1 from ticaret_hesap
     where user_id in (select veren from ticaret_teklif where ilan_id = r.id and durum in ('bekliyor', 'karsi'))
     order by user_id for update;
    perform tic_teklif_iade(t.id, 'dustu')
       from ticaret_teklif t where t.ilan_id = r.id and t.durum in ('bekliyor', 'karsi');
    update ticaret_ilan set durum = 'iptal', kalan = 0, emanet_para = 0, guncellendi = now() where id = r.id;
  end loop;
  update ticaret_teklif set durum = 'geri', emanet_para = 0, emanet_mal = 0, guncellendi = now()
   where veren = u and durum in ('bekliyor', 'karsi');
  for r in select * from ticaret_sozlesme where u in (satici, alici) and durum in ('teklif', 'aktif') order by id for update loop
    if r.satici = u then
      update ticaret_hesap set bakiye = bakiye + r.teminat_alici where user_id = r.alici;
    else
      update ticaret_hesap set bakiye = bakiye + r.teminat_satici where user_id = r.satici;
    end if;
    update ticaret_sozlesme set durum = 'feshedildi', son_olay = 'hesap_kapandi', teminat_satici = 0, teminat_alici = 0,
           guncellendi = now() where id = r.id;
  end loop;
  delete from ticaret_stok where user_id = u;
  delete from ticaret_hesap where user_id = u;
  delete from ticaret_anahtar where user_id = u;
  return old;
end $$;

drop trigger if exists tic_sirket_silindi on public.companies;
create trigger tic_sirket_silindi after delete on public.companies
  for each row execute function public.tic_sirket_silindi();

-- ------------------------------------------------------------------
-- YETKİLER: yardımcılar kimseye açık değil; RPC'leri yalnızca giriş yapmış oyuncular çağırır.
-- ------------------------------------------------------------------
do $$
declare
  f record;
begin
  for f in select p.oid::regprocedure as imza, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public'
              and (p.proname like 'tic\_%' or p.proname in ('ticaret_yatir','ticaret_cek','ticaret_onayla','ticaret_durum',
                   'ticaret_pazar','ticaret_profili','ilan_ac','ilan_iptal','ilan_doldur','satin_al','teklif_ver','teklif_karsi',
                   'teklif_kabul','teklif_reddet','teslim_al','degerlendir','sozlesme_oner','sozlesme_yanit','sozlesme_iptal')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.imza);
    if f.proname not like 'tic\_%' then
      execute format('grant execute on function %s to authenticated', f.imza);
    end if;
  end loop;
end $$;
