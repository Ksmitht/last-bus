-- Weather visuals around the camera (rain streaks) and town-event sounds. Weather is rolled by Weather.server.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Land=require(Storage:WaitForChild("Land"))
local tags=game:GetService("CollectionService")
local Score=require(Storage:WaitForChild("Score"))
local Config=require(Storage:WaitForChild("Config"))
local lowCharge=Config.Battery.Max*.2
local function charged()
 return (me:GetAttribute("Battery") or Config.Battery.Max)>lowCharge
end
local above=charged()
me:GetAttributeChangedSignal("Battery"):Connect(function()
 local full=charged()
 if above and not full and me:GetAttribute("Status")=="Playing" then Score.battery() end
 above=full
end)
night:WaitForChild("Signal").OnClientEvent:Connect(function(kind)
 if kind=="Search" then Score.search() end
end)
-- A streamed-in bolted door can rebound even when the animation client
-- is disabled. Score shares one cue with the door's visual callback.
task.spawn(function()
 local doors=workspace:WaitForChild("Briar Glen"):WaitForChild("Doors")
 local function watch(p)
  if p.Name~="Panel" or not p:IsA("BasePart") or not p:GetAttribute("Room") then return end
  p:GetAttributeChangedSignal("RattleAt"):Connect(function()
   local at=p:GetAttribute("RattleAt")
   if p:GetAttribute("Bolted") and typeof(at)=="number" and workspace:GetServerTimeNow()-at<1 then
    Score.rattle(p)
   end
  end)
 end
 doors.DescendantAdded:Connect(watch)
 for _,p in doors:GetDescendants() do watch(p) end
end)
local function hearPlayer(p)
 if p==me then return end
 p:GetAttributeChangedSignal("Status"):Connect(function()
  local status=p:GetAttribute("Status")
  if status~="Taken" and status~="Down" then return end
  local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if root then Score.distress(root.Position,status=="Taken") end
 end)
end
Players.PlayerAdded:Connect(hearPlayer)
for _,p in Players:GetPlayers() do hearPlayer(p) end
local playerGui=me:WaitForChild("PlayerGui")
local token,watch,lastCry,lastFarCry
local function follow(nextToken)
 if token==nextToken then return end
 if watch then
  watch:Disconnect()
  watch=nil
 end
 token=nextToken
 if not token then return end
 local function changed()
  if nextToken.Parent and nextToken:GetAttribute("Mode")=="Glimpse" then Score.glimpse(nextToken.Position) end
 end
 watch=nextToken:GetAttributeChangedSignal("Mode"):Connect(changed)
 changed()
end
me:GetAttributeChangedSignal("Walkie"):Connect(function()
 if me:GetAttribute("Walkie") then Score.walkie() end
end)
local function toast(s,t)
 local gui=playerGui:FindFirstChild("LastBus")
 local e=gui and gui:FindFirstChild("Toast")
 if e then e:Fire(s,t) end
end
local cloud=Instance.new("Part")
cloud.Name="Rain cloud"
cloud.Anchored=true
cloud.CanCollide=false
cloud.CanQuery=false
cloud.CanTouch=false
cloud.CastShadow=false
cloud.Transparency=1
cloud.Size=Vector3.new(70,1,70)
local rain=Instance.new("ParticleEmitter")
rain.Name="Rain"
rain.Texture="rbxasset://textures/particles/sparkles_main.dds"
rain.Color=ColorSequence.new(Color3.fromRGB(170,190,215))
rain.LightEmission=.15
rain.LightInfluence=.6
rain.Transparency=NumberSequence.new(.45)
rain.Size=NumberSequence.new(.09)
rain.Squash=NumberSequence.new(-2.6)
rain.Orientation=Enum.ParticleOrientation.VelocityParallel
rain.EmissionDirection=Enum.NormalId.Bottom
rain.Speed=NumberRange.new(70,85)
rain.Lifetime=NumberRange.new(.55,.75)
rain.Acceleration=Vector3.new(2,-20,0)
rain.SpreadAngle=Vector2.new(3,3)
rain.Rate=0
rain.Enabled=false
rain.Parent=cloud
cloud.Parent=workspace
-- Ground fog drifts through the street in low banks, independent of the camera.
local bank=cloud:Clone()
bank:ClearAllChildren()
bank.Name="Valley vapour"
bank.Size=Vector3.new(98,2,98)
bank.Parent=workspace
local veil=Instance.new("ParticleEmitter")
veil.Texture="rbxasset://textures/particles/smoke_main.dds"
veil.Name="Mist"
veil.Color=ColorSequence.new(Color3.fromRGB(101,124,138))
veil.LightInfluence=.49
veil.Transparency=NumberSequence.new({
 NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.36,.84),NumberSequenceKeypoint.new(1,1),
})
veil.EmissionDirection=Enum.NormalId.Right
veil.Speed=NumberRange.new(3,6)
veil.SpreadAngle=Vector2.new(4,10)
veil.Lifetime=NumberRange.new(4,6)
veil.Size=NumberSequence.new(19,36)
veil.Squash=NumberSequence.new(1.8)
veil.Rate=0
veil.Parent=bank
-- Fixed reed-bed mist and rainwater outlets stay in world space. A
-- camera bank alone would move uphill with the viewer and miss the river.
local hollows={}
for _,course in {Land.river,Land.creek} do
 for j,pos in course.points do
  if j%4~=0 or math.abs(pos.Z)>330 then continue end
  local strip=bank:Clone()
  strip.Name="River mist"
  strip.Size=Vector3.new(12,.4,25)
  strip.CFrame=CFrame.new(pos+Vector3.new(0,1.45,0))
  strip.Mist.Size=NumberSequence.new(13,32)
  strip.Mist.Lifetime=NumberRange.new(6,10)
  strip.Mist.Speed=NumberRange.new(.8,1.55)
  strip.Mist.Squash=NumberSequence.new(2.6)
  strip.Mist.Transparency=NumberSequence.new({
   NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.29,.71),
   NumberSequenceKeypoint.new(.72,.86),NumberSequenceKeypoint.new(1,1),
  })
  strip.Parent=workspace
  table.insert(hollows,strip)
 end
