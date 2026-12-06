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

-- Likes : un membre peut envoyer un like en son nom et lire les likes le concernant.
create table if not exists public.likes (
  id bigint generated always as identity primary key,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint likes_no_self check (from_user <> to_user),
  constraint likes_unique_pair unique (from_user,to_user)
);
alter table public.likes enable row level security;
drop policy if exists "Members send own likes" on public.likes;
create policy "Members send own likes" on public.likes
  for insert to authenticated with check (auth.uid() = from_user);
drop policy if exists "Members view likes sent or received" on public.likes;
create policy "Members view likes sent or received" on public.likes
  for select to authenticated using (auth.uid() = from_user or auth.uid() = to_user);
drop policy if exists "Members remove own likes" on public.likes;
create policy "Members remove own likes" on public.likes
  for delete to authenticated using (auth.uid() = from_user);

-- Messagerie privée : un message n'est visible que par son expéditeur et son destinataire.
create table if not exists public.messages (
  id bigint generated always as identity primary key,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  constraint messages_no_self check (from_user <> to_user)
);
create index if not exists messages_inbox_idx on public.messages (to_user, created_at desc);
create index if not exists messages_sent_idx on public.messages (from_user, created_at desc);
alter table public.messages enable row level security;
drop policy if exists "Members read their private messages" on public.messages;
create policy "Members read their private messages" on public.messages
  for select to authenticated using (auth.uid() = from_user or auth.uid() = to_user);
drop policy if exists "Members send private messages" on public.messages;
create policy "Members send private messages" on public.messages
  for insert to authenticated with check (auth.uid() = from_user);
drop policy if exists "Recipients mark messages read" on public.messages;
create policy "Recipients mark messages read" on public.messages
  for update to authenticated using (auth.uid() = to_user) with check (auth.uid() = to_user);
