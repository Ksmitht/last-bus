-- All Last Bus audio. Sounds come from ReplicatedStorage.Sounds (Roblox library ids + bundled fallbacks).
-- The suspense score is an original minor-second ostinato played on a re-pitched pluck over a drone.
-- Music follows the first window scare and proximity, then drives the final run.
-- every world sound is muffled while hiding. Door, relay, footfall, glass and event sounds are 3D.
local SoundService=game:GetService("SoundService")
local ContentProvider=game:GetService("ContentProvider")
local Storage=game:GetService("ReplicatedStorage")
local list=require(Storage:WaitForChild("Sounds"))
local Land=require(Storage:WaitForChild("Land"))
local mix=require(Storage:WaitForChild("CallerMix")).new()
local Score={failed={},hiding=false,weather="Clear",muted=false}
local failed=Score.failed
local function available(name)
 return list[name] and not failed[name]
end
local calling={}
local adaptive,retreatOrigin,stareOrigin
local function priority(kind,distance)
 if kind=="Stare" or kind=="Shriek" or kind=="Taken" then
  if retreatOrigin then retreatOrigin:Destroy() retreatOrigin=nil end
  if stareOrigin then stareOrigin:Destroy() stareOrigin=nil end
 end
 mix:cue(kind,distance)
 if distance<90 and adaptive and adaptive.Parent then
  game:GetService("TweenService"):Create(adaptive,TweenInfo.new(.09),{Volume=0}):Play()
  game:GetService("Debris"):AddItem(adaptive,.12)
  adaptive=nil
 end
end
local function track(item)
 calling[item]=true
 item.Destroying:Once(function() calling[item]=nil end)
 return item
end
local cues=Instance.new("BindableEvent")
local lastCue={}
function Score.onCue(callback)
 return cues.Event:Connect(callback)
end
-- Do not reveal inaudible events to players across town.
-- Score.captions (Captions.client, only while captions are on) gets every cue and sound, and judges by the sound itself.
local function cue(kind,pos,range)
 if Score.captions then Score.captions.cue(kind,pos) end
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
 g.Name=name
 g.Volume=1
 g.Parent=SoundService
 return g
end
local world,own=group("World"),group("Self")
local ambience=Instance.new("SoundGroup")
ambience.Name="Town"
ambience.Parent=world
local weather={Wind=true,Crickets=true,Rain=true,Owl=true,Hum=true,RadioStatic=true,Boom=true,
 Caw=true,Caw2=true,Crows=true,Phone=true,Alarm=true,Dog=true,Howl=true,Buzz=true,Lamp=true,Drip=true,Thunder=true}
local night=Storage:WaitForChild("Night")
-- Silent Night, or a few seconds of the director's own silence (Night.Hush = until when). Whichever ends, the other holds.
local change=0
local function quiet()
 change+=1
 local mine=change
 local silent=night:GetAttribute("RegionEvent")=="Silent Night"
 local left=(night:GetAttribute("Hush") or 0)-workspace:GetServerTimeNow()
 local hushed=left>0 and left<10
 if hushed and not silent then
  task.spawn(function()
   for i=5,0,-1 do
    ambience.Volume=math.min(ambience.Volume,i/6)
    task.wait(.06)
    if change~=mine then return end
   end
  end)
 else ambience.Volume=silent and 0 or 1 end
 -- It ends on time even if the server never says so.
 if hushed then task.delay(left+.05,quiet) end
end
quiet()
for _,key in {"RegionEvent","Hush"} do night:GetAttributeChangedSignal(key):Connect(quiet) end
-- This also ducks already ringing notes without silencing footsteps.
local suspense=Instance.new("SoundGroup")
suspense.Name="Suspense"
suspense.Parent=world
-- Catch overlapping impacts without pushing the ambient floor up.
for _,bus in {world,own} do
 local compressor=Instance.new("CompressorSoundEffect")
 compressor.Threshold=-10
 compressor.Attack=.006
 compressor.Release=.26
 compressor.Ratio=6
 compressor.Parent=bus
end
local muffle=world:FindFirstChild("Muffle") or Instance.new("EqualizerSoundEffect")
muffle.Name="Muffle"
muffle.LowGain=0
muffle.MidGain=0
muffle.HighGain=0
muffle.Parent=world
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
 if not e or (failed[name] and not e.fallback) then
  if e and Score.captions then Score.captions.missing(name,parent,e.volume*(gain or 1),e.min or 8,e.max or 58,private) end
  return nil
 end
 local s=Instance.new("Sound")
 s.Name=name
 apply(s,name,gain,speed)
 local pulse=if failed[name] then e.fpulse else nil
 s.Looped=e.loop==true or pulse~=nil
 if pulse then
  local beat=Instance.new("TremoloSoundEffect")
  beat.Frequency,beat.Depth,beat.Duty=pulse,1,.5
  beat.Parent=s
 end
 s.RollOffMode=Enum.RollOffMode.InverseTapered
 s.RollOffMinDistance=e.min or 8
 s.RollOffMaxDistance=e.max or 58
 s.SoundGroup=private and own or (weather[name] or e.room) and ambience or world
 s.Parent=parent
 if not s.Looped then
  s.Ended:Once(function() task.delay(.1,function() s:Destroy() end) end)
  -- Terrain attachments already have a short lifetime, even when playback fails.
  if not parent:IsA("Attachment") then game:GetService("Debris"):AddItem(s,40) end
 end
 if Score.captions then Score.captions.sound(s) end
 return s
