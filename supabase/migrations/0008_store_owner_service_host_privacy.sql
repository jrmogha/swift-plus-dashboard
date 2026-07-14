create or replace function public.list_store_service_hosts(input_store_id uuid default null)
returns jsonb
language sql
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'store_id', s.id,
      'store_name', s.name,
      'store_code', s.store_code,
      'status', s.status,
      'service_hosts', coalesce((
        select jsonb_agg(jsonb_build_object(
          'dns_id', d.id,
          'internal_name', d.internal_name,
          'is_active', d.is_active,
          'priority', d.priority,
          'health_status', d.health_status,
          'is_configured', d.protected_base_url is not null and length(trim(d.protected_base_url)) > 0,
          'updated_at', d.updated_at,
          'last_tested_at', d.last_tested_at
        ) order by d.priority asc, d.created_at asc)
        from public.store_dns d
        where d.store_id = s.id
      ), '[]'::jsonb)
    )
    order by s.name asc
  ), '[]'::jsonb)
  from public.stores s
  where (public.is_super_admin() or public.owns_store(s.id))
    and (input_store_id is null or s.id = input_store_id);
$$;

create or replace function public.upsert_store_service_host(
  input_store_id uuid,
  input_dns_id uuid default null,
  input_base_url text default null,
  input_internal_name text default 'Primary Service',
  input_is_active boolean default true,
  input_priority integer default 100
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
    raise exception 'invalid_service_host';
  end if;

  if input_dns_id is null then
    insert into public.store_dns (store_id, internal_name, protected_base_url, is_active, priority)
    values (
      input_store_id,
      coalesce(nullif(trim(input_internal_name), ''), 'Primary Service'),
      input_base_url,
      coalesce(input_is_active, true),
      coalesce(input_priority, 100)
    )
    returning * into dns_row;
  else
    update public.store_dns
    set internal_name = coalesce(nullif(trim(input_internal_name), ''), internal_name),
        protected_base_url = input_base_url,
        is_active = coalesce(input_is_active, true),
        priority = coalesce(input_priority, priority)
    where id = input_dns_id and store_id = input_store_id
    returning * into dns_row;
  end if;

  if dns_row.id is null then
    raise exception 'service_host_not_found';
  end if;

  perform public.write_audit_log(input_store_id, 'upsert_store_service_host', jsonb_build_object('dns_id', dns_row.id));

  return jsonb_build_object(
    'store_id', dns_row.store_id,
    'dns_id', dns_row.id,
    'is_configured', true,
    'health_status', dns_row.health_status,
    'updated_at', dns_row.updated_at
  );
end;
$$;

revoke all on function public.list_store_service_hosts(uuid) from public, anon;
grant execute on function public.list_store_service_hosts(uuid) to authenticated;

revoke all on function public.upsert_store_service_host(uuid, uuid, text, text, boolean, integer) from public, anon;
grant execute on function public.upsert_store_service_host(uuid, uuid, text, text, boolean, integer) to authenticated;

revoke all on table public.store_dns from anon, authenticated;
