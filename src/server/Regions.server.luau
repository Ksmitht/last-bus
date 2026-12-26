-- Regions owns travel, road closures, emergency fixtures and the timed event clock.
-- Rounds, Keeper, Graphics and Score read Night.RegionEvent and retain their usual state.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local ServerStorage=game:GetService("ServerStorage")
local Run=game:GetService("RunService")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Rules=require(script.Parent:WaitForChild("RegionRules"))
local town=workspace:WaitForChild("Briar Glen")
local regions=town:WaitForChild("Expansion"):WaitForChild("Regions")
local notice=Instance.new("RemoteEvent")
notice.Name="RegionNotice"
notice.Parent=night
local hooked=Run:IsStudio() and workspace:GetAttribute("LastBusTest")
local rng=Random.new()
local function now() return workspace:GetServerTimeNow() end
local function tell(p,text) if p.Parent then notice:FireClient(p,text) end end
local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function below(pos) return pos.Y< -100 end
local function caller() return town.Marks:FindFirstChild("Presence") or workspace:FindFirstChild("Presence") end
local function closeBy(pos,radius)
 local token=caller()
 if token and token:GetAttribute("Mode")~="Quiet" and (pos-token.Position).Magnitude<radius then return true end
 return false
end

-- Cache only the authored interaction points. Nothing scans the town on a heartbeat.
local stash=Instance.new("Folder")
stash.Name="RegionProps"
stash.Parent=ServerStorage
local props,lights,pools,spots,pairsById,entrances={},{},{},{},{},{}
local bus
for _,part in regions:GetDescendants() do
 if part:IsA("Model") and (part.Name=="Blockade" or part.Name=="FalseBus") then
  local cf,size=part:GetBoundingBox()
  local item={model=part,home=part.Parent,variant=part:GetAttribute("Variant"),cf=cf,half=size*.5}
  if part.Name=="FalseBus" then
   bus=item
   for _,o in part:GetDescendants() do
    if o:IsA("Seat") or o:IsA("VehicleSeat") then o.Disabled=true end
    if o:IsA("ProximityPrompt") then o.Enabled=false end
   end
  end
  table.insert(props,item)
  part.Parent=stash
 elseif part:IsA("BasePart") then
  if part.Name=="Emergency" then
   table.insert(lights,{part=part,light=part:FindFirstChildWhichIsA("PointLight"),color=part.Color,material=part.Material})
  elseif part.Name=="Danger" then
   table.insert(pools,part)
  elseif part.Name=="Gate" or part.Name=="Aid" or part.Name=="Loot" then
   local use=part:FindFirstChild("Use")
   if not use or not use:IsA("ProximityPrompt") then continue end
   use.Enabled=false
   local s={part=part,use=use,landing=part:GetAttribute("Landing"),id=part:GetAttribute("Link")}
   spots[part]=s
   if part.Name=="Gate" and type(s.id)=="string" and typeof(s.landing)=="CFrame" then
    pairsById[s.id]=pairsById[s.id] or {}
    table.insert(pairsById[s.id],s)
   end
  end
 end
end
for id,pair in pairsById do
 if #pair~=2 then warn("Last Bus unpaired passage",id) continue end
 for i,s in pair do
  s.other=pair[3-i]
  s.into=not below(s.landing.Position) and below(s.other.landing.Position)
  if s.into then
   s.closedOn=s.part:GetAttribute("ClosedOn") or s.other.part:GetAttribute("ClosedOn")
   table.insert(entrances,s)
  end
 end
end
table.sort(entrances,function(a,b) return a.id<b.id end)

local function inside(item,pos,margin)
 local q,h=item.cf:PointToObjectSpace(pos),item.half
 return math.abs(q.X)<=h.X+margin and math.abs(q.Y)<=h.Y+margin and math.abs(q.Z)<=h.Z+margin
end
-- Don't materialize solid scenery around a character, a crawling teammate or the Caller.
local function clear(item)
 for _,p in Players:GetPlayers() do
  local r=root(p)
  if r and inside(item,r.Position,5) then return false end
 end
 local token=caller()
 return not (token and token:GetAttribute("Mode")~="Quiet" and inside(item,token.Position,4))
end
local function show(item,on)
 if not on then item.model.Parent=stash return false end
 if item.model.Parent==item.home then return true end
 if not clear(item) then return false end
 item.model.Parent=item.home
 return true
