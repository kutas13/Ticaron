-- Ticaron: HER ŞEYİ SİL. Bütün oyuncu verileri ve bütün kullanıcı hesapları kalıcı olarak silinir.
-- GERİ ALINAMAZ. Yedek alınmaz.
--
-- Silinenler: oyun kayıtları, şirketler, sıralama, oyuncu ID'leri, sohbet, şikayetler, haberler,
-- pazar payları, ticaret (hesap, stok, ilan, teklif, sözleşme, işlem, değerlendirme, defter),
-- franchise, ortaklık/borsa, ihaleler ve giriş hesapları (Google girişleri dahil).
-- Kalanlar: oyunun sabit katalogları (ticaret_mal: mal listesi, ticaret_il: il koordinatları),
-- tablo yapıları ve fonksiyonlar. Oyun kurulu kalır, herkes sıfırdan kayıt olur.
--
-- Supabase SQL Editor'de bir kez çalıştır.

do $$
declare
  t text;
  silinecek text[] := '{}';
begin
  foreach t in array array[
    'saves','companies','profiles','messages','reports','news','pazar_ozet','pazar_gonderim',
    'franchise_marka','franchise_sozlesme','franchise_donem','franchise_odeme',
    'ort_sirket','ort_pay','ort_emir','ort_teklif','ort_hareket','ort_fiyat',
    'ticaret_hesap','ticaret_stok','ticaret_ilan','ticaret_teklif','ticaret_sozlesme',
    'ticaret_islem','ticaret_degerlendirme','ticaret_defter','ticaret_anahtar',
    'partnerships','partnership_members','tenders','tender_bids','trade_offers'
  ] loop
    if to_regclass('public.' || t) is not null then
      silinecek := silinecek || format('public.%I', t);
    end if;
  end loop;
  execute 'truncate table ' || array_to_string(silinecek, ', ') || ' restart identity cascade';
end $$;

-- Bütün giriş hesapları (oturumlar ve Google bağlantıları da birlikte silinir).
delete from auth.users;

-- Eski sürümdeki telefonlar eski şirketi buluta geri yazamasın: yalnızca yeni sezonun kayıtları kabul edilir.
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

-- Kontrol: hepsi 0 olmalı.
select (select count(*) from auth.users) as hesap,
       (select count(*) from public.saves) as kayit,
       (select count(*) from public.companies) as sirket;
