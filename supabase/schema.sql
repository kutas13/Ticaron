-- Ticaron veritabanı. Supabase panelinde SQL Editor'e yapıştırıp bir kez çalıştır.

-- Bulut kaydı: herkes yalnızca kendi kaydını görür ve değiştirir.
create table public.saves (
  user_id uuid primary key references auth.users on delete cascade,
  data text not null check (length(data) < 200000),
  updated_at timestamptz not null default now()
);
alter table public.saves enable row level security;
create policy "kendi kaydini okur" on public.saves for select using (auth.uid() = user_id);
create policy "kendi kaydini ekler" on public.saves for insert with check (auth.uid() = user_id);
create policy "kendi kaydini gunceller" on public.saves for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Sıralama: giriş yapan herkes okur, herkes yalnızca kendi şirketini yazar.
-- Not: değeri şimdilik telefon gönderiyor. Yayından önce hile önlemek için
-- hesap sunucuya (Edge Function) taşınmalı.
create table public.companies (
  user_id uuid primary key references auth.users on delete cascade,
  name text not null check (char_length(name) between 3 and 20),
  logo int not null check (logo between 0 and 63),
  province int not null check (province between 1 and 81),
  value bigint not null check (value >= 0),
  updated_at timestamptz not null default now()
);
create index companies_value on public.companies (value desc);
create index companies_province_value on public.companies (province, value desc);
alter table public.companies enable row level security;
create policy "siralamayi herkes gorur" on public.companies for select to authenticated using (true);
create policy "kendi sirketini ekler" on public.companies for insert with check (auth.uid() = user_id);
create policy "kendi sirketini gunceller" on public.companies for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ------------------------------------------------------------------
-- GÜNCELLEMEYLE AÇILACAK: ticaret, ortaklık, ihale.
-- Satır güvenliği açık ve hiçbir politika yok: tablolar şu an kapalıdır.
-- ------------------------------------------------------------------

create table public.trade_offers (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users on delete cascade,
  buyer_id uuid references auth.users on delete set null,
  item text not null,
  quantity int not null check (quantity > 0),
  unit_price numeric not null check (unit_price > 0),
  created_at timestamptz not null default now()
);
alter table public.trade_offers enable row level security;

create table public.partnerships (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  founder_id uuid not null references auth.users on delete cascade,
  target numeric not null check (target > 0),
  created_at timestamptz not null default now()
);
alter table public.partnerships enable row level security;

create table public.partnership_members (
  partnership_id uuid not null references public.partnerships on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  contribution numeric not null default 0 check (contribution >= 0),
  primary key (partnership_id, user_id)
);
alter table public.partnership_members enable row level security;

create table public.tenders (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  province int check (province between 1 and 81),
  opening_price numeric not null check (opening_price > 0),
  ends_at timestamptz not null
);
alter table public.tenders enable row level security;

create table public.tender_bids (
  id uuid primary key default gen_random_uuid(),
  tender_id uuid not null references public.tenders on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  amount numeric not null check (amount > 0),
  created_at timestamptz not null default now()
);
alter table public.tender_bids enable row level security;
