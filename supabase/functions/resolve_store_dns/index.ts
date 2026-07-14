import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return Response.json({ error: "method_not_allowed" }, { status: 405, headers: corsHeaders });

  try {
    const { store_code } = await req.json();
    if (!store_code || typeof store_code !== "string") {
      return Response.json({ error: "store_code_required" }, { status: 400, headers: corsHeaders });
    }

    const result = await callServiceRPC("resolve_store_dns", { input_store_code: store_code });
    return Response.json(result, { headers: corsHeaders });
  } catch {
    return Response.json({ error: "dns_resolution_failed" }, { status: 400, headers: corsHeaders });
  }
});

async function callServiceRPC(functionName: string, body: unknown) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) throw new Error("backend_not_configured");

  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${serviceRoleKey}`,
      "apikey": serviceRoleKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error("rpc_failed");
  return await response.json();
}
