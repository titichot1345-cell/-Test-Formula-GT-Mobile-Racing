# DIAO Bridge — Termux setup

These instructions are for the Infinix GT 20 Pro. Keep the project in a shared folder that both Termux and Godot can access.

## 1. Install free local tools

In Termux:

```sh
pkg update
pkg install python git gh
termux-setup-storage
```

Grant the Android storage permission when prompted. Do not install a paid add-on or paste a GitHub token into ChatGPT.

## 2. Authenticate GitHub inside Termux

```sh
gh auth login --hostname github.com --web
gh auth setup-git
```

Complete the sign-in in the browser yourself. Keep the credential inside Termux. Never paste a password, OTP, or token into a chat or project file.

## 3. Clone the Godot project into shared storage

Choose a folder you can find in the Godot file picker. Example:

```sh
mkdir -p ~/storage/shared/Documents/GodotProjects
cd ~/storage/shared/Documents/GodotProjects
git clone --branch diao-ai-bridge-v1 https://github.com/titichot1345-cell/-Test-Formula-GT-Mobile-Racing.git FormulaGTMobileRacing
```

The resulting path is usually:

```text
/storage/emulated/0/Documents/GodotProjects/FormulaGTMobileRacing
```

Open that folder's `project.godot` from Godot Android Editor. Do not create a second copy of the project elsewhere.

## 4. Start the local agent

```sh
python "$HOME/storage/shared/Documents/GodotProjects/FormulaGTMobileRacing/bridge/termux/diao_bridge_agent.py" --repo titichot1345-cell/-Test-Formula-GT-Mobile-Racing --branch diao-ai-bridge-v1 --project-dir "$HOME/storage/shared/Documents/GodotProjects/FormulaGTMobileRacing"
```

The first run prints a one-time pairing token. Keep this Termux session open. Copy the token directly into the Godot plugin dock on the same phone. Do not send it to ChatGPT and do not commit it.

## 5. Enable the Godot plugin

1. Open the cloned project in Godot Android Editor.
2. Open Project > Project Settings > Plugins.
3. Enable **DIAO AI Bridge**.
4. In the DIAO AI Bridge dock, paste the pairing token and press **บันทึก Token**.
5. Press **ทดสอบการเชื่อมต่อ**. It should report that Termux connected successfully.
6. Press **เริ่มรับคำสั่ง**.

## 6. First harmless test

ChatGPT can create an issue titled `[DIAO] diao-test-001 ping` with this exact body:

```json
{
  "protocol": "diao.bridge.v1",
  "request_id": "diao-test-001",
  "action": "ping",
  "params": {}
}
```

The Godot dock should display it. Press **อนุมัติและดำเนินการ**. The agent should comment the result on the issue and close it.

## 7. Sync and run

After the harmless test succeeds, ChatGPT can create a `sync_and_run` issue. Read the task shown in the Godot dock and approve it only when the title/action are expected. The agent will use `git pull --ff-only` on the configured branch, then Godot scans files and starts the project's main scene.

If Git reports local changes, stop and inspect them. The bridge intentionally refuses to overwrite local work.
