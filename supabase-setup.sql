-- Élan Rencontre : migration Supabase (à exécuter dans Supabase SQL Editor)
-- Authentification via Supabase Auth ; aucun mot de passe n'est stocké dans profiles.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null unique,
  age integer not null check (age between 18 and 99),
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
create policy "Members can view profiles" on public.profiles for select to authenticated using (true);
drop policy if exists "Members create own profile" on public.profiles;
create policy "Members create own profile" on public.profiles for insert to authenticated with check (auth.uid() = id);
drop policy if exists "Members update own profile" on public.profiles;
create policy "Members update own profile" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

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
create policy "Members send own likes" on public.likes for insert to authenticated with check (auth.uid() = from_user and from_user <> to_user);
drop policy if exists "Members view likes sent or received" on public.likes;
create policy "Members view likes sent or received" on public.likes for select to authenticated using (auth.uid() = from_user or auth.uid() = to_user);
drop policy if exists "Members remove own likes" on public.likes;
create policy "Members remove own likes" on public.likes for delete to authenticated using (auth.uid() = from_user);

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
create policy "Members read their private messages" on public.messages for select to authenticated using (auth.uid() = from_user or auth.uid() = to_user);
drop policy if exists "Members send private messages" on public.messages;
create policy "Members send private messages" on public.messages for insert to authenticated with check (auth.uid() = from_user and from_user <> to_user);
drop policy if exists "Recipients mark messages read" on public.messages;
create policy "Recipients mark messages read" on public.messages for update to authenticated using (auth.uid() = to_user) with check (auth.uid() = to_user);

-- Empêche un destinataire de modifier le texte, l'expéditeur ou la date d'un message.
create or replace function public.protect_message_content()
returns trigger language plpgsql security invoker set search_path = public
as $$
begin
  if new.id <> old.id or new.from_user <> old.from_user or new.to_user <> old.to_user
     or new.body <> old.body or new.created_at <> old.created_at then
    raise exception 'Le contenu et les participants d’un message sont immuables.';
  end if;
  if new.read_at is distinct from old.read_at and
     (auth.uid() is distinct from old.to_user or old.read_at is not null or new.read_at is null) then
    raise exception 'Seul le destinataire peut marquer un message non lu comme lu.';
  end if;
  return new;
end;
$$;
drop trigger if exists protect_message_content on public.messages;
create trigger protect_message_content before update on public.messages
for each row execute function public.protect_message_content();


-- Photos de profil : bucket public pour afficher les avatars, écriture limitée au dossier de chaque membre.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos', 'profile-photos', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Members upload own profile photos" on storage.objects;
create policy "Members upload own profile photos" on storage.objects
for insert to authenticated with check (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Members update own profile photos" on storage.objects;
create policy "Members update own profile photos" on storage.objects
for update to authenticated using (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Members delete own profile photos" on storage.objects;
create policy "Members delete own profile photos" on storage.objects
for delete to authenticated using (bucket_id = 'profile-photos' and (storage.foldername(name))[1] = auth.uid()::text);


-- Blocages et signalements : tables nécessaires aux fonctions de modération de l'application.
create table if not exists public.blocks (
  id bigint generated always as identity primary key,
  blocker uuid not null references auth.users(id) on delete cascade,
  blocked uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint blocks_no_self check (blocker <> blocked),
  constraint blocks_unique_pair unique (blocker, blocked)
);
alter table public.blocks enable row level security;
drop policy if exists "Members view own blocks" on public.blocks;
create policy "Members view own blocks" on public.blocks for select to authenticated using (auth.uid() = blocker);
drop policy if exists "Members create own blocks" on public.blocks;
create policy "Members create own blocks" on public.blocks for insert to authenticated with check (auth.uid() = blocker and blocker <> blocked);
drop policy if exists "Members remove own blocks" on public.blocks;
create policy "Members remove own blocks" on public.blocks for delete to authenticated using (auth.uid() = blocker);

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
create index if not exists reports_pending_idx on public.reports (status, created_at);
alter table public.reports enable row level security;
drop policy if exists "Members submit own reports" on public.reports;
create policy "Members submit own reports" on public.reports for insert to authenticated with check (auth.uid() = reporter and reporter <> reported and status = 'pending');
drop policy if exists "Members view own reports" on public.reports;
create policy "Members view own reports" on public.reports for select to authenticated using (auth.uid() = reporter);

-- Fonction sécurisée : seules les deux personnes concernées peuvent vérifier un blocage.
create or replace function public.is_blocked_between(user_a uuid, user_b uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.blocks
    where (blocker = user_a and blocked = user_b)
       or (blocker = user_b and blocked = user_a)
  )
  and (auth.uid() = user_a or auth.uid() = user_b);
$$;
revoke all on function public.is_blocked_between(uuid, uuid) from public;
grant execute on function public.is_blocked_between(uuid, uuid) to authenticated;

-- Retire les anciennes règles publiques permissives, puis masque les profils en cas de blocage mutuel.
drop policy if exists "Members view profiles" on public.profiles;
drop policy if exists "Members can view profiles" on public.profiles;
drop policy if exists "Members view profiles unless blocked" on public.profiles;
create policy "Members view profiles unless blocked" on public.profiles
for select to authenticated using (
  auth.uid() = id or not public.is_blocked_between(auth.uid(), id)
);

-- Interdit likes et messages si l'un des deux membres a bloqué l'autre.
drop policy if exists "Members send own likes" on public.likes;
create policy "Members send own likes" on public.likes for insert to authenticated
with check (auth.uid() = from_user and from_user <> to_user and not public.is_blocked_between(from_user, to_user));
drop policy if exists "Members send private messages" on public.messages;
create policy "Members send private messages" on public.messages for insert to authenticated
with check (auth.uid() = from_user and from_user <> to_user and not public.is_blocked_between(from_user, to_user));
