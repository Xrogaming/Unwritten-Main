# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3-stable · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (device playtest target)
**Workflow:** GitHub Actions APK release (uses permanent signing secrets when configured; currently falls back to a temporary keystore per user request, bumping `version/code` every build)

---

## Current Focus: Arc 1 & Arc 2 Stabilization Pass (No Arc 3 Started)

### Key Fixes Applied
- **Multi-finger touch controls:** Combat buttons track finger index independently from movement stick & camera look in `touch_hud.gd`, with `mouse_filter = 2` on combat buttons.
- **Encounter & chapter persistence:** Save format v3 records `active_scene_path`, `active_enemy_id`, `active_enemy_engaged`, `father_fallen`, `thomas_removed`, `lise_taken`, `arc1_completed`, and measured per-quest seconds.
- **Defeat & combat depth:** Removed instant HP refill on defeat, added `YOU FELL` defeat screen + checkpoint retry (unpausing cleanly), enemy guarding/sidestepping, unblockable dodge-only patterns, counter windows, and **Hollow Bell** button (`gravefire_3`).
- **Blueprint alignment:** Locked magic until Thomas falls; gave Thomas a distinct visual rig (`"thomas"`), fell/removed Thomas and removed Lise when story dictates; cut invented cold-open line; removed House Vael and `boss_isolde_vael`; renamed Ser Aldric to **Ser Garrick the Ash-Oath**; made **Princess Isolde** a non-magic strategist NPC; set **Lord Cassian Veyre** as the Arc 2 Grand Tourney final boss; gated Arc 2 behind Arc 1 completion with automatic transition.
- **Presentation & UI:** Added Title Screen (`title_screen.tscn`), persistent Settings (music, SFX, vibration, parry assist, graphics), procedural offline music/SFX/haptics (`audio_manager.gd`), Pause on Journal/Settings, labeled health/posture/ember bars, hidden enemy bar outside fights, removed Lighting button, compact quest markers, and confirmation modal for destructive resets.
- **CI Signing & Smoke Verification:** Smoke runner isolates test saves to `user://smoke_test_save.json` and verifies defeat/retry unpausing (passed in GitHub Actions CI). Workflow prefers permanent signing secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`), falls back to a masked temporary keystore per user request when secrets are missing, and auto-increments `version/code` (`10 + run_number`) every build.

### Arc 1 & Arc 2 Fix Status (16 Items)
| # | Item | Status |
|---:|---|---|
| 1 | Multi-finger touch controls | **Fixed** (CI headless test passed; device check untested) |
| 2 | Save/reload restores active encounter | **Fixed** (CI headless test passed; device check untested) |
| 3 | Reopen saved chapter & non-destructive Arc 2 entry | **Fixed** (CI headless test passed; device check untested) |
| 4 | Single GitHub signing secret & rising version code | **Partially fixed** — version code increments every build; permanent secret supported but temporary key fallback enabled per user choice |
| 5 | Defeat screen & checkpoint retry | **Fixed** (CI headless test passed; device check untested) |
| 6 | Guarding, counters, parry/dodge boss patterns | **Fixed** (CI math/boss tests passed; device feel untested) |
| 7 | Hollow Bell combat skill & button | **Fixed** (CI visibility/scene check passed; device check untested) |
| 8 | Journal pauses game | **Fixed** (CI headless test passed) |
| 9 | Block all magic until Thomas falls | **Fixed** (CI headless test passed) |
| 10 | Distinct Thomas model, fall/removal, Lise removal, cut cold-open line | **Fixed** (verified in data/scene tests; visual review untested) |
| 11 | Cassian tourney final, Isolde non-magic strategist, remove House Vael, rename Ser Garrick | **Fixed** (CI headless test passed) |
| 12 | Gate Arc 2 behind Arc 1 & auto-continue | **Fixed** (CI headless test passed) |
| 13 | Hide enemy bar outside fights, label bars, fix button text/Arc 2 restart label, remove Lighting button, shrink markers | **Fixed** (CI checks passed; visual review untested) |
| 14 | Title screen, settings, music, SFX, vibration | **Fixed** (Title/settings verified headless; audio/haptics untested on device) |
| 15 | Replace procedural character/building models | **Not fixed** — awaiting your option approval for Rook + Old Parish Row |
| 16 | Replace fake 6h/12h estimates with measured playtime | **Fixed** (validated by Node & CI tests) |

---

## Measured Playtime Log (No Estimates)

All quest JSONs store `measured_seconds` and `measured_minutes` (`null` until actually timed in a full playthrough). In-game Journal tracks real elapsed play seconds per quest.

| Batch / Slice | Content | Measured Playtime | Status |
|---|---|---:|---|
| Step 1 Benchmark | Rook, Gallowmere street, Harrow Scout duel | Unmeasured (60 fps reported by user) | Baseline approved |
| Arc 1 | *The Gravedigger* (5-quest chapter) | Unmeasured | Smoke passed in CI; awaiting APK install & device playtest |
| Arc 2 | *The Nameless Knight* (Grand Tourney) | Unmeasured | Smoke passed in CI; awaiting APK install & device playtest |
| Arc 3–5 | Locked pending user approval of Arcs 1–2 fixes & 3D asset plan | — | Not started |
