import { McpServer } from "@modelcontextprotocol/server";
import { createMcpHandler } from "agents/mcp/server";
import { z } from "zod";
import {
  getBearerToken,
  isDeviceId,
  secretMatches,
  type DeviceId,
  type ReadOnlyCommand,
} from "./security";

interface Env {
  DB: D1Database;
  MCP_BEARER_TOKEN: string;
  CHROMEBOOK_DEVICE_TOKEN: string;
  ANDROID_DEVICE_TOKEN: string;
}

interface JsonObject {
  [key: string]: unknown;
}

interface DeviceRow {
  device_id: DeviceId;
  project_name: string;
  godot_version: string;
  last_seen_ms: number;
}

interface CommandRow {
  id: string;
  status: "pending" | "dispatched" | "completed" | "expired" | "failed";
  result_json: string | null;
  error_code: string | null;
}

const MAX_BODY_BYTES = 8 * 1024;
const MAX_RESULT_BYTES = 8 * 1024;
const DEVICE_ONLINE_MS = 30_000;
const COMMAND_LIFETIME_MS = 12_000;
const MCP_COMMAND_WAIT_MS = 8_000;
const MCP_POLL_INTERVAL_MS = 400;
const ALLOWED_ORIGIN = "*";

function json(data: unknown, status = 200, origin = "*"): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
      "access-control-allow-origin": origin,
      "access-control-allow-methods": "GET, POST, OPTIONS",
      "access-control-allow-headers":
        "Authorization, Content-Type, Accept, Mcp-Session-Id, MCP-Protocol-Version",
      "access-control-expose-headers": "Mcp-Session-Id, MCP-Protocol-Version",
    },
  });
}

function corsOrigin(request: Request): string {
  // The endpoint uses Bearer authentication and does not use browser cookies.
  // CORS is not an authorization control.
  return request.headers.get("origin") ? ALLOWED_ORIGIN : ALLOWED_ORIGIN;
}

async function readJsonObject(request: Request): Promise<JsonObject | null> {
  const announcedLength = Number(request.headers.get("content-length") ?? 0);
  if (announcedLength > MAX_BODY_BYTES) return null;

  const raw = await request.text();
  if (new TextEncoder().encode(raw).byteLength > MAX_BODY_BYTES) return null;

  try {
    const value: unknown = JSON.parse(raw);
    if (typeof value !== "object" || value === null || Array.isArray(value)) {
      return null;
    }
    return value as JsonObject;
  } catch {
    return null;
  }
}

function deviceSecret(env: Env, deviceId: DeviceId): string {
  return deviceId === "chromebook"
    ? env.CHROMEBOOK_DEVICE_TOKEN
    : env.ANDROID_DEVICE_TOKEN;
}

async function authorizeDevice(
  request: Request,
  env: Env,
  deviceId: DeviceId,
): Promise<boolean> {
  const supplied = getBearerToken(request.headers.get("authorization"));
  return secretMatches(supplied, deviceSecret(env, deviceId));
}

async function authorizeMcp(request: Request, env: Env): Promise<boolean> {
  const supplied = getBearerToken(request.headers.get("authorization"));
  return secretMatches(supplied, env.MCP_BEARER_TOKEN);
}

function boundedText(value: unknown, fallback: string, maxLength: number): string {
  if (typeof value !== "string") return fallback;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed.slice(0, maxLength) : fallback;
}

