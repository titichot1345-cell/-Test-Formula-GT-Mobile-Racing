# GPT ↔ Godot Bridge (experimental, read-only)

## Current design

This branch updates the opt-in Godot EditorPlugin to use authenticated HTTPS polling and adds a Cloudflare Worker + D1 relay with an MCP endpoint. The existing game systems, vehicles, physics, tracks, Spa asset installer, and race logic are not changed.

Topology:

ChatGPT-compatible MCP client -> Worker HTTPS `/mcp` -> D1 command queue -> authenticated polling from Chromebook Godot or Android Godot Editor.

The two editors are separate clients with IDs `chromebook` and `android`. Each has its own secret token. The MCP server has a third token.

## Allowed commands

| MCP tool | Godot action | Access |
| --- | --- | --- |
| `list_godot_devices` | D1 presence lookup | Read-only |
| `godot_ping` | `ping` | Read-only |
| `godot_get_project_info` | `get_project_info` | Read-only |
| `godot_get_active_scene` | `get_active_scene` | Read-only |

No shell commands, arbitrary GDScript execution, file writes/deletes, settings changes, editor clicks, game control, or export are implemented. Unknown commands are rejected by the Godot plugin.

## Setup

Read `bridge/cloudflare/README.md` for complete local testing and deployment instructions. It covers:

- Creating the Cloudflare D1 database and replacing the placeholder database ID.
- Adding separate MCP, Chromebook, and Android secrets without committing them.
- Deploying the Worker and applying the D1 migration.
- Connecting each Godot editor using the GPT Bridge bottom panel.
- Testing the MCP endpoint with MCP Inspector.

Remote endpoints must use HTTPS. Plain HTTP is accepted only for localhost development. The Godot plugin saves the relay URL and device ID but does not save its device token.

## Free-plan sizing

Two editors polling at five-second intervals create approximately 34,560 Worker requests per day and one device-heartbeat row write per poll. The current Cloudflare Free allowances are documented in the Cloudflare setup guide; monitor actual usage and disconnect editors when not needed. Do not approve any paid upgrade automatically.

## ChatGPT plan limitation

OpenAI's current Help Center says custom MCP server connections in ChatGPT are available to Business and Enterprise/Edu workspaces on ChatGPT web. ChatGPT Free cannot currently connect directly to this custom MCP server. The MCP service can still be tested with MCP Inspector or used by another MCP-compatible client.

Reference: https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt

## Validation required before use

- [ ] `npm install`, `npm test`, and `npm run typecheck` in `bridge/cloudflare/`.
- [ ] Local Worker `/health`, device authentication, polling, and result-posting tests.
- [ ] MCP Inspector tests for all four MCP tools.
- [ ] Godot 4.8 project import with no GDScript parse errors.
- [ ] Plugin enable/disable lifecycle checks.
- [ ] Chromebook editor connection and selected-device routing.
- [ ] Infinix GT 20 Pro Android editor connection, pause/resume, and network behavior.
- [ ] Cloudflare deployment and D1 migration under the account owner's control.

Until these checks pass, this bridge is experimental and not validated for routine use.
