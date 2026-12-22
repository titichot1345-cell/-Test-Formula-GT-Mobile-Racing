export const DEVICE_IDS = ["chromebook", "android"] as const;
export type DeviceId = (typeof DEVICE_IDS)[number];

export const READ_ONLY_COMMANDS = [
  "ping",
  "get_project_info",
  "get_active_scene",
] as const;
export type ReadOnlyCommand = (typeof READ_ONLY_COMMANDS)[number];

export function isDeviceId(value: unknown): value is DeviceId {
  return typeof value === "string" && DEVICE_IDS.includes(value as DeviceId);
}

export function isReadOnlyCommand(value: unknown): value is ReadOnlyCommand {
  return (
    typeof value === "string" &&
    READ_ONLY_COMMANDS.includes(value as ReadOnlyCommand)
  );
}

export function getBearerToken(header: string | null): string | null {
  if (!header) return null;
  const match = /^Bearer ([A-Za-z0-9._~+/-]+=*)$/i.exec(header.trim());
  if (!match) return null;
  const token = match[1];
  return token.length >= 32 ? token : null;
}

/**
 * Compares SHA-256 digests without an early exit. Secrets are required to be
 * high-entropy random values; this is defense in depth, not password hashing.
 */
export async function secretMatches(
  supplied: string | null,
  expected: string | undefined,
): Promise<boolean> {
  if (!supplied || !expected || supplied.length < 32 || expected.length < 32) {
    return false;
  }

  const encoder = new TextEncoder();
  const [left, right] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(supplied)),
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
  ]);

  const a = new Uint8Array(left);
  const b = new Uint8Array(right);
  let difference = 0;
  for (let index = 0; index < a.length; index += 1) {
    difference |= a[index] ^ b[index];
  }
  return difference === 0;
}
