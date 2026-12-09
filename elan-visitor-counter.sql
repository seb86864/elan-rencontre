-- Compteur global des visites de la page d'accueil Élan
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


-- Expose uniquement le nombre total de profils, sans révéler leurs données.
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
