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
    const platform = requiredString(body.platform, "platform", 3, 16);
    const eventType = requiredString(body.event_type, "event_type", 8, 32);
    if (!["iphone", "ipad", "apple_tv", "mac"].includes(platform)) throw new Error("platform_invalid");
    if (!["account_added", "app_opened"].includes(eventType)) throw new Error("event_type_invalid");

    const result = await callRPC("record_anonymous_usage", {
      input_store_code: requiredString(body.store_code, "store_code", 3, 32),
      input_anonymous_installation_id: requiredString(body.anonymous_installation_id, "anonymous_installation_id", 16, 128),
      input_platform: platform,
      input_event_type: eventType,
    });
    return Response.json(result, { headers: corsHeaders });
  } catch {
    return Response.json({ error: "record_usage_failed" }, { status: 400, headers: corsHeaders });
  }
});

async function callRPC(functionName: string, body: unknown) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) throw new Error("backend_not_configured");
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${serviceRoleKey}`, "apikey": serviceRoleKey, "Content-Type": "application/json" },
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