async function handleDevicePoll(request: Request, env: Env): Promise<Response> {
  const body = await readJsonObject(request);
  if (!body || !isDeviceId(body.device_id)) {
    return json({ ok: false, error: "invalid_request" }, 400);
  }

  const deviceId = body.device_id;
  if (!(await authorizeDevice(request, env, deviceId))) {
    return json({ ok: false, error: "unauthorized" }, 401);
  }

  const now = Date.now();
  const projectName = boundedText(body.project_name, "Unknown Godot Project", 120);
  const godotVersion = boundedText(body.godot_version, "unknown", 60);

  await env.DB.prepare(
    `INSERT INTO devices (device_id, project_name, godot_version, last_seen_ms)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(device_id) DO UPDATE SET
       project_name = excluded.project_name,
       godot_version = excluded.godot_version,
       last_seen_ms = excluded.last_seen_ms`,
  )
    .bind(deviceId, projectName, godotVersion, now)
    .run();

  const command = await env.DB.prepare(
    `UPDATE commands
       SET status = 'dispatched', dispatched_at_ms = ?
     WHERE id = (
       SELECT id FROM commands
        WHERE device_id = ?
          AND status = 'pending'
          AND expires_at_ms > ?
        ORDER BY created_at_ms ASC
        LIMIT 1
     )
     RETURNING id, command_name`,
  )
    .bind(now, deviceId, now)
    .first<{ id: string; command_name: ReadOnlyCommand }>();

  return json({
    ok: true,
    server_time_ms: now,
    command: command
      ? {
          id: command.id,
          name: command.command_name,
          target_device_id: deviceId,
        }
      : null,
  });
}

async function handleDeviceResult(request: Request, env: Env): Promise<Response> {
  const body = await readJsonObject(request);
  if (!body || !isDeviceId(body.device_id)) {
    return json({ ok: false, error: "invalid_request" }, 400);
  }

  const deviceId = body.device_id;
  if (!(await authorizeDevice(request, env, deviceId))) {
    return json({ ok: false, error: "unauthorized" }, 401);
  }

  const commandId = typeof body.id === "string" ? body.id : "";
  if (
    commandId.length < 16 ||
    commandId.length > 80 ||
    typeof body.ok !== "boolean"
  ) {
    return json({ ok: false, error: "invalid_result" }, 400);
  }

  const data =
    typeof body.data === "object" && body.data !== null && !Array.isArray(body.data)
      ? body.data
      : {};
  const resultJson = JSON.stringify({ ok: body.ok, data });
  if (new TextEncoder().encode(resultJson).byteLength > MAX_RESULT_BYTES) {
    return json({ ok: false, error: "result_too_large" }, 413);
  }

  const errorCode =
    typeof body.error === "string" ? body.error.slice(0, 80) : null;
  const now = Date.now();
  const update = await env.DB.prepare(
    `UPDATE commands
        SET status = ?, result_json = ?, error_code = ?, completed_at_ms = ?
      WHERE id = ?
        AND device_id = ?
        AND status = 'dispatched'
        AND expires_at_ms > ?`,
  )
    .bind(
      body.ok ? "completed" : "failed",
      resultJson,
      errorCode,
      now,
      commandId,
      deviceId,
      now,
    )
    .run();

  if ((update.meta.changes ?? 0) !== 1) {
    return json({ ok: false, error: "command_not_found_or_expired" }, 409);
  }

  return json({ ok: true });
}

function toolText(value: unknown, isError = false) {
  return {
    content: [{ type: "text" as const, text: JSON.stringify(value, null, 2) }],
    isError,
  };
}

async function listDevices(env: Env) {
  const now = Date.now();
  const response = await env.DB.prepare(
    `SELECT device_id, project_name, godot_version, last_seen_ms
       FROM devices
      ORDER BY device_id ASC`,
  ).all<DeviceRow>();

  return (response.results ?? []).map((device) => ({
    device_id: device.device_id,
    project_name: device.project_name,
    godot_version: device.godot_version,
    last_seen_ms: device.last_seen_ms,
    online: now - device.last_seen_ms <= DEVICE_ONLINE_MS,
  }));
}

