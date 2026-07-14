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
    const payload = validateCreateStore(body);
    const result = await callRPC("create_store", payload, req);
    return Response.json(result, { headers: corsHeaders });
  } catch (error) {
    const safeError = toSafeError(error);
    return Response.json({ error: safeError }, { status: 400, headers: corsHeaders });
  }
});

function validateCreateStore(body: Record<string, unknown>) {
  const name = requiredString(body.name, "name", 2, 100);
  const storeCode = requiredString(body.store_code, "store_code", 3, 32).toUpperCase();
  const expiresAt = requiredDate(body.expires_at, "expires_at");
  const xtreamBaseURL = requiredURL(body.xtream_base_url, "xtream_base_url");
  const ownerUserID = optionalUUID(body.owner_user_id, "owner_user_id");
  const startsAt = optionalDate(body.starts_at, "starts_at");

  if (!/^[A-Z0-9][A-Z0-9_-]{2,31}$/.test(storeCode)) {
    throw new Error("invalid_store_code");
  }

  const payload: Record<string, unknown> = {
    input_name: name,
    input_store_code: storeCode,
    input_expires_at: expiresAt,
    input_xtream_base_url: xtreamBaseURL,
    input_owner_user_id: ownerUserID,
    input_grace_period_enabled: optionalBoolean(body.grace_period_enabled, true),
    input_grace_period_hours: optionalInteger(body.grace_period_hours, 0, 48, 48),
    input_primary_color: optionalHexColor(body.primary_color, "#F0BE47"),
    input_secondary_color: optionalHexColor(body.secondary_color, "#9E7A28"),
    input_background_color: optionalHexColor(body.background_color, "#070708"),
    input_support_url: optionalURL(body.support_url, "support_url"),
    input_support_whatsapp: optionalString(body.support_whatsapp, 0, 32),
    input_support_message: optionalString(body.support_message, 1, 500) ?? "Contact store support.",
  };

  if (startsAt !== null) {
    payload.input_starts_at = startsAt;
  }

  return payload;
}

async function callRPC(functionName: string, body: unknown, req: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = req.headers.get("Authorization");

  if (!supabaseUrl || !anonKey || !authorization) {
    throw new Error("backend_not_configured");
  }

  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: "POST",
    headers: {
      "Authorization": authorization,
      "apikey": anonKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    const errorBody = await response.json().catch(() => null);
    throw new Error(sanitizeRPCError(errorBody));
  }

  return await response.json();
}

function toSafeError(error: unknown) {
  if (!(error instanceof Error)) return "create_store_failed";
  return sanitizeErrorMessage(error.message);
}

function sanitizeRPCError(errorBody: unknown) {
  if (!errorBody || typeof errorBody !== "object") return "rpc_failed";
  const message = "message" in errorBody && typeof errorBody.message === "string" ? errorBody.message : "";
  const code = "code" in errorBody && typeof errorBody.code === "string" ? errorBody.code : "";
  return sanitizeErrorMessage(message || code || "rpc_failed");
}

function sanitizeErrorMessage(message: string) {
  const allowed = new Set([
    "backend_not_configured",
    "invalid_store_name",
    "invalid_store_code",
    "invalid_xtream_base_url",
    "name_required",
    "name_invalid",
    "store_code_required",
    "store_code_invalid",
    "expires_at_required",
    "expires_at_invalid",
    "xtream_base_url_required",
    "xtream_base_url_invalid",
    "owner_user_id_required",
    "owner_user_id_invalid",
    "starts_at_required",
    "starts_at_invalid",
    "boolean_invalid",
    "integer_invalid",
    "color_invalid",
    "string_invalid",
    "invalid_owner_user_id",
    "store_code_already_exists",
    "owner_user_not_found",
    "expires_at_must_be_after_starts_at",
    "invalid_color",
    "invalid_support_url",
    "invalid_grace_period_hours",
    "forbidden",
  ]);

  const normalized = message.toLowerCase();
  if (allowed.has(message)) return message;
  if (normalized.includes("duplicate key") && normalized.includes("stores_store_code_key")) return "store_code_already_exists";
  if (normalized.includes("store_owners_user_id_fkey")) return "owner_user_not_found";
  if (normalized.includes("stores_expiry_order_chk")) return "expires_at_must_be_after_starts_at";
  if (normalized.includes("stores_color_format_chk")) return "invalid_color";
  if (normalized.includes("stores_urls_chk")) return "invalid_support_url";
  if (normalized.includes("stores_grace_period_hours")) return "invalid_grace_period_hours";
  if (normalized.includes("invalid_store_name")) return "invalid_store_name";
  if (normalized.includes("invalid_store_code")) return "invalid_store_code";
  if (normalized.includes("invalid_xtream_base_url")) return "invalid_xtream_base_url";
  if (normalized.includes("permission denied")) return "forbidden";
  if (normalized.includes("forbidden")) return "forbidden";
  return "create_store_failed";
}

function requiredString(value: unknown, field: string, min: number, max: number) {
  if (typeof value !== "string") throw new Error(`${field}_required`);
  const trimmed = value.trim();
  if (trimmed.length < min || trimmed.length > max) throw new Error(`${field}_invalid`);
  return trimmed;
}

function optionalString(value: unknown, min: number, max: number) {
  if (value === undefined || value === null || value === "") return null;
  return requiredString(value, "string", min, max);
}

function requiredDate(value: unknown, field: string) {
  const text = requiredString(value, field, 10, 40);
  if (Number.isNaN(Date.parse(text))) throw new Error(`${field}_invalid`);
  return text;
}

function optionalDate(value: unknown, field: string) {
  if (value === undefined || value === null || value === "") return null;
  return requiredDate(value, field);
}

function requiredURL(value: unknown, field: string) {
  const text = requiredString(value, field, 8, 2048);
  const url = new URL(text);
  if (url.protocol !== "https:") throw new Error(`${field}_invalid`);
  return url.toString();
}

function optionalURL(value: unknown, field: string) {
  if (value === undefined || value === null || value === "") return null;
  return requiredURL(value, field);
}

function optionalUUID(value: unknown, field: string) {
  if (value === undefined || value === null || value === "") return null;
  const text = requiredString(value, field, 36, 36);
  if (!/^[0-9a-fA-F-]{36}$/.test(text)) throw new Error(`${field}_invalid`);
  return text;
}

function optionalBoolean(value: unknown, fallback: boolean) {
  if (value === undefined || value === null) return fallback;
  if (typeof value !== "boolean") throw new Error("boolean_invalid");
  return value;
}

function optionalInteger(value: unknown, min: number, max: number, fallback: number) {
  if (value === undefined || value === null) return fallback;
  if (!Number.isInteger(value) || value < min || value > max) throw new Error("integer_invalid");
  return value;
}

function optionalHexColor(value: unknown, fallback: string) {
  if (value === undefined || value === null || value === "") return fallback;
  const text = requiredString(value, "color", 7, 7);
  if (!/^#[0-9A-Fa-f]{6}$/.test(text)) throw new Error("color_invalid");
  return text;
}