end
local function emergency(on)
 for _,item in lights do
  item.part.Material=on and Enum.Material.Neon or item.material
  item.part.Color=on and item.light and item.light.Color or item.color
  if item.light then item.light.Enabled=on end
 end
end

local round,map,live,final=nil,"Briar Glen",false,false
local event,expires,nextAt,deck="",0,math.huge,{}
local visits,rest,pressed,claimed,fooled={},{},{},{},{}
local function routes()
 local closed=Rules.closures(entrances,map)
 for part,s in spots do
  -- Every underground way out remains open, including the reverse of a closed entrance.
  s.use.Enabled=live and (part.Name~="Gate" or (s.other~=nil and (not s.into or not closed[s.id])))
 end
 for _,item in props do
  if item~=bus and item.variant~="Quake" then show(item,live and not final and item.variant==map) end
 end
end

local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.RespectCanCollide=true
walls.IgnoreWater=true
local function reachable(r,s)
 if not s.use.Enabled or not s.part:IsDescendantOf(regions) then return false end
 local delta=s.part.Position-r.Position
 local d=delta.Magnitude
 if not (d<=math.min(14,s.use.MaxActivationDistance+1.5)) then return false end
 if d<.1 then return true end
 local hit=workspace:Raycast(r.Position,delta,walls)
 return not hit or hit.Instance==s.part or d-hit.Distance<1.25
end
local function move(p,r,landing)
 if workspace.StreamingEnabled then
  task.spawn(function() pcall(function() p:RequestStreamAroundAsync(landing.Position,3) end) end)
 end
 r.AssemblyAngularVelocity=Vector3.zero
 r.AssemblyLinearVelocity=Vector3.zero
 p.Character:PivotTo(landing*r.CFrame:ToObjectSpace(p.Character:GetPivot()))
end
local function leave(p,t)
 visits[p]=nil
 rest[p]=t+Rules.rest
 if p:GetAttribute("FieldRoom")=="Underground" then
  p:SetAttribute("FieldRoom","")
  p:SetAttribute("FieldLeave",0)
 end
end
local function enter(p,s,t)
 local v={surface=s,deadline=t+Rules.air,hurt=0,warned=0}
 visits[p]=v
 p:SetAttribute("FieldLeave",v.deadline)
 p:SetAttribute("FieldRoom","Underground")
 return v
end
local function travel(p,r,s,t)
 local to=s.other.landing
 local v=visits[p]
 local destination=s.part:GetAttribute("Destination") or "Passage"
 if s.into then
  if p:GetAttribute("BusKey") then tell(p,"The bus key must stay above ground.") return false end
  if final or night:GetAttribute("Climax") then tell(p,"Last call • Stay above ground.") return false end
  if v or t<(rest[p] or 0) then tell(p,"Catch your breath before going back down.") return false end
  if closeBy(r.Position,30) then tell(p,"He is too close to open the hatch.") return false end
  enter(p,s,t)
  destination..=" • "..Rules.air.."s of air. Avoid the spills."
 elseif below(r.Position) and not below(to.Position) then
  leave(p,t)
  if closeBy(to.Position,30) then destination..=" • He is nearby!" end
 end
 move(p,r,to)
 tell(p,destination)
 return true
end

-- GrantSupply checks the actual round roster and owns battery, stamina, safety and radios.
local function grant(p,kind)
 local rounds=script.Parent:FindFirstChild("Rounds")
 local f=rounds and rounds:FindFirstChild("GrantSupply")
 if not f then return false end
 local ok,used=pcall(function() return f:Invoke(p,kind) end)
 return ok and used==true
end
local supplies={Stamina="Stamina restored",Safe="10s of safety",Walkie="Radio recovered",Battery="Flashlight recharged",Kit="Survival kit restocked"}
local function collect(p,part)
 local id=p.UserId
 claimed[id]=claimed[id] or {}
 local stock=claimed[id]
 if stock[part] then tell(p,"You already searched here.") return false end
 stock[part]=true -- Reserve before the yielding call.
 for _,kind in (part.Name=="Aid" and {"Stamina","Safe"} or {"Battery","Walkie","Kit","Stamina"}) do
  if not live or stock~=claimed[id] then return false end
  if grant(p,kind) then tell(p,supplies[kind]) return true end
 end
 stock[part]=nil
 tell(p,"Supplies full • Come back later.")
 return false
