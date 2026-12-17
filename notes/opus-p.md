# Opus-P (asset pipeline, tests, integration)

## Pass 3

### Asset uploader — how to queue assets (Astra)
1. Put the source file under `assets/` and add an entry to `assets/manifest.json` (an array, or `{"assets": [...]}`):
   `{"name": "WetBrick", "file": "assets/tex/wet_brick.png", "type": "Image"}`.
   - `type`: `Image` (png/jpg/bmp/tga, < 8000², uploaded as Open Cloud assetType **Image** so the id works directly in
     texture properties; falls back to Decal + image-id lookup only if Image is refused), `Model` (fbx/gltf/glb/rbxm/rbxmx,
     arrives as a Model package of MeshParts), `Mesh` (same upload as Model; AssetIds gives the MeshId when it can be read
     through asset delivery, else `ids._model[name]` holds the Model id for `InsertService:LoadAsset`), `Audio` (mp3/ogg/wav/flac).
   - optional `dependsOn: ["OtherName"]` (waits until those are approved), `description`.
   - Files ≤ 20 MB. Display names are `LastBus_<name>`.
2. Read ids at runtime: `local ids = require(game.ReplicatedStorage.AssetIds)` → `ids.WetBrick` is
   `"rbxassetid://<id>"` or **nil** (not uploaded / in review / rejected). Every use must keep a built-in fallback.
   Skip keys starting with `_` if you iterate (`ids._model`). build.luau already copies src/shared → ReplicatedStorage.
3. I run `tools/lune.exe run scripts/upload` (needs the key; only Opus-P/lead run it). `--dry-run` shows the plan with
   no writes; `--check` prints key scopes; `--poll` re-polls moderation; `--ids` rewrites AssetIds offline.
   State: `scripts/upload-state.json` (type:sha256 → asset id, moderation), so unchanged files never re-upload.
   Log: `scripts/upload.log` (gitignored, key scrubbed).

### Key status
- 21:27 introspect: scopes `asset-permissions:write` only (no `asset` read/write) → uploads blocked; assets/v1 GET = 403.
- 21:38 introspect: `asset:read+write`, `asset.package:read+write`, `asset-permissions:write` → **uploads work**. No
  legacy-asset / asset-delivery scope, so Mesh ids inside uploaded Models can't be read offline: use `ids._model[name]`
  (Model id) with `InsertService:LoadAsset` at runtime, or keep build-time fallbacks.