end
Score.make=make
local function play(name,parent,gain,speed,private)
 local s=make(name,parent,gain,speed,private)
 if s then s:Play() end
 return s
end
Score.play=play
-- His voice, impacts and splashes borrow recordings the town also uses (Howl, Boom, Drip). Those must be heard through
-- a Silent Night or a hush; only the town itself goes quiet.
local function present(s)
 if s and s.SoundGroup==ambience then s.SoundGroup=world end
 return s
end
-- A point in space for positional one-shots.
local function at(pos,life)
 local a=Instance.new("Attachment")
 a.Name="Sound point"
 a.WorldPosition=pos
 a.Parent=workspace.Terrain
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
local function audible(pos,range)
 local cam=workspace.CurrentCamera
 return cam and (cam.CFrame.Position-pos).Magnitude<range
end
local function hit(parent,name,gain,pitch,length,range)
 if not parent.Parent then return end
 local s=make(name,parent,gain,pitch*(.94+math.random()*.12))
 if not s then return end
 present(s)
 if range then s.RollOffMaxDistance=range end
 s:Play()
 runoff(s,length)
 return s
end

-- Impact, pitch, grain, pitch, grain gain. Trim the source clips before their second transient.
local soles={
 Road={"Step2",1.68,"Rustle",1.9,.105},
 Concrete={"Step",1.48,"GlassTap2",1.37,.07},
 Wood={"DoorShut",1.8,"DoorCreak",1.33,.21},
 Tile={"GlassTap",1.67,"Step2",1.81,.13},
 Gravel={"Rustle",1.6,"Keys",.82,.2},
 Earth={"Rustle",.92,"Step",1.19,.1},
 Metal={"Breaker",1.85,"Keys",1.5,.21},
 Water={"Splash",1.05,"Wade",1.16,.33},
}
local surfaces={
 Asphalt="Road",Concrete="Concrete",Pavement="Concrete",Wood="Wood",WoodPlanks="Wood",
 Slate="Tile",Marble="Tile",Pebble="Gravel",Grass="Earth",LeafyGrass="Earth",Mud="Earth",
 Sand="Earth",Ground="Earth",Metal="Metal",DiamondPlate="Metal",CorrodedMetal="Metal",
 Foil="Metal",Water="Water",
}
function Score.surface(material,wet)
 return wet and "Water" or surfaces[material and material.Name] or "Concrete"
end
local function contact(pos,surface,gain,pitch,kind,range)
 if not audible(pos,range) then return end
 if kind then cue(kind,pos,range) end
 local bank=soles[surface]
 local point=at(pos,.8)
 point.Name=surface.." contact"
 local water=surface=="Water"
 hit(point,bank[1],gain*(water and .51 or .24),bank[2]*pitch,water and .2 or .082,range)
 task.delay(.025+math.random()*.03,function()
  hit(point,bank[3],gain*bank[5],bank[4]*pitch,water and .22 or .105,range)
 end)
 return point
end
local recentSteps,lastStep=0,0
function Score.step(pos,material,speed,side,ownFeet)
 local surface=Score.surface(material)
 local run=math.clamp((speed-12)/9,0,1)
 local range=32+run*14
 if not audible(pos,range) then return end
 -- Reduce overlapping footfalls in a group. Keep the local player's pace audible.
 local t=os.clock()
 recentSteps=recentSteps*math.exp((lastStep-t)*4)+1
 lastStep=t
 local gain=(side and .68 or .61)+.32*run
 if not ownFeet then gain/=math.sqrt(math.max(1,recentSteps*.58)) end
 local pitch=(side and 1.04 or .96)+run*.09
 local kind
 if not ownFeet then kind=surface=="Wood" and "Creak" or "Footsteps" end
 return contact(pos,surface,gain,pitch,kind,range)
end
function Score.jump(pos,material,landed)
 local surface=Score.surface(material)
 local a=contact(pos,surface,landed and 1.4 or .59,landed and .82 or 1.19,landed and "Jump" or "Scrape",48)
 if a then hit(a,landed and "Step" or "Rustle",landed and .23 or .2,1.26,.14,48) end
end
function Score.splash(pos)
 return contact(pos,"Water",1,1,"Splash",68)
end
function Score.wade(pos)
 return contact(pos,"Water",1.38,.85,"Wade",52)
end
function Score.drip(pos)
 runoff(present(play("Drip",at(pos,1),.85,.91+math.random()*.22)),.1)
end

function Score.lunge(pos)
 if not audible(pos,80) then return end
 cue("Lunge",pos,80)
 local a=at(pos,1.15)
 hit(a,"Whoosh",.97,1.22,.35,80)
 task.delay(.11,hit,a,"Rasp",.32,1.54,.34,80)
end
function Score.grab(pos)
 if not audible(pos,75) then return end
 cue("Grab",pos,75)
 local a=at(pos,1.5)
 hit(a,"Step2",.49,.75,.31,75)
 hit(a,"Rustle",.61,.8,.43,75)
 task.delay(.14,hit,a,"Growl",.41,.72,.71,75)
end
function Score.collapse(pos)
 if not audible(pos,66) then return end
 cue("Collapse",pos,66)
 local a=at(pos,1.5)
 hit(a,"Step",.54,.68,.33,66)
 hit(a,"Boom",.46,.97,.7,66)
 task.delay(.12,hit,a,"Exhale",.52,1.18,.63,45)
