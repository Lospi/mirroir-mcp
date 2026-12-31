# Permissions

The server is **fail-closed by default**. Without a config file, only read-only tools are exposed to the MCP client:

| Always allowed | Requires permission |
|---------------|-------------------|
| `stop_recording`, `get_orientation`, `status`, `check_health`, `list_targets`, `list_skills`, `get_skill` | `screenshot`, `describe_screen`, `start_recording`, `listen`, `notifications`, `classify_screen`, `calibrate_component`, `get_notes`, `tap`, `swipe`, `drag`, `type_text`, `press_key`, `long_press`, `double_tap`, `touch`, `pinch`, `rotate`, `hold_keys`, `shake`, `launch_app`, `open_url`, `press_home`, `press_app_switcher`, `press_back`, `spotlight`, `scroll_to`, `scroll_to_top`, `read_clipboard`, `reset_app`, `restart_mirroring`, `measure`, `set_network`, `switch_target`, `record_step`, `save_compiled`, `generate_skill`, `run_steps`, `save_note`, `open_notification` |

Grant `describe_screen` alone for local OCR. A separate `screenshot` grant enables images in tool replies and lets the configured vision model receive screen pixels. Text may still contain secrets. Avoid wildcard grants.

Restricted tools are hidden from `tools/list` entirely — the MCP client never sees them unless you allow them.

A call that does another tool's work is checked as that tool: `describe_screen` or `calibrate_component` with `scroll` needs `swipe` as well as its own permission (a read you put in `deny` stays denied when it scrolls), and Cmd+1, Cmd+2 or Cmd+3, sent by `press_key`, `hold_keys` or a `run_steps` step, needs `press_home`, `press_app_switcher` or `spotlight`. Direct calls also require the named tool (`press_key` or `hold_keys`), even for a shortcut alone. Inside `run_steps`, adding another modifier to a shortcut requires `press_key` as well.

`run_steps`, `generate_skill`, `measure`, text taps, and `expect` or `expect_change` on actions need `describe_screen` for their screen reports. A plain coordinate tap works with only `tap` and omits the screen report.

Without screenshot permission, `check_health` skips capture and detailed window state. Its OCR self-test uses generated text. `status` reports process availability without inspecting the window. Both tools require screenshot permission for remote targets because a remote server may capture frames.

## Config File

Create `~/.mirroir-mcp/permissions.json` for grants. A project file can only add denials, narrow mutating tools, or add blocked apps, approval requirements, per-app denials, confirmation patterns, skipped elements and driving restrictions. Explicit denials override app grants.

The server rereads `blockedApps`, `askApps`, `skipElements` and `driving` while running. Restart after changing `allow`, `deny` or `perApp`. Each file retains its own last valid rules if an edit fails to parse. The other file still updates. Without a valid prior version, the server refuses all tools. Repair an invalid startup file and restart to restore grants. Deleting a file removes its live restrictions.

```json
{
  "allow": ["tap", "swipe", "type_text", "press_key", "launch_app"],
  "deny": [],
  "blockedApps": [],
  "askApps": ["Mail"],
  "skipElements": ["Delete Account"]
}
```

