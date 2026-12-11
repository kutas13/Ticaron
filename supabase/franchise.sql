-- Ticaron G12: franchise (oyuncular arası marka lisansı).
-- MARKA SAHİBİ ve FRANCHISE ALAN = SUNUCUDAKİ GERÇEK OYUNCULAR. Yapay zekâ alıcı / sahte marka YOKTUR.
--
-- KURULUM SIRASI (Supabase panelinde SQL Editor, her dosya bir kez Run):
--   1) schema.sql  2) sohbet.sql  3) sifirlama.sql  4) pazar.sql  5) ticaret.sql  6) franchise.sql (bu dosya)
-- ticaret.sql gerekir: para YALNIZCA oradaki ticaret hesabından (ticaret_hesap.bakiye) ve bu dosyadaki sözleşme
-- teminatından (emanet) akar; tic_kim, tic_kilitle, tic_anahtar, tic_defter, tic_deger, tic_metin yardımcılarını kullanır.
-- Tekrar çalıştırmak zararsızdır (create if not exists / create or replace / drop ... if exists).
--
-- KONTROL SORGULARI (kurulumdan sonra ayrı ayrı çalıştır):
--   select relname, relrowsecurity from pg_class where relname like 'franchise_%' and relkind = 'r';   -- 4 satır, hepsi true
--   select has_table_privilege('authenticated', 'public.franchise_sozlesme', 'select');               -- false
--   select proname from pg_proc where proname in ('franchise_marka_ac','franchise_marka_kapat','franchise_marka_bildir',
--     'franchise_al','franchise_bildir','franchise_feshet','franchise_durum','franchise_pazari');      -- 8 satır
--   select public.fr_ucret(1000000, 50000, 0.05, 0);                                                   -- 100000.00
-- Uygulamadan deneme: giriş yapınca Finans > "Franchise" kartı (5 Mn değer + 3 şube ile açılır) "sunucu kurulumu
-- gerekli" yerine markaları gösterir.
--
-- KURALLAR (lib/franchise.dart ile aynı):
--   * Dönem = 1 oyun ayı = 1800 sn gerçek zaman. Sözleşme süresi sure_ay dönem; bitis = baslangic + sure_ay x 1800 sn.
--   * Marka açmak: şirket değeri >= 20 Mn, zincirde >= 5 kendi şube, marka itibarı >= 55, bilinirlik >= 15.
--     Koşul sınırları: royalty 0-%15, süre 6-60 ay, seviye 1-5, kalite 2-4,5, il başına hak 1-10,
--     giriş <= max(50 Mn, değer x %20), aylık <= max(5 Mn, değer x %2). Oyuncu başına en çok 3 marka (meslek başına 1).
--   * Franchise almak: kendi markan değil, il bölgede ve ildeki aktif sözleşme < il_hakki (satır kilidiyle), aynı
--     markadan aynı ilde ikinci sözleşme yok, oyuncu başına en çok 5 aktif sözleşme. Giriş bedeli alanın ticaret
--     hesabından sahibinkine, teminat (2 aylık ücret) sözleşme emanetine geçer. Bakiye yetmezse işlem yapılmaz.
--   * Dönem bildirimi (alan): ciro max(5 Mn, değer x 0,5) ile kırpılır. ücret = aylık + ciro x royalty + eski borç.
--     Bakiyeden ödenebilen kadarı sahibe geçer, kalan borç olur. Borç, memnuniyet < kalite standardı ya da
--     seviye < en düşük seviye → o dönem 1 ihlal. Aynı dönem iki kez bildirilemez (franchise_donem birincil anahtar);
--     gerçek zamanda henüz gelmemiş dönem bildirilemez ('erken').
--   * Denetim: 2 dönemden fazla bildirim yapılmazsa eksik her dönem için sabit ücret ticaret hesabından alınır;
--     alınamayan kısım borç olur ve o dönem 1 ihlal sayılır.
--   * Fesih: alan her an feshedebilir (teminat ceza olarak sahibe geçer, borç bakiyeden alınabildiği kadar ödenir);
--     sahip 3+ ihlalde feshedebilir (teminat sahibe geçer). Süre dolunca teminattan borç düşülür, kalan alana döner.
--   * Hiçbir bakiye eksiye düşmez (ticaret_hesap check kısıtı + kontroller); her hareket ticaret_defter'e çift
--     taraflı yazılır (tur 'franchise'); her yazma RPC'si idempotency anahtarı alır (ticaret_anahtar).
-- GÜVEN SINIRI: ciro, memnuniyet, seviye, bilinirlik, itibar ve şube sayısı istemciden gelir; sunucu yalnız sınırlar
-- ve kırpar (tam doğrulama G15/G19'da Edge Function). Hileli bir istemci az ciro bildirip az royalty ödeyebilir;
-- ama sunucudaki para hiçbir zaman yoktan oluşmaz ya da eksiye düşmez.

-- ------------------------------------------------------------------
-- Tablolar. RLS açık, politika yok, yetki geri alındı: her şey security definer fonksiyonlarla olur.
-- ------------------------------------------------------------------
create table if not exists public.franchise_marka (
  id bigserial primary key,
  sahip uuid not null references auth.users on delete cascade,
  marka text not null check (char_length(marka) between 2 and 24),
  meslek text not null check (char_length(meslek) between 2 and 40),
  giris_ucreti numeric(18,2) not null check (giris_ucreti >= 0),
  aylik_ucret numeric(18,2) not null check (aylik_ucret >= 0),
  royalty numeric(6,4) not null check (royalty between 0 and 0.15),
  sure_ay int not null check (sure_ay between 6 and 60),
  min_seviye int not null check (min_seviye between 1 and 5),
  kalite_std numeric(3,2) not null check (kalite_std between 2 and 4.5),
  il_hakki int not null check (il_hakki between 1 and 10),
  bolgeler int[] not null default '{}',
  durum text not null default 'acik' check (durum in ('acik', 'kapali')),
  bilinirlik numeric(5,2) not null default 0 check (bilinirlik between 0 and 100),
  itibar numeric(5,2) not null default 50 check (itibar between 0 and 100),
  sube_sayisi int not null default 0 check (sube_sayisi >= 0),
  bildirim timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (sahip, meslek)
);

create table if not exists public.franchise_sozlesme (
  id bigserial primary key,
  marka_id bigint not null references public.franchise_marka on delete cascade,
  sahip uuid not null references auth.users on delete cascade,
  alan uuid not null references auth.users on delete cascade,
  il int not null check (il between 1 and 81),
  durum text not null default 'aktif' check (durum in ('aktif', 'bitti', 'feshedildi')),
  giris_ucreti numeric(18,2) not null check (giris_ucreti >= 0),
  aylik_ucret numeric(18,2) not null check (aylik_ucret >= 0),
  royalty numeric(6,4) not null check (royalty between 0 and 0.15),
  min_seviye int not null,
  kalite_std numeric(3,2) not null,
  sure_ay int not null check (sure_ay between 6 and 60),
  teminat numeric(18,2) not null default 0 check (teminat >= 0),
  borc numeric(18,2) not null default 0 check (borc >= 0),
  ihlal int not null default 0 check (ihlal >= 0),
  son_donem int not null default 0 check (son_donem >= 0),
  baslangic timestamptz not null default now(),
  bitis timestamptz not null,
  toplam_ciro numeric(20,2) not null default 0,
  toplam_odenen numeric(20,2) not null default 0,
  son_memnuniyet numeric(3,2),
  son_olay text not null default '',
  guncellendi timestamptz not null default now(),
  check (alan <> sahip)
);
create index if not exists franchise_sozlesme_alan on public.franchise_sozlesme (alan, durum);
create index if not exists franchise_sozlesme_sahip on public.franchise_sozlesme (sahip, durum);
create index if not exists franchise_sozlesme_marka on public.franchise_sozlesme (marka_id, il, durum);

-- Dönem bildirimi: (sözleşme, dönem) bir kez.
create table if not exists public.franchise_donem (
  sozlesme_id bigint not null references public.franchise_sozlesme on delete cascade,
  donem int not null check (donem >= 1),
  ciro numeric(20,2) not null check (ciro >= 0),
  ucret numeric(18,2) not null check (ucret >= 0),
  odenen numeric(18,2) not null check (odenen >= 0),
  memnuniyet numeric(3,2),
  seviye int,
  ihlal text not null default '',
  zaman timestamptz not null default now(),
  primary key (sozlesme_id, donem)
);

-- Ödemeler (istemci muhasebesi bunları bir kez okur). tur: giris, aylik, ceza, teminat, teminat_iade.
create table if not exists public.franchise_odeme (
  id bigserial primary key,
  sozlesme_id bigint not null references public.franchise_sozlesme on delete cascade,
  odeyen uuid not null,
  alan uuid not null,
  tur text not null check (tur in ('giris', 'aylik', 'ceza', 'teminat', 'teminat_iade')),
  tutar numeric(18,2) not null check (tutar > 0),
  zaman timestamptz not null default now()
);
create index if not exists franchise_odeme_odeyen on public.franchise_odeme (odeyen, id);
create index if not exists franchise_odeme_alan on public.franchise_odeme (alan, id);

do $$
declare t text;
begin
  foreach t in array array['franchise_marka','franchise_sozlesme','franchise_donem','franchise_odeme'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
revoke all on sequence public.franchise_marka_id_seq, public.franchise_sozlesme_id_seq, public.franchise_odeme_id_seq from anon, authenticated;

-- ------------------------------------------------------------------
-- Yardımcılar (istemci çağıramaz).
-- ------------------------------------------------------------------
create or replace function public.fr_donem_sn()
returns int language sql immutable as $$ select 1800 $$;

-- Dönem ücreti (lib/franchise.dart franchiseUcreti).
create or replace function public.fr_ucret(p_ciro numeric, p_aylik numeric, p_royalty numeric, p_borc numeric)
returns numeric language sql immutable as $$
  select round(greatest(0, p_aylik) + greatest(0, p_ciro) * least(greatest(p_royalty, 0), 0.15) + greatest(0, p_borc), 2)
$$;

-- Hesaplar arası para: alan hesaptan (bakiye) ya da emanetten çıkar, öbürüne girer. Defter + ödeme kaydı.
-- p_kaynak/p_hedef: 'hesap' (ticaret_hesap.bakiye) ya da 'emanet' (sözleşme teminatı). Tutar <= 0 ise bir şey yapmaz.
create or replace function public.fr_aktar(p_sozlesme bigint, p_odeyen uuid, p_alan uuid, p_tutar numeric, p_tur text,
                                           p_kaynak text, p_hedef text)
returns void language plpgsql set search_path = public as $$
declare
  x numeric := round(coalesce(p_tutar, 0), 2);
begin
  if x <= 0 then return; end if;
  if p_kaynak = 'hesap' then
    update ticaret_hesap set bakiye = bakiye - x where user_id = p_odeyen;   -- check (bakiye >= 0) eksiye izin vermez
  else
    update franchise_sozlesme set teminat = teminat - x where id = p_sozlesme;
  end if;
  if p_hedef = 'hesap' then
    update ticaret_hesap set bakiye = bakiye + x where user_id = p_alan;
  elsif p_hedef = 'emanet' then
    update franchise_sozlesme set teminat = teminat + x where id = p_sozlesme;
  end if;
  perform tic_defter('franchise',
                     case p_hedef when 'hesap' then 'hesap:' || p_alan else 'franchise:' || p_sozlesme end,
                     case p_kaynak when 'hesap' then 'hesap:' || p_odeyen else 'franchise:' || p_sozlesme end,
                     'TL', x, 'fr:' || p_sozlesme || ':' || p_tur);
  insert into franchise_odeme (sozlesme_id, odeyen, alan, tur, tutar) values (p_sozlesme, p_odeyen, p_alan, p_tur, x);
end $$;

-- Sözleşmeyi kapatır. p_ceza: teminat tamamen sahibe (fesih cezası); değilse önce borç teminattan, kalan alana.
-- Çağıran iki hesabı (tic_kilitle) ve sözleşme satırını kilitlemiş olmalı.
create or replace function public.fr_kapat(p_id bigint, p_durum text, p_olay text, p_ceza boolean)
returns void language plpgsql set search_path = public as $$
declare
  s record;
  tahsil numeric;
begin
  select * into s from franchise_sozlesme where id = p_id;
  if s.durum <> 'aktif' then return; end if;
  if p_ceza then
    perform fr_aktar(s.id, s.alan, s.sahip, s.teminat, 'ceza', 'emanet', 'hesap');
    update franchise_sozlesme set borc = 0 where id = s.id;
  else
    tahsil := least(s.teminat, s.borc);
    perform fr_aktar(s.id, s.alan, s.sahip, tahsil, 'aylik', 'emanet', 'hesap');
    perform fr_aktar(s.id, s.alan, s.alan, s.teminat - tahsil, 'teminat_iade', 'emanet', 'hesap');
    update franchise_sozlesme set borc = borc - tahsil, toplam_odenen = toplam_odenen + tahsil where id = s.id;
  end if;
  update franchise_sozlesme set durum = p_durum, son_olay = p_olay, guncellendi = now() where id = s.id;
end $$;

-- Tembel denetim: kaçırılan dönemler (2 dönem tolerans) borç + ihlal olur; süresi (+2 dönem) dolan kapanır.
-- Çağıran iki hesabı (tic_kilitle) kilitlemiş olmalı; sözleşme satırı burada kilitlenir.
create or replace function public.fr_guncelle(p_id bigint)
returns void language plpgsql set search_path = public as $$
declare
  s record;
  tamam int;
  n int := 0;
  ucret numeric;
  odenen numeric;
begin
  select * into s from franchise_sozlesme where id = p_id for update;
  if not found or s.durum <> 'aktif' then return; end if;
  tamam := least(s.sure_ay, floor(extract(epoch from now() - s.baslangic) / fr_donem_sn())::int);
  while s.son_donem < tamam - 2 and n < 60 loop
    s.son_donem := s.son_donem + 1;
    n := n + 1;
    -- Bildirimsiz dönem: sabit ücret (ve eski borç) ticaret hesabından alınabildiği kadar alınır; kalan borç = ihlal.
    ucret := fr_ucret(0, s.aylik_ucret, 0, s.borc);
    odenen := least(coalesce((select bakiye from ticaret_hesap where user_id = s.alan), 0), ucret);
    perform fr_aktar(s.id, s.alan, s.sahip, odenen, 'aylik', 'hesap', 'hesap');
    s.borc := ucret - odenen;
    insert into franchise_donem (sozlesme_id, donem, ciro, ucret, odenen, ihlal)
      values (s.id, s.son_donem, 0, ucret, odenen, case when s.borc > 0 then 'bildirim_yok,odeme' else 'bildirim_yok' end)
      on conflict do nothing;
    update franchise_sozlesme set son_donem = s.son_donem, borc = s.borc, ihlal = ihlal + case when s.borc > 0 then 1 else 0 end,
           toplam_odenen = toplam_odenen + odenen, son_olay = 'bildirim_yok', guncellendi = now() where id = s.id;
  end loop;
  if s.son_donem >= s.sure_ay or now() >= s.bitis + make_interval(secs => 2 * fr_donem_sn()) then
    perform fr_kapat(s.id, 'bitti', 'sure_doldu', false);
  end if;
end $$;

-- Sözleşmenin iki tarafının hesaplarını (kimlik sırasıyla) ve sözleşmeyi kilitler, denetimi işletir.
create or replace function public.fr_kilit(p_id bigint)
returns franchise_sozlesme language plpgsql set search_path = public as $$
declare
  a uuid;
  b uuid;
  s franchise_sozlesme;
begin
  select sahip, alan into a, b from franchise_sozlesme where id = p_id;
  if not found then raise exception 'fr:sozlesme_yok'; end if;
  perform tic_kilitle(a, b);
  perform fr_guncelle(p_id);
  select * into s from franchise_sozlesme where id = p_id for update;
  return s;
end $$;

create or replace function public.fr_sozlesme_json(s franchise_sozlesme, p_karsi uuid)
returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', s.id, 'marka_id', s.marka_id, 'marka', m.marka, 'meslek', m.meslek, 'il', s.il, 'durum', s.durum,
    'karsi_ad', coalesce((select name from companies where user_id = p_karsi), '?'),
    'giris_ucreti', s.giris_ucreti, 'aylik_ucret', s.aylik_ucret, 'royalty', s.royalty, 'min_seviye', s.min_seviye,
    'kalite_std', s.kalite_std, 'sure_ay', s.sure_ay, 'teminat', s.teminat, 'borc', s.borc, 'ihlal', s.ihlal,
    'son_donem', s.son_donem, 'bitis', s.bitis, 'toplam_ciro', s.toplam_ciro, 'toplam_odenen', s.toplam_odenen,
    'son_memnuniyet', s.son_memnuniyet, 'son_olay', s.son_olay, 'bilinirlik', m.bilinirlik, 'itibar', m.itibar)
  from franchise_marka m where m.id = s.marka_id
$$;

create or replace function public.fr_marka_json(m franchise_marka, p_sozlesmeler boolean)
returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', m.id, 'marka', m.marka, 'meslek', m.meslek, 'durum', m.durum,
    'sahip_ad', coalesce(c.name, '?'), 'sahip_il', coalesce(c.province, 0),
    'giris_ucreti', m.giris_ucreti, 'aylik_ucret', m.aylik_ucret, 'royalty', m.royalty, 'sure_ay', m.sure_ay,
    'min_seviye', m.min_seviye, 'kalite_std', m.kalite_std, 'il_hakki', m.il_hakki, 'bolgeler', to_jsonb(m.bolgeler),
    'bilinirlik', m.bilinirlik, 'itibar', m.itibar, 'sube_sayisi', m.sube_sayisi,
    'aktif', (select count(*) from franchise_sozlesme s where s.marka_id = m.id and s.durum = 'aktif'),
    'ort_memnuniyet', coalesce((select round(avg(s.son_memnuniyet), 2) from franchise_sozlesme s
                                 where s.marka_id = m.id and s.durum = 'aktif'), 0),
    'dolu_iller', coalesce((select jsonb_agg(x.il) from (select s.il from franchise_sozlesme s where s.marka_id = m.id
                             and s.durum = 'aktif' group by s.il having count(*) >= m.il_hakki) x), '[]'::jsonb),
    'sozlesmeler', case when p_sozlesmeler then coalesce((select jsonb_agg(fr_sozlesme_json(s, s.alan) order by s.id desc)
                             from franchise_sozlesme s where s.marka_id = m.id
                              and (s.durum = 'aktif' or s.guncellendi > now() - interval '7 days')), '[]'::jsonb)
                   else '[]'::jsonb end)
  from (select 1) _ left join companies c on c.user_id = m.sahip
