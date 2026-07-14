import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return Response.json({ error: "method_not_allowed" }, { status: 405, headers: corsHeaders });

  try {
    const body = await req.json();
    const payload = {
      input_user_id: requiredUUID(body.user_id, "user_id"),
      input_display_name: requiredString(body.display_name, "display_name", 2, 120),
      input_store_id: optionalUUID(body.store_id, "store_id"),
    };
    const result = await callRPC("create_store_owner", payload, req);
    return Response.json(result, { headers: corsHeaders });
  } catch {
    return Response.json({ error: "create_store_owner_failed" }, { status: 400, headers: corsHeaders });
  }
});

async function callRPC(functionName: string, body: unknown, req: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = req.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !authorization) throw new Error("backend_not_configured");

  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: { "Authorization": authorization, "apikey": anonKey, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error("rpc_failed");
  return await response.json();
}

function requiredString(value: unknown, field: string, min: number, max: number) {
  if (typeof value !== "string") throw new Error(`${field}_required`);
  const trimmed = value.trim();
  if (trimmed.length < min || trimmed.length > max) throw new Error(`${field}_invalid`);
  return trimmed;
}

function requiredUUID(value: unknown, field: string) {
  const text = requiredString(value, field, 36, 36);
  if (!/^[0-9a-fA-F-]{36}$/.test(text)) throw new Error(`${field}_invalid`);
  return text;
}

function optionalUUID(value: unknown, field: string) {
  if (value === undefined || value === null || value === "") return null;
  return requiredUUID(value, field);
}