end
function Score.crawl(pos)
 if not audible(pos,25) then return end
 -- Bodies calls once per arm stroke. Sample under the elbow, including terrain.
 local filter=RaycastParams.new()
 filter.FilterType=Enum.RaycastFilterType.Include
 filter.FilterDescendantsInstances={workspace.Terrain,workspace:FindFirstChild("Briar Glen")}
 local floor=workspace:Raycast(pos+Vector3.yAxis,Vector3.new(0,-6,0),filter)
 local a=contact(pos,Score.surface(floor and floor.Material),.38,.69,"Crawl",25)
 if a then hit(a,"Rustle",.24,.85,.31,25) end
end
function Score.drag(pos,duration)
 cue("Drag",pos,86)
 local a=at(pos,duration)
 a.Name="Drag"
 local voice=hit(a,"Whisper",.45,.67,duration*.69,86)
 if voice then
  local eq=Instance.new("EqualizerSoundEffect")
  eq.HighGain=-22
  eq.MidGain=-5
  eq.Parent=voice
 end
 hit(a,"Rustle",.5,.54,duration*.83,66)
 local t=.07
 while t<duration-.12 do
  task.delay(t,hit,a,"DoorCreak",.34,1.65,.17,50)
  task.delay(t+.09,hit,a,"Step2",.21,1.51,.09,50)
  t+=.36+math.random()*.36
 end
 return a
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
local function recover(name)
 if not failed[name] then return end
 failed[name]=nil
 local l=loops[name]
 if l then apply(l.sound,name,l.gain,l.speed) l.sound:Play() end
end
-- Detect ids that fail to load and swap running loops to their fallback.
local function fail(name)
 if failed[name] then return end
 failed[name]=true
 local l=loops[name]
 if l then
  if list[name].fallback then
   apply(l.sound,name,l.gain,l.speed)
   l.sound:Play()
  else
   l.sound:Destroy()
   loops[name]=nil
  end
 end
end
Score.fail=fail
task.spawn(function()
 local probes,byId={}, {}
 local arrived={}
 for name,e in list do
  if e.file then continue end -- bundled with Roblox, always there
  local s=Instance.new("Sound")
  s.SoundId=source(e,false)
  table.insert(probes,s)
  byId[s.SoundId]=name
 end
 pcall(function()
  ContentProvider:PreloadAsync(probes,function(id,status)
   if not byId[id] then return end
   if status==Enum.AssetFetchStatus.Success then arrived[id]=true
   elseif status==Enum.AssetFetchStatus.Failure then fail(byId[id]) end
  end)
 end)
 task.wait(12)
 for _,s in probes do
  local name=byId[s.SoundId]
  if name and not arrived[s.SoundId] and (not s.IsLoaded or s.TimeLength<=0) then
   -- A slow connection isn't a missing recording: use the stand-in until this one turns up.
   s.Loaded:Once(function()
    if s.TimeLength>0 then recover(name) end
    s:Destroy()
   end)
   fail(name)
  else s:Destroy() end
 end
end)
local wind=loop("Wind")
loop("Crickets")
for _,name in {"Drone","Throb"} do
 local bed=loop(name)
 if bed then bed.SoundGroup=suspense end
end
loop("Rain")
loop("Heartbeat",true)
local function tone(where,semi,gain,voice)
 local s=make(voice or "Note",where,gain,2^(semi/12))
 if not s then return end
 if where==SoundService and not voice then s.SoundGroup=suspense end
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=3.3
 room.WetLevel=-5
 room.DryLevel=-2
 room.Parent=s
 s:Play()
end
Score.tone=tone
function Score.door(part,open)
 if not part or not audible(part.Position,58) then return end
 cue("Door",part.Position,list.DoorCreak.max or 58)
 hit(part,open and "DoorOpen" or "Click",.62,1.1,.33)
 task.delay(.09,hit,part,"DoorCreak",.79,.79+math.random()*.39,.72)
 task.delay(.54,hit,part,open and "Step2" or "DoorShut",open and .29 or .73,.87,.45)
 task.delay(.61,hit,part,"Click",.31,.89,.14)
end
-- First reflections in the keep are much closer than the valley returns.
local function stone(parent,name,gain,speed,range,length)
 if not parent.Parent then return end
 local s=make(name,parent,gain,speed)
 if not s then return end
 s.RollOffMinDistance=14
 s.RollOffMaxDistance=range
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=2.35
 room.WetLevel=-5
 room.DryLevel=-1
 room.Parent=s
 local echo=Instance.new("EchoSoundEffect")
 echo.Delay=.096
 echo.Feedback=.29
 echo.WetLevel=-11
 echo.Parent=s
 s:Play()
 if length then runoff(s,length) end
 return s
end
function Score.rattle(panel)
 -- World also calls this from the visual rebound. Share its suppression.
 if not cue("Rattling",panel.Position,54) then return end
 if panel:GetAttribute("Bolted") then
  stone(panel,"ValleyHeel",1.12,.68,54)
  task.delay(.043,stone,panel,"ValleyBolt",.93,1.33,54)
  task.delay(.37,stone,panel,"DoorShut",.73,.78,54,.45)
  return
 end
 for i,t in {0,.12,.29} do
  task.delay(t,hit,panel,"DoorOpen",.41,1.08+i*.15,.105,54)
  task.delay(t+.02,hit,panel,"Keys",.45,.92,.105,54)
 end
