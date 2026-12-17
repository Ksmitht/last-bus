-- Town events: every 40-70 s of night something happens near a random playing survivor (a phone ringing in a house, a
-- car alarm, a dog, a porch light snapping off, a distant howl, crows, or a "mimic" voice calling from the fog).
-- Clients play the 3D sound via Night.TownEvent. Lure events set Night.LurePos/LureTime and the Night Caller drifts there.
-- Mimic: a voice ("over here…", "help me…") from a walkable spot 30-60 studs away that the player can't see.
-- Crows: also burst out wherever he begins a watch (a tell), without a lure.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local town=workspace:WaitForChild("Briar Glen")
local remote=night:FindFirstChild("TownEvent") or Instance.new("RemoteEvent")
remote.Name="TownEvent" remote.Parent=night
local now=function() return workspace:GetServerTimeNow() end
local rng=Random.new()
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={town,workspace.Terrain} -- hills hide a calling voice too
rays.IgnoreWater=true
rays.RespectCanCollide=true
-- Snapped lamps: the server only toggles Light.Enabled (Graphics draws the dead bulb); restored after the night.
local snapped={}
local function restore()
 for light,old in snapped do
  if light.Parent then
   light.Enabled=old.enabled
   light.Parent:SetAttribute("Snapped",nil)
  end
 end
 table.clear(snapped)
end
local skip={Cabinets=true,Relays=true,["Last Bus"]=true,Lobby=true}
local function candidates(pos,lo,hi)
 local out={}
 for _,o in town:GetDescendants() do
  if o:IsA("PointLight") and o.Enabled and not snapped[o] and o.Parent:IsA("BasePart") and o.Parent.Name~="Mast beacon" then
   local top=o.Parent
   local ok=true
   for name in skip do
    local f=town:FindFirstChild(name)
    if f and top:IsDescendantOf(f) then ok=false break end
   end
   local d=(top.Position-pos).Magnitude
   if ok and d>=lo and d<=hi then table.insert(out,o) end
  end
 end
 return out
end
-- Valley survey (optional) so event spots sit on the hillside or riverbank instead of a flat Y.
local Land=nil
do
 local m=Storage:FindFirstChild("Land")
 local ok,v=pcall(function() return m and require(m) end)
 if ok and type(v)=="table" then Land=v end
end
-- Ground height + 3 at (x, z): a floor ray (terrain or town), starting above the slope.
local function floorAt(x,z,y)
 local top=(y or 3)+6
 if Land and Land.height and workspace:GetAttribute("TerrainReady")==true then
  local ok,h=pcall(Land.height,x,z)
  if ok and type(h)=="number" then top=math.max(top,h+6) end
 end
 local hit=workspace:Raycast(Vector3.new(x,top,z),Vector3.new(0,-80,0),rays)
 return Vector3.new(x,hit and hit.Position.Y+3 or (y or 3),z)
end
local function around(pos,lo,hi)
 local a=rng:NextNumber(0,math.pi*2)
 local r=rng:NextNumber(lo,hi)
 return floorAt(pos.X+math.cos(a)*r,pos.Z+math.sin(a)*r,pos.Y)
end
local function nearestDoor(pos)
 local doors=town:FindFirstChild("Doors")
 local best,bd=nil,math.huge
 if not doors then return nil end
 for _,d in doors:GetChildren() do
  local panel=d:FindFirstChild("Panel")
  if panel and panel:IsA("BasePart") then
   local dist=(panel.Position-pos).Magnitude
   if dist>22 and dist<bd then best,bd=panel,dist end
  end
 end
 return best and bd<110 and best or nil
end
-- Where a mimic voice calls from: a street point 30-60 studs out, preferably hidden from the player by a building.
local function hiddenCall(origin)
 local nav=town:FindFirstChild("Nav")
 local hidden,open={}, {}
 for _,p in nav and nav:GetChildren() or {} do
  -- Never call from mid-river: he can't route to a spot under water, so the lure would go nowhere.
  if not p:IsA("BasePart") or p:GetAttribute("Ford") then continue end
  local d=((p.Position-origin)*Vector3.new(1,0,1)).Magnitude
  if d<30 or d>60 then continue end
  local spot=floorAt(p.Position.X,p.Position.Z,p.Position.Y)
  local eye=origin+Vector3.new(0,1.4,0)
  if workspace:Raycast(eye,spot+Vector3.new(0,1.2,0)-eye,rays) then table.insert(hidden,spot) else table.insert(open,spot) end
 end
 local pool=#hidden>0 and hidden or open
 if #pool>0 then return pool[rng:NextInteger(1,#pool)] end
 return around(origin,30,60)