end
local function use(p,part)
 local t=now()
 if not live or night:GetAttribute("Phase")~="Night" or t<(pressed[p] or 0) then return false end
 pressed[p]=t+.25
 local r,s=root(p),spots[part]
 if not r or not s or p:GetAttribute("InDepot") or p:GetAttribute("Status")~="Playing"
  or p:GetAttribute("Role")=="Keeper" or p:GetAttribute("Hiding") or (p:GetAttribute("Fixing") or "")~=""
  or p:GetAttribute("Carrying") or p:GetAttribute("Venting") or p:GetAttribute("SecurityFeed")
  or t<(p:GetAttribute("VaultReadyAt") or 0) or (p:GetAttribute("FieldUse") or "")~="" or not reachable(r,s) then return false end
 local room=p:GetAttribute("FieldRoom") or ""
 if room~="" and room~="Underground" then return false end
 local h=p.Character:FindFirstChildOfClass("Humanoid")
 if not h or h.Health<=0 or h.Sit then return false end
 pressed[p]=t+.85
 if part.Name=="Gate" then return travel(p,r,s,t) end
 return collect(p,part)
end
for part,s in spots do s.use.Triggered:Connect(function(p) use(p,part) end) end

-- A visit has one air supply across all tunnels, including movement through internal gates.
local function surface(p,r,v,t,reason)
 local dest=v.surface.landing
 if closeBy(dest.Position,30) then
  for _,s in entrances do
   if not closeBy(s.landing.Position,30) then dest=s.landing break end
  end
 end
 move(p,r,dest)
 leave(p,t)
 if closeBy(dest.Position,30) then task.spawn(grant,p,"Safe") end
 tell(p,reason)
end
local function watch(p,r,t)
 local v=visits[p]
 local status=p:GetAttribute("Status")
 if not r or not below(r.Position) or p:GetAttribute("InDepot") or p:GetAttribute("Role")=="Keeper"
  or (status~="Playing" and status~="Down") then
  if v then leave(p,t) end
  return
 end
 if not v then
  -- A fall or an unregistered entry cannot become an unlimited hiding spot.
  if not entrances[1] or (p:GetAttribute("FieldRoom") or "")~="" then return end
  v=enter(p,entrances[1],t)
  surface(p,r,v,t,"You surfaced outside the tunnels.")
  return
 end
 if status=="Down" or r.Position.Y< -184 or p:GetAttribute("BusKey") or final then
  surface(p,r,v,t,"Back above ground • Find your team.")
  return
 end
 if t>=v.hurt then
  for _,pool in pools do
   local q=pool.CFrame:PointToObjectSpace(r.Position)
   if math.abs(q.X)>pool.Size.X/2 or math.abs(q.Z)>pool.Size.Z/2 or q.Y< -1 or q.Y>4.5 then continue end
   v.hurt=t+2
   v.deadline-=map=="Floodplain" and 12 or 8
   p:SetAttribute("FieldLeave",v.deadline)
   tell(p,"Sewer gas • Losing air! Get off the spill.")
   break
  end
 end
 local left=v.deadline-t
 if left<=0 then
  surface(p,r,v,t,"Out of air • Forced back to the surface.")
 elseif left<=8 and v.warned<2 then
  v.warned=2
  tell(p,"Almost out of air • Take the nearest exit!")
 elseif left<=23 and v.warned<1 then
  v.warned=1
  tell(p,"Air running low • Find an exit.")
 end
end

-- Changes end synchronously. No delayed cleanup can undo a later round's roadblocks or lights.
local function publish(name,untilTime)
 event,expires=name,untilTime
 night:SetAttribute("RegionEnds",expires)
 night:SetAttribute("RegionEvent",event)
end
local function stop(t)
 if event=="Blackout" then emergency(false) end
 if event=="False Evacuation" and bus then show(bus,false) end
 if event=="Earthquake" then
  for _,item in props do if item.variant=="Quake" then show(item,false) end end
 end
 table.clear(fooled)
 publish("",0)
 nextAt=t+rng:NextNumber(63,87)