end
-- Local switch detents. Lamp pitches stay fixed so the sequence can
-- be recognised by ear. A broken circuit has a falling tritone.
local detent={Open=-5,Pick=1,Wire=4,Skill=6,Good=9,Lamp1=0,Lamp2=4,Lamp3=7,Lamp4=12}
local function privateNote(n)
 local s=play("Note",SoundService,.43,2^(n/12),true)
 runoff(s,.32)
 return s
end
function Score.miniTick(kind)
 local n=detent[kind] or 0
 local s=play("Click",SoundService,.34,1.27*2^(n/12),true)
 runoff(s,.075)
 if kind and tostring(kind):match("^Lamp") then privateNote(n) end
 return s
end
function Score.miniGood()
 task.delay(.08,privateNote,7)
 task.delay(.16,privateNote,12)
 return privateNote(0)
end
function Score.miniFail()
 task.delay(.1,privateNote,-12)
 return privateNote(-6)
end
function Score.spark(part)
 if not part or not audible(part.Position,105) then return end
 cue("Spark",part.Position,105)
 local s=hit(part,"ValleyArc",1.12,1,.98,105)
 if s then s.RollOffMinDistance=23 end
 task.delay(.04,hit,part,"Breaker",.69,.87,.4,105)
 return s
end
function Score.bolt(panel,locked)
 if not panel or not audible(panel.Position,51) then return end
 cue("Door",panel.Position,51)
 task.delay(locked and .31 or .05,hit,panel,"Click",.53,locked and .68 or 1.4,.18,51)
 return stone(panel,"ValleyBolt",.84,locked and .9 or 1.27,51)
end
function Score.search()
 if not cue("Knock") then return end
 for _,t in {0,.23,.76+math.random()*.24} do
  task.delay(t,hit,SoundService,"GlassTap2",.42,.6,.21)
 end
 task.delay(.87,hit,SoundService,"Rustle",.55,.58,.69)
end
function Score.glass(pane)
 if not pane then return end
 cue("Glass",pane.Position,list.GlassTap.max)
 for j,offset in {0,.12+math.random()*.13,.47+math.random()*.28} do
  task.delay(offset,function()
   if not pane.Parent then return end
   local tap=hit(pane,j==2 and "GlassTap2" or "GlassTap",.89,1-j*.067,.38,70)
   if tap then tap.RollOffMinDistance=19 end
   if j==3 then
    hit(pane,"Boom",.46,1.12,1.3,70)
    hit(pane,"Rasp",.27,.71,.91,70)
   end
  end)
 end
end
function Score.switch(part,power)
 if not part then return end
 local trip=not power and part.Parent and part.Parent.Name=="Relays"
 local range=power and list.Breaker.max or list.Buzz.max
 cue(power and "Power" or "Switch",part.Position,range)
 hit(part,"Click",.6,1.07,.22,range)
 task.delay(power and .19 or .39,hit,part,"Buzz",.38,trip and .62 or 1.26,.36,range)
 if trip then
  hit(SoundService,"Lamp",.38,.76,.55)
  task.delay(.31,hit,SoundService,"Boom",.41,.7,1.2)
  cue("Thud")
 elseif power then
  task.delay(.18,hit,part,"Breaker",.88,1.02,.95,range)
  task.delay(.27,hit,part,"Hum",.87,.95,2.2,range)
  task.delay(.35,hit,SoundService,"Breaker",.31,.78,.71)
  cue("Relay")
 else
  task.delay(.43,function()
   if not part.Parent then return end
   cue("Fuse",part.Position,56)
   hit(part,"Breaker",.42,1.49,.24,56)
   hit(part,"Lamp",.29,1.34,.21,56)
  end)
 end
end
function Score.ready()
 if not cue("Relay") then return end
 hit(SoundService,"Breaker",.4,1.32,.24)
 task.delay(.14,hit,SoundService,"Hum",.54,.76,.92)
 task.delay(.28,hit,SoundService,"Ping",.43,.8,.4)
end
function Score.battery()
 cue("Battery")
 hit(SoundService,"Torch",.75,.83,.3)
 task.delay(.19,hit,SoundService,"Buzz",.34,.72,.21)
 task.delay(.47,hit,SoundService,"Click",.29,.78,.16)
end
local function spatial(name,parent,gain,speed,wet)
 local s=make(name,parent,gain,speed)
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=3.7
 room.DryLevel=-1
 room.WetLevel=wet
 room.Parent=s
 s:Play()
 return s
end
-- Inside the listener's head. Bypass the muffled world mix even in a hiding spot.
function Score.whisper()
 cue("Whisper")
 if available("CallerLast") then
  track(play("CallerLast",SoundService,1,1,true))
  return
 end
 local s=make("Whisper",SoundService,1,1.2,true)
 local eq=Instance.new("EqualizerSoundEffect")
 eq.LowGain=-11
 eq.MidGain=2
 eq.HighGain=3
 eq.Parent=s
 s:Play()
 play("Exhale",SoundService,.88,1.14,true)
 task.delay(.18,function() play("Whisper",SoundService,.31,.83,true) end)
end
function Score.caught()
 cue("Captured")
 runoff(play("Boom",SoundService,.81,.75,true),1.4)
 play("Step2",SoundService,.51,.69,true)
end
-- Someone else was captured at pos, d studs away.
local nextSting=0
function Score.captured(pos,d)
 cue("Captured",pos,260)
 if os.clock()<nextSting then return end
 nextSting=os.clock()+2.2
 local s=make("Sting",at(pos,4),math.clamp(1.1-d/110,.31,.74),.74+math.random()*.25)
 if not s then return end
 s.RollOffMinDistance=30
 s.RollOffMaxDistance=260
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=4.5
 room.WetLevel=0
 room.DryLevel=-6
 room.Parent=s
 s:Play()
 runoff(s,2.2)
