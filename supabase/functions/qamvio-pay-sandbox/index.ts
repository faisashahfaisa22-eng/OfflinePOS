// QAMVIO Pay — isolated mock-only Edge Function.
// This endpoint never contacts HesabPay, a bank, APS, or any financial provider.
// It stores synthetic test records only. It is not a wallet, ledger, or payment receipt.

import { createClient } from "npm:@supabase/supabase-js@2";
import {
  isJsonObject,
  isSupportedTestCurrency,
  isValidAmountMinor,
  isValidIdempotencyKey,
  isValidAfnRateMinor,
  isValidTradeSide,
} from "./validation.ts";

const corsHeaders = {
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, idempotency-key",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

const json = (
  status: number,
  body: Record<string, unknown>,
  origin?: string,
) => {
  const headers = new Headers({
    "Content-Type": "application/json",
    ...corsHeaders,
  });
  if (origin && origin === Deno.env.get("QAMVIO_ALLOWED_ORIGIN")) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  return new Response(JSON.stringify(body), { status, headers });
};

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function stableTestId(userId: string, keyHash: string): Promise<string> {
  const hex = await sha256Hex(`QAMVIO-MOCK|v1|${userId}|${keyHash}`);
  return `QAMVIO-TEST-${hex.slice(0, 20).toUpperCase()}`;
}

Deno.serve(async (request: Request) => {
  const origin = request.headers.get("origin") ?? undefined;

  if (request.method === "OPTIONS") {
    const headers = new Headers(corsHeaders);
    const allowed = Deno.env.get("QAMVIO_ALLOWED_ORIGIN");
    if (origin && allowed && origin === allowed) {
      headers.set("Access-Control-Allow-Origin", origin);
    }
    return new Response("ok", { headers });
  }

  if (request.method !== "POST") {
    return json(405, { error: "method_not_allowed" }, origin);
  }

  // Fail closed: no default mode and no production mode are accepted.
  if (Deno.env.get("PAYMENT_MODE") !== "mock") {
    return json(503, {
      error: "sandbox_disabled",
      message: "TEST ONLY — NO REAL MONEY",
    }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = request.headers.get("Authorization");
  if (
    !supabaseUrl || !supabaseAnonKey ||
    !authorization?.startsWith("Bearer ")
  ) {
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
  if (!isValidIdempotencyKey(idempotencyKey)) {
    return json(400, { error: "valid_idempotency_key_required" }, origin);
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "invalid_json" }, origin);
  }

  if (!isJsonObject(body)) {
    return json(400, { error: "invalid_request" }, origin);
  }

  const payload = body as Record<string, unknown>;
  const amountMinor = payload.amountMinor;
  const currency = payload.currency;
  const tradeSide = payload.tradeSide;
  const afnRateMinor = payload.afnRateMinor;

  if (!isValidAmountMinor(amountMinor)) {
    return json(400, { error: "invalid_amount_minor" }, origin);
  }
  if (!isSupportedTestCurrency(currency)) {
    return json(400, { error: "unsupported_test_currency" }, origin);
  }

  if (currency === "USDT") {
    if (!isValidTradeSide(tradeSide) || !isValidAfnRateMinor(afnRateMinor)) {
      return json(
        400,
        { error: "usdt_trade_side_and_afn_rate_required" },
        origin,
      );
    }
  } else if (tradeSide !== undefined || afnRateMinor !== undefined) {
    return json(
      400,
      { error: "exchange_fields_only_allowed_for_usdt" },
      origin,
    );
  }

  const normalizedTradeSide = currency === "USDT" ? tradeSide : "payment";
  const normalizedAfnRateMinor = currency === "USDT" ? afnRateMinor : null;
  const idempotencyHash = await sha256Hex(idempotencyKey);
  const requestHash = await sha256Hex(
    `${amountMinor}|${currency}|${normalizedTradeSide}|${
      normalizedAfnRateMinor ?? ""
    }`,
  );
  const transactionId = await stableTestId(user.id, idempotencyHash);

  const record = {
    user_id: user.id,
    transaction_id: transactionId,
    idempotency_key_hash: idempotencyHash,
    request_hash: requestHash,
    amount_minor: amountMinor,
    currency,
    trade_side: normalizedTradeSide,
    afn_rate_minor: normalizedAfnRateMinor,
    status: "awaiting_confirmation",
    test_only: true,
  };

  const { data: inserted, error: insertError } = await supabase
    .from("qamvio_pay_mock_transactions")
    .insert(record)
    .select(
      "transaction_id, amount_minor, currency, trade_side, afn_rate_minor, status, test_only, created_at, request_hash",
    )
    .single();

  let transaction = inserted;
  if (insertError?.code === "23505") {
    const { data: existing, error: readError } = await supabase
      .from("qamvio_pay_mock_transactions")
      .select(
        "transaction_id, amount_minor, currency, trade_side, afn_rate_minor, status, test_only, created_at, request_hash",
      )
      .eq("user_id", user.id)
      .eq("idempotency_key_hash", idempotencyHash)
      .maybeSingle();

    if (readError || !existing) {
      return json(500, { error: "idempotency_lookup_failed" }, origin);
    }
    if (existing.request_hash !== requestHash) {
      return json(409, {
        error: "idempotency_key_reused_with_different_request",
      }, origin);
    }
    transaction = existing;
  } else if (insertError || !transaction) {
    return json(500, { error: "mock_transaction_persistence_failed" }, origin);
  }

  return json(200, {
    testOnly: true,
    label: "TEST — NO REAL MONEY",
    transactionId: transaction.transaction_id,
    amountMinor: transaction.amount_minor,
    currency: transaction.currency,
    tradeSide: transaction.trade_side,
    afnRateMinor: transaction.afn_rate_minor,
    status: transaction.status,
    createdAt: transaction.created_at,
    idempotency: insertError ? "existing_record_reused" : "new_record_created",
    warning:
      "Synthetic test record only. No funds, wallet balance, provider request, or settlement exists.",
  }, origin);
});
