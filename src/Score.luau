-- All Last Bus audio. Sounds come from ReplicatedStorage.Sounds (Roblox library ids + bundled fallbacks).
-- The suspense score is an original minor-second ostinato played on a re-pitched pluck over a drone.
-- Music follows the first window scare and proximity, then drives the final run.
-- every world sound is muffled while hiding. Door, relay, footfall, glass and event sounds are 3D.
local SoundService=game:GetService("SoundService")
local ContentProvider=game:GetService("ContentProvider")
local Storage=game:GetService("ReplicatedStorage")
local list=require(Storage:WaitForChild("Sounds"))
local Score={failed={},hiding=false,weather="Clear",muted=false}
local failed=Score.failed
local cues=Instance.new("BindableEvent")
local lastCue={}
function Score.onCue(callback)
 return cues.Event:Connect(callback)
end
-- Do not reveal inaudible events to players across town.
local function cue(kind,pos,range)
 local cam=workspace.CurrentCamera
 if range and pos and cam and (cam.CFrame.Position-pos).Magnitude>=range then return end
 local now=os.clock()
 if now-(lastCue[kind] or -math.huge)<1.5 then return end
 lastCue[kind]=now
 cues:Fire(kind,pos)
 return true
end
local function group(name)
 local g=SoundService:FindFirstChild(name) or Instance.new("SoundGroup")
 g.Name=name g.Volume=1 g.Parent=SoundService
 return g
end
local world,own=group("World"),group("Self")
local muffle=world:FindFirstChild("Muffle") or Instance.new("EqualizerSoundEffect")
muffle.Name="Muffle" muffle.LowGain=0 muffle.MidGain=0 muffle.HighGain=0 muffle.Parent=world
local loops={}
local function source(e,fb)
 if e.file then return "rbxasset://sounds/"..e.file end
 return fb and "rbxasset://sounds/"..e.fallback or "rbxassetid://"..e.id end
local function apply(s,name,gain,speed)
 local e=list[name]
 local fb=failed[name]==true
 s.SoundId=source(e,fb)
 s.Volume=(fb and (e.fvolume or e.volume) or e.volume)*(gain or 1)
 s.PlaybackSpeed=(fb and (e.fpitch or 1) or (e.pitch or 1))*(speed or 1)
end
-- make(name, parent, gain, speed): nil when the id failed and there is no fallback (decorative layers).
local function make(name,parent,gain,speed,private)
 local e=list[name]
 if not e or (failed[name] and not e.fallback) then return nil end
 local s=Instance.new("Sound")
 s.Name=name
 apply(s,name,gain,speed)
 s.Looped=e.loop==true
 s.RollOffMode=Enum.RollOffMode.InverseTapered
 s.RollOffMinDistance=e.min or 8
 s.RollOffMaxDistance=e.max or 58
 s.SoundGroup=private and own or world
 s.Parent=parent
 if not s.Looped then
  s.Ended:Once(function() task.delay(.1,function() s:Destroy() end) end)
  task.delay(40,function() if s.Parent then s:Destroy() end end)
 end
 return s
end
Score.make=make
local function play(name,parent,gain,speed,private)
 local s=make(name,parent,gain,speed,private)
 if s then s:Play() end
 return s
end
Score.play=play
-- A point in space for positional one-shots.
local function at(pos,life)
 local a=Instance.new("Attachment")
 a.Name="Sound point" a.WorldPosition=pos a.Parent=workspace.Terrain
 task.delay(life or 14,function() a:Destroy() end)
 return a
end
Score.at=at
-- The bundled water recordings include several seconds of tail. Keep a
-- short splash envelope so running across the ford doesn't stack loops.
local tweens=game:GetService("TweenService")
local function runoff(sound,hit)
 if not sound then return end
 task.delay(hit,function()
  if not sound.Parent then return end
  tweens:Create(sound,TweenInfo.new(.17),{Volume=0}):Play()
  task.delay(.2,function() sound:Destroy() end)
 end)
