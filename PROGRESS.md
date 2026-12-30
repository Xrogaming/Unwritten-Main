# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3-stable · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (device playtest target)
**Workflow:** GitHub Actions signed APK release (requires persistent repository signing secrets)

---

## Current Focus: Arc 1 & Arc 2 Stabilization Pass (No Arc 3 Started)

All 16 items from the user's bug & blueprint-fidelity audit have been addressed in code/data except where noted (Item 15 awaits user approval on 3D model options/costs before replacing meshes; live Godot runtime screenshots & signed APK require GitHub Actions CI + device run because Godot is not installed in this container).

### Key Fixes Applied
- **Multi-finger touch controls:** Combat buttons track finger index independently from movement stick & camera look in `touch_hud.gd`, with `mouse_filter = 2` on combat buttons.
- **Encounter & chapter persistence:** Save format v3 records `active_scene_path`, `active_enemy_id`, `active_enemy_engaged`, `father_fallen`, `thomas_removed`, `lise_taken`, `arc1_completed`, and measured per-quest seconds.
- **Defeat & combat depth:** Removed instant HP refill on defeat, added `YOU FELL` defeat screen + checkpoint retry, enemy guarding/sidestepping, unblockable dodge-only patterns, counter windows, and **Hollow Bell** button (`gravefire_3`).
- **Blueprint alignment:** Locked magic until Thomas falls; gave Thomas a distinct visual rig (`"thomas"`), fell/removed Thomas and removed Lise when story dictates; cut invented cold-open line; removed House Vael and `boss_isolde_vael`; renamed Ser Aldric to **Ser Garrick the Ash-Oath**; made **Princess Isolde** a non-magic strategist NPC; set **Lord Cassian Veyre** as the Arc 2 Grand Tourney final boss; gated Arc 2 behind Arc 1 completion with automatic transition.
- **Presentation & UI:** Added Title Screen (`title_screen.tscn`), persistent Settings (music, SFX, vibration, parry assist, graphics), procedural offline music/SFX/haptics (`audio_manager.gd`), Pause on Journal/Settings, labeled health/posture/ember bars, hidden enemy bar outside fights, removed Lighting button, compact quest markers, and confirmation modal for destructive resets.
- **CI Signing:** Removed ephemeral keystore fallback (fails loudly if signing secrets are missing) and auto-increments `version/code` on every CI build.

---

## Measured Playtime Log (No Estimates)

All quest JSONs store `measured_seconds` and `measured_minutes` (`null` until actually timed in a full playthrough). In-game Journal tracks real elapsed play seconds per quest.

| Batch / Slice | Content | Measured Playtime | Status |
|---|---|---:|---|
| Step 1 Benchmark | Rook, Gallowmere street, Harrow Scout duel | Unmeasured (60 fps reported by user) | Baseline approved |
| Arc 1 | *The Gravedigger* (5-quest chapter) | Unmeasured | Fixes written; awaiting CI APK & device playtest |
| Arc 2 | *The Nameless Knight* (Grand Tourney) | Unmeasured | Fixes written; awaiting CI APK & device playtest |
| Arc 3–5 | Locked pending user approval of Arcs 1–2 fixes & 3D asset plan | — | Not started |
