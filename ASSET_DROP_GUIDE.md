# Asset & Plugin Drop Guide (₹0 Consistent Style Pipeline)

All code and shaders in `godot/` are pre-wired to automatically use these assets once placed in the exact paths below. While a path is empty, the scene uses clean geometric stand-ins so the project still opens and runs.

---

## 1. Godot VRM + MToon Plugin (MIT License)
- **Source:** `V-Sekai/godot-vrm` (GitHub releases, Godot 4.3-compatible branch)
- **Drop path:** `godot/addons/vrm/` (and `addons/Godot-MToon-Shader/` if bundled separately in the release zip)
- **Enable in Godot / Xogot:** `Project → Project Settings → Plugins → VRM`

## 2. Characters (`VRoid Studio` on iPad — Free, Pixiv Commercial License)
Export from VRoid Studio as **VRM 0.x or 1.0** (keep Hair/Cloth SpringBones enabled; aim for ≤ 25,000 triangles per character for 60 fps on realme P3 Ultra):
- `godot/assets/characters/rook/rook.vrm`
  - Dark wool/linen gravedigger coat, mud-stained trousers, worn leather boots, pale exhausted eyes.
- `godot/assets/characters/enemies/harrow_scout.vrm`
  - Iron-trimmed House Harrow surcoat, brigandine shoulder plates, dark helmet/hood.
- **Optional Face Shadow Map texture** (grayscale UV mask painted in ibis Paint X / VRoid texture export):
  - `godot/assets/characters/rook/rook_face_shadow_sdf.png`

## 3. Weapons & Props (CC0 / Custom Simple Meshes)
- `godot/assets/weapons/spade_mourner.glb` — Rook's father's iron-shod grave spade (before/after reforging)
- `godot/assets/weapons/harrow_halberd.glb` — Iron-enchanted Harrow halberd/blade

## 4. Animations (`Quaternius Universal Animation Library 1 & 2` — CC0)
- **Source:** `quaternius.com` / `itch.io` (`Universal Animation Library` + `Universal Animation Library 2`)
- **Drop path:** `godot/assets/animations/universal_anim_lib.glb` (and `ual_2_melee.glb`)
- **Godot Import:** Open `.glb` import dock → set `Skeleton3D` BoneMap to `SkeletonProfileHumanoid` so animations auto-retarget onto `.vrm` rigs.

## 5. Village Street (`Quaternius Medieval Village MegaKit` Free Tier — CC0)
- **Drop path:** `godot/assets/environments/gallowmere_village/` (`.gltf`/`.glb` modular houses, roofs, wooden fences, stone walls, lanterns, carts)
- In Godot, assign `godot/shaders/stylized_world_cel.gdshader` to shared materials so buildings match the anime characters' lighting and color grade.

## 6. Ground Textures & Skies (`Poly Haven` & `ambientCG` — CC0)
Downscale textures to **1024×1024** (or 512×512) before committing to keep APK size and mobile VRAM lean:
- `godot/assets/textures/mud_cobble_albedo.png` & `_normal.png`
- `godot/assets/textures/wood_weathered_albedo.png`
- `godot/assets/hdri/gallowmere_overcast_1k.hdr` (Noon / Rain sky)
- `godot/assets/hdri/gallowmere_night_1k.hdr` (Candlelight / Night sky)

## 7. Hand-Drawn Gravefire Flipbook (`ibis Paint X` Free Tier on iPad)
- `godot/assets/vfx/gravefire_flipbook_4x4.png` — 1024×1024 (4×4 grid of 256×256 frames), black core flame with gold-ochre hand-inked embers on transparent background.

---

## GitHub Secrets Required for Signed APK Releases
In your private GitHub repo → **Settings → Secrets and variables → Actions**:
1. `ANDROID_KEYSTORE_BASE64`: Base64-encoded `.keystore` file (`base64 -w 0 unwritten.keystore`)
2. `ANDROID_KEYSTORE_PASSWORD`: Keystore password
3. `ANDROID_KEY_ALIAS`: Key alias inside the keystore
