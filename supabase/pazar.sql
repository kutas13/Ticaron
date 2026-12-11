-- Ticaron G07: rakip şirketler ve pazar payları.
-- RAKİP = SUNUCUDAKİ GERÇEK OYUNCULAR. Yapay zekâ / sahte şirket yoktur; tablolar yalnızca
-- oyuncuların kendi gönderdiği il x sektör özetlerini tutar.
--
-- KURULUM SIRASI (Supabase panelinde SQL Editor, her dosya bir kez Run):
--   1) schema.sql   2) sohbet.sql   3) sifirlama.sql   4) pazar.sql (bu dosya)
-- Tekrar çalıştırmak zararsızdır (create if not exists / create or replace / drop ... if exists).
--
-- KONTROL SORGULARI (kurulumdan sonra ayrı ayrı çalıştır):
--   select count(*) from public.pazar_ozet;                                   -- tablo var mı
--   select relrowsecurity from pg_class where relname in ('pazar_ozet','pazar_gonderim');  -- ikisi de true
--   select proname, prosecdef from pg_proc where proname like 'pazar_%';     -- 5 fonksiyon, prosecdef = true (tetikleyici dahil)
--   select has_table_privilege('authenticated', 'public.pazar_ozet', 'select');  -- false olmalı
--   select tgname from pg_trigger where tgname = 'pazar_sirket_silindi';     -- 1 satır
-- Uygulamadan deneme: giriş yapınca Holding > Sıralama > Pazar payları ekranı veri gösterir.

-- ------------------------------------------------------------------
-- Tablolar: istemci doğrudan okuyamaz/yazamaz (RLS açık, politika yok, yetki geri alındı).
-- ------------------------------------------------------------------
create table if not exists public.pazar_ozet (
  user_id uuid not null references auth.users on delete cascade,
  province int not null check (province between 1 and 81),
  sector int not null check (sector between 0 and 13),
  branches int not null check (branches between 1 and 500),
  sales bigint not null check (sales >= 0),            -- aylık satış hacmi (KDV hariç); dışarı verilmez
  price_index real not null check (price_index between 0.3 and 3),
  brand real not null check (brand between 0 and 100),
  updated_at timestamptz not null default now(),
  primary key (user_id, province, sector)
);
create index if not exists pazar_ozet_hucre on public.pazar_ozet (province, sector);
create index if not exists pazar_ozet_sektor on public.pazar_ozet (sector);
alter table public.pazar_ozet enable row level security;
revoke all on public.pazar_ozet from anon, authenticated;

-- Gönderim sıklığı ve tekrar engeli (son anahtar).
create table if not exists public.pazar_gonderim (
  user_id uuid primary key references auth.users on delete cascade,
  last_at timestamptz not null default 'epoch',
  last_key text not null default '',
  sends bigint not null default 0
);
alter table public.pazar_gonderim enable row level security;
revoke all on public.pazar_gonderim from anon, authenticated;

-- ------------------------------------------------------------------
-- Yazma: oyuncu yalnızca KENDİ satırlarını, doğrulanmış olarak yazar.
-- satirlar: [{"il":34,"sk":0,"sube":3,"satis":1250000,"fiyat":1.02,"marka":55.5}, ...]
-- Dönüş: 'tamam' | 'sinirlandi' (ciro tavana çekildi) | 'ayni' (aynı anahtar) | 'cok_sik'
-- ------------------------------------------------------------------
create or replace function public.pazar_ozet_gonder(satirlar jsonb, anahtar text default '')
returns text language plpgsql security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  son record;
  adet int;
  farkli int;
  toplam_sube bigint;
  toplam_satis numeric;
  sirket_degeri numeric;
  tavan numeric;
  oran numeric := 1;
