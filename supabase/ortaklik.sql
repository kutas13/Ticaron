-- Ticaron G15: şirket satın alma, ortaklık, birleşme, holding, temettü ve halka arz (oyun içi borsa).
-- ALICI, SATICI, HEDEF ŞİRKET ve YATIRIMCI = SUNUCUDAKİ GERÇEK OYUNCULAR. Yapay zekâ şirket / sahte hisse YOKTUR.
--
-- KURULUM SIRASI (Supabase panelinde SQL Editor, her dosya bir kez Run):
--   1) schema.sql  2) sohbet.sql  3) sifirlama.sql  4) pazar.sql  5) ticaret.sql  6) franchise.sql  7) ortaklik.sql (bu dosya)
-- ticaret.sql gerekir: para YALNIZCA ticaret hesabından (ticaret_hesap.bakiye) ve bu dosyadaki teklif emanetinden akar;
-- tic_kim, tic_kilitle, tic_hesap_ac, tic_anahtar, tic_anahtar_yaz, tic_defter, tic_deger, tic_metin kullanılır.
-- Tekrar çalıştırmak zararsızdır (create if not exists / create or replace / drop ... if exists).
--
-- KONTROL SORGULARI (kurulumdan sonra ayrı ayrı çalıştır):
--   select relname, relrowsecurity from pg_class where relname like 'ort\_%' and relkind = 'r';     -- 6 satır, hepsi true
--   select has_table_privilege('authenticated', 'public.ort_pay', 'select');                       -- false
--   select count(*) from pg_proc where proname in ('ortaklik_bildir','ortaklik_durum','ortaklik_sirketler',
--     'ortaklik_degerleme','pay_teklif_ver','pay_teklif_karsi','pay_teklif_kabul','pay_teklif_reddet','birlesme_teklif',
--     'halka_arz','borsa_listesi','borsa_al','borsa_sat','borsa_emir_iptal','temettu_dagit','temettu_orani',
--     'holding_ekle','holding_cikar');                                                             -- 18
--   select public.ort_degerleme(10000000, 500000);                                                  -- 22000000
-- Uygulamadan deneme: giriş yapınca Finans > "Ortaklık ve borsa" kartı (25 Mn değer + 3 şube) "sunucu kurulumu
-- gerekli" yerine şirketleri gösterir.
--
-- MODEL: Her oyuncunun şirketi kendi cihazında işler; sunucu şirketin HİSSE DEFTERİNİ tutar. Şirket 1.000.000 hisseyle
-- başlar (hepsi kurucuda). Hisse sahibi olmak şirketi cihazdan almak değildir: hedef oyuncu oynamaya devam eder,
-- ortaklar temettü ve oy (temettü oranı, holdinge bağlama) hakkı alır. %20+ iştirak, %50'den fazlası bağlı ortaklık
-- (kontrol). Birleşme = hisse takası: B'nin bütün hisseleri A'ya geçer, B'nin kurucusu karşılığında yeni A hissesi alır.
--
-- KURALLAR (lib/ownership.dart ile aynı formüller):
--   * Bildirilen değer = cihazdaki İŞLETME değeri (başka şirket payları ve dış ortak payı hariç): böylece bir oyuncunun
--     şirket değerinde paylar özkaynak yöntemiyle (pay x hedefin doğrulanmış değeri) bir kez sayılır, kurucunun değerinden
--     dış ortakların payı (1 - kendi payı) x kendi doğrulanmış değeri düşülür; toplam servet korunur, çifte sayım olmaz.
--   * Değerleme = net değer + min(aylık kâr x 24, net değer x 1,5); adil hisse fiyatı = (değerleme + elindeki payların
--     değerlemesi) / hisse adedi.
--   * Şirket değeri istemciden gelir ama DOĞRULANMIŞ değer sınırlıdır: en çok önceki doğrulanmış değer x (1 + %25 x geçen
--     gün) (en az 1 Mn tabandan), en çok 10 Mn x 2^(hesap yaşı gün / 3); düşüş hemen kabul edilir. Aylık kâr +-%25 x değer,
--     ciro <= değer x 3 + 10 Mn ile kırpılır. Bildirim 4 dakikada bir.
--   * Pay teklifi: fiyat adil fiyatın %50'si ile 3 katı arası; tutar alıcının ticaret hesabından teklif emanetine geçer;
--     48 saat geçerli (sonra tembel iade). Satıcı kabul / ret / karşı teklif; alıcı karşı teklifi kabul edebilir ya da
--     geri çekebilir. Kabulde hisse ve para aynı işlemde (satır kilitleriyle) el değiştirir.
--   * Kötüye kullanım sınırları: hedef şirket sunucuda 3 günden eski ve doğrulanmış değeri >= 5 Mn olmalı (sıfırlanıp
--     yeniden kurulan şirket 3 gün beklenir); alıcı değeri >= 20 Mn (borsada >= 5 Mn) ve profili 3 günden eski; satın
--     alınan hisse 24 saat satılamaz; kontrol (%50+) el değiştirdikten sonra 3 gün yeni kontrol değişimi olmaz; günlük
--     alım tutarı max(5 Mn, değer x %50); en çok 5 açık teklif, 5 satış emri; döngüsel sahiplik (B, A'nın sahibiyken A'nın
--     B'yi alması) yasak; kendinden alım yok.
--   * Temettü: kurucu her oyun ayı (en az 25 dk arayla) net kârını bildirir; toplam = oran x kâr (oran 0-%60, kontrol
--     sahibi belirler, varsayılan %30); dış ortaklara pay oranıyla kurucunun ticaret hesabından ödenir; yetmezse ödenebilen
--     kadar orantılı ödenir, kalan temettü borcu olur ve bir sonraki dağıtımda önce ödenir. Dış ortağı olan şirket
--     3 oyun ayı (aktif oyun süresi, bildirimlerle sayılır) temettü bildirmezse son kârla zorunlu dağıtım yapılır.
--   * Halka arz: değer >= 100 Mn, şirket 7 günlük, >= 5 şube, temettü borcu yok; hisselerin %10-49'u adil fiyatın
--     0,8-1,2 katıyla satışa çıkar. Borsada alış en ucuz emirden doldurulur; her alış fiyatı yükseltir, her satış emri
--     düşürür (etki = min(%15, 8 x adet / toplam)); kâr/değer bildirimi fiyatı performansa göre kaydırır
--     (fiyat x (yeni adil / eski adil)^0,6, %10 adile çekim); fiyat adil fiyatın 0,25-4 katı arasında kalır.
--   * Hiçbir bakiye eksiye düşmez (check kısıtları); her para hareketi ticaret_defter'e çift taraflı yazılır
--     (tur 'ortaklik'); her yazma RPC'si idempotency anahtarı alır (ticaret_anahtar). Hisse toplamı (pay + satış emri)
--     her işlemden sonra hisse adedine eşit olmalı (ort_pay_kontrol), yani paylar toplamı %100'ü geçemez.
-- GÜVEN SINIRI: şirket değeri, kâr ve ciro istemciden gelir; sunucu yukarıdaki zaman/yaş/oran sınırlarıyla kırpar.
-- Hileli bir istemci az kâr bildirip az temettü ödeyebilir; ama sunucudaki para ve hisse hiçbir zaman yoktan oluşmaz.

-- ------------------------------------------------------------------
-- Tablolar. RLS açık, politika yok, yetki geri alındı: her şey security definer fonksiyonlarla olur.
-- ------------------------------------------------------------------
create table if not exists public.ort_sirket (
  user_id uuid primary key references auth.users on delete cascade,
  toplam_adet bigint not null default 1000000 check (toplam_adet between 1000 and 100000000),
  deger numeric(20,2) not null default 0 check (deger >= 0),
  bildirilen numeric(20,2) not null default 0 check (bildirilen >= 0),
  ciro numeric(20,2) not null default 0 check (ciro >= 0),
  kar numeric(20,2) not null default 0,
  borc numeric(20,2) not null default 0 check (borc >= 0),
  sube int not null default 0 check (sube >= 0),
  sektor int not null default 0 check (sektor >= 0),
  degerleme numeric(20,2) not null default 0 check (degerleme >= 0),
  fiyat numeric(18,4) not null default 0 check (fiyat >= 0),
  halka_acik boolean not null default false,
  temettu_orani numeric(4,3) not null default 0.3 check (temettu_orani between 0 and 0.6),
  temettu_borcu numeric(18,2) not null default 0 check (temettu_borcu >= 0),
  temettu_zaman timestamptz,
  toplam_temettu numeric(20,2) not null default 0 check (toplam_temettu >= 0),
  aktif_sn int not null default 0 check (aktif_sn >= 0),
  holding uuid,
  kontrol uuid not null,
  kontrol_degisti timestamptz not null default now() - interval '30 days',
  bildirim timestamptz not null default now(),
  gun date not null default current_date,
  gunluk_alim numeric(20,2) not null default 0 check (gunluk_alim >= 0),
  created_at timestamptz not null default now()
);

-- Hisse sahipliği (kurucu dahil). sahip FK değil: hesap silinince tetikleyici payı kurucuya döndürür.
create table if not exists public.ort_pay (
  sirket uuid not null references public.ort_sirket on delete cascade,
  sahip uuid not null,
  adet bigint not null check (adet > 0),
  alindi timestamptz,
  primary key (sirket, sahip)
);
create index if not exists ort_pay_sahip on public.ort_pay (sahip);

-- Borsa satış emri (hisse emanette, satıcıya aittir). arz: halka arz emri (fiyatı talebe göre güncellenir).
create table if not exists public.ort_emir (
  id bigserial primary key,
  sirket uuid not null references public.ort_sirket on delete cascade,
  satici uuid not null,
  adet bigint not null check (adet > 0),
  fiyat numeric(18,4) not null check (fiyat > 0),
  arz boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists ort_emir_sirket on public.ort_emir (sirket, fiyat, id);
create index if not exists ort_emir_satici on public.ort_emir (satici);

create table if not exists public.ort_teklif (
  id bigserial primary key,
  tur text not null check (tur in ('pay', 'birlesme')),
  sirket uuid not null,
  alici uuid not null,
  satici uuid not null,
  adet bigint not null check (adet > 0),
  fiyat numeric(18,4) not null default 0 check (fiyat >= 0),
  karsi_fiyat numeric(18,4),
  prim numeric(4,3) not null default 0 check (prim between 0 and 0.3),
  emanet numeric(18,2) not null default 0 check (emanet >= 0),
  durum text not null default 'bekliyor' check (durum in ('bekliyor', 'karsi', 'kabul', 'ret', 'geri', 'sure', 'dustu')),
  mesaj text not null default '',
  son timestamptz not null,
  created_at timestamptz not null default now(),
  guncellendi timestamptz not null default now(),
  check (alici <> satici)
);
create index if not exists ort_teklif_alici on public.ort_teklif (alici, durum);
create index if not exists ort_teklif_satici on public.ort_teklif (satici, durum);

-- Olaylar (bildirim + istemci muhasebesi bunları bir kez okur).
-- tur: teklif, karsi, ret, geri, sure, pay_satis, birlesme, temettu, zorunlu_temettu, oran, holding, kontrol,
--      halka_arz, borsa, kapandi
create table if not exists public.ort_hareket (
  id bigserial primary key,
  tur text not null,
  sirket uuid,
  kimden uuid,
  kime uuid,
  adet bigint not null default 0,
  tutar numeric(18,2) not null default 0 check (tutar >= 0),
  fiyat numeric(18,4) not null default 0,
  zaman timestamptz not null default now()
);
create index if not exists ort_hareket_kimden on public.ort_hareket (kimden, id);
create index if not exists ort_hareket_kime on public.ort_hareket (kime, id);
create index if not exists ort_hareket_sirket on public.ort_hareket (sirket, tur, zaman);

-- Hisse fiyatı geçmişi (şirket başına en çok 60 nokta).
create table if not exists public.ort_fiyat (
  id bigserial primary key,
  sirket uuid not null references public.ort_sirket on delete cascade,
  fiyat numeric(18,4) not null check (fiyat >= 0),
  zaman timestamptz not null default now()
);
create index if not exists ort_fiyat_sirket on public.ort_fiyat (sirket, id);

do $$
declare t text;
begin
  foreach t in array array['ort_sirket','ort_pay','ort_emir','ort_teklif','ort_hareket','ort_fiyat'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
revoke all on sequence public.ort_emir_id_seq, public.ort_teklif_id_seq, public.ort_hareket_id_seq, public.ort_fiyat_id_seq
  from anon, authenticated;

-- ------------------------------------------------------------------
-- Saf formüller (lib/ownership.dart ile aynı).
-- ------------------------------------------------------------------
create or replace function public.ort_degerleme(p_deger numeric, p_kar numeric)
returns numeric language sql immutable as $$
  select round(greatest(0, p_deger) + least(greatest(0, p_kar) * 24, greatest(0, p_deger) * 1.5), 2)
$$;

-- Doğrulanmış değer: bildirilen, zaman ve hesap yaşı tavanlarının en küçüğü. p_onceki null = ilk bildirim.
create or replace function public.ort_dogrula(p_bildirilen numeric, p_onceki numeric, p_saat numeric, p_yas_gun numeric)
returns numeric language sql immutable as $$
  select round(greatest(0, least(
    greatest(0, p_bildirilen),
    10000000 * power(2::numeric, least(greatest(p_yas_gun, 0), 90) / 3),
    case when p_onceki is null then 1e15
         else greatest(p_onceki, 1000000) * (1 + 0.25 * greatest(p_saat, 0) / 24) end)), 2)
$$;

-- İşlem sonrası fiyat: alış yükseltir, satış düşürür.
create or replace function public.ort_islem_fiyati(p_fiyat numeric, p_adet numeric, p_toplam numeric, p_alis boolean)
returns numeric language sql immutable as $$
  select round(p_fiyat * (1 + (case when p_alis then 1 else -1 end) * least(0.15, 8 * p_adet / greatest(p_toplam, 1))), 4)
$$;

-- Performans: değerleme değişince fiyat kısmen tepki verir ve adile çekilir.
create or replace function public.ort_performans(p_fiyat numeric, p_eski_adil numeric, p_yeni_adil numeric)
returns numeric language sql immutable as $$
  select case when p_eski_adil <= 0 or p_fiyat <= 0 then round(p_yeni_adil, 4)
    else round(0.9 * p_fiyat * power(greatest(p_yeni_adil, 0.0001) / p_eski_adil, 0.6) + 0.1 * p_yeni_adil, 4) end
$$;

create or replace function public.ort_fiyat_sinirla(p_fiyat numeric, p_adil numeric)
returns numeric language sql immutable as $$
  select round(least(greatest(p_fiyat, p_adil * 0.25), greatest(p_adil * 4, 0.0001)), 4)
$$;

-- ------------------------------------------------------------------
-- Yardımcılar (istemci çağıramaz).
-- ------------------------------------------------------------------
-- Adil hisse fiyatı: kendi değerlemesi + elindeki başka şirket paylarının (tek kademe) değerlemesi, hisse başına.
-- (Fiyatlama içindir; şirket değerinde paylar ayrıca özkaynak yöntemiyle sayılır, burada çifte sayım olmaz.)
create or replace function public.ort_adil(s ort_sirket)
returns numeric language sql stable set search_path = public as $$
  select (s.degerleme + coalesce((select sum(p.adet::numeric / o.toplam_adet * o.degerleme) from ort_pay p
                                   join ort_sirket o on o.user_id = p.sirket where p.sahip = s.user_id and p.sirket <> s.user_id), 0))
         / greatest(s.toplam_adet, 1)
$$;

create or replace function public.ort_ad(u uuid)
returns text language sql stable set search_path = public as $$ select coalesce((select name from companies where user_id = u), '?') $$;

create or replace function public.ort_yas_gun(u uuid)
returns numeric language sql stable set search_path = public as $$
  select extract(epoch from now() - coalesce((select created_at from profiles where user_id = u), now())) / 86400
$$;

-- Bir kişinin bir şirketteki toplam hissesi (pay + satış emrindeki).
create or replace function public.ort_adet(p_sirket uuid, p_sahip uuid)
returns bigint language sql stable set search_path = public as $$
  select coalesce((select adet from ort_pay where sirket = p_sirket and sahip = p_sahip), 0)
       + coalesce((select sum(adet) from ort_emir where sirket = p_sirket and satici = p_sahip), 0)::bigint
$$;

-- Hisse toplamı = hisse adedi (paylar %100'ü geçemez, eksik de olamaz).
create or replace function public.ort_pay_kontrol(p_sirket uuid)
returns void language plpgsql set search_path = public as $$
declare
  t bigint;
  n bigint;
begin
  select toplam_adet into t from ort_sirket where user_id = p_sirket;
  if t is null then return; end if;
  n := coalesce((select sum(adet) from ort_pay where sirket = p_sirket), 0) + coalesce((select sum(adet) from ort_emir where sirket = p_sirket), 0);
  if n <> t then raise exception 'ort:pay_tutarsiz'; end if;
end $$;

create or replace function public.ort_pay_ekle(p_sirket uuid, p_sahip uuid, p_adet bigint, p_kilit boolean)
returns void language plpgsql set search_path = public as $$
begin
  if p_adet <= 0 then return; end if;
  insert into ort_pay (sirket, sahip, adet, alindi) values (p_sirket, p_sahip, p_adet, case when p_kilit then now() end)
  on conflict (sirket, sahip) do update set adet = ort_pay.adet + excluded.adet,
     alindi = case when p_kilit then now() else ort_pay.alindi end;
end $$;

-- Paydan düşer. p_kilit_bak: 24 saatlik satış kilidini uygula.
create or replace function public.ort_pay_dus(p_sirket uuid, p_sahip uuid, p_adet bigint, p_kilit_bak boolean)
returns void language plpgsql set search_path = public as $$
declare
  p record;
begin
  select * into p from ort_pay where sirket = p_sirket and sahip = p_sahip for update;
  if p is null or p.adet < p_adet then raise exception 'ort:pay_yetersiz'; end if;
  if p_kilit_bak and p.alindi is not null and p.alindi > now() - interval '24 hours' and p_sahip <> p_sirket then
    raise exception 'ort:kilitli';
  end if;
  if p.adet = p_adet then
    delete from ort_pay where sirket = p_sirket and sahip = p_sahip;
  else
    update ort_pay set adet = adet - p_adet where sirket = p_sirket and sahip = p_sahip;
  end if;
end $$;

-- Para: ticaret hesabı ya da teklif emaneti arasında. Defter + (istenirse) hareket.
create or replace function public.ort_para(p_kaynak text, p_odeyen uuid, p_hedef text, p_alan uuid, p_teklif bigint, p_tutar numeric, p_ref text)
returns void language plpgsql set search_path = public as $$
declare
  x numeric := round(coalesce(p_tutar, 0), 2);
begin
  if x <= 0 then return; end if;
  if p_kaynak = 'hesap' then
    update ticaret_hesap set bakiye = bakiye - x where user_id = p_odeyen;   -- check (bakiye >= 0) eksiye izin vermez
    if not found then raise exception 'ort:bakiye_yetersiz'; end if;
  else
    update ort_teklif set emanet = emanet - x where id = p_teklif;
  end if;
  if p_hedef = 'hesap' then
    perform tic_hesap_ac(p_alan);
    update ticaret_hesap set bakiye = bakiye + x where user_id = p_alan;
  else
    update ort_teklif set emanet = emanet + x where id = p_teklif;
  end if;
  perform tic_defter('ortaklik',
                     case p_hedef when 'hesap' then 'hesap:' || p_alan else 'ortteklif:' || p_teklif end,
                     case p_kaynak when 'hesap' then 'hesap:' || p_odeyen else 'ortteklif:' || p_teklif end,
                     'TL', x, coalesce(p_ref, ''));
end $$;

create or replace function public.ort_hareket_yaz(p_tur text, p_sirket uuid, p_kimden uuid, p_kime uuid, p_adet bigint, p_tutar numeric, p_fiyat numeric)
returns void language sql set search_path = public as $$
  insert into ort_hareket (tur, sirket, kimden, kime, adet, tutar, fiyat)
  values (p_tur, p_sirket, p_kimden, p_kime, coalesce(p_adet, 0), round(greatest(coalesce(p_tutar, 0), 0), 2), coalesce(p_fiyat, 0))
$$;

create or replace function public.ort_fiyat_yaz(p_sirket uuid, p_fiyat numeric)
returns void language plpgsql set search_path = public as $$
begin
  insert into ort_fiyat (sirket, fiyat) values (p_sirket, p_fiyat);
  delete from ort_fiyat where sirket = p_sirket and id <= (select id from ort_fiyat where sirket = p_sirket order by id desc offset 60 limit 1);
end $$;

-- Şirket satırını getirir (kilitlemeden) ya da hata.
create or replace function public.ort_sirket_bul(u uuid)
returns ort_sirket language plpgsql stable set search_path = public as $$
declare
  s ort_sirket;
begin
  select * into s from ort_sirket where user_id = u;
  if s.user_id is null or not exists (select 1 from companies where user_id = u) then raise exception 'ort:sirket_yok'; end if;
  return s;
end $$;

-- Şirket satırlarını kimlik sırasıyla kilitler (hesaplardan SONRA çağrılır).
create or replace function public.ort_sirket_kilitle(a uuid, b uuid default null)
returns void language sql set search_path = public as $$
  select 1 from ort_sirket where user_id in (a, b) order by user_id for update
$$;

-- Kontrol: %50'den fazla hisse (pay + emir) tutan; yoksa kurucu. Değişirse zaman ve olay yazılır, holding bağı düşer.
create or replace function public.ort_kontrol_guncelle(p_sirket uuid)
returns void language plpgsql set search_path = public as $$
declare
  s record;
  k uuid;
begin
  select * into s from ort_sirket where user_id = p_sirket;
  select x.sahip into k from (
    select sahip, sum(adet) a from (select sahip, adet from ort_pay where sirket = p_sirket
                                    union all select satici, adet from ort_emir where sirket = p_sirket) y group by sahip) x
   where x.a * 2 > s.toplam_adet limit 1;
  k := coalesce(k, p_sirket);
  if k <> s.kontrol then
    update ort_sirket set kontrol = k, kontrol_degisti = now(),
           holding = case when holding = k then holding else null end where user_id = p_sirket;
    perform ort_hareket_yaz('kontrol', p_sirket, s.kontrol, k, 0, 0, 0);
    perform ort_hareket_yaz('kontrol', p_sirket, k, p_sirket, 0, 0, 0);
  end if;
end $$;

-- Alım sonrası kontrol el değiştirecekse bekleme süresi (3 gün).
create or replace function public.ort_kontrol_bekleme(p_sirket uuid, p_alici uuid, p_ek bigint)
returns void language plpgsql stable set search_path = public as $$
declare
  s record;
begin
  select * into s from ort_sirket where user_id = p_sirket;
  if s.kontrol <> p_alici and (ort_adet(p_sirket, p_alici) + p_ek) * 2 > s.toplam_adet
     and s.kontrol_degisti > now() - interval '3 days' then
    raise exception 'ort:bekleme';
  end if;
end $$;

-- Döngüsel sahiplik: p_hedef şirketi (doğrudan ya da dolaylı) p_alici'nin şirketinin sahibi mi?
create or replace function public.ort_dongu(p_alici uuid, p_hedef uuid)
returns boolean language sql stable set search_path = public as $$
  with recursive yukari(u, d) as (
    select p_alici, 0
    union
    select x.sahip, y.d + 1
      from (select sirket, sahip from ort_pay union all select sirket, satici from ort_emir) x
      join yukari y on x.sirket = y.u where x.sahip <> x.sirket and y.d < 8
  )
  select exists (select 1 from yukari where u = p_hedef and d > 0)
$$;

-- Günlük alım sınırı (alıcının şirket satırı kilitli olmalı).
create or replace function public.ort_gunluk(p_kim uuid, p_tutar numeric)
returns void language plpgsql set search_path = public as $$
declare
  s record;
begin
  select * into s from ort_sirket where user_id = p_kim;
  if s.gun <> current_date then
    update ort_sirket set gun = current_date, gunluk_alim = 0 where user_id = p_kim;
    s.gunluk_alim := 0;
  end if;
  if s.gunluk_alim + p_tutar > greatest(5000000, s.deger * 0.5) then raise exception 'ort:gunluk_sinir'; end if;
  update ort_sirket set gunluk_alim = gunluk_alim + round(p_tutar, 2) where user_id = p_kim;
end $$;

-- Süresi dolan teklifleri kapatır (emanet alıcıya döner). Hesaplar burada kilitlenir.
create or replace function public.ort_teklif_temizle(p_kim uuid)
returns void language plpgsql set search_path = public as $$
declare
  t record;
begin
  for t in select id, alici, satici from ort_teklif where p_kim in (alici, satici) and durum in ('bekliyor', 'karsi') and son < now() order by id loop
    perform tic_kilitle(t.alici, t.satici);
    select * into t from ort_teklif where id = t.id for update;
    if t.durum not in ('bekliyor', 'karsi') then continue; end if;
    perform ort_para('teklif', t.alici, 'hesap', t.alici, t.id, t.emanet, 'ort:' || t.id || ':sure');
    update ort_teklif set durum = 'sure', guncellendi = now() where id = t.id;
    perform ort_hareket_yaz('sure', t.sirket, t.satici, t.alici, t.adet, t.emanet, t.fiyat);
  end loop;
end $$;

-- Dış ortakların hesaplarını ve kurucuyu kimlik sırasıyla kilitler (temettü öncesi).
create or replace function public.ort_ortak_kilitle(p_sirket uuid)
returns void language plpgsql set search_path = public as $$
declare
  u uuid;
begin
  for u in select distinct x from (select sahip x from ort_pay where sirket = p_sirket union select satici from ort_emir where sirket = p_sirket
                                   union select p_sirket) y order by x loop
    perform tic_hesap_ac(u);
  end loop;
  perform 1 from ticaret_hesap where user_id in (select sahip from ort_pay where sirket = p_sirket union select satici from ort_emir where sirket = p_sirket
                                                  union select p_sirket) order by user_id for update;
end $$;

-- Temettü ödemesi: dış ortaklara pay oranıyla (önce eski borç). Hesaplar ve şirket satırı kilitli olmalı. Ödeneni döner.
create or replace function public.ort_temettu_ode(p_sirket uuid, p_toplam numeric, p_tur text)
returns numeric language plpgsql set search_path = public as $$
declare
  s record;
  dis_adet numeric;
  gereken numeric;
  b numeric;
  odenecek numeric;
  odenen numeric := 0;
  x numeric;
  h record;
begin
  select * into s from ort_sirket where user_id = p_sirket;
  select coalesce(sum(a), 0) into dis_adet from (
    select sahip, adet a from ort_pay where sirket = p_sirket and sahip <> p_sirket
    union all select satici, adet from ort_emir where sirket = p_sirket and satici <> p_sirket) y;
  if dis_adet <= 0 then
    update ort_sirket set temettu_borcu = 0 where user_id = p_sirket;
    return 0;
  end if;
  gereken := round(greatest(p_toplam, 0) * dis_adet / s.toplam_adet, 2) + s.temettu_borcu;
  select bakiye into b from ticaret_hesap where user_id = p_sirket;
  odenecek := least(coalesce(b, 0), gereken);
  for h in select sahip, sum(a) a from (
             select sahip, adet a from ort_pay where sirket = p_sirket and sahip <> p_sirket
             union all select satici, adet from ort_emir where sirket = p_sirket and satici <> p_sirket) y
           group by sahip order by sahip loop
    x := floor(odenecek * h.a / dis_adet * 100) / 100;
    if x > 0 then
      perform ort_para('hesap', p_sirket, 'hesap', h.sahip, null, x, 'ort:temettu:' || p_sirket);
      perform ort_hareket_yaz(p_tur, p_sirket, p_sirket, h.sahip, h.a::bigint, x, 0);
      odenen := round(odenen + x, 2);
    end if;
  end loop;
  update ort_sirket set temettu_borcu = round(gereken - odenen, 2), toplam_temettu = toplam_temettu + odenen where user_id = p_sirket;
  return odenen;
end $$;

create or replace function public.ort_sirket_json(s ort_sirket, p_kim uuid, p_detay boolean)
returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', s.user_id, 'ad', ort_ad(s.user_id), 'il', coalesce((select province from companies where user_id = s.user_id), 0),
    'toplam_adet', s.toplam_adet, 'deger', s.deger, 'degerleme', s.degerleme, 'adil', round(ort_adil(s), 4), 'bilesik', round(ort_adil(s) * s.toplam_adet, 2), 'fiyat', s.fiyat,
    'ciro', s.ciro, 'kar', s.kar, 'borc', s.borc, 'sube', s.sube, 'sektor', s.sektor, 'halka_acik', s.halka_acik,
    'temettu_orani', s.temettu_orani, 'temettu_borcu', s.temettu_borcu, 'toplam_temettu', s.toplam_temettu,
    'kontrol', s.kontrol, 'kontrol_ad', ort_ad(s.kontrol), 'holding', s.holding,
    'holding_ad', case when s.holding is null then '' else ort_ad(s.holding) end,
    'kurucu_adet', ort_adet(s.user_id, s.user_id), 'benim_adet', ort_adet(s.user_id, p_kim),
    'kilit', (select alindi + interval '24 hours' from ort_pay where sirket = s.user_id and sahip = p_kim and alindi > now() - interval '24 hours'),
    'kontrol_bekleme', case when s.kontrol_degisti > now() - interval '3 days' then s.kontrol_degisti + interval '3 days' end,
    'uygun', s.created_at <= now() - interval '3 days' and s.deger >= 5000000,
    'yas_gun', round(extract(epoch from now() - s.created_at) / 86400, 1),
    'ortaklar', case when p_detay then coalesce((select jsonb_agg(jsonb_build_object('id', x.sahip, 'ad', ort_ad(x.sahip), 'adet', x.a) order by x.a desc)
        from (select sahip, sum(adet) a from (select sahip, adet from ort_pay where sirket = s.user_id
              union all select satici, adet from ort_emir where sirket = s.user_id) y group by sahip order by 2 desc limit 12) x), '[]'::jsonb)
      else '[]'::jsonb end,
    'gecmis', case when p_detay then coalesce((select jsonb_agg(f.fiyat order by f.id) from ort_fiyat f where f.sirket = s.user_id), '[]'::jsonb)
      else '[]'::jsonb end,
    'emirler', case when p_detay then coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'fiyat', e.fiyat, 'adet', e.adet, 'arz', e.arz,
        'benim', e.satici = p_kim) order by e.fiyat, e.id) from (select * from ort_emir where sirket = s.user_id order by fiyat, id limit 10) e), '[]'::jsonb)
      else '[]'::jsonb end,
    'satista', coalesce((select sum(adet) from ort_emir where sirket = s.user_id), 0),
    'en_ucuz', (select min(fiyat) from ort_emir where sirket = s.user_id),
    'temettu_30', coalesce((select sum(tutar) from ort_hareket where sirket = s.user_id and tur in ('temettu', 'zorunlu_temettu')
                                                              and zaman > now() - interval '30 days'), 0),
    'degisim', coalesce((select s.fiyat / nullif(f.fiyat, 0) - 1 from ort_fiyat f where f.sirket = s.user_id
                           and f.zaman > now() - interval '24 hours' order by f.id limit 1), 0))
