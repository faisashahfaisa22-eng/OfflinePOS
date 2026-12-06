import {
  isJsonObject,
  isValidAmountMinor,
  isValidIdempotencyKey,
  isTrustedHesabPayCheckoutUrl,
  parseFutureExpiry,
} from "./validation.ts";

Deno.test("accepts only positive AFN minor units within HesabPay's documented limit", () => {
  if (!isValidAmountMinor(1) || !isValidAmountMinor(99_999_999)) {
    throw new Error("Expected valid AFN bounds to pass");
  }
  for (const value of [0, -1, 100_000_000, 1.5, "100"]) {
    if (isValidAmountMinor(value)) throw new Error("Invalid amount was accepted");
  }
});

Deno.test("requires a bounded idempotency key", () => {
  if (!isValidIdempotencyKey("qamvio-hesabpay-test-001")) {
    throw new Error("Expected valid idempotency key");
  }
  if (isValidIdempotencyKey("short")) throw new Error("Short key was accepted");
});

Deno.test("rejects untrusted checkout URLs", () => {
  if (!isTrustedHesabPayCheckoutUrl("https://checkout-sandbox.hesab.com/pay")) {
    throw new Error("Expected HesabPay HTTPS URL");
  }
  for (const value of [
    "http://checkout-sandbox.hesab.com/pay",
    "https://evil.example/pay",
    "javascript:alert(1)",
    "https://hesab.com.evil.example/pay",
  ]) {
    if (isTrustedHesabPayCheckoutUrl(value)) throw new Error("Untrusted URL was accepted");
  }
});

Deno.test("validates response objects and future expiry", () => {
  if (!isJsonObject({ success: true })) throw new Error("Expected object");
  if (isJsonObject([1, 2])) throw new Error("Array must not be accepted as object");
  if (!parseFutureExpiry("2099-01-01T00:00:00.000Z")) {
    throw new Error("Future expiry was rejected");
  }
  if (parseFutureExpiry("2000-01-01T00:00:00.000Z")) {
    throw new Error("Expired session was accepted");
  }
});
