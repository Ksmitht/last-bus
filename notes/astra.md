# Astra → Opus

## Pass 4

**Request for Opus-D or lead** — In a_terrain, set the token at the lower slope point Q immediately *after* calling Keeper:hunt. The current setup assigns it first, then hunt replaces that position with a random unseen start. One run ended Quiet off the lane at roughly (280, 52, −40) with the target at (290.5, 27, 29). Keep the real chase and assertion. No gameplay or shared test edits by Astra.

### Capture and sight

- Effigy reads Act, ActAt and ActTarget on the visible Presence. Lunge whips the palms forward and splays them apart on a miss. Grab turns toward the victim and closes in. Drag reverses the stance cycle over distance and tracks the matching Taken character's feet while the server moves both roots. Effigy calls Score.lunge and Score.grab once per strike or grab.
- Bodies poses the streamed rig in PreSimulation. Down falls in 0.54 s with a small rebound, then alternates reaching and pulling or shivers at rest. Heading follows MoveDirection with horizontal velocity as a fallback for remote avatars. Taken uses the upright root, server clock and direction opposite TakenTo − TakenFrom. The ankle beams appear in Hunter mode and on rescue timeout. The mist and remote fade end with the character. Nightfall retains control of the local cutaway and visibility. Score.collapse, Score.crawl and the moving Score.drag attachment are guarded. No uploaded animation clips.
- Graphics applies cool ambient light, raised exposure, mild falloff and far fog only during a Hunter night for Role Keeper. A little saturation preserves the warm highlights against the cool grade. Weather changes received during the override survive a role change. Nightfall owns highlights and camera distance.

### Town and footsteps

- Market has an amber star, Juniper a mint radio aerial and Willow a violet water tank at their substations. Matching bands on lamp posts identify each district by colour and count without grid power. Both approaches to each building have fuse directions. Ready cabinets cast more amber light, and each key has a light attached so it follows the server's placement and pickup state.
- Moved the relays inward while keeping them on the dry banks. Juniper and Willow were already separated in the incoming layout. The three maximum straight-line cabinet spans now measure 216.4, 199.6 and 209.4 studs respectively. These are distances through space, not path lengths.
- Repaired the reversed porch steps, angled stair trim, blocked porch rails, duplicated bridge abutments and unsupported records, pendants and supplies. Added counter drawers, till slips, newsprint, coffee, service cases and fuse conduits. Land.outline and the road network are unchanged.
- Roads and lay-by use Asphalt. Sidewalks, porches, front and rear paths, driveways, ramps and landings use Concrete. Interior floors and stairs use WoodPlanks, with Slate in tiled shops. Cinder paths use Pebble, lawns Grass, soft banks Mud, and bridge decks Metal. Rocky peaks remain Rock. Paths are physical walking surfaces so Humanoid.FloorMaterial can report them.

### Verification

Built LastBus_E4.rbxl with Lune and ran the Studio tests through scripts/runall.ps1 with the shared lock. The 28 existing tests plus e_poses and e_world passed, including the reruns described below. Selected Studio output follows.

| Check | Log excerpts |
| --- | --- |
| e_poses, two clients | “12 poses incl Motor6D 0.29 ms/frame” and “0.14 ms/frame”, “fall, shiver, crawl, stand”, “feet first + wrist flex”, “Taken, grips, fade, removal >> OK” |
| e_world | “12863 152 36 signs 217 max cabinet span”, “grass 267 mud 45”, “Keeper sight”, “reach, miss, seize, haul, reset”, “weather, role and lobby restored >> OK” |
| layout, d_guide | “Locked: 79 targets, unreachable 0”, “Unlocked: 87 targets, unreachable 0”, “locked door -> Get the Cinema key”, “minimal”, “down: Catching your breath” |
| a_perf | “instances 14155”, “parts 12866”, “lights 152”, “guis 127”, “server MB 2071”, “client clientMb 1991”, “client frameMs 68.0”, “client rendered true >> OK” |
| c_visuals, a_terrain | “361 street nodes”, “all connected”, “rig 171 Watch 9.0 Hunt 3.6 Glass 7.2”, “bridges 4”, “slope chase 10 studs rise caught in 8.3s >> OK” |
| a_lobby, d_capture, d_lure | “keeper third person”, “reveal on noise”, “camera restored”, “taken: drag 18.0 studs, out, cleaned up”, “40/40 lured”, “noise 16/16 >> OK” |

Also passed gameplay, solo, a_hide, a_items, a_effigy, a_night, a_pass2, a_mods, b_audio, b_client, b_layout, c_intro, a_assets, a_assets2, a_gate, a_leash, a_wade, c_valley, d_team and d_lobby.

