# DIAO Bridge — Termux and Automate setup

These instructions target the Infinix GT 20 Pro. The goal is: after one-time setup, the user gives tasks in ChatGPT and Automate starts the local worker and Godot. Keep the project in a folder both Termux and Godot can access.

## 1. Install free tools

Install Termux from a compatible F-Droid/GitHub release source and install Automate. Start Termux once so its bootstrap setup completes.

In Termux:

```sh
pkg update
pkg install python git gh
termux-setup-storage
```

Grant the storage permission when Android prompts you.

## 2. Authenticate GitHub inside Termux

```sh
gh auth login --hostname github.com --web
gh auth setup-git
```

Complete sign-in yourself in the browser. The credential remains in Termux. Never paste a password, OTP, or token into ChatGPT or a project file.

## 3. Clone the dedicated bridge branch

```sh
mkdir -p ~/storage/shared/Documents/GodotProjects
cd ~/storage/shared/Documents/GodotProjects
git clone --branch diao-ai-bridge-v1 https://github.com/titichot1345-cell/-Test-Formula-GT-Mobile-Racing.git FormulaGTMobileRacing
```

The resulting shared path should be:

```text
/storage/emulated/0/Documents/GodotProjects/FormulaGTMobileRacing
```

Open this exact folder's `project.godot` in Godot Android Editor. Avoid creating multiple copies.

## 4. Create a fixed Termux launcher for Automate

Create the restricted Tasker plugin script directory:

```sh
mkdir -p ~/.termux/tasker
chmod 700 -R ~/.termux
```

Create `~/.termux/tasker/diao_bridge_start` with this content (replace no paths unless your folder differs):

```sh
#!/data/data/com.termux/files/usr/bin/sh
python "$HOME/storage/shared/Documents/GodotProjects/FormulaGTMobileRacing/bridge/termux/diao_bridge_agent.py" --repo titichot1345-cell/-Test-Formula-GT-Mobile-Racing --branch diao-ai-bridge-v1 --project-dir "$HOME/storage/shared/Documents/GodotProjects/FormulaGTMobileRacing"
```

Then:

```sh
chmod 700 ~/.termux/tasker/diao_bridge_start
```

The script contains only the fixed bridge start command. Do not use a general command-execution script.

## 5. Configure the Godot plugin once

1. Open the cloned project in Godot Android Editor.
2. Open Project > Project Settings > Plugins.
3. Enable **DIAO AI Bridge**.
4. In the bridge dock, paste the pairing token printed by the Termux agent on first start and save it.
5. Test the local connection.
6. Start receiving commands.

The plugin automatically dispatches only its built-in allowlisted actions. No per-task approval button is required.

## 6. Configure Automate once

Automate supports Tasker/Locale plug-in actions. A Termux:Tasker plug-in can run a fixed script from `~/.termux/tasker/`; its command remains constrained to the script placed in that directory.

1. Install the free Termux:Tasker add-on from a compatible F-Droid release source.
2. Open Termux:Tasker once.
3. In Android App Info for Automate, check whether the additional permission **Run commands in Termux environment** is available. Grant it only if Automate declares and requests it.
4. Create a new Automate Flow named `DIAO_AUTOSTART`.
5. Add `Flow beginning`.
6. Add a `Plug-in action` block and connect `Flow beginning` OUT to `Plug-in action` IN.
7. Configure the plug-in action to use Termux:Tasker and select the fixed executable `diao_bridge_start`, in background mode if offered.
8. Add an `App start` block after it, choose Godot Android Editor from the app picker, and connect the Termux action's completion output to App start IN.
9. Save and test the Flow while the phone is unlocked.

Automate's Tasker plug-in action is documented at https://llamalab.com/automate/doc/block/plugin_setting.html. Termux:Tasker documents the required Termux permission and restricted `~/.termux/tasker/` script directory at https://github.com/termux/termux-tasker.

If Automate does not show Termux:Tasker, or Android reports a missing permission, stop and report the exact error. Do not enable root, grant unrelated permissions, or enable unrestricted external commands as a workaround.

## 7. One-time startup and background settings

- Keep the Automate Flow enabled.
- Allow Automate and Termux to show their foreground notifications.
- Set battery usage for Automate and Termux to an allowed background mode if the phone's system provides that option.
- Keep the project loaded in Godot Editor.
- Android may still suspend Godot or stop background services; this must be tested on the actual phone.

## 8. First automatic test

After the Flow is running, ChatGPT can create a private GitHub issue titled `[DIAO] diao-test-001 ping` with this body:

```json
{
  "protocol": "diao.bridge.v1",
  "request_id": "diao-test-001",
  "action": "ping",
  "params": {}
}
```

Expected behavior: the Termux agent finds the issue, Godot receives the fixed `ping` action automatically, and Termux posts the result as an issue comment and closes the issue. No tap should be needed for this test.

Only after the ping passes should sync-and-run be tested.
