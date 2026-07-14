import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return Response.json({ error: "method_not_allowed" }, { status: 405, headers: corsHeaders });
  }

  try {
    const body = await req.json();
    const payload = {
      input_store_id: requiredUUID(body.store_id, "store_id"),
      input_store_code: optionalStoreCode(body.store_code),
    };
    const result = await callRPC("rotate_store_code", payload, req);
    return Response.json(result, { headers: corsHeaders });
  } catch {
    return Response.json({ error: "rotate_store_code_failed" }, { status: 400, headers: corsHeaders });
  }
});

async function callRPC(functionName: string, body: unknown, req: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = req.headers.get("Authorization");

  if (!supabaseUrl || !anonKey || !authorization) throw new Error("backend_not_configured");

  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: {
      "Authorization": authorization,
      "apikey": anonKey,
      "Content-Type": "application/json",
    },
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

function optionalStoreCode(value: unknown) {
  if (value === undefined || value === null || value === "") return null;
  const code = requiredString(value, "store_code", 3, 32).toUpperCase();
  if (!/^[A-Z0-9][A-Z0-9_-]{2,31}$/.test(code)) throw new Error("invalid_store_code");
  return code;
}