$$;

-- ------------------------------------------------------------------
-- RPC'ler (giriş yapmış oyuncu).
-- ------------------------------------------------------------------

-- Marka aç / koşulları güncelle (meslek başına bir marka; yeni koşullar yalnız yeni sözleşmelere uygulanır).
create or replace function public.franchise_marka_ac(p_anahtar text, p_marka text, p_meslek text, p_giris numeric, p_aylik numeric,
  p_royalty numeric, p_sure int, p_min_seviye int, p_kalite numeric, p_il_hakki int, p_bolgeler int[],
  p_bilinirlik numeric, p_itibar numeric, p_sube int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  deger numeric;
  ad text;
  bolge int[];
  yeni_id bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'fr_marka_ac');
  if r is not null then return r; end if;
  deger := tic_deger(kim);
  if deger < 20000000 then raise exception 'fr:deger_yetersiz'; end if;
  if coalesce(p_sube, 0) < 5 then raise exception 'fr:sube_yetersiz'; end if;
  if coalesce(p_itibar, 0) < 55 then raise exception 'fr:itibar_yetersiz'; end if;
  if coalesce(p_bilinirlik, 0) < 15 then raise exception 'fr:bilinirlik_yetersiz'; end if;
  ad := tic_metin(p_marka, 24);
  if char_length(ad) < 2 or p_meslek is null or char_length(p_meslek) not between 2 and 40 then raise exception 'fr:kosul_gecersiz'; end if;
  if p_giris is null or p_aylik is null or p_royalty is null or p_kalite is null
     or p_giris < 0 or p_giris > greatest(50000000, deger * 0.2)
     or p_aylik < 0 or p_aylik > greatest(5000000, deger * 0.02)
     or p_royalty < 0 or p_royalty > 0.15
     or p_sure not between 6 and 60 or p_min_seviye not between 1 and 5
     or p_kalite < 2 or p_kalite > 4.5 or p_il_hakki not between 1 and 10 then
    raise exception 'fr:kosul_gecersiz';
  end if;
  select coalesce(array_agg(distinct x order by x), '{}') into bolge from unnest(coalesce(p_bolgeler, '{}')) x;
  if exists (select 1 from unnest(bolge) x where x not between 1 and 81) then raise exception 'fr:kosul_gecersiz'; end if;
  perform 1 from franchise_marka where sahip = kim for update;
  if (select count(*) from franchise_marka where sahip = kim and meslek <> p_meslek) >= 3 then raise exception 'fr:marka_sinir'; end if;
  insert into franchise_marka as m (sahip, marka, meslek, giris_ucreti, aylik_ucret, royalty, sure_ay, min_seviye, kalite_std,
                                    il_hakki, bolgeler, durum, bilinirlik, itibar, sube_sayisi, bildirim)
  values (kim, ad, p_meslek, round(p_giris, 2), round(p_aylik, 2), round(p_royalty, 4), p_sure, p_min_seviye, round(p_kalite, 2),
          p_il_hakki, bolge, 'acik', least(100, round(p_bilinirlik, 2)), least(100, round(p_itibar, 2)), least(p_sube, 5000), now())
  on conflict (sahip, meslek) do update set marka = excluded.marka, giris_ucreti = excluded.giris_ucreti,
     aylik_ucret = excluded.aylik_ucret, royalty = excluded.royalty, sure_ay = excluded.sure_ay, min_seviye = excluded.min_seviye,
     kalite_std = excluded.kalite_std, il_hakki = excluded.il_hakki, bolgeler = excluded.bolgeler, durum = 'acik',
     bilinirlik = excluded.bilinirlik, itibar = excluded.itibar, sube_sayisi = excluded.sube_sayisi, bildirim = now()
  returning id into yeni_id;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'marka', yeni_id));
