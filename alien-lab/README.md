# ALIEN LAB — Roblox game

A complete, playable Roblox multiplayer containment-escape game built from the ALIEN LAB master brief:
a bright always-daytime cartoon facility, five roles, alien transformations, an escape → **Red Response**
chase, a Gang Hideout, missions that earn high-tier gear, a cartoon sewer with a hidden underground alien
lab, player-owned lab plots, fair game passes, and a mobile-first HUD.

---

## بالعربي — باختصار

**الملف الجاهز:** `build/AlienLab.rbxl` (ونفس المحتوى بصيغة `build/AlienLab.rbxlx`).
افتحه في **Roblox Studio على الكمبيوتر** من File ▸ Open from File — وليس New، وليس تطبيق روبلوكس للعب — ثم اضغط Play.
لتصير لعبة على روبلوكس يقدر الناس يدخلونها: File ▸ Publish to Roblox.

**ماذا يحتوي:**
- **الخريطة كاملة (2,318 قطعة، خفيفة للجوال):** المنشأة البيضاء/السماوية (لوبي، قاعة رئيسية، أمن + مخزن أسلحة + ميدان رماية، مختبرات A/B، زنازين + غرف احتواء + غرفة التحوّل، غرفة الطاقة + خزنة Sector C، رصيف التحميل)، السور والبوابة وأبراج الحراسة، مقر **Red Response**، منطقة الخردة، **مخبأ العصابة**، شبكة **مجاري كرتونية** و**مختبر فضائي سري** تحت الأرض خلف جدار سري، و**حيّ المختبرات** (12 قطعة أرض متجاورة).
- **5 فرق:** Lab Rat، Scientist، Security، Red Response، Gang — مع تحقق كامل من السيرفر.
- **دورة الهروب:** محتجز ← خارج الزنازين (إنذار) ← خارج السور (هروب + تفعيل Red Response) ← وصول للمخبأ (آمن + مكافأة كبيرة). إذا لا يوجد لاعبين في Red Response تنطلق **درونات** من المقر (ليس فوق الهارب).
- **5 أشكال فضائية** (Basic / Fast / Strong / Flying / Teleport) بقدرات و cooldown من السيرفر وتحوّل بمؤثرات ~1.2 ثانية.
- **مهام** (لوحة MISSIONS حقيقية على حائط اللوبي) تعطي أسلحة خيالية عالية المستوى: Ion Rifle، Cryo Launcher، Scrap Blaster، Plasma Lance.
- **أسرار** (8) + 3 ملاحظات تقود إلى المختبر السري.
- **Game Passes** حقيقية عبر MarketplaceService — ضع الأرقام في `ReplicatedStorage ▸ Shared ▸ GamepassConfig` (السطر `Id = 0`).
- **حفظ تقدّم** عبر DataStore (فعّل *Studio Access to API Services* للتجربة في Studio).
- **نماذج Blender** للعائلة الفضائية: `art/aliens/*.fbx` و `*.glb` + صور.

**ملاحظة صادقة:** لم أستطع تشغيل Roblox Studio هنا (بيئة سحابية لينكس)، لذلك تم التحقق بالـcompiler والـlinter و803 اختبار آلي وإعادة قراءة ملف المكان — لكن **التجربة الفعلية في Studio (لاعبين متعددين + جوال) لازم تتم عندك**. التفاصيل في قسم "What was / wasn't verified".

---

## Quick start

1. Open **`build/AlienLab.rbxl`** (or the identical XML copy `build/AlienLab.rbxlx`) in **Roblox Studio on a computer** via *File ▸ Open from File* — not *New*, and not the Roblox player app.
2. *Game Settings ▸ Avatar*: **R15** (recommended; R6 works but alien proportions are best on R15).
3. *Game Settings ▸ Security*: enable **Studio Access to API Services** to test saving (otherwise progress is kept in memory and a warning is printed).
4. Press **Play** (or *Test ▸ Start* with 2–4 players to test teams/escapes).
5. Before publishing: create the 5 passes and put their IDs in `ReplicatedStorage.Shared.GamepassConfig` (each `Id = 0`). Until then the shop shows "NOT SET UP" and the buy button is disabled — nothing fake can be bought.
6. Recommended *Max Players*: **12** (there are 12 lab plots).

The mission board title is configurable: `Shared.Config.MissionBoardTitle` (`"MISSIONS"`; the brief mentioned "MISSIONS" or "PART" — change it in one line if you meant "PART").

## The game loop

