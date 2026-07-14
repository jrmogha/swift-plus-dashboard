# Supabase Setup

Swift+ uses Supabase for store configuration, dashboard authentication, branding, subscription state, host configuration, feature flags, announcements, and home section ordering.

Security rules:

- Apple clients use only the public anon key.
- Never include the service-role key in the Apple app.
- Subscription usernames and passwords stay only in the device Keychain.
- Anonymous app users must call controlled functions such as `validate_store_code`; they must not select private store data directly.
- Store host configuration is protected in `store_private_config` and should be decrypted or resolved only server-side.
- A stream host contacted directly by the Apple client cannot be hidden absolutely from advanced network inspection. Phase 1 does not implement a video proxy.

Local mock mode:

- The app compiles without Supabase credentials.
- `MockSupabaseService` and `MockXtreamService` are enabled by default.
- Add runtime configuration via `SUPABASE_URL` and `SUPABASE_ANON_KEY` environment variables, or the ignored local config file `NativeArabicApp/Config/Supabase.local.xcconfig`.
- `NativeArabicApp/Config/Supabase.xcconfig` is sanitized and safe to commit. It optionally includes the ignored local config.
- The dashboard uses `dashboard/.env`, which is ignored by git. Keep `dashboard/.env.example` sanitized.

Current local project:

- Supabase project URL is configured locally in ignored config files.
- Only the public publishable key is configured. No secret or service-role key is required by the Apple app or dashboard bundle.

Apply migrations:

```bash
supabase db push
```

Deploy Edge Functions:

```bash
supabase functions deploy validate_store_code
supabase functions deploy get_store_runtime_config
supabase functions deploy resolve_store_dns
supabase functions deploy test_store_dns
supabase functions deploy create_store
supabase functions deploy create_store_owner
supabase functions deploy update_store_subscription
supabase functions deploy rotate_store_code
supabase functions deploy set_store_status
supabase functions deploy set_store_grace_policy
supabase functions deploy record_anonymous_usage
supabase functions deploy get_store_dashboard_summary
```

Protected Edge Function secret:

```bash
supabase secrets set SUPABASE_SERVICE_ROLE_KEY=YOUR_SERVICE_ROLE_KEY
```

This service-role key is stored only in Supabase Edge Function secrets. Never place it in Apple app config, dashboard `.env`, source code, or Git.

Verification:

Run `supabase/verification/backend_verification.sql` in SQL Editor or through a connected SQL client after applying migrations.

Required Supabase dashboard actions:

- Link the Supabase CLI to the project.
- Apply `supabase/migrations/0001_swift_plus_phase1.sql` in the SQL editor or with `supabase db push`.
- Deploy `validate_store_code` and `get_store_runtime_config` before testing the Apple app against real store codes.
- Deploy `create_store`, `update_store_subscription`, and `rotate_store_code` for Super Admin workflows.
- Deploy `resolve_store_dns`, `test_store_dns`, `create_store_owner`, `set_store_status`, `set_store_grace_policy`, `record_anonymous_usage`, and `get_store_dashboard_summary` for the Phase A multi-DNS backend.
- Create at least one store row, matching `store_features`, and one `store_dns` row containing the protected Streaming Service URL for that store.
- Create auth users/profiles/store ownership rows for dashboard access.
- Keep Row Level Security enabled on all tables.
- Create the first Super Admin manually in the SQL Editor after creating the first Supabase Auth user:

```sql
insert into public.profiles (id, role, display_name)
values ('AUTH_USER_UUID', 'super_admin', 'Super Admin')
on conflict (id) do update
set role = 'super_admin', display_name = excluded.display_name;
```