begin
  if kim is null then raise exception 'giris_yok'; end if;
  if satirlar is null or jsonb_typeof(satirlar) <> 'array' then raise exception 'gecersiz_ozet'; end if;
  if anahtar is null or char_length(anahtar) > 64 then raise exception 'gecersiz_ozet'; end if;
  adet := jsonb_array_length(satirlar);
  if adet > 400 then raise exception 'gecersiz_ozet'; end if;
  if exists (select 1 from jsonb_array_elements(satirlar) e where jsonb_typeof(e) <> 'object') then
    raise exception 'gecersiz_ozet';
  end if;

  -- Satır kilidi: aynı oyuncunun eşzamanlı iki gönderimi sırayla işlenir.
  insert into pazar_gonderim (user_id) values (kim) on conflict (user_id) do nothing;
  select * into son from pazar_gonderim where user_id = kim for update;
  if anahtar <> '' and son.last_key = anahtar then return 'ayni'; end if;
  if son.last_at > now() - interval '5 minutes' then return 'cok_sik'; end if;

  -- Alan kontrolü: eksik, negatif ya da aralık dışı değer reddedilir.
  if exists (
    select 1 from jsonb_to_recordset(satirlar) as x(il int, sk int, sube int, satis numeric, fiyat numeric, marka numeric)
    where x.il is null or x.sk is null or x.sube is null or x.satis is null or x.fiyat is null or x.marka is null
       or x.il not between 1 and 81 or x.sk not between 0 and 13 or x.sube not between 1 and 500
       or x.satis < 0 or x.satis > x.sube * 1000000000::numeric
       or x.fiyat not between 0.3 and 3 or x.marka not between 0 and 100
  ) then
    raise exception 'gecersiz_ozet';
  end if;

  select count(*) into farkli from (
    select distinct x.il, x.sk from jsonb_to_recordset(satirlar) as x(il int, sk int)
  ) d;
  if farkli <> adet then raise exception 'gecersiz_ozet'; end if;

  select coalesce(sum(x.sube), 0), coalesce(sum(x.satis), 0) into toplam_sube, toplam_satis
    from jsonb_to_recordset(satirlar) as x(sube int, satis numeric);
  if toplam_sube > 5000 then raise exception 'gecersiz_ozet'; end if;

  -- Ciro tavanı: şirket değerinin 3 katı (en az 50 milyon). Aşan özet orantılı küçültülür.
  select c.value into sirket_degeri from companies c where c.user_id = kim;
  if sirket_degeri is null then raise exception 'sirket_yok'; end if;
  tavan := greatest(50000000::numeric, sirket_degeri * 3);
  if toplam_satis > tavan then oran := tavan / toplam_satis; end if;

  delete from pazar_ozet p
   where p.user_id = kim
     and not exists (
       select 1 from jsonb_to_recordset(satirlar) as x(il int, sk int)
        where x.il = p.province and x.sk = p.sector);

  insert into pazar_ozet (user_id, province, sector, branches, sales, price_index, brand, updated_at)
  select kim, x.il, x.sk, x.sube, floor(x.satis * oran)::bigint, x.fiyat::real, x.marka::real, now()
    from jsonb_to_recordset(satirlar) as x(il int, sk int, sube int, satis numeric, fiyat numeric, marka numeric)
  on conflict (user_id, province, sector) do update
    set branches = excluded.branches,
        sales = excluded.sales,
        price_index = excluded.price_index,
        brand = excluded.brand,
        updated_at = excluded.updated_at;

  update pazar_gonderim
     set last_at = now(), last_key = anahtar, sends = sends + 1
   where user_id = kim;

  return case when oran < 1 then 'sinirlandi' else 'tamam' end;
end $$;

