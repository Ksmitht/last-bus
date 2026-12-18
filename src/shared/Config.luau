-- Shared tuning for Last Bus. Server and client both read this; tests override fields instead of patching source.
local Config = {
	Round = 600, -- seconds of night
	Lobby = 18, -- lobby countdown
	LobbyAllReady = 5, -- countdown once every waiting player is ready
	Results = 9, -- results screen
	Intro = 10, -- opening shot before each night (0 = no Intro phase, used by tests)
	Climax = 90, -- seconds from the third relay until the bus leaves
	Cap = 12, -- max players per round
	HunterMinPlayers = 3, -- "Hunter" mode (one player is the Night Caller) needs at least this many
	Glimpses = 5, -- max far-off fog glimpses of the Night Caller per night (tests set 0)
	TownEvents = true, -- random town events (phones, dogs, mimic voices, crows...) every EventGapMin-EventGapMax s
	EventGapMin = 40,
	EventGapMax = 70,
	-- Night modifiers: about half of all nights get one twist. Tests force one by name ("None" forces none).
	ModifierChance = 0.5,
	Modifier = "",
	Modifiers = { "ThickFog", "TwoVoices", "DeadBatteries", "FaultyGrid", "Restless" },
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
	-- Pass 4: the owner found survival too hard. Old values in brackets (reasons in notes/opus-d.md).
	Unleash = 540, -- [480]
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
	-- AI chase (walk 13, sprint 21): lope speed, slow first steps, and losing you. Out of sight he follows your scent for
	-- Chase.Scent s, then only goes to where he last saw you, and gives up Chase.GiveUp s after losing sight.
	-- [lope 17 / 18 at full power, slow start 1.6 s, no line-of-sight give-up]
	Chase = { Lope = 16, LopeLate = 17, SlowFor = 2.0, Scent = 2.5, GiveUp = 7 },
	-- Fuse boxes per district: clamp(Base + ceil(survivors / Per), Min, Max). [2 + floor(n/3), 2..6]; Hunter mode unchanged.
	Repairs = { Base = 1, Per = 3, Min = 2, Max = 5 },
	-- Hunter mode: survivors who sprint, wade or make noise >= Reveal.Level within Reveal.Range studs of the Night Caller
	-- player show through walls for him for Reveal.Noise s.
	Reveal = { Noise = 2.5, Range = 70, Level = 0.6 },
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
