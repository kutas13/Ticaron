-- Ticaron: oyuncu haberleri ("X şirketi yeni dükkan açtı", "Y şirketi 10 Mn değerini aştı").
-- Supabase panelinde SQL Editor'e yapıştırıp Run'a bas (schema.sql ve sohbet.sql'den sonra).
-- Tekrar çalıştırmak zararsızdır.

create table if not exists public.news (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users on delete cascade,
  kind text not null check (kind in ('sube', 'deger', 'yildiz')),
  body text not null check (char_length(body) between 1 and 160),
  created_at timestamptz not null default now()
);
create index if not exists news_id on public.news (id desc);
alter table public.news enable row level security;
drop policy if exists "haberi giris yapan okur" on public.news;
create policy "haberi giris yapan okur" on public.news for select to authenticated using (true);
-- Doğrudan ekleme yok: haberler yalnızca aşağıdaki fonksiyondan geçer; metni sunucu kurar.

create or replace function public.haber_yaz(tur text, a text default '', b text default '')
returns void language plpgsql security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  ad text;
  metin text;
begin
  if kim is null then raise exception 'giris_yok'; end if;
  select name into ad from companies where user_id = kim;
  if ad is null or uygunsuz_mu(ad) then return; end if;
  a := btrim(coalesce(a, ''));
  b := btrim(coalesce(b, ''));
  if tur = 'sube' then
    if a !~ '^[A-Za-zÇĞİÖŞÜçğıöşü ./-]{2,30}$' or b !~ '^[A-Za-zÇĞİÖŞÜçğıöşü ]{2,20}$' then return; end if;
    metin := ad || ' şirketi ' || b || ' ilinde yeni bir ' || lower(a) || ' açtı.';
  elsif tur = 'deger' then
    if a !~ '^₺[0-9.,]{1,6} (Mn|Milyar)$' then return; end if;
    metin := ad || ' şirketi ' || a || ' değerini aştı.';
  elsif tur = 'yildiz' then
    if a !~ '^[0-9]{1,3}$' then return; end if;
    metin := ad || ' şirketi ' || a || '. franchise yıldızını aldı.';
  else
    return;
  end if;
  -- Sıklık sınırı ve aynı haberi tekrar yazmama.
  if exists (select 1 from news where user_id = kim and created_at > now() - interval '10 seconds')
     or (select count(*) from news where user_id = kim and created_at > now() - interval '1 hour') >= 30
     or exists (select 1 from news where user_id = kim and body = metin and created_at > now() - interval '1 day') then
    return;
  end if;
  insert into news (user_id, kind, body) values (kim, tur, metin);
end $$;

revoke execute on function public.haber_yaz(text, text, text) from public, anon;
grant execute on function public.haber_yaz(text, text, text) to authenticated;
