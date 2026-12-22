import { describe, expect, it } from "vitest";
import {
  getBearerToken,
  isDeviceId,
  isReadOnlyCommand,
  secretMatches,
} from "../src/security";

describe("bridge security helpers", () => {
  it("accepts only the two configured device IDs", () => {
    expect(isDeviceId("chromebook")).toBe(true);
    expect(isDeviceId("android")).toBe(true);
    expect(isDeviceId("unknown")).toBe(false);
    expect(isDeviceId(null)).toBe(false);
  });

  it("accepts only the read-only command allow-list", () => {
    expect(isReadOnlyCommand("ping")).toBe(true);
    expect(isReadOnlyCommand("get_project_info")).toBe(true);
    expect(isReadOnlyCommand("get_active_scene")).toBe(true);
    expect(isReadOnlyCommand("execute_code")).toBe(false);
    expect(isReadOnlyCommand("write_file")).toBe(false);
  });

  it("requires a Bearer token with at least 32 characters", () => {
    expect(getBearerToken("Bearer " + "a".repeat(32))).toBe("a".repeat(32));
    expect(getBearerToken("Bearer short")).toBeNull();
    expect(getBearerToken("Basic " + "a".repeat(40))).toBeNull();
    expect(getBearerToken(null)).toBeNull();
  });

  it("compares configured high-entropy tokens", async () => {
    const token = "c".repeat(48);
    expect(await secretMatches(token, token)).toBe(true);
    expect(await secretMatches("d".repeat(48), token)).toBe(false);
    expect(await secretMatches(null, token)).toBe(false);
    expect(await secretMatches(token, undefined)).toBe(false);
  });
});
