-- Bozulmuş Türkçe harfleri (ş -> ┼ş gibi) haberlerde ve sunucu fonksiyonlarında düzeltir.
create or replace function pg_temp.duzelt(t text) returns text language plpgsql as $f$
declare
  cift text[];
begin
  foreach cift slice 1 in array array[
    ['├ğ','ç'],['├ç','Ç'],['─ş','ğ'],['─Ş','Ğ'],['─▒','ı'],['─░','İ'],['├Â','ö'],['├û','Ö'],
    ['┼ş','ş'],['┼Ş','Ş'],['├╝','ü'],['├£','Ü'],['Ôé║','₺']
  ] loop
    t := replace(t, cift[1], cift[2]);
  end loop;
  return t;
end $f$;

update public.news set body = pg_temp.duzelt(body) where body <> pg_temp.duzelt(body);

do $$
declare
  f record;
begin
  for f in
    select pg_get_functiondef(p.oid) as tanim
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prokind = 'f'
  loop
    if f.tanim <> pg_temp.duzelt(f.tanim) then
      execute pg_temp.duzelt(f.tanim);
    end if;
  end loop;
end $$;

select body from public.news order by id desc limit 3;
