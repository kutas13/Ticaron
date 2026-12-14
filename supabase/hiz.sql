-- Oyuncuya özel hız. Oyuncu kendi satırını yalnız okuyabilir, değiştiremez.
alter table public.profiles add column if not exists hiz numeric not null default 1 check (hiz between 0.5 and 5);
update public.profiles set hiz = 1.5 where code = 'TC-DEQF43GA' returning code, hiz;