end
function Score.splash(pos)
 cue("Splash",pos,68)
 local point=at(pos,1)
 runoff(play("Splash",point,.86,.96+math.random()*.2),.22)
 task.delay(.1,function() runoff(play("Wade",point,.7,1+math.random()*.2),.24) end)
end
function Score.drip(pos)
 runoff(play("Drip",at(pos,1),.85,.91+math.random()*.22),.1)
end
local function loop(name,private)
 local s=make(name,SoundService,0,1,private)
 if not s then return nil end
 loops[name]={sound=s,gain=0,speed=1}
 s:Play()
 return s
end
local function level(name,gain,speed)
 local l=loops[name]
 if not l then return end
 l.gain,l.speed=gain,speed or 1
 local e=list[name]
 local fb=failed[name]==true
 l.sound.Volume=(fb and (e.fvolume or e.volume) or e.volume)*gain
 l.sound.PlaybackSpeed=(fb and (e.fpitch or 1) or (e.pitch or 1))*(speed or 1)
end
-- Detect ids that fail to load and swap running loops to their fallback.
local function fail(name)
 if failed[name] then return end
 failed[name]=true
 local l=loops[name]
 if l then
  if list[name].fallback then apply(l.sound,name,l.gain,l.speed) l.sound:Play() else l.sound:Destroy() loops[name]=nil end
 end
end
Score.fail=fail
task.spawn(function()
 local probes,byId={}, {}
 for name,e in list do
  local s=Instance.new("Sound") s.SoundId=source(e,false)
  table.insert(probes,s) byId[s.SoundId]=name
 end
 pcall(function()
  ContentProvider:PreloadAsync(probes,function(id,status)
   if status==Enum.AssetFetchStatus.Failure and byId[id] then fail(byId[id]) end
  end)
 end)
 task.wait(12)
 for _,s in probes do
  if (not s.IsLoaded or s.TimeLength<=0) and byId[s.SoundId] then fail(byId[s.SoundId]) end
  s:Destroy()
 end
end)
local wind=loop("Wind")
loop("Crickets")
loop("Drone")
loop("Throb")
loop("Rain")
loop("Heartbeat",true)
local function tone(where,semi,gain,voice)
 local s=make(voice or "Note",where,gain,2^(semi/12))
 if not s then return end
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=3.3 room.WetLevel=-5 room.DryLevel=-2
 room.Parent=s
 s:Play()
end
Score.tone=tone
function Score.door(part,open)
 if not part then return end
 cue("Door",part.Position,list.DoorCreak.max or 58)
 if open then
  play("DoorOpen",part,1,.95+math.random()*.1)
  play("DoorCreak",part,1,.92+math.random()*.16)
 else
  play("DoorCreak",part,.7,1.15)
  task.delay(.42,function() if part.Parent then play("DoorShut",part) end end)
 end
end
function Score.glass(pane)
 if not pane then return end
 cue("Glass",pane.Position,list.GlassTap.max)
 for j,offset in {0,.17,.53} do
  task.delay(offset,function()
   if not pane.Parent then return end
   local tap=play(j==2 and "GlassTap2" or "GlassTap",pane,1.45,1-j*.067)
   if tap then tap.RollOffMinDistance=19 end
   if j==3 then play("Boom",pane,.64,1.12) end
  end)
 end
end
function Score.switch(part,power)
 if not part then return end
 cue(power and "Power" or "Switch",part.Position,power and list.Breaker.max or list.Buzz.max)
 play("Click",part)
 play("Buzz",part,.38,1.26)
 if power then
  play("Breaker",part)
  play("Hum",part)
  task.delay(.27,function() play("Breaker",SoundService,.41,.78) end)
 end
end
local function spatial(name,parent,gain,speed,wet)
 local s=make(name,parent,gain,speed)
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=3.7 room.DryLevel=-1 room.WetLevel=wet
 room.Parent=s
 s:Play()
 return s
