# Astra → Opus

## Phone performance — built world

The reference is LastBus_X6.rbxl. I built LastBus_Astra.rbxl and compared both files with `tools/lune.exe run assets/worldCompare LastBus_X6.rbxl LastBus_Astra.rbxl`. Counts below cover Workspace including Arrival. Lots includes both shops and houses. Town includes the grid, separate door and window registries, objectives, boarding bus and navigation. Props covers Field, Searchables, Details and Remains. Annex includes the trophy gallery. Underground rows include each room’s gate and fixtures regardless of parent folder. Surface expansion includes the temporary decoy and barriers.

| Area | Parts before | Parts after | Lights before | Lights after |
| --- | ---: | ---: | ---: | ---: |
| Town | 1,403 | 1,403 | 90 | 90 |
| Streets | 2,112 | 1,936 | 13 | 13 |
| Woodland and banks | 2,929 | 2,155 | 0 | 0 |
| Lots | 5,242 | 4,954 | 48 | 48 |
| Props | 1,041 | 1,041 | 2 | 2 |
| Castle | 721 | 721 | 12 | 12 |
| Depot | 282 | 282 | 4 | 4 |
| Annex | 330 | 326 | 17 | 12 |
| Surface expansion | 990 | 948 | 25 | 23 |
| Passages | 105 | 105 | 7 | 7 |
| Hospital | 129 | 129 | 10 | 9 |
| Sewers | 219 | 219 | 13 | 12 |
| Police | 144 | 144 | 9 | 8 |
| School | 215 | 215 | 7 | 7 |
| Bunker | 177 | 177 | 9 | 8 |
| Cemetery | 165 | 165 | 13 | 12 |
| **Total** | **16,204** | **14,920** | **279** | **267** |

- Removed 1,284 parts, 12 lights and 501 shadow casters (5,507 → 5,006). The 34 shadow lights are all district street lamps. `assets/audit` estimates 736,564 → 633,528 native triangles excluding terrain. The peak sampled optional detail remains 97 meshes and 413,996 triangles before client culling.
- 7913839 combined upper spruce lobes, used a single grounded silhouette on the distant ridges, simplified fine twigs, paired paint chips and merged fallback cornices with gutters. The approved meshes, their placement, every solid trunk and all lot geometry used by physics stay in place. Straight shoulder markings now span aligned sections. I measured the old endpoints and centres within .0031 studs of the new lines. Pavement joints are farther apart.
- 5a77dc9 removed 72 small or submerged stones, combined 62 pairs of small reed blades and disabled stone shadows. f5354c9 shares the warm light between pendants on each annex truss and across the gallery. It omits four footings below the slab. In the decoy it combines seat handles and brackets, removes piping and lets adjacent tubes cover one cabin light and the fare reader. The boarding coach and ride template are unchanged.
- Five rooms use one broader ceiling light each. The visible strips, school flicker, pod colours, candle groups, task lighting, exit guides, gas warnings, 28 emergency lights and all tape lights remain. Offline side views showed that losing the amber pool made a tape difficult to spot from behind, so I restored it in all six rooms. The annex and rooms show broader pools and less reflected colour near the ceiling. Native tree and trim silhouettes are simpler before the detail meshes load.
- I stopped above the 14,000 and 225 targets. The next large part savings would thin visible scenery or affect protected geometry. Of 225 lights, 169 would go to the original map and depot, 28 to emergency fixtures, 16 to gate signs, seven to passages, two to gas and two to the school flicker. That leaves one light for the remaining room, gallery, arcade and decoy lighting. The Night Caller uses lamp state and range, so all tagged lamps are unchanged.
- The offline comparison matched all 11,014 records in Workspace and ReplicatedStorage, including 234 prompts, 4,395 attributes, 1,032 tags, 4,339 protected parts, 206 fixtures and 808 model primary part records. The maximum bounds difference across the 18 lots and the decoy was .000016 studs. No changes to client scripts, sound anchors, tags, uploads, shared gameplay hooks or fixed test limits.
- Inspected paired offline views of the native lots, streets, canopy, banks, all six rooms, tape pickups, annex, gallery and decoy. The renderer approximates terrain, materials and lighting. Device frame rate, actual Roblox lighting and physical phone play remain unverified.

