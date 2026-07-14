import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

// WebCrypto JWT Verifier
async function verifyJWT(token: string, secret: string): Promise<any> {
  // Reject oversized tokens (e.g. > 1024 bytes)
  if (token.length > 1024) throw new Error("invalid_activation_token");

  const parts = token.split(".");
  if (parts.length !== 3) {
    throw new Error("invalid_activation_token");
  }

  const [header, data, sig] = parts;
  let headObj;
  try {
    headObj = JSON.parse(atob(header.replace(/-/g, "+").replace(/_/g, "/")));
  } catch (e) {
    throw new Error("invalid_activation_token");
  }

  if (headObj.alg !== "HS256" || headObj.typ !== "JWT") {
    throw new Error("invalid_activation_token");
  }

  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );

  // Base64URL decode signature
  const b64Sig = sig.replace(/-/g, "+").replace(/_/g, "/");
  const pad = b64Sig.length % 4;
  const b64Padded = pad ? b64Sig + "=".repeat(4 - pad) : b64Sig;

  let isValid = false;
  try {
    const sigBytes = Uint8Array.from(atob(b64Padded), (c) => c.charCodeAt(0));
    isValid = await crypto.subtle.verify(
      "HMAC",
      key,
      sigBytes,
      encoder.encode(`${header}.${data}`),
    );
  } catch (e) {
    throw new Error("invalid_activation_token");
  }

  if (!isValid) throw new Error("invalid_activation_token");

  // Validate payload
  let payload;
  try {
    const payloadB64 = data.replace(/-/g, "+").replace(/_/g, "/");
    const padP = payloadB64.length % 4;
    payload = JSON.parse(
      atob(padP ? payloadB64 + "=".repeat(4 - padP) : payloadB64),
    );
  } catch (e) {
    throw new Error("invalid_activation_token");
  }

  if (payload.purpose !== "runtime_config") {
    throw new Error("invalid_activation_token_purpose");
  }

  // Validate UUID format
  const uuidRegex =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (
    !payload.store_id || typeof payload.store_id !== "string" ||
    !uuidRegex.test(payload.store_id)
  ) {
    throw new Error("invalid_activation_token");
  }

  const now = Math.floor(Date.now() / 1000);

  if (typeof payload.iat !== "number" || typeof payload.exp !== "number") {
    throw new Error("invalid_activation_token");
  }

  if (payload.exp <= payload.iat) {
    throw new Error("invalid_activation_token");
  }

  if (payload.exp - payload.iat > 15 * 60) {
    throw new Error("invalid_activation_token"); // Token maximum lifetime enforced
  }

  if (payload.iat > now + 60) {
    throw new Error("invalid_activation_token"); // Future token with 60s skew allowance
  }

  if (now > payload.exp) {
    throw new Error("expired_activation_token");
  }

  return payload;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { store_id, activation_token } = await req.json();

    if (!activation_token || typeof activation_token !== "string") {
      return Response.json({
        error: "invalid_request",
        reason: "missing_activation_token",
      }, { status: 400, headers: corsHeaders });
    }

    const secret = Deno.env.get("SWIFTPLUS_ACTIVATION_SIGNING_SECRET");
    if (!secret) {
      console.error("Missing SWIFTPLUS_ACTIVATION_SIGNING_SECRET");
      return Response.json({ error: "internal_safe_error" }, {
        status: 500,
        headers: corsHeaders,
      });
    }

    let payload;
    try {
      payload = await verifyJWT(activation_token, secret);
    } catch (e: any) {
      const msg = e.message === "expired_activation_token"
        ? "expired_activation_token"
        : "invalid_activation_token";
      return Response.json({ error: "forbidden", reason: msg }, {
        status: 403,
        headers: corsHeaders,
      });
    }

    if (payload.purpose !== "runtime_config" || !payload.store_id) {
      return Response.json({
        error: "forbidden",
        reason: "invalid_activation_token_purpose",
      }, { status: 403, headers: corsHeaders });
    }

    if (store_id && store_id !== payload.store_id) {
      return Response.json(
        { error: "forbidden", reason: "store_id_mismatch" },
        { status: 403, headers: corsHeaders },
      );
    }

    const rpcPayload: Record<string, unknown> = {
      input_store_id: payload.store_id,
    };

    const result = await callRPC("get_store_runtime_config", rpcPayload);
    result.platform = "android";

    return Response.json(result, { headers: corsHeaders });
  } catch (err: any) {
    console.error("get_store_runtime_config failed");
    let safeError = "internal_safe_error";
    if (err.message) {
      if (err.message.includes("maintenance")) safeError = "maintenance";
      else if (err.message.includes("service_not_configured")) {
        safeError = "service_not_configured";
      } else if (err.message.includes("disabled")) safeError = "disabled";
      else if (err.message.includes("expired")) safeError = "expired";
      else if (err.message.includes("store_not_found")) safeError = "not_found";
    }

    const status = safeError === "internal_safe_error" ? 500 : 403;
    return Response.json({ error: "forbidden", reason: safeError }, {
      status,
      headers: corsHeaders,
    });
  }
});

async function callRPC(functionName: string, body: unknown) {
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
    const errorBody = await response.json().catch(() => ({}));
    const message = typeof errorBody.message === "string"
      ? errorBody.message
      : "rpc_failed";
    throw new Error(message);
  }

  return await response.json();
}