end
-- Inside the listener's head. Bypass the muffled world mix even in a hiding spot.
function Score.whisper()
 cue("Whisper")
 local s=make("Whisper",SoundService,1,1.2,true)
 local eq=Instance.new("EqualizerSoundEffect")
 eq.LowGain=-11 eq.MidGain=2 eq.HighGain=3 eq.Parent=s
 s:Play()
 play("Exhale",SoundService,.88,1.14,true)
 task.delay(.18,function() play("Whisper",SoundService,.31,.83,true) end)
end
function Score.caught()
 cue("Captured")
 play("Boom",SoundService,1.35,.75,true)
 play("Step2",SoundService,.75,.69,true)
end
-- Someone else was captured at pos, d studs away.
function Score.captured(pos,d)
 cue("Captured",pos,260)
 local s=make("Sting",at(pos,20),math.clamp(1.4-d/110,.35,1),.85)
 if not s then return end
 s.RollOffMinDistance=30 s.RollOffMaxDistance=260
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=4.5 room.WetLevel=0 room.DryLevel=-6 room.Parent=s
 s:Play()
end
function Score.blackout(pos)
 cue("Blackout",pos)
 local buzz=play("Buzz",SoundService,1.13,1.2)
 local origin=at(pos,22)
 for j=1,5 do
  task.delay(j*.08,function()
   if buzz.Parent then buzz.PlaybackSpeed=1.19-j*.16 buzz.Volume*=.78 end
  end)
 end
 task.delay(.32,function()
  play("Breaker",SoundService,1.1,.74)
  play("Boom",SoundService,.94,.8)
  local howl=spatial("Howl",origin,1.3,.76,-3)
  howl.RollOffMinDistance=95 howl.RollOffMaxDistance=620
 end)
end
local lastCall
function Score.mimic(pos)
 cue("Mimic",pos,list.Hello.max)
 local origin=at(pos,10)
 local name=lastCall=="Hello" and "Answer" or "Hello"
 lastCall=name
 local pitch=.8+math.random()*.14
 local call=spatial(name,origin,1,pitch,-7)
 local tear=Instance.new("DistortionSoundEffect")
 tear.Level=.19 tear.Parent=call
 task.delay(.12,function() spatial(name,origin,.27,pitch*.74,-2) end)
 task.delay(.76,function()
  local breath=spatial("Whisper",origin,.21,1.1,-4)
  breath.RollOffMinDistance=26 breath.RollOffMaxDistance=100
 end)
end
function Score.glimpse(pos)
 cue("Growl",pos,152)
 local s=spatial("Rasp",at(pos,9),.5,1.37,-6)
 s.RollOffMinDistance=48 s.RollOffMaxDistance=152
end
-- The leash comes off: one deep groan heard everywhere at once (not positional), slowed and layered so it reads as
-- something huge exhaling across the whole valley.
function Score.unleash()
 cue("Unleashed")
 local function layer(name,gain,speed,delay,life)
  task.delay(delay or 0,function()
   local s=make(name,SoundService,gain,speed)
   if not s then return end
   if life then
    -- Long sources (the howl) fade out instead of running on for a minute at this speed.
    task.delay(life,function()
     if s.Parent then game:GetService("TweenService"):Create(s,TweenInfo.new(2.5),{Volume=0}):Play() end
     task.delay(2.6,function() if s.Parent then s:Destroy() end end)
    end)
   end
   local eq=Instance.new("EqualizerSoundEffect")
   eq.LowGain=8 eq.MidGain=-2 eq.HighGain=-14 eq.Parent=s
   local room=Instance.new("ReverbSoundEffect")
   room.DecayTime=6.5 room.Density=1 room.Diffusion=1 room.WetLevel=-2 room.DryLevel=-3 room.Parent=s
   s:Play()
  end)
 end
 layer("Growl",1.6,.38)
 layer("Rasp",1.2,.42,.35)
 layer("Growl",1.25,.31,1.1)
 layer("Boom",.9,.45,.05)
 layer("Howl",.5,.4,.6,4)
