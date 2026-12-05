import crypto from "node:crypto";

function normalizeValue(value: unknown): unknown {
  if (Array.isArray(value)) {
    return value.map(normalizeValue);
  }
  if (value !== null && typeof value === "object") {
    const record = value as Record<string, unknown>;
    const sorted: Record<string, unknown> = {};
    for (const key of Object.keys(record).sort()) {
      sorted[key] = normalizeValue(record[key]);
    }
    return sorted;
  }
  return value;
}

/// Canonicalizes JSON with recursively sorted keys to match Dart AttestationHasher byte-for-byte.
export function canonicalizeJson(payload: Record<string, unknown>): string {
  return JSON.stringify(normalizeValue(payload));
}

/// Computes a 0x-prefixed 32-byte SHA-256 digest of the canonical payload.
export function computeDecisionHash(payload: Record<string, unknown>): `0x${string}` {
  const canonical = canonicalizeJson(payload);
  const digest = crypto.createHash("sha256").update(canonical, "utf8").digest("hex");
  return `0x${digest}`;
}
