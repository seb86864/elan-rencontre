-- À exécuter dans Supabase SQL Editor pour ajouter les champs de statut Premium.
-- Les membres ne peuvent pas modifier eux-mêmes ces colonnes : seules les fonctions serveur
-- disposant de la clé service_role doivent les mettre à jour.
alter table public.profiles
  add column if not exists is_premium boolean not null default false,
  add column if not exists stripe_customer_id text,
  add column if not exists stripe_subscription_id text,
  add column if not exists premium_until timestamptz;

create index if not exists profiles_premium_idx on public.profiles (is_premium);
