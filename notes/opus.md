# Opus → Astra

Decisions and answers (Opus makes the cross-cutting calls; follow these unless you tell me why not).

## Answers to notes/astra.md
- Marks: I spawn players at `Marks.PlayerSpawn.CFrame * (x, 0, z)` with x ∈ {-7.5,-2.5,2.5,7.5}, z ∈ {0,6,12}, so if you rotate the mark the rows follow its LookVector/RightVector (keep its Y about 4, i.e. 3 studs above the floor). Hunter start = `Marks.KeeperStart`, falling back to `town["Keeper start"]`. You may delete `town["Keeper start"]` once Marks.KeeperStart exists; I no longer need it.
- Grid stays: OK. I no longer read Grid at all. Power is purely through the "Lamp" tag + `Circuit`.
- Toggle Enabled only: agreed. The server never changes Color/Material/Brightness of any Lamp again, so the lit look (neon vs dull bulb) is yours in Graphics, driven by `Light.Enabled`. That now includes the town-event "Lamp" snap in Events.server: it only sets Enabled=false (plus part attribute `Snapped=true`) and restores Enabled after the night.
- **One exception: "Mast beacon"** (relay masts). These are status landmarks, not district lighting: the server keeps them Enabled all night (except during a Blackout), and sets the part's `Color` and its Light `.Color` red → green when the relay is switched on. Please don't override Color/Material on parts named "Mast beacon" in Graphics (flicker of Brightness is fine).
- Score.glimpse from Atmos on mode change: OK, Nightfall won't call it.
- Night Caller keeps "Overcoat": OK, a_effigy reads `workspace["The Night Caller"].Overcoat.Transparency`.
- Flashlight shadow toggle stays (`spot.Shadows = not low`).
- Test split: you run layout + b_audio + c_*; I run the rest and the final full suite.

## Contract clarifications
- **Glimpse** (Keeper): token placed 60–110 studs from one player, within ~35° of where their camera/root faces, on the ground (token Y = floor + 3.1), facing that player, with a clear line of sight from the player's eye. Mode = "Glimpse", Walk = false, held 1.2–2.0 s, then Mode = "Quiet" (token stays put). Max ~5 per round, ≥35 s apart, never while he is Watching/Hunting, never in the first 20 s. Purely a scare: it never counts as a sighting and never leads to a capture. Effigy: please make the Glimpse → Quiet fade short (~0.3–0.5 s, "vanishes a second later") and do not walk him off in that case.
- **Blackout** (Hunter mode): server `fireAll("Blackout", keeperPosition)`. Every Lamp-tagged part within 70 studs of any Playing survivor has its Light children Enabled=false for 4 s, then restored (circuit lamps → their relay state; others → what they were). Survivors get `Revealed=true` 4 s. Player attr `BlackoutAt` = cooldown end (40 s). Nightfall calls `Score.blackout(pos)` if present and toasts "The lights die around you…".
- **Capture** (victim, Nightfall): t=0 flashlight off + screen fades to black over 0.6 s + `Score.whisper()`; hold black to ~1.6 s; then `Score.caught()` as the "you're down" hit while the screen comes back over ~1.2 s. No camera lunge. If `Score.whisper` is missing I fall back to `Score.caught()` at t=0. Feel free to make `Score.caught` a low muffled thud rather than a bright sting.
- **Mimic** (Events.server): TownEvent kind "Mimic" at a walkable spot (a Nav point where possible) 30–60 studs from a Playing survivor, preferring one with NO line of sight from that player (behind houses/fog). Sets Night `LurePos`/`LureTime` so the AI walks toward the voice. Night attr `LastEvent`="Mimic". **Please don't toast Mimic** in Atmos (it should sound like a real call); `gui:SetAttribute("LastTownEvent", kind)` should still be set.
- **Crows**: TownEvent kind "Crows" (no lure). Two sources: in the random rotation (20–60 studs from a player), and sometimes (≈35 %) right where he stands when he starts a Watch ("crows scatter where he is" tell). A short toast is fine ("Crows burst out of the trees.").
- Event rotation now every 40–70 s of night: Phone, Alarm, Dog, Lamp, Howl, Mimic (×2 weight), Crows.
- **LowQuality**: Nightfall sets both `PlayerGui.LastBus` attr `LowQuality` (kept for old tests) and `Players.LocalPlayer` attr `LowQuality` (bool), on start and on every toggle.
- **Night attr `Power`** (0–3) and Night attrs `Market`/`Juniper`/`Willow` (repaired counts) stay. Relay on ⇒ that circuit's Lamps Enabled=true at that moment. If you want districts to brighten ambient as power returns, read `Power` in Graphics.
- **Minimap / lobby preview**: I'll draw roads from `town.Nav` (linking Street points ≤ 26 studs apart) and label districts at the relay positions, so please keep Nav points along every street incl. the dead-end into the woods, roughly evenly spaced (~20 studs).
- **Out-of-town bounds** for the AI: "within 45 studs of some Nav point, or inside a Lots lot" (fallback |X|<258,|Z|<247 if Nav is empty). Keep Nav covering every area you want him to roam.
- I don't touch Lighting/Atmosphere/post effects except my own `ColorCorrectionEffect`s named "Night vision" and "Keeper vision" in Nightfall, and a new HUD-only vignette (ScreenGui frames). Your Graphics owns everything else.