end
function Score.walkie()
 -- Several teammates can join the radio at once. Use one shared burst.
 if not cue("Walkie") then return end
 local crackle=play("RadioStatic",SoundService,.82,1,true)
 task.delay(.58,function() crackle:Destroy() end)
end
function Score.ping(part)
 cue("Ping",part and part:IsA("BasePart") and part.Position or nil)
 play("Ping",SoundService,1,1,true)
 if part and part:IsA("BasePart") then play("Click",part,.58,1.3) end
end
function Score.torch() play("Torch",SoundService,1,.95+math.random()*.1,true) end
function Score.keys() play("Keys",SoundService,1,1,true) end
local restless=false
function Score.setRestless(on) restless=on end
function Score.event(kind,pos)
 if kind=="Mimic" then return Score.mimic(pos) end
 local sound=list[kind=="Crows" and "Caw" or kind]
 if not sound then return end
 cue(kind,pos,sound.max)
 local a=at(pos,22)
 if kind=="Crows" then
  for i,t in {0,.24,.49,1.04,1.57} do
   task.delay(t,function()
    local perch=at(pos+Vector3.new(i*2,i*3,-i*3),6)
    spatial(i%2==0 and "Caw" or "Caw2",perch,(1-i*.083)*(restless and 1.43 or 1),.9+.24*math.random(),-10)
   end)
  end
 elseif kind=="Phone" then
  for i=0,3 do task.delay(i*2.6,function() play("Phone",a) end) end
 elseif kind=="Alarm" then
  local s=play("Alarm",a)
  if s then task.delay(9,function() if s.Parent then s:Stop() end end) end
 elseif kind=="Dog" then
  for i,t in {0,.55,1.4,1.9,3.1} do task.delay(t,function() play("Dog",a,1,.92+i*.03) end) end
 elseif kind=="Lamp" then
  play("Buzz",a)
  task.delay(.5,function() play("Lamp",a) end)
 elseif kind=="Howl" then
  play("Howl",a)
 end
end
function Score.hide(on)
 Score.hiding=on
 cue("Breath")
 if on then play("Rustle",SoundService,1,1,true) play("Breath",SoundService,1,.9,true)
 else play("Exhale",SoundService,1,1,true) end
end
function Score.setWeather(kind) Score.weather=kind or "Clear" end
-- All departure effects share one emitter. Removing it also cancels the
-- current echoes, including when the lobby opens early or a round resets.
local departure
function Score.climax(pos)
 if departure then
  if pos and (departure.WorldPosition-pos).Magnitude<.01 then return end
  departure:Destroy()
  departure=nil
 end
 if not pos then return end
 local origin=at(pos,105)
 origin.Name="Route 07"
 departure=origin
 local siren=spatial("Siren",origin,.15,.43,-5)
 cue("Siren",pos)
 task.spawn(function()
  local start=os.clock()
  local nextHorn=2
  while departure==origin and origin.Parent do
   local t=os.clock()-start
   if siren.Parent then
    local spin=1-math.exp(-t*.85)
    siren.PlaybackSpeed=.43+.51*spin
    siren.Volume=list.Siren.volume*(.12+.88*spin)*math.clamp((15-t)/8,0,1)
    if t>=15 then siren:Destroy() end
   end
   if t>=nextHorn then
    nextHorn+=12
    spatial("Horn",origin,1,1,-3)
    cue("Horn",pos)
    task.delay(.54,function()
     if departure==origin then spatial("Horn",origin,.23,.965,-1) end
    end)
   end
   task.wait(t<15 and .08 or .25)
  end
  if departure==origin then departure=nil end
 end)
