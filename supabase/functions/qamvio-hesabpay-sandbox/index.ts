// QAMVIO -> HesabPay sandbox hosted checkout session creator.
// Creates a sandbox session only; it does not confirm payment or transfer funds.
import { createClient } from "npm:@supabase/supabase-js@2";
import {
  isJsonObject, isValidAmountMinor, isValidIdempotencyKey,
  isTrustedHesabPayCheckoutUrl, parseFutureExpiry,
} from "./validation.ts";

const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, idempotency-key",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};
function json(status: number, body: Record<string, unknown>, origin?: string) {
  const headers = new Headers({ "Content-Type": "application/json", ...corsHeaders });
  const allowedOrigin = Deno.env.get("QAMVIO_ALLOWED_ORIGIN");
  if (origin && allowedOrigin && origin === allowedOrigin) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  return new Response(JSON.stringify(body), { status, headers });
}
async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
function safeSessionResponse(row: Record<string, unknown>) {
  return {
    testOnly: true,
    label: "HESABPAY SANDBOX — NOT A PAYMENT RECEIPT",
    checkoutUrl: row.checkout_url,
    sessionId: row.provider_session_id,
    orderReference: row.order_reference,
    amountMinor: row.amount_minor,
    currency: "AFN",
    status: "session_created",
    expiresAt: row.expires_at,
    warning: "Checkout session created only. Payment is not confirmed; do not mark an invoice paid.",
  };
}

Deno.serve(async (request: Request) => {
  const origin = request.headers.get("origin") ?? undefined;
  if (request.method === "OPTIONS") {
    const headers = new Headers(corsHeaders);
    const allowedOrigin = Deno.env.get("QAMVIO_ALLOWED_ORIGIN");
    if (origin && allowedOrigin && origin === allowedOrigin) headers.set("Access-Control-Allow-Origin", origin);
    return new Response("ok", { headers });
  }
  if (request.method !== "POST") return json(405, { error: "method_not_allowed" }, origin);

  // Explicit opt-in and sandbox-only endpoint. Fail closed by default.
  if (Deno.env.get("HESABPAY_SANDBOX_ENABLED") !== "true" || !Deno.env.get("HESABPAY_API_KEY")) {
    return json(503, { error: "hesabpay_sandbox_not_configured", message: "HesabPay sandbox is not configured on the server." }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = request.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !authorization?.startsWith("Bearer ")) {
    return json(401, { error: "authentication_required" }, origin);
  }

  // Verify caller JWT before using the server-only service role.
  const authClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: authorization } },
  });
  const { data: { user }, error: authError } = await authClient.auth.getUser();
  if (authError || !user) return json(401, { error: "invalid_session" }, origin);
  const userId = user.id;

  const idempotencyKey = request.headers.get("Idempotency-Key")?.trim();
  if (!isValidIdempotencyKey(idempotencyKey)) return json(400, { error: "valid_idempotency_key_required" }, origin);

  let body: unknown;
  try { body = await request.json(); } catch { return json(400, { error: "invalid_json" }, origin); }
  if (!isJsonObject(body) || Object.keys(body).some((key) => key !== "amountMinor")) {
    return json(400, { error: "invalid_request" }, origin);
  }
  const amountMinor = body.amountMinor;
  if (!isValidAmountMinor(amountMinor)) return json(400, { error: "invalid_afn_amount" }, origin);

  const idempotencyHash = await sha256Hex(idempotencyKey);
  const requestHash = await sha256Hex("AFN|" + amountMinor);
  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const orderReference = "QAMVIO-" + crypto.randomUUID();
  const { data: claimed, error: claimError } = await admin.rpc(
    "qamvio_claim_hesabpay_sandbox_session",
    {
      p_user_id: userId,
      p_order_reference: orderReference,
      p_idempotency_key_hash: idempotencyHash,
      p_request_hash: requestHash,
      p_amount_minor: amountMinor,
    },
  );
  if (claimError) return json(500, { error: "session_reservation_failed" }, origin);

  if (claimed !== true) {
    const { data: existing, error: lookupError } = await admin
      .from("qamvio_hesabpay_sandbox_sessions").select("*")
      .eq("user_id", userId).eq("idempotency_key_hash", idempotencyHash).maybeSingle();
    if (lookupError || !existing) return json(500, { error: "session_lookup_failed" }, origin);
    if (existing.request_hash !== requestHash) {
      return json(409, { error: "idempotency_key_reused_with_different_request" }, origin);
    }
    if (existing.status === "session_created" && Date.parse(existing.expires_at) > Date.now()) {
      return json(200, safeSessionResponse(existing), origin);
    }
    return json(409, {
      error: existing.status === "pending" ? "checkout_session_creation_in_progress" : "idempotency_key_already_used",
      message: "Use a new request key for another sandbox attempt.",
    }, origin);
  }

  async function markFailed() {
    await admin.from("qamvio_hesabpay_sandbox_sessions")
      .update({ status: "failed" })
      .eq("user_id", userId)
      .eq("idempotency_key_hash", idempotencyHash)
      .eq("status", "pending");
  }

  const apiKey = Deno.env.get("HESABPAY_API_KEY")!;
  let providerResponse: Response;
  try {
    providerResponse = await fetch("https://api-sandbox.hesab.com/api/v1/payment/create-session", {
      method: "POST",
      headers: {
        "Authorization": "API-KEY " + apiKey,
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: JSON.stringify({
        user_id: orderReference,
        items: [{ id: orderReference, name: "QAMVIO Sandbox AFN Payment", price: amountMinor / 100 }],
      }),
      signal: AbortSignal.timeout(15000),
    });
  } catch {
    await markFailed();
    return json(502, { error: "hesabpay_sandbox_unreachable" }, origin);
  }

  let providerData: unknown;
  try { providerData = await providerResponse.json(); } catch {
    await markFailed();
    return json(502, { error: "invalid_hesabpay_response" }, origin);
  }
  if (!providerResponse.ok || !isJsonObject(providerData) || providerData.success !== true ||
    typeof providerData.session_id !== "string" || providerData.session_id.length < 8 ||
    providerData.session_id.length > 128 || !isTrustedHesabPayCheckoutUrl(providerData.url)) {
    // Never return provider response bodies or credentials to the mobile client.
    await markFailed();
    return json(502, { error: "hesabpay_session_creation_failed" }, origin);
  }

  const expiresAt = parseFutureExpiry(providerData.expires_at);
  if (!expiresAt) {
    await markFailed();
    return json(502, { error: "invalid_hesabpay_expiry" }, origin);
  }

  const { data: updated, error: updateError } = await admin
    .from("qamvio_hesabpay_sandbox_sessions")
    .update({
      provider_session_id: providerData.session_id,
      checkout_url: providerData.url,
      status: "session_created",
      expires_at: expiresAt,
    })
    .eq("user_id", userId)
    .eq("idempotency_key_hash", idempotencyHash)
    .eq("status", "pending")
    .select("*")
    .single();
  if (updateError || !updated) {
    // Provider session may exist, but never claim it was persisted or paid.
    return json(500, { error: "session_record_persistence_failed" }, origin);
  }
  return json(200, safeSessionResponse(updated), origin);
});
