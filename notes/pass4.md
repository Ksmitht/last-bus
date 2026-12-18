# Pass 4: death animations, monster vision, polish (2026-12-17)

Lead: Opus (this thread). Two agents share this folder (git worktrees don't work here), so **file ownership is strict**:
edit only the files you own, `git add` only your own files, commit often with a clear prefix ("Opus-D:" / "Astra:").

Standing rules (from the owner): the banned-word rule from earlier passes still holds (the rung-in-a-tower object and the
sound it makes: never in code, comments, tests, art, sounds or text). Before every commit, run `git grep -n -i -E "b[e]ll|t[o]ll"` (the brackets
keep this file from matching itself): it must come back empty. The killer is only "The Night Caller". No blood or gore: captures
are darkness, mist, a whisper and a drag. Never print, log or commit the Open Cloud key, the owner's Roblox user id, or
any personal path or name; `scripts/upload.luau` reads the creator id from env `LASTBUS_CREATOR_ID`.

## The owner's answers (12 questions)

1. Final death (second catch): **he grabs them, they fall and are dragged backwards into the fog, clawing at the ground, then vanish.**
2. First catch (Down): **collapse hard, then crawl very slowly** toward teammates while waiting for a rescue.
3. Victim's view of the final death: **third-person cutaway**: the camera pulls out of their head so they watch their body being taken, then fades to black.
4. Nearby survivors **see the full animation** in the world.
5. Monster player vision: **predator sight**: world brightly readable in a cold blue-grey; survivors stand out warm, especially with a light on.
6. Monster player fog: **thin**, pushed far out; still moody.
7. Monster sees survivors through walls: **after a Blackout (as now) AND briefly anyone who sprints, wades or makes loud noise nearby.**
8. Monster player camera: **third person** (sees his own body and long arms).
9. Polish focus: **Night Caller AI, HUD and menus, sound and scares.**
10. Difficulty: **too hard**. Make survival more forgiving.
11. Monster strike: **lunge animation on every strike** (misses read clearly) **plus a grab when it connects**.
12. When done, the lead pushes to the public GitHub repo (privacy scrubbed).

## Owner's second message (added mid-pass, 2026-12-17)

Use **three agents**. Plus:
13. **Very visible instructions and directions**: where the keys are and what to do next. The game is confusing right now.
14. **Polish the map.**
15. **More scary noises** when certain things happen.
16. **Animations** for doors, for putting a fuse into a breaker box, for jumping, and for walking into water.
17. **Footsteps sound different** on the road and on inside floors.
18. **The Night Caller makes many different sound cues and groans that echo through the map.**

## Ownership (UPDATED for three agents; this replaces the first version)

**Opus-D (gameplay, server, HUD, guidance):** `src/Rounds.luau`, `src/Keeper.luau`, `src/Nightfall.luau`,
`src/shared/Config.luau`, `src/server/*` EXCEPT `Terrain.server.luau` and `Weather.server.luau`,
`src/client/Lobby.client.luau`, `src/client/Intro.client.luau`, `tests/*` (except other agents' prefixes), `scripts/*`,
`notes/opus-d.md`.

**Astra (3D animation, monster vision, map):** `src/Effigy.luau`, **new** `src/client/Bodies.client.luau`,
`src/client/Graphics.client.luau`, `build.luau` (the map), `assets/*`, `art/*`, `src/server/Terrain.server.luau`,
`src/server/Weather.server.luau`, `notes/astra.md`, tests `tests/e_*.luau`.

**Astra-S (sound + interaction animations):** `src/Score.luau`, `src/shared/Sounds.luau`, `src/shared/AssetIds.luau`
(never by hand except to add ids of existing Roblox library sounds), `src/client/Atmos.client.luau`,
`src/client/Voice.client.luau`, **new** `src/client/World.client.luau` (door, fuse, jump and water animations),
`notes/astra-s.md`, tests `tests/f_*.luau`.

If you need a change in another agent's file, write the request at the top of your notes file and in your final
summary; don't edit their file. `build.luau` already packs every `src/client/*.client.luau` into StarterPlayerScripts,
`src/shared` into ReplicatedStorage and `src/server` into ServerScriptService, so new scripts need no build change.

## Contract additions for items 13–18

- **Guidance (Opus-D, Nightfall + server):** a large, always-readable objective card at the top ("1. Find the amber fuse
  boxes in Millrace (2 of 3)", "2. Switch on the Millrace relay", "Get to the bus!") plus an in-world waypoint (beam or
  pulsing marker + distance + on-screen edge arrow) to the NEXT thing: nearest ready fuse box / relay / bus; when a
  locked door is in the way, or the player has walked into a locked door, point to the matching key and say so
  ("The Chapel Street door is locked: the key is in the Mercantile, 40 m"). Downed teammates take priority. Works on
  phone and controller, can be toggled down to a minimal mode in settings, never shows the Night Caller's position.
  Short first-night tutorial tips (one at a time). Opus-D sets on locked-door attempts: door panel attribute `RattleAt` (time).
- **Map (Astra, build.luau):** polish for readability and dread: each district gets a clear landmark and lighting that
  helps navigation; key and fuse-box spots readable from doorways (warm glow or signage), fix floating/clipping props,
  richer interiors. **Floor materials are a contract for footsteps**: roads `Asphalt`, sidewalks/porches `Concrete` or
  `Pavement`, interior floors `WoodPlanks` (or `Wood`; tiled rooms `Slate`/`Marble`), stairs as their floor, gravel paths
  `Pebble`, lawns/terrain `Grass`/`Mud`, bridges `WoodPlanks`/`Metal`. Keep the irregular (non-square) map shape. Keep
  the part count and lights within the a_perf budget.
- **Footsteps (Astra-S):** every character (local and others; not hidden ones; the Night Caller has his own) plays steps by
  `Humanoid.FloorMaterial` and speed (walk/run/crawl), with distinct sets for road, concrete, wood floor, gravel, grass/mud,
  metal, shallow water (wading). Replace Roblox's default running sound.
- **Night Caller voice (Opus-D emits, Astra-S plays):** Keeper/Rounds set token attributes `Cry` (kind) and `CryAt` (time)
  for synced moments: `"Groan"` (unleash, idle stalking every 25–60 s, far), `"Howl"` (loses a target), `"Shriek"` (chase
  starts), `"Click"` (close stalking), `"Rattle"` (searching hiding places), `"Breath"` (very close, behind a wall),
  `"Taken"` (after a final catch, far and long). Astra-S builds MANY variants per kind (pitch/layer/offset combinations of
  library sounds) and makes them echo through the valley (EchoSoundEffect/ReverbSoundEffect plus delayed quieter copies
  from the valley walls / district edges); farther listeners hear later, darker, more reverberant versions. Astra-S may add
  extra local-only ambience cries but must not reveal his exact position more than the synced ones do.
- **Scary noises on events (Astra-S):** hook existing client signals and attributes (Door, Glass, Click, Power, Trip,
  Unleashed, Blackout, Captured, Search, key pickup via the player's `Keys` attribute, low battery, relay ready, climax,
  Down/Taken of teammates, `RattleAt`). Layered, varied, never ear-splitting, captioned through Score.onCue.
- **Interaction animations (Astra-S, World.client.luau, client-side only, no gameplay change):** doors (server already
  tweens the hinge; add the feel: a push lean, overshoot settle, latch, dust, creak timing; a locked rattle on `RattleAt`),
  fuse boxes (cabinet `Mode` goes `Ready` → `Done` and a `"Click"` event fires: the panel door swings, a fuse slides
  in, sparks, the indicator lamp blinks then holds), relays (lever throw on power), jumping (take-off scuff, landing dust/
  camera dip for the local player by floor material), water (entering: splash burst and ripples; wading: wake trail and
  drips when leaving; uses the `Wading` attribute and Land.inWater). Sounds for these via Score functions it owns.

## Interface contract (both sides build to this; times are `workspace:GetServerTimeNow()`)

### Player attributes (set by server, Rounds.luau)
- `Status`: unchanged values `Playing | Down | Out | Escaped` (plus whatever exists today).
- **`Down`**: the character is no longer anchored or seated. Humanoid `WalkSpeed = Config.Crawl.Speed` (about 2.5),
  `JumpPower/JumpHeight = 0`, `AutoRotate` on. Server sets `DownAt` (time) when it starts. The Rescue prompt stays on the root.
  Stand-up clears `DownAt` and sets `StoodAt` (time). Clients (Bodies.client) pose every Down character: hard collapse
  (~0.6 s), then a prone crawl cycle while moving, a curled shiver while still. Humanoid hip height / collision stays
  server-side (Opus-D picks whatever keeps the character on the ground; Astra only drives `Motor6D.Transform`).
- **Final catch** (second catch, `Out`): the server does NOT destroy the character immediately any more. It sets
  `TakenAt` (time), `TakenFrom` (Vector3: where the Night Caller's token stood) and `TakenTo` (Vector3: a point
  `Config.Taken.Distance` (~18) studs away, on the ground, away from the Night Caller and preferably toward thicker fog /
  off the lit street; never in water). It anchors the root, then `Config.Taken.Duration` (~4.2 s) later destroys the
  character and sets `Status = Out` (keys etc. handled as now). During that window `Status = "Taken"` (new value: HUD,
  rescue, guide, spectate and every `Status` check must treat it like `Out`, never like `Playing`).
  Server moves the anchored root along the drag path (TakenFrom → TakenTo, eased, feet-first, face down) so every client
  sees the same position; Bodies.client adds the pose (arms reaching back, fingers clawing, legs limp) and the mist
  swallowing the body over the last second (local transparency fade + mist particles).
- `Revealed` (bool, existing): now also set for `Config.Reveal.Noise` (~2.5) s when a survivor sprints, wades or makes
  noise ≥ 0.6 within `Config.Reveal.Range` (~70) studs of the Night Caller player (Hunter mode only). Blackout reveal unchanged.

### Night Caller token attributes (`Marks.Presence`, set by Keeper/Rounds)
- `Act`: `"" | "Lunge" | "Grab" | "Drag"`, with `ActAt` (time it started) and `ActTarget` (Vector3).
  - `Lunge`: every Hunter strike (hit or miss), and the AI's final 0.35 s before a catch. Duration 0.45 s.
  - `Grab`: on any catch (first or final). Duration 0.9 s. Token stays put and faces the victim.
  - `Drag`: AI only, on a final catch: the token walks backwards with the victim along TakenFrom→TakenTo for the drag,
    then fades back to its normal behaviour. In Hunter mode there's no Drag on the token: the player gets control back
    after the Grab and the victim is pulled into the fog by the mist itself (Bodies.client shows mist tendrils/particles
    around the ankles instead of the hands).
  - Server clears `Act` back to `""` when it ends. Effigy.luau animates all three for every viewer, including the
    Night Caller player in third person.

### Monster player (Hunter mode, role `Keeper`)
- Camera: third person. Server sets `CameraMode = Classic`, `CameraMinZoomDistance = 8`, `CameraMaxZoomDistance = 16`
  for that player during the night and restores `LockFirstPerson` (min/max as before) after. Nightfall stops drawing the
  calm token for the local keeper and draws his real token so he sees his own body; his character stays cloaked.
- Vision (Astra, Graphics.client): when `me.Role == "Keeper"` and Mode is Hunter: predator sight grade (cold blue-grey,
  lifted shadows, readable streets, mild vignette, no darkness), FogEnd pushed far out (thin), atmosphere thinned.
  Nightfall's old `keeperTint` is removed by Opus-D; all keeper post-processing lives in Graphics.client.
- Survivors warm (Opus-D, Nightfall updateReveals): a soft warm Highlight (Occluded depth, low fill) on survivors the
  keeper can actually see within ~140 studs; brighter warm fill if their flashlight is on; `AlwaysOnTop` while `Revealed`.

### Sounds (Astra-S, Score.luau), new functions clients call (guard each with `type(Score.x)=="function"`)
- `Score.lunge(pos)`, `Score.grab(pos)`, `Score.drag(pos, duration)` (scrape + clawing + muffled cry, travels with the body),
  `Score.collapse(pos)` (body hitting the ground), `Score.crawl(pos)` (soft drag scuffs, called by Bodies.client while crawling).
  Captions: kinds `Lunge`, `Grab`, `Drag`, `Collapse` through `Score.onCue` (Opus-D adds caption text).

### Difficulty is "too hard" (Opus-D owns the numbers, Config.luau)
Make survival more forgiving without killing the fear. Starting point (tune with tests): longer rescue window (35 → 50 s),
longer post-rescue immunity (12 → 16 s), Night Caller AI chase speed down a little and a longer give-up when line of sight
is broken, fewer fuse boxes needed per district, Unleash 480 → 540, a clearer objective guide. Hunter mode stays balanced
via HunterScale.

## Tests
Run Studio tests with `scripts\runall.ps1` (it takes `tools\studio.lock`, shared between agents; never kill a Studio you
didn't start). Build first (see notes/opus-p.md for the build command). Each agent adds its own tests for its features
(`tests/d_*.luau` for Opus-D, `tests/e_*.luau` for Astra; Astra may add test files under tests/ with that prefix only).
Before finishing: full suite green, compile + analyzer clean on your files, banned-word grep empty.

## Lead integration (2026-12-18)

Both Codex agents stopped on a usage limit after committing their features; the lead committed their last test fix and
notes. Lead changes: a_terrain sets the token after `hunt()` (Astra's request); standing survivors can jump
(`Config.Jump`: 3.2 studs, landing noise 0.35, none while Down / hiding / held / as the Night Caller player), because
Rounds had jumping off for everyone and the owner asked for jump animations (Astra-S's request); d_capture checks it.

Full suite on a fresh build (LastBus_L.rbxl, 14152 instances, 12864 parts, 152 lights), one run each: **33/33 pass**
(a_assets/a_assets2 "no script errors", layout "unreachable 0", every other test ">> OK"), including e_poses, e_world,
f_crew, f_score, f_world, d_capture ("rescue while crawling, jump back"), d_lure "40/40 lured", a_perf.

Not verified by eye or ear: the new animations, footsteps, cries and HUD on real PC / phone / controller. A playtest is
the next step.
