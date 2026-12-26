-- Small things that move and hum in the valley by themselves. All of it is local dressing: nobody can touch it, nothing
-- here makes noise he can hear, and it only runs for players who are out in the town at night.
--   ValleyPower       storefront signs, vending machines, fridges and hidden writing follow the district's lamps
--   ValleyTelevision  static, and now and then something else
--   ValleyCars        failing headlights, hazard lights and car alarms
--   ValleyWind        curtains, newspapers and your teammates' breath
--   ValleyStorm       lightning, and who it shows
-- Each part returns {rate, update(dt), rest(), stats}. rest() puts the map back as it was built.
-- The folder's attributes report what is on (tests read them). Setting its Strike (true) or Footage (Hall, Stop, House)
-- attribute on a client plays that one now.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local town=workspace:WaitForChild("Briar Glen")
local V=Vector3.new
local folder=Instance.new("Folder")
folder.Name="Valley life"
folder.Parent=workspace

local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={town,workspace.Terrain}
rays.IgnoreWater=true
rays.RespectCanCollide=true
local roofs=RaycastParams.new()
roofs.FilterType=Enum.RaycastFilterType.Include
roofs.FilterDescendantsInstances={town}

local env={folder=folder,town=town,night=night,me=me,rays=rays,rng=Random.new(),
 eye=Vector3.zero,look=V(0,0,-1),live=false,low=false,gentle=false,outside=false,wet=false}
-- An invisible anchor for a light or a sound.
function env.point(name,frame)
 local p=Instance.new("Part")
 p.Name=name
 p.Size=V(.1,.1,.1)
 p.Transparency=1
 p.Anchored=true
 p.CanCollide=false
 p.CanTouch=false
 p.CanQuery=false
 p.CastShadow=false
 p.CFrame=frame
 p.Parent=folder
 return p
end
-- Nothing overhead.
function env.open(pos) return workspace:Raycast(pos,V(0,45,0),roofs)==nil end
-- The surface below (x, y+9, z), or nil.
function env.ground(x,z,y) return workspace:Raycast(V(x,y+9,z),V(0,-34,0),rays) end
-- Score's bundled stand-ins are mostly single hits and must not loop. These sources use the engine's own wind recording
-- instead, which is made to loop: slowed, dulled and pulsing it is a motor, sped up and thinned it is a hiss.
local BEDS={
 Hum={speed=.42,volume=.6,low=6,mid=-6,high=-30,pulse=14},
 RadioStatic={speed=2.2,volume=.3,low=-22,mid=0,high=6},
}
local silent={} -- recordings that never arrived here, whether or not Score has noticed yet
-- A quiet looped source. nil if the recording didn't load and there is nothing that can stand in for it.
function env.loop(name,pos,gain,speed,reach)
 local bed=BEDS[name]
 if Score.failed[name] and not bed then return nil end
 local spot=env.point(name.." source",CFrame.new(pos))
 local a=Instance.new("Attachment")
 a.Parent=spot
 local s=Score.make(name,a,gain,speed)
 if not s then
  spot:Destroy()
  return nil
 end
 local full,level=s.Volume,0
 s.Volume=0
 s.Looped=true
 s.RollOffMinDistance=3
 s.RollOffMaxDistance=reach
 local born,swapped=os.clock(),false
 local function standIn()
  swapped=true
  s.SoundId="rbxasset://sounds/action_falling.ogg"
  s.PlaybackSpeed=bed.speed*speed
  full=bed.volume*gain
  s.Volume=full*level
  local tone=Instance.new("EqualizerSoundEffect")
  tone.LowGain,tone.MidGain,tone.HighGain=bed.low,bed.mid,bed.high
  tone.Parent=s
  if bed.pulse then
   local pulse=Instance.new("TremoloSoundEffect")
   pulse.Frequency,pulse.Depth=bed.pulse,.45
   pulse.Parent=s
  end
  s:Play()
 end
 if bed and (Score.failed[name] or silent[name]) then standIn() else s:Play() end
 local loop={}
 function loop.stop() spot:Destroy() end
 -- Moves toward the wanted level (0-1). False once it has faded out completely.
 function loop.fade(want,dt)
  if not swapped then
   if bed and not s.IsLoaded and os.clock()-born>5 then silent[name]=true end
   if bed and (Score.failed[name] or silent[name]) then standIn()
   elseif Score.failed[name] then want,level=0,0 end
  end
  level+=math.clamp(want-level,-dt*1.6,dt*1.1)
  s.Volume=full*level
  return want>0 or level>0
 end
 return loop
end
-- The HUD shows a caption only to players who asked for them. The same line at most every gap seconds.
local said={}
function env.caption(text,pos,gap)
 local t=os.clock()
 if said[text] and t-said[text]<gap then return end
 said[text]=t
 Stagecraft.caption(text,pos)
end

local function sample()
 local cam=workspace.CurrentCamera
 if not cam then return end
 env.eye=cam.CFrame.Position
 env.look=cam.CFrame.LookVector
 env.live=night:GetAttribute("Phase")=="Night" and not me:GetAttribute("InDepot")
 env.low=Stagecraft.simple()
 env.gentle=Stagecraft.gentle()
 env.wet=night:GetAttribute("Weather")=="Rain"
 env.outside=env.live and env.open(env.eye)
end
local acts={}
local function attempt(act,f,...)
 local ok,err=pcall(f,...)
 if ok then return end
 acts[act]=nil
 warn("Last Bus valley life ("..act.name.."): "..tostring(err))
 pcall(act.rest)
end
for _,name in {"ValleyPower","ValleyTelevision","ValleyCars","ValleyWind","ValleyStorm"} do
 task.spawn(function()
  local act=require(script.Parent:WaitForChild(name)).start(env)
  act.name,act.held=name,0
  acts[act]=true
 end)
end
local nextSample,nextReport=0,0
Run.Heartbeat:Connect(function(dt)
 local t=os.clock()
 if t>=nextSample then
  nextSample=t+.1
  sample()
 end
 for act in acts do
  if not env.live then
   if act.awake then
    act.awake=false
    attempt(act,act.rest)
   end
   continue
  end
  act.awake=true
  act.held+=dt
  if act.held<act.rate then continue end
  local held=math.min(act.held,.25)
  act.held=0
  attempt(act,act.update,held)
 end
 if t>=nextReport then
  nextReport=t+.25
  folder:SetAttribute("Live",env.live)
  for act in acts do
   for name,value in act.stats do folder:SetAttribute(name,value) end
  end
 end
end)
