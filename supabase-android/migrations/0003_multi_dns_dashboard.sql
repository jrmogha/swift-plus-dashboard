do $$ begin
  create type public.dns_health_status as enum ('unknown', 'online', 'offline', 'degraded');
exception when duplicate_object then null;
end $$;

create table if not exists public.store_dns (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  internal_name text not null,
  protected_base_url text not null,
  is_active boolean not null default true,
  priority integer not null default 100 check (priority between 1 and 10000),
  health_status public.dns_health_status not null default 'unknown',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_tested_at timestamptz,
  last_success_at timestamptz,
  last_failure_at timestamptz,
  constraint store_dns_url_chk check (protected_base_url ~ '^https://[^[:space:]]+$'),
  constraint store_dns_name_chk check (length(trim(internal_name)) between 2 and 80)
);

create table if not exists public.anonymous_usage_events (
  id uuid primary key default gen_random_uuid(),
  store_id uuid references public.stores(id) on delete cascade,
  anonymous_installation_id text not null,
  platform text not null check (platform in ('iphone', 'ipad', 'apple_tv', 'mac')),
  event_type text not null check (event_type in ('account_added', 'app_opened')),
  created_at timestamptz not null default now(),
  constraint anonymous_usage_installation_chk check (length(anonymous_installation_id) between 16 and 128)
);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid references auth.users(id) on delete set null,
  store_id uuid references public.stores(id) on delete set null,
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.store_internal_notes (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  author_user_id uuid references auth.users(id) on delete set null,
  note text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.maintenance_settings (
  store_id uuid primary key references public.stores(id) on delete cascade,
  is_enabled boolean not null default false,
  message text,
  updated_at timestamptz not null default now()
);

create index if not exists store_dns_store_priority_idx on public.store_dns (store_id, is_active, priority);
create index if not exists store_dns_health_idx on public.store_dns (store_id, health_status);
create index if not exists stores_expiration_idx on public.stores (expires_at, status);
create index if not exists anonymous_usage_store_platform_idx on public.anonymous_usage_events (store_id, platform, event_type);
create index if not exists audit_logs_store_created_idx on public.audit_logs (store_id, created_at desc);
create index if not exists audit_logs_actor_created_idx on public.audit_logs (actor_user_id, created_at desc);
create index if not exists store_internal_notes_store_created_idx on public.store_internal_notes (store_id, created_at desc);

alter table public.store_dns enable row level security;
alter table public.anonymous_usage_events enable row level security;
alter table public.audit_logs enable row level security;
alter table public.store_internal_notes enable row level security;
alter table public.maintenance_settings enable row level security;

drop trigger if exists store_dns_touch_updated_at on public.store_dns;
create trigger store_dns_touch_updated_at
before update on public.store_dns
for each row execute function public.touch_updated_at();

drop trigger if exists maintenance_settings_touch_updated_at on public.maintenance_settings;
create trigger maintenance_settings_touch_updated_at
before update on public.maintenance_settings
for each row execute function public.touch_updated_at();

insert into public.store_dns (store_id, internal_name, protected_base_url, is_active, priority, health_status)
select store_id, 'Primary DNS', encrypted_host, true, 100, 'unknown'
from public.store_private_config spc
where not exists (
  select 1 from public.store_dns sd where sd.store_id = spc.store_id
);

drop policy if exists "super admins manage dns" on public.store_dns;
create policy "super admins manage dns" on public.store_dns
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners manage own dns" on public.store_dns;
create policy "owners manage own dns" on public.store_dns
for all using (public.owns_store(store_id)) with check (public.owns_store(store_id));

drop policy if exists "super admins read usage" on public.anonymous_usage_events;
create policy "super admins read usage" on public.anonymous_usage_events
for select using (public.is_super_admin());

drop policy if exists "owners read own usage" on public.anonymous_usage_events;
create policy "owners read own usage" on public.anonymous_usage_events
for select using (public.owns_store(store_id));

drop policy if exists "anon insert usage" on public.anonymous_usage_events;
create policy "anon insert usage" on public.anonymous_usage_events
for insert with check (true);

drop policy if exists "super admins read audit logs" on public.audit_logs;
create policy "super admins read audit logs" on public.audit_logs
for select using (public.is_super_admin());

drop policy if exists "super admins manage internal notes" on public.store_internal_notes;
create policy "super admins manage internal notes" on public.store_internal_notes
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "super admins manage maintenance" on public.maintenance_settings;
create policy "super admins manage maintenance" on public.maintenance_settings
for all using (public.is_super_admin()) with check (public.is_super_admin());

drop policy if exists "owners read maintenance" on public.maintenance_settings;
create policy "owners read maintenance" on public.maintenance_settings
for select using (public.owns_store(store_id));

drop policy if exists "owners read audit logs" on public.audit_logs;
create policy "owners read audit logs" on public.audit_logs
for select using (public.owns_store(store_id));

create or replace function public.write_audit_log(input_store_id uuid, input_action text, input_details jsonb default '{}'::jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.audit_logs (actor_user_id, store_id, action, details)
  values (auth.uid(), input_store_id, input_action, coalesce(input_details, '{}'::jsonb));
end;
$$;

create or replace function public.get_store_runtime_config(input_store_id uuid, input_store_code text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
  f public.store_features;
  dns_rows jsonb;
  first_dns public.store_dns;
begin
  select * into s from public.stores
  where id = input_store_id
    and (input_store_code is null or store_code = upper(trim(input_store_code)));

  if not found then
    raise exception 'store_not_found';
  end if;

  select * into f from public.store_features where store_id = s.id;
  select * into first_dns
  from public.store_dns
  where store_id = s.id and is_active = true
  order by priority asc, created_at asc
  limit 1;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', d.id,
    'internal_name', d.internal_name,
    'base_url', d.protected_base_url,
    'priority', d.priority,
    'health_status', d.health_status
  ) order by d.priority asc, d.created_at asc), '[]'::jsonb)
  into dns_rows
  from public.store_dns d
  where d.store_id = s.id and d.is_active = true;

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
    'xtream_base_url', first_dns.protected_base_url,
    'dns_records', dns_rows
  );
