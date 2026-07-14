import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

// WebCrypto JWT Signer
async function signJWT(payload: any, secret: string): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const header = btoa(JSON.stringify({ alg: "HS256", typ: "JWT" })).replace(
    /=/g,
    "",
  ).replace(/\+/g, "-").replace(/\//g, "_");
  const data = btoa(JSON.stringify(payload)).replace(/=/g, "").replace(
    /\+/g,
    "-",
  ).replace(/\//g, "_");
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    encoder.encode(`${header}.${data}`),
  );
  const sigStr = btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
  return `${header}.${data}.${sigStr}`;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { store_code } = await req.json();
    if (!store_code || typeof store_code !== "string") {
      return Response.json({
        error: "invalid_request",
        reason: "store_code_required",
      }, { status: 400, headers: corsHeaders });
    }

    const result = await callRPC("validate_store_code", {
      input_store_code: store_code,
    }, req);

    // Add Token if allowed or grace
    if (
      (result.access === "allowed" || result.access === "grace") &&
      result.store?.id
    ) {
      const secret = Deno.env.get("SWIFTPLUS_ACTIVATION_SIGNING_SECRET");
      if (!secret) {
        throw new Error("Missing signing secret");
      }

      const payload = {
        store_id: result.store.id,
        purpose: "runtime_config",
        iat: Math.floor(Date.now() / 1000),
        exp: Math.floor(Date.now() / 1000) + 15 * 60, // 15 minutes
      };

      const token = await signJWT(payload, secret);
      result.activation_token = token;
    }

    result.platform = "android";
    return Response.json(result, { headers: corsHeaders });
  } catch {
    console.error("validate_store_code failed");
    return Response.json({ error: "internal_safe_error" }, {
      status: 500,
      headers: corsHeaders,
    });
  }
});

async function callRPC(functionName: string, body: unknown, _req: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !serviceRoleKey) {
    throw new Error("Supabase Edge Function environment is not configured.");
  }

  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${serviceRoleKey}`,
      "apikey": serviceRoleKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    throw new Error(
      `RPC request failed: ${response.status} ${response.statusText}`,
    );
  }

  return await response.json();
}
