# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3+ · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (60 fps verified on Step 1 benchmark)
**Workflow:** iPad (Xogot + VRoid Studio + Working Copy Git LFS) → Private GitHub Repo → GitHub Actions Signed APK Release

---

## Current Batch: Step 3 — Arc 2: *The Nameless Knight* (Ducal Marches & Grand Tourney)

**Status:** Step 1 & Step 2 Approved by user; Step 3 Arc 2 vertical chapter built with Save-tab chapter jump button and ready for GitHub Actions APK build & playtest.

### Completed in Step 3 Batch
- **Grand Tourney Visuals (`godot/assets/textures/`, `godot/scripts/environment/benchmark_environment.gd`):**
  - Replaced legacy cartoon `faces/isolde_face.png` with mature painterly silver-violet anime UV face texture + silver-lilac hair & plum-silver coat (`isolde_coat_silver_plum.png`, `aldric_surcoat_ash.png`).
  - Added `world/tourney_arena_ground.png`, `world/ducal_stone_wall.png`, `world/tourney_banner_crimson.png`, and panoramic `sky/sky_dusk_tourney.png`.
  - Built dedicated Arc 2 dressing (Gothic stone colonnades, crimson heraldic banners, High Gallery back wall, burning iron braziers, perimeter pines).
- **Arc 2: *The Nameless Knight* — 5-Quest Batch (`godot/scenes/arc2/ducal_marches_arc2.tscn`, `godot/scripts/arc2/ducal_marches_arc2_main.gd`):**
  - **Q1 (`arc2_q1_forged_writ`):** Present forged pass to **Herald Vane**, inspect the **Broken Royal Tithe Seal**.
  - **Q2 (`arc2_q2_tourney_qualifier`):** Defeat the **House Veyre Qualifier** in the outer lists.
  - **Q3 (`arc2_q3_ash_oath`):** Confront **Ser Aldric the Ash-Oath** in the Fallen Knights' Ash Crypt and awaken **Hollow Bell** (`gravefire_hollow_bell`).
  - **Q4 (`arc2_q4_harrow_semifinal`):** Two-phase semi-final duel against **Ser Corin Harrow** (`CRIMSON LANCE — BLOOD OATH`).
  - **Q5 (`arc2_q5_silver_eclipse`):** Two-phase final duel against **Lady Isolde Vael** (`HOUSE VAEL — SILVER ECLIPSE`) to claim passage into Vaunt.
- **Chapter Selector (`godot/scripts/ui/touch_hud.gd`, `godot/scripts/core/game_state.gd`):**
  - Added **Play Arc 2 (Grand Tourney)** and **Return to Arc 1** buttons in the **Menu → Save** tab for direct testing on device.

---

## Playtime Log (Estimated vs. Real)

| Batch / Slice | Content | Est. Playtime | Real Playtime (User) | Status |
|---|---|---:|---:|---|
| Step 1 Benchmark | Rook, 1 Gallowmere street, 1 Harrow Scout duel, 3 lighting presets | 10 min | Device verified (60 fps) | **Approved** |
| Step 2 | Core systems + Arc 1: *The Gravedigger* (5-quest chapter) | 6h 00m | User approved | **Approved** |
| Step 3 (Current) | Arc 2: *The Nameless Knight* + Ducal Marches & Grand Tourney | 12h 00m | — | Built, ready for device test |
| Step 4 (Planned) | Arc 3: *The Lost Prince* + Vaunt | 14h 00m | — | Next after Step 3 approval |
| Step 5 (Planned) | Arc 4: *The Open Grave* + Saltreach | 10h 00m | — | Locked |
| Step 6 (Planned) | Arc 5: *The War of Names* + Ashlands + 3 Endings | 13h 00m | — | Locked |
| Step 7 (Planned) | Balance, performance, QA, release | — | — | Locked |

**Total Estimated:** 55h 10m