| Role | Purpose | Core actions |
|---|---|---|
| **Lab Rat** (orange) | Contained subject | Break out (pry the cell vent, keycard, Strong *Ground Slam* smashes doors, Teleport *Blink* passes bars), escape the perimeter (main gate override, gang sabotage, Flying hover, or the sewer), reach the Gang Hideout. |
| **Scientist** (green) | Research | Sample crate → centrifuge → analysis terminal (credits + lab XP), mutation chamber (gives a rat a temporary form), power-restore / cargo missions. |
| **Security** (blue) | Containment | Doors auto-open for staff; stun baton / pulse pistol, handcuffs on stunned/downed rats, reset the containment alarm, patrol, firing-range drills. |
| **Red Response** (red) | Escape response | Idle at HQ (perimeter sweeps, drills). On an escape: **activated** — notification, +3 speed, escapee pulses on their HUD every 9 s. Spawn is the HQ, never on the escapee. |
| **Gang** (pink) | Outskirts crew | Salvage runs, sabotage the perimeter power box (gate jams open 25 s), shelter escapees at the Hideout, sewer raids. |

Rat states: **Contained → Loose** (left the cell block: Security alerted, alarm lights) **→ Escaped** (outside the fence above ground: Red Response activated / drones if Red is empty) **→ Safe** (inside the Hideout: big reward, no damage while inside). Arrest = stun or down a loose rat, then cuff → back to a cell. Players are **downed** instead of killed (rats can be cuffed while down; others respawn after 6 s).

Fallbacks for small servers: any mission step that needs other players has a solo **alt** (range drills, mutagen vats, lookout posts); Red Response falls back to NPC drones.

## Content

- **Aliens** (`Shared.AlienConfig`): Basic (Pounce), Fast (Hyper Dash), Strong (Ground Slam + armor, breaks doors), Flying (Hover), Teleport (Blink). Forms unlock by level + earned credits. Transform: ~1.2 s colour-coded build-up (rings, inward particles), then flash + per-variant accent. This is a clean **model swap** (body rebuilt during the VFX), not a true mesh morph.
- **Missions** (`Shared.MissionConfig`): 5 chains (Jailbreak, Cold Storage, Containment Protocol, Rapid Response, Back-Alley Engineering) + secret chain **The Lab Below**. Waypoint on screen, tracker on HUD, auto-advance to the next mission in a chain, repeatable runs pay 50 %.
- **Gear** (`Shared.WeaponConfig`): starter Pulse Pistol / Stun Baton / Handcuffs / Wrench; earned Ion Rifle, Cryo Launcher, Scrap Blaster, Plasma Lance (Mythic). Server checks equip state, team, fire interval, energy, origin, range.
- **Secrets**: golden fuse (vault), water-tower flag, arcade high score, rubber-duck shrine, alien plushie, UFO fragment, the secret wall, the DO NOT PRESS button. 3 clue notes lead to the red valve that opens the hidden lab.
- **Player labs** (`Shared.LabConfig`): 12 adjacent plots, grid build mode (PC + touch), 20 items (4 pass-only cosmetics), lab levels expand the build area & item cap, research equipment gives passive lab XP, visit any lab, per-player build permissions, 1 layout slot (3 with the pass), everything saved.
- **Game passes** (`Shared.GamepassConfig`): VIP (+10 % credits, gold nameplate & trail), Lab Decor Pack, Extra Lab Slots, Emote Pack, Alien Skins. Ownership verified on the server; rewards only after Roblox confirms the purchase.
- **Always daytime**: `Lighting.ClockTime` locked at 13.5 by `WorldService`. Ceilings/slabs don't cast shadows so interiors and the sewer stay bright.

## Controls

PC: **WASD** move · **E** interact · **Q** alien ability · **F** swipe (or click) · **T** transform · **1–4** gear · **M** missions · build mode: click place, **R** rotate, **X** exit.
Mobile: thumbstick + on-screen ability buttons (right, above jump), hotbar (bottom), menu column (left), tap-to-place + PLACE/ROTATE buttons in build mode.

## Map

![surface](art/map_topdown_surface.jpg)
![underground](art/map_topdown_underground.jpg)

![overview](art/map/01_overview.jpg)
![facility cutaway](art/map/02_facility_cutaway.jpg)
![sewer and secret lab](art/map/04_sewer_secret_lab.jpg)
![gang hideout](art/map/05_hideout.jpg)

Compact (~720 × 500 studs). Facility in the middle; Lab District west; Red HQ north-east; scrapyard + Gang Hideout south-east; the sewer runs under it all (utility hatch → pump station → storm drain outside the fence → Hideout basement) with the secret lab under the containment wing. 3D previews (rendered in Blender from the generated place file) are in `art/map/`.