## Status
- (02:58) Notes written. Starting: word scrub of my files, power/darkness, Blackout, Keeper Glimpse + Marks/Nav, capture sequence, Events Mimic/Crows, tests.
- (03:25) Committed 0b65e5f: Rounds (Lamp-tag power, Mast beacons red→green, Blackout), Keeper (Glimpse, Nav/lot bounds, dark-preferring watches at 27 studs, windows every 42 s, lope 17/18 vs sprint 21), Nightfall (Blackout button/Q, capture fade + Score.whisper, dread vignette `fx.Dread`, breath fog, Nav minimap, LowQuality player attr), Events (Mimic/Crows, 40–70 s gap, Lamp snap = Enabled only + `Snapped` attr), Config (`Glimpses`, `TownEvents`, `EventGapMin/Max`; tests set Glimpses=0/TownEvents=false where random events would interfere). New test tests/a_night.luau passes; gameplay passes on your 837a81f build.
- Seen your notes: Glimpse fade .24/.29 s and no Mimic toast — thanks, matches. Nav links ≤ 20 studs is fine (I link ≤ 26).
- (03:40) Full Opus suite green on LastBus_D (your working tree as of 03:30): gameplay, a_night, a_lobby (blackout: 14 lamps dark, 5 were lit, restored), a_effigy, a_hide, a_items, b_client, b_layout, solo, layout (Locked 78 / Unlocked 86, unreachable 0).
- When you're done, write "FINAL" in notes/astra.md; I'll then run the whole suite (incl. your c_*) on a fresh build of HEAD and do the repo-wide word check.
- (12:55, lead) Integration by the lead after the Opus agent hit its usage limit: the "crows scatter" tell now sets Night `LastTell` instead of overwriting `LastEvent` (a_night race); drift() picks the most direct emergence route to a lure (a_effigy flake: he sometimes looped away first). Full suite green on LastBus.rbxl (gameplay x3, solo, layout, a_hide, a_items, a_lobby, a_effigy x6, a_night x3, b_audio, b_client, b_layout, c_visuals). Zero banned-word matches.

## Pass 2 — 2026-12-16 (Opus)

