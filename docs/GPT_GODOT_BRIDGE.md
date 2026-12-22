# GPT ↔ Godot Bridge (experimental)

## Status

This branch contains an opt-in, read-only Godot EditorPlugin and a Cloudflare Worker + D1 relay/MCP server. It does not install itself automatically and does not modify the game's vehicle, physics, track, race, or Spa installer systems.

The relay and MCP source code are in bridge/cloudflare/. No Cloudflare deployment, D1 database, or secret has been created by this repository change. End-to-end connectivity is not yet verified.

## Architecture

ChatGPT-compatible MCP client -> HTTPS /mcp -> Cloudflare Worker -> D1 command queue.

Chromebook Godot and Android Godot Editor each poll the Worker over HTTPS every five seconds. D1 holds the device presence and pending command queue. The server routes each command to one selected device.

This HTTP-polling design avoids a continuously running server and avoids Durable Objects. See bridge/cloudflare/README.md for full deployment instructions and current Free-plan quota estimates.

## Read-only command allow-list

| MCP tool | Godot-side command | Result |
| --- | --- | --- |
| list_godot_devices | database query | Device IDs, project/version metadata, last-seen time, online status. |
| godot_ping | ping | Confirms the editor is connected. |
| godot_get_project_info | get_project_info | Reads project title, main scene, Godot version, and device ID. |
| godot_get_active_scene | get_active_scene | Reads the edited scene path and root node name. |

No remote shell, arbitrary GDScript execution, project setting changes, editor clicks, export, game control, file writes, or file deletion are implemented. Unknown commands are rejected in the Godot client. Do not add an unrestricted execute-code or shell command.

## Local setup

1. Use the feat/gpt-godot-bridge branch with Godot 4.8.
2. Open Project -> Project Settings -> Plugins.
3. Enable GPT Godot Bridge.
4. Open the GPT Bridge bottom panel.
5. Enter the Cloudflare Worker HTTPS origin, such as https://your-worker.workers.dev.
6. Select chromebook or android for the current editor.
7. Paste the separate token configured for that device and press Connect.

The token is held in memory by the plugin and is not saved in the Godot user config. The URL and device ID are saved locally. Plain HTTP is accepted only for localhost development; remote endpoints must use HTTPS.

## Cloudflare setup

Follow bridge/cloudflare/README.md. In brief: create a D1 database, replace the placeholder database ID in wrangler.jsonc, apply the remote migration, configure three separate Worker secrets (MCP_BEARER_TOKEN, CHROMEBOOK_DEVICE_TOKEN, ANDROID_DEVICE_TOKEN), then deploy with Wrangler.

Do not commit secret values, paste them into chat, or publish them in issues, screenshots, or Pull Requests. Do not accept a paid-plan upgrade automatically.

## MCP endpoint

After deployment, the endpoint is https://<worker-hostname>/mcp. Configure HTTP Bearer authentication using MCP_BEARER_TOKEN.

Each tool command is addressed to exactly one selected device. The Worker waits up to eight seconds for the selected editor to return the result. A device is online when its last poll was received within 30 seconds.

## ChatGPT plan compatibility

OpenAI's current Help Center says custom MCP server connections in ChatGPT are available to Business and Enterprise/Edu workspaces on ChatGPT web. A ChatGPT Free account cannot currently add this custom MCP server directly. The MCP endpoint can still be tested using MCP Inspector or another MCP-compatible client.

Reference: https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt

## Validation checklist

- [ ] Install dependencies and run npm test in bridge/cloudflare/.
- [ ] Run npm run typecheck in bridge/cloudflare/.
- [ ] Run the Worker locally and verify /health.
- [ ] Test device token rejection and successful polling.
- [ ] Test all four MCP tools with MCP Inspector.
- [ ] Import the project in Godot 4.8 and confirm no GDScript parse errors.
- [ ] Enable and disable the plugin repeatedly; confirm clean panel removal.
- [ ] Connect Chromebook and verify selected-device routing.
- [ ] Connect Infinix GT 20 Pro Android Editor and test pause/resume.
- [ ] Confirm no token appears in logs or repository files.

Until these checks pass, label this bridge experimental / not validated.