end
function Score.distress(pos,taken)
 if not audible(pos,210) or not cue("Scream",pos,210) then return end
 local a=at(pos,3)
 local s=hit(a,taken and "Rasp" or "Exhale",.46,taken and 1.46 or 1.29,1.35,210)
 if s then s.RollOffMinDistance=38 end
 task.delay(.18,hit,a,"Whisper",.24,.93,.85,210)
end
function Score.blackout(pos)
 cue("Blackout",pos)
 local buzz=present(play("Buzz",SoundService,1.13,1.2))
 local origin=at(pos,22)
 for j=1,5 do
  task.delay(j*.08,function()
   if buzz.Parent then
    buzz.PlaybackSpeed=1.19-j*.16
    buzz.Volume*=.78
   end
  end)
 end
 task.delay(.32,function()
  hit(SoundService,"Breaker",.86,.74,.66)
  hit(SoundService,"Boom",.8,.8,1.3)
  local howl=spatial("Howl",origin,.9,.68+math.random()*.21,-3)
  present(howl)
  howl.RollOffMinDistance=95
  howl.RollOffMaxDistance=620
  runoff(howl,3.5)
 end)
end
local lastCall
function Score.mimic(pos,help)
 help=help and available("CallerHelp")
 local name=help and "CallerHelp" or (lastCall=="Hello" and "Answer" or "Hello")
 if not audible(pos,list[name].max) then return end
 cue(help and "Help" or "Mimic",pos,list[name].max)
 priority(help and "Help" or "Mimic",(workspace.CurrentCamera.CFrame.Position-pos).Magnitude)
 local origin=track(at(pos,10))
 lastCall=name
 local pitch=help and .98 or .8+math.random()*.14
 local call=spatial(name,origin,1,pitch,-7)
 local tear=Instance.new("DistortionSoundEffect")
 tear.Level=help and .065 or .19
 tear.Parent=call
 task.delay(.12,function()
  if origin.Parent then spatial(name,origin,help and .14 or .27,pitch*.74,-2) end
 end)
 task.delay(.76,function()
  if not origin.Parent then return end
  local breath=spatial("Whisper",origin,.21,1.1,-4)
  breath.RollOffMinDistance=26
  breath.RollOffMaxDistance=100
 end)
end
function Score.glimpse(pos)
 cue("Growl",pos,152)
 local s=spatial("Rasp",at(pos,9),.43,1.37,-6)
 s.RollOffMinDistance=48
 s.RollOffMaxDistance=152
end
-- The two sides of Hunter's reveal stay private even while the world is muffled.
function Score.sensed()
 local thump=play("Boom",SoundService,.36,.86,true)
 runoff(thump,.38)
 local air=play("Whisper",SoundService,0,.79+math.random()*.1,true)
 if air then
  tweens:Create(air,TweenInfo.new(.43,Enum.EasingStyle.Sine),{Volume=.132}):Play()
  runoff(air,.76)
 end
 return thump,air
end
function Score.sense()
 local pulse=make("ValleyPulse",SoundService,.66,.94+math.random()*.08,true)
 if not pulse then return end
 local echo=Instance.new("EchoSoundEffect")
 echo.Delay=.18
 echo.Feedback=.22
 echo.WetLevel=-9
 echo.Parent=pulse
 pulse:Play()
 runoff(pulse,.97)
 return pulse
end
-- Range, envelope, throat, pitch, alternate overtones. CryAt seeds the same performance for every ear.
local cries={
 Groan={880,3.6,"Growl",.52,{"Rasp","Whisper","Exhale"}},
 Howl={665,4.3,"Howl",.84,{"Growl","Rasp","Caw2"}},
 Shriek={340,3.48,"ValleyBawl",1.06,{"Sting","ValleyChoke","Growl"}},
 Click={69,.68,"Click",1.46,{"Drip","GlassTap","Breath"}},
 Rattle={96,1.3,"Keys",.66,{"DoorCreak","Rustle","Click"}},
 Breath={42,1.95,"Breath",.76,{"Exhale","Whisper","Rasp"}},
 Taken={920,5.1,"Howl",.61,{"Whisper","Rasp","Sting"}},
 Stare={99,3.65,"ValleyChoke",.95,{"ValleyPlea","ValleyBawl","ValleyPlea"}},
}
-- Distant voices use a separate gain and pitch range from close encounters.
-- The last value sets the direct gain before the valley attenuation.
local distant={
 Plea={870,4.47,"ValleyPlea",.92,{"Whisper","ValleyWail","Exhale"},.74},
 Bawl={810,3.98,"ValleyBawl",.85,{"Rasp","ValleyChoke","Growl"},.72},
 Groan={880,3.8,"Growl",.51,{"Rasp","ValleyWail","Exhale"},.82},
 Howl={830,4.1,"Howl",.78,{"ValleyWail","Rasp","Growl"},.78},
 Wail={800,3.8,"ValleyWail",.97,{"Howl","Whisper","Rasp"},.71},
 Whisper={730,2.95,"Whisper",.89,{"Breath","Exhale","Rustle"},.59},
 Snap={690,.92,"ValleySnap",1,{"Rustle","DoorCreak","Step2"},.95},
 Knock={760,2.9,"ValleyKnock",.91,{"DoorCreak","Rustle","Step"},.92},
 Chitter={700,1.23,"Click",1.32,{"Drip","Keys","GlassTap2"},.87},
 Scream={850,2.17,"ValleyScream",.91,{"Rasp","Caw2","ValleyWail"},.76},
}
local quietUntil=0
function Score.silenceCries()
 for a in calling do a:Destroy() end
 table.clear(calling)
 quietUntil=0
 adaptive=nil
 retreatOrigin,stareOrigin=nil,nil
 lastCall=nil
 mix:reset()
 suspense.Volume=1