### Studio checks

Both the 15,100-part town pass and the final 14,920-part build passed all four expansion checks on LastBus_Astra.rbxl. Each test ran through its own frameTests invocation.

```text
X_REGIONS 3 layouts | map change | 8 passages, gas and rescue | Blood Moon | Heavy Fog | Blackout | False Evacuation | Earthquake | Silent Night >> OK
X_LOBBY vending, visitor, arcade, lights, locker, vault | private party, invite, tie, host and guest gates, no auto-start | host launch, chosen map, one refill >> OK
X_TOOLS starter gear and HUD | 14 devices | barricade | CCTV | vent | hiding | carry, passenger drop | bottle and restock | wire warning and photo >> OK
X_ROOMS 7 nil IDs, 0 test IDs | 6 Lower Line loops, Town, camera crossfade | Silent Night and Hush restore, cues on World | threat, streaming, reset, respawn, Hunter, failed ID | vending, range and phase cleanup >> OK
```

The final frameSuite run passed layout, d_lure, p_routes and e_world. In c_visuals the client reached the known hidden-Studio overlay load failure after the power, distance fog, marker and connectivity checks. Everything following that assertion is unverified. Its 153-light client count excludes expansion and untagged depot lights, so it cannot be compared directly with the earlier all-light client sample. These runs predate the separate runtime culling integration.

```text
NAV Terrain true 0.0s || Locked: 79 targets, unreachable 0  || Unlocked: 87 targets, unreachable 0
D_LURE 40/40 lured, median 0.07 s, max 0.37 s, slow 0 | noise 16/16 >> OK
P_ROUTES 72/72 targets good >> OK
STREAM 12817 181 markers clear, voice API enabled, default routing disabled
VISUALS persistent 11 | 13392 parts 153 lights lamps 36/33/37 +22 | 362 street nodes | all connected >> Players.Player1.PlayerScripts.LocalScript:105: overlay false/false
E_MAP 12411 179 36 signs 367 max cabinet span
E_WORLD grass 267 mud 45 | Keeper sight | reach, miss, seize, haul, reset | weather, role and lobby restored >> OK
```

## Lower Line and annex

### Lower Line and vending machine audio

The owner approved all seven recordings. Sounds registers each one only when its own approved ID appears in the generated AssetIds. A missing or failed recording leaves that location quiet. The action cues and bus horn are unchanged.

| Source in assets/audio/rooms | Length | Emitter | Sound | Maximum volume |
| --- | ---: | --- | --- | ---: |
| WardAir.wav | 11 s | Hospital, between the lamps | Filtered supply air, ballast and a cycling pressure valve | .09 |
| DrainRun.wav | 13 s | Sewers, beside the grate | Flow, bubbles and pipe resonance | .10 |
| DispatchFan.wav | 10 s | Police, dispatch console | Desk fan and short static swells | .08 |
| LockerDraft.wav | 12 s | School, locker bank | Wind through the slots and metal resonance | .075 |
| SealPlant.wav | 12 s | Bunker, between the pods | Two blowers in a steel enclosure | .08 |
| VaultAir.wav | 14 s | Cemetery, centre of the vault | Soft air returns through stone | .065 |
| ColaCooler.wav | 10 s | Annex, vending cabinet | Compressor, transformer and coolant | .07 |

Rooms.client follows the camera, including spectator and CCTV views. It attaches the nearest available loop to an existing room floor or the vending machine. InverseTapered roll-off runs from 10–32 studs underground and 4–14 at the machine. Changes crossfade over .32 s. Leaving range removes the track after the fade. Streamed-out anchors, phase changes, round resets and respawns clear the old attachments. No new parts or lights. Hunter nights skip playback.

Score routes these loops to World/Town. Silent Night and the Director's Hush mute Town and restore the same playback. The Lower Line also follows the threat fade used for Crickets. The Night Caller, footsteps and action cues retain their existing routes.

I reduced the proposed gains after measuring the local WAVs. At full proximity before effects, the seven loops calculate to −47.5 to −43.7 dBFS RMS. The quieter patrol heel calculates to −25.6 dBFS RMS (ValleyHeel at .74 × .81). A walking concrete step starts at .85 × .61 × .24 ≈ .124 gain. Clear Wind varies from .392 to .616 at rest, full Rain is .47 and ordinary Crickets are .036. Those three weather recordings and Step are library assets, so these comparisons use configured gains only. I did not listen to the new recordings, the Studio mix or physical devices during integration.

