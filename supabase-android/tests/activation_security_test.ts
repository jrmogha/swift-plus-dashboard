import {
  assertEquals,
  assertStringIncludes,
} from "https://deno.land/std@0.224.0/testing/asserts.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "http://127.0.0.1:54321";
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || "";

async function validateStoreCode(store_code: string) {
  const res = await fetch(`${SUPABASE_URL}/functions/v1/validate_store_code`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${SUPABASE_ANON_KEY}`,
      "apikey": SUPABASE_ANON_KEY,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ store_code }),
  });
  return res.json();
}

async function getRuntimeConfig(store_id: string, activation_token: string) {
  const res = await fetch(
    `${SUPABASE_URL}/functions/v1/get_store_runtime_config`,
    {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${SUPABASE_ANON_KEY}`,
        "apikey": SUPABASE_ANON_KEY,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ store_id, activation_token }),
    },
  );
  return { status: res.status, data: await res.json() };
}

Deno.test("Security: Invalid store code is blocked", async () => {
  const res = await validateStoreCode("INVALIDCODE");
  assertEquals(res.access, "blocked");
  assertEquals(res.reason, "invalid_code");
});

Deno.test("Security: Disabled store is blocked", async () => {
  const res = await validateStoreCode("DISABLED");
  assertEquals(res.access, "blocked");
  assertEquals(res.reason, "disabled");
});

Deno.test("Security: Expired store is blocked", async () => {
  const res = await validateStoreCode("EXPIRED");
  assertEquals(res.access, "blocked");
  assertEquals(res.reason, "expired");
});

Deno.test("Security: Grace store returns grace with token", async () => {
  const res = await validateStoreCode("GRACE");
  assertEquals(res.access, "grace");
  assertEquals(typeof res.activation_token, "string");
});

Deno.test("Security: Maintenance store is blocked", async () => {
  const res = await validateStoreCode("MAINTENANCE");
  assertEquals(res.access, "blocked");
  assertEquals(res.reason, "maintenance");
});

Deno.test("Security: Valid code returns token and runtime_config retrieves host", async () => {
  const validation = await validateStoreCode("DEMO");
  assertEquals(validation.access, "allowed");
  assertEquals(typeof validation.activation_token, "string");

  // Runtime config without token
  const failed = await getRuntimeConfig(validation.store.id, "");
  assertEquals(failed.status, 400);

  // Runtime config with token
  const success = await getRuntimeConfig(
    validation.store.id,
    validation.activation_token,
  );
  assertEquals(success.status, 200);
  assertEquals(typeof success.data.xtream_base_url, "string");

  // Runtime config with wrong store_id
  const mismatched = await getRuntimeConfig(
    "00000000-0000-0000-0000-000000000000",
    validation.activation_token,
  );
  assertEquals(mismatched.status, 403);
  assertEquals(mismatched.data.reason, "store_id_mismatch");
});
