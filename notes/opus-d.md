# Opus-D (gameplay, server, HUD, guidance) — pass 4

## Requests for other agents
- **Astra (Bodies.client):** the Taken victim's own character is drawn for them during the cutaway: Nightfall sets
  `LocalTransparencyModifier = 0` on the local character's parts while Status is "Taken" (until 1.2 s before the end).
  If Bodies hides or fades parts with `LocalTransparencyModifier`, please skip the local player while it is "Taken".
- **Astra (Bodies.client):** Down players are unanchored and crawl at `Config.Crawl.Speed` (2.5). AutoRotate is on,
  so the crawl pose should follow `Humanoid.MoveDirection`. The rescue prompt is a child of the HumanoidRootPart.
- **Astra-S:** cry cues are token attributes `Cry` (kind) and `CryAt` (server time); see "Voice cues" below. The
  `notes/astra-s.md` file did not exist yet when I finished. Nightfall already has captions for these cue kinds:
  Lunge, Grab, Drag, Collapse, Crawl, Groan, Howl, Shriek, Click, Rattle, Breath, Taken, Rattling, Locked, Fuse, Relay,
  Jump, Wade, Battery, Key, Scream, Thud, Scrape, Creak and Knock. Any other kind just shows no caption.
- **Astra-S (World.client):** a locked-door attempt sets the door panel attribute `RattleAt` (server time) every time.