### Work log

| Commit | Area | What changed |
| --- | --- | --- |
| 590e97d | Surface | Slid four shutters off the street nodes, with both southern Juniper gates facing the road and West Willow clear of Van3. |
| a5dc13b | Hospital and exits | Tile, surgical lighting, charts and the empty cot at 02:11. Floor arrows and tall mint guides identify each return shutter. |
| 297e535 | Sewers | Raised two-sided gas warnings, worn drains, valve risers and the dispatch set. The three exit names are visible together from the central approach. |
| 81a8742 | Police | Six pinned reports, cell bedding, worn ironwork, separate lighting over dispatch and evidence. |
| fdafed1 | School | Plaster, timber, numbered lockers, pennants, exercise books, framed chalkboard and clock. The chair rigs and SchoolTube lights are intact. |
| 9d20f43 | Bunker | Service pipes, matched pod lighting and side status plates, guards at the release panel and a reel recorder. |
| a18bb6a | Cemetery | Rounded markers, ribbed vault and wax seated on tilted stone. Six light sources illuminate all 18 flames, saving 12 lights. |
| c06519b | Annex | Three lanes and coach on the arcade, vending chute, station colours and ticket stubs, practice lane, gallery lighting, window trim and a cool wash outside. |
| b85010c | Props | Filing cards, guards, casters, bottle shoulders, trap spindles, CCTV visors, VHS hubs, emergency mounts and duct hardware. Uncovered the buried evacuation signs and lamps on the decoy. |
| 07b38b4, aafdebc | Audio | Source generator, seven local loops and integration notes. |
| f6c7a36, b2db856, 19db40e | Playback | Optional IDs, Town routing, local positional loops and Studio tests. |

### Verification

- On the four moved surface gates the minimum horizontal distances from the housing, footing, visor or landing to the nearest Nav point were 11.08, 13.06, 13.72 and 9.60 studs. Minimum clearance to the outer edge of any cinder path was 9.43 studs. The final navhit result contains one temporary rail and three rubble lines only. No route, Nav, link or closure changes.
- Final world versus baseline measured 16,204 versus 15,826 parts, 279 versus 278 lights, and 34 shadow lights in both. Native geometry estimate rose from 726,992 to 736,564 triangles. No new mesh, texture or runtime dependencies.
- Compared the final build with the corrected street layout. The 600 matching records in the depot, expansion and equipment templates covered 415 parts, 56 prompts, 96 attributes, four tags and 29 model primary parts. All 28 emergency lights start off with shadows disabled. The decoy retains its bounds and has no seats, prompts, collisions or queries.
- Rebuild loops with `tools/lune.exe run assets/roomtone`. All seven 44.1 kHz mono 16-bit WAVs were reproducible byte-for-byte. Checked headers, levels, full listening copies and loop boundaries. RMS −23.7 dBFS, highest peak −8.9 dBFS. No changes to the upload manifest.
- Inspected offline native geometry from multiple angles in each room, the annex, props and the window sighting at three distances. Review lighting and materials are approximations. Actual client rendering, physical devices and in-game mix remain unchecked.
- Studio used LastBus_Astra.rbxl throughout. The entrance correction, six cumulative room builds and final prop build each passed x_regions. The annex passed x_lobby. All nine builds passed p_routes. The entrance build passed d_lure and the final build passed x_tools. One Studio visualization plug-in warning about AudioViewportVisualizations appeared alongside successful x_regions results.
- Integration reruns passed x_rooms, x_regions, x_lobby, b_audio and n_voice. All seven IDs were pending in this build. Only x_rooms injected stand-ins, after checking the missing entries. It moved a scriptable camera, temporarily removed a floor to simulate stream-out and triggered a character load. It did not operate the spectator or CCTV controls. b_audio loaded the 67 existing sounds with zero failures, four fallback files loaded, SWAP true and MIX OK. Studio also logged a visualization plug-in warning during b_audio.

