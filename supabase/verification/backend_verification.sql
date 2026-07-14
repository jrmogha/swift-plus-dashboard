-- Run after migrations are applied. These queries do not require exposing secrets.

select public.backend_verification();

select
  c.relname as table_name,
  c.relrowsecurity as rls_enabled,
  c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in (
    'profiles',
    'stores',
    'store_owners',
    'store_private_config',
    'store_dns',
    'store_features',
    'announcements',
    'home_sections',
    'anonymous_usage_events',
    'audit_logs',
    'store_internal_notes',
    'maintenance_settings'
  )
order by c.relname;

select
  tablename,
  policyname,
  cmd,
  roles,
  qual,
  with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'profiles',
    'stores',
    'store_owners',
    'store_private_config',
    'store_dns',
    'store_features',
    'announcements',
    'home_sections',
    'anonymous_usage_events',
    'audit_logs',
    'store_internal_notes',
    'maintenance_settings'
  )
order by tablename, policyname;

-- Anonymous clients must not directly read protected host configuration.
begin;
set local role anon;
select count(*) as anon_private_config_rows_visible
from public.store_private_config;
rollback;

-- Store code behavior examples. Replace codes with real seeded stores after setup.
-- select public.validate_store_code('YOUR_ACTIVE_CODE');
-- select public.validate_store_code('YOUR_EXPIRED_BUT_GRACE_ENABLED_CODE');
-- select public.validate_store_code('YOUR_EXPIRED_GRACE_DISABLED_CODE');

-- Confirm get_store_runtime_config is not executable by anon/authenticated directly.
select
  n.nspname as schema,
  p.proname as function_name,
  r.rolname as executable_by
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join aclexplode(p.proacl) acl on true
join pg_roles r on r.oid = acl.grantee
where n.nspname = 'public'
  and p.proname in ('get_store_runtime_config', 'resolve_store_dns')
order by executable_by;

select
  indexname,
  tablename
from pg_indexes
where schemaname = 'public'
  and tablename in ('stores', 'store_owners', 'store_dns', 'announcements', 'anonymous_usage_events', 'audit_logs')
order by tablename, indexname;
