drop function if exists public.get_store_runtime_config(uuid);

revoke all on function public.get_store_runtime_config(uuid, text) from public;
revoke all on function public.get_store_runtime_config(uuid, text) from anon;
revoke all on function public.get_store_runtime_config(uuid, text) from authenticated;
revoke all on function public.get_store_runtime_config(uuid, text) from postgres;
grant execute on function public.get_store_runtime_config(uuid, text) to service_role;

revoke all on function public.resolve_store_dns(text) from public;
revoke all on function public.resolve_store_dns(text) from anon;
revoke all on function public.resolve_store_dns(text) from authenticated;
revoke all on function public.resolve_store_dns(text) from postgres;
grant execute on function public.resolve_store_dns(text) to service_role;