end;
$$;

revoke all on function public.get_store_runtime_config(uuid, text) from public;
grant execute on function public.get_store_runtime_config(uuid, text) to service_role;

create or replace function public.resolve_store_dns(input_store_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
  access_state text;
  dns_rows jsonb;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('access', 'blocked', 'reason', 'not_found', 'dns_records', '[]'::jsonb);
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

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', d.id,
    'base_url', d.protected_base_url,
    'priority', d.priority,
    'health_status', d.health_status
  ) order by d.priority asc, d.created_at asc), '[]'::jsonb)
  into dns_rows
  from public.store_dns d
  where d.store_id = s.id and d.is_active = true;

  return jsonb_build_object(
    'access', access_state,
    'store_id', s.id,
    'store_code', s.store_code,
    'dns_records', case when access_state in ('allowed', 'grace') then dns_rows else '[]'::jsonb end
  );
end;
$$;

revoke all on function public.resolve_store_dns(text) from public;
grant execute on function public.resolve_store_dns(text) to service_role;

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
    name, store_code, status, starts_at, expires_at, grace_period_enabled, grace_period_hours,
    primary_color, secondary_color, background_color, support_url, support_whatsapp, support_message
  )
  values (
    trim(input_name), normalized_code, 'active', input_starts_at, input_expires_at,
    coalesce(input_grace_period_enabled, true), coalesce(input_grace_period_hours, 48),
    input_primary_color, input_secondary_color, input_background_color, input_support_url,
    input_support_whatsapp, coalesce(input_support_message, 'Contact store support.')
  )
  returning * into new_store;

  insert into public.store_features (store_id) values (new_store.id);
  insert into public.store_dns (store_id, internal_name, protected_base_url, is_active, priority)
  values (new_store.id, 'Primary DNS', input_xtream_base_url, true, 100);

  if input_owner_user_id is not null then
    insert into public.store_owners (store_id, user_id) values (new_store.id, input_owner_user_id);
  end if;

  perform public.write_audit_log(new_store.id, 'create_store', jsonb_build_object('store_code', new_store.store_code));
  return jsonb_build_object('store_id', new_store.id, 'store_code', new_store.store_code);
end;
$$;

