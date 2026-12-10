-- Ticaron: hesabı sıfırlama. Supabase SQL Editor'e yapıştırıp Run'a bas (sohbet.sql'den sonra).
-- Giriş hesabı kalır; oyun kaydı, şirket ve mesajlar silinir, oyuncuya yeni bir ID verilir.
-- Sohbet engeli (banned) sıfırlamayla kalkmaz.
create or replace function public.hesabimi_sifirla()
returns text language plpgsql security definer set search_path = public as $$
declare
  kim uuid := auth.uid();
  kod text;
  harfler constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if kim is null then raise exception 'giris_yok'; end if;
  delete from messages where user_id = kim;
  delete from companies where user_id = kim;
  delete from saves where user_id = kim;
  loop
    select 'TC-' || string_agg(substr(harfler, 1 + floor(random() * 32)::int, 1), '')
      into kod from generate_series(1, 8);
    exit when not exists (select 1 from profiles where code = kod);
  end loop;
  insert into profiles (user_id, code) values (kim, kod)
    on conflict (user_id) do update set code = excluded.code;
  return kod;
end $$;

revoke execute on function public.hesabimi_sifirla() from public, anon;
grant execute on function public.hesabimi_sifirla() to authenticated;
