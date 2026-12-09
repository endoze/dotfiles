---
name: hyprland-drive
description: Drive GUI apps on this Hyprland desktop for UI testing: launch on a hidden workspace, screenshot one window, type or send keys without focus, click by borrowing the screen. Use when asked to test, screenshot, compare or click through a desktop app's UI, or to type into a window.
---

# Hyprland drive

`~/.claude/skills/hyprland-drive/scripts/hd` does the work; `hd help` lists its commands. It targets Hyprland 0.57+, whose config and dispatchers are Lua (`hyprctl dispatch 'hl.dsp.…'`), and finds the Hyprland instance and Wayland display itself.

## Drive an app

1. **Launch a test instance**, never the user's own copy: give it its own data dir or profile (for example `chinwag fake-slack --data /tmp/x`). Pick a workspace with no windows (`hyprctl workspaces -j`), then:

   ```bash
   hd launch 9 <class> /tmp/app.log -- <command…>
   ```

   It prints the window's `address`, `pid` and `stableId`. Every later command takes that address. The window opens on the hidden workspace and keeps repainting there.

2. **Capture** with `hd shot <address> out.png` and read the image. Crop for detail (`magick out.png -crop WxH+X+Y crop.png`) and downscale for an overview (`-resize 50%`). Click coordinates are pixels of the full-size shot.

3. **Keyboard** works on the hidden window: `hd key <address> CTRL k`, `hd key <address> "" Return`, `hd type <address> "Hello, world"`. Reach views through shortcuts first; they cost the user nothing.

4. **Mouse** needs the workspace on screen. Ask the user once per session before borrowing it: their screen jumps to that workspace while you click. Then borrow, act and give back in one command, capturing as you go:

   ```bash
   hd borrow 9; hd click <address> 640 1910; hd shot <address> after.png; hd giveback
   ```

   Content that moves (new messages, live data) shifts targets, so capture right before each click and recompute.

5. **Clean up**: `kill <pid>` from the launch output, and check `hyprctl activeworkspace -j` shows the workspace you gave back.

## Gotchas

- **Rules outlive the launch.** A rule added with `hyprctl eval 'hl.window_rule(…)'` applies to every later window of that class, including the user's own app when they restart it, until a config reload. `hd launch` switches its rule off once the window appears; add no rules of your own.
- **Dispatchers take workspace numbers.** Move a window with `hl.dsp.window.move({ workspace = 3, window = "address:0x…" })`. `"3 silent"` is rule syntax, and passed to a dispatcher it creates a workspace literally named "3 silent".
- **Confirm the target before typing.** Two windows of one class on a workspace tile and shift each other, and the user's real app may have landed beside yours. Run `hd windows <class>` and match the address and pid you launched.
- **Kill by pid.** `pkill -f <pattern>` matches the shell running it and kills your own command.
- **Hidden windows stop repainting** without `render_unfocused`, so captures show stale frames. `hd launch` sets it.
- **Browsers ignore keys** sent while unfocused; drive them with `hd borrow` and clicks.
- **`hyprctl eval` prints only "ok".** Read values with `hd lua`, for example `hd lua 'local t = {} for k in pairs(hl.dsp) do t[#t + 1] = k end return table.concat(t, " ")'`.
- NixOS has no `/bin/bash`: helper scripts start with `#!/usr/bin/env bash`.