$$;

create or replace function public.ort_teklif_json(t ort_teklif, p_kim uuid)
returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object('id', t.id, 'tur', t.tur, 'sirket', t.sirket, 'sirket_ad', ort_ad(t.sirket),
    'alici', t.alici, 'alici_ad', ort_ad(t.alici), 'satici', t.satici, 'satici_ad', ort_ad(t.satici),
    'adet', t.adet, 'fiyat', t.fiyat, 'karsi_fiyat', t.karsi_fiyat, 'prim', t.prim, 'emanet', t.emanet,
    'toplam_adet', (select toplam_adet from ort_sirket where user_id = t.sirket),
    'durum', t.durum, 'mesaj', t.mesaj, 'son', t.son, 'gelen', t.satici = p_kim)
$$;

-- ------------------------------------------------------------------
-- RPC'ler (giriş yapmış oyuncu).
-- ------------------------------------------------------------------

-- Değerleme verisi bildirimi (4 dk'da bir). İlk bildirimde hisse defteri açılır (1.000.000 hisse kurucuda).
create or replace function public.ortaklik_bildir(p_deger numeric, p_ciro numeric, p_kar numeric, p_borc numeric, p_sube int, p_sektor int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  s ort_sirket;
  yeni boolean := false;
  d numeric;
  kr numeric;
  eski_adil numeric;
  yeni_adil numeric;
  fyt numeric;
  aktif int;
  dis boolean;
begin
  perform tic_deger(kim);
  if p_deger is null or p_ciro is null or p_kar is null or p_borc is null or p_deger < 0 or p_ciro < 0 or p_borc < 0
     or p_deger > 1e15 or p_ciro > 1e15 or abs(p_kar) > 1e15 then
    raise exception 'ort:veri_gecersiz';
  end if;
  select * into s from ort_sirket where user_id = kim;
  if s.user_id is null then
    d := ort_dogrula(p_deger, null, 0, ort_yas_gun(kim));
    kr := least(greatest(p_kar, -d * 0.25), d * 0.25);
    insert into ort_sirket (user_id, deger, bildirilen, ciro, kar, borc, sube, sektor, degerleme, fiyat, kontrol)
    values (kim, d, round(p_deger, 2), round(least(p_ciro, d * 3 + 10000000), 2), round(kr, 2), round(p_borc, 2),
            least(greatest(coalesce(p_sube, 0), 0), 5000), least(greatest(coalesce(p_sektor, 0), 0), 99),
            ort_degerleme(d, kr), 0, kim)
    on conflict (user_id) do nothing;
    if found then
      update ort_sirket set fiyat = round(ort_adil(ort_sirket), 4) where user_id = kim;
      insert into ort_pay (sirket, sahip, adet) values (kim, kim, 1000000);
      return jsonb_build_object('durum', 'yeni', 'deger', d);
    end if;
    select * into s from ort_sirket where user_id = kim;
  end if;
  if s.bildirim > now() - interval '4 minutes' then
    return jsonb_build_object('durum', 'ayni', 'deger', s.deger);
  end if;
  aktif := s.aktif_sn + least(600, floor(extract(epoch from now() - s.bildirim)))::int;
  dis := exists (select 1 from ort_pay where sirket = kim and sahip <> kim) or exists (select 1 from ort_emir where sirket = kim and satici <> kim);
  -- Zorunlu temettü gerekecekse önce hesaplar (kilit sırası: hesaplar, sonra şirket).
  if dis and aktif >= 3 * 1800 then perform ort_ortak_kilitle(kim); end if;
  select * into s from ort_sirket where user_id = kim for update;
  if s.bildirim > now() - interval '4 minutes' then
    return jsonb_build_object('durum', 'ayni', 'deger', s.deger);
  end if;
  d := ort_dogrula(p_deger, s.deger, extract(epoch from now() - s.bildirim) / 3600, ort_yas_gun(kim));
  kr := least(greatest(p_kar, -d * 0.25), d * 0.25);
  eski_adil := ort_adil(s);
  update ort_sirket set deger = d, bildirilen = round(p_deger, 2), ciro = round(least(p_ciro, d * 3 + 10000000), 2),
         kar = round(kr, 2), borc = round(p_borc, 2), sube = least(greatest(coalesce(p_sube, 0), 0), 5000),
         sektor = least(greatest(coalesce(p_sektor, 0), 0), 99), degerleme = ort_degerleme(d, kr), bildirim = now(), aktif_sn = aktif
   where user_id = kim returning * into s;
  yeni_adil := ort_adil(s);
  fyt := case when s.halka_acik then ort_fiyat_sinirla(ort_performans(s.fiyat, eski_adil, yeni_adil), yeni_adil) else round(yeni_adil, 4) end;
  update ort_sirket set fiyat = fyt where user_id = kim;
  if s.halka_acik then
    update ort_emir set fiyat = greatest(fyt, 0.0001) where sirket = kim and arz;
    perform ort_fiyat_yaz(kim, fyt);
  end if;
  if dis and aktif >= 3 * 1800 then
    perform ort_temettu_ode(kim, s.temettu_orani * greatest(0, kr), 'zorunlu_temettu');
    update ort_sirket set aktif_sn = 0, temettu_zaman = now() where user_id = kim;
  elsif not dis then
    update ort_sirket set aktif_sn = 0 where user_id = kim;
  end if;
  return jsonb_build_object('durum', 'tamam', 'deger', d, 'degerleme', s.degerleme, 'fiyat', fyt, 'sinirlandi', d < round(p_deger, 2));
end $$;

-- Benim durumum: şirketim (ortaklar), paylarım (iştirak/bağlı ortaklık), teklifler, emirler, yeni hareketler, bakiye.
create or replace function public.ortaklik_durum(p_sonra bigint default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  perform ort_teklif_temizle(kim);
  return jsonb_build_object(
    'bakiye', coalesce((select bakiye from ticaret_hesap where user_id = kim), 0),
    'sirketim', (select ort_sirket_json(s, kim, true) from ort_sirket s where s.user_id = kim),
    'paylarim', coalesce((select jsonb_agg(ort_sirket_json(s, kim, false) order by s.deger desc) from ort_sirket s
                          where s.user_id <> kim and (exists (select 1 from ort_pay p where p.sirket = s.user_id and p.sahip = kim)
                                                   or exists (select 1 from ort_emir e where e.sirket = s.user_id and e.satici = kim))), '[]'::jsonb),
    'teklifler', coalesce((select jsonb_agg(ort_teklif_json(t, kim) order by t.id desc) from (select * from ort_teklif
                           where kim in (alici, satici) and (durum in ('bekliyor', 'karsi') or guncellendi > now() - interval '3 days')
                           order by id desc limit 30) t), '[]'::jsonb),
    'emirlerim', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'sirket', e.sirket, 'sirket_ad', ort_ad(e.sirket), 'adet', e.adet,
                           'fiyat', e.fiyat, 'arz', e.arz) order by e.id) from ort_emir e where e.satici = kim), '[]'::jsonb),
    'hareketler', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'tur', h.tur, 'sirket', h.sirket, 'sirket_ad', ort_ad(h.sirket),
                            'karsi_ad', ort_ad(case when h.kime = kim then h.kimden else h.kime end), 'adet', h.adet, 'tutar', h.tutar,
                            'fiyat', h.fiyat, 'gelen', h.kime = kim, 'zaman', h.zaman) order by h.id)
                            from (select * from ort_hareket where id > coalesce(p_sonra, 0) and kim in (kimden, kime) order by id limit 200) h), '[]'::jsonb));
