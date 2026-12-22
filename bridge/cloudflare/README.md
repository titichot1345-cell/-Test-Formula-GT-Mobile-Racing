# Formula GT — Cloudflare relay and MCP server

This folder contains the remote relay and MCP server for the Godot EditorPlugin in addons/gpt_bridge/.

## Architecture

ChatGPT-compatible MCP client -> HTTPS /mcp -> Cloudflare Worker -> D1 command queue.
Both Chromebook Godot and Android Godot Editor poll the same Worker over HTTPS. Each device has a separate token; MCP uses a third token.

This implementation uses HTTPS polling and D1 rather than a persistent WebSocket. It does not require Durable Objects.

## Safety scope

Only four read-only MCP tools are exposed: list Godot devices, ping a device, read project information, and read the active scene. There is no remote shell, arbitrary GDScript execution, file writing/deletion, project mutation, editor automation, or export command.

## Free-tier sizing

Cloudflare Workers Free currently includes 100,000 requests/day. D1 Free includes 5 million rows read/day and 100,000 rows written/day. Two devices polling every five seconds generate about 34,560 Worker poll requests/day combined (2 x 12 polls/minute x 1,440 minutes). This leaves room for MCP calls, but actual usage must be monitored and quotas may change. Do not accept an automatic paid upgrade.

References: https://developers.cloudflare.com/workers/platform/limits/ and https://developers.cloudflare.com/d1/platform/pricing/

## Requirements

- Node.js 22.13 or later.
- A Cloudflare account on the Workers Free plan.
- Wrangler CLI, installed from this directory with npm.
- A D1 database.
- Godot 4.8 on each device.
- The feat/gpt-godot-bridge branch or a later merged revision.

Cloudflare account creation and deployment remain user-controlled steps. No credentials are included in this repository.

## Local development

Run these commands from this directory:

    npm install
    npm run db:create

Wrangler prints a D1 database ID. Replace the all-zero placeholder in wrangler.jsonc with that exact ID, then apply the local migration:

    npm run db:migrate:local

Create a local .dev.vars file from .dev.vars.example and provide three different random secrets of at least 32 characters:

- MCP_BEARER_TOKEN
- CHROMEBOOK_DEVICE_TOKEN
- ANDROID_DEVICE_TOKEN

Never paste secrets into chat, GitHub issues, Pull Requests, screenshots, or source files. Never commit .dev.vars.

Start the local Worker with:

    npm run dev

The health endpoint is http://localhost:8787/health. For local Godot testing, use http://localhost:8787 as the relay URL. The Godot plugin permits plain HTTP only for localhost; remote connections must use HTTPS.

## Deploy on the Cloudflare Free plan

1. Run npm install.
2. Run npm run db:create and copy the returned database ID into wrangler.jsonc.
3. Run npm run db:migrate:remote.
4. Set each secret separately; Wrangler prompts for the secret value:

       npx wrangler secret put MCP_BEARER_TOKEN
       npx wrangler secret put CHROMEBOOK_DEVICE_TOKEN
       npx wrangler secret put ANDROID_DEVICE_TOKEN

5. Deploy with npm run deploy.
6. Save the resulting Worker HTTPS origin, for example https://formula-gt-godot-bridge.<account>.workers.dev.
7. Check /health and keep usage within Free-plan quotas.

## Godot setup on both devices

1. Open the project in Godot 4.8.
2. Open Project -> Project Settings -> Plugins.
3. Enable GPT Godot Bridge.
4. Open the GPT Bridge bottom panel.
5. Paste the Worker HTTPS origin.
6. Select the matching device ID: chromebook or android.
7. Paste that device's own token. Tokens are kept in memory and are not saved in Godot's config file.
8. Press Connect. The status should become Connected — waiting for commands.

The editor sends one authenticated HTTPS poll every five seconds. A device is online when its last poll is no more than 30 seconds old.

## MCP endpoint and tools

Endpoint: https://<your-worker-hostname>/mcp

Authentication: HTTP Bearer using MCP_BEARER_TOKEN.

| Tool | Input | Action |
| --- | --- | --- |
| list_godot_devices | none | Lists device IDs, project/version metadata, and online status. |
| godot_ping | device_id | Sends a harmless connectivity check. |
| godot_get_project_info | device_id | Reads project title, main scene, and Godot version. |
| godot_get_active_scene | device_id | Reads active scene path and root node name. |

Each command targets exactly one device. The server waits up to eight seconds for the selected Godot editor to respond.

Use MCP Inspector to test the endpoint before connecting another host: npx @modelcontextprotocol/inspector@latest. Configure the endpoint URL and Bearer token in the Inspector. Never publish the token.

## ChatGPT availability note

OpenAI's current Help Center states that custom MCP server connections in ChatGPT are available to Business and Enterprise/Edu workspaces on ChatGPT web. A ChatGPT Free account cannot add this custom MCP server directly at present. The server can still be tested with MCP Inspector or used by another MCP-compatible client. Do not purchase or upgrade a plan for this project without explicit approval.

Reference: https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt

## Security model

- Separate high-entropy Bearer tokens for MCP, Chromebook, and Android.
- Remote traffic must use HTTPS; plain HTTP is allowed only for localhost development.
- Device ID is restricted to chromebook or android.
- Commands are allow-listed in both the Worker and Godot plugin.
- Request/response sizes are limited and commands expire.
- No remote shell, arbitrary script execution, project writes, file deletion, or editor automation.
- Tokens are not committed to GitHub or saved in the Godot settings file.
- Authentication tokens are not written to logs.

If a device token may have been exposed, rotate the matching Cloudflare secret and update that device's Godot panel.

## Tests

    npm test
    npm run typecheck

These cover the pure security helper and TypeScript compilation. They do not replace end-to-end tests with a real Cloudflare account, D1 database, Chromebook, and Android device.

## Known limitations

- Five-second polling adds command latency and uses Worker request quota while an editor remains connected.
- MCP commands time out after eight seconds if the selected editor does not answer.
- No write operations are implemented.
- No deployment has been made by this repository change. Cloudflare account setup, D1 creation, secrets, and deployment must be completed by the account owner.
- ChatGPT Free cannot currently add custom MCP servers directly; see the availability note above.