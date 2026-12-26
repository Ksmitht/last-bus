# Last Bus opening sequence

A host starts a round in a depot circle. Every player in the group sees the same opening. The five scenes have equal odds.
To preview one in Studio, set the string attribute `Opening` on the Config module in ReplicatedStorage to `Crash`,
`Blackout`, `Passenger`, `Broadcast` or `Watching`. Clear it to return to random selection.

## Staging

The opening runs for 5.5 seconds. Hold Space, the controller A button or the screen for 0.55 seconds to skip the shot locally.
The group shares one server clock. Skipping never advances someone else's night.

The parked bus is the origin for the shots. The ground under its centre is local zero, +X points forward and
-Z faces the town. Keep the sightline clear from the Blackout camera at (16, 6.5, -42) toward the street lamps.
The Willow Street sign stands on the south curb for this reason.

`assets/opening.luau` builds seven models under `ReplicatedStorage.OpeningArt`. Keep the pivots, named limbs,
the driver's separate model, the two roadblock halves and the damage layer intact when editing.
The client clones these props for each shot. The town's parked bus stays in place.

## First minute

Time starts when the server enters `Night`. The `OpeningAt` attribute holds that instant in server time.

| Seconds | Event |
| --- | --- |
| 2–26 | Lamps burst, a figure runs across an open stretch of road and a nearby house alarm sounds when the scenery allows. |
| 30–60 | In Classic, the Night Caller approaches an exposed survivor, stares, charges and retreats. |
| 60 | The radio gives directions toward an unfinished district. |
| 75 | Classic opening protection expires. |
| 70–90 onward | Random encounters begin when the group is clear of immediate danger. |

## Map and supplies

South Feeder replaces the record shop's Market fuse box. It counts toward the existing Market quota.
Keep the space four studs along its local +Z axis clear for repairs. The 12 spawn positions all have a route to it.

Each of the 24 models under `town.Searchables` contains a fixed case and a moving `Front` with a `Handle.Use` prompt.
Drawers slide along +Z. Fridges and cabinets swing about the left jamb. Leave room for the player and the open front.

The server grants a starter item to each survivor and arbitrates claims on finds. A battery cell and a thermos activate
automatically when needed. A walkie grants access immediately. Use R, D-pad right or the flare button for ten seconds
of protection. The player keeps the flare if existing protection would last longer.

Ordinary unlocked doors and ground-floor glass can break. Locked doors and castle doors hold.
The client throws shards or splinters along the impact direction. The server restores broken parts for the next night.

## Studio checks

Run `scripts/runall.ps1` against a fresh build. The opening tests are `c_intro`, `g_play`, `g_opening`,
`g_breach`, `s_supplies`, `s_encounters` and `d_guide`. The lobby tests are `a_lobby` and `d_lobby`.
Run `tools/lune.exe run tests/s_offline LastBus.rbxl` for the loot rules and model inventory.

