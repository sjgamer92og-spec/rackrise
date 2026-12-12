# RackRise: Data Center Tycoon

A native Android tycoon game built with **Godot 4.4.1 (GDScript)** and the
**Compatibility (OpenGL ES 3)** renderer. The data center is a real 3D scene
with an orthographic isometric camera; all menus are Godot `Control` nodes.
No HTML, no WebView, no external art or audio assets.

**APK:** `build/RackRise.apk` — signed release build (v1.0.1), min SDK 24,
target SDK 35, arm64-v8a + armeabi-v7a.

## 1.0.1 changes

* The camera no longer jumps back to the hall centre when you buy something or
  tap a rack. It moves only when the hall count changes or you press CENTER.
* The credit score falls 10 points per game minute while the company runs at a
  loss, not every simulation tick.
* The payroll shown on the Staff screen is now the exact expense the simulation
  charges.
* The security minigame always sends all 10 packets.
* The daily "resolve support tickets" mission now counts resolved tickets.
* Selling the company now starts a real New Game+ with the payout as capital.
* ESC and the back gesture no longer run the close action twice.
* New: game speed 1x/2x/3x and a PAUSE button in the hall toolbar.

---

## 1. Build the APK

### Tools

| Tool | Version |
| --- | --- |
| Godot editor | 4.4.1 stable + matching export templates |
| JDK | 17 (Temurin) |
| Android SDK | platform 34 + 35, build-tools 34.0.0, platform-tools |
| NDK | not needed for the standard template |

### Steps

```bash
# 1. Set the tool paths.
export JAVA_HOME=/path/to/jdk-17
export ANDROID_SDK_ROOT=/path/to/android-sdk
export GODOT=/path/to/Godot_v4.4.1-stable_linux.x86_64   # or godot.exe on Windows

# 2. Install the Android build template (required for min/target SDK control).
mkdir -p android/build
unzip "$HOME/.local/share/godot/export_templates/4.4.1.stable/android_source.zip" -d android/build
touch android/build/.gdignore
printf '4.4.1.stable\n' > android/build/version.txt
printf '4.4.1.stable\n' > android/.build_version

# 3. Create your own release keystore (keep it secret, never commit it).
KEYSTORE_PASS='choose-a-strong-password' ./generate_keystore.sh

# 4. Build and sign. Gradle downloads its own dependencies on the first run.
KEYSTORE_PASS='choose-a-strong-password' ./build_android.sh
```

`build_android.sh` passes the keystore and SDK paths from the environment,
runs `--export-release "Android"`, verifies the signature with `apksigner` and
prints the manifest with `aapt2`. The NDK (r23c) lets Gradle strip native
symbols; without it the APK is roughly 3x larger.

The game ID is `com.rackrise.tycoon`. Change it in `export_presets.cfg`.
To install: `adb install -r build/RackRise.apk`.

The first Gradle build needs internet access for Gradle 8.2 and the Android
Gradle plugin. Later builds work offline.

### Export settings

`export_presets.cfg` holds the preset: Gradle build on, min SDK 24, target SDK
35, both ARM ABIs, signed release, package `com.rackrise.tycoon`.
The keystore path/password come from `GODOT_ANDROID_KEYSTORE_RELEASE_*`
environment variables so no secret is stored in the repository.

---

## 2. Play

* **Hall** — tap a rack to inspect it, drag to pan, pinch or use `+`/`-` to
  zoom, long-press for the info card. `EXPAND HALL` grows the floor. `1x`/`2x`/`3x`
  changes game speed and `PAUSE` stops the simulation clock.
* **Clients** — accept offers, watch the SLA, answer support tickets.
* **Shop** — hardware, cooling, power, halls and new locations.
* **Staff** — hire, salary slider (0–200%), training, morale/burnout.
* **Research** — seven branches, 27 permanent projects.
* **Stats** — live speed, ping, load, heat, power and condition graphs.
* **More** — warehouse, event calendar, prestige, AI hosting, rivals, market,
  law/bug bounty, insurance/loans, maintenance, buildings, challenges,
  blueprints, missions/achievements, tickets, M&A, photo mode, settings/save.

Hardware you buy changes the live numbers and the 3D hall. Heat throttles
compute, power demand can pass supply, worn parts slow the racks.

---

## 3. Architecture

```
scripts/
  core/
    bus.gd          signals: the only link between systems and UI
    db.gd           all content tables and balance numbers
    game.gd         save state, clock, purchases, prestige, challenges
    save_system.gd  JSON save + backup + gzip/base64 import/export codes
    sound_fx.gd     synthesised SFX and ambient pad (no audio files)
    cloud_backend.gd optional REST client (offline by default)
  systems/
    simulation.gd   hardware -> live stats (bandwidth, heat, power, income)
    contracts.gd    offers, SLA checks, tickets
    staff_system.gd morale, burnout, training, quitting
    event_system.gd attacks, disasters, market news, event calendar
    research_system.gd
    warehouse_system.gd parts, shipping, repair, wear
    legal_system.gd  compliance, audits, bug bounty
    progression.gd   achievements, daily missions, blueprints
    rivals.gd        rival growth, churn, leaderboard
    tutorial_system.gd
  world/
    mesh_factory.gd  procedural low-poly props (shared materials)
    data_center.gd   3D hall, MultiMesh racks, isometric camera, touch
  ui/
    ui_theme.gd, hud.gd, panel_*.gd, overlays.gd, spark_graph.gd
  main.gd            builds 3D + UI, applies quality settings
tests/
  test_runner.tscn   73 logic assertions (headless)
  ui_smoke.tscn      builds the real scene and opens every panel
```

### Performance choices

* Compatibility renderer, no shadows, no SSAO/glow.
* Racks and LEDs use `MultiMeshInstance3D`; materials are cached per colour.
* UI panels are rebuilt only on demand; live labels update at 2 Hz.
* Graphics quality (Low/Med/High) sets 3D render scale 0.7/0.85/1.0, MSAA and
  LED detail. Default is Low-friendly.
* Saves are plain JSON, autosaved every 20 seconds, on pause and on quit.
* Offline earnings are capped at 2 h + 4 h per Remote Operations research.

### Tests

```bash
godot --headless --path . res://tests/test_runner.tscn
godot --headless --path . res://tests/ui_smoke.tscn
```

Both exit non-zero on failure. They do not need a GPU or a device.

---

## 4. Cloud (optional)

`scripts/core/cloud_backend.gd` is a ready REST client for save sync and a
leaderboard. It is never constructed unless you call
`CloudBackend.create(url, key)`, so the shipped game is fully offline.
The endpoint contract is documented at the top of that file. Recommended
hosting: any small JSON service (Supabase, Cloudflare Workers, PocketBase).

## 5. Save codes

Settings → Copy code / Import code. Codes start with `RR1.` and hold a
gzip+base64 JSON save. The same format suits cloud sync.

## 6. Known limits

* Photos are written to `user://photos`. A copy to
  `/storage/emulated/0/Pictures/RackRise` is attempted, but modern Android
  blocks direct writes without a media plugin, so the gallery copy can fail.
* Language switching covers navigation and common labels (English, Urdu,
  Spanish). Game text remains in English.
* Cloud save and the online leaderboard need a server; the offline leaderboard
  uses the five simulated rivals.
