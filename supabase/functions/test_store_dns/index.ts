import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return Response.json({ error: "method_not_allowed" }, { status: 405, headers: corsHeaders });

  try {
    const { dns_id } = await req.json();
    const dnsID = requiredUUID(dns_id, "dns_id");
    await assertAdminOrOwner(dnsID, req);
    const baseURL = await fetchDNSBaseURL(dnsID);
    const succeeded = await testURL(baseURL);
    const result = await callUserRPC("update_dns_health", {
      input_dns_id: dnsID,
      input_health_status: succeeded ? "online" : "offline",
      input_succeeded: succeeded,
    }, req);
    return Response.json({ dns_id: result.dns_id, health_status: result.health_status }, { headers: corsHeaders });
  } catch {
    return Response.json({ error: "test_store_dns_failed" }, { status: 400, headers: corsHeaders });
  }
});

async function assertAdminOrOwner(dnsID: string, req: Request) {
  const stores = await callUserRPC("list_store_service_hosts", { input_store_id: null }, req);
  const allowed = Array.isArray(stores) && stores.some((store) =>
    Array.isArray(store?.service_hosts) && store.service_hosts.some((host) => host?.dns_id === dnsID)
  );
  if (!allowed) throw new Error("forbidden");
}

async function fetchDNSBaseURL(dnsID: string) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) throw new Error("backend_not_configured");

  const response = await fetch(`${supabaseUrl}/rest/v1/store_dns?id=eq.${dnsID}&select=protected_base_url`, {
    headers: { "Authorization": `Bearer ${serviceRoleKey}`, "apikey": serviceRoleKey },
  });
  if (!response.ok) throw new Error("dns_not_found");
  const rows = await response.json();
  const value = rows?.[0]?.protected_base_url;
  if (typeof value !== "string") throw new Error("dns_not_found");
  return value;
}

async function testURL(baseURL: string) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 4500);
  try {
    const url = new URL("/player_api.php", baseURL);
    const response = await fetch(url, { method: "GET", signal: controller.signal });
    return response.status < 500;
  } catch {
    return false;
  } finally {
    clearTimeout(timeout);
  }
}

async function callUserRPC(functionName: string, body: unknown, req: Request) {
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

function requiredUUID(value: unknown, field: string) {
  if (typeof value !== "string" || !/^[0-9a-fA-F-]{36}$/.test(value)) throw new Error(`${field}_invalid`);
  return value;
}