## Project layout

```
build/AlienLab.rbxlx        ← open this in Studio (generated)
src/ReplicatedStorage/Shared       configs + shared modules (UI-free)
src/ServerScriptService/Server     init.server.luau + Services/ (12 services)
src/StarterPlayerScripts/Client    init.client.luau + Controllers/ (17 controllers)
tools/build_place.luau      builds the place (map + lighting + scripts) with Lune
tools/map/*.luau            map generator (facility, exterior, sewer, district)
tools/blender/*.py          Blender: alien family models/renders, 3D map renders
tests/run_tests.luau        803 automated checks
art/                        renders, top-down maps, alien FBX/GLB/.blend
default.project.json        optional Rojo mapping for live-syncing scripts
```

Server services: Data (DataStore + session lock + autosave), Team, Character (spawns, looks, damage/downed, arrest, transform), Shop (passes, forms, cosmetics), Mission, Interaction (doors, prompts, vents, ladders, keycards, gate, breakers, drills, secrets), Escape (states, alarm, Red Response), Drone, Ability, Weapon, Lab, World (always-day lock, signs).

Client controllers: UIKit (design system), HUD, TeamSelect, MissionsUI (+ the in-world board), ShopUI, LabUI, BuildController, IndexUI (+ settings), Notifications, Ability/Weapon input, FxController (VFX), AnimController (procedural animation layer), WorldClient (prompt visibility, waypoint, tracker highlight, alarm lights, status screens), Tutorial, Sound.

## Rebuilding from source

Requires [Lune](https://github.com/lune-org/lune) (`cargo install lune`).

```bash
lune run tools/check_syntax.luau
```

```bash
lune run tools/build_place.luau
```

```bash
lune run tests/run_tests.luau
```

Blender (4.x): `blender -b -P tools/blender/aliens.py -- art/aliens` and
`lune run tools/export_parts.luau && blender -b -P tools/blender/render_map.py -- build/parts.json art/map`.

## Alien models (Blender)

![alien family](art/aliens/alien_family_lineup.jpg)

`art/aliens/` contains `BasicAlien`, `FastAlien`, `StrongAlien`, `FlyingAlien`, `TeleportAlien` as **FBX** and **GLB**, the source `alien_family.blend`, and renders. 1 unit = 1 stud (~5.6 studs tall). In-game the aliens are currently built from primitive parts on the player's R15 body (works immediately with Roblox's default animations, no uploads needed). The meshes are static (not rigged): import them with Studio's **3D Importer** for lobby statues, the Index, or as a starting point if you want to rig custom alien avatars.

## UI direction

Dark charcoal panels with thick dark outlines and moderate rounding, chunky "stud" buttons (bright gradient face + darker bottom lip + outlined bold text), cyan facility accent, team colours only for team identity, short motion (hover 1.04, press 0.94, windows pop 0.86 → 1). Reference research: **Stud-UI-Clean-Roblox** (MIT, © 2026 TemporaryLooker22) — design notes studied, **no code, icons or assets copied**. **Ceniza Port** (cenizaport.org) could not be reached from the build environment (DNS failure), so it was not used.

## What was / wasn't verified

Verified here:
- every Luau file compiles with the real Luau compiler; `selene` lint: 0 errors;
- the place file is generated and re-read successfully; 2,318 parts, 19 doors, 85 interactables, 0 invalid transforms;
- `tests/run_tests.luau`: **803 checks pass** — lab-grid rules, XP/tier curves, every mission objective/marker exists in the map in sufficient numbers, every interactable group has a server handler, every link/door team/remote/tool/prop is defined, plus a mocked end-to-end MissionService run (accept, progress, duplicate rejection, alt steps, rewards, weapon unlock, chain auto-advance, team change) and a mocked escape run against the real map zones (cell → hall → sewer → storm drain → Hideout → respawn → re-escape, Red Response + drone fallback, alarm levels).

**Not** verified (needs Roblox Studio, which can't run in this Linux cloud environment):
- live play-testing in Studio, multiplayer sessions and real phones/tablets;
- runtime-only engine behaviour (physics of abilities, ApplyDescription on every avatar type, prompt/HUD feel on small screens).

Please run *Test ▸ Start* with 2–4 players and a phone emulator before publishing, and report any Output errors.

Other honest notes: sounds use clips that ship with the Roblox client (`rbxasset://sounds/...`) — swap in your own in `Shared.SoundConfig`; animations are a procedural layer over Roblox's default Animate (no uploaded animation assets); game pass IDs are placeholders until you create the passes.
