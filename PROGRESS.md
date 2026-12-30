# PROGRESS — Unwritten: The Gravedigger's Crown

**Engine & Renderer:** Godot 4.3-stable · GDScript · Mobile Renderer (`vulkan/mobile`)
**Target Hardware:** realme P3 Ultra (device playtest target)
**Workflow:** GitHub Actions APK release (`unwritten-full-game.apk`, version `1.0.<run>`, uses permanent signing secrets when configured and falls back to a masked temporary keystore per user request, bumping `version/code` every build)

---

## Complete 5-Arc Build Status

All 5 story arcs, 25 story quests (+1 benchmark slice), 19 enemies & multi-phase bosses, 26 dialogues, save format v4, full chapter gating, and 3 distinct endings with epilogue & credits screen are now implemented.

### Story Arcs & Content
| Arc | Title & Setting | Quests | Enemies / Bosses | Status |
|---|---|---:|---|---|
| **Arc 1** | *The Gravedigger* (Gallowmere Village) | 5 | Harrow Bailiff, Warden Captain, Tithe Inquisitor, **Lord Cassian Veyre** | Approved; smoke verified in CI |
| **Arc 2** | *The Nameless Knight* (Ducal Marches Tourney) | 5 | Tourney Qualifier, Ser Garrick the Ash-Oath, Ser Corin Harrow, **Lord Cassian (Tourney Final)** | Approved; auto-continues to Arc 3 |
| **Arc 3** | *The Capital of Vaunt* (Silver Gate, Prison Bridge, Ash-Ink Press, Tribunal) | 5 | Gate Captain, Jailer Mordecai, **High Inquisitor Vesper**, Regent Vanguard | Built; local data/static checks passed; CI/device pending |
| **Arc 4** | *The Shattered Register* (Sunken Vault & Royal Chamber) | 5 | Archive Sentinel, Black-Ink Assassin, **Vault Executor**, **King Aldric IV** | Built; local data/static checks passed; CI/device pending |
| **Arc 5** | *The Gravedigger's Crown* (Eclipse Spire & Crown Altar) | 5 | Spire Halberdier, **Lord Cassian (Eclipse Oath)**, **Lord Regent Varek** + 3 Endings | Built; local data/static checks passed; CI/device pending |

### Endings (Arc 5 Crown Altar)
1. **Ending I — The Unwritten Dawn** (`unwritten_dawn`): Burn the Register and free every parish.
2. **Ending II — The Gravedigger's Crown** (`gravediggers_crown`): Claim the Crown beside Isolde & Cassian.
3. **Ending III — The Autumn Candle** (`autumn_candle`): Refuse the Crown and return home to Gallowmere with Lise.

### Key Architecture & Quality Guarantees
- **Multi-finger touch controls:** Independent finger-index tracking on stick, camera look, and combat buttons (including **Hollow Bell**).
- **Encounter & 5-Arc persistence (Save v4):** Saves/reloads `active_scene_path` across Arcs 1–5, active enemy encounter, story flags, unlocked arcs, chosen ending, and real measured quest playtimes.
- **Blueprint fidelity preserved:** No House Vael, no Ser Aldric ambiguity, no invented cold-open line, Princess Isolde remains a non-magic strategist, magic stays locked until Thomas falls, distinct `"thomas"` rig, King Aldric IV distinct from Ser Garrick the Ash-Oath.
- **Honest playtime tracking:** Zero fake hour estimates (`measured_seconds: null`, `measured_minutes: null` until actually timed in play).
- **Visual rigs:** Uses procedural stylized cel-shaded rigs and 110+ anime textures; external `.vrm`/`.glb` character/building replacements remain optional if assets are provided later.

---

## Verification Notes
- **Local (Node.js):** `validate_data.mjs` + `validate_data.test.mjs` (9/9 tests passed) + static `.tscn`/`.gd`/`@onready`/`res://` audit passed (0 issues).
- **Not run locally:** Godot 4.3 headless smoke test & Android APK compilation (requires GitHub Actions CI runner) and on-device playtest (requires realme P3 Ultra).
