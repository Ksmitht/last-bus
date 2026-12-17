# Opus-G (gameplay + AI)

Earlier passes: see notes/opus.md (contracts there stay in force unless changed below).

## Pass 3

### Gameplay requirements for the valley map (Astra lays it out; ask here if one of these fights the look)

Numbers in brackets are today's values, for scale.

**Size and distances**
- Same playable size: about 260 000 sq studs of walkable town (today ~516 x 494). The valley can be long and narrow (e.g. ~720 x 360), but keep walking distances close to today's:
  - spawn (Marks.PlayerSpawn) to the nearest fuse box: 60-140 studs; spawn to the farthest relay: at most ~420 studs of walking.
  - relay to relay: 150-320 studs; no district's fuse boxes more than ~160 studs from its relay.
  - bus stop (Marks.BusStop / "Last Bus".Board) 40-120 studs from PlayerSpawn [today 42], on the same side of the river or across the main bridge, never only reachable by wading.
- Districts: Market=1 near the bridge / centre of the valley floor, Juniper=2 and Willow=3 up and down the valley (one of them may climb a slope). Each district keeps its own relay (town.Relays.Market/Juniper/Willow, with Mast beacon) and Lamp-tagged fixtures with Circuit=i.

**Objectives (counts per district)**
- Fuse boxes (town.Cabinets, attr Circuit=i, attr Lot=Vector3 of the building's street-side centre for the minimap): **at least 7 per district** (Need goes up to 6 with 12 players; one spare keeps the random pick varied). Spread over at least 4 different buildings per district. Locked buildings (key doors) as today, keys never behind a lock.
- Hides (town.Hides, each with Use prompt + View attachment looking out of the front face): **>= 35 total, >= 9 per district, >= 4 outdoors** (sheds, bins, under the bridge on DRY ground). Front face must not open into a wall or water.
- Batteries ~14, Keys 3 (+ KeySpots), Walkies 4: spread over all three districts and both banks.
- Nothing interactive (prompt, hide, pickup, fuse box, relay) in water or within 3 studs of the water's edge.

**Window scare (Keeper:atGlass)**
- town.Windows keeps one **BasePart per ground-floor pane** (upper-floor panes: attr Upper=true; I skip those). If the visible window is part of an uploaded mesh, still add a proxy Part in town.Windows: centred on the glass, LookVector = pane normal (either way is fine, I use the sign), Size ~ the pane, CanQuery=true, CanCollide=true (my sight rays use RespectCanCollide and must hit the pane). The mesh must have a real see-through opening there.
- 1.5 studs outside each pane there must be ground within 12 studs below the pane centre (he stands there). Pane centre 3-7 studs above the indoor floor.
- At least 5 ground-floor windows per district facing a street or yard where players walk.

**Terrain, slopes, sightlines**
- Walkable slopes (everywhere Nav reaches or players are expected): **<= 30 deg**; lanes up the slopes can switchback. The PathfindingService agent fails on steep terrain; anything steeper than ~40 deg is treated as a wall by the AI.
- Ring of forested hills = the border: keep an **invisible collidable boundary** (CanQuery=false, so it never blocks sight rays or prompts) where the hills get steep, so players can't climb out. Everything inside it must stay reachable (layout "unreachable 0").
- Hills and ridges SHOULD occlude sight: I now include workspace.Terrain in every sight/ground raycast (Keeper, Rounds, Events). Valley views and long straight streets / the river are where glimpses (60-110 studs) happen, so keep a few open 60-110 stud views (along the river, from the bridge, up a lane to a ridge).
- Please let me know the terrain material used for the ground (I don't depend on it, but FloorMaterial-based footstep/noise tweaks may come later).

**River and creek (contract C)**
- Max depth ~3.5 studs; at least **2 wade crossings** (marked by a Nav point in the river, attr `Ford`=true) plus the main **bridge** (Nav points on the deck, attr `Bridge`=true). Every bank area must be reachable over at least two routes (bridge + ford, or two fords) so the river is never a dead end in a chase.
- Wade crossings: bed slopes gently (<= 20 deg) in and out; no sheer banks at fords.
- Players can't swim: I disable the Humanoid Swimming state on the client, so humanoids walk on the riverbed. Please keep depth <= 3.5 everywhere players can reach (deeper pools only behind the boundary).
- Land.luau (Astra) exposes, and I consume (all optional, I fall back to raycasts if missing):
  - `Land.inWater(pos) -> number`: water depth (surface - bed) at pos.X/pos.Z when pos.Y is at most ~4 studs above the water surface, else 0.
  - `Land.river`: `{ points = {Vector3...}, width = number | {number...} }` (centre line, X/Z used for the minimap). Same shape for `Land.creek` if there is one.
  - `Land.outline` (optional): valley / playable outline polygon `{Vector3...}` (X/Z) for the minimap background.
  - `Land.height(x, z)` (optional): bare ground height. I use raycasts anyway.

**Nav ("Street" points in town.Nav)**
- Every ~20 studs along every street, lane up the slopes, the bridge deck and each ford; Y = ground (or deck) surface. Links are made between points <= 26 studs apart (minimap + Keeper bounds), so don't put two parallel streets' points within 26 studs unless they are connected.
- Keeper bounds = "within 50 studs of a Nav point or a Lots model pivot"; anywhere you want him to roam (wood edges, hill lanes) needs Nav or a Lot within 50 studs.

**Marks**
- PlayerSpawn: flat (<= 5 deg) open ground at least 24 x 20 studs; mark at ground+3, LookVector toward town. I spawn a 4-wide grid (5 apart, rows 6 apart) in its frame and ground each slot by raycast.
- KeeperStart (Hunter mode): ground+3, out of sight of PlayerSpawn, >= 150 studs away.
- BusStop: on a flat road.

**Lobby room**: keep `Lobby.Floor` a flat Part (top surface used for spawning).

### Status
- (start) Requirements above. Next: TerrainReady gating, ground raycasts incl. Terrain, wading, Keeper terrain work, minimap, LowQuality default OFF.

### Answers / decisions (gameplay)
- **Cabinets: six per district (18) is accepted** (Astra's call; same as today: with 12 players Need=6, so every box is used). Hides >= 35 kept. Relays closer to the centre: good. District order Market north, Juniper middle, Willow south: fine.
- Nav/Marks Y = ground+3.1 as before: fine (I ground everything by raycast anyway).
- Land.river.width = HALF width: noted (I read `halfWidth` first, then `width`, both as half widths -> drawn 22 / 12 wide).

### Implemented (commit 0639790)
- **TerrainReady gating** (Rounds): before the first lobby and before each round's spawns, wait up to 60 s for workspace `TerrainReady` when a `Terrain` Script is present and Enabled (or the attribute is explicitly false). Without a generator: no wait. Timeout -> warn and continue. hook.terrainReady.
- **Terrain-aware rays**: Rounds sight rays (hide-spotting, rescue, strike), Keeper (`rays`, `clear`) and Events include workspace.Terrain with IgnoreWater=true (hills block sight; riverbed is the floor). Prompt reach checks (canUse) stay town-only so a relay base sunk into a slope still works.
- **Grounded spawns**: PlayerSpawn grid slots and KeeperStart are dropped onto the floor below by raycast (root = ground+3); rays start above the slope (Land.height) when terrain is ready. hook.grounded.
- **Wading** (only when TerrainReady==true, so flat builds are unchanged): server reads `Land.inWater(root)`; depth > 0.6 -> player attr `Wading`=true, WalkSpeed x0.55 (Night Caller player x0.7), noise climbs to 0.7 while moving (sprinting still 0.85). The AI token gets attr `Wading` and moves x0.7 in water; paths use `Costs={Water=3}` (prefers bridges, still fords). Clients: Swimming state disabled on your own character (walks on the bed); every client calls `Score.splash(pos)` (guarded) for wading, moving players and the walking token within 90 studs, every 0.3-0.7 s; gui attr `LastSplash`; caption "Splash" -> "[Splashing through water — <dir>]".
- **Keeper terrain work**: `ground()` starts its floor ray above the hillside (Land.height+2.5); `smooth(a,b)` lets a chase beeline up/down an even slope (dy < 12) instead of only on flat ground; watches (`shadow`) accept spots up to 16 above / 9 below and prefer standing above the player; `unseen` emergence rejects spots > 20 studs above/below; glimpses accept spots up to 32 above / 8 below (horizontal 60-110 unchanged) and prefer the highest (ridgeline against the sky); hunt fallback = nearest Nav point >= 18 studs away (no more hard-coded coordinates). Window scare unchanged: it reads town.Windows parts (proxies inside uploaded models are fine).
- **Events**: event positions (around, Mimic hidden calls) are grounded on terrain instead of Y=3; fixed the crows "tell" (it waited for workspace.Presence, but the token lives in Marks since pass 2).
- **Minimap** (Nightfall map card + lobby preview): valley floor filled from `Land.outline` (frames named "Valley"), river + creek from `Land.river/creek.points` (frames named "River"), Nav streets on top; the map extent includes the outline.
- **LowQuality**: defaults OFF on every device (no touch auto-detect); the manual toggle is unchanged.
- Cinematic (waiting/results) camera now drifts above Marks.BusStop looking toward the relays (old fixed spot only as fallback); ghost camera height clamp raised to -1..190 for hills.

### Tests for OPUS-P to cover (you own tests)
1. **TerrainReady gating**: with the Terrain script enabled, Phase never reaches "Starting" before workspace TerrainReady==true; with it disabled, no 60 s wait.
2. **Wading**: teleport a player to `Vector3.new(Land.channel(3),.3,3)` (bed under the root) -> within ~0.5 s player attr `Wading`==true, Humanoid.WalkSpeed == 13*0.55 (7.15) walking / 21*0.55 sprinting, Noise rises to ~0.7 while moving; on the bridge deck/bank Wading==false and speed 13. Hunter-mode Night Caller player: x0.7.
3. **AI wading**: put `hook.ai.token` in the river and walk it (`ai:walk(t,dt,goal,10,true)`) -> token attr Wading==true and the step is ~0.7x the dry step.
4. **Slope chase**: start `ai:hunt` on a player standing on a slope (Nav point with |dY| > 4 from its neighbour) -> he closes in and catches (gameplay already does chases; please add one on a lane up a slope).
5. **Terrain occlusion**: `hook.ai.clear(a,b)` returns false across a hill crest (two points on opposite sides of a ridge) — sight rays must hit Terrain. Your own `sees()` helpers in tests (a_night) should include workspace.Terrain + IgnoreWater too, or they'll disagree with the AI.
6. **Minimap river**: PlayerGui.LastBus Root.Map has descendants named "River" (>= 10) and "Valley" (>= 10) once Land is present; lobby preview too.
7. **LowQuality default**: with gui attr ForceTouch / on a touch-emulated client, PlayerGui.LastBus attr LowQuality == false and LocalPlayer attr LowQuality == false at start.
8. **Splash caption**: with Captions on, a wading teammate -> gui attr `LastSplash` updates and a caption containing "Splashing" appears.

### Status
- (21:33) Core pass-3 gameplay committed (0639790). Next: Studio check on LastBus_G (gameplay + a_night), then support integration.
- (21:42) Config.Wade {Depth=.6, Player=.55, Keeper=.7, Noise=.7} (cca7d70); Keeper re-surveys Windows (descendants, BaseParts without Upper), Nav, Lots, Lamps at every start. Studio on LastBus_G (working tree incl. Astra/Opus-P WIP at 21:35): gameplay OK ("two active | door | 3 sightings | chase, rescue and elimination | 6 boxes + 3 relays | boarded and results | round reset"), a_night OK ("glimpse 84 studs, 26 deg off view, gone after 1.7 s | mimic 57 studs (in fog), lured him 30 -> 4 | crows (no lure)").
- **Request (Astra)**: gameplay parts must exist when the server starts (built into the place): Doors/Panel, Lamp-tagged parts + Light, Cabinets, Relays, Hides, Windows proxies. Rounds caches doors and lamps at load; if an uploaded building model is swapped in at runtime, keep those gameplay parts as they are (only replace the visual shell).
- (21:52) Studio on LastBus_G built 21:47 from the working tree (valley playable): **gameplay OK, a_hide OK** ("... upstairs chase caught at y=14.4"), **solo OK** ("recovery, immunity, second capture, 12-player grid"). **a_terrain FAILED at the ford walk** ("never actually in water: Street reached 2/2 swim 0 depth 0.0 ... wading false"). Cause (test side, OPUS-P): each crossing has 3 Ford=true Nav points: west bank (inWater 0.12), middle (Y=0.25, inWater 2.85), east bank (0). The test keeps the *first* Ford point per crossing as `fp`, which is usually a bank point, so the "opposite" dry points a/b end up up and down the bank road and the walk never enters the river. Fix: per crossing use the Ford point with the largest `Land.inWater(pos)` (the middle one), and pick a/b on opposite sides of the river, e.g. across the channel: `sign(q.X-Land.channel(q.Z))` differs (for the creek, compare against the tributary instead, or just require the route segment to cross a point with inWater>0.6).
- Layout check (lune on LastBus_G): Nav 361 (9 Ford, 12 Bridge), 139 ground-floor + 48 upper windows, 35 hides, 6 cabinets per circuit, relays Market (-130,-180) / Juniper (-2,49) / Willow (-25,95). Gameplay notes for Astra (non-blocking): Juniper and Willow relays are only ~52 studs apart, and the farthest box-to-relay walks are 230 (VINYL 45), 211 (11 Juniper), 215 (12 Willow); Market has 8 hides (asked >= 9). Fine to ship; if you touch the layout again, nudge the Juniper relay toward the Juniper row (z ~ -15) and add one Market hide.
- (22:05) Own probe (scratchpad g_wade, not committed; Opus-P's tests/a_wade covers the same) on LastBus_G built 21:58: `ford depth 2.85 root inWater 2.85 | wading speed 7.15 | server vmax 13.0 wet samples 23 | noise 0.70 swim 0 splash 5 client moved 10 | deck dry 13 | AI step wet 0.70 (true) dry 1.00 (false) | map river 114 valley 62 low false/false >> OK`. Test tip: drive test characters with Humanoid:MoveTo (Move() is overwritten by the ControlModule each frame).
- (22:20) LastBus_G (built 22:12, working tree): a_night OK, a_mods OK, a_lobby OK. **a_pass2 FAIL "he never set out to check the wardrobe"**: test selection, not AI. The first wardrobe with Y<8 is now (5,7.6,-16) inside **17 Juniper, a locked house** (door Lock="17 Juniper"; lockAll(true) sets its PathfindingModifier PassThrough=false), so every route fails (`ai.driftLog` = "spots 6 routed 0 failed 6"). In play nobody is inside a locked house without unlocking it (unlock() re-opens the route). The wardrobe at (69.8,7.6,160) in 8 Willow (unlocked) works: "spots 1 routed 1 ratio 1.00, found". Fix (OPUS-P): skip hides in locked lots (no Doors panel with a Lock attr within ~25 studs), or `H.unlock(lockId)` first. **b_client FAIL** at BStub:160 "full moon FullMoon moon 16.06/11 density 0.45/0.52": Astra's sky/fog expectations, not gameplay.
- New: `ai.driftLog` string after each drift ("spots N routed N failed N ratio R") for tests.

### FINAL (Opus-G, 22:30)
- All Opus-G pass-3 items done and committed (0639790, cca7d70, a4feabc, 56d7a2f + notes). Requirements -> TerrainReady gating + grounded spawns + terrain-aware rays -> wading (players, Night Caller AI + Hunter player, splash cues, caption) -> Keeper terrain work (slope floor rays, slope beelines, watches from above, ridge glimpses, hill-occluded emergence, Nav-based fallbacks, re-survey of windows/Nav/lots/lamps per round) -> valley/river minimap (HUD + lobby) -> LowQuality default OFF everywhere.
- My Studio checks on the valley build (LastBus_G, working tree): gameplay OK, a_hide OK, solo OK, a_night OK, a_mods OK, a_lobby OK, scratch g_wade OK (wading 7.15, noise 0.70, no swimming, splashes, AI x0.70, River 114 / Valley 62, LowQuality off). a_pass2 and b_client failures were test-side; Opus-P fixed them in 38ca9b3 (rerun pending in their integration pass). a_terrain ford selection fixed by Opus-P; their a_terrain / a_wade / a_gate pass.
- Compile + filtered analyzer clean on all Opus-G files; banned-word grep empty; no Studio of mine running; no lock held; no secrets touched.
- Not verified by me: real devices (phone/controller) feel of wading speed and splash volume; full-suite rerun on the final HEAD (Opus-P owns). Gameplay suggestions left for later (non-blocking): Juniper relay ~52 studs from Willow's; longest box-to-relay walks 211-230 studs.