-- ------------------------------------------------------------------
-- Okuma 1: bütün il x sektör hücreleri (harita ve rakip etkisi için).
-- Kimsenin satış tutarı, nakdi, kasası, borcu dönmez: yalnız sayılar, ortalama endeksler,
-- çağıranın kendi pay yüzdesi ve liderin şirket adı.
-- hucreler: [il, sk, oyuncu, sube, rakip_oyuncu, rakip_sube, rakip_fiyat, rakip_marka, ort_fiyat, benim_pay, lider, ben_lider]
-- turkiye:  [sk, oyuncu, sube, benim_pay, benim_sira, lider, ben_lider]
-- 14 günden eski özetler (oynamayan oyuncu) sayılmaz.
-- ------------------------------------------------------------------
create or replace function public.pazar_haritasi()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  sonuc jsonb;
begin
  if kim is null then raise exception 'giris_yok'; end if;
  with aktif as (
    select p.user_id, p.province, p.sector, p.branches, p.sales, p.price_index, p.brand, c.name,
           row_number() over (partition by p.province, p.sector order by p.sales desc, p.branches desc, p.user_id) as sira
      from pazar_ozet p join companies c on c.user_id = p.user_id
     where p.updated_at > now() - interval '14 days'
  ),
  hucre as (
    select a.province, a.sector,
           count(*) as oyuncu,
           sum(a.branches) as sube,
           sum(a.sales) as satis,
           count(*) filter (where a.user_id <> kim) as rakip_oyuncu,
           coalesce(sum(a.branches) filter (where a.user_id <> kim), 0) as rakip_sube,
           sum(a.price_index * a.branches) filter (where a.user_id <> kim)
             / nullif(sum(a.branches) filter (where a.user_id <> kim), 0) as rakip_fiyat,
           sum(a.brand * a.branches) filter (where a.user_id <> kim)
             / nullif(sum(a.branches) filter (where a.user_id <> kim), 0) as rakip_marka,
           sum(a.price_index * a.branches) / sum(a.branches) as ort_fiyat,
           coalesce(sum(a.sales) filter (where a.user_id = kim), 0) as benim_satis,
           coalesce(sum(a.branches) filter (where a.user_id = kim), 0) as benim_sube,
           max(a.name) filter (where a.sira = 1) as lider,
           coalesce(bool_or(a.sira = 1 and a.user_id = kim), false) as ben_lider
      from aktif a
     group by a.province, a.sector
  ),
  oyuncu_sektor as (
    select a.user_id, a.sector, max(a.name) as name, sum(a.branches) as sube, sum(a.sales) as satis
      from aktif a group by a.user_id, a.sector
  ),
  sirali as (
    select o.*, row_number() over (partition by o.sector order by o.satis desc, o.sube desc, o.user_id) as sira
      from oyuncu_sektor o
  ),
  sektor as (
    select s.sector,
           count(*) as oyuncu,
           sum(s.sube) as sube,
           sum(s.satis) as satis,
           coalesce(sum(s.satis) filter (where s.user_id = kim), 0) as benim_satis,
           coalesce(sum(s.sube) filter (where s.user_id = kim), 0) as benim_sube,
           min(s.sira) filter (where s.user_id = kim) as benim_sira,
           max(s.name) filter (where s.sira = 1) as lider,
           coalesce(bool_or(s.sira = 1 and s.user_id = kim), false) as ben_lider
      from sirali s
     group by s.sector
  )
  select jsonb_build_object(
    'hucreler', coalesce((
      select jsonb_agg(jsonb_build_array(
        h.province, h.sector, h.oyuncu, h.sube, h.rakip_oyuncu, h.rakip_sube,
        round(coalesce(h.rakip_fiyat, 1)::numeric, 3), round(coalesce(h.rakip_marka, 0)::numeric, 1),
        round(h.ort_fiyat::numeric, 3),
        case when h.satis > 0 then round(h.benim_satis * 100.0 / h.satis, 1)
             else round(h.benim_sube * 100.0 / h.sube, 1) end,
        h.lider, h.ben_lider))
      from hucre h), '[]'::jsonb),
    'turkiye', coalesce((
      select jsonb_agg(jsonb_build_array(
        s.sector, s.oyuncu, s.sube,
        case when s.satis > 0 then round(s.benim_satis * 100.0 / s.satis, 1)
             else round(s.benim_sube * 100.0 / s.sube, 1) end,
        coalesce(s.benim_sira, 0), s.lider, s.ben_lider))
      from sektor s), '[]'::jsonb)
  ) into sonuc;
  return sonuc;
end $$;

-- ------------------------------------------------------------------
-- Okuma 2: bir il (p_il) ya da Türkiye geneli (p_il null) için bir sektörün oyuncu listesi.
-- Her oyuncu: kullanıcı kimliği (sıralamada zaten herkese açık), şirket adı, logo, şube, pay %, sıra.
-- En büyük 30 oyuncu + çağıran listede yoksa kendisi.
-- ------------------------------------------------------------------
create or replace function public.pazar_detay(p_il int, p_sk int)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  sonuc jsonb;
begin
  if kim is null then raise exception 'giris_yok'; end if;
  if p_sk is null or p_sk not between 0 and 13 or (p_il is not null and p_il not between 1 and 81) then
    raise exception 'gecersiz_istek';
  end if;
  with oyuncu as (
    select p.user_id, max(c.name) as name, max(c.logo) as logo,
           sum(p.branches) as sube, sum(p.sales) as satis,
           sum(p.price_index * p.branches) as fiyat_agirlik
      from pazar_ozet p join companies c on c.user_id = p.user_id
     where p.sector = p_sk
       and (p_il is null or p.province = p_il)
       and p.updated_at > now() - interval '14 days'
     group by p.user_id
  ),
  toplam as (
    select count(*) as oyuncu, coalesce(sum(sube), 0) as sube, coalesce(sum(satis), 0) as satis,
           coalesce(sum(fiyat_agirlik) / nullif(sum(sube), 0), 1) as ort_fiyat
      from oyuncu
  ),
  sirali as (
    select o.*, row_number() over (order by o.satis desc, o.sube desc, o.user_id) as sira
      from oyuncu o
  )
  select jsonb_build_object(
    'oyuncu', t.oyuncu,
    'sube', t.sube,
    'ort_fiyat', round(t.ort_fiyat::numeric, 3),
    'liste', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.user_id, 'ad', s.name, 'logo', s.logo, 'sube', s.sube, 'sira', s.sira,
               'pay', case when t.satis > 0 then round(s.satis * 100.0 / t.satis, 1)
                           else round(s.sube * 100.0 / nullif(t.sube, 0), 1) end,
               'ben', s.user_id = kim)
             order by s.sira)
        from sirali s
       where s.sira <= 30 or s.user_id = kim), '[]'::jsonb)
  ) into sonuc
  from toplam t;
  return sonuc;