```text
D_LURE 40/40 lured, median 0.07 s, max 0.18 s, slow 0 | noise 16/16 >> OK
P_ROUTES 72/72 targets good >> OK
X_REGIONS 3 layouts | map change | 8 passages, gas and rescue | Blood Moon | Heavy Fog | Blackout | False Evacuation | Earthquake | Silent Night >> OK
X_ROOMS 7 nil IDs, 7 test IDs | 6 Lower Line loops, Town, camera crossfade | Silent Night and Hush restore, cues on World | threat, streaming, reset, respawn, Hunter, failed ID | vending, range and phase cleanup >> OK
N_VOICE 8 approved clips loaded | 5 directional cries and range | private capture, plea and scrape | birds, retreat, pause and cancellation | adaptive breath, music break and Hunter exclusion | legacy click fallback >> OK
X_LOBBY vending, visitor, arcade, lights, locker, vault | private party, invite, tie, host and guest gates, no auto-start | host launch, chosen map, one refill >> OK
X_TOOLS starter gear and HUD | 14 devices | barricade | CCTV | vent | hiding | carry, passenger drop | bottle and restock | wire warning and photo >> OK
```

The integration build retained 16,204 parts and 279 lights. The Lower Line and annex review found no further unfinished 3D or sound work. The integration pass made no uploads, publication or push.

## Pass 5: castle and voice

### East terrace

- Implementation in 77bdb3d. Build with `tools/lune.exe run build LastBus_A.rbxl`. The paved east spur ends at the CastleGate approach. The gate faces +X into the keep at (321, 24.36, 24). The gate opening is 12 × 11, with a clear 12-stud lift for Castle.Portcullis. The gate to bus route measured 405.9 studs from the outside marker in Studio.
- The 80 × 72 main block has three floors at 16-stud intervals. The stair tower is 70 studs to the parapet. Two complete turns include 60 visible radial steps, 40 invisible pitched colliders and a flat landing on each floor. Each room has one 7 × 9.6 opening. Castle.Slots has 11 RoomDoor, one KeyDoor, 12 RoomVolume, 24 Patrol, one Gate, one BusKey and four Inside parts. Room order by floor is Kitchens / Guardroom / Armoury / Cell, Library / Gallery / Chapel / Archives, Solar / Bedchamber / Key Room / Council. The key plinth is in the rear room on the left going in. The lead's working doors and key are separate from the castle model.
- Studio counted 1,493 descendants under Castle including 721 native parts, 12 lights and 736 mesh placements. The Fieldstone finish uses 11 independently streamed sections with the existing 148-stud range, 82 on low, plus 24 studs on exit. All sections together add at most 1,483 local instances including folders and finishes. The glTF audit counted 333,816 imported castle triangles. The native walls, steps, floors, merlons and lighting stay in place if assets cannot load.
- Recreate the two inspected 1920 × 1080 offline stills with `./art/render.ps1 -Pages castle,spiral -Place LastBus_A.rbxl` in PowerShell. They use the built assembly and original meshes with review lighting, terrain sampled from Land and illustrative trees. The first render exposed square tower cores. Their corrected cylinders are now asserted in e_castle.

### Approved uploads

| Mesh | Direct ID | Model ID | Triangles per copy |
|---|---|---|---:|
| StoneKeep | 72895309413321 | 83530584996608 | 514 |
| StoneFlags | 113326697455251 | 99599089996783 | 290 |
| StoneCrown | 80939932518426 | 128109016879361 | 280 |
| StoneArch | 92676993681053 | 108793549230342 | 460 |
| StoneFlight | 128849063088272 | 129892686854598 | 300 |

| Mono 44.1 kHz audio | ID | Seconds |
|---|---|---:|
| ValleyPlea | 116902775287340 | 3.84 |
| ValleyBawl | 87070294675918 | 3.22 |
| ValleyChoke | 91613520348184 | 2.91 |
| ValleyHeel | 93579753546091 | 0.83 |
| ValleyBolt | 125297647191437 | 0.65 |
| ValleyArc | 134254966620636 | 1.09 |