end
local outlets={}
local function attach(p)
 if outlets[p] or not p:IsA("BasePart") then return end
 local drops=rain:Clone()
 drops.Name="Runoff"
 drops.Rate=0
 drops.Enabled=true
 drops.Speed=NumberRange.new(1,2)
 drops.Acceleration=Vector3.new(0,-44,0)
 drops.Lifetime=NumberRange.new(.19,.27)
 drops.Size=NumberSequence.new(.085)
 drops.Squash=NumberSequence.new(-1.55)
 drops.Parent=p
 outlets[p]=drops
end
tags:GetInstanceAddedSignal("Outlet"):Connect(attach)
tags:GetInstanceRemovedSignal("Outlet"):Connect(function(p)
 if outlets[p] then
  outlets[p]:Destroy()
  outlets[p]=nil
 end
end)
for _,p in tags:GetTagged("Outlet") do attach(p) end
local nextDrip=0
local drizzle=Random.new()
local filter=RaycastParams.new()
filter.FilterType=Enum.RaycastFilterType.Include
local town

-- A loose flock lifts from the nearest roof or trees at the source of the cry.
local function scatter(pos)
 local cam=workspace.CurrentCamera
 if not cam or (cam.CFrame.Position-pos).Magnitude>105 then return end
 local roof=workspace:Raycast(pos+Vector3.new(0,42,0),Vector3.new(0,-42,0),filter)
 local start=roof and roof.Position+Vector3.new(0,2,0) or pos+Vector3.new(0,4,0)
 local flock=Instance.new("Model")
 flock.Name="Flock"
 local function feather(size)
  local p=Instance.new("Part")
  p.Size=size
  p.Shape=Enum.PartType.Ball
  p.Anchored=true
  p.CanCollide=false
  p.CanTouch=false
  p.CanQuery=false
  p.CastShadow=false
  p.Color=Color3.fromRGB(8,13,17)
  p.Material=Enum.Material.Fabric
  p.Parent=flock
  return p
 end
 local birds={}
 local rng=Random.new()
 for i=1,(me:GetAttribute("LowQuality") and 3 or 7) do
  local a=rng:NextNumber(0,math.pi*2)
  local velocity=Vector3.new(math.cos(a)*17,rng:NextNumber(6,13),math.sin(a)*17)
  birds[i]={from=start+velocity*rng:NextNumber(.05,.31),v=velocity,
   speed=rng:NextNumber(22,32),body=feather(Vector3.new(.48,.51,1.56)),
   left=feather(Vector3.new(1.41,.12,.54)),right=feather(Vector3.new(1.41,.12,.54))}
 end
 local t,elapsed=0,0
 local connection
 connection=Run.Heartbeat:Connect(function(dt)
  t+=dt
  elapsed+=dt
  if t>3.6 then
   connection:Disconnect()
   flock:Destroy()
   return
  end
  if elapsed<1/30 then return end
  elapsed=0
  for i,b in birds do
   local age=math.max(0,t-i*.061)
   local centre=b.from+b.v*age+Vector3.new(0,4*(1-math.exp(-age*3)),0)
   local frame=CFrame.lookAt(centre,centre+b.v)
   local flap=.91*math.sin(age*b.speed+i)
   b.body.CFrame=frame
   b.left.CFrame=frame*CFrame.Angles(0,0,-flap)*CFrame.new(-.7,0,0)
   b.right.CFrame=frame*CFrame.Angles(0,0,flap)*CFrame.new(.7,0,0)
   local fade=math.clamp((t-2.5)/1.1,0,1)
   b.body.Transparency=fade
   b.left.Transparency=fade
   b.right.Transparency=fade
  end
  if not flock.Parent then flock.Parent=workspace end
 end)
