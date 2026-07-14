create extension if not exists pgcrypto;

do $$ begin
  create type public.profile_role as enum ('super_admin', 'store_owner');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.store_status as enum ('active', 'disabled', 'expired');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.announcement_type as enum ('popup', 'ticker');
exception when duplicate_object then null;
end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.profile_role not null default 'store_owner',
  display_name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.stores (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  store_code text not null unique,
  status public.store_status not null default 'active',
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  grace_period_enabled boolean not null default true,
  grace_period_hours integer not null default 48 check (grace_period_hours between 0 and 48),
  primary_color text not null default '#F0BE47',
  secondary_color text not null default '#9E7A28',
  background_color text not null default '#070708',
  logo_url text,
  splash_url text,
  hero_banner_url text,
  support_url text,
  support_whatsapp text,
  support_message text not null default 'Contact store support.',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.store_owners (
  store_id uuid not null references public.stores(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  primary key (store_id, user_id)
);

create table if not exists public.store_private_config (
  store_id uuid primary key references public.stores(id) on delete cascade,
  encrypted_host text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.store_features (
  store_id uuid primary key references public.stores(id) on delete cascade,
  live_enabled boolean not null default true,
  movies_enabled boolean not null default true,
  series_enabled boolean not null default true,
  favorites_enabled boolean not null default true,
  continue_watching_enabled boolean not null default true,
  parental_controls_enabled boolean not null default true,
  airplay_enabled boolean not null default true,
  picture_in_picture_enabled boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  type public.announcement_type not null,
  title text not null,
  body text not null,
  image_url text,
  destination_url text,
  is_active boolean not null default false,
  ticker_duration_seconds integer not null default 6 check (ticker_duration_seconds between 1 and 10),
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.home_sections (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  section_type text not null,
  title text not null,
  sort_order integer not null default 0,
  is_enabled boolean not null default true
);

alter table public.profiles enable row level security;
alter table public.stores enable row level security;
alter table public.store_owners enable row level security;
alter table public.store_private_config enable row level security;
alter table public.store_features enable row level security;
alter table public.announcements enable row level security;
alter table public.home_sections enable row level security;

create or replace function public.is_super_admin()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'super_admin'
  );
$$;

create or replace function public.owns_store(target_store_id uuid)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.store_owners
    where store_id = target_store_id and user_id = auth.uid()
  );
$$;

drop policy if exists "super admins manage profiles" on public.profiles;
create policy "super admins manage profiles" on public.profiles
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "users read own profile" on public.profiles;
create policy "users read own profile" on public.profiles
for select using (id = auth.uid());

drop policy if exists "super admins manage stores" on public.stores;
create policy "super admins manage stores" on public.stores
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners read assigned stores" on public.stores;
create policy "owners read assigned stores" on public.stores
for select using (public.owns_store(id));

drop policy if exists "owners edit allowed store fields" on public.stores;
create policy "owners edit allowed store fields" on public.stores
for update using (public.owns_store(id)) with check (public.owns_store(id));

drop policy if exists "super admins manage ownership" on public.store_owners;
create policy "super admins manage ownership" on public.store_owners
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners read ownership" on public.store_owners;
create policy "owners read ownership" on public.store_owners
for select using (user_id = auth.uid());

drop policy if exists "super admins manage private config" on public.store_private_config;
create policy "super admins manage private config" on public.store_private_config
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners manage private config" on public.store_private_config;
create policy "owners manage private config" on public.store_private_config
for all using (public.owns_store(store_id)) with check (public.owns_store(store_id));

drop policy if exists "owners manage features" on public.store_features;
create policy "owners manage features" on public.store_features
for all using (public.is_super_admin() or public.owns_store(store_id))
with check (public.is_super_admin() or public.owns_store(store_id));

drop policy if exists "owners manage announcements" on public.announcements;
create policy "owners manage announcements" on public.announcements
for all using (public.is_super_admin() or public.owns_store(store_id))
with check (public.is_super_admin() or public.owns_store(store_id));

drop policy if exists "owners manage home sections" on public.home_sections;
create policy "owners manage home sections" on public.home_sections
for all using (public.is_super_admin() or public.owns_store(store_id))
with check (public.is_super_admin() or public.owns_store(store_id));

create or replace function public.validate_store_code(input_store_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
  access_state text;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('access', 'blocked', 'reason', 'not_found');
  end if;

  if s.status <> 'active' then
    access_state := 'blocked';
  elsif now() <= s.expires_at then
    access_state := 'allowed';
  elsif s.grace_period_enabled and now() <= s.expires_at + make_interval(hours => s.grace_period_hours) then
    access_state := 'grace';
  else
    access_state := 'blocked';
  end if;

  return jsonb_build_object(
    'access', access_state,
    'store', jsonb_build_object(
      'id', s.id,
      'name', s.name,
      'store_code', s.store_code,
      'status', s.status,
      'starts_at', s.starts_at,
      'expires_at', s.expires_at,
      'grace_period_enabled', s.grace_period_enabled,
      'grace_period_hours', s.grace_period_hours,
      'primary_color', s.primary_color,
      'secondary_color', s.secondary_color,
      'background_color', s.background_color,
      'logo_url', s.logo_url,
      'splash_url', s.splash_url,
      'hero_banner_url', s.hero_banner_url,
      'support_url', s.support_url,
      'support_whatsapp', s.support_whatsapp,
      'support_message', s.support_message
    )
  );
end;
$$;

grant execute on function public.validate_store_code(text) to anon, authenticated;

create or replace function public.validate_store_code(input_store_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
  f public.store_features;
  access_state text;
  announcement_rows jsonb;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('access', 'blocked', 'reason', 'not_found');
  end if;

  select * into f from public.store_features where store_id = s.id;

  if s.status <> 'active' then
    access_state := 'blocked';
  elsif now() <= s.expires_at then
    access_state := 'allowed';
  elsif s.grace_period_enabled and now() <= s.expires_at + make_interval(hours => s.grace_period_hours) then
    access_state := 'grace';
  else
    access_state := 'blocked';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id,
    'type', a.type,
    'title', a.title,
    'body', a.body,
    'image_url', a.image_url,
    'destination_url', a.destination_url,
    'is_active', a.is_active,
    'ticker_duration_seconds', a.ticker_duration_seconds
  ) order by a.created_at desc), '[]'::jsonb)
  into announcement_rows
  from public.announcements a
  where a.store_id = s.id
    and a.is_active = true
    and (a.starts_at is null or a.starts_at <= now())
    and (a.ends_at is null or a.ends_at >= now());

  return jsonb_build_object(
    'access', access_state,
    'announcements', announcement_rows,
    'store', jsonb_build_object(
      'id', s.id,
      'name', s.name,
      'store_code', s.store_code,
      'status', s.status,
      'starts_at', s.starts_at,
      'expires_at', s.expires_at,
      'grace_period_enabled', s.grace_period_enabled,
      'grace_period_hours', s.grace_period_hours,
      'primary_color_hex', s.primary_color,
      'secondary_color_hex', s.secondary_color,
      'background_color_hex', s.background_color,
      'logo_url', s.logo_url,
      'splash_url', s.splash_url,
      'hero_banner_url', s.hero_banner_url,
      'support_url', s.support_url,
      'support_whatsapp', s.support_whatsapp,
      'support_message', s.support_message,
      'features', jsonb_build_object(
        'live_enabled', coalesce(f.live_enabled, true),
        'movies_enabled', coalesce(f.movies_enabled, true),
        'series_enabled', coalesce(f.series_enabled, true),
        'favorites_enabled', coalesce(f.favorites_enabled, true),
        'continue_watching_enabled', coalesce(f.continue_watching_enabled, true),
        'parental_controls_enabled', coalesce(f.parental_controls_enabled, true),
        'airplay_enabled', coalesce(f.airplay_enabled, true),
        'picture_in_picture_enabled', coalesce(f.picture_in_picture_enabled, true)
      ),
      'xtream_base_url', null
    )
  );
end;
$$;

grant execute on function public.validate_store_code(text) to anon, authenticated;

create or replace function public.get_store_runtime_config(input_store_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
  f public.store_features;
  p public.store_private_config;
begin
  select * into s from public.stores where id = input_store_id;
  if not found then
    raise exception 'store_not_found';
  end if;

  select * into f from public.store_features where store_id = s.id;
  select * into p from public.store_private_config where store_id = s.id;

  return jsonb_build_object(
    'id', s.id,
    'name', s.name,
    'store_code', s.store_code,
    'status', s.status,
    'starts_at', s.starts_at,
    'expires_at', s.expires_at,
    'grace_period_enabled', s.grace_period_enabled,
    'grace_period_hours', s.grace_period_hours,
    'primary_color_hex', s.primary_color,
    'secondary_color_hex', s.secondary_color,
    'background_color_hex', s.background_color,
    'logo_url', s.logo_url,
    'splash_url', s.splash_url,
    'hero_banner_url', s.hero_banner_url,
    'support_url', s.support_url,
    'support_whatsapp', s.support_whatsapp,
    'support_message', s.support_message,
    'features', jsonb_build_object(
      'live_enabled', coalesce(f.live_enabled, true),
      'movies_enabled', coalesce(f.movies_enabled, true),
      'series_enabled', coalesce(f.series_enabled, true),
      'favorites_enabled', coalesce(f.favorites_enabled, true),
      'continue_watching_enabled', coalesce(f.continue_watching_enabled, true),
      'parental_controls_enabled', coalesce(f.parental_controls_enabled, true),
      'airplay_enabled', coalesce(f.airplay_enabled, true),
      'picture_in_picture_enabled', coalesce(f.picture_in_picture_enabled, true)
    ),
    'xtream_base_url', p.encrypted_host
  );
end;
$$;

grant execute on function public.get_store_runtime_config(uuid) to anon, authenticated;
