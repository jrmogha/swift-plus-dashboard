create extension if not exists pgcrypto;

alter table public.stores
  alter column grace_period_hours set default 48;

do $$ begin
  alter table public.stores
    add constraint stores_code_format_chk
    check (store_code = upper(store_code) and store_code ~ '^[A-Z0-9][A-Z0-9_-]{2,31}$');
exception when duplicate_object then null;
end $$;

do $$ begin
  alter table public.stores
    add constraint stores_color_format_chk
    check (
      primary_color ~ '^#[0-9A-Fa-f]{6}$'
      and secondary_color ~ '^#[0-9A-Fa-f]{6}$'
      and background_color ~ '^#[0-9A-Fa-f]{6}$'
    );
exception when duplicate_object then null;
end $$;

do $$ begin
  alter table public.stores
    add constraint stores_urls_chk
    check (
      (logo_url is null or logo_url ~ '^https://')
      and (splash_url is null or splash_url ~ '^https://')
      and (hero_banner_url is null or hero_banner_url ~ '^https://')
      and (support_url is null or support_url ~ '^https://')
    );
exception when duplicate_object then null;
end $$;

do $$ begin
  alter table public.stores
    add constraint stores_expiry_order_chk
    check (expires_at > starts_at);
exception when duplicate_object then null;
end $$;

do $$ begin
  alter table public.store_private_config
    add constraint store_private_config_host_chk
    check (encrypted_host ~ '^https://[^[:space:]]+$');
exception when duplicate_object then null;
end $$;

create index if not exists stores_store_code_idx on public.stores (store_code);
create index if not exists store_owners_user_id_idx on public.store_owners (user_id);
create index if not exists store_owners_store_id_idx on public.store_owners (store_id);
create index if not exists announcements_store_active_idx on public.announcements (store_id, is_active, starts_at, ends_at);
create index if not exists home_sections_store_sort_idx on public.home_sections (store_id, sort_order);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists stores_touch_updated_at on public.stores;
create trigger stores_touch_updated_at
before update on public.stores
for each row execute function public.touch_updated_at();

drop trigger if exists store_features_touch_updated_at on public.store_features;
create trigger store_features_touch_updated_at
before update on public.store_features
for each row execute function public.touch_updated_at();

drop trigger if exists store_private_config_touch_updated_at on public.store_private_config;
create trigger store_private_config_touch_updated_at
before update on public.store_private_config
for each row execute function public.touch_updated_at();

create or replace function public.prevent_store_owner_protected_store_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.is_super_admin() then
    return new;
  end if;

  if old.store_code is distinct from new.store_code
    or old.status is distinct from new.status
    or old.starts_at is distinct from new.starts_at
    or old.expires_at is distinct from new.expires_at
    or old.grace_period_enabled is distinct from new.grace_period_enabled
    or old.grace_period_hours is distinct from new.grace_period_hours
  then
    raise exception 'store_owner_cannot_update_subscription_fields';
  end if;

  return new;
end;
$$;

drop trigger if exists stores_protect_owner_fields on public.stores;
create trigger stores_protect_owner_fields
before update on public.stores
for each row execute function public.prevent_store_owner_protected_store_update();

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
  if input_store_code is null or length(trim(input_store_code)) < 3 then
    return jsonb_build_object('access', 'blocked', 'reason', 'invalid_code');
  end if;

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

revoke all on function public.validate_store_code(text) from public;
grant execute on function public.validate_store_code(text) to anon, authenticated;

create or replace function public.get_store_runtime_config(input_store_id uuid, input_store_code text default null)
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
  select * into s from public.stores
  where id = input_store_id
    and (input_store_code is null or store_code = upper(trim(input_store_code)));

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

revoke all on function public.get_store_runtime_config(uuid, text) from public;
grant execute on function public.get_store_runtime_config(uuid, text) to service_role;

create or replace function public.create_store(
  input_name text,
  input_store_code text,
  input_expires_at timestamptz,
  input_xtream_base_url text,
  input_owner_user_id uuid default null,
  input_starts_at timestamptz default now(),
  input_grace_period_enabled boolean default true,
  input_grace_period_hours integer default 48,
  input_primary_color text default '#F0BE47',
  input_secondary_color text default '#9E7A28',
  input_background_color text default '#070708',
  input_support_url text default null,
  input_support_whatsapp text default null,
  input_support_message text default 'Contact store support.'
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  new_store public.stores;
  normalized_code text := upper(trim(input_store_code));
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  if input_name is null or length(trim(input_name)) < 2 then
    raise exception 'invalid_store_name';
  end if;

  if normalized_code !~ '^[A-Z0-9][A-Z0-9_-]{2,31}$' then
    raise exception 'invalid_store_code';
  end if;

  if input_xtream_base_url is null or input_xtream_base_url !~ '^https://[^[:space:]]+$' then
    raise exception 'invalid_xtream_base_url';
  end if;

  insert into public.stores (
    name,
    store_code,
    status,
    starts_at,
    expires_at,
    grace_period_enabled,
    grace_period_hours,
    primary_color,
    secondary_color,
    background_color,
    support_url,
    support_whatsapp,
    support_message
  )
  values (
    trim(input_name),
    normalized_code,
    'active',
    input_starts_at,
    input_expires_at,
    coalesce(input_grace_period_enabled, true),
    coalesce(input_grace_period_hours, 48),
    input_primary_color,
    input_secondary_color,
    input_background_color,
    input_support_url,
    input_support_whatsapp,
    coalesce(input_support_message, 'Contact store support.')
  )
  returning * into new_store;

  insert into public.store_features (store_id) values (new_store.id);
  insert into public.store_private_config (store_id, encrypted_host) values (new_store.id, input_xtream_base_url);

  if input_owner_user_id is not null then
    insert into public.store_owners (store_id, user_id)
    values (new_store.id, input_owner_user_id);
  end if;

  return jsonb_build_object('store_id', new_store.id, 'store_code', new_store.store_code);
end;
$$;

revoke all on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) from public;
grant execute on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) to authenticated;

