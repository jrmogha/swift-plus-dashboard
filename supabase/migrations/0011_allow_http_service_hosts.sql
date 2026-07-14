-- 0011_allow_http_service_hosts.sql
-- Allows explicitly schemed HTTP/HTTPS Service Hosts while rejecting credentials, queries, and fragments.

alter table public.store_dns
  drop constraint if exists store_dns_url_chk;

alter table public.store_dns
  add constraint store_dns_url_chk
  check (protected_base_url ~ '^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[^?#@[:space:]]*)?$');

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
  normalized_base_url text;
begin
  if not (public.is_super_admin() or public.owns_store(input_store_id)) then
    raise exception 'forbidden';
  end if;

  normalized_base_url := regexp_replace(trim(coalesce(input_base_url, '')), '/+$', '');

  if normalized_base_url !~ '^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[^?#@[:space:]]*)?$' then
    raise exception 'invalid_service_host';
  end if;

  if input_dns_id is null then
    insert into public.store_dns (store_id, internal_name, protected_base_url, is_active, priority)
    values (
      input_store_id,
      coalesce(nullif(trim(input_internal_name), ''), 'Primary Service'),
      normalized_base_url,
      coalesce(input_is_active, true),
      coalesce(input_priority, 100)
    )
    returning * into dns_row;
  else
    update public.store_dns
    set internal_name = coalesce(nullif(trim(input_internal_name), ''), internal_name),
        protected_base_url = normalized_base_url,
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

revoke all on function public.upsert_store_service_host(uuid, uuid, text, text, boolean, integer) from public, anon;
grant execute on function public.upsert_store_service_host(uuid, uuid, text, text, boolean, integer) to authenticated;
