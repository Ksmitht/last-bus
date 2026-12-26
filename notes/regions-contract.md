# Regions integration

Both scripts are named Regions, one server Script and one client LocalScript. No new remotes in the build. Regions creates Night.RegionNotice for server-to-player text. Night.Map selects Briar Glen (default), Floodplain or Quarantine.

Night attributes owned by Regions

- `RegionEvent` = "" or one of `Blood Moon`, `Heavy Fog`, `Blackout`, `False Evacuation`, `Earthquake`, `Silent Night`. `RegionEnds` is the absolute server time or 0. No overlap, no events at night start, castle opening or climax. Blood Moon is eligible only after AI unleash, outside Hunter mode.
- `RegionEvent` changes back to "" on expiry, phase change or interruption. Check its current value when computing effects. Do not snapshot or reset other modifiers.

## Parent edits needed

1. Keeper — when `self.night:GetAttribute("RegionEvent")=="Blood Moon"`, add .25 to stare attack chance before clamp, increase active pursuit speed modestly after SlowFor (cap below sprint), and shorten new rests. Keep safety checks. Ignore LurePos below Y=-100 in Keeper:lure. Rounds already filters FieldRoom in sense. Regions sets FieldRoom="Underground" and FieldLeave on entry and clears only that value on exit. No Field edits needed.
2. Score — route environmental sound names in make through a dedicated SoundGroup under world. Set that group's Volume to 0 during Silent Night, else 1 (watch ReplicatedStorage.Night RegionEvent). Include Wind, Crickets, Rain, Owl, Hum, RadioStatic, Rustle, Boom, Caw, Caw2, Phone, Alarm, Dog, Howl, Buzz, Lamp, Drip and similar ambient sources. Preserve threat cues, dialogue, music, player sounds and UI. This covers loops already playing and fallback sources. Skip ambient cues for muted sounds.
3. Rounds — in wantLamp after the Mast beacon exception return false during Blackout for town lamps excluding lobby and real bus. Connect RegionEvent changes after applyLamp to reapply lampList on entry and exit. This lets power, breaker and snapped state keep changing normally. Also return false at top of ValleyPower.fed during Blackout so signs stay out. Regions handles independent emergency lights and grading.
4. Graphics.client — after computing wanted fog distance, before the hunter branch, apply `if playing and night:GetAttribute("RegionEvent")=="Heavy Fog" then wanted=math.min(wanted,math.max(36,wanted*.53),56) end`. Optional map bias for Floodplain is `wanted*=.91` during Night before this cap. Existing smoothing, close-range visibility and hunter vision stay intact. Regions does not write FogEnd, Weather or Exposure.
5. Events.server — exclude players in FieldRoom Underground from both survivor candidate lists so that AI lures and surface encounters don't target tunnels. Exclude Emergency from lamp snapping.

## Geometry

Use the agreed persistent Expansion.Regions hierarchy. Gate pairs use the same Link and both need a Landing CFrame on their own side. If possible give surface entrances optional string attribute `ClosedOn` = "Floodplain" or "Quarantine" for intentional route changes. Otherwise Regions closes opposite ends of the sorted surface links on these maps. All exits always usable and no closures on Briar Glen. Provide at least three surface links, with connected tunnels and readable exits. Keep Emergency untagged, off, with a PointLight. Danger is an oriented horizontal volume/marker. Blockade variants must leave detours and avoid objective/spawn footprints. FalseBus should be an anchored decoy with no working seats or prompts, away from the real bus and objective paths. No extra assets needed.