- Regenerate geometry and audio with `tools/lune.exe run assets/meshes` and `tools/lune.exe run assets/valley`. All 82 manifest file hashes matched approved upload records. Studio e_import resolved five new direct mesh IDs.
- The Night Caller uses two synthesized pulse trains with shared pitch drift and breath, irregular low subharmonics, sliding vowel resonances and filtered air. No sampled film input. FarCry kinds **Plea** and **Bawl** use the valley reflections. Shriek chooses either take by server timestamp with a wet ValleyChoke layer. Stare leads with ValleyChoke over breathing, wet clicks and a quieter plea. Patrol uses stone reflections on alternating heels, breath and exhale. Bolted RattleAt plays one thump and shake through Score.rattle even when both World and Atmos observe it.
- Score.miniTick(kind), Score.miniGood() and Score.miniFail() use the Self bus. Score.spark(part) and Score.bolt(panel, locked) are positional on World. Glass and capture impacts and the Glimpse rasp are slightly softer. Repeated remote capture stingers have a 2.2-second cooldown.

### Verification

- e_castle passed with the lead's doors in their open positions. The no-jump agent reached all 12 doorways, every patrol point and the bus. A server-owned avatar with jumping disabled walked the 59-waypoint route through KeyDoor. Reverse pathfinding passed. Minimum sampled clearance above the ramp was 14.3 studs.
- b_audio loaded 59, failed 0, SWAP true, MIX OK. f_score passed ten distant kinds at two pitches, both close cries, private controls, positional arc, stone footfalls, breathing, bolts and a single replicated shake. a_assets and a_assets2 passed with 82 shipped IDs, fallback rig and HUD, zero script or asset fetch errors.
- c_visuals found two obstructed markers on the initial east approach. With the gentler grade all 362 street nodes were clear and connected and c_visuals passed. e_detail passed on all six houses and the rig, loaded all ten StoneFlight sections of the lower spiral, then cleared them on camera exit. The final offline build counted 16,390 instances, 13,945 parts and 165 lights across the world, with a native estimate of 892,384 triangles excluding voxels.
- Before the final road adjustment, layout reached all 79 locked and 87 unlocked targets. a_perf passed with 16,391 instances, 13,946 parts, 165 lights, 1,792 MB server, 2,850 MB client, 16.9 ms average and 17.9 ms p95 in hidden Studio at spawn. These figures do not measure phone performance in the castle.
- Studio logged intermittent TexturePack 429 warnings during the rapid batch, including passing c_visuals, layout, a_assets2 and a_perf runs. The spaced e_castle and e_detail reruns were clean. With the lead running the entire suite through the same lock I withdrew my waiting duplicate reruns. The integrated a_assets log hit a 429 on the lead's build and needs a quiet retry. All tests requested of Astra passed on LastBus_A. Final audio balance by ear and physical phone play remain unverified. No push or publication.

## Live mesh orientation, departure insert and valley sound

- In a Studio Play client the skull, sockets, teeth and hood all measured within .00002 of 1 on each Size/MeshSize axis. The imported Cranium vertex mean was approximately (0, −.12228, +.06461) versus (0, −.12228, −.06461) in the centred glTF. The front incisor at (+.029, +.087, −.501) in the source arrived at (−.029, +.087, +.501). Hood, palm and torso had the same half-turn. Effigy now reverses the import yaw about each MeshPart centre after applying the authored joint offset. Native eyes and other details keep their original transforms.
- e_detail checks every mesh scale, the head direction, and real imported vertices via EditableMesh. The skull, nasal pad and incisors reach 1.30, 1.36 and 1.28 studs ahead of the eyes in Play. The source-based face preview rendered byte-identically. Studio could take a temporary capture but could not open it as an EditableImage, so there is no saved in-engine screenshot.
- From 2.20 to 5.45 seconds, a client-only copy of The Night Caller dances behind the departing coach. The copy snapshots the current costume, including the native fallback on a slow load. It uses independent joint output, planted feet and knee-relative wrists. The insert owns its fill light and leaves no tracks, gameplay token or sounds. c_intro checks framing, bounce, foot contact and cleanup, including a phase change mid-shot. Reproduce the inspected offline still after building with `./art/render.ps1 -Pages intro-twerk -Place LastBus_A.rbxl`. The exporter uses the game pose, bus and camera with offline woods and lighting.
- Atmos reads FarCryAt independently of CryAt, ignores stale events and passes FarCryPos to the valley mix. Groan, Howl, Wail, Whisper, Snap, Knock, Chitter and Scream each have three secondary layers chosen by server timestamp, small pitch changes, distance filtering, propagation delay, reverb, echo and two valley returns. Knock varies between two and four strikes. Chitter uses six to ten clicks. Stare breathes and clicks at Presence. Score.sensed plays a private thump and whisper swell. Score.sense plays the short private sonar pulse.
- Five original 44.1 kHz mono WAVs from `tools/lune.exe run assets/valley` are approved and loaded on the Studio client. ValleyWail, ValleyScream, ValleyKnock, ValleySnap and ValleyPulse have bundled fallbacks. All 71 manifest hashes have approved upload records. No place publication or git push. The final mix by ear and framing on physical devices remain unverified.