- **`allow`** — whitelist of mutating tools and private reads to expose (case-insensitive). `["*"]` allows all, including screenshots and private reads.
- **`deny`** — blocklist that overrides allow, including for read-only tools.
- **`blockedApps`** — app names, as the iPhone labels them, that mirroir refuses to open (case-insensitive): `launch_app`, `reset_app` (it opens the app to find its card), `open_url` (Safari; and while `blockedApps` is set, only http and https URLs, since a deep link opens an app that cannot be checked by name), `set_network` (Settings, when it goes through Settings rather than Control Center), `generate_skill(action:"explore")`, a `measure` action that launches it, a `tap`, `double_tap`, `long_press`, `run_steps` or `measure` tap on that app's labelled icon on the Home Screen or in Spotlight, a Return (`press_key`, `hold_keys`, or a newline in `type_text` or a `run_steps` step) while Spotlight's top result is that app, and `open_notification` on a banner of that app (a banner that names no app is not pressed while `blockedApps` or driving mode is set). Icons with no name under them are not checked: the Dock, folders, the App Library and App Switcher cards. List an app under the name the phone shows: on a French iPhone, Wallet is "Portefeuille", so `["Wallet", "Portefeuille"]` blocks it under both. A Return in Spotlight is checked under the typed name and the shown one, so typing "Wallet" is refused there with either name listed. The file is read when the server starts: restart it after a change.
- **`askApps`** — a local stdio client needs approval before `launch_app` or a launch step in `run_steps` opens a listed app. A block wins over any approval. HTTP clients cannot trigger the dialog.
- **`skipElements`** — case-insensitive text fragments or slash-delimited regular expressions. These protect exploration and live taps, including double taps, long presses and the start of a touch. The guard uses local OCR and refuses unreadable screens. Unlabelled controls may not match.
- **`driving`** — driving mode, for a phone on CarPlay: `{ "on": true, "allowedApps": [...] }`. The Mac cannot see CarPlay, so you switch it on yourself, and it is read on every call, so no restart is needed. While it is on, only the apps in `allowedApps` open (by name or by tapping their icon, as for `blockedApps`; no list means no app opens; a tap in the Home Screen's Dock is refused, since its icons carry no name, and `open_url` opens only http and https URLs), and every input first reads the phone's screen and is refused when it shows turn-by-turn navigation or cannot be read. `press_home` and `launch_app` still leave a navigation screen: CarPlay goes on guiding while the phone shows another app. `generate_skill` does not run. `--dangerously-skip-permissions` does not turn it off.
- **`perApp`** — per-app tool allow/deny layered on top of the global `allow`/`deny`. Keys are app names (case-insensitive); values are `{ "allow": […], "deny": […] }`. Per-app `deny` overrides global `allow`; owner per-app grants can extend an allowlist only when no explicit denial applies. Evaluated during `generate_skill` exploration — if an app's `deny` list blocks tools the explorer needs (`tap`, `swipe`, `type_text`, `press_key`), exploration refuses to start.

## App approval on the Mac

The dialog defaults to refusal and expires in 60 seconds. Allow once covers one call. Allow for This Session lasts until the stdio process exits. Refusing suppresses requests for that app for five minutes. While a question is open, input is held.

Supervised mode still requires a separate decision for every call. For an approved launch of the pinned app, that decision also satisfies `askApps` for this call only. Adding an app here does not grant `launch_app` or expand a supervised profile.

## Examples

Allow all mutating tools:

```json
{
  "allow": ["*"]
}
```

Allow tapping and typing, block banking apps:

```json
{
  "allow": ["tap", "swipe", "type_text", "press_key", "describe_screen"],
  "deny": ["shake"],
  "blockedApps": ["Wallet", "PayPal", "Venmo"]
}
```

Block Instagram from being launched:

```json
{
  "allow": ["*"],
  "blockedApps": ["Instagram"]
}
```

Driving with the phone on CarPlay, music only:

```json
{
  "allow": ["*"],
  "driving": { "on": true, "allowedApps": ["Spotify"] }
}
```

Allow everything, but disable typing and URL-opening while exploring a banking app:

```json
{
  "allow": ["*"],
  "perApp": {
    "Banking": { "deny": ["type_text", "open_url"] }
  }
}
```

## CLI Flags

For development and testing, bypass the permission system entirely:

```bash
npx -y mirroir-mcp --dangerously-skip-permissions
npx -y mirroir-mcp --yolo   # alias
```

Both flags expose all tools regardless of config. Do not use in production.

[`mirroir-mcp serve`](cli.md#serve) refuses both flags: over HTTP, a tool is opened only by listing it in `~/.mirroir-mcp/permissions.json`.

## Optional output filtering

Set `MIRROIR_REDACT_OUTPUT=1` before starting the server. Completed tool replies withhold images and mask likely email addresses, runs of four or more digits, and some labelled credentials, including in replies forwarded from another Mac. Local screen descriptions use OCR in this mode. The filter may mask useful coordinates and can miss names, messages, split fields, and OCR errors. Its scope is completed replies. Logs, saved recordings, client sampling and intermediate requests can still contain private data.
