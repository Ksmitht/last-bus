# Astra-S / pass 4

## Request for lead / gameplay

Rounds.prepare disables Jumping and sets JumpPower and JumpHeight to zero for everyone.
World responds to real Jumping and Landed transitions without changing movement. If jumping is
intended during play, please enable it for standing survivors and restore it after rescue in
Rounds. Keep it disabled while Down. The Studio fixture tests motion with jumping available.

## Coordination

Effigy owns lunge and grab timing. Bodies owns collapse, crawl and drag timing.
Score.drag returns a Terrain Attachment for Bodies to move and destroy. Nightfall already calls
Score.splash while moving in water, Score.keys on pickup and the main signal sounds.

## Audio

No new uploads or IDs. Each name below is a key in the existing Sounds library. The World
and Self buses have independent compressors at -10 dB, 6:1 with 6 ms attack and 260 ms release.
This is headroom management. Actual playback levels still need a device listening pass.

### Contacts

| Floor | Impact | Secondary texture |
| --- | --- | --- |
| Asphalt | Step2 at 1.68x | Rustle at 1.9x |
| Concrete / Pavement | Step at 1.48x | GlassTap2 at 1.37x |
| Wood / WoodPlanks | DoorShut at 1.8x | DoorCreak at 1.33x |
| Slate / Marble | GlassTap at 1.67x | Step2 at 1.81x |
| Pebble | Rustle at 1.6x | Keys at 0.82x |
| Grass / LeafyGrass / Mud / Ground / Sand | Rustle at 0.92x | Step at 1.19x |
| Metal / DiamondPlate / CorrodedMetal / Foil | Breaker at 1.85x | Keys at 1.5x |
| Shallow water | Splash at 1.05x | Wade at 1.16x |

Ratios multiply the library pitch, with slight variation. Crop the hits to single transients.
World accumulates horizontal travel at 20 Hz for nearby local and remote characters. Speed
controls cadence, pitch, level and range. Group activity reduces the level of remote steps.
Default movement sounds are muted on the root, including late arrivals. Hidden characters,
the Keeper and non-playing survivors are excluded during a night. Down uses Bodies' arm
stroke timing, checking the floor at each elbow with a Rustle over the quieter contact.
Water uses Land.inWater and Wading on entry and Nightfall's existing splash cadence in motion.

### Night Caller

| Cry | Base | Random second voice | Reach in studs |
| --- | --- | --- | --- |
| Groan | Growl | Rasp / Whisper / Exhale | 880 |
| Howl | Howl | Growl / Rasp / Caw2 | 665 |
| Shriek | Rasp | Sting / Caw / Growl | 340 |
| Click | Click | Drip / GlassTap / Breath | 69 |
| Rattle | Keys | DoorCreak / Rustle / Click | 96 |
| Breath | Breath | Exhale / Whisper / Rasp | 42 |
| Taken | Howl | Whisper / Rasp / Sting | 920 |

Atmos reads CryAt and Cry together after replication. The server timestamp seeds the pitch,
length, second voice and offset. Arrival uses 410 studs/s with elapsed network time deducted.
EQ, echo feedback, reverb and decay change with distance. Two separated points on Land.outline
return quieter and darker copies after the extra travel. Click and Rattle get irregular bursts.
The sustained calls crossfade five short pieces from the sample tail in reverse order. This
approximates a reversed tail with Sound's forward playback. Round changes clear pending returns.
Only the gait follows the live token between cries. The older continuous proximity calls are gone.

### Events and motion

- Whoosh / Rasp on lunge, a cloth snap and Growl on grab, a low Step and Boom under the fall.
  Drag carries a filtered Whisper, sustained Rustle and intermittent scratch pairs on one attachment.
- Nightfall's Door, Glass, Click, Power, Trip, Unleashed, Blackout, Captured, key and climax calls
  use layered variants. Atmos adds Search knocks, the downward 20% battery crossing and nearby
  Down / Taken cries. Score.onCue drives the existing HUD vocabulary.
- Door proxies follow the live server pivot with a push, handle dip, overshoot and dust.
  RattleAt shakes the panel and hardware. Proxies have no collision, touch or query behavior.
- A hinged fuse cover reveals a sliding cartridge, spark burst and indicator pulse. A relay
  throws on Done and resets on Trip. Mode changes cancel older animation and restore visibility.
  ReduceFlicker skips the indicator pulse and camera dip and reduces the sparks.
- Takeoff scuffs and landing impacts use the floor. Water entry, wake rings and drips have bounded
  lifetimes. LowQuality reduces particles and wake frequency.

## Studio checks

The shared Studio runner uses an isolated place name. Initial runs on LastBus_S passed
b_audio ("LOADED 48", "FAILED 0", "SWAP true", "MIX OK"), a_perf ("parts 12800",
"lights 152", "client frameMs 16.9"), gameplay, solo, layout (79/87 reachable), a_hide,
a_items, a_lobby, a_effigy and a_night. The rest of that 28-test suite also passed.

| Checks | Selected output |
| --- | --- |
| a_pass2 / a_mods | "caption [A door creaks — behind you]", "TwoVoices: a second voice answers" |
| b_client / b_layout | "hidden view + muffle", "heartbeat rises near", zero client errors, "42 layouts" |
| c_visuals / c_intro | "siren + horn 12.08s + beacon", "finish 10.02s" |
| a_terrain / a_assets / a_assets2 / a_gate | "swim 0", "no script errors" with missing and invalid IDs, "TerrainReady never" with terrain disabled |
| a_leash / a_wade / c_valley | "groan true", "[Splashing through water — to your left]", "fords 3 deck 12" |
| d_capture / d_guide | "act + cry attributes", "taken: drag 18.0 studs, out, cleaned up", "locked door -> Get the Cinema key" |
| d_lobby / d_lure / d_team | "results: Taken by the mist", "40/40 lured", "noise 16/16", "tags: hidden, far, Night Caller, down" |

After the group mix refinement on LastBus_S_mix, b_audio again reported "LOADED 48",
"FAILED 0", "SWAP true", "MIX OK". a_perf passed with 12,866 parts, 152 lights,
2,035 MB client total and 67.6 ms frames. The runner treats hidden Studio frame times as
report-only due to throttling. f_crew passed with two clients, "road 5, wood 5, hidden and
keeper silent, Down + Taken >> OK".

Two initial animation checks reported "no clawing" and "miss" on LastBus_S_mix.
After Astra updated the wrist animation and allowed a full distant animation sample,
LastBus_S_final passed e_poses on both clients ("feet first + wrist flex", 12 poses
including Motor6D at 0.18 and 0.09 ms/frame) and e_world ("reach, miss, seize, haul,
reset", weather, role and lobby restored).