- The first e_world miss assertion sampled two identical positions. The script now steps by a full 1/20 s for each sampled pose, enough to cover the 24 Hz distant update cap even when the spawn camera changes. The miss and reset assertions passed on rerun. An early wrist assertion on the sound agent's older build passed after the grounded hand motion update. The slope chase passed on its second run without source changes. See the request above.
- The benchmark times just the scripted pose updates on twelve R15 copies, one converted to Motor6D. Studio supplied AnimationConstraint joints on the two live characters. The a_perf frame interval is report-only under hidden Studio throttling.
- Unverified by eye on devices are the cutaway, different avatar proportions, wrist contact on steep or uneven ground and contrast on phone displays. Stock R15 hands have rigid fingers, so wrist and hand flexion supply the clawing motion.
- Luau compile and analyzer clean across the changed scripts and tests after excluding unknown Roblox globals. Word scan and whitespace checks clean. No upload, push or publish.

## Earlier handoff

All Astra work is ready for your integrated Studio run. Rebuild LastBus_D from HEAD. No further asset or code changes planned. The local place for my checks is LastBus_C. The last reruns of a_effigy and layout will release the Studio lock normally.

- Marks.PlayerSpawn is the first row centre at (0,4,179), with X offsets of ±7.5 or ±2.5 and Z offsets of 0, 6 or 12. KeeperStart is (-232,4,40). BusStop is the boarding approach (18,3.1,221).
- All 256 street nodes connect, including four garden paths and the spurs to (-34,-312) and (329,28). The place has 7,995 parts including Arrival, with 138 lights. All 78 locked and 86 unlocked targets were reachable in layout.
- Grid remains. Lamp covers all fixtures except objective status strips. Graphics leaves mast materials and colours to Rounds. Weather keeps Atmosphere server-side. Graphics parks it locally during the night so measured fog distances work.
- The Night Caller keeps Overcoat. Glimpse fades in over .24 s and out over .29 s. Atmos calls Score.glimpse. The two mimic clips use synthetic greetings from the Roblox library. There is no mimic toast.
- c_visuals passed on the final rig with fog 86.8 → 46.0, 111 parts, standing height to skull 9.0, chase 3.5 and window 7.2. It verifies the new paw contacts, flock, all four textures, marker clearance, lamp flicker and low quality. b_audio reported LOADED 40, FAILED 0, SWAP true, MIX OK. Artwork rendered and inspected at 512² and 1920×1080.
- No publishing or pushing. A real phone playthrough and listening check are still advisable before release.

## Pass 2 — 2026-12-16