end $$;

-- Markayı yeni sözleşmelere kapatır (aktif sözleşmeler süresince sürer).
create or replace function public.franchise_marka_kapat(p_anahtar text, p_marka bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
begin
  r := tic_anahtar(kim, p_anahtar, 'fr_marka_kapat');
  if r is not null then return r; end if;
  update franchise_marka set durum = 'kapali' where id = p_marka and sahip = kim;
  if not found then raise exception 'fr:marka_yok'; end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Marka istatistiği (bilinirlik, itibar, şube). Değer güncellemesi; 4 dakikada bir.
create or replace function public.franchise_marka_bildir(p_marka bigint, p_bilinirlik numeric, p_itibar numeric, p_sube int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  update franchise_marka set bilinirlik = least(100, greatest(0, round(coalesce(p_bilinirlik, 0), 2))),
         itibar = least(100, greatest(0, round(coalesce(p_itibar, 50), 2))),
         sube_sayisi = least(5000, greatest(0, coalesce(p_sube, 0))), bildirim = now()
   where id = p_marka and sahip = kim and bildirim < now() - interval '4 minutes';
  return jsonb_build_object('durum', case when found then 'tamam' else 'ayni' end);
end $$;

-- Franchise al: giriş bedeli sahibe, teminat emanete; il hakkı marka satırı kilidiyle korunur.
create or replace function public.franchise_al(p_anahtar text, p_marka bigint, p_il int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  m record;
  b numeric;
  teminat numeric;
  sid bigint;
begin
  r := tic_anahtar(kim, p_anahtar, 'fr_al');
  if r is not null then return r; end if;
  perform tic_deger(kim);
  select sahip into m from franchise_marka where id = p_marka;
  if m is null then raise exception 'fr:marka_yok'; end if;
  if m.sahip = kim then raise exception 'fr:kendi_marka'; end if;
  perform tic_kilitle(kim, m.sahip);
  select * into m from franchise_marka where id = p_marka for update;
  if m.durum <> 'acik' or not exists (select 1 from companies where user_id = m.sahip) then raise exception 'fr:marka_yok'; end if;
  if p_il is null or p_il not between 1 and 81 or (cardinality(m.bolgeler) > 0 and not p_il = any(m.bolgeler)) then
    raise exception 'fr:bolge_disi';
  end if;
  if (select count(*) from franchise_sozlesme where marka_id = m.id and il = p_il and durum = 'aktif') >= m.il_hakki then
    raise exception 'fr:il_dolu';
  end if;
  if exists (select 1 from franchise_sozlesme where marka_id = m.id and alan = kim and il = p_il and durum = 'aktif') then
    raise exception 'fr:zaten_var';
  end if;
  if (select count(*) from franchise_sozlesme where alan = kim and durum = 'aktif') >= 5 then raise exception 'fr:sozlesme_sinir'; end if;
  teminat := round(m.aylik_ucret * 2, 2);
  select bakiye into b from ticaret_hesap where user_id = kim;
  if coalesce(b, 0) < m.giris_ucreti + teminat then raise exception 'fr:bakiye_yetersiz'; end if;
  insert into franchise_sozlesme (marka_id, sahip, alan, il, giris_ucreti, aylik_ucret, royalty, min_seviye, kalite_std, sure_ay, bitis, son_olay)
  values (m.id, m.sahip, kim, p_il, m.giris_ucreti, m.aylik_ucret, m.royalty, m.min_seviye, m.kalite_std, m.sure_ay,
          now() + make_interval(secs => m.sure_ay * fr_donem_sn()), 'basladi')
  returning id into sid;
  perform fr_aktar(sid, kim, m.sahip, m.giris_ucreti, 'giris', 'hesap', 'hesap');
  perform fr_aktar(sid, kim, kim, teminat, 'teminat', 'hesap', 'emanet');
  update franchise_sozlesme set toplam_odenen = giris_ucreti where id = sid;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'sozlesme', sid, 'marka', m.marka, 'meslek', m.meslek,
    'il', p_il, 'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Dönem (oyun ayı) bildirimi: ücret ticaret hesabından tahsil edilir; yetmezse borç + ihlal.
create or replace function public.franchise_bildir(p_anahtar text, p_sozlesme bigint, p_ciro numeric, p_memnuniyet numeric, p_seviye int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s record;
  izin int;
  ciro numeric;
  ucret numeric;
  b numeric;
  odenen numeric;
  neden text := '';
  mem numeric := least(5, greatest(1, coalesce(p_memnuniyet, 1)));
  sev int := least(5, greatest(1, coalesce(p_seviye, 1)));
begin
  r := tic_anahtar(kim, p_anahtar, 'fr_bildir');
  if r is not null then return r; end if;
  s := fr_kilit(p_sozlesme);
  if s.alan <> kim then raise exception 'fr:yetki_yok'; end if;
  if s.durum <> 'aktif' then raise exception 'fr:sozlesme_kapali'; end if;
  -- Gerçek zamanda tamamlanan dönem sayısı (5 dk tolerans); henüz gelmemiş dönem bildirilemez.
  izin := least(s.sure_ay, floor((extract(epoch from now() - s.baslangic) + 300) / fr_donem_sn())::int);
  if s.son_donem >= izin then raise exception 'fr:erken'; end if;
  ciro := round(least(greatest(0, coalesce(p_ciro, 0)), greatest(5000000, tic_deger(kim) * 0.5)), 2);
  ucret := fr_ucret(ciro, s.aylik_ucret, s.royalty, s.borc);
  select bakiye into b from ticaret_hesap where user_id = kim;
  odenen := least(coalesce(b, 0), ucret);
  perform fr_aktar(s.id, kim, s.sahip, odenen, 'aylik', 'hesap', 'hesap');
  if ucret - odenen > 0 then neden := 'odeme'; end if;
  if mem < s.kalite_std then neden := concat_ws(',', nullif(neden, ''), 'kalite'); end if;
  if sev < s.min_seviye then neden := concat_ws(',', nullif(neden, ''), 'seviye'); end if;
  insert into franchise_donem (sozlesme_id, donem, ciro, ucret, odenen, memnuniyet, seviye, ihlal)
    values (s.id, s.son_donem + 1, ciro, ucret, odenen, mem, sev, neden);
  update franchise_sozlesme set son_donem = son_donem + 1, borc = ucret - odenen,
         ihlal = ihlal + case when neden <> '' then 1 else 0 end,
         toplam_ciro = toplam_ciro + ciro, toplam_odenen = toplam_odenen + odenen, son_memnuniyet = mem,
         son_olay = case when neden <> '' then 'ihlal:' || neden else 'odendi' end, guncellendi = now()
   where id = s.id;
  if s.son_donem + 1 >= s.sure_ay then perform fr_kapat(s.id, 'bitti', 'sure_doldu', false); end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam', 'donem', s.son_donem + 1, 'ucret', ucret,
    'odenen', odenen, 'borc', ucret - odenen, 'ihlal', neden, 'bakiye', (select bakiye from ticaret_hesap where user_id = kim)));
end $$;

-- Fesih: alan her an (teminat ceza), sahip 3+ ihlalde (teminat sahibe).
create or replace function public.franchise_feshet(p_anahtar text, p_sozlesme bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  r jsonb;
  s record;
  b numeric;
  tahsil numeric;
begin
  r := tic_anahtar(kim, p_anahtar, 'fr_feshet');
  if r is not null then return r; end if;
  s := fr_kilit(p_sozlesme);
  if kim not in (s.alan, s.sahip) then raise exception 'fr:yetki_yok'; end if;
  if s.durum <> 'aktif' then raise exception 'fr:sozlesme_kapali'; end if;
  if kim = s.alan then
    select bakiye into b from ticaret_hesap where user_id = s.alan;
    tahsil := least(coalesce(b, 0), s.borc);
    perform fr_aktar(s.id, s.alan, s.sahip, tahsil, 'aylik', 'hesap', 'hesap');
    update franchise_sozlesme set toplam_odenen = toplam_odenen + tahsil where id = s.id;
    perform fr_kapat(s.id, 'feshedildi', 'alan_feshetti', true);
  else
    if s.ihlal < 3 then raise exception 'fr:fesih_sarti_yok'; end if;
    perform fr_kapat(s.id, 'feshedildi', 'sahip_feshetti', true);
  end if;
  return tic_anahtar_yaz(kim, p_anahtar, jsonb_build_object('durum', 'tamam'));
end $$;

-- Açık markalar (başkalarının). p_meslek / p_il filtre.
create or replace function public.franchise_pazari(p_meslek text default null, p_il int default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
begin
  return jsonb_build_object('markalar', coalesce((
    select jsonb_agg(fr_marka_json(m, false) order by m.itibar * (10 + m.bilinirlik) desc, m.id)
      from franchise_marka m
     where m.id in (select x.id from franchise_marka x
                     where x.durum = 'acik' and x.sahip <> kim
                       and exists (select 1 from companies c where c.user_id = x.sahip)
                       and (p_meslek is null or x.meslek = p_meslek)
                       and (p_il is null or cardinality(x.bolgeler) = 0 or p_il = any(x.bolgeler))
                     order by x.itibar * (10 + x.bilinirlik) desc, x.id limit 50)), '[]'::jsonb));
end $$;

-- Durum: önce kendi sözleşmelerimin denetimi işler; markalarım (+sözleşmeleri), aldıklarım, yeni ödemeler, bakiye.
create or replace function public.franchise_durum(p_sonra bigint default 0)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  kim uuid := tic_kim();
  x record;
begin
  for x in select id from franchise_sozlesme where kim in (sahip, alan) and durum = 'aktif' order by id loop
    perform fr_kilit(x.id);
  end loop;
  return jsonb_build_object(
    'bakiye', coalesce((select bakiye from ticaret_hesap where user_id = kim), 0),
    'markalar', coalesce((select jsonb_agg(fr_marka_json(m, true) order by m.id) from franchise_marka m where m.sahip = kim), '[]'::jsonb),
    'alinanlar', coalesce((select jsonb_agg(fr_sozlesme_json(s, s.sahip) order by s.id desc) from franchise_sozlesme s
                            where s.alan = kim and (s.durum = 'aktif' or s.guncellendi > now() - interval '7 days')), '[]'::jsonb),
    'odemeler', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'sozlesme', o.sozlesme_id, 'tur', o.tur, 'tutar', o.tutar,
                            'gelen', o.alan = kim) order by o.id)
                          from (select * from franchise_odeme where id > coalesce(p_sonra, 0) and kim in (odeyen, alan)
                                   and odeyen <> alan order by id limit 200) o), '[]'::jsonb));