async function dispatchReadOnlyCommand(
  env: Env,
  deviceId: DeviceId,
  commandName: ReadOnlyCommand,
): Promise<JsonObject> {
  const now = Date.now();
  const device = await env.DB.prepare(
    "SELECT last_seen_ms FROM devices WHERE device_id = ?",
  )
    .bind(deviceId)
    .first<{ last_seen_ms: number }>();

  if (!device || now - device.last_seen_ms > DEVICE_ONLINE_MS) {
    return {
      ok: false,
      device_id: deviceId,
      error: "device_offline",
      detail: "Open the Godot editor and connect its GPT Bridge panel.",
    };
  }

  const pending = await env.DB.prepare(
    `SELECT COUNT(*) AS count FROM commands
      WHERE device_id = ?
        AND status IN ('pending', 'dispatched')
        AND expires_at_ms > ?`,
  )
    .bind(deviceId, now)
    .first<{ count: number }>();

  if ((pending?.count ?? 0) >= 3) {
    return {
      ok: false,
      device_id: deviceId,
      error: "device_queue_full",
      detail: "This device already has three pending or dispatched commands.",
    };
  }

  const commandId = crypto.randomUUID();
  await env.DB.prepare(
    `INSERT INTO commands
       (id, device_id, command_name, status, created_at_ms, expires_at_ms)
     VALUES (?, ?, ?, 'pending', ?, ?)`,
  )
    .bind(commandId, deviceId, commandName, now, now + COMMAND_LIFETIME_MS)
    .run();

  const attempts = Math.ceil(MCP_COMMAND_WAIT_MS / MCP_POLL_INTERVAL_MS);
  for (let attempt = 0; attempt < attempts; attempt += 1) {
    await new Promise<void>((resolve) =>
      setTimeout(resolve, MCP_POLL_INTERVAL_MS),
    );

    const command = await env.DB.prepare(
      "SELECT id, status, result_json, error_code FROM commands WHERE id = ?",
    )
      .bind(commandId)
      .first<CommandRow>();

    if (!command) {
      return { ok: false, device_id: deviceId, error: "command_lost" };
    }

    if (command.status === "completed" && command.result_json) {
      try {
        const parsed: unknown = JSON.parse(command.result_json);
        if (typeof parsed === "object" && parsed !== null) {
          const deviceResult = parsed as { ok?: unknown; data?: unknown; error?: unknown };
          if (deviceResult.ok !== true) {
            return {
              ok: false,
              device_id: deviceId,
              command: commandName,
              error:
                typeof deviceResult.error === "string"
                  ? deviceResult.error
                  : "device_command_failed",
            };
          }
          return {
            ok: true,
            device_id: deviceId,
            command: commandName,
            result: deviceResult.data ?? {},
          };
        }
      } catch {
        return {
          ok: false,
          device_id: deviceId,
          error: "invalid_device_result",
        };
      }
    }

    if (command.status === "failed") {
      return {
        ok: false,
        device_id: deviceId,
        error: command.error_code ?? "device_command_failed",
      };
    }

    if (command.status === "expired") {
      return { ok: false, device_id: deviceId, error: "command_expired" };
    }
  }

  await env.DB.prepare(
    `UPDATE commands
        SET status = 'expired', error_code = 'device_timeout'
      WHERE id = ? AND status IN ('pending', 'dispatched')`,
  )
    .bind(commandId)
    .run();

  return {
    ok: false,
    device_id: deviceId,
    error: "device_timeout",
    detail: "No device response arrived before the command timeout.",
  };
}