end
local near={Crows="Crows burst out of the trees.",Phone="A phone is ringing in a house nearby…",Alarm="A car alarm wails down the street.",Dog="A dog is barking somewhere close.",Lamp="A porch light just died.",Howl="Something howls beyond the town."}
task.spawn(function()
 local remote=night:WaitForChild("TownEvent",60)
 if not remote then return end
 remote.OnClientEvent:Connect(function(kind,pos)
  if typeof(pos)~="Vector3" or me:GetAttribute("InDepot") or night:GetAttribute("Phase")~="Night" then return end
  -- The sound sits in the car the server chose, and ValleyCars flashes its lights. While that car hasn't streamed in,
  -- the position itself is right.
  if kind=="Alarm" then
   local cars=script.Parent:FindFirstChild("ValleyCars")
   local body=cars and require(cars).near(pos)
   if body then pos=body.Position end
  end
  Score.event(kind,pos)
  if kind=="Crows" or kind=="Scatter" then scatter(pos) end
  local cam=workspace.CurrentCamera
  if cam and near[kind] and (cam.CFrame.Position-pos).Magnitude<110 and night:GetAttribute("Phase")=="Night" then toast(near[kind],3.5) end
  local gui=playerGui:FindFirstChild("LastBus")
  if gui then gui:SetAttribute("LastTownEvent",kind) end
 end)
end)
local elapsed=0
local wasPlaying=false
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.14 then return end
 elapsed=0
 local cam=workspace.CurrentCamera
 if not cam then return end
 if not town or not town.Parent then
  town=workspace:FindFirstChild("Briar Glen")
  filter.FilterDescendantsInstances=town and {town} or {}
 end
 local marks=town and town:FindFirstChild("Marks")
 follow(workspace:FindFirstChild("Presence") or (marks and marks:FindFirstChild("Presence")))
 local stop=marks and marks:FindFirstChild("BusStop")
 local playing=not me:GetAttribute("InDepot") and night:GetAttribute("Phase")=="Night"
 -- Keeper writes the time before the kind. Read both together after replication,
 -- including repeated cries of the same kind. Ignore stale cues on late joins.
 local stamp=token and token:GetAttribute("CryAt")
 if playing and stamp and stamp~=lastCry and token:GetAttribute("Cry") then
  lastCry=stamp
  if workspace:GetServerTimeNow()-stamp<2 then Score.cry(token:GetAttribute("Cry"),token:GetAttribute("CryPos") or token.Position,stamp) end
 end
 local farAt=token and token:GetAttribute("FarCryAt")
 if playing and typeof(farAt)=="number" and farAt~=lastFarCry then
  local kind=token:GetAttribute("FarCry")
  local pos=token:GetAttribute("FarCryPos")
  if kind and typeof(pos)=="Vector3" then
   lastFarCry=farAt
   if workspace:GetServerTimeNow()-farAt<2 then Score.farCry(kind,pos,farAt) end
  end
 end
 if not playing and wasPlaying then
  Score.silenceCries()
  lastCry,lastFarCry=nil,nil
 end
 wasPlaying=playing
 local hunter=playing and night:GetAttribute("Mode")=="Hunter" and me:GetAttribute("Role")=="Keeper"
 local density=hunter and .19 or 1
 Score.climax(playing and night:GetAttribute("Climax") and stop and stop.Position or nil)
 Score.setRestless(playing and night:GetAttribute("Modifier")=="Restless")
 local low=me:GetAttribute("LowQuality")
 local p=cam.CFrame.Position
 local wet=night:GetAttribute("Weather")=="Rain"
 local outside=not workspace:Raycast(p,Vector3.new(0,40,0),filter)
 if not outside and rain.Enabled then rain:Clear() end
 rain.Enabled=wet and outside
 rain.Rate=rain.Enabled and (low and 126 or 455) or 0
 cloud.CFrame=CFrame.new(p.X,p.Y+26,p.Z)
 for _,strip in hollows do
  local active=(strip.Position-p).Magnitude<120
  strip.Mist.Rate=active and (low and .48 or 2.3)*density or 0
 end
 for pipe,drops in outlets do
  local dist=(pipe.Position-p).Magnitude
  drops.Rate=dist<48 and (wet and 19 or 1.3) or 0
  if dist<18 and outside and os.clock()>nextDrip then
   Score.drip(pipe.Position)
   nextDrip=os.clock()+drizzle:NextNumber(1.8,4.6)
  end
 end
 bank.CFrame=CFrame.new(p.X-9,math.max(1.6,Land.height(p.X,p.Z)+1.15),p.Z)
 veil.Rate=outside and (low and 1.5 or 5.5)*(night:GetAttribute("Weather")=="Fog" and 1.55 or 1)*density or 0
end)