end $$;

-- Gerçek oyuncu şirketleri (değerlemeyle). p_arama: ad içinde; p_halka: yalnız halka açık.
create or replace function public.ortaklik_sirketler(p_arama text default null, p_halka boolean default false)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  return jsonb_build_object('sirketler', coalesce((
    select jsonb_agg(ort_sirket_json(s, kim, false) order by s.deger desc)
      from (select o.* from ort_sirket o join companies c on c.user_id = o.user_id
             where o.user_id <> kim and o.deger >= 1000000
               and (not coalesce(p_halka, false) or o.halka_acik)
               and (p_arama is null or p_arama = '' or c.name ilike '%' || replace(replace(left(p_arama, 20), '%', ''), '_', '') || '%')
             order by o.deger desc limit 50) s), '[]'::jsonb));
end $$;

-- Tek şirketin değerleme ayrıntısı (ortaklar, fiyat geçmişi, satış emirleri).
create or replace function public.ortaklik_degerleme(p_sirket uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  s ort_sirket;
begin
  s := ort_sirket_bul(p_sirket);
  return ort_sirket_json(s, kim, true);
end $$;

-- Pay satın alma teklifi (p_satici: kurucu ya da başka bir ortak). Tutar emanete alınır.
create or replace function public.pay_teklif_ver(p_anahtar text, p_sirket uuid, p_satici uuid, p_adet bigint, p_fiyat numeric, p_mesaj text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
  a ort_sirket;
  tutar numeric;
  msj text;
  tid bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_teklif');
  if r is not null then return r; end if;
  perform tic_deger(kim);
  if p_satici is null or p_satici = kim or p_sirket is null or p_sirket = kim then raise exception 'ort:kendine'; end if;
  msj := tic_metin(p_mesaj, 120);
  perform ort_teklif_temizle(kim);
  s := ort_sirket_bul(p_sirket);
  a := ort_sirket_bul(kim);
  if a.deger < 20000000 then raise exception 'ort:deger_yetersiz'; end if;
  if ort_yas_gun(kim) < 3 then raise exception 'ort:yeni_hesap'; end if;
  if s.created_at > now() - interval '3 days' then raise exception 'ort:hedef_yeni'; end if;
  if s.deger < 5000000 then raise exception 'ort:hedef_kucuk'; end if;
  if p_adet is null or p_adet < 1 or p_adet > s.toplam_adet then raise exception 'ort:adet_gecersiz'; end if;
  if coalesce((select adet from ort_pay where sirket = p_sirket and sahip = p_satici), 0) < p_adet then raise exception 'ort:pay_yetersiz'; end if;
  if p_fiyat is null or p_fiyat < ort_adil(s) * 0.5 or p_fiyat > ort_adil(s) * 3 then raise exception 'ort:fiyat_bandi'; end if;
  if ort_dongu(kim, p_sirket) then raise exception 'ort:dongusel'; end if;
  perform ort_kontrol_bekleme(p_sirket, kim, p_adet);
  if (select count(*) from ort_teklif where alici = kim and durum in ('bekliyor', 'karsi')) >= 5 then raise exception 'ort:teklif_sinir'; end if;
  if exists (select 1 from ort_teklif where alici = kim and sirket = p_sirket and satici = p_satici and durum in ('bekliyor', 'karsi')) then
    raise exception 'ort:zaten_var';
  end if;
  tutar := round(p_adet * p_fiyat, 2);
  perform tic_kilitle(kim);
  perform ort_sirket_kilitle(kim);
  if coalesce((select bakiye from ticaret_hesap where user_id = kim), 0) < tutar then raise exception 'ort:bakiye_yetersiz'; end if;
  perform ort_gunluk(kim, tutar);
  insert into ort_teklif (tur, sirket, alici, satici, adet, fiyat, mesaj, son)
  values ('pay', p_sirket, kim, p_satici, p_adet, round(p_fiyat, 4), msj, now() + interval '48 hours') returning id into tid;
  perform ort_para('hesap', kim, 'teklif', null, tid, tutar, 'ort:' || tid || ':emanet');
  perform ort_hareket_yaz('teklif', p_sirket, kim, p_satici, p_adet, tutar, p_fiyat);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'teklif', tid, 'tutar', tutar,
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Birleşme önerisi: çağıran (A), hedef şirketi (B) hisse takasıyla bünyesine alır. Prim %0-30.
create or replace function public.birlesme_teklif(p_anahtar text, p_sirket uuid, p_prim numeric, p_mesaj text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  a ort_sirket;
  b ort_sirket;
  tid bigint;
  msj text;
  adet bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_birlesme');
  if r is not null then return r; end if;
  perform tic_deger(kim);
  if p_sirket is null or p_sirket = kim then raise exception 'ort:kendine'; end if;
  msj := tic_metin(p_mesaj, 120);
  perform ort_teklif_temizle(kim);
  a := ort_sirket_bul(kim);
  b := ort_sirket_bul(p_sirket);
  if a.deger < 20000000 or b.deger < 5000000 then raise exception 'ort:deger_yetersiz'; end if;
  if ort_yas_gun(kim) < 3 then raise exception 'ort:yeni_hesap'; end if;
  if b.created_at > now() - interval '3 days' or a.created_at > now() - interval '3 days' then raise exception 'ort:hedef_yeni'; end if;
  if p_prim is null or p_prim < 0 or p_prim > 0.3 then raise exception 'ort:prim_gecersiz'; end if;
  if exists (select 1 from ort_pay where sirket = p_sirket and sahip not in (p_sirket, kim)) or exists (select 1 from ort_emir where sirket = p_sirket) then
    raise exception 'ort:birlesme_sart';
  end if;
  if ort_dongu(kim, p_sirket) then raise exception 'ort:dongusel'; end if;
  perform ort_kontrol_bekleme(p_sirket, kim, b.toplam_adet);
  adet := coalesce((select p.adet from ort_pay p where p.sirket = p_sirket and p.sahip = p_sirket), 0);
  if adet <= 0 then raise exception 'ort:pay_yetersiz'; end if;
  if (select count(*) from ort_teklif where alici = kim and durum in ('bekliyor', 'karsi')) >= 5 then raise exception 'ort:teklif_sinir'; end if;
  if exists (select 1 from ort_teklif where alici = kim and sirket = p_sirket and durum in ('bekliyor', 'karsi')) then raise exception 'ort:zaten_var'; end if;
  insert into ort_teklif (tur, sirket, alici, satici, adet, prim, mesaj, son)
  values ('birlesme', p_sirket, kim, p_sirket, adet, round(p_prim, 3), msj, now() + interval '48 hours') returning id into tid;
  perform ort_hareket_yaz('teklif', p_sirket, kim, p_sirket, adet, 0, 0);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'teklif', tid));
end $$;

-- Karşı teklif (yalnız satıcı, pay teklifinde).
create or replace function public.pay_teklif_karsi(p_anahtar text, p_teklif bigint, p_fiyat numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  t ort_teklif;
  s ort_sirket;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_karsi');
  if r is not null then return r; end if;
  perform ort_teklif_temizle(kim);
  select * into t from ort_teklif where id = p_teklif for update;
  if t.id is null or t.satici <> kim then raise exception 'ort:yetki_yok'; end if;
  if t.tur <> 'pay' or t.durum <> 'bekliyor' then raise exception 'ort:teklif_kapali'; end if;
  s := ort_sirket_bul(t.sirket);
  if p_fiyat is null or p_fiyat < ort_adil(s) * 0.5 or p_fiyat > ort_adil(s) * 3 then raise exception 'ort:fiyat_bandi'; end if;
  update ort_teklif set karsi_fiyat = round(p_fiyat, 4), durum = 'karsi', son = now() + interval '48 hours', guncellendi = now() where id = t.id;
  perform ort_hareket_yaz('karsi', t.sirket, kim, t.alici, t.adet, round(t.adet * p_fiyat, 2), p_fiyat);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Kabul: satıcı bekleyen teklifi ya da alıcı karşı teklifi kabul eder. Hisse ve para aynı işlemde el değiştirir.
create or replace function public.pay_teklif_kabul(p_anahtar text, p_teklif bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  t ort_teklif;
  a ort_sirket;
  b ort_sirket;
  fyt numeric;
  tutar numeric;
  fark numeric;
  yeni bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_kabul');
  if r is not null then return r; end if;
  perform ort_teklif_temizle(kim);
  select * into t from ort_teklif where id = p_teklif;
  if t.id is null or kim not in (t.alici, t.satici) then raise exception 'ort:yetki_yok'; end if;
  perform tic_kilitle(t.alici, t.satici);
  perform ort_sirket_kilitle(t.alici, t.sirket);
  select * into t from ort_teklif where id = p_teklif for update;
  if t.durum not in ('bekliyor', 'karsi') then raise exception 'ort:teklif_kapali'; end if;
  if not exists (select 1 from companies where user_id = t.alici) or not exists (select 1 from companies where user_id = t.sirket) then
    raise exception 'ort:sirket_yok';
  end if;
  if ort_dongu(t.alici, t.sirket) then raise exception 'ort:dongusel'; end if;

  if t.tur = 'birlesme' then
    if kim <> t.satici or t.durum <> 'bekliyor' then raise exception 'ort:yetki_yok'; end if;
    select * into a from ort_sirket where user_id = t.alici;
    select * into b from ort_sirket where user_id = t.sirket;
    if exists (select 1 from ort_pay where sirket = t.sirket and sahip not in (t.sirket, t.alici)) or exists (select 1 from ort_emir where sirket = t.sirket) then
      raise exception 'ort:birlesme_sart';
    end if;
    perform ort_kontrol_bekleme(t.sirket, t.alici, b.toplam_adet);
    t.adet := coalesce((select adet from ort_pay where sirket = t.sirket and sahip = t.sirket), 0);
    if t.adet <= 0 then raise exception 'ort:pay_yetersiz'; end if;
    -- Kurucunun B payının değeri (primli) karşılığı yeni A hissesi.
    yeni := round(a.toplam_adet * ort_adil(b) * b.toplam_adet * (1 + t.prim) * t.adet / b.toplam_adet / greatest(ort_adil(a) * a.toplam_adet, 1));
    if yeni < 1 or a.toplam_adet + yeni > 100000000 then raise exception 'ort:birlesme_oran'; end if;
    perform ort_pay_dus(t.sirket, t.sirket, t.adet, false);
    perform ort_pay_ekle(t.sirket, t.alici, t.adet, true);
    update ort_sirket set toplam_adet = toplam_adet + yeni where user_id = t.alici;
    perform ort_kontrol_bekleme(t.alici, t.satici, yeni);
    perform ort_pay_ekle(t.alici, t.satici, yeni, true);
    update ort_sirket set holding = t.alici where user_id = t.sirket;
    perform ort_kontrol_guncelle(t.sirket);
    perform ort_kontrol_guncelle(t.alici);
    update ort_teklif set durum = 'kabul', guncellendi = now() where id = t.id;
    perform ort_hareket_yaz('birlesme', t.sirket, t.satici, t.alici, t.adet, 0, 0);
    perform ort_hareket_yaz('birlesme', t.alici, t.alici, t.satici, yeni, 0, 0);
    perform ort_pay_kontrol(t.sirket);
    perform ort_pay_kontrol(t.alici);
    return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'tur', 'birlesme', 'yeni_adet', yeni));
  end if;

  if t.durum = 'bekliyor' and kim = t.satici then
    fyt := t.fiyat;
  elsif t.durum = 'karsi' and kim = t.alici then
    fyt := t.karsi_fiyat;
  else
    raise exception 'ort:yetki_yok';
  end if;
  tutar := round(t.adet * fyt, 2);
  fark := tutar - t.emanet;
  if fark > 0 then
    if coalesce((select bakiye from ticaret_hesap where user_id = t.alici), 0) < fark then raise exception 'ort:bakiye_yetersiz'; end if;
    perform ort_gunluk(t.alici, fark);
    perform ort_para('hesap', t.alici, 'teklif', null, t.id, fark, 'ort:' || t.id || ':fark');
  elsif fark < 0 then
    perform ort_para('teklif', t.alici, 'hesap', t.alici, t.id, -fark, 'ort:' || t.id || ':iade');
  end if;
  perform ort_kontrol_bekleme(t.sirket, t.alici, t.adet);
  perform ort_pay_dus(t.sirket, t.satici, t.adet, true);
  perform ort_pay_ekle(t.sirket, t.alici, t.adet, true);
  perform ort_para('teklif', t.alici, 'hesap', t.satici, t.id, tutar, 'ort:' || t.id || ':odeme');
  update ort_teklif set durum = 'kabul', fiyat = fyt, guncellendi = now() where id = t.id;
  perform ort_kontrol_guncelle(t.sirket);
  perform ort_hareket_yaz('pay_satis', t.sirket, t.satici, t.alici, t.adet, tutar, fyt);
  perform ort_pay_kontrol(t.sirket);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'tur', 'pay', 'adet', t.adet, 'tutar', tutar,
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Ret (satıcı) ya da geri çekme (alıcı): emanet alıcıya döner.
create or replace function public.pay_teklif_reddet(p_anahtar text, p_teklif bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  t ort_teklif;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_ret');
  if r is not null then return r; end if;
  select * into t from ort_teklif where id = p_teklif;
  if t.id is null or kim not in (t.alici, t.satici) then raise exception 'ort:yetki_yok'; end if;
  perform tic_kilitle(t.alici, t.satici);
  select * into t from ort_teklif where id = p_teklif for update;
  if t.durum not in ('bekliyor', 'karsi') then raise exception 'ort:teklif_kapali'; end if;
  perform ort_para('teklif', t.alici, 'hesap', t.alici, t.id, t.emanet, 'ort:' || t.id || ':iade');
  update ort_teklif set durum = case when kim = t.alici then 'geri' else 'ret' end, guncellendi = now() where id = t.id;
  perform ort_hareket_yaz(case when kim = t.alici then 'geri' else 'ret' end, t.sirket, kim,
                          case when kim = t.alici then t.satici else t.alici end, t.adet, t.emanet, t.fiyat);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam',
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Halka arz: kurucu hisselerinin %10-49'unu borsada satışa çıkarır.
create or replace function public.halka_arz(p_anahtar text, p_oran numeric, p_carpan numeric default 1)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
  adet bigint;
  fyt numeric;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_arz');
  if r is not null then return r; end if;
  perform tic_deger(kim);
  s := ort_sirket_bul(kim);
  if s.deger < 100000000 then raise exception 'ort:deger_yetersiz'; end if;
  if s.created_at > now() - interval '7 days' then raise exception 'ort:hedef_yeni'; end if;
  if s.sube < 5 then raise exception 'ort:sube_yetersiz'; end if;
  if s.temettu_borcu > 0 then raise exception 'ort:temettu_borcu'; end if;
  if p_oran is null or p_oran < 0.1 or p_oran > 0.49 or p_carpan is null or p_carpan < 0.8 or p_carpan > 1.2 then raise exception 'ort:kosul_gecersiz'; end if;
  perform tic_kilitle(kim);
  select * into s from ort_sirket where user_id = kim for update;
  if exists (select 1 from ort_emir where sirket = kim and arz) then raise exception 'ort:zaten_var'; end if;
  adet := floor(s.toplam_adet * p_oran);
  fyt := round(ort_adil(s) * p_carpan, 4);
  if fyt <= 0 then raise exception 'ort:deger_yetersiz'; end if;
  perform ort_pay_dus(kim, kim, adet, false);
  insert into ort_emir (sirket, satici, adet, fiyat, arz) values (kim, kim, adet, fyt, true);
  update ort_sirket set halka_acik = true, fiyat = fyt where user_id = kim;
  perform ort_fiyat_yaz(kim, fyt);
  perform ort_hareket_yaz('halka_arz', kim, kim, kim, adet, round(adet * fyt, 2), fyt);
  perform ort_pay_kontrol(kim);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'adet', adet, 'fiyat', fyt));
