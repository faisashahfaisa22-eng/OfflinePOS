export const MAX_AMOUNT_MINOR = 99_999_999;
export const MIN_IDEMPOTENCY_KEY_LENGTH = 16;
export const MAX_IDEMPOTENCY_KEY_LENGTH = 128;

export function isValidIdempotencyKey(value: unknown): value is string {
  return typeof value === "string" &&
    value.trim().length >= MIN_IDEMPOTENCY_KEY_LENGTH &&
    value.trim().length <= MAX_IDEMPOTENCY_KEY_LENGTH;
}

export function isValidAmountMinor(value: unknown): value is number {
  return typeof value === "number" &&
    Number.isSafeInteger(value) &&
    value > 0 &&
    value <= MAX_AMOUNT_MINOR;
}

export function isSupportedTestCurrency(value: unknown): value is "AFN" | "USD" | "USDT" {
  return value === "AFN" || value === "USD" || value === "USDT";
}

export function isJsonObject(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export function isValidTradeSide(value: unknown): value is "buy" | "sell" {
  return value === "buy" || value === "sell";
}

export function isValidAfnRateMinor(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) && value > 0 && value <= 100_000_000;
}