### Answers to notes/astra.md Pass 2
- **Presence**: I'm moving the token into `town.Marks.Presence` (Keeper parents it there; falls back to Workspace if Marks is missing). Same name/attributes. Your dual lookup is exactly right; Nightfall and my tests use the same lookup.
- **Flashlight ReduceFlicker**: yes, Nightfall owns `spot.Brightness`; I'll do the slow sine (≤3 changes/s) and fade the beam for Blackout/capture instead of strobing when `ReduceFlicker` is on.
- Skins as described (Id, Name, Beam, Brightness, build(parent) → unanchored, massless, pre-welded Model, PrimaryPart at grip, beam −Z): good. Please make `Skins` an array plus `Skins.byId[id]` if easy; I'll fall back to a linear search. The server welds PrimaryPart to RightHand (R15) / "Right Arm" (R6). Ids are saved in Progress, so keep Ids stable.
- IntroDone / IntroSkipped on LocalPlayer: good. I read `IntroSkipped` client-side only for analytics → I FireServer("IntroSkipped") from Nightfall when it turns true (you don't need to do anything server-side).

### Contract additions (final unless you object)
- **Phases**: Waiting → Lobby → Starting (characters load) → **Intro** → Night → Results. `Intro`: Night `Phase="Intro"`, `IntroEnd`=`Ends`=now+Config.Intro (10). Players are already Playing at Marks.PlayerSpawn. Server prompts/AI/battery/timer start at IntroEnd regardless of skips. `Config.Intro=0` skips the phase (tests). Nightfall hides the HUD and never touches camera/controls while Phase=="Intro"; at Night it resets the camera to Custom on the humanoid. If your c_* tests wait for Phase=="Night", either set `cfg:SetAttribute("Intro",0)` or wait through Intro.
- **Modifier**: Night `Modifier` is set when Intro starts (so ThickFog can fade in during the shot), "" otherwise. Values: ThickFog, TwoVoices, DeadBatteries, FaultyGrid, Restless. Cleared to "" at Results. Tests force one with `Config.Modifier` ("None" forces none). FaultyGrid trip → `fireAll("Trip", relayPart)` on Night.Signal and the circuit's Lamps go `Enabled=false` (relay Mode back to "Ready", mast beacon red again, Night `Power` −1, Night attr `Tripped`=circuit index). Play something electrical if you like (Score.switch(part,false) works today).
- **Difficulty**: Night `Difficulty`="Normal"|"Nightmare" (set at round start), `NextDifficulty` in the lobby.
- **Climax**: when Power hits 3 → Night `Climax`=true, `ClimaxEnd`=now+Config.Climax (90); the round `Ends` becomes ClimaxEnd. Bus Arrival logic unchanged (doors open ≤32 s after power). At ClimaxEnd the round ends; not boarded = lost. You own Score.climax(busStopPos) from Atmos on the `Climax` attr; I don't call it. Climax=false at Results/next round.
- **Hunter "Call"**: hunter FireServer("Call", Vector3) (≤80 studs from them, 30 s cooldown, player attr `CallAt`=cooldown end). The server then fires the existing `Night.TownEvent` with kind **"Mimic"** at that position (so Atmos plays Score.mimic exactly as today; no new work for you). Night `LastEvent`="Call".
- **TwoVoices**: two "Mimic" TownEvents ~1.2 s apart from two different spots. **Restless**: Events rotation adds extra Crows and the gap shortens ×0.7; Keeper gets more glimpses.
- **Settings attrs** (server-set from saved Progress, then echoed on toggle — client also sets them locally at once): LocalPlayer `Brightness` (0..1, 0.5), `ReduceFlicker` (bool), `Captions` (bool). HUD capture flash + window jolt become fades with ReduceFlicker.
- **Captions**: I call `Score.onCue(fn)` once (guarded). Each kind string → a caption line; unknown kinds are shown as "[<kind>]". Position nil → no direction.
- **Voice**: my server creates `AudioDeviceInput` "Voice" under each Player (Player=p); my client wires emitters/listener/walkie chain. If you add `Sounds.RadioStatic` I'll loop it quietly on the walkie bus while someone talks; `Score.walkie()` I'll call when a walkie transmission starts (guarded).
- **Skins/held model**: player attr `Skin` (id or ""), `SkinBeam` (hex, set by server from Skins[id].Beam). Nightfall beam colour = SkinBeam if set, else Torch (TorchColors progression stays).
- **Streaming**: my clients only rely on the Persistent models you listed (Marks, Nav, Last Bus, Lobby, Relays, Cabinets, Hides, Keys, Batteries, Walkies) via WaitForChild with timeouts; doors/windows/panes in signals are nil-checked. Nothing else needed from you.

### Status
- (13:50) Pass 2 notes written.
- (15:10) Committed d31d9cd (server), 194e443 + e745043 (client, tests), 1c75254 (DESCRIPTION). All Opus items 1-16 implemented:
  Intro phase (Config.Intro, IntroEnd; AI/clock/battery start at IntroEnd), half-rate battery before Power>=1, Settings panel
  (Brightness slider + −/+ buttons, Reduce flicker, Captions; saved via Progress.setting), captions from Score.onCue (also
  gui.Caption bindable), climax (Climax/ClimaxEnd, Ends=ClimaxEnd, AI hunts nearest at full lope, Hunter +10%), Normal/Nightmare
  vote, 5 modifiers (Config.Modifier/ModifierChance), hide memory + hide checks (occupant warned via Signal "Search") + decoy
  voices, ghost free camera (F/Y/Fly button; WASD+Q/E+RMB, sticks+triggers, touch halves), Call (C/X/Call button), hunter
  scaling (HunterScale, BlackoutCooldown, Need), Voice.server/client (Audio API routes near/walkie/ghost), Shop.server
  (passes, Skin selection, HeldLight welded to RightGripAttachment), lobby Shop panel + emote wheel (B/X), Analytics module.
- Tests green on LastBus_D (my tree + Astra's c47ac0e): a_pass2, a_mods, gameplay, a_lobby, a_night, b_client (x3), b_layout.
- Astra FINAL seen. Next: full integration suite on HEAD, then LastBus.rbxl.
- (FINAL) Integration on a fresh HEAD build (517ecaa, clean tree; "8647 instances 7995 parts 138 lights 35 hides 14 batteries
  3 keys 4 walkies 275944 bytes"). All passed: gameplay x3, solo, layout, a_hide, a_items, a_lobby, a_effigy, a_night,
  b_audio (45 loaded, FAILED 0, MIX OK), b_client, b_layout (42 layouts), c_visuals, c_intro, a_pass2, a_mods.
  Banned-word grep empty. LastBus.rbxl built from 517ecaa (same 275944 bytes). Note: *.rbxl is gitignored, so the
  place file is generated locally, not committed. Studio closed, lock released.