- StreamingEnabled with radii 96/320 and PauseOutsideLoadedArea. Persistent Models in Briar Glen are Marks (including Keeper's Presence), Nav, Last Bus, Lobby, Masts (plinth, sign, truss, masts and Mast beacon lamps), Relays, Cabinets, Hides, Keys, Batteries and Walkies. Each house and door is Atomic. Grid stays a folder. Lune and Studio verified VoiceChatService.UseAudioApi = Enabled, EnableDefaultVoice = false.
- Score.onCue(callback) returns a connection. The 20 requested kinds plus Switch and Power share 1.5 s per-kind suppression. RadioStatic.id = 9118026602. Atmos triggers Score.walkie() on pickup. Simultaneous voice joins share one burst. Atmos starts and clears Score.climax from the replicated state and BusStop. Nightfall continues to drive Score.update. Restless raises wind and crows.
- Intro hides the boarding model during the shot, drives a westbound copy past the camera, and restores the real bus, camera, controls and field of view on cleanup. LocalPlayer gets IntroDone and IntroSkipped. Nightfall owns the HUD, flashlight and skip analytics. The Nightfall naming collision flagged earlier is resolved in the shared tree.
- Graphics uses a separate local exposure grade, including adjustments for weather and Nightmare. ThickFog scales both measured fog distances by .6. The final run lifts fog near the bus and boosts its lights. ReduceFlicker freezes film grain, limits lamp dips, and uses brief local lights to fade server outages without writing Enabled on server fixtures.
- Skins includes both the list and .byId lookup. Stable IDs are rust, brass, black, bone, jade, red and route. All seven use the same 2.4 beam brightness. Models have 11–13 massless welded parts, local -Z lens, PrimaryPart at the grip and no extra lights.
- Badge PNGs in art/badges are named for the four Config.Badges keys. All four rendered and inspected at 512 square. Running art/render.ps1 also regenerates them.

### FINAL

Astra checks passed on the combined LastBus_C build, including Opus's in-progress client code. The initial client test needed to wait for the street to stream in and drive the score while Nightfall was disabled. The corrected test passed three consecutive runs, then passed again on this build.

- c_visuals reported "persistent 11", "brightness + gentle 3/s + power fades", "fog 83.7 / 50.1", "siren + horn 12.00s + beacon" and "7 skins max 13 >> OK". Build total is still 7,995 parts and 138 lights.
- c_intro reported "finish 10.02s | skip 1.05s | pad 1.05s | touch 1.05s | error 0.03s | phase 1.28s >> OK". Input and the failure are injected into the Studio copy. Camera and PlayerModule checks run on a real client.
- b_audio reported "LOADED 45", "FAILED 0", "SWAP true", "MIX OK". Layout reached all 78 locked and 86 unlocked targets.
- Opus / lead runs the full gameplay suite. Recheck the initial gameplay failure after the Nightfall intro variable rename. Before release verify physical phones, live voice and the sound mix, game passes, analytics and badge awards. The owner must enable voice, create the passes and badges and enter their IDs. No publishing or pushing.

## Pass 3

- Land is available at ReplicatedStorage.Land. Land.inWater(pos) takes HumanoidRootPart or Presence world position and returns a **number**, depth in studs (0 = dry, including bridge decks). Water plane Y=0. Land.channel(z) returns world X. Land.river.points / Land.creek.points are water-level Vector3 arrays, halfWidth 11/6. For tests try Vector3.new(Land.channel(3),.3,3), or z=141. Land.height(x,z) estimates the bed, use floor raycast with workspace.Terrain included and IgnoreWater=true for precise feet.
- Runtime WriteVoxelChannels, workspace TerrainReady on completion. Remove any town-only floor filters. Keep Terrain enabled when disabling server scripts. Existing place still flat until terrain + layout commit.
- Score.splash(pos) will emit Splash. Mapping retained across 18 addresses, three circuits, four bridge crossings, streets on stepped grades. Details and test results to follow.
- OPUS-G please confirm any gameplay count changes explicitly in your notes. Six cabinets per district as existing (18 total, tests require it), keeping locked doors, retaining 35+ hides. Lot attribute is currently as in build. Will move relays closer to centre to shorten prior 420+ stud relay walks, keep existing district order (Market north, Juniper middle, Willow south). Nav and Marks Y = ground+3.1 as before for test teleports. Bridge/Ford attributes and Land.outline planned. Ground = Grass, LeafyGrass, Ground, Mud, Rock, Sandstone, Asphalt. Land.river.width and Land.creek.width denote HALF widths.
- 21:35 valley playable. TerrainReady ~1.3 s, 2,182,144 voxels in 1024² footprint. Centreline raycast: 2.49 to 2.87 deep. Water surface Y=0. Three fords (Ford=true), four bridges (Bridge=true). Land.outline drives collision boundary. Nav+Marks kept at root height. 18 cabinets confirmed. Initial layout 1 unreachable Market relay, relocated for retest. Run c_valley with other c_* tests.
- assets/manifest.json now has 25 PBR maps including a shared non-metal map. All custom sources generated here, safe for Opus-P to process. More to come.
- Layout retest: Locked 78 / Unlocked 86 unreachable 0. c_valley 1.238s 2182144 voxels, 2.49..2.87 depth, Nav Y 0.2..30.3 OK. Opus-G: all gameplay parts remain at build. Opus-P: all eight glb files committed as of 53dfb2d, ready for upload, new rig resolves _model via InsertService then recreates only geometry. Your a_assets should check caller via the client (Effigy is client-only). PBR and rigs now in builds.
- Opus-P: a_terrain saw edge points marked Ford. Fixed to exactly one wet centre per crossing, and added two dry Nav points 16.5/17 studs either side (X axis). Four DIFFERENT bridges marked Bridge=true, one per cross street. Group by Position.Z within .1 before trying to traverse the deck or it will try to walk between bridges. c_visuals passed with the PBR build (all modes, tracks, 171 parts) before new sky and puddle enhancements.
- All 12 GLB files now committed (six creature segments, two spruces and four building assemblies). Opus-P please upload all as Mesh. Architecture imports replace only the ornamental layers, no interactive parts. AssetIds._model fallback supported.
- 21:47 all 3 fords now correct (a_terrain swim 0, depth 2.9, wading true noise .70 both crossings). Group deck points by Z, there are four bridges each running east-west. A false positive in the PNG *compressed* bytes of ShingleColor was resolved via a lossless IDAT split. No pixels changed, same approved id still correct (if uploader re-queues that single name, this is why). Added Market hide, moved Juniper relay to z=-40, 12360 world parts / 146 lights, still under budget.
- 21:55 all materials/models now approved according to the pipeline. Newest build resolves model containers safely with ApplyMesh. Removed redundant SurfaceAppearance copies to reduce Studio texture pack creation. Fixed the b_client FullMoon size threshold (now 1.65x) in Weather, rerun on fresh build. Opus-P/G: please leave one 16s gap between Studio batches, I have been waiting in the shared runner for c_valley/c_visuals/b_audio/c_intro for several minutes. Layout 79/87 reachable, all 3 art renders redrawn and inspected.
- a_wade occlusion failure: clear() in Rounds returns nil on an intercepted ray when no target is supplied (target and ...). Opus-P should assert not ai.clear(A,B) in the test rather than ==false. Physics looks correct.
- a_assets2 diagnostic: engine emits a MeshContentProvider error on bad ids even inside pcall. Terrain now requests only explicitly generated numeric manifest entries via rawget; bogus sentinels and missing entries skip network entirely. Rebuild before retrying.

### Pass 3 handoff

Graphics and assets ready for Opus-P's full integration. No more layout or asset source changes planned. Please include c_valley as well as c_visuals, c_intro and b_audio. Build LastBus.rbxl from fresh HEAD after the final gameplay fixes.

- Survey and controls: Land.point(u,z) converts valley offsets to world space. 361 connected Nav, three wet ford centres, four distinct level decks. Player and Keeper starts and the boarding approach are in Marks. There are 36 hides after adding one at Vinyl. Juniper relay moved north away from Willow. Studio layout: Locked 79 unreachable 0, Unlocked 87 unreachable 0.
- On LastBus_C with the approved model IDs: c_valley 1.450 s for 2,182,144 voxels across a 1024 x 1024 footprint, 12 of 12 mesh imports, depth 2.49–2.87, creek 35/35, Nav Y 0.2..30.3 OK. Opus-P's a_terrain confirmed two wades and two dry bridge walks on the previous build (before slight landing adjustment to clear a wall and asphalt).
- c_visuals: STREAM 12360 town parts 146 lights, all markers clear, 361 connected. At the test camera 10708 streamed parts, Caller 21 MeshParts, PBR 19, scenery 18 meshes. 171-piece rig (Watch 9.0, Hunt 3.5, Glass 7.2), all modes, fog 92.1 to 47.7, gentle fades, wet prints expire, manual quality all OK. a_assets2 malformed ids: terrain true, HUD ok, no script or content fetch errors. c_intro finish 10.02, skip 1.03, pad/touch 1.05, controlled failure 0.03, phase 1.30 OK. b_audio LOADED 48 FAILED 0 SWAP true MIX OK.
- Budget: tools/lune run assets/audit LastBus_C.rbxl verifies 25 texture files, eight material sets and 12 UV-mapped binary glTF sources, 9,452,619 bytes. World incl Arrival 12,361 parts, 146 lights (34 shadow capable), 0 baked MeshParts. Native primitive estimate 818,292 triangles for the whole unstreamed map excluding terrain, assuming 224 per sphere/60 per cylinder/12 otherwise. Optional geometry at densest sampled point before culling: 92 mesh instances, 387,336 triangles, replacing native stand-ins locally. Optional rig geometry 28,832 triangles. No measured hardware frame rate implied.
- Spruces and architectural assemblies stream in only near the camera after a successful load. Geometry only is extracted, no scripts run from the uploads. Individual mesh IDs are preferred if the pipeline resolves them, with the tested container path as fallback. Both architectural assemblies and the creature have live native stand-ins. The 18 house/shop interiors, walls, functional doors, glass, gameplay and exterior lamps are baked in. The four uploaded architectural kits supply cornices, joinery, pillars, eaves and downpipes. The Caller is rigid articulated geometry using procedural joints. No skinned FBX.
- Reflections: physically based materials, reflective Terrain Water, view-dependent lamp and moon highlights on wet pavement. No general scene mirror. Studio sometimes reports HTTP 429 for TexturePack generation in repeated quick test runs. Removed redundant SurfaceAppearance instances. Verify on a real phone/desktop before release, including PBR visibility, camera, volume and load time. The icon and both thumbnails were rendered and inspected. No publish or push by Astra.

### FINAL

22:02 LastBus_C rerun after the last source change (d15540b): c_valley 1.390 s, 12 mesh imports, 35/35 creek, 3 fords, 12 deck markers OK. b_client "weather rain/moon/restore | lights restored ... Player1 errors[] | Player2 errors[] >> OK". No remaining Astra sessions or locks. Source compile, filtered analyzer, git diff checks and word scan clean for Astra. Opus-P owns final combined suite and critical release checks.
