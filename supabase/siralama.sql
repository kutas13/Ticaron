-- Canlı sıralama: il / ülke / dünya.
--
-- Oyun her kayıtta şirket değerini ve saniyelik büyüme hızını (rate) gönderir. Sıralama, oyuncu
-- oyunda olmasa bile değeri bu hızla ileri taşıyarak hesaplanır; oyundaki "sen yokken en fazla 4 saat
-- çalışır" kuralıyla aynı biçimde en çok 4 saat ileri gider. Böylece liste her an günceldir ve
-- oyuncu girdiğinde bir sıçrama olmaz.
--
-- Supabase panelinde SQL Editor'da bir kez çalıştırın. Tekrar çalıştırmak zararsızdır.

alter table public.companies add column if not exists rate double precision not null default 0;
alter table public.companies add column if not exists countries text[] not null default '{TR}';
alter table public.companies add column if not exists country_values jsonb not null default '{}'::jsonb;

-- Hız sınırı: bildirilen hız 30 dakikada şirket değerinin yarısından fazlasını kazandıramaz.
create or replace function public.canli_deger(v bigint, r double precision, t timestamptz)
returns double precision
language sql stable as $$
  select v + greatest(0, least(coalesce(r, 0), (v * 0.5 + 1000000) / 1800.0))
           * least(greatest(extract(epoch from (now() - t)), 0), 14400)
$$;

-- Şu anki büyüme hızı (4 saat dolduysa 0): uygulama listeyi saniye saniye bununla ilerletir.
create or replace function public.canli_hiz(v bigint, r double precision, t timestamptz)
returns double precision
language sql stable as $$
  select case when extract(epoch from (now() - t)) >= 14400 then 0
              else greatest(0, least(coalesce(r, 0), (v * 0.5 + 1000000) / 1800.0)) end
$$;

-- p_kapsam: 'dunya' (toplam servet), 'ulke' (p_ulke ülkesindeki şirket değeri), 'il' (p_il ilindeki şirketler).
drop function if exists public.siralama_canli(text, int, text);
create or replace function public.siralama_canli(p_kapsam text, p_il int default null, p_ulke text default 'TR')
returns table (user_id uuid, name text, logo int, province int, value double precision, rate double precision)
language sql stable security invoker as $$
  select c.user_id, c.name, c.logo, c.province,
         case
           when p_kapsam = 'ulke' and c.country_values ? p_ulke then
             public.canli_deger(coalesce((c.country_values ->> p_ulke)::bigint, 0), c.rate * coalesce((c.country_values ->> p_ulke)::double precision, 0) / greatest(c.value, 1), c.updated_at)
           else public.canli_deger(c.value, c.rate, c.updated_at)
         end as value,
         case
           when p_kapsam = 'ulke' and c.country_values ? p_ulke then
             public.canli_hiz(coalesce((c.country_values ->> p_ulke)::bigint, 0), c.rate * coalesce((c.country_values ->> p_ulke)::double precision, 0) / greatest(c.value, 1), c.updated_at)
           else public.canli_hiz(c.value, c.rate, c.updated_at)
         end as rate
  from public.companies c
  where case p_kapsam
          when 'il' then c.province = p_il
          when 'ulke' then p_ulke = any(c.countries)
          else true
        end
  order by 5 desc
  limit 50
$$;

grant execute on function public.siralama_canli(text, int, text) to authenticated;
grant execute on function public.canli_deger(bigint, double precision, timestamptz) to authenticated;
grant execute on function public.canli_hiz(bigint, double precision, timestamptz) to authenticated;

create index if not exists companies_countries on public.companies using gin (countries);
