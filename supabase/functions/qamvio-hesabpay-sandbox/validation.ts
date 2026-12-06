export const MAX_AMOUNT_MINOR = 99_999_999;

export function isJsonObject(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
export function isValidAmountMinor(value: unknown): value is number {
  return typeof value === "number" && Number.isSafeInteger(value) &&
    value > 0 && value <= MAX_AMOUNT_MINOR;
}
export function isValidIdempotencyKey(value: unknown): value is string {
  return typeof value === "string" && value.trim().length >= 16 &&
    value.trim().length <= 128;
}
export function isTrustedHesabPayCheckoutUrl(value: unknown): value is string {
  if (typeof value !== "string" || value.length > 4096) return false;
  try {
    const url = new URL(value);
    return url.protocol === "https:" &&
      (url.hostname === "hesab.com" || url.hostname.endsWith(".hesab.com"));
  } catch {
    return false;
  }
}
export function parseFutureExpiry(value: unknown, now = Date.now()): string | null {
  if (typeof value !== "string") return null;
  const timestamp = Date.parse(value);
  if (!Number.isFinite(timestamp) || timestamp <= now) return null;
  return new Date(timestamp).toISOString();
}
