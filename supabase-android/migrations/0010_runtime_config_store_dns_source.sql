-- 0010_runtime_config_store_dns_source.sql
-- Restores activation/runtime RPCs to the protected store_dns source after host privacy hardening.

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
  m_enabled boolean := false;
  configured_host_count integer := 0;
begin
  select * into s from public.stores where store_code = upper(trim(input_store_code));
  if not found then
    return jsonb_build_object('access', 'blocked', 'reason', 'invalid_code');
  end if;

  select coalesce(is_enabled, false)
  into m_enabled
  from public.maintenance_settings
  where store_id = s.id;

  if coalesce(m_enabled, false) then
    return jsonb_build_object('access', 'blocked', 'reason', 'maintenance');
  end if;

  select count(*)
  into configured_host_count
  from public.store_dns
  where store_id = s.id
    and is_active = true
    and protected_base_url is not null
    and length(trim(protected_base_url)) > 0;

  if configured_host_count = 0 then
    return jsonb_build_object('access', 'blocked', 'reason', 'service_not_configured');
  end if;

  if s.status = 'disabled' then
    return jsonb_build_object('access', 'blocked', 'reason', 'disabled');
  elsif s.status = 'expired' or now() > s.expires_at then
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
      'primary_color_hex', s.primary_color,
      'secondary_color_hex', s.secondary_color,
      'background_color_hex', s.background_color,
      'logo_url', s.logo_url,
      'splash_url', s.splash_url,
      'hero_banner_url', s.hero_banner_url,
      'support_url', s.support_url,
      'support_whatsapp', s.support_whatsapp,
      'support_message', s.support_message,
      'features', (
        select jsonb_build_object(
          'live_enabled', coalesce(live_enabled, true),
          'movies_enabled', coalesce(movies_enabled, true),
          'series_enabled', coalesce(series_enabled, true),
          'favorites_enabled', coalesce(favorites_enabled, true),
          'continue_watching_enabled', coalesce(continue_watching_enabled, true),
          'parental_controls_enabled', coalesce(parental_controls_enabled, true),
          'airplay_enabled', coalesce(airplay_enabled, true),
          'picture_in_picture_enabled', coalesce(picture_in_picture_enabled, true)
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
  f public.store_features%rowtype;
  first_dns public.store_dns%rowtype;
  dns_rows jsonb;
  m_enabled boolean := false;
begin
  select * into s from public.stores
  where id = input_store_id
    and (input_store_code is null or store_code = upper(trim(input_store_code)));

  if not found then
    raise exception 'store_not_found';
  end if;

  select coalesce(is_enabled, false)
  into m_enabled
  from public.maintenance_settings
  where store_id = s.id;

  if coalesce(m_enabled, false) then
    raise exception 'maintenance';
  end if;

  if s.status = 'disabled' then
    raise exception 'disabled';
  end if;

  if s.status = 'expired' or now() > s.expires_at then
    if not s.grace_period_enabled or now() > (s.expires_at + make_interval(hours => s.grace_period_hours)) then
      raise exception 'expired';
    end if;
  end if;

  select * into f from public.store_features where store_id = s.id;

  select * into first_dns
  from public.store_dns
  where store_id = s.id
    and is_active = true
    and protected_base_url is not null
    and length(trim(protected_base_url)) > 0
  order by priority asc, created_at asc
  limit 1;

  if first_dns.id is null then
    raise exception 'service_not_configured';
  end if;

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

revoke all on function public.validate_store_code(text) from public, anon, authenticated;
grant execute on function public.validate_store_code(text) to service_role;

revoke all on function public.get_store_runtime_config(uuid, text) from public, anon, authenticated, postgres;
grant execute on function public.get_store_runtime_config(uuid, text) to service_role;
