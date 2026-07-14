# Swift+ Dashboard

Dashboard for Super Admin and Store Owner workflows.

Stack:

- React
- Vite
- Supabase JavaScript client

Environment:

```bash
cp .env.example .env
npm install
npm run dev
```

Required variables:

- `VITE_ANDROID_SUPABASE_URL`
- `VITE_ANDROID_SUPABASE_ANON_KEY`

Never put the Supabase service-role key in this dashboard bundle. Use Edge Functions with role checks for privileged operations.

Current protected flow:

- Sign in with a Supabase Auth email/password account.
- The dashboard reads `public.profiles` through RLS to determine the user role.
- Super Admin users can call protected Edge Functions with their normal session token.
- Creating a Store Owner requires the target Store Owner to already exist as a Supabase Auth user; then submit that user's Auth UUID in the dashboard.
- Creating a store writes the protected Streaming Service URL to server-side tables only. Do not store subscription usernames or passwords in Supabase.
- Store Owners can read only assigned stores through RLS.
