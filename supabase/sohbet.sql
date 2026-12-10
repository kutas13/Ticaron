-- Ticaron: oyuncu ID'si, canlı sohbet, şikayet ve hesap silme.
-- Supabase panelinde SQL Editor'e yapıştırıp Run'a bas (schema.sql'den sonra).
-- Tekrar çalıştırmak zararsızdır.

-- ------------------------------------------------------------------
-- Oyuncu ID'si: her hesabın değişmeyen, benzersiz bir kodu var (TC-XXXXXXXX).
-- ------------------------------------------------------------------
create table if not exists public.profiles (
  user_id uuid primary key references auth.users on delete cascade,
  code text not null unique check (code ~ '^TC-[A-HJ-NP-Z2-9]{8}$'),
  banned boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
drop policy if exists "kendi profilini gorur" on public.profiles;
create policy "kendi profilini gorur" on public.profiles for select using (auth.uid() = user_id);
-- Ekleme ve güncelleme politikası yok: ID yalnızca aşağıdaki fonksiyonla oluşur.

-- Profili döndürür, yoksa oluşturur. Cihazdaki misafir ID'si boştaysa o korunur.
create or replace function public.benim_profilim(istenen text default null)
returns text language plpgsql security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  kod text;
  harfler constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if kim is null then raise exception 'giris_yok'; end if;
  select code into kod from profiles where user_id = kim;
  if kod is not null then return kod; end if;

  kod := istenen;
  if kod is null or kod !~ '^TC-[A-HJ-NP-Z2-9]{8}$' or exists (select 1 from profiles where code = kod) then
    loop
      select 'TC-' || string_agg(substr(harfler, 1 + floor(random() * 32)::int, 1), '')
        into kod from generate_series(1, 8);
      exit when not exists (select 1 from profiles where code = kod);
    end loop;
  end if;
  insert into profiles (user_id, code) values (kim, kod) on conflict (user_id) do nothing;
  select code into kod from profiles where user_id = kim;
  return kod;
end $$;

-- ------------------------------------------------------------------
-- Küfür filtresi (sunucu tarafı). Uygulamadaki lib/filter.dart ile aynı kurallar.
-- ------------------------------------------------------------------
create or replace function public.uygunsuz_mu(metin text)
returns boolean language plpgsql immutable as $$
declare
  x text;
  sade text;
begin
  x := lower(replace(replace(metin, 'İ', 'i'), 'I', 'ı'));
  x := translate(x, 'çşğöüâîû013457@$', 'csgouaiuoieastas');
  -- Bağlantı ve telefon numarası da yasak.
  if metin ~* '(https?://|www\.|\.(com|net|org|xyz)\M)' or metin ~ '(\d[\s.-]?){10,}' then
    return true;
  end if;
  x := regexp_replace(x, '[^a-zı]+', ' ', 'g');
  -- "s i k t i r" gibi harf harf yazılanları birleştir.
  loop
    sade := regexp_replace(x, '(^| )([a-zı]) ([a-zı])( |$)', '\1\2\3\4');
    exit when sade = x;
    x := sade;
  end loop;
  -- Uzatmaları kısalt: "siiiktir" -> "siktir".
  x := regexp_replace(x, '(.)\1+', '\1', 'g');

  -- Kelimenin başında geçmesi yeterli olanlar (ı/i farkı gözetilmez).
  if replace(x, 'ı', 'i') ~ '\m(orospu|orosbu|orspu|siktir|yarak|amcik|aminak|pezevenk|kahpe|ibne|gavat|kaltak|yavsak|serefsiz|gerizekali|fuck|bitch)' then
    return true;
  end if;
  -- ı/i ayrımı önemli olanlar ("sıkışık" küfür değildir).
  if x ~ '\m(sikey|siker|sikik|sikis|sikti|ananı|anani)' then
    return true;
  end if;
  -- Yalnızca tek başına kelime olduğunda yasak olanlar.
  return x ~ '\m(am|amk|amq|aq|mk|oc|pic|picler|got|gotun|gotune|sik|sikim|sikin|salak|aptal|mal herif)\M';
end $$;

-- ------------------------------------------------------------------
-- Sohbet mesajları
-- ------------------------------------------------------------------
create table if not exists public.messages (
  id bigint generated always as identity primary key,
  room int not null check (room between 0 and 81), -- 0: Türkiye, diğerleri il plakası
  user_id uuid not null references auth.users on delete cascade,
  code text not null,
  name text not null,
  logo int not null default 0,
  body text not null check (char_length(body) between 1 and 200),
  hidden boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists messages_room on public.messages (room, id desc);
create index if not exists messages_user on public.messages (user_id, created_at desc);
alter table public.messages enable row level security;
drop policy if exists "sohbeti giris yapan okur" on public.messages;
create policy "sohbeti giris yapan okur" on public.messages for select to authenticated using (true);
-- Doğrudan ekleme yok: mesajlar yalnızca denetleyen fonksiyondan geçer.

create or replace function public.mesaj_gonder(oda int, metin text)
returns void language plpgsql security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  kod text;
  sirket record;
  temiz text := btrim(regexp_replace(metin, '\s+', ' ', 'g'));
begin
  if kim is null then raise exception 'giris_yok'; end if;
  kod := benim_profilim();
  if (select banned from profiles where user_id = kim) then raise exception 'engelli'; end if;
  if char_length(temiz) < 1 or char_length(temiz) > 200 then raise exception 'uzunluk'; end if;
  if exists (select 1 from messages where user_id = kim and created_at > now() - interval '3 seconds')
     or (select count(*) from messages where user_id = kim and created_at > now() - interval '1 minute') >= 12 then
    raise exception 'cok_hizli';
  end if;
  if uygunsuz_mu(temiz) then raise exception 'uygunsuz'; end if;
  select name, logo into sirket from companies where user_id = kim;
  if sirket.name is null or uygunsuz_mu(sirket.name) then
    sirket.name := 'Oyuncu';
    sirket.logo := 0;
  end if;
  insert into messages (room, user_id, code, name, logo, body)
  values (oda, kim, kod, sirket.name, sirket.logo, temiz);
end $$;

-- ------------------------------------------------------------------
-- Şikayet: üç farklı kişi şikayet ederse mesaj gizlenir.
-- ------------------------------------------------------------------
create table if not exists public.reports (
  message_id bigint not null references public.messages on delete cascade,
  reporter_id uuid not null references auth.users on delete cascade,
  created_at timestamptz not null default now(),
  primary key (message_id, reporter_id)
);
alter table public.reports enable row level security;

create or replace function public.mesaj_sikayet(mesaj bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'giris_yok'; end if;
  insert into reports (message_id, reporter_id) values (mesaj, auth.uid()) on conflict do nothing;
  update messages set hidden = true
   where id = mesaj and (select count(*) from reports where message_id = mesaj) >= 3;
end $$;

-- ------------------------------------------------------------------
-- Hesap silme (App Store şartı). Kayıt, şirket, profil ve mesajlar birlikte silinir.
-- ------------------------------------------------------------------
create or replace function public.hesabimi_sil()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'giris_yok'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.benim_profilim(text), public.mesaj_gonder(int, text),
  public.mesaj_sikayet(bigint), public.hesabimi_sil() from public, anon;
grant execute on function public.benim_profilim(text), public.mesaj_gonder(int, text),
  public.mesaj_sikayet(bigint), public.hesabimi_sil() to authenticated;

-- Yeni mesajlar anında gelsin.
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null;
end $$;

-- Bir oyuncuyu sohbetten engellemek için (ID'yi şikayet edilen mesajdan alırsın):
--   update public.profiles set banned = true where code = 'TC-XXXXXXXX';