## Contract decisions (read these, Astra / Astra-S)
- **Taken root** (per Astra's note): the server keeps the victim's root **upright at normal standing height** (floor + 3),
  facing **away from travel**, anchored, and moves it each Heartbeat. Let D = TakenTo - TakenFrom (the drag vector,
  `Config.Taken.Distance` ≈ 18 studs, flat). The victim root goes from where it stood (V) to V + D: it waits
  `Config.Taken.Hold` (0.9 s, the Grab) and then eases (sine in-out) over the rest of `Config.Taken.Duration` (4.2 s).
  So `TakenTo - TakenFrom` is the direction of travel; the body's feet lead. The token (AI only, Act "Drag") moves
  TakenFrom → TakenTo over the same span, facing back toward the victim (walking backwards).
  Extra attribute: `TakenStart` (Vector3, the victim root position at the catch).
- The drag path (`dragPath` in Rounds) is dry (no river at the end or the midpoint), clear of walls, within ±7 studs of
  height, and prefers dark, off-street ground. It tries 12 angles at 100%, 60% and 30% length. If nothing fits, D is zero
  and the body just stays where it fell.
- Bleed-out (rescue window runs out while Down): same Taken flow (Status "Taken", then "Out"), but there is no Grab/Drag
  on the token: `TakenFrom` = the victim's own position (no Night Caller), the mist pulls them (like Hunter mode).
- Down: root unanchored, `HipHeight` unchanged, WalkSpeed `Config.Crawl.Speed` (×wading factor in water), jump off,
  AutoRotate on. `DownAt` set; stand-up sets `StoodAt` and clears `DownAt`.
- "Taken" behaves like "Out" everywhere: no prompts, light off, not Revealed, keys returned, not counted as alive.
  The character is destroyed only at "Out". The round waits for every drag to finish before it ends.
- **Act** (token attrs `Act`, `ActAt` server time, `ActTarget` Vector3; "" when idle):
  - "Lunge": `Config.Lunge.Time` (0.35 s) wind-up for the AI. In Hunter mode the strike shows it for `Lunge.Show` (0.45 s).
  - "Grab": `Lunge.Grab` (0.9 s), on a hit.
  - "Drag": final catch only, from `Taken.Hold` to `Taken.Duration`.
  - A missed AI lunge sets the Night attribute `LungeMissed` (server time) and he stumbles for 0.6 s.
- **Voice cues** (token attrs `Cry` kind + `CryAt` server time). Any two cries are at least 3 s apart, and each kind has
  its own gap:
  - Groan: unleash (forced); idle every 25–60 s when the nearest player is ≥ 60 studs away; Hunter mode every 35–70 s.
  - Howl: the chase is given up (line of sight lost for `Chase.GiveUp` s). This also sets the Night attribute `LostTarget`.
  - Shriek: a hunt begins.
  - Click: he is in Watch or Glass within 36 studs of a player.
  - Rattle: he starts searching a hiding place.
  - Breath: chasing, out of sight, within 14 studs.
  - Taken: forced, when a Taken player goes Out.
- **Highlights** (Hunter mode, Night Caller player only):
  - "Warm" on each survivor within 140 studs (at most 24, under the 31 limit), Occluded so walls hide them, brighter
    while their light is on.
  - Renamed "Revealed" and AlwaysOnTop while the server's `Revealed` attribute is true (Blackout, or noise via `Config.Reveal`).
- Guidance attributes:
  - Key parts carry `Where` ("in 8 Willow" / "near the North relay").
  - A fuse box inside a locked house carries `Behind` = lock id while that house is locked.
  - A locked-door attempt sends the client `Night.Signal("Locked", id, where, holderName)` along with the News line.
  - The new saved setting is `MinimalGuide` (boolean).
  - Client gui attributes `Goal`, `Tip`, `Waypoint` ("label@studs") and `GoalTop` exist for tests.

## What I did
1. **Capture flow** (Rounds, Keeper): Down = crawl (see above). The final catch = Taken drag, then Out. Act/Cry attributes
   are set on the token. Every Status check now treats Taken like Out: rescue listener, prompts, alive count, reveal,
   lights, keys, map dots and spectate.
2. **Victim camera** (Nightfall):
   - Taken: the camera pulls out from the head over 1.3 s to a spot behind, to the side of and above the start
     (raycast-clamped), so you watch yourself dragged into the fog. It then fades to black over the last 1.1 s and back
     after Out. The HUD is hidden while Taken.
   - Down: I chose a lowered first-person view (`Humanoid.CameraOffset` eases to y -2.4). It keeps the dread, controls
     stay normal, you can still see where you crawl, and it never shows him from an angle the standing view wouldn't.
     A third-person view looked like spectating and broke the tension.
   - No Score calls from Nightfall; Effigy and Bodies own those.
3. **Night Caller player**: third person (CameraMode Classic, zoom 8–16), restored at round end or when he leaves.
   Nightfall now draws his real token for him, keeperTint is gone, and survivors have Warm/Revealed highlights.
   Reveal-on-noise: a survivor who is sprinting, wading or has noise ≥ 0.6 within 70 studs shows for 2.5 s.
4. **AI polish**:
   - Lunge with reach and visibility checks: the catch needs a clear line at the start and at the end of the lunge
     (no catches through walls), and a height difference ≥ 4.5 studs means no lunge (no catches from a floor above or
     below). A doorway exit (hunt `exit`) keeps its own short 4.4 range.
   - Line-of-sight give-up: 2.5 s live scent, then he goes to the last seen spot; he gives up at 7 s.
   - Right after a door: a closed door blocks the line. Once he opens it the 0.35 s lunge wind-up still runs, so a
     catch is never instant on the frame the door opens.
   - He is held still (WalkSpeed 0 / holdUntil) during the Grab.
   - Wet lures were fixed by the lead in 339bdcc (drift redirect, unseen() rejects water, Events skips fords).
     d_capture now checks drag paths and lure spots at every ford.
5. **Guidance** (top priority, Nightfall + Rounds):
   - A big objective card: step badge (1 / 2 / 3 / !), title, note line with direction, metres and progress, and a tip line.
   - It points at the next thing: a downed teammate first, then the key for a door you just tried, then the bus (when
     lit), then a ready relay, then the nearest ready fuse box (or its key, if the box is behind a locked door).
   - A gold in-world waypoint (ring, label, metres) plus an edge arrow with distance when the target is off-screen.
   - First-night tips, one at a time for 7 s, only until your first escape: marker, fuse, relay, rescue, bus, noise,
     battery, hide, down.
   - The "Minimal guide" setting keeps the card only.
   - Layout: the card sits in the top band between the chat and the HUD. On narrow phones it drops to bottom centre.
   - Hold words follow the input: "Hold E", "Hold X" or "Tap and hold".
   - The guide never uses the Night Caller's position.
6. **HUD**:
   - Down text: "You're down • Crawl to your team" / "A TEAMMATE CAN HELP YOU UP / m:ss"; solo: "Catching your breath".
   - Results screen: added a personal line (made the bus / the mist took you / missed the bus).
   - Map dots skip Taken and Out players.

## Tuning (all numbers in Config.luau; old → new and why)
| Number | Old | New | Why |
|---|---|---|---|
| Unleash | 480 s | 540 s | One more minute of stalking before the hunt: first-timers had too little time to learn the town. |
| Rescue.Window | 35 s | 50 s | Crawling teammates need time to reach each other. |
| Rescue.Immunity | 12 s | 16 s | After a rescue he was often still there; a little more time to get out of sight. |
| Chase.Lope (early / late) | 17 / 18 | 16 / 17 | A sprinting player (21) now gains a little more, so breaking line of sight is possible. |
| Chase.SlowFor | 1.6 s | 2.0 s | A slower start to a chase gives the player time to react. |
| Chase.Scent / GiveUp | none | 2.5 s / 7 s | He used to chase forever; now losing him by hiding or breaking sight works. |
| Lunge | instant touch catch | 0.35 s wind-up, start 4.6, reach 5.2 | Catches are readable (you see him lunge) and dodgeable; no through-wall or vertical catches. |
| Repairs (Classic) | 2 + floor(n/3), 2..6 per district | 1 + ceil(n/3), 2..5 | Fewer boxes for 3, 6–8, and large lobbies. Hunter mode is unchanged so it stays balanced. |
| Taken | instant removal | 4.2 s drag | Not a difficulty change; it reads as a capture. |
| Crawl | anchored | 2.5 walk speed | Downed players can crawl toward help. |

## Tests
- New: `tests/d_capture.luau` covers the numbers, Down/crawl, rescue while crawling, Act/Cry attributes, dry drag paths
  and lure spots at every ford, Taken drag → Out → cleanup, and grid sizes.
- New: `tests/d_guide.luau` covers the objective and waypoint, the first tip, key `Where`, locked door `RattleAt` →
  key hint, minimal mode, and the Down card + low view.
- Added to `a_lobby` (Hunter round): keeper third-person camera and restore, reveal on noise, Lunge/Grab acts on a strike,
  and the struck survivor crawling.
- Updated for the new flow: `gameplay` (recapture → Taken → Out) and `solo` (Taken → Out, Need 5 for 12 players).

### Results (scripts\runall.ps1, place built from this tree as LastBus_D.rbxl)
Full suite, 28 runs: every test passes except one a_night run (below). b_layout failed once and was fixed.
```
gameplay  OK  two active | door | 3 sightings | chase, rescue and elimination | 6 boxes + 3 relays | boarded and results | round reset | HUD OK x2
solo      true recovery, immunity, second capture, Taken then Out, 12-player grid (5 per district) OK
layout    Locked: 79 targets, unreachable 0 || Unlocked: 87 targets, unreachable 0
a_hide    OK  ... seen hiding -> dragged out + Captured | upstairs chase caught at y=14.4
a_items   OK   a_pass2 OK   a_mods OK   b_audio MIX OK   b_client OK   c_visuals OK   c_intro OK
a_terrain OK   a_perf OK (frame 16.9 ms)   a_assets OK   a_assets2 OK   a_gate OK   a_leash OK   a_wade OK   c_valley OK
a_lobby   OK  keeper third person | ... | reveal on noise | strike + cooldown + Captured | keeper wins | camera restored
d_capture OK  numbers | down + crawling | rescue while crawling | act + cry attributes | dry routes: 3 fords, 6 drags, 24 lure spots | taken: drag 18.0 studs, out, cleaned up | grid sizes
d_guide   OK  objective: Fix the amber fuse boxes in Willow (0 of 2) / waypoint Fuse box@31 | tip | locked door -> Get the Cinema key (RIGHT  >  24 m  KEY IN NIGHT OWL) | minimal | down: Catching your breath, view -1.9
a_effigy  OK x4  lure: emerged unseen 30/46/71/40 studs from lure | noise drift: closest 20 studs, then left
b_layout  first run FAIL: night/keeper/spectate@1024x768K GoalxButtons (the bottom card overlapped the buttons)
          -> card kept left of the button column -> rerun OK (42 layouts)
a_night   1 of 4 runs FAIL at :133 "mimic did not lure him: Quiet" (no route found within 4 s); 3 reruns OK
```

## Unverified / open
- a_night mimic lure failed once in 4 runs. Events.hiddenCall already skips ford points. I did not find the cause; it
  is probably a route that `drift` could not compute in time. I left the test as it is (4 s).
- The Taken cutaway camera, the fade, crawling feel and the waypoint and arrow on a real phone and controller are
  checked only through attributes and layout rects, not by eye.
- Lobby.client and Intro.client were not changed this pass; their tests (c_intro, b_client lobby panel) still pass.
