# GPT ↔ Godot Bridge (experimental client scaffold)

## Status

This branch adds an **opt-in, read-only Godot EditorPlugin client**. It does not install itself automatically and does not change the existing game, Spa installer, physics, vehicle, race, or export systems.

The relay server and the ChatGPT/MCP side are **not included** in this change. Therefore, merging this branch alone does not establish an end-to-end GPT connection. It provides the Godot-side client and a documented protocol for the next integration stage.

## Intended topology

```text
ChatGPT tool / approved MCP connector
                |
        authenticated relay
          (WSS + TLS)
             /   \
            /     \
 Chromebook Godot  Android Godot Editor
   device_id=      device_id=
   chromebook      android
```

Use one GitHub repository as the source of truth, but keep a separate local checkout/project copy on each device. Do not edit the same checkout from two devices simultaneously. Pull the latest branch before switching devices and push changes through a feature branch and Pull Request.

## What this plugin currently allows

After a relay authenticates the client, the plugin accepts only these read-only commands:

| Command | Result |
| --- | --- |
| `ping` | Confirms the client is connected and returns its device ID. |
| `get_project_info` | Returns project title, main scene, Godot version, and device ID. |
| `get_active_scene` | Returns the currently edited scene path and root name. |

It does **not** support remote shell commands, arbitrary GDScript execution, file writes/deletes, project setting changes, editor clicks, export, or game-control actions. Unknown commands are rejected. The client enforces a small packet-size limit and a per-minute command limit.

Future write operations must be added as individual allow-listed actions, with a visible confirmation step in the editor and audit logging. Do not add an unrestricted `execute_code` or shell command.

## Relay protocol, version 1

The Godot client connects to a relay using WebSocket. The server must provide a valid TLS certificate and use `wss://` for any remote or LAN connection. Plain `ws://` is accepted only for loopback development (`localhost` / `127.0.0.1`).

1. On socket open, the client sends:

```json
{
  "type": "hello",
  "protocol_version": 1,
  "device_id": "chromebook",
  "project_name": "Formula Racing Mobile",
  "pairing_token": "<device-specific secret>"
}
```

2. The relay responds with `{"type":"auth_ok"}` or `{"type":"auth_error"}`. It must validate the pairing token, avoid logging it, and bind the authenticated socket to the declared device ID.

3. The relay may send an allow-listed command:

```json
{"type":"command","id":"unique-request-id","target_device_id":"chromebook","name":"get_project_info"}
```

4. Set `target_device_id` to `chromebook`, `android`, or `both`. The client rejects commands not addressed to its selected device. The relay should route requests to one device by default and only broadcast when `both` is explicitly requested.\n\nThe client returns:

```json
{
  "type": "result",
  "id": "unique-request-id",
  "device_id": "chromebook",
  "ok": true,
  "data": {
    "project_name": "Formula Racing Mobile",
    "main_scene": "res://scenes/main.tscn",
    "godot_version": "4.8.stable.official",
    "device_id": "chromebook"
  },
  "error": ""
}
```

The sample values above illustrate the shape only. The actual response is read from the running editor.

The relay must reject unknown message types, authenticate each client, enforce request expiry and rate limits, isolate device queues, and never broadcast commands to both devices unless the requester explicitly targets both.

## Install on Chromebook

1. Bring the project to the `feat/gpt-godot-bridge` branch (or the merged commit) and open the project with the matching Godot 4.8 editor.
2. Open **Project → Project Settings → Plugins**.
3. Enable **GPT Godot Bridge**.
4. Open the **GPT Bridge** bottom panel.
5. Enter the approved relay's `wss://` URL, this device's pairing token, and select `chromebook`.
6. Press **Connect**. A successful end-to-end test requires the relay server to be deployed and running.

If a Chromebook is school-managed, Linux development environment availability may be restricted by the administrator. The editor plugin itself does not require Crostini; a local relay process hosted on Chromebook would.

## Install on Infinix GT 20 Pro

1. Import the same project revision into Godot Android Editor.
2. Enable **GPT Godot Bridge** from Project Settings → Plugins.
3. Open the **GPT Bridge** panel.
4. Enter the approved relay's `wss://` URL and the Android device's own pairing token.
5. Select `android` and press **Connect**.

Godot's Android editor is still described as early access in the official documentation. Test plugin UI layout, network permission, editor lifecycle/resume, and memory use on the actual device before relying on it. Do not assume that a successful Chromebook test proves Android compatibility.

## Local settings and secret handling

- Endpoint, pairing token, and device ID are stored in `user://gpt_godot_bridge.cfg`, outside the Git repository.
- Use separate, revocable pairing tokens per device.
- Do not paste pairing tokens into issues, Pull Requests, README files, screenshots, or source code.
- Do not use a public unauthenticated relay.
- Do not disable TLS certificate verification.
- Disconnect the plugin when it is not being used.

## Validation still required

- [ ] Import the branch using Godot 4.8 and confirm there are no GDScript parse errors.
- [ ] Enable and disable the plugin repeatedly; confirm the bottom-panel control is removed cleanly.
- [ ] Verify WSS connection and authentication against the separately deployed relay.
- [ ] Verify all three permitted commands and unknown-command rejection.
- [ ] Verify invalid token, expired request, oversized packet, and rate-limit behavior.
- [ ] Repeat on the Chromebook editor.
- [ ] Repeat on Infinix GT 20 Pro Android Editor, including app pause/resume.
- [ ] Confirm the relay never logs or returns pairing tokens.

Until these checks pass, label the bridge **experimental / not validated**.
