-- Ticaron: YENİ SEZON. Herkesin oyun verisi sıfırlanır; giriş hesapları, oyuncu ID'leri ve
-- sohbet engelleri (profiles) kalır. Supabase SQL Editor'de BİR KEZ çalıştır.
-- Silinen her tablo önce "yedek" şemasına kopyalanır. İkinci kez çalıştırılırsa hata verip
-- hiçbir şeyi silmez.
do $$
declare
  t text;
  silinecek text[] := '{}';
begin
  create schema yedek;
  revoke all on schema yedek from public, anon, authenticated;
  foreach t in array array[
    'saves','companies','messages','reports','news','pazar_ozet','pazar_gonderim',
    'franchise_marka','franchise_sozlesme','franchise_donem','franchise_odeme',
    'ort_sirket','ort_pay','ort_emir','ort_teklif','ort_hareket','ort_fiyat',
    'ticaret_hesap','ticaret_stok','ticaret_ilan','ticaret_teklif','ticaret_sozlesme',
    'ticaret_islem','ticaret_degerlendirme','ticaret_defter','ticaret_anahtar'
  ] loop
    if to_regclass('public.' || t) is not null then
      execute format('create table yedek.%I as table public.%I', t, t);
      silinecek := silinecek || format('public.%I', t);
    end if;
  end loop;
  execute 'truncate table ' || array_to_string(silinecek, ', ');
end $$;

-- Eski sürümdeki telefonlar eski kaydı buluta geri yazamasın.
create or replace function public.eski_sezon_engeli()
returns trigger language plpgsql as $$
begin
  if coalesce((new.data::jsonb->>'sz')::int, 1) < 2 then
    raise exception 'eski_sezon';
  end if;
  return new;
end $$;

drop trigger if exists eski_sezon_engeli on public.saves;
create trigger eski_sezon_engeli before insert or update on public.saves
  for each row execute function public.eski_sezon_engeli();
