import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return safeResponse("method_not_allowed", 405);
  }

  try {
    const body = await req.json().catch(() => ({}));
    const targetUserID = requiredUUID(body.user_id, "user_id");
    const password = requiredPassword(body.password);
    await assertSuperAdmin(req);
    await updateUserPassword(targetUserID, password);
    return Response.json({ ok: true }, { headers: corsHeaders });
  } catch (error) {
    const code = error instanceof Error ? sanitizeError(error.message) : "reset_password_failed";
    const status = code === "unauthorized" ? 401 : code === "forbidden" ? 403 : 400;
    return safeResponse(code, status);
  }
});

async function assertSuperAdmin(req: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = req.headers.get("Authorization");

  if (!supabaseUrl || !anonKey || !serviceRoleKey) throw new Error("backend_not_configured");
  if (!authorization?.startsWith("Bearer ")) throw new Error("unauthorized");

  const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: {
      "Authorization": authorization,
      "apikey": anonKey,
    },
  });
  if (!userResponse.ok) throw new Error("unauthorized");

  const user = await userResponse.json().catch(() => null);
  const userID = typeof user?.id === "string" ? user.id : null;
  if (!userID || !isUUID(userID)) throw new Error("unauthorized");

  const profileResponse = await fetch(
    `${supabaseUrl}/rest/v1/profiles?id=eq.${encodeURIComponent(userID)}&select=role`,
    {
      headers: {
        "Authorization": `Bearer ${serviceRoleKey}`,
        "apikey": serviceRoleKey,
      },
    },
  );
  if (!profileResponse.ok) throw new Error("forbidden");

  const profiles = await profileResponse.json().catch(() => []);
  if (profiles?.[0]?.role !== "super_admin") throw new Error("forbidden");
}

async function updateUserPassword(userID: string, password: string) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) throw new Error("backend_not_configured");

  const response = await fetch(`${supabaseUrl}/auth/v1/admin/users/${encodeURIComponent(userID)}`, {
    method: "PUT",
    headers: {
      "Authorization": `Bearer ${serviceRoleKey}`,
      "apikey": serviceRoleKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ password }),
  });

  if (!response.ok) throw new Error("reset_password_failed");
}

function requiredPassword(value: unknown) {
  if (typeof value !== "string") throw new Error("password_required");
  if (value.length < 8) throw new Error("password_too_short");
  return value;
}

function requiredUUID(value: unknown, field: string) {
  if (typeof value !== "string") throw new Error(`${field}_required`);
  const trimmed = value.trim();
  if (!isUUID(trimmed)) throw new Error(`${field}_invalid`);
  return trimmed.toLowerCase();
}

function isUUID(value: string) {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

function sanitizeError(message: string) {
  const allowed = new Set([
    "backend_not_configured",
    "unauthorized",
    "forbidden",
    "user_id_required",
    "user_id_invalid",
    "password_required",
    "password_too_short",
    "reset_password_failed",
  ]);
  return allowed.has(message) ? message : "reset_password_failed";
}

function safeResponse(error: string, status: number) {
  return Response.json({ error }, { status, headers: corsHeaders });
}