end
local pattern={-24,-12,-23,false,-17,-11,false,-23,-24,false,-12,-11,-17,false,-23,false}
local beat,lastNote,amount,foot,stepIndex,owl,wet,hush,beatRate=0,0,0,0,0,os.clock()+40,0,0,0
local nextRasp,nextClick,nextSnarl=0,0,0
local gait={.095,.158,.097,.155}
-- Distance is very large in Quiet. A window scare unlocks the music.
function Score.update(dt,distance,hunting,scared,token,night)
 local t=os.clock()
 local k=function(rate) return 1-math.exp(-dt*rate) end
 local levelNow=scared and math.clamp((66-distance)/50,0,1) or 0
 if departure then levelNow=math.max(levelNow,.83) end
 amount+=(levelNow-amount)*k(levelNow>amount and 3.1 or .98)
 local calm=1-math.clamp(amount*3,0,1)
 local raining=Score.weather=="Rain"
 wet+=((raining and 1 or 0)-wet)*k(.6)
 if wind then level("Wind",(.9+.2*math.sin(t*.31))*calm*(1-wet*.45)*(restless and 1.38 or 1),1) end
 level("Crickets",calm*(1-wet)*(Score.weather=="FullMoon" and 1.4 or 1))
 level("Rain",wet*(Score.hiding and .7 or 1))
 level("Drone",math.clamp(amount*1.6,0,1),.96+amount*.06)
 level("Throb",math.clamp((amount-.45)*2,0,1),1)
 if amount>.034 and t>=lastNote then
  lastNote=t+(departure and .211 or .54-amount*.235)
  beat=beat%#pattern+1
  local n=pattern[beat]
  if n then tone(SoundService,n,amount*(beat%4==1 and .55 or .34)) end
  if beat%4==1 then tone(SoundService,-29,amount*.3) end
 end
 if night and token and distance<65 and token:GetAttribute("Mode")~="Glimpse" then
  if t>=nextRasp then
   nextRasp=t+4.6+math.random()*1.6
   cue("Breath",token.Position,list.Rasp.max)
   play("Rasp",token,1,hunting and 1.16 or .79)
  end
  if t>=nextClick and distance<39 then
   nextClick=t+2.2+math.random()*2.3
   play("Click",token,.8,1.39)
   task.delay(.093,function() if token.Parent then play("Click",token,.61,.89) end end)
  end
  if hunting and t>=nextSnarl then
   nextSnarl=t+2.62+math.random()*.7
   cue("Growl",token.Position,list.Growl.max)
   play("Growl",token,1.16,.85+math.random()*.18)
  end
  if (hunting or token:GetAttribute("Walk")) and t>=foot then
   stepIndex=stepIndex%4+1
   foot=t+gait[stepIndex]*(hunting and 1 or 1.81)
   local heavy=stepIndex%2==1
   cue("Footsteps",token.Position,list.Step.max)
   local step=play(heavy and "Step" or "Step2",token,heavy and 1.15 or .57,(heavy and 1 or 1.48)+math.random()*.1)
   step.RollOffMinDistance=15
  end
 end
 -- Hiding: muffle the world, heartbeat quickens as he approaches.
 hush+=((Score.hiding and 1 or 0)-hush)*k(4)
 muffle.HighGain=-38*hush muffle.MidGain=-14*hush muffle.LowGain=2*hush
 local near=math.clamp((70-distance)/60,0,1)
 if Score.hiding and beatRate>.1 then cue("Heartbeat") end
 local wantBeat=Score.hiding and (.35+.65*near) or 0
 beatRate+=(wantBeat-beatRate)*k(2)
 level("Heartbeat",beatRate,.85+.55*near)
 if night and t>owl then
  owl=t+40+math.random()*55
  local cam=workspace.CurrentCamera
  if cam and calm>.9 and not raining then
   local a=math.random()*math.pi*2
   play("Owl",at(cam.CFrame.Position+Vector3.new(math.cos(a)*90,30,math.sin(a)*90),14))
  end
 end
end
return Score
