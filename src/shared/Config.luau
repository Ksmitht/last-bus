-- Shared tuning for Last Bus. Server and client both read this; tests override fields instead of patching source.
local Config = {
	Round = 720, -- seconds of night [600 before the castle]
	Results = 9, -- results screen
	Intro = 5.5, -- opening shot before each night (0 = no Intro phase, used by tests) [10 before the fast start]
	-- Fast start: each night opens on one of these, equally likely (Night attrs Opening, OpeningAt; clients stage them).
	-- Opening forces one by name.
	Opening = "",
	Openings = { "Crash", "Blackout", "Passenger", "Broadcast", "Watching" },
	-- The cabinet by the spawn that is always live (Night attr FirstFuse). If it isn't on the map: the nearest unlocked
	-- box of the first district. "None" = no forced box.
	FirstFuse = "South Feeder",
	-- Classic, the first minute (seconds from OpeningAt): he stays away until At, then walks in from From to To studs,
	-- stares for Stare s, charges for at most Charge s, breaks off by Away and is gone by End. Nobody can be caught before
	-- Grace. Speeds: Walk (stalking), Speed (charge, after the slow first steps), Back (retreat). Tests skip it unless InTests.
	Stalk = { Enabled = true, InTests = false, At = 30, From = 56, To = 34, Stare = 3.5, Charge = 11, Away = 51, End = 60,
		Grace = 75, Walk = 7, Speed = 16, Back = 14 },
	-- Walk and sprint speeds, and stamina (0-100): Drain and Regen per second; exhausted players sprint again at Recover.
	-- [survivors 13 / 21, Night Caller player 14.5 / 19, drain 14, regen 8, recover 28]
	Move = { Walk = 15, Sprint = 21, KeeperWalk = 16.5, KeeperSprint = 19.5, Drain = 10, Regen = 9, Recover = 25 },
	-- Breaking in: hunting, he smashes ordinary doors (unlocked, not a castle room's) and ground-floor windows between him
	-- and his prey after winding up for Wind s. He goes for a window within See studs of him. Glass = the chance that a face
	-- at the window ends in an attack through it (once he is unleashed). Broken things stay broken until the next round.
	Breach = { Enabled = true, Wind = 0.35, See = 16, Glass = 0.35 },
	Climax = 90, -- seconds from the third relay until the bus leaves
	Cap = 12, -- max players per round
	HunterMinPlayers = 3, -- "Hunter" mode (one player is the Night Caller) needs at least this many
	Glimpses = 3, -- max far-off fog glimpses of the Night Caller per night (tests set 0) [5 before pass 5: fewer jump scares]
	TownEvents = true, -- random town events (phones, dogs, mimic voices, crows...) every EventGapMin-EventGapMax s
	EventGapMin = 40,
	EventGapMax = 70,
	-- Night modifiers: about half of all nights get one twist. Tests force one by name ("None" forces none).
	ModifierChance = 0.5,
	Modifier = "",
	Modifiers = { "ThickFog", "TwoVoices", "DeadBatteries", "FaultyGrid", "Restless" },
	-- Classic nights: paces the optional scares (Director.luau). false = the plain timers, exactly as before. Relief = seconds
	-- of calm after a chase, Alone = seconds on their own before someone is singled out, Silence = how often a hush comes first.
	Director = { Enabled = true, Relief = 20, Alone = 25, Silence = 0.3 },
	Difficulty = "", -- tests may force "Normal" or "Nightmare"; otherwise the lobby vote decides
	-- Hunter mode: "Call" places a mimic voice; speeds and cooldowns scale with the number of survivors.
	Call = { Range = 80, Cooldown = 30 },
	BlackoutCooldown = 40,
	-- Badge ids are created by the owner on the Creator Dashboard. 0 = not created yet, so it's skipped.
	Badges = { FirstEscape = 0, Rescuer = 0, NeverSeen = 0, Survivor10 = 0 },
	-- Game pass ids, created by the owner. 0 = not set up yet: the shop shows "coming soon".
	Passes = { FlashlightSkins = 0, Emotes = 0 },
	-- Lobby emotes: default Roblox R15 emote animations. Paid ones need the Emotes pass.
	Emotes = {
		{ id = "Wave", anim = 507770239, free = true },
		{ id = "Point", anim = 507770453, free = true },
		{ id = "Dance", anim = 507771019 },
		{ id = "Groove", anim = 507776043 },
		{ id = "Shuffle", anim = 507777268 },
		{ id = "Cheer", anim = 507770677 },
		{ id = "Laugh", anim = 507770818 },
	},
	-- Flashlight tints unlocked by saved total escapes.
	TorchColors = {
		{ id = "Warm", hex = "ffeac4", escapes = 0 },
		{ id = "Moon", hex = "cfe3ff", escapes = 1 },
		{ id = "Ember", hex = "ffb27a", escapes = 3 },
		{ id = "Verdigris", hex = "9ff0d4", escapes = 6 },
		{ id = "Lantern", hex = "ffd36b", escapes = 10 },
	},
	Battery = { Max = 100, DrainPerSecond = 0.55, Pickup = 45 },
	-- Wading the river (depth > Depth studs): walk speed x Player (the Night Caller player and AI x Keeper), noise up to Noise.
	Wade = { Depth = 0.6, Player = 0.55, Keeper = 0.7, Noise = 0.7 },
	-- For the first Unleash seconds of a Classic night he only stalks, scares and comes to noise; then a groan rolls over
	-- the town and he hunts freely. Tests run unleashed from the start unless they set LeashInTests=true.
	-- Every relay switched on brings that moment UnleashRelay s closer. Old values in brackets.
	Unleash = 240, -- [480, then 540 before the fast start]
	UnleashRelay = 45,
	LeashInTests = false,
	-- First catch: you collapse and crawl at Crawl.Speed until a teammate helps you up within Rescue.Window s
	-- (Rescue.Solo s alone), then you are safe for Rescue.Immunity s.
	Crawl = { Speed = 2.5 },
	-- Standing survivors can hop Jump.Height studs (low obstacles, never onto ledges he can't reach); landing after
	-- more than a moment in the air makes Jump.Noise. No jumping while down, hiding, held or as the Night Caller player.
	Jump = { Height = 3.2, Noise = 0.35 },
	Rescue = { Window = 50, Solo = 5, Immunity = 16 }, -- [35, 5, 12]
	-- Final catch: the body is dragged Taken.Distance studs into the fog over Taken.Duration s (after a Taken.Hold s grab).
	Taken = { Duration = 4.2, Distance = 18, Hold = 0.9 },
	-- Strikes: the AI lunges (token Act "Lunge") from Lunge.Start studs and catches Lunge.Time s later only if the target
	-- is still within Lunge.Reach studs and in sight. Act durations: Lunge.Show, Grab.
	Lunge = { Time = 0.35, Start = 4.6, Reach = 5.2, Show = 0.45, Grab = 0.9 },
	-- AI chase (against Move.Walk and Move.Sprint): lope speed, slow first steps, and losing you. Out of sight he follows your scent for
	-- Chase.Scent s, then only goes to where he last saw you, and gives up Chase.GiveUp s after losing sight.
	-- [lope 16 / 17 at full power when survivors walked at 13]
	Chase = { Lope = 17, LopeLate = 18, SlowFor = 2.0, Scent = 2.5, GiveUp = 7 },
	-- Fuse boxes per district: clamp(Base + ceil(survivors / Per), Min, Max). [2 + floor(n/3), 2..6]; Hunter mode unchanged.
	Repairs = { Base = 1, Per = 3, Min = 2, Max = 5 },
	-- Hunter mode: the Night Caller player only sees survivors within Reveal.See studs. Sprinting survivors show through
	-- walls within Reveal.Run studs; wading or noise >= Reveal.Level within Reveal.Range studs. Each lasts Reveal.Noise s.
	Reveal = { Noise = 2.5, Range = 70, Level = 0.6, See = 25, Run = 400 },
	-- Hunter mode: every Sense.Every s the Night Caller player senses every survivor (Sensed attr) for Sense.Show s.
	Sense = { Every = 10, Show = 2 },
	-- AI: when someone is loud (Noise >= Stare.Noise; at most every Stare.Cooldown s) or he picks a target, he appears
	-- Stare.Near-Stare.Far studs from them, staring, and decides after Stare.Min-Stare.Max s whether to attack. He never
	-- attacks before Stare.Min. Stillness, light off and broken sight calm him; noise, running and a light provoke him.
	Stare = { Min = 3, Max = 5.5, Near = 26, Far = 38, Noise = 0.8, Cooldown = 20 },
	-- The Night Caller's temperament: one of Styles per Classic night (night attr CallerStyle), never the same twice in a
	-- row; Style forces one. Tests have none ("") unless InTests. Each style weights the same habits differently:
	--   peek    chance that an outing is a peek from a corner or a tree (he ducks back when looked at)
	--   nose    chance that he goes to look at opened furniture or a hiding place instead; searches = hide checks a night
	--   feign   chance that, having lost someone, he only pretends to leave and waits out of sight
	--   attack  added to the chance that a stare ends in a chase; stare = how much longer than Stare.Min he may stare
	--   chase   length of a chase; grip = seconds added to Chase.GiveUp
	--   hear    noise that draws him (default Stare.Noise); alert = its cooldown (x Stare.Cooldown)
	--   quiet   added to the attack chance when the one he stares at makes no sound; decoy = chance of a false voice first
	--   gap     length of the pauses between appearances
	Caller = { Enabled = true, InTests = false, Style = "", Styles = {
		Stalker = { peek = .7, nose = .15, feign = .25, attack = -.08, stare = 1.6, gap = .8 }, -- always watching, seldom strikes
		Brute = { peek = .1, nose = .05, feign = 0, attack = .16, stare = .3, chase = 1.3, grip = 2, gap = 1.3 }, -- rare, blunt, relentless
		Trickster = { peek = .4, nose = .1, feign = .8, attack = 0, decoy = .5, gap = 1 }, -- false exits and false voices
		Searcher = { peek = .2, nose = .7, searches = 5, feign = .15, attack = -.04, gap = .95 }, -- goes through what you touched
		Listener = { peek = .25, nose = .3, searches = 3, feign = .35, hear = .55, alert = .65, quiet = -.2, attack = .06, grip = -1.5, gap = 1.1 }, -- hunts by ear
	} },
	-- A flashbang (FieldAction "Flash", where it burst, at most Range studs from the thrower) blinds the Night Caller for
	-- Stun s if he is within Radius studs of the burst with nothing in between. Then Rest s before it works again.
	-- A blinded Night Caller player walks at Slow x speed and can't strike or call a Blackout.
	Flash = { Range = 65, Radius = 22, Stun = 2.6, Rest = 6, Slow = .35 },
	Reward = 25, -- battery for every standing survivor (FieldAction "Reward")
	-- A district's lights come back one after another over Span s, nearest the relay first: street lamps, then the houses
	-- (night attrs Lit1-3, LitAt1-3 = when it started). Tests switch them all at once unless InTests.
	Restore = { Span = 6.5, InTests = false },
	Door = { Swing = .58 }, -- seconds a door takes to swing (Doors.client turns it; the server moves the leaf at the end)
	Depart = 1.6, -- seconds from the host's Start (player attr BoardedAt) until that group leaves the depot
	-- Distant cries (token FarCry/FarCryAt/FarCryPos) every FarCry.Min-FarCry.Max s, FarCry.Near-FarCry.Far studs out.
	FarCry = { Min = 15, Max = 30, Near = 90, Far = 170 },
	-- Fuse box mini-games (Fuse.client): each repair opens a Skill check, Wire match, light Sequence or Hold-steady gauge.
	-- A fail sparks (noise Spark) and they retry. Min = fastest plausible finish per kind (server check). Reach = studs
	-- they may drift from the box. Tests repair instantly unless InTests; Force picks the kind.
	Fuse = { Enabled = true, InTests = false, Force = nil, Spark = 1, Reach = 13,
		Min = { Skill = 1.2, Wire = 1.4, Sequence = 2.4, Hold = 4.2 } },
	-- The castle (pass 5): the third relay raises its portcullis; the bus key waits in the top-floor key room. Taking it
	-- starts the final run (Climax). The bus doors stay shut until the key reaches the bus. Rooms can be bolted from
	-- inside: he rattles a bolted door and moves on. Inside the castle he patrols, and only attacks within Castle.Close
	-- studs (in sight). Tests skip the castle unless InTests (then the third relay starts the run as before).
	Castle = { Enabled = true, InTests = false, Close = 13, Rattle = 2.6, Linger = 3 },
	ChatRange = 60, -- studs; walkie holders and spectators bypass it
	VoiceRange = 60, -- proximity voice fades out by this distance
	DataStoreName = "LastBus_Progress_v1",
}
-- Tests set attributes on this ModuleScript before a Studio session starts: Round=40, or Battery_DrainPerSecond=20 for nested tables.
for key, value in script:GetAttributes() do
	local group, field = key:match("^(%w+)_(%w+)$")
	if group and type(Config[group]) == "table" then
		Config[group][field] = value
	else
		Config[key] = value
	end
end
return Config
