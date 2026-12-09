-- Compteurs publics Élan + création automatique des profils
-- Compatible avec la table public.profiles existante (id UUID, pseudo/age facultatifs).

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

-- À chaque inscription Auth, créer la fiche membre automatiquement.
create or replace function public.elan_create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id)
  values (new.id)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists elan_auth_user_profile on auth.users;
create trigger elan_auth_user_profile
after insert on auth.users
for each row execute function public.elan_create_profile_for_new_user();

-- Rattrapage des comptes Auth déjà créés sans fiche (dont le compte actuel).
insert into public.profiles (id)
select u.id
from auth.users u
left join public.profiles p on p.id = u.id
where p.id is null
on conflict (id) do nothing;
