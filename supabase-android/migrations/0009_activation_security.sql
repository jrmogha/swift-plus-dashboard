-- 0009_activation_security.sql
-- Enforces maintenance checks, service configuration checks, and revalidates state safely.

create or replace function public.validate_store_code(input_store_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores%rowtype;
  v_access text;
  v_reason text := null;
  m_enabled boolean;
  conf_host text;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('access', 'blocked', 'reason', 'invalid_code');
  end if;

  -- 1. Check maintenance
  select is_enabled into m_enabled from public.maintenance_settings where store_id = s.id;
  if m_enabled then
    return jsonb_build_object('access', 'blocked', 'reason', 'maintenance');
  end if;

  -- 2. Check service configured
  select encrypted_host into conf_host from public.store_private_config where store_id = s.id;
  if conf_host is null or trim(conf_host) = '' then
    return jsonb_build_object('access', 'blocked', 'reason', 'service_not_configured');
  end if;

  -- 3. Standard status checks
  if s.status != 'active' then
    if s.status = 'expired' or (s.status = 'active' and now() > s.expires_at) then
      if s.grace_period_enabled and now() <= (s.expires_at + make_interval(hours => s.grace_period_hours)) then
        v_access := 'grace';
      else
        return jsonb_build_object('access', 'blocked', 'reason', 'expired');
      end if;
    else
      return jsonb_build_object('access', 'blocked', 'reason', 'disabled');
    end if;
  elsif now() > s.expires_at then
    if s.grace_period_enabled and now() <= (s.expires_at + make_interval(hours => s.grace_period_hours)) then
      v_access := 'grace';
    else
      return jsonb_build_object('access', 'blocked', 'reason', 'expired');
    end if;
  else
    v_access := 'allowed';
  end if;

  return jsonb_build_object(
    'access', v_access,
    'reason', v_reason,
    'store', jsonb_build_object(
      'id', s.id,
      'name', s.name,
      'store_code', s.store_code,
      'status', s.status,
      'starts_at', s.starts_at,
      'expires_at', s.expires_at,
      'grace_period_enabled', s.grace_period_enabled,
      'grace_period_hours', s.grace_period_hours,
      'primary_color_hex', s.primary_color_hex,
      'secondary_color_hex', s.secondary_color_hex,
      'background_color_hex', s.background_color_hex,
      'logo_url', s.logo_url,
      'splash_url', s.splash_url,
      'hero_banner_url', s.hero_banner_url,
      'support_url', s.support_url,
      'support_whatsapp', s.support_whatsapp,
      'support_message', s.support_message,
      'features', (
        select jsonb_build_object(
          'live_enabled', live_enabled,
          'movies_enabled', movies_enabled,
          'series_enabled', series_enabled,
          'favorites_enabled', favorites_enabled,
          'continue_watching_enabled', continue_watching_enabled,
          'parental_controls_enabled', parental_controls_enabled,
          'airplay_enabled', airplay_enabled,
          'picture_in_picture_enabled', picture_in_picture_enabled
        )
        from public.store_features sf where sf.store_id = s.id
      )
    ),
    'announcements', coalesce(
      (
        select jsonb_agg(jsonb_build_object(
          'id', id,
          'type', type,
          'title', title,
          'body', body,
          'image_url', image_url,
          'destination_url', destination_url,
          'is_active', is_active,
          'ticker_duration_seconds', ticker_duration_seconds
        ))
        from public.announcements a
        where a.store_id = s.id and a.is_active = true
      ),
      '[]'::jsonb
    )
  );
end;
$$;

create or replace function public.get_store_runtime_config(input_store_id uuid, input_store_code text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  s public.stores%rowtype;
  m_enabled boolean;
  conf_host text;
begin
  select * into s from public.stores
  where id = input_store_id
    and (input_store_code is null or store_code = upper(trim(input_store_code)));

  if not found then
    raise exception 'store_not_found';
  end if;

  -- 1. Check maintenance
  select is_enabled into m_enabled from public.maintenance_settings where store_id = s.id;
  if m_enabled then
    raise exception 'maintenance';
  end if;

  -- 2. Check service configured
  select encrypted_host into conf_host from public.store_private_config where store_id = s.id;
  if conf_host is null or trim(conf_host) = '' then
    raise exception 'service_not_configured';
  end if;

  -- 3. Standard status checks
  if s.status = 'disabled' then
    raise exception 'disabled';
  end if;

  if s.status = 'expired' or now() > s.expires_at then
    if not s.grace_period_enabled or now() > (s.expires_at + make_interval(hours => s.grace_period_hours)) then
      raise exception 'expired';
    end if;
  end if;

  return jsonb_build_object(
    'xtream_base_url', conf_host
  );
end;
$$;