end
local function busy()
 return final or night:GetAttribute("Climax") or night:GetAttribute("CastleOpen")
  or (night:GetAttribute("Power") or 0)>=3
end
local function start(name,t,duration)
 if not live or busy() or event~="" or not Rules.seconds[name] then return false end
 if name=="Blackout" then
  emergency(true)
 elseif name=="Earthquake" then
  local placed=false
  for _,item in props do if item.variant=="Quake" and show(item,true) then placed=true end end
  if not placed then return false end
 elseif name=="False Evacuation" then
  if not bus or not show(bus,true) then return false end
 end
 publish(name,t+(duration or Rules.seconds[name]))
 return true
end
local function schedule(t,remaining)
 if event~="" then
  if t>=expires or busy() then stop(t) end
  return
 end
 if t<nextAt or busy() or Config.TownEvents==false or hooked or #deck==0 then return end
 nextAt=t+8
 local token=caller()
 local mode=token and token:GetAttribute("Mode")
 local hunter=night:GetAttribute("Mode")=="Hunter"
 if not hunter and (mode=="Hunt" or mode=="Take" or mode=="Stare") then return end
 if (night:GetAttribute("StalkPhase") or "")~="" or t-(night:GetAttribute("UnleashedAt") or 0)<10 then return end
 local name=Rules.draw(deck,rng,remaining,night:GetAttribute("Unleashed"),hunter,night:GetAttribute("Power") or 0)
 if name and not start(name,t) then table.insert(deck,name) end -- occupied footprint
end
local function decoy(p,r,t)
 if fooled[p] or p:GetAttribute("Status")~="Playing" or p:GetAttribute("Role")=="Keeper" or p:GetAttribute("InDepot") then return end
 if not inside(bus,r.Position,13) then return end
 fooled[p]=true
 tell(p,"No driver. No doors. Get away from this bus!")
 -- Never change the real bus, key, boarding state or clock. Investigate the *street*.
 if night:GetAttribute("Mode")~="Hunter" and expires-t>8 and t-(night:GetAttribute("LureTime") or 0)>8 then
  night:SetAttribute("LurePos",r.Position)
  night:SetAttribute("LureTime",t)
 end
end
local function close(t)
 live=false
 stop(t)
 for p in visits do leave(p,t) end
 table.clear(rest)
 table.clear(pressed)
 table.clear(claimed)
 routes()
end
local function step()
 local t=now()
 local playing=night:GetAttribute("Phase")=="Night"
 local number=night:GetAttribute("Round")
 if live and (not playing or number~=round) then close(t) end
 if not playing then return end
 local remaining=(night:GetAttribute("Ends") or t)-t
 local finishing=night:GetAttribute("Climax")==true or remaining<=Rules.finale
 local selected=night:GetAttribute("Map") or "Briar Glen"
 if not live then
  live,round=true,number
  deck=table.clone(Rules.events)
  nextAt=t+Rules.opening+rng:NextNumber(0,22)
  map=nil
 end
 if selected~=map or finishing~=final then
  map,final=selected,finishing
  routes()
 end
 schedule(t,remaining)
 for _,p in Players:GetPlayers() do
  local r=root(p)
  if visits[p] or (r and below(r.Position)) then watch(p,r,t) end
  if event=="False Evacuation" and r then decoy(p,r,t) end
 end
end
Players.PlayerRemoving:Connect(function(p)
 visits[p],pressed[p],rest[p],fooled[p]=nil,nil,nil,nil
end)
emergency(false)
publish("",0)
for _,attr in {"Phase","Round","Map","CastleOpen","Climax","Power"} do
 night:GetAttributeChangedSignal(attr):Connect(step)
end
if hooked then
 local test=Instance.new("BindableFunction")
 test.Name="Test"
 test.OnInvoke=function(what,a,b)
  if what=="use" then return use(a,b)
  elseif what=="reach" then return spots[b] and reachable(root(a),spots[b])
  elseif what=="start" then return start(a,now(),b)
  elseif what=="stop" then stop(now()) return true
  elseif what=="air" and visits[a] then visits[a].deadline=now()+b return true
  elseif what=="rested" then rest[a],pressed[a]=nil,nil return true
  elseif what=="step" then step() return true end
  return false
 end
 test.Parent=script
end
while true do
 step()
 task.wait(.2)
end