end $$;

-- ------------------------------------------------------------------
-- Okuma 3: şirket profili önizlemesi (yalnız herkese açık bilgi).
-- Ad, logo, merkez ili, değer sıralamasındaki sırası, toplam şube, il sayısı, sektörlerdeki
-- Türkiye payı ve liderlikler. Şirket değeri, nakit, borç, ciro DÖNMEZ.
-- ------------------------------------------------------------------
create or replace function public.pazar_sirket(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  sirket record;
  sonuc jsonb;
begin
  if kim is null then raise exception 'giris_yok'; end if;
  select c.user_id, c.name, c.logo, c.province, c.value into sirket from companies c where c.user_id = p_id;
  if not found then return null; end if;
  with aktif as (
    select p.* from pazar_ozet p
      join companies c on c.user_id = p.user_id
     where p.updated_at > now() - interval '14 days'
  ),
  il_sira as (
    select a.user_id, a.province, a.sector,
           row_number() over (partition by a.province, a.sector order by a.sales desc, a.branches desc, a.user_id) as sira
      from aktif a
  ),
  sektor_oyuncu as (
    select a.sector, a.user_id, sum(a.sales) as satis, sum(a.branches) as sube
      from aktif a group by a.sector, a.user_id
  ),
  sektor_sira as (
    select so.*,
           row_number() over (partition by so.sector order by so.satis desc, so.sube desc, so.user_id) as sira,
           sum(so.satis) over (partition by so.sector) as toplam_satis,
           sum(so.sube) over (partition by so.sector) as toplam_sube
      from sektor_oyuncu so
  )
  select jsonb_build_object(
    'id', sirket.user_id,
    'ad', sirket.name,
    'logo', sirket.logo,
    'merkez', sirket.province,
    'sira', (select count(*) + 1 from companies c2 where c2.value > sirket.value),
    'sube', coalesce((select sum(a.branches) from aktif a where a.user_id = p_id), 0),
    'il', coalesce((select count(distinct a.province) from aktif a where a.user_id = p_id), 0),
    'il_lider', coalesce((select count(*) from il_sira i where i.user_id = p_id and i.sira = 1), 0),
    'sektorler', coalesce((
      select jsonb_agg(jsonb_build_object(
               'sk', ss.sector, 'sube', ss.sube, 'sira', ss.sira,
               'pay', case when ss.toplam_satis > 0 then round(ss.satis * 100.0 / ss.toplam_satis, 1)
                           else round(ss.sube * 100.0 / nullif(ss.toplam_sube, 0), 1) end)
             order by ss.sube desc)
        from sektor_sira ss where ss.user_id = p_id), '[]'::jsonb)
  ) into sonuc;
  return sonuc;
end $$;

-- ------------------------------------------------------------------
-- Hesap sıfırlanınca (companies satırı silinince) pazar özeti de silinir.
-- Hesap silinince auth.users cascade zaten temizler.
-- ------------------------------------------------------------------
create or replace function public.pazar_sirket_silindi()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from pazar_ozet where user_id = old.user_id;
  delete from pazar_gonderim where user_id = old.user_id;
  return old;
end $$;

drop trigger if exists pazar_sirket_silindi on public.companies;
create trigger pazar_sirket_silindi after delete on public.companies
  for each row execute function public.pazar_sirket_silindi();

-- Yetkiler: yalnızca giriş yapmış oyuncular çağırır.
revoke execute on function public.pazar_ozet_gonder(jsonb, text) from public, anon;
revoke execute on function public.pazar_haritasi() from public, anon;
revoke execute on function public.pazar_detay(int, int) from public, anon;
revoke execute on function public.pazar_sirket(uuid) from public, anon;
revoke execute on function public.pazar_sirket_silindi() from public, anon, authenticated;
grant execute on function public.pazar_ozet_gonder(jsonb, text) to authenticated;
grant execute on function public.pazar_haritasi() to authenticated;
grant execute on function public.pazar_detay(int, int) to authenticated;
grant execute on function public.pazar_sirket(uuid) to authenticated;