end
local function reflection(pos,eye,exclude)
 local wall,path
 for _,v in Land.outline do
  if exclude and (v-exclude).Magnitude<230 then continue end
  local length=(pos-v).Magnitude+(v-eye).Magnitude
  if not path or length<path then wall,path=v,length end
 end
 return wall+Vector3.yAxis*22,path
end
local function valleyVoice(parent,name,gain,pitch,length,range,far,copy)
 local s=make(name,parent,gain,pitch)
 if not s then return end
 present(s)
 s.RollOffMode=Enum.RollOffMode.LinearSquare
 s.RollOffMinDistance=math.min(35,range*.29)
 s.RollOffMaxDistance=range
 local eq=Instance.new("EqualizerSoundEffect")
 eq.HighGain=-3-21*far
 eq.MidGain=-5*far
 eq.Parent=s
 local room=Instance.new("ReverbSoundEffect")
 room.DecayTime=1.25+far*4.6
 room.DryLevel=-2-4*far
 room.WetLevel=-13+12*far
 room.Parent=s
 if not copy then
  local echo=Instance.new("EchoSoundEffect")
  echo.Delay=.17+far*.23
  echo.Feedback=.18+far*.24
  echo.WetLevel=-15+8*far
  echo.Parent=s
 end
 s:Play()
 runoff(s,length)
 return s
end
-- Sound has no negative playback. Crossfade short grains in reverse order from the tail.
local function backwards(a,sample,range,pitch)
 if not a.Parent or not sample or sample.TimeLength<.4 then return end
 local endTime=sample.TimeLength*.89
 for i=0,4 do
  task.delay(i*.071,function()
   if not a.Parent then return end
   local s=make(sample.Name,a,0,pitch)
   if not s then return end
   present(s)
   s.RollOffMode=Enum.RollOffMode.LinearSquare
   s.RollOffMaxDistance=range
   s.TimePosition=endTime*(1-i*.105)
   s:Play()
   tweens:Create(s,TweenInfo.new(.045),{Volume=.025+i*.009}):Play()
   runoff(s,.064)
  end)
 end
end
local recordings={
 Howl="CallerHollow", Click="CallerJaw", Breath="CallerDoor",
 Stare="CallerEyes", Shriek="CallerRun",
}
-- Check only at vocal onset. A solid wall takes out the high end, leaving
-- the direction intact even if the player is on the other side of a house.
local function obstruction(pos)
 local cam=workspace.CurrentCamera
 if not cam then return 0 end
 local delta=pos-cam.CFrame.Position
 if delta.Magnitude<3 then return 0 end
 local cast=RaycastParams.new()
 cast.RespectCanCollide=true
 cast.FilterDescendantsInstances={cam,game.Players.LocalPlayer.Character}
 return workspace:Raycast(cam.CFrame.Position,delta.Unit*(delta.Magnitude-1),cast) and .39 or 0
end
local function perform(kind,pos,stamp,bank,ambient)
 if not bank or not audible(pos,bank[1]) then return end
 local eye=workspace.CurrentCamera.CFrame.Position
 local distance=(pos-eye).Magnitude
 local far=math.clamp(distance/math.min(bank[1],490),0,1)
 if ambient then far=.36+.64*far end
 local rng=Random.new(math.floor(stamp*1000)%2147483647)
 local pitch=bank[4]*(ambient and rng:NextNumber(.91,1.09) or rng:NextNumber(.81,1.16))
 local length=bank[2]*rng:NextNumber(.83,1.1)
 local harmony=bank[5][rng:NextInteger(1,3)]
 local arrive=math.max(0,stamp+distance/410-workspace:GetServerTimeNow())
 local direct=track(at(pos,arrive+length+2.7))
 direct.Name=(ambient and "Far cry " or "Cry ")..kind
 if not ambient then quietUntil=os.clock()+arrive+length+.55 end
 task.delay(arrive,function()
  if not direct.Parent or not audible(pos,bank[1]) then return end
  if not ambient then priority(kind,distance) end
  if kind=="Stare" then stareOrigin=direct end
  cue(ambient and kind=="Whisper" and "A whisper in the distance" or kind,pos,bank[1])
  -- Ambient calls keep their own vocabulary. Only a real sighting can
  -- produce the two jaw clicks or the Night Caller's signature howl.
  local recording=not ambient and recordings[kind]
  if recording and available(recording) then
   local speed=rng:NextNumber(.975,1.025)
   local shade=math.min(1,far+obstruction(pos))
   valleyVoice(direct,recording,1,speed,bank[2]/speed,bank[1],shade,kind~="Howl")
   return
  end
  local sample=bank[3]
  if kind=="Shriek" then
   if rng:NextInteger(1,2)==1 then sample="ValleyPlea" end
   valleyVoice(direct,"ValleyChoke",.34,pitch*1.08,length,bank[1],far,true)
  elseif kind=="Stare" then
   valleyVoice(direct,"Breath",.38,.61,length,bank[1],far,true)
  end
  local voice=valleyVoice(direct,sample,bank[6] or .71,pitch,length,bank[1],far,false)
  task.delay(rng:NextNumber(.06,.28),function()
   if direct.Parent then valleyVoice(direct,harmony,ambient and .2 or .28,rng:NextNumber(.55,1.22),length*.76,bank[1],far,true) end
  end)
  if kind=="Knock" or kind=="Chitter" or kind=="Stare" then
   local knock=kind=="Knock"
   local stare=kind=="Stare"
   local repeats=knock and rng:NextInteger(1,3) or stare and 4 or rng:NextInteger(5,9)
   local delay=0
   for i=1,repeats do
    delay+=knock and rng:NextNumber(.67,.93) or stare and (i%2==1 and .69 or .14) or rng:NextNumber(.069,.124)
    local tap=knock and bank[3] or stare and i%2==0 and "Drip" or "Click"
    local speed=(stare and .86 or pitch)*rng:NextNumber(.88,1.13)
    local gain=knock and .83 or stare and .43 or .49
    task.delay(delay,function()
     if direct.Parent then valleyVoice(direct,tap,gain,speed,knock and .48 or .15,bank[1],far,true) end
    end)
   end
  elseif kind=="Click" or kind=="Rattle" then
   for i=1,rng:NextInteger(2,4) do
    task.delay(.108*i,hit,direct,bank[3],.38/i,pitch/(1+i*.18),.09,bank[1])
   end
  elseif kind~="Snap" then
   task.delay(length*.42,backwards,direct,voice,bank[1],pitch*.88)
  end
  local wall
  for i=1,2 do
   local origin,path=reflection(pos,eye,wall)
   wall=origin
   local waitFor=.14*i+(path-distance)/460
   task.delay(waitFor,function()
    if not direct.Parent then return end
    local a=Instance.new("Attachment")
    a.Name="Valley return"
    a.Parent=direct
    a.WorldPosition=origin
    local gain=(i==1 and .21 or .125)*(1-distance/bank[1])^2
    valleyVoice(a,sample,gain,pitch*(1-.065*i),length*.81,1050,.76+.24*far,true)
   end)
  end
 end)
 return direct
