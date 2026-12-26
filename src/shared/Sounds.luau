-- Roblox Creator Store audio. ProSoundEffects / APMOfficial and two synthetic
-- "hello" effects from ulobby and snatyjks. Verify each client asset in b_audio.
-- fallback = bundled rbxasset://sounds file (fpitch/fvolume) used when an id fails, so the night is never silent.
-- fpulse = the fallback loops and pulses that many times a second until its caller stops it (it stands in for a long recording).
-- pitch is the base PlaybackSpeed; Score multiplies it for melodic use. min/max = 3D roll-off distances.
local ids=require(script.Parent:WaitForChild("AssetIds"))
local function audioId(key)
 local uri=rawget(ids,key)
 return type(uri)=="string" and tonumber(uri:match("^rbxassetid://([1-9]%d+)$"))
end
-- Decorative loops stay silent until their own recording is available.
local function room(name,volume,near,far)
 local id=audioId(name)
 if not id then return nil end
 return {id=id,volume=volume,min=near or 10,max=far or 32,loop=true,room=true}
end
-- Complete, single-take monster cues. The score retains its old layered
-- performances for ids that have yet to clear moderation or fail to load.
local function caller(name,volume,near,far,backup)
 local id=audioId("Caller"..name)
 if not id then return nil end
 return {id=id,volume=volume,min=near,max=far,fallback=backup}
end
local function valley(name,volume,file,pitch)
 local id=audioId("Valley"..name)
 if not id then return {file=file,volume=volume,pitch=pitch} end
 return {id=id,volume=volume,fallback=file,fpitch=pitch}
