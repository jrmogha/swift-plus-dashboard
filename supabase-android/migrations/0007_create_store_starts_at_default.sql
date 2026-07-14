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
    trim(input_name), normalized_code, 'active', coalesce(input_starts_at, now()), input_expires_at,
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

revoke all on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) from public, anon;
grant execute on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) to authenticated;