end $$;

-- ------------------------------------------------------------------
-- Hesap sıfırlanınca (companies satırı silinince): sözleşmeler kapanır. Sahip silindiyse teminat alana iade,
-- alan silindiyse teminattan borç sahibe, kalan iade (alanın hesabı ticaret.sql tetikleyicisiyle zaten silinir).
-- Markaları yeni sözleşmelere kapanır. (Tetikleyici adı 'fr_' ile başlar: ticaret.sql'dekinden ÖNCE çalışır.)
-- ------------------------------------------------------------------
create or replace function public.fr_sirket_silindi()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  u uuid := old.user_id;
  r record;
begin
  for r in select id, sahip, alan from franchise_sozlesme where u in (sahip, alan) and durum = 'aktif' order by id loop
    perform tic_kilitle(r.sahip, r.alan);
    perform 1 from franchise_sozlesme where id = r.id for update;
    if r.sahip = u then
      update franchise_sozlesme set borc = 0 where id = r.id;
    end if;
    perform fr_kapat(r.id, 'feshedildi', 'hesap_kapandi', false);
  end loop;
  update franchise_marka set durum = 'kapali' where sahip = u;
  return old;
end $$;

drop trigger if exists fr_sirket_silindi on public.companies;
create trigger fr_sirket_silindi after delete on public.companies
  for each row execute function public.fr_sirket_silindi();

-- ------------------------------------------------------------------
-- YETKİLER: yardımcılar kimseye açık değil; RPC'leri yalnızca giriş yapmış oyuncular çağırır.
-- ------------------------------------------------------------------
do $$
declare
  f record;
begin
  for f in select p.oid::regprocedure as imza, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and (p.proname like 'fr\_%' or p.proname like 'franchise\_%') loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.imza);
    if f.proname like 'franchise\_%' then
      execute format('grant execute on function %s to authenticated', f.imza);
    end if;
  end loop;
end $$;