end
return {
 WardAir = room("WardAir",.09),
 DrainRun = room("DrainRun",.10),
 DispatchFan = room("DispatchFan",.08),
 LockerDraft = room("LockerDraft",.075),
 SealPlant = room("SealPlant",.08),
 VaultAir = room("VaultAir",.065),
 ColaCooler = room("ColaCooler",.07,4,14),
 CallerHollow = caller("Hollow",.91,35,665,"action_falling.ogg"),
 CallerJaw = caller("Jaw",.94,15,69,"action_footsteps_plastic.mp3"),
 CallerDoor = caller("Door",.75,12,42,"action_falling.ogg"),
 CallerEyes = caller("Eyes",.91,25,99,"action_falling.ogg"),
 CallerRun = caller("Run",.64,32,340,"action_get_up.mp3"),
 CallerLast = caller("Last",.53,8,25,"action_falling.ogg"),
 CallerHelp = caller("Help",1.25,32,150,"action_get_up.mp3"),
 CallerScratch = caller("Scratch",1.12,19,70,"action_footsteps_plastic.mp3"),
	ValleyWail = valley("Wail",.54,"action_falling.ogg",.58),
	ValleyScream = valley("Scream",.49,"action_get_up.mp3",1.17),
	ValleyKnock = valley("Knock",.92,"action_jump_land.mp3",.78),
	ValleySnap = valley("Snap",1,"action_footsteps_plastic.mp3",1.52),
	ValleyPulse = valley("Pulse",.48,"action_get_up.mp3",.91),
	ValleyPlea = valley("Plea",.79,"action_falling.ogg",.49),
	ValleyBawl = valley("Bawl",.74,"action_get_up.mp3",.68),
	ValleyChoke = valley("Choke",.94,"action_falling.ogg",.67),
	ValleyHeel = valley("Heel",.89,"action_jump_land.mp3",.65),
	ValleyBolt = valley("Bolt",.66,"action_footsteps_plastic.mp3",.73),
	ValleyArc = valley("Arc",1,"action_jump_land.mp3",1.26),
	Splash = { file = "impact_water.mp3", volume = .54, min = 12, max = 68, pitch = 1.22 },
	Wade = { file = "action_swim.mp3", volume = .36, min = 9, max = 46, pitch = 1.36 },
	Drip = { file = "impact_water.mp3", volume = .14, min = 5, max = 25, pitch = 2.6 },
	RadioStatic = { id = 9118026602, volume = .23, fallback = "action_falling.ogg", fpitch = 2.2 },
	Engine = { id = 9112735637, volume = .72, min = 27, max = 155, fallback = "action_falling.ogg", fpitch = .46 },
	AirBrake = { id = 9114659834, volume = .53, min = 24, max = 95, fallback = "action_falling.ogg", fpitch = 1.46 },
	Siren = { id = 9113073742, volume = .53, min = 155, max = 760, fallback = "action_falling.ogg", fpitch = 1.7 },
	Horn = { id = 9114660894, volume = .95, min = 165, max = 780, pitch = .85, fallback = "action_get_up.mp3", fpitch = .51 },
	Wind = { id = 9113286969, volume = 0.56, pitch = 0.82, loop = true, fallback = "action_falling.ogg", fpitch = 0.77, fvolume = 0.49 },
	Crickets = { id = 9112764573, volume = 0.036, pitch = 0.79, loop = true, fallback = "action_falling.ogg", fpitch = 1.32, fvolume = 0.035 },
	Owl = { id = 9117181540, volume = 0.36, min = 30, max = 260, fallback = "action_get_up.mp3", fpitch = 0.46 },
	DoorOpen = { id = 9120839581, volume = 0.75, fallback = "action_get_up.mp3", fpitch = 1.36, fvolume = 0.87 },
	DoorCreak = { id = 9120838961, volume = 0.5, fallback = "action_footsteps_plastic.mp3", fpitch = 0.39, fvolume = 0.63 },
	DoorShut = { id = 9113366556, volume = 0.85, fallback = "action_jump_land.mp3", fpitch = 0.53, fvolume = 1.2 },
	GlassTap = { id = 9120756445, volume = 1, fallback = "action_jump_land.mp3", fpitch = 1.2, fvolume = 1.1, max = 70 },
	GlassTap2 = { id = 9119918673, volume = 0.8, fallback = "action_jump_land.mp3", fpitch = 1.06, fvolume = 1.1, max = 70 },
	Step = { id = 9114523345, volume = 0.85, pitch = 0.78, fallback = "action_jump_land.mp3", fpitch = 0.66, fvolume = 0.78, max = 64 },
	Step2 = { id = 9114523358, volume = 0.85, pitch = 0.74, fallback = "action_jump_land.mp3", fpitch = 0.62, fvolume = 0.78, max = 64 },
	Drone = { id = 9112775629, volume = 0.5, loop = true, fallback = "action_jump_land.mp3", fpitch = 0.25, fvolume = 0.3 },
	Throb = { id = 9116329971, volume = 0.45, loop = true, fallback = "action_falling.ogg", fpitch = 0.4, fvolume = 0.3 },
	-- Melodic voice for the original ostinato (Score re-pitches it per note).
	Note = { id = 9117323317, volume = 0.6, pitch = 2, fallback = "action_jump_land.mp3", fpitch = 1 },
	Whisper = { id = 9126213995, volume = 1.05, fallback = "action_falling.ogg", fpitch = 1.8 },
	Hello = { id = 123972312750518, volume = 1.24, min = 36, max = 155, fallback = "action_get_up.mp3", fpitch = 0.62 },
	Answer = { id = 138600283487792, volume = 1.05, min = 36, max = 155, fallback = "action_get_up.mp3", fpitch = 0.73 },
	Caw = { id = 9118067220, volume = 0.86, min = 26, max = 180, fallback = "action_get_up.mp3", fpitch = 1.28 },
	Caw2 = { id = 9118066001, volume = 0.73, min = 26, max = 180, fallback = "action_get_up.mp3", fpitch = 1.45 },
	Rasp = { id = 9113984054, volume = 0.9, min = 17, max = 69, fallback = "action_falling.ogg", fpitch = 0.45 },
	Growl = { id = 9125467848, volume = 0.82, min = 22, max = 98, fallback = "action_get_up.mp3", fpitch = 0.39 },
	Sting = { id = 9117314713, volume = 0.55, fallback = "action_jump_land.mp3", fpitch = 0.3, fvolume = 0.66 },
	Boom = { id = 9113551995, volume = 0.5, fallback = "action_jump_land.mp3", fpitch = 0.56, fvolume = 0.85 },
	Whoosh = { id = 9126229255, volume = 0.45, fallback = "action_falling.ogg", fpitch = 1.5, fvolume = 0.5 },
	Click = { id = 9119717286, volume = 0.8, fallback = "action_jump_land.mp3", fpitch = 1.6, fvolume = 0.9 },
	Breaker = { id = 9113807715, volume = 0.7, fallback = "action_jump_land.mp3", fpitch = 0.75, fvolume = 0.6, max = 90 },
	Hum = { id = 9114246115, volume = 0.35, fallback = "action_jump_land.mp3", fpitch = 1.12, fvolume = 0.4, max = 90 },
	Rain = { id = 9112853287, volume = 0.47, loop = true, fallback = "action_falling.ogg", fpitch = 1.8, fvolume = 0.25 },
	Heartbeat = { id = 9043365727, volume = 0.55, loop = true, fallback = "action_jump_land.mp3", fpitch = 0.5, fvolume = 0.5 },
	Breath = { id = 9125572450, volume = 0.4, fallback = "action_get_up.mp3", fpitch = 0.6, fvolume = 0.4 },
	Exhale = { id = 9113586144, volume = 0.35, fallback = "action_get_up.mp3", fpitch = 0.5, fvolume = 0.3 },
	Rustle = { id = 9113384698, volume = 0.6, fallback = "action_get_up.mp3", fpitch = 0.8, fvolume = 0.6 },
	Phone = { id = 9119968085, volume = 0.8, fallback = "action_jump_land.mp3", fpitch = 1.5, fvolume = 0.6, min = 12, max = 140 },
	Alarm = { id = 9113719289, volume = 0.6, fallback = "action_falling.ogg", fpitch = 2.4, fvolume = 0.7, fpulse = 2.2, min = 20, max = 260 },
	Dog = { id = 9113955086, volume = 0.8, fallback = "action_jump_land.mp3", fpitch = 2, fvolume = 0.6, min = 16, max = 220 },
	Howl = { id = 9113954299, volume = 0.62, min = 40, max = 400, fallback = "action_falling.ogg", fpitch = 0.49 },
	Lamp = { id = 9116212544, volume = 0.8, fallback = "action_jump_land.mp3", fpitch = 2.2, fvolume = 0.8, min = 10, max = 120 },
	Buzz = { id = 9116271264, volume = 0.6, fallback = "action_jump_land.mp3", fpitch = 3, fvolume = 0.3, min = 10, max = 120 },
	Ping = { id = 9120456889, volume = 0.5, fallback = "action_jump_land.mp3", fpitch = 1.6, fvolume = 0.5 },
	Torch = { id = 9114480271, volume = 0.45, fallback = "action_jump_land.mp3", fpitch = 2.2, fvolume = 0.5 },
	Keys = { id = 9116176803, volume = 0.55, fallback = "action_jump_land.mp3", fpitch = 2, fvolume = 0.5 },
}
