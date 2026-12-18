-- The Night Caller AI. All positioning and captures run on the server; the client only animates (and fades) the model.
-- The token rides at torso height: HIGH studs above whatever floor is under it (porches, stairs, upper floors).
local Paths=game:GetService("PathfindingService")
local Storage=game:GetService("ReplicatedStorage")
local Config=require(Storage:WaitForChild("Config"))
local V=Vector3.new
local HIGH=3.1
-- Valley survey (optional): bare ground height (so floor rays start above a hillside) and river depth (he wades).
local Land=nil
do
 local m=Storage:FindFirstChild("Land")
 local ok,v=pcall(function() return m and require(m) end)
 if ok and type(v)=="table" then Land=v end
end
local function landHeight(x,z)
 if not (Land and Land.height) or workspace:GetAttribute("TerrainReady")~=true then return nil end
 local ok,h=pcall(Land.height,x,z)
 return ok and type(h)=="number" and h or nil
end
local function depth(pos)
 if not (Land and Land.inWater) or workspace:GetAttribute("TerrainReady")~=true then return 0 end
 local ok,d=pcall(Land.inWater,pos)
 return ok and type(d)=="number" and d or 0
end
-- Routes: shallow water is walkable but slow, so he prefers a bridge when it isn't much longer.
local function newPath()
 local ok,path=pcall(function()
  return Paths:CreatePath({AgentRadius=1.7,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5,
   Costs={Water=3}})
 end)
 return ok and path or Paths:CreatePath({AgentRadius=1.7,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5})
end
local Keeper={}
Keeper.__index=Keeper
local function facing(a,b)
 local d=V(b.X-a.X,0,b.Z-a.Z)
 if d.Magnitude<.01 then return CFrame.new(a) end
 return CFrame.lookAt(a,a+d)
end
-- sense(p): root of a player the Night Caller can perceive (hidden players are nil unless he watched them hide).
function Keeper.new(town,night,sense,catch,door,clear)
 local token=Instance.new("Part")
 token.Name="Presence"
 token.Transparency=1 token.Anchored=true token.CanCollide=false token.CanQuery=false token.CanTouch=false
 token.Size=V(1,1,1)
 token:SetAttribute("Act","")
 -- Streaming: Marks is a Persistent model, so every client always has the token (Workspace is the fallback).
 token.Parent=town:FindFirstChild("Marks") or workspace
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={town,workspace.Terrain} -- floors include hillsides and the riverbed
 rays.RespectCanCollide=true
 rays.IgnoreWater=true
 local self=setmetatable({town=town,night=night,root=sense,catch=catch,door=door,clear=clear,token=token,rays=rays,
  version=0,lureSeen=0,glimpses=0,nextGlimpse=math.huge},Keeper)
 self:survey()
 return self
end
-- Windows, street points, lots and lamps. Read from the folders (never from building geometry), again at every start
-- so models that arrive after the server starts (uploaded buildings) are still used.
function Keeper:survey()
 local town=self.town
 local windows={}
 local glass=town:FindFirstChild("Windows")
 for _,w in glass and glass:GetDescendants() or {} do
  if w:IsA("BasePart") and not w:GetAttribute("Upper") then table.insert(windows,w) end
 end
 -- Street centre points (town.Nav) bound where he may appear; lamps let him prefer dark corners for a watch.
 local nav={}
 local navFolder=town:FindFirstChild("Nav")
 for _,p in navFolder and navFolder:GetChildren() or {} do
  if p:IsA("BasePart") then table.insert(nav,p.Position) end
 end
 -- Lot centres count as town too (houses can sit back from a bent street).
 local area=table.clone(nav)
 local lots=town:FindFirstChild("Lots")
 if #nav>0 and lots then
  for _,lot in lots:GetChildren() do
   if lot:IsA("Model") then table.insert(area,lot:GetPivot().Position) end
  end
 end
 local lamps={}
 for _,lamp in game:GetService("CollectionService"):GetTagged("Lamp") do
  if lamp:IsA("BasePart") and lamp:IsDescendantOf(town) then
   local light=lamp:FindFirstChildWhichIsA("Light",true)
   if light then table.insert(lamps,{lamp.Position,light}) end
  end
 end
 self.windows,self.nav,self.area,self.lamps=windows,nav,area,lamps