end $$;

-- Borsa listesi (halka açık gerçek oyuncu şirketleri).
create or replace function public.borsa_listesi()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  return jsonb_build_object('sirketler', coalesce((
    select jsonb_agg(ort_sirket_json(s, kim, false) order by s.fiyat * s.toplam_adet desc)
      from (select o.* from ort_sirket o join companies c on c.user_id = o.user_id where o.halka_acik
             order by o.fiyat * o.toplam_adet desc limit 50) s), '[]'::jsonb));
end $$;

-- Borsadan alış: en ucuz satış emirlerinden (p_azami_fiyat'a kadar) doldurur. Her alış fiyatı yükseltir.
create or replace function public.borsa_al(p_anahtar text, p_sirket uuid, p_adet bigint, p_azami_fiyat numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
  a ort_sirket;
  e record;
  kalan bigint;
  q bigint;
  bky numeric;
  maliyet numeric;
  toplam numeric := 0;
  alinan bigint := 0;
  fyt numeric;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_borsa_al');
  if r is not null then return r; end if;
  perform tic_deger(kim);
  s := ort_sirket_bul(p_sirket);
  a := ort_sirket_bul(kim);
  if not s.halka_acik then raise exception 'ort:halka_acik_degil'; end if;
  if a.deger < 5000000 then raise exception 'ort:deger_yetersiz'; end if;
  if ort_yas_gun(kim) < 3 then raise exception 'ort:yeni_hesap'; end if;
  if p_adet is null or p_adet < 1 or p_adet > s.toplam_adet or p_azami_fiyat is null or p_azami_fiyat <= 0 then raise exception 'ort:adet_gecersiz'; end if;
  if kim <> p_sirket and ort_dongu(kim, p_sirket) then raise exception 'ort:dongusel'; end if;
  perform ort_kontrol_bekleme(p_sirket, kim, p_adet);
  -- Kilit sırası: tüm ilgili hesaplar (kimlik sırasıyla), sonra şirket satırları, sonra emirler.
  perform tic_hesap_ac(kim);
  perform 1 from ticaret_hesap where user_id in (select satici from ort_emir where sirket = p_sirket union select kim) order by user_id for update;
  perform ort_sirket_kilitle(kim, p_sirket);
  select * into s from ort_sirket where user_id = p_sirket;
  fyt := s.fiyat;
  kalan := p_adet;
  for e in select * from ort_emir where sirket = p_sirket and satici <> kim and fiyat <= p_azami_fiyat order by fiyat, id for update loop
    exit when kalan <= 0;
    select h.bakiye into bky from ticaret_hesap h where h.user_id = kim;
    q := least(kalan, e.adet, floor(bky / e.fiyat)::bigint);
    exit when q <= 0;
    maliyet := round(q * e.fiyat, 2);
    perform ort_para('hesap', kim, 'hesap', e.satici, null, maliyet, 'ort:borsa:' || e.id);
    if q = e.adet then delete from ort_emir where id = e.id; else update ort_emir set adet = adet - q where id = e.id; end if;
    perform ort_pay_ekle(p_sirket, kim, q, true);
    perform ort_hareket_yaz('borsa', p_sirket, e.satici, kim, q, maliyet, e.fiyat);
    fyt := ort_fiyat_sinirla(ort_islem_fiyati(e.fiyat, q, s.toplam_adet, true), ort_adil(s));
    update ort_emir set fiyat = greatest(fiyat, fyt) where sirket = p_sirket and arz;
    toplam := toplam + maliyet;
    alinan := alinan + q;
    kalan := kalan - q;
  end loop;
  if alinan = 0 then
    raise exception '%', case when coalesce((select bakiye from ticaret_hesap where user_id = kim), 0) <= 0 then 'ort:bakiye_yetersiz' else 'ort:emir_yok' end;
  end if;
  perform ort_gunluk(kim, toplam);
  update ort_sirket set fiyat = fyt where user_id = p_sirket;
  perform ort_fiyat_yaz(p_sirket, fyt);
  perform ort_kontrol_guncelle(p_sirket);
  perform ort_pay_kontrol(p_sirket);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'adet', alinan, 'tutar', toplam, 'fiyat', fyt,
    'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Borsada satış emri: hisseler emanete geçer; satış baskısı fiyatı düşürür. Fiyat göstergenin 0,5-2 katı.
create or replace function public.borsa_sat(p_anahtar text, p_sirket uuid, p_adet bigint, p_fiyat numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
  fyt numeric;
  eid bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_borsa_sat');
  if r is not null then return r; end if;
  s := ort_sirket_bul(p_sirket);
  if not s.halka_acik then raise exception 'ort:halka_acik_degil'; end if;
  if p_adet is null or p_adet < 1 then raise exception 'ort:adet_gecersiz'; end if;
  if p_fiyat is null or p_fiyat < s.fiyat * 0.5 or p_fiyat > s.fiyat * 2 then raise exception 'ort:fiyat_bandi'; end if;
  if kim = p_sirket and s.temettu_borcu > 0 then raise exception 'ort:temettu_borcu'; end if;
  if (select count(*) from ort_emir where satici = kim and not arz) >= 5 then raise exception 'ort:emir_sinir'; end if;
  select * into s from ort_sirket where user_id = p_sirket for update;
  perform ort_pay_dus(p_sirket, kim, p_adet, true);
  insert into ort_emir (sirket, satici, adet, fiyat) values (p_sirket, kim, p_adet, round(p_fiyat, 4)) returning id into eid;
  fyt := ort_fiyat_sinirla(s.fiyat * (1 - least(0.15, 8.0 * p_adet / s.toplam_adet) / 2), ort_adil(s));
  update ort_sirket set fiyat = fyt where user_id = p_sirket;
  perform ort_fiyat_yaz(p_sirket, fyt);
  perform ort_pay_kontrol(p_sirket);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'emir', eid, 'fiyat', fyt));
end $$;

-- Satış emrini (ya da halka arzın kalanını) geri çeker; hisseler sahibine döner.
create or replace function public.borsa_emir_iptal(p_anahtar text, p_emir bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  e record;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_emir_iptal');
  if r is not null then return r; end if;
  select * into e from ort_emir where id = p_emir;
  if e.id is null or e.satici <> kim then raise exception 'ort:yetki_yok'; end if;
  perform 1 from ort_sirket where user_id = e.sirket for update;
  select * into e from ort_emir where id = p_emir for update;
  if e.id is null then raise exception 'ort:emir_yok'; end if;
  delete from ort_emir where id = e.id;
  perform ort_pay_ekle(e.sirket, kim, e.adet, false);
  -- Dış ortak ve emir kalmadıysa şirket borsadan çıkar.
  if not exists (select 1 from ort_emir where sirket = e.sirket)
     and not exists (select 1 from ort_pay where sirket = e.sirket and sahip <> e.sirket) then
    update ort_sirket set halka_acik = false where user_id = e.sirket;
  end if;
  perform ort_pay_kontrol(e.sirket);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'adet', e.adet));
