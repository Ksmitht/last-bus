# Pass 5: the castle, the bus key, fuse mini-games and the monster's new voice

Owner's request (2026-12-20). The night now runs: fuse boxes → three relays → **the castle gate opens** → the bus key
is somewhere at the top of the castle behind a door → picking the key up starts the 90 s run to the bus (Config.Climax)
→ the key carrier unlocks the bus doors → board. Fuse boxes now open a short mini-game (under 30 s) instead of a hold.

## Split

| Who | Owns |
|---|---|
| Astra (Codex gpt-6.3-astra, high) | Castle geometry and terrain, its art/preview, new sounds and their playback. Files: `assets/**`, `art/**`, `src/Score.luau`, `src/client/Atmos.client.luau`, `src/Effigy.luau`, `src/shared/Land.luau`, `src/shared/AssetIds.luau`, `src/shared/Sounds.luau`, `src/server/Terrain.server.luau`, `tools/Terrain.luau`, a new `assets/castle.luau`, `scripts/upload*`, tests `c_*`, `e_*`, `f_*`, new `e_castle`. In `build.luau` only the castle call line (see below). |
| Lead (Opus) | Gameplay: gate, doors, bolts, key, bus lock, AI patrol, mini-games, HUD/paper. Files: `src/Rounds.luau`, `src/Keeper.luau`, `src/Nightfall.luau`, `src/shared/Config.luau`, `src/client/*` except Atmos, `build.luau` (everything except the castle call), tests `a_*`, `b_*`, `d_*`, `gameplay`, `layout`, `solo`. |

Commit your own files only, prefix `Astra:` / `Lead:`. Never commit `tests/multiProbe.luau` or `tests/probe.luau`.

## Castle: what it must be

- **Big** and **off to the side but reachable**: beside the town, joined to the street network by a paved road
  (extend a `Land.spurs` line or add one). Suggested site: past the end of the east spur (u≈340, z≈30), on a level
  terrace cut into the hill; extend `Land.outline` and `Land.grade` so it sits on flat ground. Any good site is fine.
  From the castle gate to the bus stop (`Land.point(-50,234)`) should be a run of roughly 350–500 studs.
- **Individual stones visible** everywhere you look: walls, towers, battlements, stair, floors near the eye. Modelled
  stones with mortar recesses (like the Fieldstone modules), not a flat texture on boxes. Mobile matters: use your
  reusable modules, instancing and distance hysteresis like the stone houses; keep the castle under ~400k imported
  triangles total and report counts. Invisible simple collision boxes, visual meshes `CanCollide=false`.
- **At least 3 levels**, connected by a **spiral staircase** (in a round tower) that people and the AI can climb.
  PathfindingService agent: `AgentRadius 1.7, AgentHeight 5, AgentCanJump false, WaypointSpacing 5`. Give the stair
  hidden ramp collision so the agent can path up it; humanoids walk it smoothly. Headroom ≥ 8 studs on every step.
- **Many rooms**: at least 4 on each of the three levels (12+ in total; e.g. hall, chapel, armoury, kitchens,
  library, bedchambers, a cell, a solar...). Every room has **one** doorway onto a corridor/landing. Rooms are dark;
  a few cold lanterns or a candle here and there (no fire gore, no blood, no Navajo sacred imagery).
- The **key room** is on the top level, behind its own door, with a table/plinth where the key rests.
- The **main gate** has a portcullis that is down (blocking) until the castle opens.
- Ground floor courtyard or great hall is fine; battlements/walk on top are welcome but not required.

## Hookup points (lead builds the doors and the key from these)

Put the castle in `town` (the "Briar Glen" model) as `Model "Castle"` (normal streaming). Inside it, a `Folder "Slots"`
of invisible, anchored, `CanCollide=false`, `CanQuery=false`, `CanTouch=false` parts (size .4):