end
function Score.cry(kind,pos,stamp)
 return perform(kind,pos,stamp,cries[kind],false)
end
function Score.farCry(kind,pos,stamp)
 return perform(kind,pos,stamp,distant[kind],true)
end
-- The leash comes off: one deep groan heard everywhere at once (not positional), slowed and layered so it reads as
-- something huge exhaling across the whole valley.
function Score.unleash()
 cue("Unleashed")
 local function layer(name,gain,speed,delay,life)
  task.delay(delay or 0,function()
   local s=present(make(name,SoundService,gain,speed))
   if not s then return end
   if life then
    -- Long sources (the howl) fade out instead of running on for a minute at this speed.
    task.delay(life,function()
     if s.Parent then game:GetService("TweenService"):Create(s,TweenInfo.new(2.5),{Volume=0}):Play() end
     task.delay(2.6,function() if s.Parent then s:Destroy() end end)
    end)
   end
   local eq=Instance.new("EqualizerSoundEffect")
   eq.LowGain=8
   eq.MidGain=-2
   eq.HighGain=-14
   eq.Parent=s
   local room=Instance.new("ReverbSoundEffect")
   room.DecayTime=6.5
   room.Density=1
   room.Diffusion=1
   room.WetLevel=-2
   room.DryLevel=-3
   room.Parent=s
   s:Play()
  end)
 end
 -- The synced Groan supplies the directional voice over this diffuse low end.
 layer("Growl",.57,.33+math.random()*.09)
 layer("Rasp",.33,.42,.35,2)
 layer("Boom",.51,.45,.05,1.6)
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
function Score.keys()
 cue("Key")
 play("Keys",SoundService,.82,.9+math.random()*.18,true)
 task.delay(.22,hit,SoundService,"Click",.27,1.38,.17)
end
local restless=false
function Score.setRestless(on) restless=on end
local function retreat(pos)
 if not audible(pos,69) then return end
 local delta=pos-workspace.CurrentCamera.CFrame.Position
 local away=Vector3.new(delta.X,0,delta.Z)
 away=away.Magnitude>.1 and away.Unit or Vector3.zAxis
 priority("Retreat",delta.Magnitude)
 if retreatOrigin then retreatOrigin:Destroy() end
 local origin=track(at(pos,4.2))
 retreatOrigin=origin
 cue("Retreat",pos,69)
 -- Footfalls lead away from his ambush. The jaw always stays at the
 -- true hiding spot, giving attentive survivors a chance to react.
 for i,t in {0,.32,.69,1.12,1.6} do
  task.delay(t,function()
   if not origin.Parent then return end
   local foot=Instance.new("Attachment")
   foot.Parent=origin
   foot.WorldPosition=pos+away*(i-1)*4.5
   local step=hit(foot,i%2==1 and "Step" or "Step2",.96-.14*i,1,.36,69)
   if step then step.RollOffMinDistance=16 end
  end)
 end
 task.delay(2.65,function()
   if origin.Parent then Score.cry("Click",pos,workspace:GetServerTimeNow()) end
 end)
