-- Server owns the roster, lobby, doors and locks, hiding, pickups, noise, rescue windows, power grid, Hunter mode and clock.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Tween = game:GetService("TweenService")
local Physics = game:GetService("PhysicsService")
local Run = game:GetService("RunService")
local Keeper = require(script.Parent.Keeper)
local Config = require(Storage:WaitForChild("Config"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
-- Valley survey (Astra): river depth for wading. Optional, so older places without it still run.
local Land = nil
do
 local m=Storage:FindFirstChild("Land")
 local ok,v=pcall(function() return m and require(m) end)
 if ok and type(v)=="table" then Land=v end
end
-- Studio-only test hook: filled when workspace attribute LastBusTest is set before the session starts.
local hook = Run:IsStudio() and workspace:GetAttribute("LastBusTest") and require(script.Parent:WaitForChild("Hook")) or nil
local night = Storage.Night
local signal = night.Signal
local town = workspace["Briar Glen"]
local board = town["Last Bus"].Board
local now = function() return workspace:GetServerTimeNow() end
local function group(name) return town:FindFirstChild(name) or Instance.new("Folder") end
local hides, batteries, keys, walkies = group("Hides"), group("Batteries"), group("Keys"), group("Walkies")
local circuits = {"Market","Juniper","Willow"}
local crew, waiting, doors, grid = {}, {}, {}, {}
local active, generation, escapeCount, keeperPlayer = false, 0, 0, nil
local handlers={}
local function listen(prompt,f)
 handlers[prompt]=f
 prompt.Triggered:Connect(f)
end
local function fireAll(...)
 signal:FireAllClients(...)
 if hook then table.insert(hook.log,{...}) end
end
local function send(text) fireAll("News",text) end
local function phase(name, seconds)
 night:SetAttribute("Ends",now()+seconds)
 night:SetAttribute("Phase",name)
end
Players.CharacterAutoLoads = false
for k,v in {Mode="Classic",NextMode="Classic",ReadyCount=0,Winner="",Difficulty="Normal",NextDifficulty="Normal",Modifier="",
 Climax=false,ClimaxEnd=0,IntroEnd=0,Tripped=0} do night:SetAttribute(k,v) end
Physics:RegisterCollisionGroup("Travelers")
Physics:CollisionGroupSetCollidable("Travelers","Travelers",false)
local function reset(p)
 for k,v in {Ready=false,Vote="",DiffVote="",Hiding=false,Noise=0,LightOn=false,Battery=Config.Battery.Max,Keys="",Walkie=false,Role="Survivor",Revealed=false,BlackoutAt=0,CallAt=0,Wading=false} do
  p:SetAttribute(k,v)
 end
end
local spawnLobby
local function joined(p)
 if table.find(waiting,p) then return end
 table.insert(waiting,p)
 p:SetAttribute("Status","Waiting")
 reset(p)
 local stats = Instance.new("Folder")
 stats.Name = "leaderstats"
 local escapes = Instance.new("IntValue")
 escapes.Name = "Escapes"
 escapes.Parent = stats
 stats.Parent = p
 task.spawn(Progress.load,p)
 if night:GetAttribute("Phase")=="Lobby" then task.spawn(spawnLobby,p) end
end
Players.PlayerAdded:Connect(joined)
Players.PlayerRemoving:Connect(function(p)
 local e=crew[p]
 if active and e and (e.status=="Playing" or e.status=="Down") then
  Analytics.finish(p,"QuitMidRound",{District=night:GetAttribute("Power") or 0})
 end
 crew[p]=nil
 local i=table.find(waiting,p)
 if i then table.remove(waiting,i) end
end)
local function playRoot(p)
 local entry=crew[p]
 if active and entry and entry.status=="Playing" and entry.hum and entry.hum.Health>0 and entry.root.Parent then return entry.root end
end
-- Sight and floor rays: the town plus the terrain (hills hide things), through water (the riverbed is the floor).
local blockers=RaycastParams.new()
blockers.FilterType=Enum.RaycastFilterType.Include
blockers.FilterDescendantsInstances={town,workspace.Terrain}
blockers.RespectCanCollide=true
blockers.IgnoreWater=true
-- Prompt reach checks only care about walls (a relay base sunk into a slope must still be usable).
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town}
walls.RespectCanCollide=true
local function clear(a,b,target,params)
 local hit=workspace:Raycast(a,b-a,params or blockers)
 return not hit or hit.Instance==target or (target and hit.Instance:IsDescendantOf(target))
end
-- Survivors only: the Night Caller player and hidden players never use prompts.
local function canUse(p,part)
 local r=playRoot(p)
 local e=crew[p]
 return r and not e.hiding and e.role~="Keeper" and (r.Position-part.Position).Magnitude<=part.Use.MaxActivationDistance+1.8
  and clear(r.Position,part.Position,part,walls)
end
local function noise(p,amount)
 local e=crew[p]
 if not e then return end
 e.noise=math.min(1,math.max(e.noise+amount*.5,amount))
 p:SetAttribute("Noise",math.floor(e.noise*100+.5)/100)
end
-- Hide (or show) a character on the server: hidden players and the Hunter-mode Night Caller.
local function cloak(e,on)
 if not e.char then return end
 if on then
  e.shown=e.shown or {}
  for _,o in e.char:GetDescendants() do
   if (o:IsA("BasePart") or o:IsA("Decal")) and not e.shown[o] then
    e.shown[o]=o.Transparency
    o.Transparency=1
   end
  end
 elseif e.shown then
  for o,t in e.shown do if o.Parent then o.Transparency=t end end
  e.shown=nil
 end
end
local function keysOf(p)
 local e=crew[p]
 local list={}
 for id in e.keys do table.insert(list,id) end
 table.sort(list)
 p:SetAttribute("Keys",table.concat(list,","))
end
-- Doors and locks -------------------------------------------------------------------------------------------
local unlocked={}
local function label(d)
 local use=d.panel.Use
 if d.lockId and not unlocked[d.lockId] then
  use.ActionText="Locked"
  use.ObjectText="Needs "..d.lockId.." key"
 else
  use.ActionText=d.open and "Close" or "Open"
  use.ObjectText=d.site
 end
end
local function setDoor(d,open,reset)
 if not reset and (d.open==open or now()<d.lock) then return end
 d.lock=now()+.69
 d.open=open
 d.panel.CanCollide=false
 label(d)
 d.panel:SetAttribute("Open",open)
 if d.animation then d.animation:Cancel() end
 local goal=open and -math.pi/2 or 0
 if reset then
  d.angle.Value=goal
  d.panel.CanCollide=true
  d.lock=0
  return
 end
 fireAll("Door",d.panel,open)
 d.animation=Tween:Create(d.angle,TweenInfo.new(.58,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{Value=goal})
 d.animation:Play()
 if not open then
  task.delay(.6,function()
   if d.open then return end
   for p,e in crew do
    if (playRoot(p) or e.status=="Down") and e.root and (e.root.Position-d.closed.Position).Magnitude<3.9 then
     d.lock=0
     setDoor(d,true)
     return
    end
   end
   d.panel.CanCollide=true
  end)
 end
end
local function lockAll(on)
 table.clear(unlocked)
 for _,d in doors do
  if d.lockId then
   d.panel:SetAttribute("Locked",on)
   if d.modifier then d.modifier.PassThrough=not on end
   if not on then unlocked[d.lockId]=true end
  end
  label(d)
 end
end
local function unlock(id)
 unlocked[id]=true
 for _,d in doors do
  if d.lockId==id then
   d.panel:SetAttribute("Locked",false)
   if d.modifier then d.modifier.PassThrough=true end
   label(d)
  end
 end
end
for _,model in town.Doors:GetChildren() do
 local panel=model.Panel
 local d={panel=panel,closed=panel.CFrame,angle=Instance.new("NumberValue"),lock=0,open=false,site=panel.Use.ObjectText,
  lockId=panel:GetAttribute("Lock"),modifier=panel:FindFirstChildOfClass("PathfindingModifier")}
 table.insert(doors,d)
 d.angle.Changed:Connect(function(a)
  model:PivotTo(d.closed*CFrame.new(-3,0,0)*CFrame.Angles(0,a,0)*CFrame.new(3,0,0))
 end)
 listen(panel.Use,function(p)
  if not canUse(p,panel) then return end
  if d.lockId and not unlocked[d.lockId] then
   if not crew[p].keys[d.lockId] then
    signal:FireClient(p,"News","Locked  •  Find the "..d.lockId.." key")
    return
   end
   unlock(d.lockId)
   send(p.DisplayName.." unlocked the "..d.lockId.." door")
  end
  noise(p,.45)
  setDoor(d,not d.open)
 end)
end
-- The Night Caller pushes through unlocked doors only.
local function passDoor(pos)
 for _,d in doors do
  if not d.open and (not d.lockId or unlocked[d.lockId]) and (d.closed.Position-pos).Magnitude<6.4 then setDoor(d,true) end
 end
end
-- Power grid -----------------------------------------------------------------------------------------------
local warm=Color3.fromRGB(255,178,88)
local green=Color3.fromRGB(104,255,204)
local function indicator(p,status)
 p:SetAttribute("Mode",status)
 p.Use.Enabled=status=="Ready"
 local light=p.Beacon
 light.Glow.Enabled=status~="Off"
 light.Color=status=="Ready" and warm or status=="Done" and green or Color3.fromRGB(57,70,77)
 light.Glow.Color=light.Color
end
-- District lighting: every fixture tagged "Lamp" with Circuit=i stays dark until relay i is switched on. Lamps without a
-- circuit (depot, bus) keep their built state. Relay "Mast beacon"s are status lights: lit all night, red until powered.
-- The server only toggles Light.Enabled (clients flicker Brightness locally); a Blackout darkens lamps for a few seconds.
local Collection=game:GetService("CollectionService")
local powered,dark,builtOn={}, {}, {}
local red=Color3.fromRGB(226,65,45)
local lampList={}
for _,lamp in Collection:GetTagged("Lamp") do
 if lamp:IsA("BasePart") and lamp:IsDescendantOf(town) then
  table.insert(lampList,lamp)
  local on=false
  for _,o in lamp:GetDescendants() do if o:IsA("Light") and o.Enabled then on=true end end
  builtOn[lamp]=on
 end
end
local function wantLamp(lamp)
 if now()<(dark[lamp] or 0) then return false end
 if lamp.Name=="Mast beacon" then return true end
 local i=lamp:GetAttribute("Circuit")
 if lamp:GetAttribute("Snapped") then return false end
 if i then return powered[i]==true end
 return builtOn[lamp]
end
local function applyLamp(lamp)
 local on=wantLamp(lamp)
 for _,o in lamp:GetDescendants() do
  if o:IsA("Light") and o.Enabled~=on then o.Enabled=on end
 end
end
local function illuminate(i,on)
 powered[i]=on
 for _,lamp in lampList do
  if lamp:GetAttribute("Circuit")~=i then continue end
  if lamp.Name=="Mast beacon" then
   lamp.Color=on and green or red
   for _,o in lamp:GetDescendants() do if o:IsA("Light") then o.Color=lamp.Color end end
  end
  applyLamp(lamp)
 end
 night:SetAttribute("Lit"..i,on)
end
-- Repairs per district scale with the survivor count (Hunter mode: fewer survivors, fewer boxes).
local function resetGrid(count,hunter)
 board.Use.Enabled=false
 night:SetAttribute("Bus",false)
 night:SetAttribute("Arrival",0)
 night:SetAttribute("Power",0)
 night:SetAttribute("Tripped",0)
 night:SetAttribute("Need",if hunter then math.clamp(1+math.ceil(count/3),2,5) else math.clamp(2+math.floor(count/3),2,6))
 for i,name in circuits do
  night:SetAttribute(name,0)
  local pool={}
  for _,p in town.Cabinets:GetChildren() do
   if p:GetAttribute("Circuit")==i then
    indicator(p,"Off")
    table.insert(pool,p)
   end
  end
  for _=1,night:GetAttribute("Need") do
   indicator(table.remove(pool,math.random(#pool)),"Ready")
  end
  grid[i]=town.Relays[name]
  indicator(grid[i],"Off")
  illuminate(i,false)
 end
end
for _,p in town.Cabinets:GetChildren() do
 listen(p.Use,function(player)
  if not canUse(player,p) or p:GetAttribute("Mode")~="Ready" then return end
  indicator(p,"Done")
  noise(player,.5)
  local i=p:GetAttribute("Circuit")
  local key=circuits[i]
  local done=night:GetAttribute(key)+1
  night:SetAttribute(key,done)
  fireAll("Click",p)
  Analytics.stepAll(2)
  if done==night:GetAttribute("Need") then
   indicator(grid[i],"Ready")
   send(key.." relay ready  •  Switch it on outside")
  else
   send(player.DisplayName.." repaired "..p.Name)
  end
 end)
end
-- Climax: the third relay starts the final run. The bus arrives within 32 s and leaves when ClimaxEnd passes;
-- the AI stops stalking and hunts (Hunter mode: the Night Caller player gets +10% speed instead).
local ai -- the Night Caller AI (Keeper), created below
local climaxed=false
local function climax()
 if climaxed then return end
 climaxed=true
 local t=now()
 local ends=t+Config.Climax
 night:SetAttribute("ClimaxEnd",ends)
 night:SetAttribute("Ends",ends)
 night:SetAttribute("Arrival",t+math.min(32,math.max(0,Config.Climax-15)))
 night:SetAttribute("Climax",true)
 send(string.format("All districts lit  •  The bus leaves in %d:%02d  •  South stop",Config.Climax//60,Config.Climax%60))
 Analytics.stepAll(5)
 if not keeperPlayer and ai.crew then ai:climax() end
end
-- Faulty grid modifier: once per night, a powered district trips off and its relay must be switched again.
local tripAt,tripped=nil,false
local function trip(i)
 if tripped or night:GetAttribute("Power")>=3 then return false end
 if not i then
  local list={}
  for k=1,3 do if powered[k] then table.insert(list,k) end end
  if #list==0 then return false end
  i=list[math.random(#list)]
 end
 if not powered[i] then return false end
 tripped=true
 illuminate(i,false)
 indicator(grid[i],"Ready")
 night:SetAttribute("Power",night:GetAttribute("Power")-1)
 night:SetAttribute("Tripped",i)
 fireAll("Trip",grid[i])
 send(circuits[i].." tripped  •  Switch its relay back on")
 return true
end
for _,p in town.Relays:GetChildren() do
 listen(p.Use,function(player)
  if not canUse(player,p) or p:GetAttribute("Mode")~="Ready" then return end
  local i=p:GetAttribute("Circuit")
  indicator(p,"Done")
  noise(player,.7)
  illuminate(i,true)
  local n=night:GetAttribute("Power")+1
  night:SetAttribute("Power",n)
  fireAll("Power",p)
  Analytics.relay(player,n,p.Name)
  Analytics.stepAll(math.min(n+2,5))
  if not tripAt and night:GetAttribute("Modifier")=="FaultyGrid" then tripAt=now()+40+math.random()*35 end
  if n==3 then climax()
  else send(p.Name.." is back online") end
 end)
end
-- Pickups: batteries, keys and walkies reappear every round ------------------------------------------------
local function available(part,on)
 part.Transparency=on and (part:GetAttribute("Shown") or 0) or 1
 part.Use.Enabled=on
 part:SetAttribute("Taken",not on)
 for _,o in part:GetDescendants() do
  if o:IsA("Light") then o.Enabled=on end
 end
end
for _,part in batteries:GetChildren() do
 part:SetAttribute("Shown",part.Transparency)
 listen(part.Use,function(p)
  if not canUse(p,part) or part:GetAttribute("Taken") then return end
  local e=crew[p]
  e.battery=math.min(Config.Battery.Max,e.battery+Config.Battery.Pickup)
  p:SetAttribute("Battery",math.floor(e.battery*10)/10)
  available(part,false)
  noise(p,.15)
 end)
end
local keySpots={}
local spotFolder=town:FindFirstChild("KeySpots")
for _,part in keys:GetChildren() do
 part:SetAttribute("Shown",part.Transparency)
 keySpots[part]={part.CFrame}
 if spotFolder then
  for _,s in spotFolder:GetChildren() do
   if s:GetAttribute("KeyId")==part:GetAttribute("KeyId") then table.insert(keySpots[part],s.CFrame) end
  end
 end
 listen(part.Use,function(p)
  if not canUse(p,part) or part:GetAttribute("Taken") then return end
  crew[p].keys[part:GetAttribute("KeyId")]=true
  keysOf(p)
  available(part,false)
  noise(p,.15)
  signal:FireClient(p,"News","Picked up the "..part:GetAttribute("KeyId").." key")
 end)
end
local function placeKeys()
 for part,spots in keySpots do
  part.CFrame=spots[math.random(#spots)]
  available(part,true)
 end
end
for _,part in walkies:GetChildren() do
 part:SetAttribute("Shown",part.Transparency)
 listen(part.Use,function(p)
  if not canUse(p,part) or part:GetAttribute("Taken") then return end
  p:SetAttribute("Walkie",true)
  available(part,false)
  signal:FireClient(p,"News","Walkie-talkie  •  Your voice carries to every walkie")
 end)
end
-- share: fraction of battery pickups placed this night (Nightmare and Dead Batteries place fewer).
local function resetPickups(share)
 for _,part in walkies:GetChildren() do available(part,true) end
 local list=batteries:GetChildren()
 for i=#list,2,-1 do local j=math.random(i) list[i],list[j]=list[j],list[i] end
 local keep=math.clamp(math.round(#list*(share or 1)),math.min(#list,1),#list)
 for i,part in list do available(part,i<=keep) end
 night:SetAttribute("Batteries",keep)
 placeKeys()
end
-- Hiding ---------------------------------------------------------------------------------------------------
-- Hide memory for the Night Caller: how often each spot was used tonight, and where its last occupant stood.
local hideUse={}
local function unhide(p)
 local e=crew[p]
 if not e or not e.hiding then return end
 local spot=e.hiding
 e.hiding=nil
 e.drag=nil
 spot:SetAttribute("Occupant",nil)
 spot.Use.Enabled=true
 if e.role~="Keeper" then cloak(e,false) end
 if e.root and e.root.Parent and e.status=="Playing" then
  e.char:PivotTo(e.hideFrom)
  e.root.Anchored=false
 end
 p:SetAttribute("Hiding",false)
 signal:FireClient(p,"Unhide")
end
local function hide(p,spot)
 local e=crew[p]
 if not canUse(p,spot) or spot:GetAttribute("Occupant") then return end
 local r=e.root
 e.hiding=spot
 e.hideFrom=r.CFrame
 e.running=false
 -- Only a Night Caller already closing in on this player sees where they went.
 local token=ai.token
 local seen=ai.state=="Hunt" and ai.target==p and (token.Position-r.Position).Magnitude<24 and clear(token.Position,r.Position)
 e.drag=seen and now()+3.5 or nil
 local used=hideUse[spot] or {n=0}
 used.n+=1
 used.from=r.CFrame
 used.last=now()
 hideUse[spot]=used
 spot:SetAttribute("Occupant",p.UserId)
 spot.Use.Enabled=false
 r.Anchored=true
 e.char:PivotTo(spot.CFrame)
 cloak(e,true)
 p:SetAttribute("Hiding",true)
 signal:FireClient(p,"Hide",spot)
end
for _,spot in hides:GetChildren() do
 listen(spot.Use,function(p) hide(p,spot) end)
end
-- What the AI Night Caller perceives: a root, plus where to drag from if he watched them hide.
local function sense(p)
 local r=playRoot(p)
 local e=crew[p]
 if not r or e.role=="Keeper" then return nil end
 if e.hiding then
  if e.drag and now()<e.drag then return r,e.hideFrom.Position end
  return nil
 end
 return r
end
-- Status, capture and rescue --------------------------------------------------------------------------------
local function status(p,mode)
 local e=crew[p]
 if not e then return end
 if e.hiding and mode~="Playing" then
  e.hiding:SetAttribute("Occupant",nil)
  e.hiding.Use.Enabled=true
  e.hiding=nil
  p:SetAttribute("Hiding",false)
 end
 e.status=mode
 p:SetAttribute("Status",mode)
 e.running=false
 if mode=="Out" or mode=="Escaped" then
  p:SetAttribute("LightOn",false)
  -- Keys of a lost player go back where they were found, so locked rooms stay reachable.
  for id in e.keys do
   if not unlocked[id] then
    for part in keySpots do if part:GetAttribute("KeyId")==id then available(part,true) end end
   end
  end
  table.clear(e.keys)
  keysOf(p)
  if e.char then e.char:Destroy() end
 end
end
listen(board.Use,function(player)
 if not board.Use.Enabled or not canUse(player,board) then return end
 local e=crew[player]
 status(player,"Escaped")
 escapeCount+=1
 Analytics.step(player,6)
 Analytics.finish(player,"Boarded",{District=night:GetAttribute("Power") or 0,Climax=climaxed})
 Progress.add(player,"TotalEscapes")
 if not e.used and ai.counts and not ai.counts[player] then Progress.badge(player,"NeverSeen") end
 send(player.DisplayName.." boarded Route 07")
end)
local function stand(p)
 local e=crew[p]
 if not active or not e or e.status~="Down" then return end
 if e.rescue then e.rescue:Destroy() e.rescue=nil end
 e.root.Anchored=false
 e.hum.Sit=false
 e.safe=now()+12
 e.energy=100
 status(p,"Playing")
 send(p.DisplayName.." is back on their feet")
end
local function catch(p)
 if not playRoot(p) then return end
 local e=crew[p]
 if now()<e.safe or e.role=="Keeper" then return end
 if e.hiding then unhide(p) end
 local position=e.root.Position
 signal:FireClient(p,"Caught")
 fireAll("Captured",p,position)
 Analytics.event(p,"Caught",night:GetAttribute("Power") or 0,{District=night:GetAttribute("Power") or 0,Second=e.used})
 if e.used then
  status(p,"Out")
  Analytics.finish(p,"Out",{District=night:GetAttribute("Power") or 0})
  send(p.DisplayName.." disappeared into the mist")
  return
 end
 e.used=true
 status(p,"Down")
 e.hum.WalkSpeed=0
 e.hum.Sit=true
 e.root.Anchored=true
 local help=Instance.new("ProximityPrompt")
 help.Name="Rescue"
 help.ObjectText=p.DisplayName
 help.ActionText="Help up"
 help.MaxActivationDistance=9
 help.HoldDuration=2
 help.RequiresLineOfSight=false
 help.Parent=e.root
 e.rescue=help
 e.untilTime=now()+(night:GetAttribute("Roster")==1 and 5 or 35)
 p:SetAttribute("Deadline",e.untilTime)
 listen(help,function(other)
  local r=playRoot(other)
  local o=crew[other]
  if crew[p]==e and r and not o.hiding and o.role~="Keeper" and (r.Position-e.root.Position).Magnitude<10 and clear(r.Position,e.root.Position) then
   stand(p)
   Progress.add(other,"TotalRescues")
  end
 end)
 send(p.DisplayName.." needs help")
end
ai=Keeper.new(town,night,sense,catch,passDoor,clear)
ai.hideUse=hideUse
-- Hunter mode: the Night Caller player strikes and calls a Blackout ----------------------------------------
local function strike(p)
 local e=crew[p]
 local r=playRoot(p)
 if not r or e.role~="Keeper" or now()<(e.strikeAt or 0) then return end
 e.strikeAt=now()+1.5
 local best,dist=nil,5.5
 for o,f in crew do
  local s=playRoot(o)
  if s and f.role~="Keeper" and not f.hiding then
   local v=s.Position-r.Position
   local d=v.Magnitude
   if d<=dist and math.abs(v.Y)<4.5 and (d<1.5 or r.CFrame.LookVector:Dot(v.Unit)>.35) and clear(r.Position,s.Position) then best,dist=o,d end
  end
 end
 if best then catch(best) end
end
local function blackout(p)
 local r=playRoot(p)
 if not r or crew[p].role~="Keeper" or now()<(p:GetAttribute("BlackoutAt") or 0) then return end
 p:SetAttribute("BlackoutAt",now()+(night:GetAttribute("BlackoutCooldown") or Config.BlackoutCooldown))
 fireAll("Blackout",r.Position)
 local round=generation
 local spots={}
 for o,f in crew do
  local s=playRoot(o)
  if f.role~="Keeper" and f.status=="Playing" then
   o:SetAttribute("Revealed",true)
   if s then table.insert(spots,s.Position) end
  end
 end
 -- Every lamp within 70 studs of a survivor dies for 4 s, then comes back to its power state.
 local untilTime=now()+4
 local hit={}
 for _,lamp in lampList do
  for _,pos in spots do
   if (lamp.Position-pos).Magnitude<=70 then
    dark[lamp]=untilTime
    applyLamp(lamp)
    table.insert(hit,lamp)
    break
   end
  end
 end
 night:SetAttribute("BlackoutLamps",#hit)
 task.delay(4,function()
  for _,lamp in hit do
   if dark[lamp]==untilTime then dark[lamp]=nil applyLamp(lamp) end
  end
  if round~=generation then return end
  for o in crew do o:SetAttribute("Revealed",false) end
 end)
end
-- Call: the Night Caller player throws a mimic voice up to Config.Call.Range studs away.
local function call(p,pos)
 local r=playRoot(p)
 local e=crew[p]
 if not r or e.role~="Keeper" or typeof(pos)~="Vector3" or pos.X~=pos.X or pos.Y~=pos.Y or pos.Z~=pos.Z then return false end
 if now()<(p:GetAttribute("CallAt") or 0) then return false end
 if (pos-r.Position).Magnitude>Config.Call.Range+1 then return false end
 p:SetAttribute("CallAt",now()+Config.Call.Cooldown)
 night:SetAttribute("LastEvent","Call")
 local remote=night:FindFirstChild("TownEvent")
 if remote then remote:FireAllClients("Mimic",pos) end
 if hook then table.insert(hook.log,{"Call",pos}) end
 return true
end
-- Client requests --------------------------------------------------------------------------------------------
local pingable={town.Cabinets,town.Relays,batteries,keys,hides,walkies}
local function onSignal(p,action,a,b)
 local e=crew[p]
 local lobby=night:GetAttribute("Phase")=="Lobby"
 if action=="Sprint" then
  if type(a)=="boolean" and playRoot(p) and not e.hiding then e.running=a end
 elseif action=="Unhide" then
  if e and e.hiding then unhide(p) end
 elseif action=="Light" then
  if type(a)=="boolean" and playRoot(p) then p:SetAttribute("LightOn",a and e.battery>0) end
 elseif action=="Ping" then
  local r=playRoot(p)
  if not r or e.role=="Keeper" or typeof(a)~="Instance" or not a:IsA("BasePart") or now()<(e.pingAt or 0) then return end
  local ok=false
  for _,g in pingable do if a.Parent==g then ok=true end end
  if not ok or (a.Position-r.Position).Magnitude>45 then return end
  e.pingAt=now()+4
  fireAll("Ping",a,p)
 elseif action=="Ready" then
  if lobby and type(a)=="boolean" and table.find(waiting,p) then p:SetAttribute("Ready",a) end
 elseif action=="Vote" then
  if lobby and (a=="Classic" or a=="Hunter") and table.find(waiting,p) then p:SetAttribute("Vote",a) end
 elseif action=="Difficulty" then
  if lobby and (a=="Normal" or a=="Nightmare") and table.find(waiting,p) then p:SetAttribute("DiffVote",a) end
 elseif action=="Setting" then
  Progress.setting(p,a,b)
 elseif action=="IntroSkipped" then
  if night:GetAttribute("Phase")=="Intro" or night:GetAttribute("Phase")=="Night" then Analytics.event(p,"IntroSkipped") end
 elseif action=="Call" then
  call(p,a)
 elseif action=="Torch" then
  Progress.torch(p,a)
 elseif action=="Strike" then
  strike(p)
 elseif action=="Blackout" then
  blackout(p)
 end
end
signal.OnServerEvent:Connect(onSignal)
-- Spawning --------------------------------------------------------------------------------------------------
local lobbyRoom=town:FindFirstChild("Lobby")
-- Shared map marks (invisible parts in town.Marks); the old coordinates are only a fallback.
local function mark(name)
 local folder=town:FindFirstChild("Marks")
 local m=folder and folder:FindFirstChild(name)
 return m and m:IsA("BasePart") and m or nil
end
-- Terrain is generated at runtime (Terrain.server sets workspace TerrainReady). Wait for it before anyone spawns on it;
-- places without a generator (or with it disabled) don't wait.
local function terrainReady(limit)
 if workspace:GetAttribute("TerrainReady") then return true end
 local gen=game:GetService("ServerScriptService"):FindFirstChild("Terrain")
 local expected=(gen and gen:IsA("BaseScript") and gen.Enabled) or workspace:GetAttribute("TerrainReady")==false
 if not expected then return true end
 local t0=os.clock()
 while not workspace:GetAttribute("TerrainReady") and os.clock()-t0<(limit or 60) do task.wait(.2) end
 if not workspace:GetAttribute("TerrainReady") then warn("Last Bus: TerrainReady timed out; spawning anyway") end
 return workspace:GetAttribute("TerrainReady")==true
end
-- Stand a spawn frame on the floor below it (slopes, terraces): root 3 studs above the ground.
local function grounded(cf)
 local p=cf.Position
 local top=p.Y+2.5
 if Land and Land.height and workspace:GetAttribute("TerrainReady")==true then
  local ok,h=pcall(Land.height,p.X,p.Z)
  if ok and type(h)=="number" then top=math.max(top,h+3) end
 end
 local hit=workspace:Raycast(Vector3.new(p.X,top,p.Z),Vector3.new(0,-60,0),blockers)
 if not hit then return cf end
 return cf+Vector3.new(0,hit.Position.Y+3-p.Y,0)
end
-- Water depth at a root position (0 = dry; bridge decks count as dry).
local function wading(pos)
 if Land and Land.inWater and workspace:GetAttribute("TerrainReady")==true then
  local ok,d=pcall(Land.inWater,pos)
  return ok and type(d)=="number" and d or 0
 end
 return 0
end
local function prepare(c,h)
 h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 h:SetStateEnabled(Enum.HumanoidStateType.Jumping,false)
 h.JumpPower=0 h.JumpHeight=0 h.WalkSpeed=13
 local function assign(o)
  if o:IsA("BasePart") then o.CollisionGroup="Travelers" end
 end
 c.DescendantAdded:Connect(assign)
 for _,o in c:GetDescendants() do assign(o) end
end
-- Lobby: everyone waits in the depot waiting room until the bus leaves for the night.
function spawnLobby(p)
 if not lobbyRoom or crew[p] or p.Character then return end
 local ok=pcall(function() p:LoadCharacterAsync() end)
 local c=p.Character
 if not ok or not c then return end
 if night:GetAttribute("Phase")~="Lobby" or crew[p] then c:Destroy() return end
 local h=c:WaitForChild("Humanoid",8)
 if not h or not c.Parent then return end
 prepare(c,h)
 local floor=lobbyRoom.Floor
 local i=table.find(waiting,p) or 1
 c:PivotTo(floor.CFrame*CFrame.new(((i-1)%6-2.5)*3.2,floor.Size.Y/2+3,(math.floor((i-1)/6)%3-1)*3.5))
end
local function spawnPlayer(p,index,round)
 local e=crew[p]
 local ok=pcall(function() p:LoadCharacterAsync() end)
 if generation~=round or crew[p]~=e then return end
 if not ok or not p.Character then status(p,"Out") return end
 if e.status~="Loading" then p.Character:Destroy() return end
 local c=p.Character
 e.char=c
 local h=c:WaitForChild("Humanoid",8)
 local r=c:WaitForChild("HumanoidRootPart",8)
 if not h or not r or crew[p]~=e or e.status~="Loading" or not c.Parent then return end
 e.hum,e.root=h,r
 prepare(c,h)
 h.StateChanged:Connect(function(_,new)
  if new==Enum.HumanoidStateType.Landed and r.AssemblyLinearVelocity.Y<-20 then noise(p,.35) end
 end)
 if e.role=="Keeper" then
  local start=mark("KeeperStart")
  local yard=town:FindFirstChild("Keeper start")
  c:PivotTo(grounded(start and start.CFrame or yard and yard.CFrame+Vector3.new(0,3,0) or CFrame.new(-236,4,0)))
  cloak(e,true)
  c.DescendantAdded:Connect(function(o) if e.role=="Keeper" and e.char==c then task.defer(cloak,e,true) end end)
 else
  -- A 4-wide grid, rows 6 studs apart, laid out in the PlayerSpawn mark's frame.
  local base=mark("PlayerSpawn")
  c:PivotTo(grounded((base and base.CFrame or CFrame.new(0,4,179))*CFrame.new(((index-1)%4-1.5)*5,0,math.floor((index-1)/4)*6)))
 end
 h.Died:Connect(function()
  if crew[p]==e then status(p,"Out") end
 end)
 status(p,"Playing")
 p:SetAttribute("LightOn",e.role~="Keeper")
end
-- Lobby tally: ready count, vote leader and the all-ready shortcut.
local function tally()
 local ready,votes,levels=0,{Classic=0,Hunter=0},{Normal=0,Nightmare=0}
 for _,p in waiting do
  if p:GetAttribute("Ready") then ready+=1 end
  local v=p:GetAttribute("Vote")
  if votes[v] then votes[v]+=1 end
  local d=p:GetAttribute("DiffVote")
  if levels[d] then levels[d]+=1 end
 end
 night:SetAttribute("ReadyCount",ready)
 night:SetAttribute("NextDifficulty",levels.Nightmare>levels.Normal and "Nightmare" or "Normal")
 local hunter=votes.Hunter>votes.Classic and math.min(#waiting,Config.Cap)>=Config.HunterMinPlayers
 night:SetAttribute("NextMode",hunter and "Hunter" or "Classic")
 return ready
end
-- Tonight's twist: Config.Modifier forces one ("None" = none); otherwise ModifierChance of a random one.
local function pickModifier()
 local forced=Config.Modifier
 if forced=="None" then return "" end
 if type(forced)=="string" and table.find(Config.Modifiers,forced) then return forced end
 if math.random()<(Config.ModifierChance or .5) then return Config.Modifiers[math.random(#Config.Modifiers)] end
 return ""
end
local function begin()
 terrainReady(60)
 generation+=1
 escapeCount=0
 climaxed,tripAt,tripped=false,nil,false
 table.clear(hideUse)
 for _,d in doors do setDoor(d,false,true) end
 lockAll(true)
 local n=math.min(#waiting,Config.Cap)
 local mode=tally() and night:GetAttribute("NextMode") or "Classic"
 if n<Config.HunterMinPlayers then mode="Classic" end
 local difficulty=(Config.Difficulty=="Normal" or Config.Difficulty=="Nightmare") and Config.Difficulty or night:GetAttribute("NextDifficulty") or "Normal"
 local modifier=pickModifier()
 night:SetAttribute("Difficulty",difficulty)
 night:SetAttribute("Modifier",modifier)
 night:SetAttribute("Climax",false)
 night:SetAttribute("ClimaxEnd",0)
 night:SetAttribute("IntroEnd",0)
 resetPickups((difficulty=="Nightmare" and .6 or 1)*(modifier=="DeadBatteries" and .6 or 1))
 local startCharge=modifier=="DeadBatteries" and Config.Battery.Max*.4 or Config.Battery.Max
 night:SetAttribute("Mode",mode)
 night:SetAttribute("Winner","")
 -- Hunter balance: the Night Caller player's speed and Blackout cooldown scale with how many survivors there are.
 local survivors=mode=="Hunter" and n-1 or n
 local hunterScale=math.clamp(.94+.016*(survivors-2),.94,1.08)
 night:SetAttribute("HunterScale",hunterScale)
 night:SetAttribute("BlackoutCooldown",math.round(Config.BlackoutCooldown*math.clamp(1.2-.04*survivors,.8,1.15)))
 resetGrid(survivors,mode=="Hunter")
 night:SetAttribute("Roster",n)
 night:SetAttribute("Round",generation)
 night:SetAttribute("Escaped",0)
 phase("Starting",12)
 local chosen=mode=="Hunter" and math.random(n) or 0
 keeperPlayer=nil
 for k=1,n do
  local p=table.remove(waiting,1)
  table.insert(waiting,p)
  local role=k==chosen and "Keeper" or "Survivor"
  if role=="Keeper" then keeperPlayer=p end
  crew[p]={status="Loading",used=false,safe=0,energy=100,running=false,noise=0,battery=startCharge,keys={},role=role}
  reset(p)
  p:SetAttribute("Battery",math.floor(startCharge*10)/10)
  p:SetAttribute("Role",role)
  p:SetAttribute("Status","Loading")
  p:SetAttribute("Energy",100)
  task.spawn(spawnPlayer,p,k,generation)
 end
 -- Anyone past the cap watches this round from the lobby camera instead of standing in the waiting room.
 for _,p in waiting do
  if not crew[p] and p.Character then p.Character:Destroy() end
 end
 while now()<night:GetAttribute("Ends") do
  local ready=true
  for _,e in crew do if e.status=="Loading" then ready=false break end end
  if ready then break end
  task.wait(.15)
 end
 -- Opening shot: everyone already stands at the stop; clients play the Intro (skippable locally). The night, the AI
 -- and the clock only start at IntroEnd, whatever any client does.
 if (Config.Intro or 0)>0 then
  local introEnd=now()+Config.Intro
  night:SetAttribute("IntroEnd",introEnd)
  phase("Intro",Config.Intro)
  while now()<introEnd do task.wait(.1) end
 end
 active=true
 phase("Night",Config.Round)
 local roster={}
 for p in crew do table.insert(roster,p) end
 Analytics.roundStart(roster,{Mode=mode,Difficulty=difficulty,Modifier=modifier,Players=n})
 if not keeperPlayer then ai:start(crew) end
 local last=now()
 while active do
  local t=now()
  local dt=math.min(t-last,.4) last=t
  local free,down=0,0
  -- Batteries drain at half rate until the first district has power again.
  local drain=Config.Battery.DrainPerSecond*((night:GetAttribute("Power") or 0)>=1 and 1 or .5)
  local hunterSpeed=hunterScale*(climaxed and 1.1 or 1)
  if tripAt and not tripped and t>=tripAt then
   if not trip() then tripAt=t+5 end
  end
  for p,e in crew do
   local r=playRoot(p)
   if r then
    if e.role~="Keeper" then free+=1 end
    local moving=r.AssemblyLinearVelocity.Magnitude>2
    local sprint=e.running and not e.tired and not e.hiding
    -- Wading the river: slow (x0.55; the Night Caller player x0.7) and loud (noise climbs to 0.7 while moving).
    local wade=Config.Wade or {}
    local wet=not e.hiding and wading(r.Position)>(wade.Depth or .6)
    if p:GetAttribute("Wading")~=wet then p:SetAttribute("Wading",wet) end
    if sprint and moving then
     e.energy=math.max(0,e.energy-dt*14)
     if e.energy<=0 then e.tired=true e.running=false end
    else
     e.energy=math.min(100,e.energy+dt*8)
     if e.energy>=28 then e.tired=false end
    end
    e.hum.WalkSpeed=(if e.hiding then 0 elseif e.role=="Keeper" then (sprint and 19 or 14.5)*hunterSpeed else (sprint and 21 or 13))
     *(wet and (e.role=="Keeper" and (wade.Keeper or .7) or (wade.Player or .55)) or 1)
    p:SetAttribute("Energy",math.floor(e.energy))
    -- Noise: sprinting is loud, everything decays back to silence.
    local level=e.noise
    if sprint and moving then level=math.min(.85,level+dt*.9)
    elseif wet and moving then local cap=wade.Noise or .7 level=if level<cap then math.min(cap,level+dt*.9) else math.max(cap,level-dt*.22)
    else level=math.max(0,level-dt*.22) end
    if math.abs(level-e.noise)>.001 then
     e.noise=level
     local shown=math.floor(level*100+.5)/100
     if p:GetAttribute("Noise")~=shown then p:SetAttribute("Noise",shown) end
    end
    -- Flashlight battery.
    if p:GetAttribute("LightOn") then
     e.battery=math.max(0,e.battery-dt*drain)
     if e.battery<.1 then e.battery=0 end -- the shown value floors to 0.1 steps; don't leave a lit "0"
     p:SetAttribute("Battery",math.floor(e.battery*10)/10)
     if e.battery<=0 then p:SetAttribute("LightOn",false) end
    end
   elseif e.status=="Down" then
    if t>=e.untilTime then
     if n==1 then stand(p) free+=1 else status(p,"Out") end
    else down+=1 end
   elseif e.status=="Loading" then
    status(p,"Out")
   end
  end
  night:SetAttribute("Alive",free)
  night:SetAttribute("Escaped",escapeCount)
  if t>=night:GetAttribute("Ends") or (free==0 and (n>1 or down==0)) then break end
  local arrival=night:GetAttribute("Arrival")
  if arrival>0 and t>=arrival and not board.Use.Enabled then
   board.Use.Enabled=true
   night:SetAttribute("Bus",true)
   send("Doors open  •  Board on the north side of the bus")
   fireAll("Power",board)
  end
  if keeperPlayer then
   local r=playRoot(keeperPlayer)
   if r then
    ai:puppet(r)
    passDoor(r.Position)
   else
    -- The Night Caller player left or fell: the night carries on with the usual stalker.
    keeperPlayer=nil
    ai:start(crew)
    send("Something else is still out there in the fog…")
   end
  else
   ai:step(t,dt)
  end
  task.wait(.075)
 end
 active=false
 ai:stop()
 board.Use.Enabled=false
 if night:GetAttribute("Mode")=="Hunter" then night:SetAttribute("Winner",escapeCount>0 and "Survivors" or "Keeper") end
 for p,e in crew do
  if e.hiding then unhide(p) end
  if e.status~="Escaped" then
   -- The bus left without them (climax) or the night simply ran out.
   if e.status=="Playing" or e.status=="Down" then Analytics.finish(p,climaxed and "Lost" or "NightOver",{District=night:GetAttribute("Power") or 0}) end
   status(p,"Out")
  end
  p:SetAttribute("Walkie",false)
  p:SetAttribute("LightOn",false)
  p:SetAttribute("Revealed",false)
  p:SetAttribute("Wading",false)
 end
 table.clear(crew)
 keeperPlayer=nil
 night:SetAttribute("Climax",false)
 night:SetAttribute("Modifier","")
 phase("Results",Config.Results)
 task.wait(Config.Results)
 for _,p in waiting do p:SetAttribute("Status","Waiting") end
end
if hook then
 hook.log={}
 hook.crew,hook.waiting,hook.doors,hook.grid,hook.ai,hook.town,hook.night,hook.board=crew,waiting,doors,grid,ai,town,night,board
 hook.now,hook.playRoot,hook.catch,hook.stand,hook.status,hook.setDoor,hook.resetGrid=now,playRoot,catch,stand,status,setDoor,resetGrid
 hook.hide,hook.unhide,hook.sense,hook.noise,hook.unlock,hook.lockAll,hook.Progress=hide,unhide,sense,noise,unlock,lockAll,Progress
 hook.lamps,hook.powered,hook.wantLamp,hook.mark=lampList,powered,wantLamp,mark
 hook.wading,hook.grounded,hook.terrainReady,hook.blockers=wading,grounded,terrainReady,blockers
 hook.active=function() return active end
 hook.hideUse,hook.trip,hook.climax,hook.call,hook.resetPickups,hook.Analytics=hideUse,trip,climax,call,resetPickups,Analytics
 hook.tripAt=function(v) if v then tripAt=v end return tripAt end
 hook.keeper=function() return keeperPlayer end
 hook.trigger=function(prompt,p) return handlers[prompt](p) end
 hook.remote=function(p,...) return onSignal(p,...) end
 hook.ready=true
end
terrainReady(60)
while true do
 phase("Waiting",0)
 repeat task.wait(.4) until #waiting>0
 for _,p in waiting do p:SetAttribute("Ready",false) p:SetAttribute("Vote","") p:SetAttribute("DiffVote","") end
 phase("Lobby",Config.Lobby)
 for _,p in waiting do task.spawn(spawnLobby,p) end
 while #waiting>0 and now()<night:GetAttribute("Ends") do
  local ready=tally()
  if ready>0 and ready>=#waiting and night:GetAttribute("Ends")-now()>Config.LobbyAllReady then
   night:SetAttribute("Ends",now()+Config.LobbyAllReady)
  end
  task.wait(.2)
 end
 if #waiting>0 then begin() end
end
