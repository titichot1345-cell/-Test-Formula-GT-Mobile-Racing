# DIAO AI Bridge v1

DIAO AI Bridge relays structured ChatGPT tasks from GitHub Issues to the Godot 4 editor on the Android device.

## Fully automated task path (after one-time setup)

1. The user describes a development task in ChatGPT.
2. ChatGPT updates project files on the dedicated private branch and creates a structured `[DIAO]` GitHub Issue.
3. The Termux agent polls the private repository and accepts only issues authored by the repository owner account.
4. The Godot EditorPlugin polls the local Termux endpoint.
5. The plugin automatically dispatches only the fixed allowlisted action. No per-task tap in Godot is required.
6. Termux posts the result as an issue comment and closes the issue.

Automate's role is to start/keep the local Termux agent and launch the Godot editor after initial setup. The bridge agent handles the authenticated GitHub queue; the Godot plugin executes the approved fixed action set.

## Components

- ChatGPT GitHub connection: writes code and creates task issues.
- GitHub private repository: task queue and source of truth.
- Automate: starts the Termux agent and opens Godot.
- Termux: authenticated GitHub polling and guarded local Git sync.
- Godot EditorPlugin: local command receiver and editor controller.

## Local endpoint and pairing

The Termux agent binds only to `127.0.0.1:8765`. A random pairing token is generated on the phone and stored outside the repository. The token is entered once in the Godot dock and is never committed or sent to ChatGPT.

## Supported actions

- `ping`: verify the bridge.
- `editor_status`: return Godot version, project name, main scene and play state.
- `refresh_filesystem`: ask the Godot editor to scan project files.
- `run_main_scene`: run the configured main scene.
- `stop_running_scene`: stop the currently running scene.
- `sync_project`: run a guarded `git pull --ff-only` and scan files in Godot.
- `sync_and_run`: guarded fast-forward sync, scan files, then run the main scene.

No command accepts arbitrary shell text, arbitrary GDScript, arbitrary file paths, or custom executable names.

## Command issue format

The issue title must begin with `[DIAO]`. The complete issue body must be a JSON object, for example:

```json
{
  "protocol": "diao.bridge.v1",
  "request_id": "diao-test-001",
  "action": "editor_status",
  "params": {}
}
```

The Termux agent rejects issues that were not authored by `titichot1345-cell`, have an unknown protocol, or request an action outside the allowlist.

## Git synchronization guardrails

For `sync_project` and `sync_and_run`, Termux verifies:

- The selected folder contains `project.godot`.
- The current branch exactly matches `diao-ai-bridge-v1`.
- The `origin` remote matches this private repository.
- The local working tree is clean.
- Git can perform `pull --ff-only`.

The agent never runs `reset --hard`, force-push, shell commands from an issue, or commands embedded in project files as Termux shell commands. If local changes exist, synchronization is canceled to protect them.

Note: Godot will still execute the project's own scripts when a scene is run. Only use the private branch and trusted project changes.

## Local-only secrets

- Termux pairing token: `~/.config/diao-bridge/token`.
- Godot plugin settings: `user://diao_bridge.cfg`.
- GitHub authentication: stays inside Termux's `gh` credential store.

Never commit, paste into ChatGPT, or share these secrets.

## Android limitations

- The phone must be powered on and connected to the internet.
- Automate must be allowed to run its Flow in the background; Android battery management may still stop background work.
- Termux must remain able to run the agent.
- Godot Editor must be open with this project loaded for the EditorPlugin to receive commands.
- The Android editor may pause or be suspended when not in the foreground. Fully unattended editor execution therefore requires on-device testing and cannot be guaranteed by configuration alone.

## Verification status

Source files are committed to the private `diao-ai-bridge-v1` branch. They have not yet been installed or runtime-tested on the Infinix phone. Complete setup and validate the harmless `ping` action before using sync-and-run.
