-- Élan Rencontre : migration Supabase (à exécuter dans Supabase SQL Editor)
-- Authentification via Supabase Auth ; aucun mot de passe n'est stocké dans profiles.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null unique,
  age integer not null check (age between 18 and 120),
  city text not null default '',
  bio text not null default '',
  interests text[] not null default '{}',
  photo_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_pseudo_format check (pseudo ~ '^[A-Za-z0-9_.-]{3,20}$')
);
create unique index if not exists profiles_pseudo_lower_idx on public.profiles (lower(pseudo));
alter table public.profiles enable row level security;
drop policy if exists "Members can view profiles" on public.profiles;
create policy "Members can view profiles" on public.profiles
  for select to authenticated using (true);
drop policy if exists "Members create own profile" on public.profiles;
create policy "Members create own profile" on public.profiles
  for insert to authenticated with check (auth.uid() = id);
drop policy if exists "Members update own profile" on public.profiles;
create policy "Members update own profile" on public.profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