end $$;

-- Temettü dağıtımı (kurucu, oyun ayı sonu): toplam = oran x net kâr; dış ortaklara pay oranıyla.
create or replace function public.temettu_dagit(p_anahtar text, p_net_kar numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
  kr numeric;
  odenen numeric;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_temettu');
  if r is not null then return r; end if;
  s := ort_sirket_bul(kim);
  if s.temettu_zaman is not null and s.temettu_zaman > now() - interval '25 minutes' then raise exception 'ort:erken'; end if;
  if p_net_kar is null or abs(p_net_kar) > 1e15 then raise exception 'ort:veri_gecersiz'; end if;
  perform ort_ortak_kilitle(kim);
  select * into s from ort_sirket where user_id = kim for update;
  kr := least(greatest(p_net_kar, 0), s.deger * 0.25);
  odenen := ort_temettu_ode(kim, s.temettu_orani * kr, 'temettu');
  update ort_sirket set temettu_zaman = now(), aktif_sn = 0 where user_id = kim;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'toplam', round(s.temettu_orani * kr, 2), 'odenen', odenen,
    'borc', (select temettu_borcu from ort_sirket where user_id = kim), 'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Temettü oranı: kontrol sahibi (çoğunluk yoksa kurucu) belirler (0-%60).
create or replace function public.temettu_orani(p_anahtar text, p_sirket uuid, p_oran numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_oran');
  if r is not null then return r; end if;
  s := ort_sirket_bul(p_sirket);
  if s.kontrol <> kim then raise exception 'ort:yetki_yok'; end if;
  if p_oran is null or p_oran < 0 or p_oran > 0.6 then raise exception 'ort:kosul_gecersiz'; end if;
  update ort_sirket set temettu_orani = round(p_oran, 3) where user_id = p_sirket;
  if kim <> p_sirket then perform ort_hareket_yaz('oran', p_sirket, kim, p_sirket, 0, 0, p_oran); end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Holding bünyesine ekleme: bağlı ortaklığın (%50+) kontrol sahibi şirketi holdingine bağlar; kurucuya bildirim gider.
create or replace function public.holding_ekle(p_anahtar text, p_sirket uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s ort_sirket;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_holding');
  if r is not null then return r; end if;
  s := ort_sirket_bul(p_sirket);
  if p_sirket = kim or s.kontrol <> kim then raise exception 'ort:yetki_yok'; end if;
  if (select count(*) from ort_sirket where holding = kim) >= 30 then raise exception 'ort:holding_sinir'; end if;
  update ort_sirket set holding = kim where user_id = p_sirket;
  perform ort_hareket_yaz('holding', p_sirket, kim, p_sirket, 1, 0, 0);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

create or replace function public.holding_cikar(p_anahtar text, p_sirket uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
begin
  r := tic_anahtar(kim, p_anahtar, 'ort_holding_cikar');
  if r is not null then return r; end if;
  update ort_sirket set holding = null where user_id = p_sirket and holding = kim;
  if not found then raise exception 'ort:yetki_yok'; end if;
  perform ort_hareket_yaz('holding', p_sirket, kim, p_sirket, 0, 0, 0);
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- ------------------------------------------------------------------
-- Hesap sıfırlanınca (companies satırı silinince): açık teklifler iade edilir; oyuncunun başka şirketlerdeki
-- hisseleri o şirketin kurucusuna döner (paylar %100 kalır); kendi şirketinin hisse defteri kapanır (ortaklara
-- 'kapandi' olayı). Tetikleyici adı 'ort_' ile başlar: ticaret.sql'deki 'tic_' tetikleyicisinden ÖNCE çalışır.
-- ------------------------------------------------------------------
create or replace function public.ort_sirket_silindi()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  u uuid := old.user_id;
  r record;
begin
  for r in select * from ort_teklif where (u in (alici, satici) or sirket = u) and durum in ('bekliyor', 'karsi') order by id for update loop
    if r.alici <> u then
      perform tic_hesap_ac(r.alici);
      perform ort_para('teklif', r.alici, 'hesap', r.alici, r.id, r.emanet, 'ort:' || r.id || ':dustu');
    else
      update ort_teklif set emanet = 0 where id = r.id;
    end if;
    update ort_teklif set durum = 'dustu', guncellendi = now() where id = r.id;
  end loop;
  for r in select id, sirket, adet from ort_emir where satici = u and sirket <> u for update loop
    delete from ort_emir where id = r.id;
    perform ort_pay_ekle(r.sirket, r.sirket, r.adet, false);
  end loop;
  for r in select sirket, adet from ort_pay where sahip = u and sirket <> u for update loop
    delete from ort_pay where sirket = r.sirket and sahip = u;
    perform ort_pay_ekle(r.sirket, r.sirket, r.adet, false);
    perform ort_kontrol_guncelle(r.sirket);
  end loop;
  insert into ort_hareket (tur, sirket, kimden, kime, adet)
    select 'kapandi', u, u, x.sahip, x.a from (select sahip, sum(adet) a from (select sahip, adet from ort_pay where sirket = u and sahip <> u
      union all select satici, adet from ort_emir where sirket = u and satici <> u) y group by sahip) x;
  update ort_sirket set holding = null where holding = u;
  delete from ort_sirket where user_id = u;
  return old;
end $$;

drop trigger if exists ort_sirket_silindi on public.companies;
create trigger ort_sirket_silindi after delete on public.companies
  for each row execute function public.ort_sirket_silindi();

-- ------------------------------------------------------------------
-- YETKİLER: yardımcılar kimseye açık değil; RPC'leri yalnızca giriş yapmış oyuncular çağırır.
-- ------------------------------------------------------------------
do $$
declare
  f record;
begin
  for f in select p.oid::regprocedure as imza, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and (p.proname like 'ort\_%' or p.proname in ('ortaklik_bildir','ortaklik_durum',
              'ortaklik_sirketler','ortaklik_degerleme','pay_teklif_ver','pay_teklif_karsi','pay_teklif_kabul','pay_teklif_reddet',
              'birlesme_teklif','halka_arz','borsa_listesi','borsa_al','borsa_sat','borsa_emir_iptal','temettu_dagit',
              'temettu_orani','holding_ekle','holding_cikar')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.imza);
    if f.proname not like 'ort\_%' then
      execute format('grant execute on function %s to authenticated', f.imza);
    end if;
  end loop;
end $$;
