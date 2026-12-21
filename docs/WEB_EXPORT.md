# Godot Web trial

The `Web` preset builds the main Godot scene with the Compatibility renderer and threads disabled. Output goes to `../build/godot-web/` relative to `project.godot`. The standalone Canvas prototype in `web/index.html` stays separate and is excluded from the export.

## Build locally

1. Install the official export templates matching the editor version through **Editor → Manage Export Templates**. For Godot 4.8 stable, check for both `web_nothreads_debug.zip` and `web_nothreads_release.zip` under the editor's `export_templates/4.8.stable/` directory.
2. From the directory containing `project.godot`, run these commands in a shell.

```sh
mkdir -p ../build/godot-web
godot --headless --export-release Web ../build/godot-web/index.html
python3 -m http.server 8000 --bind 127.0.0.1 --directory ../build/godot-web
```

Open <http://127.0.0.1:8000/> on the same computer. For Android over USB with authorized ADB debugging, run `adb reverse tcp:8000 tcp:8000` in a second terminal and open the same URL in Chrome on the phone. Remove forwarding with `adb reverse --remove tcp:8000` after testing. Keep all generated files together. Check WebGL 2 rendering, simultaneous throttle and steering, brake release, sound after a tap, sensor availability and controller input on the actual device.

## Local verification

Godot `4.8.stable.official.6b1d9928d` on Linux, isolated project copy.

- `godot --headless --export-pack Web ../build/godot-web/check.zip` exited 0. ZIP inspection found all nine JSON files in `data/` and no entries under `web/` or `tests/`. This checks packaging only.
- The release command above exited 1 with `Cannot export project with preset "Web" due to configuration errors` and `No export template found at the expected path` for both ZIPs listed above. No playable Godot Web build or Android runtime test was completed.
