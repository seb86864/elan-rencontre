-- Élan Rencontre : sécurité communautaire et photos de profil
-- À exécuter dans Supabase SQL Editor après supabase-setup.sql.

-- Photos : bucket public pour afficher les avatars, écriture limitée au dossier personnel.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos', 'profile-photos', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Members upload own profile photos" on storage.objects;
create policy "Members upload own profile photos" on storage.objects
for insert to authenticated
with check (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Members update own profile photos" on storage.objects;
create policy "Members update own profile photos" on storage.objects
for update to authenticated
using (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Members delete own profile photos" on storage.objects;
create policy "Members delete own profile photos" on storage.objects
for delete to authenticated
using (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);

-- Blocage : un membre peut bloquer/débloquer quelqu'un et consulter ses propres blocages.
create table if not exists public.blocks (
  blocker uuid not null references auth.users(id) on delete cascade,
  blocked uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked),
  constraint blocks_no_self check (blocker <> blocked)
);
alter table public.blocks enable row level security;
drop policy if exists "Members create own blocks" on public.blocks;
create policy "Members create own blocks" on public.blocks
for insert to authenticated with check (auth.uid() = blocker and blocker <> blocked);
drop policy if exists "Members view own blocks" on public.blocks;
create policy "Members view own blocks" on public.blocks
for select to authenticated using (auth.uid() = blocker);
drop policy if exists "Members remove own blocks" on public.blocks;
create policy "Members remove own blocks" on public.blocks
for delete to authenticated using (auth.uid() = blocker);

-- Fonction privée pour vérifier un blocage entre deux membres, même si la ligne de blocage est invisible à l'autre membre.
create or replace function public.is_blocked_between(user_a uuid, user_b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case
    when auth.uid() is null or (auth.uid() <> user_a and auth.uid() <> user_b) then false
    else exists (
      select 1 from public.blocks
      where (blocker = user_a and blocked = user_b)
         or (blocker = user_b and blocked = user_a)
    )
  end;
$$;
revoke all on function public.is_blocked_between(uuid, uuid) from public;
grant execute on function public.is_blocked_between(uuid, uuid) to authenticated;

-- Masque les profils lorsqu'un blocage existe dans l'un ou l'autre sens.
drop policy if exists "Members can view profiles" on public.profiles;
drop policy if exists "Members view profiles" on public.profiles;
drop policy if exists "Members view profiles unless blocked" on public.profiles;
create policy "Members view profiles" on public.profiles
for select to authenticated using (auth.uid() = id or not public.is_blocked_between(auth.uid(), id));

-- Un blocage empêche les likes et messages dans les deux sens.
drop policy if exists "Members send own likes" on public.likes;
create policy "Members send own likes" on public.likes
for insert to authenticated
with check (auth.uid() = from_user and from_user <> to_user
  and not public.is_blocked_between(from_user, to_user));

drop policy if exists "Members send private messages" on public.messages;
create policy "Members send private messages" on public.messages
for insert to authenticated
with check (auth.uid() = from_user and from_user <> to_user
  and not public.is_blocked_between(from_user, to_user));

-- Signalements : privés, un membre peut envoyer un signalement mais ne peut pas les lire/modifier.
create table if not exists public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null references auth.users(id) on delete cascade,
  reported uuid not null references auth.users(id) on delete cascade,
  reason text not null check (reason in ('fake_profile','harassment','inappropriate_photo','spam','other')),
  details text not null default '' check (char_length(details) <= 1000),
  created_at timestamptz not null default now(),
  status text not null default 'pending' check (status in ('pending','reviewed','actioned')),
  constraint reports_no_self check (reporter <> reported)
);
alter table public.reports add column if not exists status text not null default 'pending' check (status in ('pending','reviewed','actioned'));
create index if not exists reports_pending_idx on public.reports (status, created_at);
alter table public.reports enable row level security;
drop policy if exists "Members submit own reports" on public.reports;
create policy "Members submit own reports" on public.reports
for insert to authenticated
with check (auth.uid() = reporter and reporter <> reported and status = 'pending');
