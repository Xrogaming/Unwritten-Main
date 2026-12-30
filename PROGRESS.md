# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3+ · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (30 fps locked baseline / 60 fps High preset)
**Workflow:** iPad (Xogot + VRoid Studio + Working Copy Git LFS) → Private GitHub Repo → GitHub Actions Signed APK Release

---

## Current Gate: Step 1 — Visual Benchmark (Awaiting External Assets & Device Approval)

**Status:** Scaffolded & Data-Validated (Local Godot render/APK execution pending user assets + GitHub Actions run)

### Completed in This Batch
- Godot 4 Mobile project configuration (`godot/project.godot`, `godot/export_presets.cfg`) tuned for ETC2/ASTC textures, Mobile renderer, touch + Bluetooth controller input maps, and 3 quality presets (`Low 30fps`, `Balanced`, `High 60fps`).
- Shaders for unified anime look:
  - `godot/shaders/anime_character_cel.gdshader` (2/3-tone cel ramp + UV Face Shadow Map + rim lighting)
  - `godot/shaders/anime_outline_hull.gdshader` (camera-scaled inverted-hull outline)
  - `godot/shaders/stylized_world_cel.gdshader` (unified cel-lit PBR/world shader with rain wetness)
  - `godot/shaders/gravefire_vfx.gdshader` (black-gold hand-drawn flipbook Gravefire shader)
- Step 1 data files (`rook.json`, `harrow_warden_scout.json`, `gallowmere_street_01.json`, `step1_benchmark_slice.json`, `gallowmere_intro.json`) + Node & GDScript data validators.
- Step 1 playable scene (`gallowmere_street_benchmark.tscn`), Rook controller (0.15s input buffer, Digger/Knight/Cinder stances, parry, dodge, Mourner spade combo, Gravefire Echo Step, Overburn), Harrow Scout duel AI, impact frames/cut-in controller, 3 lighting presets (`Noon Sun`, `Gallowmere Rain`, `Candlelight`), and Touch/Gamepad HUD.
- Automated headless Godot smoke test (`godot/tools/run_benchmark_smoke.gd`) + GitHub Actions signed APK pipeline (`.github/workflows/android_release.yml`).

### Waiting On (Required Before Approving Step 1)
1. Drop your `₹0` assets into `godot/assets/` and `godot/addons/vrm/` (see `ASSET_DROP_GUIDE.md`).
2. Push to your private GitHub repository with `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_ALIAS` secrets configured.
3. Run the GitHub Actions workflow, install the signed APK on your **realme P3 Ultra**, inspect the 3 lighting modes (`Noon Sun`, `Gallowmere Rain`, `Candlelight`) + the Harrow duel, and share screenshots/FPS/real playtime before moving to Step 2.

---

## Playtime Log (Estimated vs. Real)

| Batch / Slice | Content | Est. Playtime | Real Playtime (User) | Status |
|---|---|---:|---:|---|
| Step 1 Benchmark | Rook, 1 Gallowmere street, 1 Harrow Scout duel, 3 lighting presets | 10 min | — | Ready for asset drop & device test |
| Step 2 (Planned) | Core systems + Arc 1: *The Gravedigger* | 6h 00m | — | Locked until Step 1 approved |
| Step 3 (Planned) | Arc 2: *The Nameless Knight* + Ducal Marches | 12h 00m | — | Locked |
| Step 4 (Planned) | Arc 3: *The Lost Prince* + Vaunt | 14h 00m | — | Locked |
| Step 5 (Planned) | Arc 4: *The Open Grave* + Saltreach | 10h 00m | — | Locked |
| Step 6 (Planned) | Arc 5: *The War of Names* + Ashlands + 3 Endings | 13h 00m | — | Locked |
| Step 7 (Planned) | Balance, performance, QA, release | — | — | Locked |

**Total Estimated:** 55h 10m (55h 00m main/side blueprint + 10m Step 1 benchmark)
**Total Verified Real Playtime:** 0h 00m