create or replace function public.update_store_subscription(
  input_store_id uuid,
  input_status public.store_status,
  input_starts_at timestamptz,
  input_expires_at timestamptz,
  input_grace_period_enabled boolean default true,
  input_grace_period_hours integer default 48
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  updated_store public.stores;
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  update public.stores
  set status = input_status,
      starts_at = input_starts_at,
      expires_at = input_expires_at,
      grace_period_enabled = coalesce(input_grace_period_enabled, true),
      grace_period_hours = coalesce(input_grace_period_hours, 48)
  where id = input_store_id
  returning * into updated_store;

  if not found then
    raise exception 'store_not_found';
  end if;

  return jsonb_build_object(
    'store_id', updated_store.id,
    'status', updated_store.status,
    'starts_at', updated_store.starts_at,
    'expires_at', updated_store.expires_at,
    'grace_period_enabled', updated_store.grace_period_enabled,
    'grace_period_hours', updated_store.grace_period_hours
  );
end;
$$;

revoke all on function public.update_store_subscription(uuid, public.store_status, timestamptz, timestamptz, boolean, integer) from public;
grant execute on function public.update_store_subscription(uuid, public.store_status, timestamptz, timestamptz, boolean, integer) to authenticated;

create or replace function public.rotate_store_code(
  input_store_id uuid,
  input_store_code text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  normalized_code text;
  updated_store public.stores;
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  normalized_code := coalesce(upper(trim(input_store_code)), upper(encode(gen_random_bytes(5), 'hex')));

  if normalized_code !~ '^[A-Z0-9][A-Z0-9_-]{2,31}$' then
    raise exception 'invalid_store_code';
  end if;

  update public.stores
  set store_code = normalized_code
  where id = input_store_id
  returning * into updated_store;

  if not found then
    raise exception 'store_not_found';
  end if;

  return jsonb_build_object('store_id', updated_store.id, 'store_code', updated_store.store_code);
end;
$$;

revoke all on function public.rotate_store_code(uuid, text) from public;
grant execute on function public.rotate_store_code(uuid, text) to authenticated;

create or replace function public.owner_update_store_settings(
  input_store_id uuid,
  input_name text default null,
  input_primary_color text default null,
  input_secondary_color text default null,
  input_background_color text default null,
  input_logo_url text default null,
  input_splash_url text default null,
  input_hero_banner_url text default null,
  input_support_url text default null,
  input_support_whatsapp text default null,
  input_support_message text default null,
  input_xtream_base_url text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not (public.is_super_admin() or public.owns_store(input_store_id)) then
    raise exception 'forbidden';
  end if;

  if input_xtream_base_url is not null and input_xtream_base_url !~ '^https://[^[:space:]]+$' then
    raise exception 'invalid_xtream_base_url';
  end if;

  update public.stores
  set name = coalesce(nullif(trim(input_name), ''), name),
      primary_color = coalesce(input_primary_color, primary_color),
      secondary_color = coalesce(input_secondary_color, secondary_color),
      background_color = coalesce(input_background_color, background_color),
      logo_url = input_logo_url,
      splash_url = input_splash_url,
      hero_banner_url = input_hero_banner_url,
      support_url = input_support_url,
      support_whatsapp = input_support_whatsapp,
      support_message = coalesce(input_support_message, support_message)
  where id = input_store_id;

  if not found then
    raise exception 'store_not_found';
  end if;

  if input_xtream_base_url is not null then
    insert into public.store_private_config (store_id, encrypted_host)
    values (input_store_id, input_xtream_base_url)
    on conflict (store_id) do update set encrypted_host = excluded.encrypted_host;
  end if;

  return jsonb_build_object('store_id', input_store_id);
end;
$$;

revoke all on function public.owner_update_store_settings(uuid, text, text, text, text, text, text, text, text, text, text, text) from public;
grant execute on function public.owner_update_store_settings(uuid, text, text, text, text, text, text, text, text, text, text, text) to authenticated;

drop policy if exists "owners manage private config" on public.store_private_config;

drop policy if exists "super admins manage private config" on public.store_private_config;
create policy "super admins manage private config" on public.store_private_config
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners edit allowed store fields" on public.stores;
create policy "owners edit allowed store fields" on public.stores
for update using (public.owns_store(id)) with check (public.owns_store(id));

create or replace function public.backend_verification()
returns jsonb
language sql
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'rls_enabled_tables', (
      select jsonb_agg(tablename order by tablename)
      from pg_tables
      where schemaname = 'public'
        and tablename in ('profiles', 'stores', 'store_owners', 'store_private_config', 'store_features', 'announcements', 'home_sections')
        and rowsecurity = true
    ),
    'policies', (
      select jsonb_agg(jsonb_build_object('table', tablename, 'policy', policyname) order by tablename, policyname)
      from pg_policies
      where schemaname = 'public'
        and tablename in ('profiles', 'stores', 'store_owners', 'store_private_config', 'store_features', 'announcements', 'home_sections')
    )
  );
$$;

grant execute on function public.backend_verification() to authenticated;