end
function Score.event(kind,pos)
 if kind=="Retreat" then return retreat(pos) end
 if kind=="Scratch" then
  if not audible(pos,70) then return end
  priority("Scratch",(workspace.CurrentCamera.CFrame.Position-pos).Magnitude)
  local pane=track(at(pos,5))
  -- The initial knuckle taps come from the existing window signal.
  task.delay(.82,function()
   if not pane.Parent or not audible(pos,70) then return end
   cue("Scratch",pos,70)
   if available("CallerScratch") then
    valleyVoice(pane,"CallerScratch",1,1.13,2.24,70,.12,true)
   else
    hit(pane,"DoorCreak",.65,1.6,1.8,70)
   end
  end)
  return
 end
 if kind=="Mimic" or kind=="Help" then
  Score.mimic(pos,kind=="Help")
  return
 end
 if kind=="Scatter" then kind="Crows" end
 if weather[kind] and ambience.Volume==0 then return end
 local sound=list[kind=="Crows" and "Caw" or kind]
 if not sound then return end
 cue(kind,pos,sound.max)
 local a=track(at(pos,22))
 if kind=="Crows" then
  for i,t in {0,.24,.49,1.04,1.57} do
   task.delay(t,function()
    if not a.Parent then return end
    local perch=track(at(pos+Vector3.new(i*2,i*3,-i*3),6))
    spatial(i%2==0 and "Caw" or "Caw2",perch,(1-i*.083)*(restless and 1.43 or 1),.9+.24*math.random(),-10)
   end)
  end
 elseif kind=="Phone" then
  for i=0,3 do task.delay(i*2.6,function() if a.Parent then play("Phone",a) end end) end
 elseif kind=="Alarm" then
  -- It has to last as long as the car's lights flash (ValleyCars.Length), also when the recording isn't there.
  local s=play("Alarm",a)
  task.delay(2,function()
   if not s.Parent or s.IsLoaded or failed.Alarm then return end
   fail("Alarm")
   s:Destroy()
   s=play("Alarm",a)
  end)
  task.delay(9,function() s:Destroy() end)
 elseif kind=="Dog" then
  for i,t in {0,.55,1.4,1.9,3.1} do task.delay(t,function() if a.Parent then play("Dog",a,1,.92+i*.03) end end) end
 elseif kind=="Lamp" then
  play("Buzz",a)
  task.delay(.5,function() if a.Parent then play("Lamp",a) end end)
 elseif kind=="Howl" then
  play("Howl",a)
 end
end
function Score.hide(on)
 Score.hiding=on
 cue("Breath")
 if on then
  play("Rustle",SoundService,1,1,true)
  play("Breath",SoundService,1,.9,true)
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
 hit(origin,"Boom",.47,.64,1.9,760)
 task.delay(.36,hit,origin,"AirBrake",.55,.69,1.69,480)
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
local gait={.095,.158,.097,.155}
-- Distance is very large in Quiet. A window scare unlocks the music.
function Score.update(dt,distance,hunting,scared,token,night)
 local t=os.clock()
 mix:update(dt,distance,hunting,scared,token,night)
 suspense.Volume=mix.music
 local k=function(rate) return 1-math.exp(-dt*rate) end
 local levelNow=scared and math.clamp((66-distance)/50,0,1) or 0
 if departure then levelNow=math.max(levelNow,.83) end
 amount+=(levelNow-amount)*k(levelNow>amount and 3.1 or .98)
 local calm=1-math.clamp(amount*3,0,1)
 Score.roomGain=calm*mix.crickets
 local raining=Score.weather=="Rain"
 wet+=((raining and 1 or 0)-wet)*k(.6)
 if wind then level("Wind",(.9+.2*math.sin(t*.31))*calm*(1-wet*.45)*(restless and 1.38 or 1),1) end
 level("Crickets",mix.crickets*calm*(1-wet)*(Score.weather=="FullMoon" and 1.4 or 1))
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
 local gain,speed=mix:takeBreath()
 if gain and token and night and t>=quietUntil then
  local patrol=token:GetAttribute("Mode")=="Patrol"
  local voice=available("CallerDoor") and "CallerDoor" or "Breath"
  local radius=patrol and 87 or 42
  local s
  if patrol then
   s=stone(token,voice,gain,speed,radius,2)
  else
   s=valleyVoice(token,voice,gain,speed,2,radius,obstruction(token.Position),true)
  end
  if s then adaptive=track(s) cue("Breath",token.Position,radius) end
 end
 if night and token and distance<87 and token:GetAttribute("Mode")=="Patrol" then
  if t>=foot and token:GetAttribute("Walk") then
   stepIndex=stepIndex%4+1
   foot=t+.53+gait[stepIndex]
   cue("Footsteps",token.Position,87)
   stone(token,"ValleyHeel",stepIndex%2==1 and .97 or .81,.78+math.random()*.2,87)
  end
 elseif night and token and distance<65 and token:GetAttribute("Mode")~="Glimpse" then
  -- Only the gait tracks him continuously. Voice stays at the synced point of origin.
  if (hunting or token:GetAttribute("Walk")) and t>=foot then
   stepIndex=stepIndex%4+1
   foot=t+gait[stepIndex]*(hunting and 1 or 1.81)
   local heavy=stepIndex%2==1
   cue("Footsteps",token.Position,list.Step.max)
   local gain=(heavy and .84 or .43)*(t<quietUntil and .69 or 1)
   local step=play(heavy and "Step" or "Step2",token,gain,(heavy and 1 or 1.48)+math.random()*.1)
   step.RollOffMinDistance=15
  end
 end
 -- Hiding: muffle the world, heartbeat quickens as he approaches.
 hush+=((Score.hiding and 1 or 0)-hush)*k(4)
 muffle.HighGain=-38*hush
 muffle.MidGain=-14*hush
 muffle.LowGain=2*hush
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