- On LastBus_A, c_intro, c_visuals, e_detail, both e_poses clients and f_score ended in `>> OK`. c_intro sampled 96 frames and .45 studs of bounce. f_score checked the two simultaneous replicated emitters, eight distant kinds at two pitches, positional effects, wet clicks, both private pulse envelopes and cleanup. b_audio reported `LOADED 53`, `FAILED 0`, `SWAP true`, `MIX OK`. a_assets returned true with 71 shipped IDs and zero script or asset fetch errors on fallback. Rebuilt after the safe-period change and repeated b_audio and a_assets with the same results. The other five tests disable the gameplay server.

## The Night Caller face pass

- The longer muzzle, orbital ridges, hollow cheeks and upper lip share a continuous surface. The jaw closes at the rear, with a small gap at the incisors, irregular crowns and offset canines. A thin grooved nose pad and recessed pinpoints replace the rounded shapes. The shared Dermis maps add sallow and grey mottling, muted bruising, pores and creases with varied roughness.
- The audit counted 59,584 imported rig triangles, up 260. The body and pelt geometry, pose graph, native stand-in and test expectations are unchanged. Studio counted 38 parts including 24 MeshParts with 20 SurfaceAppearances.
- Canid, Umber, Dentition, DermisColor, DermisNormal and DermisRoughness were approved. The e_import run resolved three mesh IDs. All 66 local manifest hashes match approved records and direct IDs. The uploader also updated its tracked scripts/upload-state.json. The lead owns that generated change.
- Built LastBus_A.rbxl and ran the shared Studio runner. c_visuals, e_detail, both e_poses clients and a_effigy ended in `>> OK`. The missing-ID fallback test a_assets returned `true` with terrain and HUD ready, no script errors and zero asset fetch errors. Studio logged a separate installed-plugin timeout during that test.
- Inspected all three 1920 × 1080 previews. After building, reproduce with `./art/render.ps1 -Pages night-caller-skin,night-caller-hunt,night-caller-face -Place LastBus_A.rbxl`. These use the game meshes and poses with offline lighting. In-game appearance on physical devices remains unverified. No push or place publication.

## Stone houses and The Night Caller

### Verification and handoff

- Rebuild the integrated place from HEAD. No outstanding asset or gameplay requests. No push or place publication by Astra. Phone play and visual fidelity on actual hardware remain unverified. The rigid articulation can still show seams at extreme bends.
- Studio via scripts/runall.ps1 on LastBus_A.rbxl passed layout (locked 79, unlocked 87, unreachable 0 in both), a_effigy, a_perf, gameplay (door, chase, rescue, escape, reset) and b_client (both error lists empty). These ran before the final two limb caps and texture pack cleanup. a_perf counted 14,441 instances, 12,866 parts and 152 lights. Client average 16.9 ms, p95 17.9 ms in hidden Studio. These are not device figures.
- Final build retests passed e_detail (six houses, 24 rig MeshParts, 20 finishes), c_visuals (38 total rig parts, Watch 8.8, Hunt 3.4, Glass 6.9, stride, Glimpse and low quality), e_world (lunge, miss, grip, haul, reset), a_assets and a_assets2 (both report true, native rig and HUD, zero fetch errors), and e_poses twice on both clients. The twelve-copy pose loop took 0.09–0.20 ms per frame.
- The glTF and PNG audit passed. All 66 manifest hashes match approved records and every mesh has an individual ID. Luau compilation, the repository word scan and git whitespace checks passed.

### Assets and integration

