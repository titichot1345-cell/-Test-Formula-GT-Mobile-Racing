# Formula GT — Cloudflare relay and MCP server

This directory contains the relay and MCP server for the Godot EditorPlugin in `addons/gpt_bridge/`.

## Architecture

ChatGPT-compatible MCP client -> HTTPS `/mcp` -> Cloudflare Worker -> D1 command queue.

Chromebook Godot Editor and Android Godot Editor each poll the Worker over HTTPS every five seconds. D1 stores device presence and pending commands. Each device uses a separate token; MCP uses a third token.

This design uses HTTPS polling and D1, not a persistent WebSocket or Durable Object.

## Read-only scope

Only these MCP tools are exposed: `list_godot_devices`, `godot_ping`, `godot_get_project_info`, and `godot_get_active_scene`. They only read connection state and editor metadata. There is no remote shell, arbitrary GDScript execution, file write/delete, project mutation, game control, editor automation, or export command.

## Free plan estimate

Cloudflare Workers Free currently allows 100,000 requests/day. D1 Free currently allows 5 million rows read/day and 100,000 rows written/day. Two editors polling every five seconds make approximately 34,560 Worker poll requests/day combined (2 devices × 12 polls/minute × 1,440 minutes). The polling upsert also writes one device row per successful poll, so this design uses a meaningful part of the D1 write allowance. Monitor actual usage and disconnect editors when not needed. Do not accept an automatic upgrade.

Official references:
- https://developers.cloudflare.com/workers/platform/limits/
- https://developers.cloudflare.com/d1/platform/pricing/
- https://developers.cloudflare.com/agents/model-context-protocol/apis/handler-api/

Quota numbers and service terms can change; check the official pages before deploying.

## Requirements

- Node.js 22.13 or newer.
- A Cloudflare account on the Workers Free plan.
- Wrangler CLI via the npm package in this directory.
- One D1 database.
- Godot 4.8 editor on both devices.
- The `feat/gpt-godot-bridge-http-d1` branch or a later merged revision.

## Local development

Run from this directory:

```bash
npm install
npm run db:create
```

Wrangler returns a D1 database ID. Replace the all-zero placeholder in `wrangler.jsonc` with that exact ID. Apply the local migration:

```bash
npm run db:migrate:local
```

Create `.dev.vars` by copying `.dev.vars.example`. Set three different random hexadecimal secrets of at least 64 characters:

- `MCP_BEARER_TOKEN`
- `CHROMEBOOK_DEVICE_TOKEN`
- `ANDROID_DEVICE_TOKEN`

Use a local password manager or secure terminal input to generate and store the secrets. Never paste them into ChatGPT, GitHub, issues, Pull Requests, screenshots, or source files. Never commit `.dev.vars`.

Start the local Worker:

```bash
npm run dev
```

The health URL is `http://localhost:8787/health`. For local testing only, enter `http://localhost:8787` into the Godot plugin. Plain HTTP is accepted only for localhost; remote connections must use HTTPS.

## Deploy to Cloudflare Free

1. Run `npm install`.
2. Run `npm run db:create` and copy the returned database ID to `wrangler.jsonc`.
3. Run `npm run db:migrate:remote`.
4. Add three separate Worker secrets. Wrangler prompts for each secret value:

```bash
npx wrangler secret put MCP_BEARER_TOKEN
npx wrangler secret put CHROMEBOOK_DEVICE_TOKEN
npx wrangler secret put ANDROID_DEVICE_TOKEN
```

5. Deploy with `npm run deploy`.
6. Save the Worker HTTPS origin, for example `https://formula-gt-godot-bridge.<account>.workers.dev`.
7. Open `/health`; it should return JSON with `ok: true`.
8. Check Cloudflare usage before leaving either editor connected for long periods.

No Cloudflare account, database, secrets, or deployment are created by this repository code. The account owner must perform these setup steps.

## Godot setup — Chromebook and Android

Repeat these steps independently on both devices:

1. Pull the `feat/gpt-godot-bridge-http-d1` branch (or later merged revision) and open the project in Godot 4.8.
2. Open **Project → Project Settings → Plugins**.
3. Enable **GPT Godot Bridge**.
4. Open the **GPT Bridge** bottom panel.
5. Enter the Cloudflare Worker HTTPS origin.
6. Select `chromebook` on the Chromebook, or `android` on the Infinix device.
7. Paste that device's own token. The plugin holds the token in memory and does not save it to the Godot settings file.
8. Press **Connect**. The expected status is **Connected — waiting for commands**.

The editor polls every five seconds. A device is considered online if its last poll was received in the previous 30 seconds. Keep the Android editor foregrounded during initial testing; background network behavior may vary by Android and device power settings.

## MCP endpoint

After deployment, the endpoint is:

```text
https://<your-worker-hostname>/mcp
```

Configure HTTP Bearer authentication with `MCP_BEARER_TOKEN`.

Tools:

| MCP tool | Input | Function |
| --- | --- | --- |
| `list_godot_devices` | none | Lists device IDs, project/version metadata, online state. |
| `godot_ping` | `device_id` | Read-only connectivity check. |
| `godot_get_project_info` | `device_id` | Reads project title, main scene, Godot version. |
| `godot_get_active_scene` | `device_id` | Reads the edited scene path and root node name. |

Each command targets exactly one device. The MCP tool waits up to eight seconds for the selected editor's response. If the device is offline or the response is late, it returns a timeout.

Before connecting any host, test the endpoint with MCP Inspector:

```bash
npx @modelcontextprotocol/inspector@latest
```

Set the Worker MCP URL and Bearer token in the Inspector's connection/authentication settings. Never publish the token.

## ChatGPT compatibility

OpenAI's current Help Center says custom MCP server connections are available to ChatGPT Business and Enterprise/Edu workspaces on ChatGPT web. ChatGPT Free cannot currently add this custom MCP server directly. The endpoint can still be tested with MCP Inspector or used by another MCP-compatible client. Do not purchase or upgrade a plan for this project without explicit approval.

Reference: https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt

## Security model

- Three separate high-entropy tokens: MCP, Chromebook, Android.
- Remote traffic must use HTTPS; plain HTTP is accepted only for localhost testing.
- The relay accepts only device IDs `chromebook` and `android`.
- The Worker and Godot client enforce the same read-only command allow-list.
- Request bodies and results have size limits. Commands expire and old D1 rows are cleaned hourly.
- No shell, arbitrary code execution, file write/delete, project setting mutation, editor automation, game control, or export.
- The Godot plugin saves only relay URL and device ID; it does not save device tokens.
- Do not put secrets in GitHub, source code, screenshots, logs, or ChatGPT messages.

If a token may have been exposed, rotate the matching Cloudflare Worker secret and replace it in that device's Godot panel.

## Tests

From this directory:

```bash
npm test
npm run typecheck
```

These checks cover the security helper and TypeScript compilation. They do not replace end-to-end tests with a real D1 database, Worker deployment, Chromebook, and Android editor.

## Known limitations

- Polling uses Worker requests and D1 writes while an editor remains connected.
- Commands can take several seconds to reach the selected editor.
- Android background restrictions may delay polling when the editor is not in the foreground.
- No write operations are implemented.
- No Cloudflare resources or deployed service are included in this commit.
- ChatGPT Free cannot currently add custom MCP servers directly.
