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
local Depot = require(script.Parent.Depot)
local Departures = require(script.Parent.Departures)
local Opening = require(script.Parent:WaitForChild("Opening"))
local requests={}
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
-- Castle (pass 5): its state and helpers live in one table (Luau's local limit). Filled in below the pickups.
local Castle={on=false,open=false}
local kit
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
for k,v in {Mode="Classic",Winner="",Difficulty="Normal",Modifier="",
 Climax=false,ClimaxEnd=0,IntroEnd=0,Tripped=0,Opening="",FirstFuse="",StalkPhase="",StalkResult="",Breaches=0} do night:SetAttribute(k,v) end
Physics:RegisterCollisionGroup("Travelers")
Physics:CollisionGroupSetCollidable("Travelers","Travelers",false)
local function reset(p)
 for k,v in {Vote="",DiffVote="",Hiding=false,Noise=0,LightOn=false,Battery=Config.Battery.Max,Keys="",Walkie=false,BusKey=false,Fixing="",Role="Survivor",Revealed=false,Sensed=false,BlackoutAt=0,CallAt=0,Wading=false} do
  p:SetAttribute(k,v)
 end
 for _,k in {"DownAt","StoodAt","TakenAt","TakenFrom","TakenTo","TakenStart","Deadline","NightSummary","BlindedUntil","BoardedAt"} do p:SetAttribute(k,nil) end
end
-- Night summary counters (Results screen): fuse boxes, relays, rescues, keys, times caught, takes (Night Caller).
local nightStart=0
local function stat(p,k)
 local e=crew[p]
 if e and e.stats then e.stats[k]=(e.stats[k] or 0)+1 end
end
-- The Night Caller player sees the night in third person (his own long-armed body); everyone else stays first person.
local StarterPlayer=game:GetService("StarterPlayer")
local function thirdPerson(p,on)
 if on then
  p.CameraMode=Enum.CameraMode.Classic
  p.CameraMaxZoomDistance=16
  p.CameraMinZoomDistance=8
 else
  p.CameraMode=StarterPlayer.CameraMode
  p.CameraMaxZoomDistance=StarterPlayer.CameraMaxZoomDistance
  p.CameraMinZoomDistance=StarterPlayer.CameraMinZoomDistance
 end
end
local function joined(p)
 if table.find(waiting,p) then return end
 table.insert(waiting,p)
 p:SetAttribute("Status","Waiting")
 -- A transfer that failed: they never left.
 p:GetAttributeChangedSignal("TravelError"):Connect(function()
  if p:GetAttribute("TravelError") then p:SetAttribute("BoardedAt",nil) end
 end)
 reset(p)
 local stats = Instance.new("Folder")
 stats.Name = "leaderstats"
 local escapes = Instance.new("IntValue")
 escapes.Name = "Escapes"
 escapes.Parent = stats
 stats.Parent = p
 task.spawn(Progress.load,p)
end
Players.PlayerAdded:Connect(joined)
for _,p in Players:GetPlayers() do joined(p) end
Players.PlayerRemoving:Connect(function(p)
 Depot.leave(p)
 requests[p]=nil
 local e=crew[p]
 if active and e and (e.status=="Playing" or e.status=="Down") then
  Analytics.finish(p,"QuitMidRound",{District=night:GetAttribute("Power") or 0})
 end
 if e and e.busKey and Castle.drop then Castle.drop(p,e) end
 if e and e.fuse then
  local box=e.fuse.part
  box:SetAttribute("FixingBy",nil)
  if box:GetAttribute("Mode")=="Ready" then box.Use.Enabled=true end
 end
 if kit then kit:release(p,true) end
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
local function canUse(p,part,door)
 local r=playRoot(p)
 local e=crew[p]
 return r and not e.hiding and not e.vent and (door or not e.carry) and not e.monitor and e.role~="Keeper" and (r.Position-part.Position).Magnitude<=part.Use.MaxActivationDistance+1.8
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
local markBehind=function() end -- set once the doors are read (below)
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
-- Breakage: smashed doors and panes stay in place, invisible and passable, until mended at the next round start.
local Breach={panes={}}
do
 local panes=town:FindFirstChild("Windows")
 local function hidden(parts)
  local old={}
  for _,o in parts do
   if o:IsA("BasePart") then
    old[o]={Transparency=o.Transparency,CanCollide=o.CanCollide,CanQuery=o.CanQuery}
    o.Transparency=1 o.CanCollide=false o.CanQuery=false
   elseif o:IsA("Decal") then
    old[o]={Transparency=o.Transparency}
    o.Transparency=1
   end
  end
  return old
 end
 local function restore(old)
  for o,props in old do
   if o.Parent then for k,v in props do o[k]=v end end
  end
 end
 -- Clients throw the pieces: the frame lies on the panel (its face in local XY), -Z pointing away from the attacker.
 local function burst(cf,from,kind)
  if (from-cf.Position):Dot(cf.LookVector)>0 then cf*=CFrame.Angles(0,math.pi,0) end
  night:SetAttribute("Breaches",(night:GetAttribute("Breaches") or 0)+1)
  fireAll("Breach",cf,kind)
 end
 local function on() return (Config.Breach or {}).Enabled~=false end
 -- Ordinary doors only: shut, unlocked (or opened with its key tonight), and never a castle room's (those bolt).
 function Breach.can(d)
  return on() and not d.barricade and not d.broken and not d.open and not d.bolt and not d.room and (not d.lockId or unlocked[d.lockId]==true)
 end
 function Breach.between(d,a,b)
  return d.closed:PointToObjectSpace(a).Z*d.closed:PointToObjectSpace(b).Z<0
 end
 function Breach.door(d,from)
  if not Breach.can(d) then return false end
  d.turn+=1
  local cf=d.closed
  d.smashAt=nil
  d.broken=hidden(d.panel.Parent:GetDescendants())
  d.open=true
  d.panel.Use.Enabled=false
  d.panel:SetAttribute("Open",true)
  d.panel:SetAttribute("Broken",true)
  burst(cf,from,"Wood")
  return true
 end
 function Breach.mend(d)
  if not d.broken then return end
  restore(d.broken)
  d.broken=nil
  d.panel.Use.Enabled=true
  d.panel:SetAttribute("Broken",nil)
 end
 function Breach.pane(w,from)
  if not on() or not panes or not w:IsDescendantOf(panes) or w:GetAttribute("Upper") or Breach.panes[w] then return false end
  Breach.panes[w]=hidden({w})
  w:SetAttribute("Broken",true)
  burst(w.CFrame,from,"Glass")
  return true
 end
 function Breach.reset()
  for w,old in Breach.panes do
   restore(old)
   w:SetAttribute("Broken",nil)
  end
  table.clear(Breach.panes)
  night:SetAttribute("Breaches",0)
 end
end
-- A door swings on its hinge on every client (Doors.client reads the panel's attributes Shut = its closed frame, SwingTo =
-- the angle and SwingAt = when it began; 0 = at once), so it turns smoothly at any frame rate. Here it is passable from
-- the first moment, and the real leaf is moved once, when the swing is over. Only a shut door is solid.
local function setDoor(d,open,reset)
 if d.barricade and not reset then return end
 if d.broken then
  if not reset then return end
  Breach.mend(d)
 end
 if not reset and (d.open==open or now()<d.lock) then return end
 local swing=(Config.Door or {}).Swing or .58
 d.lock=now()+swing+.11
 d.open=open
 d.turn+=1
 d.panel.CanCollide=false
 label(d)
 d.panel:SetAttribute("Open",open)
 local goal=open and -math.pi/2 or 0
 d.panel:SetAttribute("SwingTo",goal)
 d.panel:SetAttribute("SwingAt",reset and 0 or now())
 if reset then
  d.smashAt=nil
  d.pose(goal)
  d.panel.CanCollide=true
  d.lock=0
  return
 end
 fireAll("Door",d.panel,open)
 local turn=d.turn
 task.delay(swing+.05,function()
  if d.turn~=turn then return end
  d.pose(goal)
  if open then return end
  -- Someone stands in the doorway: it swings back open instead of shutting on them.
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
 markBehind()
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
 markBehind()
end
-- Where something is, in words: the house (Lots model named for its site) it sits in, else the nearest district relay.
local function placeName(pos)
 local best,bd
 local lots=town:FindFirstChild("Lots")
 for _,lot in lots and lots:GetChildren() or {} do
  if lot:IsA("Model") then
   local d=((lot:GetPivot().Position-pos)*Vector3.new(1,0,1)).Magnitude
   if d<34 and (not bd or d<bd) then best,bd=lot.Name,d end
  end
 end
 if best then return "in "..best end
 local relays=town:FindFirstChild("Relays")
 for _,r in relays and relays:GetChildren() or {} do
  if r:IsA("BasePart") then
   local d=(r.Position-pos).Magnitude
   if not bd or d<bd then best,bd=r.Name,d end
  end
 end
 return best and "near the "..best.." relay" or "somewhere in town"
end
-- Where the key for a lock is right now: (words, player holding it or nil).
local function keyWhere(id)
 for p,e in crew do
  if e.keys and e.keys[id] and (e.status=="Playing" or e.status=="Down") then return "with "..p.DisplayName,p end
 end
 for _,part in keys:GetChildren() do
  if part:GetAttribute("KeyId")==id then return placeName(part.Position),nil end
 end
 return "somewhere in town",nil
end
for _,model in town.Doors:GetChildren() do
 local panel=model.Panel
 local d={panel=panel,closed=panel.CFrame,turn=0,lock=0,open=false,site=panel.Use.ObjectText,
  lockId=panel:GetAttribute("Lock"),modifier=panel:FindFirstChildOfClass("PathfindingModifier"),
  room=panel:GetAttribute("Room"),bolt=panel:FindFirstChild("Bolt"),bar=model:FindFirstChild("Bolt bar")}
 table.insert(doors,d)
 panel:SetAttribute("Shut",d.closed)
 function d.pose(a) model:PivotTo(d.closed*CFrame.new(-3,0,0)*CFrame.Angles(0,a,0)*CFrame.new(3,0,0)) end
 listen(panel.Use,function(p)
  if d.barricade or not canUse(p,panel,true) then return end
  if d.bolted then
   -- From inside: slide the bolt back and open. From outside: it rattles; someone is in there.
   if Castle.inRoom and Castle.inRoom(d,crew[p].root.Position) then
    Castle.setBolt(d,false)
   else
    panel:SetAttribute("RattleAt",now())
    signal:FireClient(p,"News","Bolted from the inside")
    return
   end
  end
  if d.lockId and not unlocked[d.lockId] then
   if not crew[p].keys[d.lockId] then
    -- The rattle (World.client animates it) and a pointer to the matching key (Nightfall's guide follows it).
    panel:SetAttribute("RattleAt",now())
    local where,holder=keyWhere(d.lockId)
    signal:FireClient(p,"News","Locked  •  The "..d.lockId.." key is "..where)
    signal:FireClient(p,"Locked",d.lockId,where,holder)
    return
   end
   unlock(d.lockId)
   send(p.DisplayName.." unlocked the "..d.lockId.." door")
  end
  noise(p,.45)
  setDoor(d,not d.open)
 end)
end
-- Fuse boxes inside a locked house carry attr Behind = the lock id while it is locked (the guide sends you to the key).
local lockedSite={}
for _,d in doors do if d.lockId then lockedSite[d.site]=d.lockId lockedSite[d.lockId]=d.lockId end end
markBehind=function()
 for _,c in town.Cabinets:GetChildren() do
  local id=lockedSite[c.Name]
  c:SetAttribute("Behind",if id and not unlocked[id] then id else nil)
 end
end
-- The Night Caller gets through unlocked doors only. He pushes them open, or, when he is attacking and the door stands
-- between him and `prey` (a position), winds up for Breach.Wind s and smashes it.
local function passDoor(pos,rattle,prey)
 for _,d in doors do
  local near=(d.closed.Position-pos).Magnitude<6.4
  if near and d.barricade then kit:push(d)
  elseif near and d.bolted then
   if rattle and now()>=(d.rattleNext or 0) then
    d.rattleNext=now()+1.3
    d.panel:SetAttribute("RattleAt",now())
   end
  elseif near and prey and Breach.can(d) and Breach.between(d,pos,prey) then
   local t=now()
   if not d.smashAt or t>d.smashAt+1 then
    d.smashAt=t+((Config.Breach or {}).Wind or .35)
    if Breach.ai and not Breach.ai.lunging then Breach.ai:act("Lunge",d.closed.Position,(Config.Lunge or {}).Show or .45) end
   elseif t>=d.smashAt then Breach.door(d,pos) end
  elseif near and not d.open and (not d.lockId or unlocked[d.lockId]) then setDoor(d,true) end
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
-- Power comes back lamp by lamp (Config.Restore): the relay's nearest street lamps first, then house after house.
local Restore={at={},wave={0,0,0},lots={}}
local function wantLamp(lamp)
 if now()<(dark[lamp] or 0) then return false end
 if lamp.Name=="Mast beacon" then return true end
 if night:GetAttribute("RegionEvent")=="Blackout" and not lamp:IsDescendantOf(town["Last Bus"]) and not lamp:FindFirstAncestor("Lobby") then return false end
 local i=lamp:GetAttribute("Circuit")
 if lamp:GetAttribute("Snapped") then return false end
 if i then return powered[i]==true and now()>=(Restore.at[lamp] or 0) end
 return builtOn[lamp]
end
local function applyLamp(lamp)
 local on=wantLamp(lamp)
 for _,o in lamp:GetDescendants() do
  if o:IsA("Light") and o.Enabled~=on then o.Enabled=on end
 end
end
night:GetAttributeChangedSignal("RegionEvent"):Connect(function()
 for _,lamp in lampList do applyLamp(lamp) end
end)
-- When each lamp of district i comes on, from t.
function Restore.plan(i,t)
 local relay=town.Relays[circuits[i]].Position
 local span=(Config.Restore or {}).Span or 6.5
 local lots=town:FindFirstChild("Lots")
 local street,houses,byLot={},{},{}
 for _,lamp in lampList do
  if lamp:GetAttribute("Circuit")~=i or lamp.Name=="Mast beacon" then continue end
  if lamp.Name=="Street lamp" then table.insert(street,{lamp}) continue end
  -- Everything lit in one building belongs together.
  local lot=Restore.lots[lamp]
  if not lot then
   local bd
   for _,m in lots and lots:GetChildren() or {} do
    local d=m:IsA("Model") and ((m:GetPivot().Position-lamp.Position)*Vector3.new(1,0,1)).Magnitude
    if d and d<34 and (not bd or d<bd) then lot,bd=m,d end
   end
   lot=lot or lamp
   Restore.lots[lamp]=lot
  end
  if not byLot[lot] then byLot[lot]={} table.insert(houses,byLot[lot]) end
  table.insert(byLot[lot],lamp)
 end
 local function near(a,b) return (a[1].Position-relay).Magnitude<(b[1].Position-relay).Magnitude end
 table.sort(street,near)
 table.sort(houses,near)
 for k,group in street do Restore.at[group[1]]=t+.35+(k-1)/math.max(1,#street-1)*span*.6 end
 for k,group in houses do
  for _,lamp in group do Restore.at[lamp]=t+span*.22+(k-1)/math.max(1,#houses-1)*span*.7+math.random()*span*.08 end
 end
end
function Restore.run(i)
 local wave=Restore.wave[i]
 local list={}
 for _,lamp in lampList do
  if lamp:GetAttribute("Circuit")==i and Restore.at[lamp] then table.insert(list,lamp) end
 end
 table.sort(list,function(a,b) return Restore.at[a]<Restore.at[b] end)
 for _,lamp in list do
  while Restore.wave[i]==wave and now()<Restore.at[lamp] do task.wait() end
  if Restore.wave[i]~=wave then return end
  applyLamp(lamp)
 end
end
local function illuminate(i,on)
 powered[i]=on
 Restore.wave[i]+=1
 for _,lamp in lampList do if lamp:GetAttribute("Circuit")==i then Restore.at[lamp]=nil end end
 local staged=on and (not hook or (Config.Restore or {}).InTests==true)
 if staged then Restore.plan(i,now()) end
 night:SetAttribute("LitAt"..i,on and now() or nil)
 for _,lamp in lampList do
  if lamp:GetAttribute("Circuit")~=i then continue end
  if lamp.Name=="Mast beacon" then
   lamp.Color=on and green or red
   for _,o in lamp:GetDescendants() do if o:IsA("Light") then o.Color=lamp.Color end end
  end
  applyLamp(lamp)
 end
 night:SetAttribute("Lit"..i,on)
 if staged then task.spawn(Restore.run,i) end
end
-- The box that is always live at the start: Config.FirstFuse by the spawn, else the nearest unlocked one of district 1.
local function firstFuse()
 if Config.FirstFuse=="None" then return nil end
 local marks=town:FindFirstChild("Marks")
 local spawnMark=marks and marks:FindFirstChild("PlayerSpawn")
 local best,bd
 for _,c in town.Cabinets:GetChildren() do
  if c:GetAttribute("Circuit")~=1 or lockedSite[c.Name] then continue end
  if c.Name==Config.FirstFuse then return c end
  local d=spawnMark and (c.Position-spawnMark.Position).Magnitude or 0
  if not bd or d<bd then best,bd=c,d end
 end
 return best
end
-- Repairs per district scale with the survivor count (Hunter mode: fewer survivors, fewer boxes).
local function resetGrid(count,hunter)
 board.Use.Enabled=false
 night:SetAttribute("Bus",false)
 night:SetAttribute("Arrival",0)
 night:SetAttribute("Power",0)
 night:SetAttribute("Tripped",0)
 local R=Config.Repairs or {}
 night:SetAttribute("Need",if hunter then math.clamp(1+math.ceil(count/3),2,5)
  else math.clamp((R.Base or 1)+math.ceil(count/(R.Per or 3)),R.Min or 2,R.Max or 5))
 local first=firstFuse()
 night:SetAttribute("FirstFuse",first and first.Name or "")
 for i,name in circuits do
  night:SetAttribute(name,0)
  local pool={}
  for _,p in town.Cabinets:GetChildren() do
   if p:GetAttribute("Circuit")==i then
    p:SetAttribute("FixingBy",nil)
    indicator(p,"Off")
    table.insert(pool,p)
   end
  end
  for k=1,night:GetAttribute("Need") do
   local at=k==1 and first and table.find(pool,first) or math.random(#pool)
   indicator(table.remove(pool,at),"Ready")
  end
  grid[i]=town.Relays[name]
  indicator(grid[i],"Off")
  illuminate(i,false)
 end
end
-- Fuse boxes open a short mini-game on the survivor's screen (Fuse.client): a skill check, wire match, light sequence
-- or hold-steady gauge. The client reports Done/Fail/Cancel; a fail sparks loudly (noise draws him) and they retry.
-- Tests repair instantly unless Config.Fuse.InTests is set.
local fuseKinds={"Skill","Wire","Sequence","Hold"}
local fuseSerial=0
local function fuseGames()
 local F=Config.Fuse or {}
 if F.Enabled==false then return false end
 return not hook or F.InTests==true
end
local function endFuse(p,e)
 local f=e and e.fuse
 if not f then return end
 e.fuse=nil
 p:SetAttribute("Fixing","")
 if f.ended~=true then signal:FireClient(p,"FuseEnd",f.id) end
 if f.part:GetAttribute("FixingBy")==p.UserId then
  f.part:SetAttribute("FixingBy",nil)
  if f.part:GetAttribute("Mode")=="Ready" then f.part.Use.Enabled=true end
 end
end
local repair
for _,p in town.Cabinets:GetChildren() do
 listen(p.Use,function(player)
  if not canUse(player,p) or p:GetAttribute("Mode")~="Ready" then return end
  local e=crew[player]
  if fuseGames() then
   if e.fuse or p:GetAttribute("FixingBy") then return end
   local list={}
   for _,k in fuseKinds do if k~=e.lastFuse then table.insert(list,k) end end
   local kind=(Config.Fuse or {}).Force or list[math.random(#list)]
   e.lastFuse=kind
   fuseSerial+=1
   e.fuse={part=p,kind=kind,id=fuseSerial,at=now(),fails=0,failAt=0}
   p:SetAttribute("FixingBy",player.UserId)
   p.Use.Enabled=false
   player:SetAttribute("Fixing",kind)
   noise(player,.2)
   signal:FireClient(player,"Fuse",p,kind,fuseSerial)
   return
  end
  repair(player,p)
 end)
end
function repair(player,p)
  indicator(p,"Done")
  noise(player,.5)
  stat(player,"boxes")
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
end
-- Client answers for the open mini-game: ("Fuse", "Done"|"Fail"|"Cancel", id).
local function fuseAnswer(player,what,id)
 local e=crew[player]
 local f=e and e.fuse
 if not f or f.id~=id then return end
 local p=f.part
 local r=playRoot(player)
 local F=Config.Fuse or {}
 if what=="Cancel" then f.ended=true end
 if what=="Cancel" or not r or e.hiding or p:GetAttribute("Mode")~="Ready" or (r.Position-p.Position).Magnitude>(F.Reach or 13) then
  endFuse(player,e)
  return
 end
 local t=now()
 if what=="Fail" then
  if t<f.failAt then return end
  f.failAt=t+.6
  f.fails+=1
  f.at=t
  noise(player,F.Spark or 1)
  fireAll("Spark",p)
 elseif what=="Done" then
  -- No faster than a person could possibly play it.
  if t-f.at<((F.Min or {})[f.kind] or 1) then return end
  f.ended=true
  endFuse(player,e)
  repair(player,p)
 end
end
-- Climax: the third relay starts the final run. The bus arrives within 32 s and leaves when ClimaxEnd passes;
-- the AI stops stalking and hunts (Hunter mode: the Night Caller player gets +10% speed instead).
local ai -- the Night Caller AI (Keeper), created below
local climaxed=false
local function climax(message)
 if climaxed then return end
 climaxed=true
 local t=now()
 local ends=t+Config.Climax
 night:SetAttribute("ClimaxEnd",ends)
 night:SetAttribute("Ends",ends)
 night:SetAttribute("Arrival",t+math.min(32,math.max(0,Config.Climax-15)))
 night:SetAttribute("Climax",true)
 send(message or string.format("All districts lit  •  The bus leaves in %d:%02d  •  South stop",Config.Climax//60,Config.Climax%60))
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
  stat(player,"relays")
  illuminate(i,true)
  local n=night:GetAttribute("Power")+1
  night:SetAttribute("Power",n)
  fireAll("Power",p)
  if not keeperPlayer then ai:relay(now(),p,player) end
  Analytics.relay(player,n,p.Name)
  Analytics.stepAll(math.min(n+2,5))
  if not tripAt and night:GetAttribute("Modifier")=="FaultyGrid" then tripAt=now()+40+math.random()*35 end
  if n==3 then if not (Castle.on and Castle.openGate()) then climax() end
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
  stat(p,"keys")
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
  part:SetAttribute("Where",placeName(part.Position)) -- for the guide: "in 8 Willow"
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
-- Castle -----------------------------------------------------------------------------------------------------
-- The third relay raises the portcullis. The bus key waits in the top-floor key room; taking it starts the final run.
-- The bus stays locked until the key reaches it. Whoever carries it drops it when caught. Room doors bolt from inside.
do
 local castle=town:FindFirstChild("Castle")
 local slots=castle and castle:FindFirstChild("Slots")
 local keyModel=town:FindFirstChild("Bus Key")
 local key=keyModel and keyModel:FindFirstChild("Bus key")
 local gate=castle and castle:FindFirstChild("Portcullis")
 local gateHome=gate and gate:GetPivot()
 local lift=Instance.new("NumberValue")
 local gateSlot,inside,volumes,patrol=nil,{},{},{}
 for _,o in slots and slots:GetChildren() or {} do
  if o.Name=="Gate" then gateSlot=o
  elseif o.Name=="Inside" then table.insert(inside,o)
  elseif o.Name=="RoomVolume" then
   local room=o:GetAttribute("Room") or ""
   volumes[room]=volumes[room] or {}
   table.insert(volumes[room],o)
  elseif o.Name=="Patrol" then
   table.insert(patrol,{pos=o.Position,room=o:GetAttribute("Room"),floor=o:GetAttribute("Floor") or 1})
  end
 end
 Castle.exists=key~=nil and slots~=nil
 Castle.key,Castle.gate,Castle.patrol=key,gateSlot,patrol
 local function within(box,pos)
  local q=box.CFrame:PointToObjectSpace(pos)
  local h=box.Size/2
  return math.abs(q.X)<=h.X and math.abs(q.Y)<=h.Y+1 and math.abs(q.Z)<=h.Z
 end
 function Castle.inside(pos)
  for _,b in inside do if within(b,pos) then return true end end
  return false
 end
 -- Is pos in the room behind door d? Its RoomVolume boxes, else a box just behind the door.
 function Castle.inRoom(d,pos)
  local list=volumes[d.room or ""]
  if list then
   for _,b in list do if within(b,pos) then return true end end
   return false
  end
  local q=d.closed:PointToObjectSpace(pos)
  return q.Z<-.3 and q.Z>-26 and math.abs(q.X)<13 and math.abs(q.Y)<9
 end
 -- Outside a door, on the corridor side, at floor level (where he stands to rattle it).
 local function front(d) return (d.closed*CFrame.new(0,-4.53,3.4)).Position end
 function Castle.setBolt(d,on)
  if d.bolted==on then return end
  d.bolted=on
  d.boltIdle=nil
  d.panel:SetAttribute("Bolted",on)
  if d.bolt then d.bolt.ActionText=on and "Unbolt" or "Bolt door" end
  if d.bar then d.bar.Transparency=on and 0 or 1 d.bar.CFrame=d.panel.CFrame*CFrame.new(on and -2.2 or -1.4,.37,-.36) end
  if d.modifier then d.modifier.PassThrough=not on end
  if on then setDoor(d,false) end
  fireAll("Bolt",d.panel,on)
 end
 for _,d in doors do
  if d.bolt then
   if d.bar then d.bar.Transparency=1 end
   listen(d.bolt,function(p)
    local e=crew[p]
    if not canUse(p,d.panel) then return end
    if not Castle.inRoom(d,e.root.Position) then
     signal:FireClient(p,"News","You can only bolt it from inside the room")
     return
    end
    if d.bolted then Castle.setBolt(d,false) return end
    if d.open then
     d.lock=0
     setDoor(d,false)
    end
    noise(p,.2)
    Castle.setBolt(d,true)
    signal:FireClient(p,"News","Bolted  •  He can't open it. Stay quiet")
   end)
  end
 end
 -- The player p is shut in a bolted room: the spot outside its door (for the AI), else nil.
 function Castle.sealed(p)
  local e=crew[p]
  local r=e and e.root
  if not r or not r.Parent then return nil end
  for _,d in doors do
   if d.bolted and Castle.inRoom(d,r.Position) then return front(d),d end
  end
  return nil
 end
 function Castle.roomDoor(room)
  for _,d in doors do
   if d.room==room then return d,front(d) end
  end
 end
 -- Every second: a bolted room with nobody in it unbolts after 3 s.
 function Castle.tick(t)
  for _,d in doors do
   if d.bolted then
    local anyone=false
    for _,e in crew do
     if (e.status=="Playing" or e.status=="Down") and e.root and e.root.Parent and Castle.inRoom(d,e.root.Position) then anyone=true break end
    end
    if anyone then d.boltIdle=nil
    else
     d.boltIdle=d.boltIdle or t
     if t-d.boltIdle>3 then Castle.setBolt(d,false) end
    end
   end
  end
 end
 local function setGate(open,instant)
  if not gate then return end
  local h=(gateSlot and gateSlot:GetAttribute("Height") or 12)+1
  if instant then lift.Value=open and h or 0 gate:PivotTo(gateHome+Vector3.new(0,lift.Value,0)) return end
  Tween:Create(lift,TweenInfo.new(3.2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{Value=open and h or 0}):Play()
 end
 lift.Changed:Connect(function(v) if gate then gate:PivotTo(gateHome+Vector3.new(0,v,0)) end end)
 function Castle.reset()
  local cfg=Config.Castle or {}
  Castle.on=Castle.exists and cfg.Enabled~=false and (not hook or cfg.InTests==true)
  Castle.open=false
  for _,d in doors do if d.bolt then Castle.setBolt(d,false) end end
  setGate(false,true)
  night:SetAttribute("CastleOpen",false)
  night:SetAttribute("KeyTaken",false)
  night:SetAttribute("BusUnlocked",not Castle.on)
  night:SetAttribute("KeyHolder","")
  night:SetAttribute("CastleOn",Castle.on)
  if key then
   key.CFrame=key:GetAttribute("Home") or key.CFrame
   key:SetAttribute("Dropped",false)
   available(key,Castle.on)
  end
 end
 -- The third relay: open the gate (true), or false when tonight has no castle (then the run starts at once).
 function Castle.openGate()
  if not Castle.on or Castle.open then return false end
  Castle.open=true
  setGate(true)
  night:SetAttribute("CastleOpen",true)
  night:SetAttribute("Arrival",0)
  fireAll("CastleOpen",gateSlot)
  send("All districts lit  •  The castle gate is open  •  The bus key is inside, top floor")
  Analytics.stepAll(5)
  if not keeperPlayer and ai.crew then ai:castle(Castle) end
  return true
 end
 function Castle.drop(p,e)
  if not e.busKey or not key then return end
  e.busKey=nil
  p:SetAttribute("BusKey",false)
  night:SetAttribute("KeyHolder","")
  local at=e.root and e.root.Position or (key:GetAttribute("Home") or key.CFrame).Position
  local hit=workspace:Raycast(at,Vector3.new(0,-14,0),blockers)
  local spot=hit and hit.Position+Vector3.new(0,.35,0) or at
  key.CFrame=CFrame.new(spot)*CFrame.Angles(0,math.random()*6.28,0)
  key:SetAttribute("Dropped",true)
  available(key,true)
  send("The bus key was dropped "..placeName(spot))
 end
 if key then
  listen(key.Use,function(p)
   if not Castle.on or not canUse(p,key) or key:GetAttribute("Taken") then return end
   local e=crew[p]
   e.busKey=true
   p:SetAttribute("BusKey",true)
   available(key,false)
   noise(p,.35)
   stat(p,"keys")
   night:SetAttribute("KeyTaken",true)
   night:SetAttribute("KeyHolder",p.DisplayName)
   if not climaxed then
    climax(string.format("%s took the bus key  •  The bus leaves in %d:%02d  •  Get the key to the bus",p.DisplayName,Config.Climax//60,Config.Climax%60))
   else
    send(p.DisplayName.." has the bus key  •  Get it to the bus")
   end
  end)
 end
end
-- Hiding ---------------------------------------------------------------------------------------------------
-- Hide memory for the Night Caller: how often each spot was used tonight, and where its last occupant stood.
local hideUse={}
local function unhide(p)
 local e=crew[p]
 if not e or not e.hiding then return end
 local spot=e.hiding
 kit:endBreath(p)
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
 ai:trace(e.hideFrom.Position,spot.Position,spot)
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
 -- Up in the attic or down in the cellar (Field.server) he can't perceive them or follow.
 if not r or e.vent or e.role=="Keeper" or (p:GetAttribute("FieldRoom") or "")~="" then return nil end
 if e.hiding then
  if e.drag and now()<e.drag then return r,e.hideFrom.Position end
  return nil
 end
 return r
end
-- Status, capture and rescue --------------------------------------------------------------------------------
-- Water depth at a root position (0 = dry; bridge decks count as dry).
local function wading(pos)
 if Land and Land.inWater and workspace:GetAttribute("TerrainReady")==true then
  local ok,d=pcall(Land.inWater,pos)
  return ok and type(d)=="number" and d or 0
 end
 return 0
end
local function status(p,mode)
 local e=crew[p]
 if not e then return end
 if kit and mode~=e.status then kit:release(p,false) end
 if e.hiding and mode~="Playing" then
  e.hiding:SetAttribute("Occupant",nil)
  e.hiding.Use.Enabled=true
  e.hiding=nil
  p:SetAttribute("Hiding",false)
 end
 if mode~="Down" and e.rescue then e.rescue:Destroy() e.rescue=nil end
 if mode~="Playing" then endFuse(p,e) end
 if mode~="Playing" and e.busKey then Castle.drop(p,e) end
 e.status=mode
 p:SetAttribute("Status",mode)
 if (mode=="Out" or mode=="Escaped" or mode=="Taken") and not e.endAt then e.endAt=now() end
 e.running=false
 -- Taken (being dragged into the fog) already counts as lost: light off, keys go back. Out/Escaped remove the body.
 if mode=="Out" or mode=="Escaped" or mode=="Taken" then
  p:SetAttribute("LightOn",false)
  p:SetAttribute("Revealed",false)
  p:SetAttribute("Sensed",false)
  -- Keys of a lost player go back where they were found, so locked rooms stay reachable.
  for id in e.keys do
   if not unlocked[id] then
    for part in keySpots do if part:GetAttribute("KeyId")==id then available(part,true) end end
   end
  end
  table.clear(e.keys)
  keysOf(p)
  if mode~="Taken" and e.char then e.char:Destroy() end
 end
end
listen(board.Use,function(player)
 if not board.Use.Enabled or not canUse(player,board) then return end
 local e=crew[player]
 if Castle.on and not night:GetAttribute("BusUnlocked") then
  if not e.busKey then
   signal:FireClient(player,"News","The bus doors are locked  •  Bring the bus key from the castle")
   return
  end
  e.busKey=nil
  player:SetAttribute("BusKey",false)
  night:SetAttribute("BusUnlocked",true)
  night:SetAttribute("KeyHolder","")
  send(player.DisplayName.." unlocked the bus  •  Get on!")
 end
 status(player,"Escaped")
 escapeCount+=1
 night:SetAttribute("Escaped",escapeCount)
 night:SetAttribute("RiderCount",escapeCount)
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
 e.safe=now()+((Config.Rescue or {}).Immunity or 16)
 e.energy=100
 p:SetAttribute("DownAt",nil)
 p:SetAttribute("StoodAt",now())
 status(p,"Playing")
 send(p.DisplayName.." is back on their feet")
end
-- Ground height under a point (town or terrain), or nil.
local function floorY(pos,up)
 local top=pos.Y+(up or 4)
 local hit=workspace:Raycast(Vector3.new(pos.X,top,pos.Z),Vector3.new(0,-(top-pos.Y)-30,0),blockers)
 return hit and hit.Position.Y or nil
end
-- Lit by a working lamp within 20 studs (server Enabled state).
local function litNear(pos)
 for _,lamp in lampList do
  if lamp.Name~="Mast beacon" and (lamp.Position-pos).Magnitude<20 and wantLamp(lamp) then return true end
 end
 return false
end
-- The drag path for a final catch. from = where the Night Caller stood (or the victim's own spot). The body goes
-- start -> start + D: toward and past him when the AI drags them (he walks backwards with them), away from him when the
-- mist takes them (Hunter mode, bleed-out). Dry, walkable, behind no wall, preferably dark and off the street.
local function dragPath(start,from,toward)
 local T=Config.Taken or {}
 local dist=T.Distance or 18
 local base=(if toward then from-start else start-from)*Vector3.new(1,0,1)
 if base.Magnitude<.5 then
  -- No Night Caller to pull toward: away from the nearest lit lamp, else any way.
  local best,bd
  for _,lamp in lampList do
   local d=(lamp.Position-start).Magnitude
   if d<60 and wantLamp(lamp) and (not bd or d<bd) then best,bd=lamp,d end
  end
  base=best and (start-best.Position)*Vector3.new(1,0,1) or Vector3.new(1,0,0)
  if base.Magnitude<.5 then base=Vector3.new(1,0,0) end
 end
 base=base.Unit
 local up=Vector3.new(0,1.5,0)
 local nav=town:FindFirstChild("Nav")
 local navList=nav and nav:GetChildren() or {}
 for _,scale in {1,.6,.3} do
  local choice,score
  for i,a in {0,25,-25,50,-50,80,-80,115,-115,150,-150,180} do
   local dir=CFrame.Angles(0,math.rad(a),0):VectorToWorldSpace(base)
   local goal=start+dir*dist*scale
   local g=floorY(goal,8)
   if not g or math.abs(g+3-start.Y)>7 then continue end
   local stand=Vector3.new(goal.X,g+3,goal.Z)
   local mid=start:Lerp(stand,.5)
   if wading(stand)>.05 or wading(mid)>.05 then continue end
   if not clear(start+up,stand+up) then continue end
   local s=i+(litNear(stand) and 6 or 0)
   -- Off the street (away from Nav points) reads as "into the fog".
   local near=math.huge
   for _,q in navList do if q:IsA("BasePart") then near=math.min(near,((q.Position-stand)*Vector3.new(1,0,1)).Magnitude) end end
   if near>14 then s-=2 end
   if not score or s<score then choice,score=stand-start,s end
  end
  if choice then return choice*Vector3.new(1,0,1) end
 end
 return Vector3.zero
end
-- The final catch: Status "Taken" while the body is dragged off for Config.Taken.Duration s, then gone ("Out").
local taking=0
local function take(p,e,from,toward)
 local T=Config.Taken or {}
 local duration,hold=T.Duration or 4.2,T.Hold or .9
 local r,h=e.root,e.hum
 local start=r.Position
 local D=dragPath(start,from,toward)
 status(p,"Taken")
 r.Anchored=true
 if h then h.WalkSpeed=0 h.AutoRotate=false end
 local t0=now()
 p:SetAttribute("TakenFrom",from)
 p:SetAttribute("TakenTo",from+D)
 p:SetAttribute("TakenStart",start)
 p:SetAttribute("TakenAt",t0)
 p:SetAttribute("DownAt",nil)
 taking+=1
 task.spawn(function()
  local first=r.CFrame
  local face=D.Magnitude>.5 and -D.Unit or (first.LookVector*Vector3.new(1,0,1)).Unit
  if face~=face then face=Vector3.new(0,0,-1) end
  local turned=CFrame.lookAt(start,start+face)
  local y=start.Y
  while crew[p]==e and e.status=="Taken" and r.Parent do
   local el=now()-t0
   if el>=duration then break end
   if el<hold then
    -- The grab: the body turns away from the pull (it is about to be dragged feet first).
    r.CFrame=first:Lerp(turned,math.clamp(el/(hold*.7),0,1))
   else
    local f=math.clamp((el-hold)/math.max(.1,duration-hold),0,1)
    local k=(1-math.cos(math.pi*f))/2
    local pos=start+D*k
    local g=floorY(pos,6)
    if g then y+=((g+3)-y)*.35 end
    r.CFrame=CFrame.lookAt(Vector3.new(pos.X,y,pos.Z),Vector3.new(pos.X,y,pos.Z)+face)
   end
   Run.Heartbeat:Wait()
  end
  taking-=1
  if crew[p]==e and e.status=="Taken" then
   status(p,"Out")
   -- A long, far cry as the mist closes over them.
   if ai and ai.cry then ai:cry("Taken",0,true) end
  end
 end)
 return D
end
-- First catch (Down): collapse and crawl. Second catch: taken into the fog. Returns what happened, or nil.
-- from = where the Night Caller stands (defaults to the AI token or the Night Caller player).
local function catch(p,from)
 if not playRoot(p) then return nil end
 local e=crew[p]
 if e.vent or now()<e.safe or e.role=="Keeper" then return nil end
 -- How it happened, for the Results tip.
 do
  local pos=e.root.Position
  local alone=true
  for o,f in crew do
   local q=o~=p and f.role~="Keeper" and f.status=="Playing" and playRoot(o)
   if q and (q.Position-pos).Magnitude<45 then alone=false break end
  end
  e.lastCatch={hiding=e.hiding~=nil,running=e.running and e.root.AssemblyLinearVelocity.Magnitude>2,light=p:GetAttribute("LightOn")==true,
   alone=alone,wet=wading(pos)>((Config.Wade or {}).Depth or .6)}
  stat(p,"caught")
  if keeperPlayer then stat(keeperPlayer,"takes") end
 end
 if e.hiding then unhide(p) end
 local position=e.root.Position
 local final=e.used
 local kr=keeperPlayer and playRoot(keeperPlayer)
 from=typeof(from)=="Vector3" and from or (kr and kr.Position) or ai.token.Position
 signal:FireClient(p,"Caught",final)
 fireAll("Captured",p,position)
 Analytics.event(p,"Caught",night:GetAttribute("Power") or 0,{District=night:GetAttribute("Power") or 0,Second=e.used})
 if final then
  Analytics.finish(p,"Out",{District=night:GetAttribute("Power") or 0})
  -- The AI drags them toward and past where he stood; in Hunter mode the mist pulls them away from the player.
  local D=take(p,e,from,not keeperPlayer)
  send(p.DisplayName.." was dragged into the mist")
  return {final=true,start=position,from=from,to=from+D}
 end
 e.used=true
 status(p,"Down")
 -- Down: collapsed on the ground and crawling (Bodies.client poses it); a teammate can help them up.
 e.root.Anchored=false
 e.hum.Sit=false
 e.hum.AutoRotate=true
 e.hum.JumpPower=0 e.hum.JumpHeight=0
 e.hum.WalkSpeed=(Config.Crawl or {}).Speed or 2.5
 p:SetAttribute("DownAt",now())
 p:SetAttribute("StoodAt",nil)
 local help=Instance.new("ProximityPrompt")
 help.Name="Rescue"
 help.ObjectText=p.DisplayName
 help.ActionText="Help up"
 help.MaxActivationDistance=9
 help.HoldDuration=2
 help.RequiresLineOfSight=false
 help.Parent=e.root
 e.rescue=help
 kit:down(p)
 local R=Config.Rescue or {}
 e.untilTime=now()+(night:GetAttribute("Roster")==1 and (R.Solo or 5) or (R.Window or 50))
 p:SetAttribute("Deadline",e.untilTime)
 listen(help,function(other)
  local r=playRoot(other)
  local o=crew[other]
  if crew[p]==e and e.status=="Down" and not e.carriedBy and r and not o.hiding and not o.vent and not o.monitor and not o.carry and o.role~="Keeper" and (r.Position-e.root.Position).Magnitude<10 and clear(r.Position,e.root.Position) then
   stand(p)
   Progress.add(other,"TotalRescues")
   stat(other,"rescues")
  end
 end)
 send(p.DisplayName.." is down  •  Help them up")
 return {final=false,start=position,from=from}
end
ai=Keeper.new(town,night,sense,catch,passDoor,clear)
ai.hideUse=hideUse
ai.smash=Breach.pane
-- Furniture somebody opened (Supplies): he may come to look at it.
do
 local folder=town:FindFirstChild("Searchables")
 for _,m in folder and folder:GetChildren() or {} do
  m:GetAttributeChangedSignal("Open"):Connect(function()
   if not active or m:GetAttribute("Open")~=true then return end
   local at=m:GetPivot().Position
   local best,bd
   for p in crew do
    local r=sense(p)
    local d=r and (r.Position-at).Magnitude
    if d and d<16 and (not bd or d<bd) then best,bd=r.Position,d end
   end
   if best then ai:trace(best,at) end
  end)
 end
end
Breach.ai=ai
kit=require(script.Parent:WaitForChild("Survival")).new({
 crew=crew,doors=doors,town=town,night=night,signal=signal,ai=ai,root=playRoot,clear=clear,blockers=blockers,
 noise=noise,cloak=cloak,listen=listen,keeper=function() return keeperPlayer end,
 enabled=not hook or workspace:GetAttribute("SurvivalTest")==true,
})
-- The Night Caller player strikes whatever is right in front of him: a window, or an ordinary shut door.
function Breach.strike(r)
 local eye=r.Position+Vector3.new(0,.6,0)
 local hit=workspace:Raycast(eye,r.CFrame.LookVector*7.5,blockers)
 if not hit then return false end
 for _,d in doors do
  if hit.Instance==d.panel and d.barricade then kit:push(d) return true end
  if hit.Instance==d.panel then return Breach.door(d,r.Position) end
 end
 return Breach.pane(hit.Instance,r.Position)
end
-- Hunter mode: the Night Caller player strikes and calls a Blackout ----------------------------------------
local function strike(p)
 local e=crew[p]
 local r=playRoot(p)
 if not r or e.role~="Keeper" or now()<(e.strikeAt or 0) or now()<(p:GetAttribute("BlindedUntil") or 0) then return end
 e.strikeAt=now()+1.5
 local best,dist=nil,5.5
 for o,f in crew do
  local s=playRoot(o)
  if s and f.role~="Keeper" and not f.hiding and not f.vent and (o:GetAttribute("FieldRoom") or "")=="" then
   local v=s.Position-r.Position
   local d=v.Magnitude
   if d<=dist and math.abs(v.Y)<4.5 and (d<1.5 or r.CFrame.LookVector:Dot(v.Unit)>.35) and clear(r.Position,s.Position) then best,dist=o,d end
  end
 end
 -- Every strike is a visible lunge (a miss reads clearly); a hit becomes a grab, and he is held until it ends.
 local L=Config.Lunge or {}
 local aim=best and playRoot(best)
 ai:act("Lunge",aim and aim.Position or r.Position+r.CFrame.LookVector*5,L.Show or .45)
 if hook then table.insert(hook.log,{"Strike",best}) end
 if not best then Breach.strike(r) return end
 local info=catch(best,r.Position)
 if not info then return end
 local grab=L.Grab or .9
 e.holdUntil=now()+.2+grab
 local round=generation
 task.delay(.2,function()
  if round==generation then ai:act("Grab",info.start,grab) end
 end)
end
local function blackout(p)
 local r=playRoot(p)
 if not r or crew[p].role~="Keeper" or now()<(p:GetAttribute("BlackoutAt") or 0) or now()<(p:GetAttribute("BlindedUntil") or 0) then return end
 p:SetAttribute("BlackoutAt",now()+(night:GetAttribute("BlackoutCooldown") or Config.BlackoutCooldown))
 fireAll("Blackout",r.Position)
 local spots={}
 for o,f in crew do
  local s=playRoot(o)
  if f.role~="Keeper" and f.status=="Playing" and not f.vent and (o:GetAttribute("FieldRoom") or "")=="" then
   f.blackoutUntil=now()+4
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
  -- Revealed falls back to false in the round loop once blackoutUntil passes.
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
 local bay=p:GetAttribute("Bay")
 if action=="Sprint" then
  if type(a)=="boolean" and playRoot(p) and not e.hiding then e.running=a end
 elseif action=="Fuse" then
  if e and type(b)=="number" then fuseAnswer(p,a,b) end
 elseif action=="Unhide" then
  if e and e.hiding then unhide(p) end
 elseif action=="Light" then
  if type(a)=="boolean" and playRoot(p) and not e.vent then p:SetAttribute("LightOn",a and e.battery>0) end
 elseif action=="Ping" then
  local r=playRoot(p)
  if not r or e.role=="Keeper" or typeof(a)~="Instance" or not a:IsA("BasePart") or now()<(e.pingAt or 0) then return end
  local ok=false
  for _,g in pingable do if a.Parent==g then ok=true end end
  if not ok or (a.Position-r.Position).Magnitude>45 then return end
  e.pingAt=now()+4
  fireAll("Ping",a,p)
 elseif action=="StartRound" then
  if bay and bay==a and Depot.isHost(p,bay) and night:GetAttribute("Phase")=="Lobby" then requests[p]=bay end
 elseif action=="LeaveCircle" then
  if bay and bay==a then
   requests[p]=nil
   Depot.leave(p,true)
  end
 elseif action=="Vote" then
  if bay and (a=="Classic" or a=="Hunter") then p:SetAttribute("Vote",a) end
 elseif action=="Difficulty" then
  if bay and (a=="Normal" or a=="Nightmare") then p:SetAttribute("DiffVote",a) end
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
local function prepare(c,h)
 h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 h:SetStateEnabled(Enum.HumanoidStateType.Jumping,false)
 h.JumpPower=0 h.JumpHeight=0 h.WalkSpeed=Config.Move.Walk
 local function assign(o)
  if o:IsA("BasePart") then o.CollisionGroup="Travelers" end
 end
 c.DescendantAdded:Connect(assign)
 for _,o in c:GetDescendants() do assign(o) end
end
-- Spawn in the aisle facing the two circles. Waiting players may use the depot during a local round.
local spawning={}
local function spawnLobby(p)
 spawning[p]=true
 local ok=pcall(function() p:LoadCharacterAsync() end)
 local c=p.Character
 local h=ok and c and c:WaitForChild("Humanoid",8)
 if not h or h.Health<=0 or not c.Parent or not p.Parent then
  task.wait(2)
  spawning[p]=nil
  return
 end
 prepare(c,h)
 local floor=lobbyRoom.Floor
 local i=table.find(waiting,p) or 1
 c:PivotTo(floor.CFrame*CFrame.new(((i-1)%6-2.5)*3.6,floor.Size.Y/2+3,3.65-math.floor((i-1)/6)%2*1.45))
 p:SetAttribute("InDepot",true)
 spawning[p]=nil
 h.Died:Once(function()
  if p.Character==c then p:SetAttribute("InDepot",nil) end
 end)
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
  thirdPerson(p,true)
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
-- Tonight's twist: Config.Modifier forces one ("None" = none); otherwise ModifierChance of a random one.
local function pickModifier()
 local forced=Config.Modifier
 if forced=="None" then return "" end
 if type(forced)=="string" and table.find(Config.Modifiers,forced) then return forced end
 if math.random()<(Config.ModifierChance or .5) then return Config.Modifiers[math.random(#Config.Modifiers)] end
 return ""
end
-- Results screen: what you did tonight and one tip for next time (player attr NightSummary, JSON).
local Http=game:GetService("HttpService")
local function nightTip(e,outcome)
 local s,c=e.stats or {},e.lastCatch
 if e.role=="Keeper" then
  return (s.takes or 0)==0 and "Blackout shows everyone near you. Use it, then strike from the dark." or "Call throws a voice. Use it to pull them out of hiding."
 end
 if outcome=="Escaped" then
  if (s.caught or 0)>0 then return "You made it. Hide sooner when the heartbeat rises." end
  return "Clean escape. Try Nightmare for a real scare."
 end
 if c then
  if c.bled then return "Down? Crawl toward your team. They have "..((Config.Rescue or {}).Window or 50).." s to help you up." end
  if c.hiding then return "He saw you hide. Break his line of sight first, then hide." end
  if c.running then return "Sprinting is loud. Walk when he's near." end
  if c.wet then return "The river is slow and loud. Cross at the bridges when he's close." end
  if c.light then return "Your light gives you away. Switch it off when he's close." end
  if c.alone then return "Stick together: a teammate can help you up when you're down." end
 end
 local power=night:GetAttribute("Power") or 0
 if power>=3 then return "With all three districts lit, run straight for the bus." end
 if (s.boxes or 0)==0 then return "Follow the gold marker: it always points to the next fuse box." end
 return "Split up to fix fuse boxes faster, then meet at the relay."
end
local function publishSummary(p,e)
 local outcome=e.status=="Escaped" and "Escaped" or (e.status=="Taken" or p:GetAttribute("TakenAt")) and "Taken" or "Missed"
 local s=e.stats or {}
 local data={role=e.role,outcome=outcome,boxes=s.boxes or 0,relays=s.relays or 0,rescues=s.rescues or 0,keys=s.keys or 0,
  caught=s.caught or 0,takes=s.takes or 0,survived=math.max(0,math.floor((e.endAt or now())-nightStart)),tip=nightTip(e,outcome)}
 local ok,text=pcall(function() return Http:JSONEncode(data) end)
 if ok then p:SetAttribute("NightSummary",text) end
end
local function begin(group,mode,level)
 generation+=1
 escapeCount=0
 climaxed,tripAt,tripped=false,nil,false
 table.clear(hideUse)
 for _,d in doors do setDoor(d,false,true) end
 Breach.reset()
 lockAll(true)
 local n=#group
 local difficulty=(Config.Difficulty=="Normal" or Config.Difficulty=="Nightmare") and Config.Difficulty or level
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
 Castle.reset()
 night:SetAttribute("Roster",n)
 night:SetAttribute("Round",generation)
 night:SetAttribute("Escaped",0)
 night:SetAttribute("RiderCount",0)
 night:SetAttribute("CallerStyle","")
 night:SetAttribute("Desperation",0)
 night:SetAttribute("OpeningAt",nil)
 night:SetAttribute("Opening",Opening.roll())
 night:SetAttribute("StalkResult","")
 phase("Starting",12)
 local chosen=mode=="Hunter" and math.random(n) or 0
 keeperPlayer=nil
 for k,p in group do
  p:SetAttribute("InDepot",nil)
  local role=k==chosen and "Keeper" or "Survivor"
  if role=="Keeper" then keeperPlayer=p end
  crew[p]={player=p,status="Loading",used=false,safe=0,energy=100,running=false,noise=0,battery=startCharge,keys={},role=role,
   stats={boxes=0,relays=0,rescues=0,keys=0,caught=0,takes=0}}
  reset(p)
  p:SetAttribute("Battery",math.floor(startCharge*10)/10)
  p:SetAttribute("Role",role)
  p:SetAttribute("Status","Loading")
  p:SetAttribute("Energy",100)
  task.spawn(spawnPlayer,p,k,generation)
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
 nightStart=now()
 night:SetAttribute("OpeningAt",nightStart)
 phase("Night",Config.Round)
 kit:start()
 local roster={}
 for p in crew do table.insert(roster,p) end
 Analytics.roundStart(roster,{Mode=mode,Difficulty=difficulty,Modifier=modifier,Players=n})
 if not keeperPlayer then
  ai:start(crew)
  Opening.begin(ai,crew,night,nightStart)
 end
 local move=Config.Move
 local last=now()
 local senseAt=nil
 while active do
  local t=now()
  local dt=math.min(t-last,.4) last=t
  kit:step(t)
  if Castle.on and t>=(Castle.tickAt or 0) then Castle.tickAt=t+1 Castle.tick(t) end
  local free,down=0,0
  -- Batteries drain at half rate until the first district has power again.
  local drain=Config.Battery.DrainPerSecond*((night:GetAttribute("Power") or 0)>=1 and 1 or .5)
  local hunterSpeed=hunterScale*(climaxed and 1.1 or 1)
  if tripAt and not tripped and t>=tripAt then
   if not trip() then tripAt=t+5 end
  end
  local kr=keeperPlayer and playRoot(keeperPlayer)
  local reveal=Config.Reveal or {}
  -- Hunter mode: every Sense.Every s the Night Caller player senses every survivor in the open for Sense.Show s.
  -- Survivors are told (Signal "Sensed"); hiding players are never sensed.
  local sense=Config.Sense or {}
  local pulse=false
  if kr then
   senseAt=senseAt or t+(sense.Every or 10)
   if t>=senseAt then
    senseAt=t+(sense.Every or 10)
    pulse=true
    night:SetAttribute("SenseAt",t)
    signal:FireClient(keeperPlayer,"Sense")
   end
  else senseAt=nil end
  for p,e in crew do
   -- In the attic or cellar nobody can sense or see them, just as in a hiding place.
   local unseen=e.hiding~=nil or e.vent~=nil or (p:GetAttribute("FieldRoom") or "")~=""
   if pulse and e.role~="Keeper" and not unseen and (e.status=="Playing" or e.status=="Down") then
    e.senseUntil=t+(sense.Show or 2)
    signal:FireClient(p,"Sensed")
   end
   local sensed=kr~=nil and e.role~="Keeper" and not unseen and t<(e.senseUntil or 0)
    and (e.status=="Playing" or e.status=="Down")
   if p:GetAttribute("Sensed")~=sensed then p:SetAttribute("Sensed",sensed) end
   local r=playRoot(p)
   -- A mini-game ends if they walk off, hide, go down or leave it open far too long.
   if e.fuse and (not r or e.hiding or (r.Position-e.fuse.part.Position).Magnitude>((Config.Fuse or {}).Reach or 13)+4
    or t-e.fuse.at>90) then endFuse(p,e) end
   if r then
    if e.role~="Keeper" then free+=1 end
    local moving=r.AssemblyLinearVelocity.Magnitude>2
    local sprint=e.running and not e.tired and not e.hiding and not e.carry and not e.vent
    -- Wading the river: slow (x0.55; the Night Caller player x0.7) and loud (noise climbs to 0.7 while moving).
    local wade=Config.Wade or {}
    local wet=not e.hiding and wading(r.Position)>(wade.Depth or .6)
    if p:GetAttribute("Wading")~=wet then p:SetAttribute("Wading",wet) end
    if e.breath then
     e.energy=math.max(0,e.energy-dt*10)
    elseif sprint and moving then
     e.energy=math.max(0,e.energy-dt*move.Drain)
     if e.energy<=0 then e.tired=true e.running=false end
    else
     e.energy=math.min(100,e.energy+dt*move.Regen)
     if e.energy>=move.Recover then e.tired=false end
    end
    local dazed=e.role=="Keeper" and t<(p:GetAttribute("BlindedUntil") or 0) and ((Config.Flash or {}).Slow or .35) or 1
    e.hum.WalkSpeed=dazed*(if e.hiding or e.vent or t<(e.holdUntil or 0) then 0 elseif e.carry then 10 elseif e.role=="Keeper" then (sprint and move.KeeperSprint or move.KeeperWalk)*hunterSpeed else (sprint and move.Sprint or move.Walk))
     *(wet and (e.role=="Keeper" and (wade.Keeper or .7) or (wade.Player or .55)) or 1)
    -- Jumping: standing survivors hop low obstacles; landing after a moment in the air is heard.
    local jump=Config.Jump or {}
    local hop=if e.role=="Keeper" or e.hiding or e.vent or e.carry or t<(e.holdUntil or 0) then 0 else (jump.Height or 0)
    if e.hum.JumpHeight~=hop then
     e.hum.JumpHeight=hop
     e.hum.JumpPower=math.sqrt(2*workspace.Gravity*hop)
    end
    if e.hum.FloorMaterial==Enum.Material.Air then
     e.airSince=e.airSince or t
    elseif e.airSince then
     if t-e.airSince>.3 then noise(p,jump.Noise or .35) end
     e.airSince=nil
    end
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
    -- Hunter mode: sprinting survivors show through walls for the Night Caller player from far off (Reveal.Run);
    -- wading or loud ones only near him (Reveal.Range).
    if kr and e.role~="Keeper" and not unseen then
     local d=(r.Position-kr.Position).Magnitude
     if (sprint and moving and d<=(reveal.Run or 400))
      or (((wet and moving) or level>=(reveal.Level or .6)) and d<=(reveal.Range or 70)) then
      e.revealUntil=t+(reveal.Noise or 2.5)
     end
    end
   elseif e.status=="Down" then
    -- Crawling: slow, slower still in water; no sprinting.
    if e.hum and e.root and e.root.Parent then
     local wet=wading(e.root.Position)>((Config.Wade or {}).Depth or .6)
     e.hum.WalkSpeed=((Config.Crawl or {}).Speed or 2.5)*(wet and ((Config.Wade or {}).Player or .55) or 1)
     if p:GetAttribute("Wading")~=wet then p:SetAttribute("Wading",wet) end
    end
    e.noise=math.max(0,e.noise-dt*.22)
    if p:GetAttribute("Noise")~=math.floor(e.noise*100+.5)/100 then p:SetAttribute("Noise",math.floor(e.noise*100+.5)/100) end
    if t>=e.untilTime then
     -- Nobody came: alone you get back up; otherwise the mist takes you.
     if n==1 then stand(p) free+=1
     elseif e.root and e.root.Parent then
      if e.lastCatch then e.lastCatch.bled=true end
      Analytics.finish(p,"Out",{District=night:GetAttribute("Power") or 0})
      take(p,e,e.root.Position,false)
      send(p.DisplayName.." was taken by the mist")
     else status(p,"Out") end
    else down+=1 end
   elseif e.status=="Loading" then
    status(p,"Out")
   end
   -- Revealed (Hunter mode): a Blackout (4 s) or noise near the Night Caller player.
   local shown=e.role~="Keeper" and e.status=="Playing" and not e.vent and (p:GetAttribute("FieldRoom") or "")==""
    and (t<(e.revealUntil or 0) or t<(e.blackoutUntil or 0))
   if p:GetAttribute("Revealed")~=shown then p:SetAttribute("Revealed",shown) end
  end
  night:SetAttribute("Alive",free)
  night:SetAttribute("Escaped",escapeCount)
  -- A body being dragged off is seen through to the end before the round closes.
  if (t>=night:GetAttribute("Ends") or (free==0 and (n>1 or down==0))) and taking<=0 then break end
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
    -- At a run he goes straight through a shut door; walking, he opens it.
    local rush=r.AssemblyLinearVelocity*Vector3.new(1,0,1)
    passDoor(r.Position,true,crew[keeperPlayer].running and rush.Magnitude>15 and r.Position+rush.Unit*9 or nil)
   else
    -- The Night Caller player left or fell: the night carries on with the usual stalker.
    if keeperPlayer.Parent then thirdPerson(keeperPlayer,false) end
    keeperPlayer=nil
    ai:start(crew)
    send("Something else is still out there in the fog…")
   end
  else
   if not Opening.step(t,dt) then ai:step(t,dt) end
  end
  task.wait(.075)
 end
 active=false
 kit:stop()
 Opening.stop()
 ai:stop()
 board.Use.Enabled=false
 if night:GetAttribute("Mode")=="Hunter" then night:SetAttribute("Winner",escapeCount>0 and "Survivors" or "Keeper") end
 for p,e in crew do
  publishSummary(p,e)
  if e.hiding then unhide(p) end
  if e.status~="Escaped" then
   -- The bus left without them (climax) or the night simply ran out.
   if e.status=="Playing" or e.status=="Down" then Analytics.finish(p,climaxed and "Lost" or "NightOver",{District=night:GetAttribute("Power") or 0}) end
   status(p,"Out")
  end
  p:SetAttribute("Walkie",false)
  p:SetAttribute("LightOn",false)
  p:SetAttribute("Revealed",false)
  p:SetAttribute("Sensed",false)
  p:SetAttribute("Wading",false)
  if p.Parent then thirdPerson(p,false) end
 end
 table.clear(crew)
 keeperPlayer=nil
 night:SetAttribute("Escaped",escapeCount)
 night:SetAttribute("RiderCount",escapeCount)
 night:SetAttribute("Climax",false)
 night:SetAttribute("Modifier","")
 night:SetAttribute("Opening","")
 night:SetAttribute("OpeningAt",nil)
 night:SetAttribute("FirstFuse","")
 phase("Results",Config.Results)
 task.wait(Config.Results)
 for _,p in group do
  if p.Parent then reset(p) p:SetAttribute("Status","Waiting") end
 end
end
-- Supplies (server only): other scripts hand a standing survivor something. True only if it was actually given.
do
 local grant=Instance.new("BindableFunction")
 grant.Name="GrantSupply"
 grant.OnInvoke=function(p,kind)
  local e=typeof(p)=="Instance" and crew[p]
  if not e or e.role=="Keeper" or not playRoot(p) then return false end
  if kind=="Battery" then
   if e.battery>=Config.Battery.Max then return false end
   e.battery=math.min(Config.Battery.Max,e.battery+50)
   p:SetAttribute("Battery",math.floor(e.battery*10)/10)
   return true
  elseif kind=="Walkie" then
   if p:GetAttribute("Walkie") then return false end
   p:SetAttribute("Walkie",true)
   return true
  elseif kind=="Stamina" then
   if e.energy>=100 and not e.tired then return false end
   e.energy=100
   e.tired=false
   p:SetAttribute("Energy",100)
   return true
  elseif kind=="Safe" then
   local untilTime=now()+10
   if e.safe>=untilTime then return false end
   e.safe=untilTime
   return true
  elseif kind=="Kit" then
   return kit:restock(p)
  elseif kind=="Vault" then
   if e.carry or e.monitor or e.vent then return false end
   -- Vault.server asks before every vault: charged like a sprint.
   local m=Storage:FindFirstChild("Vaulting")
   local cost=m and require(m).Cost
   if not cost or e.hiding or e.tired or e.energy<cost then return false end
   e.energy-=cost
   if e.energy<=0 then e.tired=true e.running=false end
   p:SetAttribute("Energy",math.floor(e.energy))
   return true
  end
  return false
 end
 grant:SetAttribute("Vault",true)
 grant.Parent=script
 -- Exploration items (Field.server). Returns true only if it did something.
 --   "Flash", Vector3   a flashbang burst there: blinds the Night Caller (AI: token attr BlindedUntil; player: player attr
 --                      BlindedUntil, server time)
 --   "Pick", panel      unlocks the ordinary locked door they are standing at, for everyone
 --   "Reward", nil      Config.Reward battery for every standing survivor
 local field=Instance.new("BindableFunction")
 field.Name="FieldAction"
 local acts={}
 function acts.Flash(p,r,at)
  local F=Config.Flash
  if typeof(at)~="Vector3" or at~=at or (at-r.Position).Magnitude>F.Range then return false end
  local kr=keeperPlayer and playRoot(keeperPlayer)
  if keeperPlayer and not kr then return false end
  local spot=kr and kr.Position or ai.token.Position
  local from=at+Vector3.new(0,.8,0)
  if (spot-at).Magnitude>F.Radius or not (clear(from,spot) or clear(from,spot+Vector3.new(0,2.5,0))) then return false end
  if not kr then return ai:blind(now(),F.Stun,at) end
  if now()<(keeperPlayer:GetAttribute("BlindedUntil") or 0)+F.Rest then return false end
  keeperPlayer:SetAttribute("BlindedUntil",now()+F.Stun)
  ai:act("Flinch",at,F.Stun)
  return true
 end
 function acts.Pick(p,_,panel)
  if typeof(panel)~="Instance" or not panel:IsA("BasePart") then return false end
  for _,d in doors do
   if d.panel~=panel then continue end
   if not d.lockId or unlocked[d.lockId] or d.room or d.bolt or d.broken or not canUse(p,panel) then return false end
   unlock(d.lockId)
   noise(p,.2)
   send(p.DisplayName.." picked the "..d.lockId.." lock")
   return true
  end
  return false
 end
 function acts.Reward()
  local any=false
  for p,e in crew do
   if e.role=="Keeper" or not playRoot(p) or e.battery>=Config.Battery.Max then continue end
   e.battery=math.min(Config.Battery.Max,e.battery+Config.Reward)
   p:SetAttribute("Battery",math.floor(e.battery*10)/10)
   any=true
  end
  return any
 end
 field.OnInvoke=function(p,action,target)
  local e=typeof(p)=="Instance" and crew[p]
  local r=e and playRoot(p)
  local f=acts[action]
  if not f or not r or e.role=="Keeper" or e.hiding or e.carry or e.vent or e.monitor then return false end
  return f(p,r,target)==true
 end
 field.Parent=script
end
if hook then
 hook.log={}
 hook.kit=kit
 hook.crew,hook.waiting,hook.doors,hook.grid,hook.ai,hook.town,hook.night,hook.board=crew,waiting,doors,grid,ai,town,night,board
 hook.now,hook.playRoot,hook.catch,hook.stand,hook.status,hook.setDoor,hook.resetGrid=now,playRoot,catch,stand,status,setDoor,resetGrid
 hook.hide,hook.unhide,hook.sense,hook.noise,hook.unlock,hook.lockAll,hook.Progress=hide,unhide,sense,noise,unlock,lockAll,Progress
 hook.lamps,hook.powered,hook.wantLamp,hook.mark=lampList,powered,wantLamp,mark
 hook.wading,hook.grounded,hook.terrainReady,hook.blockers=wading,grounded,terrainReady,blockers
 hook.active=function() return active end
 hook.hideUse,hook.trip,hook.climax,hook.call,hook.resetPickups,hook.Analytics=hideUse,trip,climax,call,resetPickups,Analytics
 hook.tripAt=function(v) if v then tripAt=v end return tripAt end
 hook.keeper=function() return keeperPlayer end
 hook.take,hook.dragPath,hook.keyWhere,hook.placeName,hook.strike,hook.blackout=take,dragPath,keyWhere,placeName,strike,blackout
 hook.taking=function() return taking end
 hook.trigger=function(prompt,p) return handlers[prompt](p) end
 hook.Castle,hook.Breach,hook.Opening,hook.passDoor=Castle,Breach,Opening,passDoor
 hook.remote=function(p,...) return onSignal(p,...) end
 hook.survival=kit
 hook.ready=true
end
terrainReady(60)
if Departures.reserved then
 phase("Boarding",0)
 local group,mode,level=Departures.arrivals(waiting)
 if group then begin(group,mode,level) end
 Departures.send(table.clone(waiting))
end
phase("Lobby",0)
-- The host pressed Start. Exactly that group gets BoardedAt (server time) and Departing; their bus pulls out on their
-- screens for Config.Depart s, then they are transferred, or the night starts here.
local launching=false
local function launch(group,mode,level)
 local t=now()
 for _,p in group do
  p:SetAttribute("TravelError",nil)
  p:SetAttribute("Departing",true)
  p:SetAttribute("BoardedAt",t)
 end
 task.wait(Config.Depart)
 local list={}
 for _,p in group do if p.Parent then table.insert(list,p) end end
 if #list<Config.HunterMinPlayers and mode=="Hunter" then mode="Classic" end
 if Departures.public then
  Departures.send(list,mode,level)
  return
 end
 for _,p in list do p:SetAttribute("Departing",nil) end
 if #list>0 then
  begin(list,mode,level)
  phase("Lobby",0)
 end
 launching=false
end
while true do
 for _,p in waiting do
  if p:GetAttribute("Status")=="Waiting" and not p:GetAttribute("InDepot") and not spawning[p] and not p:GetAttribute("Departing") then
   task.spawn(spawnLobby,p)
  end
 end
 Depot.update(waiting)
 for host,id in requests do
  if launching or night:GetAttribute("Phase")~="Lobby" then break end
  local group,mode,level=Depot.board(host,id)
  if group then
   launching=not Departures.public
   task.spawn(launch,group,mode,level)
  end
 end
 table.clear(requests)
 task.wait(.1)
end