end
-- Inside the playable town: near some street centre point (or today's square bounds when there is no Nav).
function Keeper:inTown(p,reach)
 if #self.area==0 then return math.abs(p.X)<258 and math.abs(p.Z)<247 end
 reach=reach or 50
 for _,q in self.area do
  if (q.X-p.X)^2+(q.Z-p.Z)^2<reach*reach then return true end
 end
 return false
end
-- Lit by a working lamp (the server's Enabled state; clients only flicker Brightness).
function Keeper:lit(p)
 for _,l in self.lamps do
  local light=l[2]
  if light.Enabled and (l[1]-p).Magnitude<math.min(18,light.Range*.5) then return true end
 end
 return false
end
-- Floor under a point (or the point itself if nothing is below), returned at token height. Terrain counts as floor
-- (slopes, terraces, the riverbed under shallow water); a point below a hillside starts its ray above the slope.
function Keeper:ground(p,lift)
 local top=p.Y+(lift or 1.6)
 local h=landHeight(p.X,p.Z)
 if h and h+2.5>top then top=h+2.5 end
 local hit=workspace:Raycast(V(p.X,top,p.Z),V(0,-60-(top-p.Y),0),self.rays)
 return hit and V(p.X,hit.Position.Y+HIGH,p.Z) or p
end
-- An even slope (no ledge, wall or drop) between two token positions: safe to beeline uphill or down.
function Keeper:smooth(a,b)
 for _,f in {.33,.67} do
  local m=a:Lerp(b,f)
  local g=self:ground(m,3)
  if math.abs(g.Y-m.Y)>1.8 then return false end
 end
 return true
end
function Keeper:mode(mode)
 self.state=mode
 self.token:SetAttribute("Mode",mode)
 self.token:SetAttribute("Walk",false)
 self.version+=1
 self.pending=false
 self.points=nil
 self.goal=nil
 self.stuckSince=nil
 self.replanned=nil
 self.noRoute=nil
 self.lunging=nil
 if mode=="Hunt" then
  -- A new chase: he knows roughly where they are for a few seconds before he must see or hear them.
  self.seenAt=workspace:GetServerTimeNow()+4
  self.seenPos=nil
  self.stumble=nil
 end
end
-- Act (token attrs Act, ActAt, ActTarget): "Lunge" | "Grab" | "Drag", cleared back to "" after `duration` s (if given).
function Keeper:act(kind,target,duration)
 local t=workspace:GetServerTimeNow()
 local tok=self.token
 tok:SetAttribute("ActTarget",typeof(target)=="Vector3" and target or tok.Position)
 tok:SetAttribute("ActAt",t)
 tok:SetAttribute("Act",kind)
 if duration then
  task.delay(duration,function()
   if tok:GetAttribute("ActAt")==t and tok:GetAttribute("Act")==kind then tok:SetAttribute("Act","") end
  end)
 end
end
function Keeper:clearAct()
 if self.token:GetAttribute("Act")~="" then self.token:SetAttribute("Act","") end
end
-- His voice (token attrs Cry, CryAt; Astra-S plays and echoes it): Groan, Howl, Shriek, Click, Rattle, Breath, Taken.
-- Each kind waits `gap` s before it can repeat, and any two cries are at least 3 s apart (force skips both).
function Keeper:cry(kind,gap,force)
 local t=workspace:GetServerTimeNow()
 self.cryNext=self.cryNext or {}
 if not force and (t-(self.lastCry or -1e9)<3 or t<(self.cryNext[kind] or -1e9)) then return false end
 self.cryNext[kind]=t+(gap or 8)
 self.lastCry=t
 self.token:SetAttribute("CryAt",t)
 self.token:SetAttribute("Cry",kind)
 return true
end
-- Drift diagnostics for tests (last 24 attempts): {why, result, seconds, detail}.
function Keeper:note(why,result,secs,detail)
 self.driftHistory=self.driftHistory or {}
 table.insert(self.driftHistory,{why,result,secs,detail})
 if #self.driftHistory>24 then table.remove(self.driftHistory,1) end
end
-- Can any player currently see this spot?
function Keeper:seen(spot)
 for p in self.crew or {} do
  local r=self.root(p)
  if r and (r.Position-spot).Magnitude<95 and self.clear(r.Position+V(0,1.4,0),spot+V(0,1.2,0)) then return true end
 end
 return false
end
function Keeper:start(crew)
 self:survey()
 self.crew=crew
 self.startTime=workspace:GetServerTimeNow()
 -- Difficulty and tonight's modifier. Nightmare: faster lope, shorter stalking, more glimpses, more hide checks.
 local difficulty,modifier=self.night:GetAttribute("Difficulty"),self.night:GetAttribute("Modifier")
 self.nightmare=difficulty=="Nightmare"
 local extra=(self.nightmare and 2 or 0)+(modifier=="Restless" and 2 or 0)
 local base=Config.Glimpses or 5
 self.maxGlimpses=base>0 and base+extra or 0
 self.glimpseGap=(self.nightmare or modifier=="Restless") and .65 or 1
 self.lope=self.nightmare and 1.08 or 1
 self.climaxOn=false
 self.searches,self.lastSearch,self.lastSearched,self.searching=0,-math.huge,nil,nil
 self.nextTime=self.startTime+11
 self.lastWindow=0
 self.sightings=0
 self.counts={}
 self.lureSeen=self.night:GetAttribute("LureTime") or 0
 self.noiseAt=0
 self.glimpses=0
 self.nextGlimpse=self.startTime+24+math.random()*18
 self.night:SetAttribute("Scared",false)
 self.night:SetAttribute("Glimpses",0)
 self.night:SetAttribute("Sightings",0)
 self.night:SetAttribute("HideChecks",0)
 self:clearAct()
 self.cryNext={}
 self.lastCry=nil
 self.groanAt=self.startTime+30+math.random()*30
 self.token:SetAttribute("Cry","")
 -- Leashed for the first Config.Unleash seconds: noise is the only thing that sets him on someone.
 local leash=Config.Unleash or 480
 if workspace:GetAttribute("LastBusTest") and not Config.LeashInTests then leash=0 end
 self.unleashAt=self.startTime+leash
 self.unleashed=leash<=0
 self.heard=nil
 self.night:SetAttribute("Unleashed",self.unleashed)
 self.night:SetAttribute("UnleashAt",self.unleashAt)
 self.night:SetAttribute("UnleashedAt",nil)
 self:mode("Quiet")
end
-- The leash comes off: a deep groan everyone hears (loud=true), and from now on he hunts freely.
function Keeper:unleash(t,loud)
 if self.unleashed then return end
 self.unleashed=true
 self.night:SetAttribute("Unleashed",true)
 self.night:SetAttribute("UnleashedAt",t)
 if loud then self.night.Signal:FireAllClients("Unleashed") end
 self:cry("Groan",20,true)
end
function Keeper:stop()
 self:mode("Quiet")
 self:clearAct()
 self.lunging=nil
 self.takeInfo=nil
 self.night:SetAttribute("Scared",false)
 self.crew=nil
 self.target=nil
 self.climaxOn=false
 self.searching=nil
end
-- Climax: no more stalking. After a breath he hunts the nearest survivor in the open at full lope, again and again.
function Keeper:climax()
 if not self.crew or self.climaxOn then return end
 self.climaxOn=true
 self:unleash(workspace:GetServerTimeNow(),false)
 if self.state~="Hunt" then self:rest(workspace:GetServerTimeNow(),1.5) end
end
local function noise(p) return p:GetAttribute("Noise") or 0 end
function Keeper:select(t)
 local best,score=nil,math.huge
 for p,e in self.crew do
  if self.root(p) and t>=e.safe then
   local s=(self.counts[p] or 0)+math.random()*.8-noise(p)*2.5
   if s<score then best,score=p,s end
  end
 end
 return best
end
-- Pick the far side of an actual pane, sampling both inside and outside sightlines.
function Keeper:atGlass(t,limit)
 local best,score
 for p,e in self.crew do
  local r=self.root(p)
  if not r or t<e.safe then continue end
  local eye=r.Position+V(0,1.4,0)
  for _,w in self.windows do
   local v=w.Position-eye
   local d=v.Magnitude
   if d>limit or d<2 or math.abs(v.Y)>7 then continue end
   local normal=w.CFrame.LookVector
   local dot=normal:Dot(v.Unit)
   if math.abs(dot)<.36 then continue end
   local look=r.CFrame.LookVector:Dot(v.Unit)
   local quality=d-look*23+(self.counts[p] or 0)*3
   if (not score or quality<score) and self.clear(eye,w.Position,w) then
    local spot=self:ground(w.Position+normal*math.sign(dot)*1.55,-1)
    best={player=p,position=spot,pane=w}
    score=quality
   end
  end
 end
 return best
end
function Keeper:shadow(p,far)
 local r=self.root(p)
 local pos=r.Position
 -- First pass keeps to the dark (a lit street feels safer); the second takes any open spot in view. On a slope he
 -- prefers to stand above them, looking down (up to 16 studs higher; never far below).
 for pass=1,2 do
  local best,score
  for i,a in {0,.48,-.48,1,-1,1.7,-1.7,math.pi} do
   local v=(CFrame.Angles(0,a,0)*r.CFrame.LookVector)*V(1,0,1)*far
   local goal=self:ground(pos+v,2)
   local rise=goal.Y-pos.Y
   if rise<16 and rise>-9 and self.clear(pos,goal) and self:inTown(goal) and (pass==2 or not self:lit(goal)) then
    local s=i-(rise>3 and 3 or 0)
    if not score or s<score then best,score=goal,s end
   end
  end
  if best then return best end
 end
 -- Use nearby open floor if the target is inside a small room.
 for _,a in {0,1.57,-1.57,3.14} do
  local goal=self:ground(pos+CFrame.Angles(0,a,0)*r.CFrame.LookVector*V(1,0,1)*9,2)
  if math.abs(goal.Y-pos.Y)<4 and self.clear(pos,goal) then return goal end
 end
 return nil
end
-- Somewhere he can emerge unseen: out of every player's line of sight and at least `near` studs from all of them.
-- Under a house roof (indoors or a porch): no good spot to emerge. A closed or locked house has no route out, and
-- out-of-sight indoor spots won every pick near dense blocks (the a_night mimic miss).
function Keeper:covered(spot)
 local lots=self.town:FindFirstChild("Lots")
 if not lots then return false end
 local hit=workspace:Raycast(spot+V(0,.5,0),V(0,40,0),self.rays)
 return hit~=nil and hit.Instance:IsDescendantOf(lots)
end
function Keeper:unseen(center,radius,near)
 for k=1,30 do
  local a=k*2.39996+math.random()
  local spot=self:ground(center+V(math.cos(a),0,math.sin(a))*radius*(.7+.3*math.random())*(1+math.floor((k-1)/10)*.7),2)
  -- Hills hide him well (terrain blocks the sight rays), but not from a ledge he can't walk down.
  if not self:inTown(spot,46) or math.abs(spot.Y-center.Y)>20 then continue end
  -- Never rise out of the river itself: routes from under water fail and he would stand stuck mid-stream.
  if depth(spot)>((Config.Wade or {}).Depth or .6) then continue end
  if self:covered(spot) then continue end
  local ok=true
  for p in self.crew do
   local r=self.root(p)
   if r and ((r.Position-spot).Magnitude<near or ((r.Position-spot).Magnitude<95 and self.clear(r.Position+V(0,1.4,0),spot+V(0,1.2,0)))) then ok=false break end
  end
  if ok then return spot end
 end
 return nil
end
function Keeper:show(p,point,t,pane)
 self.target=p
 self.counts[p]=(self.counts[p] or 0)+1
 self.sightings+=1
 self.night:SetAttribute("Sightings",self.sightings)
 self.token.CFrame=facing(point,self.root(p).Position)
 self:mode(pane and "Glass" or "Watch")
 self.nextTime=t+(pane and 3.15 or 5.4)
 if pane then
  self.lastWindow=t
  self.night:SetAttribute("Scared",true)
  self.night.Signal:FireAllClients("Glass",pane)
 end
end
-- Glimpse: for a second or two he stands far off in the fog, 60-110 studs ahead of one player, then is simply gone.
-- A pure scare: never a sighting, never a capture, never near anyone.
function Keeper:glimpse(t)
 local list={}
 for p in self.crew do
  if self.root(p) then table.insert(list,p) end
 end
 for i=#list,2,-1 do local j=math.random(i) list[i],list[j]=list[j],list[i] end
 for _,p in list do
  local r=self.root(p)
  local look=r.CFrame.LookVector*V(1,0,1)
  if look.Magnitude<.1 then continue end
  look=look.Unit
  local eye=r.Position+V(0,1.4,0)
  -- Valley views: across the river, down a long street, or up on a ridgeline above them (higher spots win, he stands
  -- against the sky there). Never much below the player, never on a ledge out of the town's bounds.
  local spot,score
  for _=1,14 do
   local dir=CFrame.Angles(0,(math.random()-.5)*1.1,0)*look
   local try=self:ground(r.Position+dir*(60+math.random()*50)+V(0,4,0),2)
   local rise=try.Y-r.Position.Y
   if rise>32 or rise<-8 or not self:inTown(try,60) or not self.clear(eye,try+V(0,1.2,0)) then continue end
   local crowded=false
   for o in self.crew do
    local q=self.root(o)
    if q and (q.Position-try).Magnitude<45 then crowded=true break end
   end
   if crowded then continue end
   local s=math.clamp(rise,0,24)+math.random()*6
   if not score or s>score then spot,score=try,s end
  end
  if spot then
   self.target=p
   self.token.CFrame=facing(spot,r.Position)
   self:mode("Glimpse")
   self.glimpseEnd=t+1.2+math.random()*.8
   self.glimpses+=1
   self.night:SetAttribute("Glimpses",self.glimpses)
   return true
  end
 end
 return false
end
function Keeper:path(dest)
 local stamp=self.version
 local start=self.token.Position-V(0,HIGH,0) -- path from the floor, not torso height (porch roofs broke this)
 self.pending=true
 task.spawn(function()
  local path=newPath()
  local ok=pcall(function() path:ComputeAsync(start,dest) end)
  if self.version~=stamp then return end
  self.pending=false
  if ok and path.Status==Enum.PathStatus.Success then
   self.points=path:GetWaypoints()
   self.waypoint=2
  end
 end)
end
function Keeper:rest(t,delay)
 self:mode("Quiet")
 self.nextTime=t+delay
end
-- Walk toward goal (direct when in sight, otherwise along a computed path). Returns the remaining distance.
function Keeper:walk(t,dt,goal,speed,direct)
 local pos=self.token.Position
 local point
 if direct and t<(self.noDirect or 0) then direct=false end
 if direct then
  point=goal
 else
  if t>=(self.routeTime or 0) and not self.pending then
   self.routeTime=t+.65
   self:path(goal-V(0,HIGH,0))
  end
  while self.points and self.points[self.waypoint] do
   local here=self.points[self.waypoint].Position+V(0,HIGH,0)
   if ((here-pos)*V(1,0,1)).Magnitude>1.22 then point=here break end
   self.waypoint+=1
  end
 end
 if not point then
  -- No route yet (or the planner keeps failing): after 1.5 s, beeline and let the snag handling below take over.
  self.noRoute=self.noRoute or t
  if t-self.noRoute<1.5 then self.token:SetAttribute("Walk",false) return (goal-pos).Magnitude end
  point=goal
 else
  self.noRoute=nil
 end
 local step=(point-pos)*V(1,0,1)
 if step.Magnitude<.01 then return (goal-pos).Magnitude end
 -- Wading the river slows him too (x0.7); clients splash and caption it from the token's Wading attribute.
 local wade=Config.Wade or {}
 local wet=depth(pos)>(wade.Depth or .6)
 if self.token:GetAttribute("Wading")~=wet then self.token:SetAttribute("Wading",wet) end
 if wet then speed*=wade.Keeper or .7 end
 local flatNext=pos+step.Unit*math.min(step.Magnitude,speed*math.min(dt,.14))
 local nextPos=self:ground(flatNext)
 if nextPos.Y-pos.Y>2.4 then nextPos=flatNext end -- a wall or tall ledge, not a step
 if self.clear(pos,nextPos) then
  self.token.CFrame=facing(nextPos,nextPos+step.Unit)
  self.token:SetAttribute("Walk",true)
  self.stuckSince=nil
  self.replanned=nil
 else
  -- Snagged on a fence corner, railing or porch edge. After 1 s re-plan the route (and stop beelining);
  -- after 2 s unseen (or 4 s regardless) step onto the next waypoint so he never freezes in place.
  self.stuckSince=self.stuckSince or t
  local stuck=t-self.stuckSince
  if stuck>1 and not self.replanned then
   self.noDirect=t+2
   self.routeTime=0
   self.replanned=true
  end
  if not direct and self.points and self.points[self.waypoint] and (stuck>4 or (stuck>2 and not self:seen(pos) and not self:seen(point))) then
   local landing=self:ground(point,2)
   self.token.CFrame=facing(landing,landing+step.Unit)
   self.waypoint+=1
   self.stuckSince=nil
   self.replanned=nil
  elseif not self.points and stuck>3 and not self:seen(pos) then
   -- No route at all: slip away unseen and re-emerge somewhere out of sight nearer the goal.
   local spot=self:unseen(goal,30,18)
   if spot then
    self.token.CFrame=facing(spot,goal)
    self.stuckSince=nil
    self.replanned=nil
    self.routeTime=0
   end
  end
 end
 return (goal-self.token.Position).Magnitude
end
function Keeper:pursue(t,dt)
 local target=self.target
 local r,exit=self.root(target)
 if t>=self.nextTime then self:rest(t,self.nightmare and 9 or 13) return end
 local pos=self.token.Position
 local C=Config.Chase or {}
 local L=Config.Lunge or {}
 if r then
  self.lost=nil
  -- A louder, closer neighbor pulls him off course.
  if t>=(self.listenTime or 0) and not self.lunging then
   self.listenTime=t+1
   local d0=(r.Position-pos).Magnitude
   for p,e in self.crew do
    local o=self.root(p)
    if o and p~=target and t>=e.safe and noise(p)>.6 and noise(p)>noise(target)+.2 and (o.Position-pos).Magnitude<d0-10 then
     self.target=p
     self.counts[p]=(self.counts[p] or 0)+1
     self.seenAt=t self.seenPos=self:ground(o.Position,0)
     return
    end
   end
  end
 else
  -- Target slipped out of sight (hid unseen, left, or boarded): search their last known spot, then give up.
  local e=self.crew[target]
  self.lunging=nil
  if not self.lost then
   if not e or not e.root or e.status~="Playing" then self:rest(t,self.climaxOn and 2.5 or 12) return end
   self.lost=self:ground(e.root.Position,0)
   self.lostTime=t+9
  end
  local left=self:walk(t,dt,self.lost,10,false)
  if left<3 or t>=self.lostTime then
   self:cry("Howl",20)
   self:rest(t,self.climaxOn and 2.5 or 12)
  end
  return
 end
 -- He watched them slip into a hiding place: he walks to it and drags them out.
 local live=self:ground(exit or r.Position,0)
 local dist=(live-pos).Magnitude
 local visible=self.clear(pos,live)
 local level=exit~=nil or math.abs(r.Position.Y-pos.Y)<4.5
 -- Senses: sight, a loud target (he hears them) or one right beside him keeps him on their trail.
 if visible or exit or (noise(target)>=.5 and dist<60) or dist<9 then self.seenAt=t self.seenPos=live end
 self.seenAt=self.seenAt or t
 self.seenPos=self.seenPos or live
 local since=t-self.seenAt
 local goal=live
 if not visible and not exit and not self.climaxOn then
  -- Out of sight: for a moment he still follows their scent, then only where he last saw them; then he gives up.
  if since>=(C.GiveUp or 7) then
   self:cry("Howl",20)
   self.night:SetAttribute("LostTarget",t)
   self:rest(t,self.nightmare and 9 or 12)
   return
  end
  if since>(C.Scent or 2.5) then goal=self.seenPos end
 end
 -- The strike: a lunge he commits to (Act "Lunge"), landing Lunge.Time s later only if they are still in reach and in
 -- sight. Sprinting away at the last moment beats it; after a miss he stumbles for a moment.
 if self.lunging then
  if t-self.lunging>=(L.Time or .35) then
   self.lunging=nil
   if (exit and dist<(L.Reach or 5.2)) or (visible and level and dist<=(L.Reach or 5.2)) then
    self:take(t,target)
    return
   end
   self.stumble=t+.6
   self.night:SetAttribute("LungeMissed",t)
  end
 elseif t>=(self.stumble or 0) and ((exit and dist<4.4) or (visible and level and dist<(L.Start or 4.6))) then
  self.lunging=t
  self:act("Lunge",exit or r.Position,L.Show or .45)
 end
 self.door(pos)
 -- He drops to all fours and lopes: faster than a walking player (13), slower than a sprint (21), so stamina buys
 -- enough distance to reach a hiding place. Nightmare is 8% faster, still short of a sprint.
 local speed=if t-self.chaseStart<(C.SlowFor or 2) then 6.3
  elseif t<(self.stumble or 0) then 8
  elseif self.climaxOn or self.night:GetAttribute("Power")==3 then (C.LopeLate or 17)*self.lope
  else (C.Lope or 16)*self.lope
 -- Breath: very close but behind a wall.
 if not visible and dist<14 then self:cry("Breath",9) end
 self:walk(t,dt,goal,speed,(visible or exit) and dist<32 and (math.abs(goal.Y-pos.Y)<2 or (math.abs(goal.Y-pos.Y)<12 and self:smooth(pos,goal))))
end
-- A catch: the grab (Act "Grab", he stands over them), then on a final catch he drags the body off backwards
-- (Act "Drag") along TakenFrom -> TakenTo, then leaves. If the catch doesn't happen (immune), he simply backs off.
function Keeper:take(t,target)
 local info=self.catch(target)
 if type(info)~="table" then self:clearAct() self:rest(t,self.climaxOn and 5 or 18) return end
 local L=Config.Lunge or {}
 local T=Config.Taken or {}
 local victim=typeof(info.start)=="Vector3" and info.start or self.token.Position
 self.token.CFrame=facing(self.token.Position,victim)
 self:act("Grab",victim,L.Grab or .9)
 self:mode("Watch")
 self.state="Take"
 self.takeInfo=info
 self.takeStart=t
 self.nextTime=t+(info.final and (T.Duration or 4.2) or (L.Grab or .9))
end
function Keeper:carry(t)
 local info=self.takeInfo
 local T=Config.Taken or {}
 local hold=T.Hold or .9
 local el=t-self.takeStart
 if info and info.final and typeof(info.from)=="Vector3" and typeof(info.to)=="Vector3" and el>=hold then
  local D=(info.to-info.from)*V(1,0,1)
  if D.Magnitude>.5 then
   if self.token:GetAttribute("Act")~="Drag" then self:act("Drag",info.to) end
   local f=math.clamp((el-hold)/math.max(.1,(T.Duration or 4.2)-hold),0,1)
   local k=(1-math.cos(math.pi*f))/2
   local g=self:ground(info.from+D*k+V(0,2,0),2)
   self.token.CFrame=facing(g,g-D) -- walking backwards, facing the body he drags
   self.token:SetAttribute("Walk",true)
  end
 end
 if t>=self.nextTime then
  self:clearAct()
  self.takeInfo=nil
  self:rest(t,self.climaxOn and 5 or 18)
 end
end
-- Drift toward a town-event lure or a loud noise: he emerges out of sight and walks over, keeping his distance from
-- players (a stalking beat, not a chase), then fades away.
function Keeper:investigate(t,dt)
 local spot=self.searching
 if spot and self.searchUntil then
  -- Checking a hiding place: he stands in front of it for a moment (the occupant's last chance), then opens it.
  self.token:SetAttribute("Walk",false)
  self.token.CFrame=facing(self.token.Position,spot.Position)
  if t<self.searchUntil then return end
  local id=spot:GetAttribute("Occupant")
  local victim=id and game:GetService("Players"):GetPlayerByUserId(id)
  self.searching,self.searchUntil=nil,nil
  if victim and self.crew[victim] then
   self.night:SetAttribute("HideFound",workspace:GetServerTimeNow())
   self.catch(victim)
  end
  self:rest(t,self.climaxOn and 4 or 10)
  return
 end
 -- Leashed: he came because someone was loud. If they are still loud when he gets close and can see them, he goes
 -- for them (slow first steps, as in every hunt). Quiet players are left alone.
 local heard=self.heard
 if heard and not spot and not self.unleashed then
  local r,e=self.root(heard),self.crew[heard]
  if r and e and t>=e.safe and noise(heard)>=.75 and (r.Position-self.token.Position).Magnitude<34
   and self.clear(self.token.Position,r.Position) then
   self.heard=nil
   self.investigating=false
   self.target=heard
   self.counts[heard]=(self.counts[heard] or 0)+1
   self:mode("Hunt")
   self.lost=nil
   self.chaseStart=t
   self.nextTime=t+20
   self.routeTime=0
   self:cry("Shriek",12,true)
   return
  end
 end
 self.door(self.token.Position)
 local left=self:walk(t,dt,self.goal,spot and 7 or 5.2,false)
 local close=false
 for p in self.crew do
  local r=self.root(p)
  if r and (r.Position-self.token.Position).Magnitude<16 then close=true end
 end
 if spot and left<self.stopAt then
  self:cry("Rattle",6,true)
  self.searchUntil=t+2.6
  return
 end
 if left<self.stopAt or close or t>=self.nextTime then self.searching=nil self:rest(t,8) end
end
-- Pick an unseen spot that actually has a walkable route to the goal (checked off-thread), then emerge there.
function Keeper:drift(t,at,stopAt,search,why)
 if self.drifting then self:note(why or "?","busy",0,"") return true end
 -- A goal in the river (a ford, a call over the water) has no route that ends under water: head for the nearest dry
 -- street point instead, so the sound still draws him to the bank.
 if not search and depth(at)>((Config.Wade or {}).Depth or .6) then
  local best,bd
  for _,q in self.nav do
   local d=(q-at).Magnitude
   if depth(q)<=.05 and (not bd or d<bd) then best,bd=q,d end
  end
  if best and bd<60 then at=self:ground(best+V(0,4,0),2) end
 end
 self.drifting=true
 local t0=workspace:GetServerTimeNow()
 local stamp=self.version
 task.spawn(function()
  -- Prefer a spot whose route heads fairly straight for the sound, so he is seen walking toward it rather than
  -- looping away around a house first; settle for the most direct route found.
  local best,bestPoints,bestRatio=nil,nil,math.huge
  local tried,routed,failed=0,0,0 -- diagnostics for tests (ai.driftLog)
  for _=1,6 do
   local spot=self:unseen(at,30,26)
   if not spot then break end
   tried+=1
   local path=newPath()
   local ok=pcall(function() path:ComputeAsync(spot-V(0,HIGH,0),at) end)
   if self.version~=stamp or self.state~="Quiet" then best=nil break end
   if not (ok and path.Status==Enum.PathStatus.Success) then failed+=1 end
   if ok and path.Status==Enum.PathStatus.Success then
    routed+=1
    local points=path:GetWaypoints()
    local length=0
    for i=2,#points do length+=(points[i].Position-points[i-1].Position).Magnitude end
    local ratio=length/math.max((spot-at).Magnitude,1)
    -- The route must also start off toward the sound, not away from it.
    local first=points[math.min(3,#points)].Position
    if (first-at).Magnitude>(spot-V(0,HIGH,0)-at).Magnitude then ratio+=1 end
    if ratio<bestRatio then best,bestPoints,bestRatio=spot,points,ratio end
    if ratio<1.35 then break end
   end
  end
  -- No out-of-sight spot nearby routed (a fenced yard, a dead end) or none exists (open ground, where everything within
  -- 95 studs is in view): the nearest hidden street point 22-130 studs out, out in the fog if need be.
  if not best and self.version==stamp and self.state=="Quiet" then
   local streets={}
   for _,q in self.nav do
    local d=((q-at)*V(1,0,1)).Magnitude
    if d>=22 and d<=130 and depth(q)<=.05 then table.insert(streets,{q,d}) end
   end
   table.sort(streets,function(x,y) return x[2]<y[2] end)
   for i,s in streets do streets[i]=s[1] end
   local checked=0
   for _,q in streets do
    if checked>=4 then break end
    local spot=self:ground(q+V(0,4,0),2)
    if self:seen(spot) then continue end
    local close=false
    for p in self.crew do
     local r=self.root(p)
     if r and (r.Position-spot).Magnitude<26 then close=true break end
    end
    if close then continue end
    checked+=1
    tried+=1
    local path=newPath()
    local ok=pcall(function() path:ComputeAsync(spot-V(0,HIGH,0),at) end)
    if self.version~=stamp or self.state~="Quiet" then break end
    if ok and path.Status==Enum.PathStatus.Success then routed+=1 best,bestPoints,bestRatio=spot,path:GetWaypoints(),99 break end
    failed+=1
   end
  end
  self.driftLog=string.format("spots %d routed %d failed %d ratio %.2f goal %.1f,%.1f,%.1f wet %.2f",tried,routed,failed,bestRatio,
   at.X,at.Y,at.Z,depth(at))
  self:note(why or "?",(best and self.version==stamp and self.state=="Quiet") and "ok" or (self.version~=stamp and "version") or (self.state~="Quiet" and "state:"..self.state) or (tried==0 and "nospot") or "noroute",
   workspace:GetServerTimeNow()-t0,self.driftLog)
  if best and self.version==stamp and self.state=="Quiet" then
   local now=workspace:GetServerTimeNow()
   self.token.CFrame=facing(best,at)
   self:mode("Watch")
   self.points=bestPoints
   self.waypoint=2
   self.goal=self:ground(at,2)
   self.stopAt=stopAt
   self.investigating=true
   self.searching=search
   self.searchUntil=nil
   self.nextTime=now+(search and 24 or 14)
   self.routeTime=now+4
   if search then
    -- Foreshadow: whoever is inside hears him coming (and can still slip out and run).
    local id=search:GetAttribute("Occupant")
    local inside=id and game:GetService("Players"):GetPlayerByUserId(id)
    if inside then self.night.Signal:FireClient(inside,"Search",search) end
   end
  end
  self.drifting=false
 end)
 return true
end
-- Hide memory: walk over to tonight's most-used hiding place and look inside (never the same one twice running).
function Keeper:searchHide(t,need)
 local best,score
 for spot,u in self.hideUse or {} do
  if spot.Parent and u.from and spot~=self.lastSearched and u.n>=need then
   local s=u.n+math.random()*.5
   if not score or s>score then best,score=spot,s end
  end
 end
 if not best then return false end
 self.lastSearched=best
 self.lastSearch=t
 self.searches+=1
 self.night:SetAttribute("HideChecks",self.searches)
 self.night:SetAttribute("HideCheck",best.Name)
 self.nextTime=t+4
 return self:drift(t,self:ground(self.hideUse[best].from.Position,0),2.4,best,"search")
end
function Keeper:lure(t)
 if t-self.startTime<20 then return false end
 local at,stamp=self.night:GetAttribute("LurePos"),self.night:GetAttribute("LureTime") or 0
 if typeof(at)=="Vector3" and stamp>self.lureSeen and t-stamp<=8 then
  self.lureSeen=stamp
  self.heard=nil
  return self:drift(t,at,4,nil,"lure")
 end
 -- A loud player (sprinting, slamming doors, energizing relays) draws him closer, at most every 25 s.
 if t>=self.noiseAt then
  for p in self.crew do
   local r=self.root(p)
   if r and noise(p)>=.8 then
    self.noiseAt=t+25
    self.target=p
    self.heard=p
    return self:drift(t,r.Position,20,nil,"noise")
   end
  end
 end
 return false
end
-- The nearest street point 30-70 studs from a spot, preferring one nobody can see (a warning from the street).
function Keeper:street(here)
 local best,score
 for _,q in self.nav do
  local d=((q-here)*V(1,0,1)).Magnitude
  if d<26 or d>90 then continue end
  local spot=self:ground(q+V(0,4,0),2)
  local s=math.abs(d-42)+(self:seen(spot) and 60 or 0)
  if not score or s<score then best,score=spot,s end
 end
 return best
end
function Keeper:step(t,dt)
 if not self.unleashed and self.unleashAt and t>=self.unleashAt then self:unleash(t,true) end
 if self.state=="Take" then self:carry(t) return end
 -- A far groan now and then while he stalks (never right on top of anyone).
 if self.groanAt and t>=self.groanAt and self.state~="Hunt" then
  local near=math.huge
  for p in self.crew do
   local r=self.root(p)
   if r then near=math.min(near,(r.Position-self.token.Position).Magnitude) end
  end
  if near>=60 and self:cry("Groan",20) then self.groanAt=t+25+math.random()*35 else self.groanAt=t+5 end
 end
 if self.state=="Hunt" then self:pursue(t,dt) return end
 if self.state=="Glimpse" then
  local r=self.root(self.target)
  if r then self.token.CFrame=facing(self.token.Position,r.Position) end
  if t>=self.glimpseEnd then
   self:mode("Quiet")
   self.nextTime=math.max(self.nextTime,t+4)
   self.nextGlimpse=t+(34+math.random()*26)*(self.glimpseGap or 1)
  end
  return
 end
 if self.state=="Watch" and self.investigating and self.goal then self:investigate(t,dt) return end
 if self.state=="Watch" or self.state=="Glass" then
  local r=self.root(self.target)
  if r then
   self.token.CFrame=facing(self.token.Position,r.Position)
   -- Clicking in his throat while he watches someone close.
   if (r.Position-self.token.Position).Magnitude<36 then self:cry("Click",10) end
  end
  if t>=self.nextTime then self:rest(t,self.sightings<3 and 12 or 8) end
  return
 end
 self.investigating=false
 self.searching=nil
 if self.climaxOn then
  -- The final run: hunt whoever is nearest and out in the open. In Nightmare he also opens the busiest hiding place.
  if t<self.nextTime or self.drifting then return end
  self.nextTime=t+1
  local best,bd
  for p,e in self.crew do
   local r=self.root(p)
   if r and t>=e.safe then
    local d=(r.Position-self.token.Position).Magnitude
    if not bd or d<bd then best,bd=p,d end
   end
  end
  if best then self:hunt(t,best,1e6) return end
  if self.nightmare and t-self.lastSearch>12 then self:searchHide(t,1) end
  return
 end
 -- While leashed he only stalks (watches, window scares, glimpses) and comes to noise: no hunts, no hide checks.
 local early=if self.unleashed==false then true elseif self.nightmare then self.sightings<2 or t-self.startTime<45 else self.sightings<3 or t-self.startTime<72
 -- Loud players cut the quiet short once hunting is allowed.
 if not early and t<self.nextTime and t>=self.nextTime-6 then
  for p in self.crew do
   if self.root(p) and noise(p)>=.75 then self.nextTime=t break end
  end
 end
 if t<self.nextTime then
  if self:lure(t) then return end
  -- A far-off glimpse in the fog now and then, never right before he shows himself properly.
  if t>=self.nextGlimpse and self.glimpses<(self.maxGlimpses or Config.Glimpses or 5) and t-self.startTime>=20 and self.nextTime-t>4 and not self.drifting then
   if self:glimpse(t) then return end
   self.nextGlimpse=t+6
  end
  return
 end
 if self.drifting then return end
 self.nextTime=t+1.2
 local p=self:select(t)
 if not p then return end
 -- Sometimes, instead of hunting, he checks tonight's most-used hiding place (more often in Nightmare).
 if not early and t-self.lastSearch>50 and self.searches<(self.nightmare and 4 or 2)
  and math.random()<(self.nightmare and .45 or .25) and self:searchHide(t,self.nightmare and 1 or 2) then return end
 if self.sightings>0 and (early or t-self.lastWindow>42) then
  local window=self:atGlass(t,early and 55 or 44)
  if window then self:show(window.player,window.position,t,window.pane) return end
 end
 if early then
  local position=self:shadow(p,27)
  if position then self:show(p,position,t) end
  return
 end
 self:hunt(t,p,31)
end
-- Start a hunt on p: he emerges out of sight 22-43 studs away (or from the street if they are indoors).
function Keeper:hunt(t,p,duration)
 local here=self.root(p).Position
 local pos=self:unseen(here,43,22) or self:shadow(p,43)
 if not pos or (pos-here).Magnitude<18 then
  -- An indoor target gets a warning from the street, never a spawn in their room.
  pos=self:street(here)
  if not pos then
   -- No street point 26-90 studs out: the nearest one at least 18 studs away (old flat-town fallback last).
   local best,bd
   for _,q in self.nav do
    local d=((q-here)*V(1,0,1)).Magnitude
    if d>=18 and (not bd or d<bd) then best,bd=q,d end
   end
   if best then pos=self:ground(best+V(0,4,0),2)
   else
    local x=math.clamp(math.round(here.X/212)*212,-212,212)
    pos=self:ground(V(x,6,math.clamp(here.Z+(here.Z>0 and -41 or 41),-194,194)),4)
   end
  end
 end
 self.target=p
 self.counts[p]=(self.counts[p] or 0)+1
 self.token.CFrame=facing(pos,here)
 self:mode("Hunt")
 self.lost=nil
 self.chaseStart=t
 self.nextTime=t+duration
 self.routeTime=0
 self.seenAt=t+4
 self.seenPos=self:ground(here,0)
 self:cry("Shriek",12,true)
 -- Decoy: now and then a voice calls from the far side first, so he comes from the other way. The slow first steps
 -- and his distance stay the same, so the hunt is just as escapable.
 if not self.climaxOn and math.random()<(self.nightmare and .3 or .15) then self:decoy(here,pos) end
end
function Keeper:decoy(here,from)
 local remote=self.night:FindFirstChild("TownEvent")
 local away=(here-from)*V(1,0,1)
 if not remote or away.Magnitude<1 then return end
 local spot=self:ground(here+away.Unit*36+V(0,4,0),2)
 self.night:SetAttribute("LastDecoy",workspace:GetServerTimeNow())
 remote:FireAllClients("Mimic",spot)
end
-- Hunter mode: a player is the Night Caller. The token rides their root so every client renders him there.
function Keeper:puppet(r)
 if not r then
  if self.state~="Quiet" then self:mode("Quiet") end
  return
 end
 local speed=(r.AssemblyLinearVelocity*V(1,0,1)).Magnitude
 local t=workspace:GetServerTimeNow()
 if not self.groanAt or self.groanAt>t+120 then self.groanAt=t+35+math.random()*35 end
 if t>=self.groanAt then
  self.groanAt=t+35+math.random()*35
  self:cry("Groan",30)
 end
 local mode=speed>7 and "Hunt" or "Watch"
 if self.state~=mode then
  self.state=mode
  self.token:SetAttribute("Mode",mode)
 end
 self.token:SetAttribute("Walk",speed>1.5)
 local wet=depth(r.Position)>((Config.Wade or {}).Depth or .6)
 if self.token:GetAttribute("Wading")~=wet then self.token:SetAttribute("Wading",wet) end
 local pos=r.Position+V(0,HIGH-3,0)
 self.token.CFrame=facing(pos,pos+r.CFrame.LookVector)
end
return Keeper