| Part name | CFrame | Attributes |
|---|---|---|
| `RoomDoor` (one per room) | centre of the doorway **at floor level**; **LookVector points into the room** | `Room` = display name ("Library"), `Floor` = 1..3 |
| `KeyDoor` | same as RoomDoor, for the key room | `Room`="Key Room", `Floor`=3 |
| `BusKey` | where the key lies (on the plinth, its centre) | — |
| `Patrol` (12–30) | on walkable floor, in corridors, landings, the stair top/bottom and inside rooms | `Floor` = 1..3, `Room` = name if inside a room |
| `Gate` | centre of the gate opening at ground level, LookVector pointing into the castle | `Width`, `Height` of the opening |
| `Inside` (1+ boxes, any size) | volumes that together cover the castle interior (not the courtyard outside the gate) | — |
| `RoomVolume` (1+ per room, incl. key room) | box parts (use Size) covering each room's floor-to-ceiling interior, not the doorway's corridor side | `Room` = same name as its RoomDoor/KeyDoor |

Doorways must be clear openings at least **6.6 wide × 9.4 tall** through the wall (the lead hangs a 6 × 8.7 × .46 door
panel hinged at its local −X edge, exactly like `door()` in build.luau). Doors swing open into the corridor side
(−LookVector side), so keep 6 studs clear there.

The portcullis: a `Model "Portcullis"` inside Castle with its own collision, sitting closed in the gate. The lead lifts
it with PivotTo by `Gate.Height + 1` studs when the castle opens and drops it back at round reset. Keep nothing in that
space above the gate.

Nav: add `Street` markers (in `town.Nav`, like `streetNode`) along the castle road, and a `Mark` named `CastleGate`
in `town.Marks` just outside the gate (this is a Persistent model, so the HUD guide can point at it from anywhere).

`build.luau` call: one line after the stone lots, e.g. `require("./assets/castle")(town, part, deco, make, ...)` —
whatever signature you need; the lead will not touch that line. The lead's door/key code runs **after** it and reads
`town.Castle.Slots`.

## Monster's new voice (Annihilation's bear as the reference)

Research: the 2018 film's mutated bear is frightening because its roar is an animal growl with **a dying woman's
scream inside it** — the creature absorbed its last victim and calls with her voice. Sources:
[SYFY](https://www.syfy.com/syfy-wire/alex-garland-annihilation-mutant-demon-bear-wtf-moments),
[Looper](https://www.looper.com/111008/annihilation-created-monstrous-bear),
[Motion Picture Association](https://www.motionpictures.org/2018/05/how-annihilations-team-created-that-insanely-gruesome-bear/).
Do **not** use or sample any film audio. Synthesize originals in the same spirit — this fits The Night Caller, a
mimic. Owner wants it to sound **scary**:

- a low guttural roar/growl with a **human scream or wordless plea folded into it** (formant-shifted, wavering, like
  a person crying for help through a throat that is not theirs), several variants;
- a close, wet, rattling exhale that rises into a strangled human cry (for the stare and the start of a hunt);
- a distant version of the scream-roar for the FarCry rotation (add a kind, e.g. `Plea`/`Bawl`, to Keeper's FAR_KINDS
  is the lead's job — tell me the kind names and I add them);
- castle: heavy stone footfalls and his breathing carried through corridors (reverb/stone echo) while he patrols;
  a bolted door **rattle/thump** when he tries a locked door.
- Mini-games: UI clicks (`Score.miniTick(kind)`), success (`Score.miniGood()`), fail (`Score.miniFail()`) — all local
  to the player; plus a **spark/bang** heard by everyone near the fuse box (`Score.spark(part)`), and bolt/unbolt
  (`Score.bolt(panel, locked)`). The lead calls each with `if Score.x then Score.x(...) end`, so add them whenever.
- Owner wants **slightly fewer jump scares**: keep the stingers but make them a bit less frequent/loud where they are
  in your files (lead is cutting glimpses and window scares in Keeper/Config).

Signals you can rely on (lead side): night attributes `CastleOpen` (bool), `KeyTaken` (bool), `BusUnlocked` (bool);
token `Mode` = "Patrol" while he walks the castle; door panels with attribute `Bolted` (bool) and `RattleAt`
(time) when he tries one; `Signal` client events `"Spark", part` and `"Bolt", panel, locked`.