function createBridgeMcpServer(env: Env): McpServer {
  const server = new McpServer({
    name: "Formula GT Godot Bridge",
    version: "0.2.0",
  });

  server.registerTool(
    "list_godot_devices",
    {
      description:
        "List Chromebook and Android Godot editor connections and their last-seen status. Read-only.",
      inputSchema: z.object({}),
    },
    async () => {
      try {
        return toolText({ devices: await listDevices(env) });
      } catch {
        return toolText({ ok: false, error: "database_unavailable" }, true);
      }
    },
  );

  server.registerTool(
    "godot_ping",
    {
      description:
        "Send a harmless connectivity ping to one selected Godot editor. Read-only.",
      inputSchema: { device_id: z.enum(["chromebook", "android"]) },
    },
    async ({ device_id }) => {
      try {
        const result = await dispatchReadOnlyCommand(env, device_id, "ping");
        return toolText(result, result.ok !== true);
      } catch {
        return toolText({ ok: false, error: "bridge_request_failed" }, true);
      }
    },
  );

  server.registerTool(
    "godot_get_project_info",
    {
      description:
        "Read the project name, main scene, Godot version, and selected editor device. Does not modify the project.",
      inputSchema: { device_id: z.enum(["chromebook", "android"]) },
    },
    async ({ device_id }) => {
      try {
        const result = await dispatchReadOnlyCommand(
          env,
          device_id,
          "get_project_info",
        );
        return toolText(result, result.ok !== true);
      } catch {
        return toolText({ ok: false, error: "bridge_request_failed" }, true);
      }
    },
  );

  server.registerTool(
    "godot_get_active_scene",
    {
      description:
        "Read the currently edited scene path and root node name from one selected Godot editor. Read-only.",
      inputSchema: { device_id: z.enum(["chromebook", "android"]) },
    },
    async ({ device_id }) => {
      try {
        const result = await dispatchReadOnlyCommand(
          env,
          device_id,
          "get_active_scene",
        );
        return toolText(result, result.ok !== true);
      } catch {
        return toolText({ ok: false, error: "bridge_request_failed" }, true);
      }
    },
  );

  return server;
}

export default {
  async fetch(
    request: Request,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<Response> {
    const url = new URL(request.url);
    const origin = corsOrigin(request);

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "access-control-allow-origin": origin,
          "access-control-allow-methods": "GET, POST, OPTIONS",
          "access-control-allow-headers":
            "Authorization, Content-Type, Accept, Mcp-Session-Id, MCP-Protocol-Version",
          "access-control-max-age": "86400",
          "cache-control": "no-store",
        },
      });
    }

    if (url.pathname === "/health" && request.method === "GET") {
      return json(
        { ok: true, service: "formula-gt-godot-bridge", version: "0.2.0" },
        200,
        origin,
      );
    }

    if (url.pathname === "/device/poll" && request.method === "POST") {
      try {
        const response = await handleDevicePoll(request, env);
        return new Response(response.body, {
          status: response.status,
          headers: { ...Object.fromEntries(response.headers), "access-control-allow-origin": origin },
        });
      } catch {
        return json({ ok: false, error: "device_poll_failed" }, 500, origin);
      }
    }

    if (url.pathname === "/device/result" && request.method === "POST") {
      try {
        const response = await handleDeviceResult(request, env);
        return new Response(response.body, {
          status: response.status,
          headers: { ...Object.fromEntries(response.headers), "access-control-allow-origin": origin },
        });
      } catch {
        return json({ ok: false, error: "device_result_failed" }, 500, origin);
      }
    }

    if (url.pathname === "/mcp") {
      if (!(await authorizeMcp(request, env))) {
        return json({ error: "unauthorized" }, 401, origin);
      }

      const handler = createMcpHandler(() => createBridgeMcpServer(env));
      const response = await handler(request, env, ctx);
      const headers = new Headers(response.headers);
      headers.set("access-control-allow-origin", origin);
      headers.set("cache-control", "no-store");
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers,
      });
    }

    return json({ ok: false, error: "not_found" }, 404, origin);
  },

  async scheduled(
    _controller: ScheduledController,
    env: Env,
    _ctx: ExecutionContext,
  ): Promise<void> {
    const cutoff = Date.now() - 24 * 60 * 60 * 1000;
    await env.DB.prepare(
      "DELETE FROM commands WHERE created_at_ms < ? OR expires_at_ms < ?",
    )
      .bind(cutoff, Date.now() - COMMAND_LIFETIME_MS)
      .run();

    await env.DB.prepare("DELETE FROM devices WHERE last_seen_ms < ?")
      .bind(Date.now() - 7 * 24 * 60 * 60 * 1000)
      .run();
  },
} satisfies ExportedHandler<Env>;
