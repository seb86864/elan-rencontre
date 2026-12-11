-- Compteurs publics Élan + création automatique des profils
-- Compatible avec la table public.profiles du fichier supabase-setup.sql.

create table if not exists public.elan_site_stats (
  id integer primary key check (id = 1),
  visits bigint not null default 0
);
insert into public.elan_site_stats (id, visits)
values (1, 0)
on conflict (id) do nothing;

alter table public.elan_site_stats enable row level security;
revoke all on public.elan_site_stats from anon, authenticated;

create or replace function public.elan_record_visit()
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare total bigint;
begin
  insert into public.elan_site_stats (id, visits)
  values (1, 1)
  on conflict (id) do update
    set visits = public.elan_site_stats.visits + 1
  returning visits into total;
  return total;
end;
$$;
revoke all on function public.elan_record_visit() from public;
grant execute on function public.elan_record_visit() to anon, authenticated;

-- Fonction de comptage public : expose uniquement le total, pas les profils.
create or replace function public.elan_member_count()
returns bigint
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::bigint from public.profiles;
$$;
revoke all on function public.elan_member_count() from public;
grant execute on function public.elan_member_count() to anon, authenticated;

-- À chaque inscription Auth, créer une fiche conforme au schéma réel profiles
-- (pseudo et age sont NOT NULL dans supabase-setup.sql).
create or replace function public.elan_create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  profile_pseudo text;
  profile_age integer;
  profile_city text;
begin
  profile_pseudo := new.raw_user_meta_data ->> 'pseudo';
  if profile_pseudo is null or profile_pseudo !~ '^[A-Za-z0-9_.-]{3,20}$' then
    profile_pseudo := 'membre_' || left(replace(new.id::text, '-', ''), 8);
  end if;

  profile_age := case
    when (new.raw_user_meta_data ->> 'age') ~ '^[0-9]{1,2}$'
      and (new.raw_user_meta_data ->> 'age')::integer between 18 and 99
    then (new.raw_user_meta_data ->> 'age')::integer
    else 18
  end;

  profile_city := left(coalesce(new.raw_user_meta_data ->> 'city', ''), 120);

  begin
    insert into public.profiles (id, pseudo, age, city)
    values (new.id, profile_pseudo, profile_age, profile_city)
    on conflict (id) do nothing;
  exception when unique_violation then
    -- Pseudo déjà utilisé : profil provisoire unique, modifiable ensuite.
    insert into public.profiles (id, pseudo, age, city)
    values (new.id, 'membre_' || left(replace(new.id::text, '-', ''), 8), profile_age, profile_city)
    on conflict (id) do nothing;
  end;
  return new;
end;
$$;

drop trigger if exists elan_auth_user_profile on auth.users;
create trigger elan_auth_user_profile
after insert on auth.users
for each row execute function public.elan_create_profile_for_new_user();

-- Rattrapage des comptes Auth déjà créés sans fiche.
insert into public.profiles (id, pseudo, age, city)
select u.id,
       'membre_' || left(replace(u.id::text, '-', ''), 8),
       18,
       ''
from auth.users u
left join public.profiles p on p.id = u.id
where p.id is null
on conflict (id) do nothing;
