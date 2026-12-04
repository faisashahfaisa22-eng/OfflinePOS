import {
  isJsonObject,
  isSupportedTestCurrency,
  isValidAmountMinor,
  isValidIdempotencyKey,
  MAX_AMOUNT_MINOR,
  MAX_IDEMPOTENCY_KEY_LENGTH,
  MIN_IDEMPOTENCY_KEY_LENGTH,
} from "./validation.ts";

Deno.test("accepts valid idempotency key boundaries", () => {
  if (!isValidIdempotencyKey("a".repeat(MIN_IDEMPOTENCY_KEY_LENGTH))) {
    throw new Error("minimum valid key rejected");
  }
  if (!isValidIdempotencyKey("a".repeat(MAX_IDEMPOTENCY_KEY_LENGTH))) {
    throw new Error("maximum valid key rejected");
  }
});

Deno.test("rejects missing, short, long and non-string idempotency keys", () => {
  for (const value of [null, undefined, 1, "", "short", "a".repeat(MAX_IDEMPOTENCY_KEY_LENGTH + 1)]) {
    if (isValidIdempotencyKey(value)) throw new Error("invalid key accepted");
  }
});

Deno.test("accepts only positive safe integer minor-unit amounts within cap", () => {
  for (const value of [1, 100, MAX_AMOUNT_MINOR]) {
    if (!isValidAmountMinor(value)) throw new Error("valid amount rejected");
  }
});

Deno.test("rejects invalid minor-unit amounts", () => {
  for (const value of [0, -1, 1.5, NaN, Infinity, MAX_AMOUNT_MINOR + 1, "100", null]) {
    if (isValidAmountMinor(value)) throw new Error("invalid amount accepted");
  }
});

Deno.test("accepts only AFN and USD in the mock sandbox", () => {
  for (const value of ["AFN", "USD"]) {
    if (!isSupportedTestCurrency(value)) throw new Error("supported currency rejected");
  }
  for (const value of ["EUR", "afn", "", null, 10]) {
    if (isSupportedTestCurrency(value)) throw new Error("unsupported currency accepted");
  }
});

Deno.test("JSON body must be a non-null, non-array object", () => {
  if (!isJsonObject({ amountMinor: 100 })) throw new Error("object rejected");
  for (const value of [null, [], "text", 10]) {
    if (isJsonObject(value)) throw new Error("non-object accepted");
  }
});
