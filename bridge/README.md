# DIAO AI Bridge v1

DIAO AI Bridge relays approved ChatGPT tasks from GitHub Issues to the Godot 4 editor on an Android device.

## Components

1. ChatGPT creates a structured GitHub Issue in this private repository.
2. The Termux agent polls open issues whose titles begin with `[DIAO]`.
3. The Godot EditorPlugin polls the Termux loopback endpoint.
4. The Godot dock displays the requested action. The device owner must press **Approve** or **Reject**.
5. Results are posted back as an issue comment and the issue is closed.

The local agent binds only to `127.0.0.1:8765`. The pairing token is generated on the device and stored outside the repository. Never commit or share it.

## Supported actions

- `ping`: verify the bridge.
- `editor_status`: return Godot version, project name, main scene and play state.
- `refresh_filesystem`: ask the Godot editor to scan project files.
- `run_main_scene`: ask Godot to run the configured main scene.
- `stop_running_scene`: stop the currently running scene.
- `sync_project`: after approval, perform a guarded `git pull --ff-only` and scan files in Godot.
- `sync_and_run`: after approval, perform a guarded fast-forward pull, scan files, then ask Godot to run the main scene.

No command accepts arbitrary shell text, arbitrary GDScript, file paths, or custom executable names.

## GitHub Issue command format

The issue title must begin with `[DIAO]`. The complete issue body must be a JSON object, for example:

```json
{
  "protocol": "diao.bridge.v1",
  "request_id": "diao-test-001",
  "action": "editor_status",
  "params": {}
}
```

## Guardrails for Git synchronization

For `sync_project` and `sync_and_run`, the Termux agent verifies all of the following before pulling:

- The selected folder contains `project.godot`.
- The current branch exactly matches the configured bridge branch.
- The `origin` remote matches this repository.
- The working tree is clean.
- Git can perform `pull --ff-only`.

The agent never runs `reset --hard`, force-push, shell commands from an issue, or commands embedded in project files. If local changes exist, synchronization is canceled to protect them.

## Local-only secrets

- Termux pairing token: `~/.config/diao-bridge/token`.
- Godot plugin settings: `user://diao_bridge.cfg`.

Neither file belongs in Git.

## Android notes

The Godot Android editor is documented as early access. EditorPlugin execution and loopback HTTP behavior must be tested on the target phone before treating the bridge as operational. The Godot editor must have access to the project folder, and Termux must have read/write access to the same Git clone.

## Current status

This is a starter bridge. It has not yet been run on the target Infinix device. Verify the local health check, then verify a harmless `ping` issue before allowing synchronization or game execution.
