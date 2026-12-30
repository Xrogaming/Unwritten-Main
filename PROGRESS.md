# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3+ · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (60 fps verified on Step 1 benchmark)
**Workflow:** iPad (Xogot + VRoid Studio + Working Copy Git LFS) → Private GitHub Repo → GitHub Actions Signed APK Release

---

## Current Batch: Step 2 — Core Systems & Arc 1: *The Gravedigger* (5-Quest Batch Built)

**Status:** Step 1 Approved on realme P3 Ultra (consistent 60 fps); Step 2 Core Systems + Arc 1 Vertical Chapter ready for APK build & playtest.

### Completed in Step 2 Batch
- **Mobile Ergonomic Touch HUD (`godot/scenes/ui/touch_hud.tscn`, `godot/scripts/ui/touch_hud.gd`):**
  - Floating dynamic left virtual thumbstick (`220×220` base, `92×92` knob) + circular arc action buttons (`140×140` Attack, `90–110px` Parry/Dodge/Heavy/Echo/Buried/Interact/Stance/Lock) with `button_down` instant triggers and camera-drag isolation.
- **Core RPG Systems (`godot/scripts/core/game_state.gd`, `godot/data/skills/skill_tree.json`):**
  - JSON Save/Load (`user://unwritten_save_slot_1.json`) with Restart Arc 1 support.
  - Royal Hierarchy Station ranks (`Unwritten` → `Sovereign`), People's `Legend` vs `Station` dialogue choices, and `Suspicion >= 60%` triggering a **Register Inquisitor** ambush.
  - **Skill Trees** (`Steel`, `Gravefire`, `Station`) unlocking damage/parry/posture/Ember/Overburn/Suspicion modifiers.
  - **Overburn & Charred Journal** (`>= 65%` Overburn chars Journal entries & memory dialogue until cooled at Bram's Gravefire Brazier).
- **Arc 1: *The Gravedigger* — 5-Quest Batch (`godot/scenes/arc1/gallowmere_arc1.tscn`, `godot/scripts/arc1/gallowmere_arc1_main.gd`):**
  - **Cold Open + Title Card** (*The crying bundle in the rain*).
  - **Q1 (`arc1_q1_parish_parley`):** Talk with **Lise Halden**, inspect the **Gallowmere Parish Book** (missing-name clue), clash with the Harrow Bailiff.
  - **Q2 (`arc1_q2_return_the_ember`):** *Return the Ember* at the Parish Tithe Shrine by defeating the **Harrow Tithe-Warden**.
  - **Q3 (`arc1_q3_grave_echo_father`):** **Thomas Halden's** final stand; replay his **Grave Echo** to awaken **Buried Hands** (earthy restrain + heavy posture break).
  - **Q4 (`arc1_q4_cassian_duel`):** Two-phase rival duel against **Lord Cassian Veyre** (`HEIR OF HARROW — IRON TEMPER` Phase 2 cut-in), Lise taken to Vaunt.
  - **Q5 (`arc1_q5_marsh_sanctuary`):** Meet **Brother Bram Oake** & **Sable** in Gallowmere Fen, cool Overburn at the Brazier, and prepare the forged noble name for Arc 2 (*The Nameless Knight*).

---

## Playtime Log (Estimated vs. Real)

| Batch / Slice | Content | Est. Playtime | Real Playtime (User) | Status |
|---|---|---:|---:|---|
| Step 1 Benchmark | Rook, 1 Gallowmere street, 1 Harrow Scout duel, 3 lighting presets | 10 min | Device verified (60 fps) | **Approved** |
| Step 2 (Current) | Core systems + Arc 1: *The Gravedigger* (5-quest chapter) | 6h 00m (vertical batch) | — | Built, ready for device test |
| Step 3 (Planned) | Arc 2: *The Nameless Knight* + Ducal Marches & Grand Tourney | 12h 00m | — | Next after Step 2 approval |
| Step 4 (Planned) | Arc 3: *The Lost Prince* + Vaunt | 14h 00m | — | Locked |
| Step 5 (Planned) | Arc 4: *The Open Grave* + Saltreach | 10h 00m | — | Locked |
| Step 6 (Planned) | Arc 5: *The War of Names* + Ashlands + 3 Endings | 13h 00m | — | Locked |
| Step 7 (Planned) | Balance, performance, QA, release | — | — | Locked |

**Total Estimated:** 55h 10m
