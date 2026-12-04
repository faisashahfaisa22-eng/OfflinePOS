// QAMVIO Pay — isolated mock-only Edge Function.
// This endpoint never contacts HesabPay, a bank, APS, or any financial provider.
// It creates a synthetic response only. It is not a wallet, ledger, or payment receipt.

import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, idempotency-key",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

const json = (status: number, body: Record<string, unknown>, origin?: string) => {
  const headers = new Headers({ "Content-Type": "application/json", ...corsHeaders });
  if (origin && origin === Deno.env.get("QAMVIO_ALLOWED_ORIGIN")) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  return new Response(JSON.stringify(body), { status, headers });
};

async function stableTestId(userId: string, key: string): Promise<string> {
  const input = new TextEncoder().encode(`QAMVIO-MOCK|v1|${userId}|${key}`);
  const digest = await crypto.subtle.digest("SHA-256", input);
  const hex = [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `QAMVIO-TEST-${hex.slice(0, 20).toUpperCase()}`;
}

Deno.serve(async (request: Request) => {
  const origin = request.headers.get("origin") ?? undefined;

  if (request.method === "OPTIONS") {
    const headers = new Headers(corsHeaders);
    const allowed = Deno.env.get("QAMVIO_ALLOWED_ORIGIN");
    if (origin && allowed && origin === allowed) headers.set("Access-Control-Allow-Origin", origin);
    return new Response("ok", { headers });
  }

  if (request.method !== "POST") {
    return json(405, { error: "method_not_allowed" }, origin);
  }

  // Fail closed: no default mode and no production mode are accepted.
  if (Deno.env.get("PAYMENT_MODE") !== "mock") {
    return json(503, { error: "sandbox_disabled", message: "TEST ONLY — NO REAL MONEY" }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = request.headers.get("Authorization");
  if (!supabaseUrl || !supabaseAnonKey || !authorization?.startsWith("Bearer ")) {
    return json(401, { error: "authentication_required" }, origin);
  }

  const supabase = createClient(supabaseUrl, supabaseAnonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: authorization } },
  });
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return json(401, { error: "invalid_session" }, origin);
  }

  const idempotencyKey = request.headers.get("Idempotency-Key")?.trim();
  if (!idempotencyKey || idempotencyKey.length < 16 || idempotencyKey.length > 128) {
    return json(400, { error: "valid_idempotency_key_required" }, origin);
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "invalid_json" }, origin);
  }

  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return json(400, { error: "invalid_request" }, origin);
  }

  const payload = body as Record<string, unknown>;
  const amountMinor = payload.amountMinor;
  const currency = payload.currency;

  if (typeof amountMinor !== "number" || !Number.isSafeInteger(amountMinor) ||
      amountMinor <= 0 || amountMinor > 99_999_999) {
    return json(400, { error: "invalid_amount_minor" }, origin);
  }
  if (currency !== "AFN" && currency !== "USD") {
    return json(400, { error: "unsupported_test_currency" }, origin);
  }

  const transactionId = await stableTestId(user.id, idempotencyKey);
  return json(200, {
    testOnly: true,
    label: "TEST — NO REAL MONEY",
    transactionId,
    amountMinor,
    currency,
    status: "awaiting_confirmation",
    createdAt: new Date().toISOString(),
    idempotency: "deterministic_test_id_only",
    warning: "Synthetic response only. No funds, wallet balance, provider request, or settlement exists.",
  }, origin);
});