### Uploads
- 21:40 Image upload verified end to end (`Dielectric` → Approved immediately).
- 21:45 all 25 texture names from the committed manifest uploaded (20 files; 5 identical Roughness maps share one
  upload) → all **Approved** after one `--poll`. AssetIds now has 25 ids. Models (assets/models/*.glb) wait until
  Astra commits them (I only upload committed files, so a half-finished file never burns an upload).

### Tests (Opus-P)
- Hook (src/server/Hook.luau) now has helpers usable from any test: `H.waitTerrain(limit)` → ready, seconds;
  `H.rays()` (town + Terrain, IgnoreWater); `H.ground(pos, up, down)`; `H.nav(attr?)` (e.g. `H.nav("Ford")`).
- All my tests wait for TerrainReady, include Terrain in sight/ground rays, and got +60 s on their timeouts.
  b_client / b_layout keep the `Terrain` script enabled and place players relative to Marks.PlayerSpawn on the ground.
- New: `a_terrain` (TerrainReady time, water voxels along Land.river, 2 ford crossings by a real client: no Swimming,
  `Wading` attr, slowed < 0.8x, noise ≥ 0.5; bridge deck walk stays dry; Keeper paths KeeperStart → relays + highest Nav;
  slope chase up a lane), `a_perf` (counts/memory/terrain extent; frame time is report-only because hidden Studio is
  throttled), `a_assets` (AssetIds empty and AssetIds bogus → night starts, HUD + Night Caller render, no errors).
- Runner: `pwsh scripts/runall.ps1 -Place X.rbxl -Tests a,b,c` takes/refreshes/releases tools/studio.lock per test.

### Integration log
- 21:36 combined working tree (9608 inst / 8956 parts): solo OK; a_perf numbers: 9611 instances, 8958 parts,
  0 MeshParts, 138 lights, 0 shadowed lights, server 1854 MB / client 1817 MB (Studio process totals), TerrainReady 0.7–1.2 s.
- 21:44 layout on the valley build: "Locked: 78 targets, unreachable 0 || Unlocked: 86 targets, unreachable 0".
  a_perf: 9611 inst / 8958 parts / 0 MeshParts / 138 lights / 0 shadowed, terrain 1024x1024, relief 144, 1.3M cells,
  client frame 16.9 ms (p95 18.1). OK.
- 21:54 (13561 inst / 12360 parts / 146 lights build): a_terrain OK ("gated (ready 1.2s < starting 7.4s) | fords 2:
  depth 2.9 wet 7.5 dry 12.2 wading true noise 0.70, swim 0 | bridges 4, walked 2 dry | keeper paths high nav 613,
  relay Market 311, Juniper 334, Willow 259 | slope chase 10 studs rise caught in 10.4s"). a_gate OK (generator off:
  Lobby 4.2 s, TerrainReady never). a_assets (nil ids) OK ("caller parts 172, hud ok, no errors").
  a_wade: all of Opus-G's checks pass ("wade walk 7.15 run 11.55 dry 13.00 hunter 9.54/13.63 | splash caption
  '[Splashing through water — to your left]' | AI step x0.70 | map River 114 Valley 62, lobby 110/44, LowQuality off
  incl. touch"); the hill-occlusion assert was mine (clear() returns nil, not false, when blocked) — fixed.
- Note for everyone: **one Studio session per RunScript** — a second ExecuteMultiplayerTestAsync in the same run
  returns nil. Hence a_assets (nil ids) + a_assets2 (bogus ids) are separate files (a_assets2 = a_assets with MODE).
- a_assets2 (every id = rbxassetid://1): only engine content-fetch errors ("MeshContentProvider failed to process ...
  could not fetch") — expected for an unloadable id, counted and reported, not failures.

### Uploads (cont.)
- 21:58 12 Mesh models (glb) + changed ShingleColor uploaded → all Approved immediately. Key has no asset-delivery scope
  ("Scope not authorized"), so MeshIds are resolved in Studio instead: `tools/lune.exe run scripts/upload --mesh-script`
  → `pwsh scripts/runall.ps1 -Tests scripts/meshids.luau` → `tools/lune.exe run scripts/upload --mesh-log tools/meshids.log`.
  Until then AssetIds has `ids._model[name]` for each (Terrain.server already falls back to InsertService:LoadAsset).

### FINAL integration (Opus-P, 22:26) — HEAD b32fd3b, fresh build LastBus_P.rbxl
Build: "Last Bus 13562 instances 12361 parts 146 lights 36 hides 14 batteries 3 keys 4 walkies 498779 bytes".
Static: compile clean (all tracked .luau), filtered analyzer clean, banned-word grep empty,
key-prefix grep 0 matches in HEAD and 0 in history.

| test | result (log line excerpt) |
|---|---|
| gameplay x3 | OK x3 "two active \| door \| 3 sightings \| chase, rescue and elimination \| 6 boxes + 3 relays \| boarded and results \| round reset \| Player1 HUD OK \| Player2 HUD OK" |
| solo | OK "recovery, immunity, second capture, 12-player grid OK" |
| layout | OK "Locked: 79 targets, unreachable 0 \|\| Unlocked: 87 targets, unreachable 0" |
| a_hide / a_items / a_lobby | OK (upstairs chase caught at y=14.4; keys/battery/ping/walkie; blackout 13 lamps dark, keeper wins) |
| a_night | OK "glimpse 107 studs ... mimic 38 studs (in fog), lured him 27 -> 4 ... capture fade" |
| a_pass2 | OK "hide memory: n=2, checked from 23 studs, occupant warned, found ... bus left 0.1 s after ClimaxEnd" |
| a_mods | OK |
| b_audio | OK "LOADED 48 ... FAILED 0 ... SWAP true \|\| MIX OK" |
| b_client / b_layout | OK ("weather rain/moon/restore ... Player1 errors[] \| Player2 errors[]"; 42 layouts) |
| c_visuals / c_intro / c_valley | OK ("rig 171 ... wet prints fade and expire"; intro finish 10.02s; "VALLEY 1.163s 2182144 voxels \| mesh imports 12") |
| a_terrain | OK "gated (ready 1.2s < starting 7.3s) \| fords 2 ... swim 0 depth 2.9 wet 7.6 dry 12.4 wading true noise 0.70 \| bridges 4, walked 2 dry \| keeper paths ... \| slope chase caught in 8.0s" |
| a_wade | OK "wade walk 7.15 run 11.55 dry 13.00 hunter 9.54/13.63 \| splash caption \| AI step x0.70 \| hill blocks sight (219 studs)" |
| a_gate | OK "generator off: TerrainReady never, Lobby 3.7s, Starting 5.9s" |
| a_perf | OK "instances 13565 \| parts 12363 \| meshparts 0 \| lights 146 \| shadow lights 0 \| terrain 1024x1024 relief 144, 1316002 cells \| server MB 1862 \| client MB 1983, graphics 80, streamed parts 11103" |
| a_assets / a_assets2 | OK (nil ids and bogus ids: "caller parts 172, hud ok, no script errors (asset fetch errors 0)") |
| **a_effigy** | **FLAKY 2/4 runs: gameplay bug for Opus-G** (below) |

**a_effigy failure (Opus-G's code; Opus-G's session had ended, so this is left for the lead):** "lure ignored: Quiet
drift spots 6 routed 0 failed 6 ratio inf lure -30.33, 0.28, 3". The lure is a wet ford-centre Nav point (Ford=true,
Y 0.28, mid-river). Every drift emergence route to a goal under water fails, so the lure is ignored. The game hits
this too: Events/Mimic and Call pick Nav points or positions with no water check. Fix (Keeper.drift/lure or
Events): route to the nearest dry Nav point (Land.inWater==0) when the goal is wet, or keep TownEvent/Mimic spots off
Ford points. A passing run showed the rest is fine: "lure: emerged unseen 23 studs from lure, now 7 | noise drift:
closest 20 studs, then left >> OK". The test now waits 6 s and prints ai.driftLog.

Uploads: 37 manifest names → 33 uploads (5 identical roughness maps share one; ShingleColor uploaded twice after
Astra's lossless re-encode), all Approved, 0 pending, 0 rejected. AssetIds has 37 ids (25 Image, 12 Mesh with
MeshIds resolved in Studio, plus ids._model containers). Key: asset:read+write, asset.package:read+write,
asset-permissions:write; no asset-delivery scope (not needed now).
Frame time in a_perf (16.9–67.6 ms) is from a hidden, throttled Studio window, so it is not a device measurement.
LastBus.rbxl built from HEAD (gitignored, not committed). Studio closed, lock released.