end
local lureKinds={Phone=true,Alarm=true,Dog=true,Lamp=true,Howl=true,Mimic=true}
-- The rotation: Mimic counts double; Two Voices doubles it again, Restless adds crows, Nightmare one more mimic.
local function rotation()
 local list={"Phone","Alarm","Dog","Lamp","Howl","Mimic","Mimic","Crows","Dog","Lamp"}
 local modifier=night:GetAttribute("Modifier")
 if modifier=="TwoVoices" then table.insert(list,"Mimic") table.insert(list,"Mimic") end
 if modifier=="Restless" then table.insert(list,"Crows") table.insert(list,"Crows") end
 if night:GetAttribute("Difficulty")=="Nightmare" then table.insert(list,"Mimic") end
 return list
end
local trigger
-- Two Voices: a second voice answers the first from another hidden spot.
local function answer(origin,first)
 task.delay(1.2,function()
  if night:GetAttribute("Phase")~="Night" then return end
  local pos
  for _=1,6 do
   pos=hiddenCall(origin)
   if (pos-first).Magnitude>=18 then break end
  end
  night:SetAttribute("SecondVoice",now())
  remote:FireAllClients("Mimic",pos)
 end)
end
function trigger(kind)
 local list={}
 for _,p in Players:GetPlayers() do
  local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if p:GetAttribute("Status")=="Playing" and r and p:GetAttribute("Role")~="Keeper" then table.insert(list,r.Position) end
 end
 if #list==0 then return nil end
 local origin=list[rng:NextInteger(1,#list)]
 if not kind then
  local pool=rotation()
  kind=pool[rng:NextInteger(1,#pool)]
 end
 local pos
 if kind=="Phone" then
  local panel=nearestDoor(origin)
  pos=panel and panel.Position-panel.CFrame.LookVector*6 or around(origin,30,60)
 elseif kind=="Lamp" then
  local lights=candidates(origin,18,95)
  if #lights==0 then kind="Mimic" pos=hiddenCall(origin)
  else
   local light=lights[rng:NextInteger(1,#lights)]
   local p=light.Parent
   snapped[light]={enabled=light.Enabled}
   pos=p.Position
   task.delay(.55,function()
    if snapped[light] then light.Enabled=false p:SetAttribute("Snapped",true) end
   end)
  end
 elseif kind=="Mimic" then pos=hiddenCall(origin)
 elseif kind=="Crows" then pos=around(origin,20,60)+Vector3.new(0,9,0)
 elseif kind=="Alarm" then pos=around(origin,35,70)
 elseif kind=="Howl" then pos=around(origin,110,160)
 else pos=around(origin,40,85) end
 if lureKinds[kind] then
  night:SetAttribute("LurePos",pos)
  night:SetAttribute("LureTime",now())
 end
 night:SetAttribute("LastEvent",kind)
 remote:FireAllClients(kind,pos)
 if kind=="Mimic" and night:GetAttribute("Modifier")=="TwoVoices" then answer(origin,pos) end
 return kind,pos
end
-- Tests may set Night attr EventTest = kind to fire one immediately.
night:GetAttributeChangedSignal("EventTest"):Connect(function()
 local k=night:GetAttribute("EventTest")
 if typeof(k)=="string" and k~="" then
  night:SetAttribute("EventTest","")
  trigger(k)
 end
end)
-- The tell: crows scatter from wherever he starts watching someone (about a third of the time).
task.spawn(function()
 -- The token lives in the Persistent Marks model (older places: loose in Workspace).
 local token
 for _=1,300 do
  local marks=town:FindFirstChild("Marks")
  token=(marks and marks:FindFirstChild("Presence")) or workspace:FindFirstChild("Presence")
  if token then break end
  task.wait(.2)
 end
 if not token then return end
 local last=0
 token:GetAttributeChangedSignal("Mode"):Connect(function()
  if token:GetAttribute("Mode")~="Watch" or night:GetAttribute("Phase")~="Night" or night:GetAttribute("Mode")=="Hunter" then return end
  if (token:GetAttribute("Act") or "")~="" then return end -- a grab or drag, not a watch
  if now()-last<20 or rng:NextNumber()>.35 then return end
  last=now()
  local pos=token.Position+Vector3.new(0,9,0)
  night:SetAttribute("LastTell",now())
  remote:FireAllClients("Crows",pos)
 end)
end)
local function gap()
 local scale=(night:GetAttribute("Modifier")=="Restless" and .7 or 1)*(night:GetAttribute("Difficulty")=="Nightmare" and .8 or 1)
 return rng:NextNumber(Config.EventGapMin or 40,Config.EventGapMax or 70)*scale
end
local nextAt=math.huge
night:GetAttributeChangedSignal("Phase"):Connect(function()
 if night:GetAttribute("Phase")=="Night" then nextAt=now()+gap()
 else nextAt=math.huge restore() end
end)
if night:GetAttribute("Phase")=="Night" then nextAt=now()+gap() end
while true do
 task.wait(1)
 if night:GetAttribute("Phase")=="Night" and now()>=nextAt then
  nextAt=now()+gap()
  if Config.TownEvents~=false then pcall(trigger) end
 end
end