create or replace function public.upsert_store_dns(
  input_store_id uuid,
  input_dns_id uuid default null,
  input_internal_name text default 'DNS',
  input_base_url text default null,
  input_is_active boolean default true,
  input_priority integer default 100,
  input_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  dns_row public.store_dns;
begin
  if not (public.is_super_admin() or public.owns_store(input_store_id)) then
    raise exception 'forbidden';
  end if;

  if input_base_url is null or input_base_url !~ '^https://[^[:space:]]+$' then
    raise exception 'invalid_dns_url';
  end if;

  if input_dns_id is null then
    insert into public.store_dns (store_id, internal_name, protected_base_url, is_active, priority, notes)
    values (input_store_id, trim(input_internal_name), input_base_url, coalesce(input_is_active, true), coalesce(input_priority, 100), input_notes)
    returning * into dns_row;
  else
    update public.store_dns
    set internal_name = trim(input_internal_name),
        protected_base_url = input_base_url,
        is_active = coalesce(input_is_active, true),
        priority = coalesce(input_priority, 100),
        notes = input_notes
    where id = input_dns_id and store_id = input_store_id
    returning * into dns_row;
  end if;

  if dns_row.id is null then
    raise exception 'dns_not_found';
  end if;

  perform public.write_audit_log(input_store_id, 'upsert_store_dns', jsonb_build_object('dns_id', dns_row.id));
  return jsonb_build_object('dns_id', dns_row.id, 'store_id', dns_row.store_id);
end;
$$;

create or replace function public.delete_store_dns(input_store_id uuid, input_dns_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not (public.is_super_admin() or public.owns_store(input_store_id)) then
    raise exception 'forbidden';
  end if;

  delete from public.store_dns where id = input_dns_id and store_id = input_store_id;
  if not found then
    raise exception 'dns_not_found';
  end if;

  perform public.write_audit_log(input_store_id, 'delete_store_dns', jsonb_build_object('dns_id', input_dns_id));
  return jsonb_build_object('dns_id', input_dns_id, 'deleted', true);
end;
$$;

create or replace function public.update_dns_health(
  input_dns_id uuid,
  input_health_status public.dns_health_status,
  input_succeeded boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  dns_row public.store_dns;
begin
  select * into dns_row from public.store_dns where id = input_dns_id;
  if dns_row.id is null then
    raise exception 'dns_not_found';
  end if;

  if not (public.is_super_admin() or public.owns_store(dns_row.store_id)) then
    raise exception 'forbidden';
  end if;

  update public.store_dns
  set health_status = input_health_status,
      last_tested_at = now(),
      last_success_at = case when input_succeeded then now() else last_success_at end,
      last_failure_at = case when input_succeeded then last_failure_at else now() end
  where id = input_dns_id
  returning * into dns_row;

  return jsonb_build_object('dns_id', dns_row.id, 'health_status', dns_row.health_status);
end;
$$;

create or replace function public.create_store_owner(
  input_user_id uuid,
  input_display_name text,
  input_store_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  insert into public.profiles (id, role, display_name)
  values (input_user_id, 'store_owner', trim(input_display_name))
  on conflict (id) do update set role = 'store_owner', display_name = excluded.display_name;

  if input_store_id is not null then
    insert into public.store_owners (store_id, user_id)
    values (input_store_id, input_user_id)
    on conflict do nothing;
  end if;

  perform public.write_audit_log(input_store_id, 'create_store_owner', jsonb_build_object('user_id', input_user_id));
  return jsonb_build_object('user_id', input_user_id, 'store_id', input_store_id);
end;
$$;

create or replace function public.set_store_status(input_store_id uuid, input_status public.store_status)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  update public.stores set status = input_status where id = input_store_id;
  if not found then raise exception 'store_not_found'; end if;

  perform public.write_audit_log(input_store_id, 'set_store_status', jsonb_build_object('status', input_status));
  return jsonb_build_object('store_id', input_store_id, 'status', input_status);
end;
$$;

create or replace function public.set_store_grace_policy(input_store_id uuid, input_grace_period_enabled boolean, input_grace_period_hours integer default 48)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  update public.stores
  set grace_period_enabled = coalesce(input_grace_period_enabled, true),
      grace_period_hours = coalesce(input_grace_period_hours, 48)
  where id = input_store_id;
  if not found then raise exception 'store_not_found'; end if;

  perform public.write_audit_log(input_store_id, 'set_store_grace_policy', jsonb_build_object('enabled', input_grace_period_enabled, 'hours', input_grace_period_hours));
  return jsonb_build_object('store_id', input_store_id, 'grace_period_enabled', input_grace_period_enabled, 'grace_period_hours', input_grace_period_hours);
end;
$$;

create or replace function public.record_anonymous_usage(
  input_store_code text,
  input_anonymous_installation_id text,
  input_platform text,
  input_event_type text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('recorded', false);
  end if;

  insert into public.anonymous_usage_events (store_id, anonymous_installation_id, platform, event_type)
  values (s.id, input_anonymous_installation_id, input_platform, input_event_type);

  return jsonb_build_object('recorded', true);
end;
$$;

create or replace function public.get_store_dashboard_summary(input_store_id uuid default null)
returns jsonb
language sql
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'stores', (
      select jsonb_build_object(
        'total', count(*),
        'active', count(*) filter (where status = 'active' and now() <= expires_at),
        'grace', count(*) filter (where status = 'active' and now() > expires_at and grace_period_enabled and now() <= expires_at + make_interval(hours => grace_period_hours)),
        'expired', count(*) filter (where status = 'expired' or (status = 'active' and now() > expires_at + make_interval(hours => grace_period_hours))),
        'disabled', count(*) filter (where status = 'disabled')
      )
      from public.stores s
      where public.is_super_admin()
        or (input_store_id is not null and s.id = input_store_id and public.owns_store(s.id))
    ),
    'dns', (
      select jsonb_build_object(
        'online', count(*) filter (where health_status = 'online'),
        'offline', count(*) filter (where health_status = 'offline'),
        'degraded', count(*) filter (where health_status = 'degraded'),
        'unknown', count(*) filter (where health_status = 'unknown')
      )
      from public.store_dns d
      where public.is_super_admin()
        or public.owns_store(d.store_id)
    )
  );
$$;

revoke all on function public.resolve_store_dns(text) from public;
revoke all on function public.upsert_store_dns(uuid, uuid, text, text, boolean, integer, text) from public;
revoke all on function public.delete_store_dns(uuid, uuid) from public;
revoke all on function public.update_dns_health(uuid, public.dns_health_status, boolean) from public;
revoke all on function public.create_store_owner(uuid, text, uuid) from public;
revoke all on function public.set_store_status(uuid, public.store_status) from public;
revoke all on function public.set_store_grace_policy(uuid, boolean, integer) from public;
revoke all on function public.record_anonymous_usage(text, text, text, text) from public;
revoke all on function public.get_store_dashboard_summary(uuid) from public;

grant execute on function public.resolve_store_dns(text) to service_role;
grant execute on function public.upsert_store_dns(uuid, uuid, text, text, boolean, integer, text) to authenticated;
grant execute on function public.delete_store_dns(uuid, uuid) to authenticated;
grant execute on function public.update_dns_health(uuid, public.dns_health_status, boolean) to authenticated;
grant execute on function public.create_store_owner(uuid, text, uuid) to authenticated;
grant execute on function public.set_store_status(uuid, public.store_status) to authenticated;
grant execute on function public.set_store_grace_policy(uuid, boolean, integer) to authenticated;
grant execute on function public.record_anonymous_usage(text, text, text, text) to anon, authenticated;
grant execute on function public.get_store_dashboard_summary(uuid) to authenticated;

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
        and tablename in ('profiles', 'stores', 'store_owners', 'store_private_config', 'store_dns', 'store_features', 'announcements', 'home_sections', 'anonymous_usage_events', 'audit_logs', 'store_internal_notes', 'maintenance_settings')
        and rowsecurity = true
    ),
    'policies', (
      select jsonb_agg(jsonb_build_object('table', tablename, 'policy', policyname) order by tablename, policyname)
      from pg_policies
      where schemaname = 'public'
        and tablename in ('profiles', 'stores', 'store_owners', 'store_private_config', 'store_dns', 'store_features', 'announcements', 'home_sections', 'anonymous_usage_events', 'audit_logs', 'store_internal_notes', 'maintenance_settings')
    )
  );
$$;
