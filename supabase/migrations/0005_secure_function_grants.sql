create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.rotate_store_code(
  input_store_id uuid,
  input_store_code text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  normalized_code text;
  updated_store public.stores;
begin
  if not public.is_super_admin() then
    raise exception 'forbidden';
  end if;

  normalized_code := coalesce(upper(trim(input_store_code)), upper(encode(extensions.gen_random_bytes(5), 'hex')));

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

  perform public.write_audit_log(input_store_id, 'rotate_store_code', jsonb_build_object('store_code', updated_store.store_code));
  return jsonb_build_object('store_id', updated_store.id, 'store_code', updated_store.store_code);
end;
$$;

revoke all on function public.is_super_admin() from public, anon, authenticated;
revoke all on function public.owns_store(uuid) from public, anon, authenticated;
revoke all on function public.touch_updated_at() from public, anon, authenticated;
revoke all on function public.prevent_store_owner_protected_store_update() from public, anon, authenticated;
revoke all on function public.write_audit_log(uuid, text, jsonb) from public, anon, authenticated;
revoke all on function public.backend_verification() from public, anon;
grant execute on function public.backend_verification() to authenticated;

revoke all on function public.validate_store_code(text) from public, anon, authenticated;
grant execute on function public.validate_store_code(text) to service_role;

revoke all on function public.get_store_runtime_config(uuid, text) from public, anon, authenticated, postgres;
grant execute on function public.get_store_runtime_config(uuid, text) to service_role;

revoke all on function public.resolve_store_dns(text) from public, anon, authenticated, postgres;
grant execute on function public.resolve_store_dns(text) to service_role;

revoke all on function public.record_anonymous_usage(text, text, text, text) from public, anon, authenticated;
grant execute on function public.record_anonymous_usage(text, text, text, text) to service_role;

revoke all on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) from public, anon;
grant execute on function public.create_store(text, text, timestamptz, text, uuid, timestamptz, boolean, integer, text, text, text, text, text, text) to authenticated;

revoke all on function public.create_store_owner(uuid, text, uuid) from public, anon;
grant execute on function public.create_store_owner(uuid, text, uuid) to authenticated;

revoke all on function public.update_store_subscription(uuid, public.store_status, timestamptz, timestamptz, boolean, integer) from public, anon;
grant execute on function public.update_store_subscription(uuid, public.store_status, timestamptz, timestamptz, boolean, integer) to authenticated;

revoke all on function public.rotate_store_code(uuid, text) from public, anon;
grant execute on function public.rotate_store_code(uuid, text) to authenticated;

revoke all on function public.set_store_status(uuid, public.store_status) from public, anon;
grant execute on function public.set_store_status(uuid, public.store_status) to authenticated;

revoke all on function public.set_store_grace_policy(uuid, boolean, integer) from public, anon;
grant execute on function public.set_store_grace_policy(uuid, boolean, integer) to authenticated;

revoke all on function public.owner_update_store_settings(uuid, text, text, text, text, text, text, text, text, text, text, text) from public, anon;
grant execute on function public.owner_update_store_settings(uuid, text, text, text, text, text, text, text, text, text, text, text) to authenticated;

revoke all on function public.upsert_store_dns(uuid, uuid, text, text, boolean, integer, text) from public, anon;
grant execute on function public.upsert_store_dns(uuid, uuid, text, text, boolean, integer, text) to authenticated;

revoke all on function public.delete_store_dns(uuid, uuid) from public, anon;
grant execute on function public.delete_store_dns(uuid, uuid) to authenticated;

revoke all on function public.update_dns_health(uuid, public.dns_health_status, boolean) from public, anon;
grant execute on function public.update_dns_health(uuid, public.dns_health_status, boolean) to authenticated;

revoke all on function public.get_store_dashboard_summary(uuid) from public, anon;
grant execute on function public.get_store_dashboard_summary(uuid) to authenticated;