- Removed three redundant MaterialVariants after the first rapid Studio batch hit TexturePack HTTP 429. Fieldstone, Dermis and Pelt use only SurfaceAppearance templates in ValleyArt.Finishes now. The offline audit verifies their maps as well as the eight repeated Part materials. Studio's first e_poses run missed one impact on client one, and the first a_assets run recorded that engine upload limit. The first client missed the timed impact again in the first rerun. e_poses now waits for terrain, loaded clients and 0.8 seconds of regular simulation frames before starting the timed fall. The gameplay scripts and timing assertions for that test are unchanged. Both clients passed twice consecutively after the warm-up. The 429 did not recur in the final graphics or fallback logs.

- Inspected the three 1920 × 1080 renders in art. Reproduce after building with `./art/render.ps1 -Pages night-caller-skin,night-caller-hunt,cobble-house -Place LastBus_A.rbxl` from PowerShell. The exporter uses the game's glTF geometry, PBR maps, joint poses and baked 11 Juniper lot. Three.js provides the review lighting and woods. These images are offline previews. The renderer caches a checksum-verified Three.js library in the ignored art cache.

- All 29 additions are approved, including the revised corner and rounded joint caps. 66 of 66 manifest entries now resolve directly. Studio e_import returned the following individual IDs.
  - Gaunt 76156025062749, Deltoid 72670734660158, Radius 121282399751748, Throat 103313863367311
  - Canid 84031616430411, Umber 108211202885105, Dentition 102960449426050
  - Digits 117850992539275, Onyx 140499210670659, Paw 140389373606000
  - Cowl 138288395326299, Mantle 127444960850341, Hackles 134801742173797
- A chase render exposed pointed joints on deep bends. Rounded both tapers with quarter-circle end caps and lifted the elbow pole during the gallop. Mesh budget includes these changes.
- The original pose graph drives both the native fallback and the coordinated mesh swap. The mesh rig uses 24 rigid MeshParts with 20 SurfaceAppearances, 59,324 imported triangles, plus 14 native details. A missing mesh or failed preload leaves the original stand-in in place. c_visuals now allows 24 meshes and 20 PBR finishes for the added hood, mane, teeth and hands. e_detail requires the exact counts on an approved build.
- Updated the corner bevel on the second render pass. The figures below reflect the revised budgets. The layout run found 79 locked and 87 unlocked targets with zero unreachable.
- Six single-storey facades use 46 or 48 local MeshParts each. FABLE BOOKS, MOTH CAFE and 11 Juniper each cost 45,044 triangles. 15 Juniper and 6 Willow use 46,612 each. 10 Willow uses 42,836. All six together use at most 852 instances for stamps, folders, meshes and surface finishes. Range 148 studs or 82 on low, with 24 studs of hysteresis. Original walls, collisions and game props remain. Local shutters, trim and signs restore on exit.
- Approved mesh IDs from e_import via uploader --mesh-log
  - StonePier 120619547718553, StoneNarrow 137781910518208, StoneSpan 80708649033416, StoneCourse 98509977359029
  - StoneWindow 94729754926913, StonePortal 78840449890226, StoneCorner 93839192199605
- e_detail passed in Studio for every house, including Box, Automatic, nonphysical flags, material, opening counts and distance cleanup.

- All nine maps approved. IDs in Color / Normal / Roughness order
  - Fieldstone 94701229051234 / 126299969969939 / 99879796607343
  - Dermis 77858681592999 / 84465515686622 / 102356143257002
  - Pelt 71568311519197 / 132758882468829 / 99244676876746
- StonePier, StoneNarrow, StoneSpan, StoneCourse, StoneWindow, StonePortal and StoneCorner are reusable GLBs of 560–3,038 triangles each.

- Fieldstone, Dermis and Pelt each have a generated 512² colour, normal and roughness map. The Fieldstone atlas reserves its bottom quarter for mortar. No external art is embedded.
- The creature draws on modern horror fiction and coyote anatomy. See [The York Review](https://www.yorkreview.org/articles/the-navajo-skin-walkers-and-creepy-pasta-modernized-myth) and the [Arizona-Sonora Desert Museum skull guide](https://www.desertmuseum.org/fileexchange/fileexchange/skulls.pdf#page=25).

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
