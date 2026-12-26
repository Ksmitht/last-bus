-- Classic-only encounters. The ordinary Stare remains the only route from
-- a lure to a chase, including when a player shines their torch on him.
local V=Vector3.new
local XZ=V(1,0,1)
local UP=V(0,3.1,0)
local rng=Random.new()
local function family(spot)
 return spot.Name=="Under bed" and "Bed" or "Closet"
end
local function face(a,b)
 local v=(b-a)*XZ
 return v.Magnitude>.01 and CFrame.lookAt(a,a+v) or CFrame.new(a)
end

return function(Keeper)
function Keeper:resetHaunts()
 self.fear=nil
 self.night:SetAttribute("BeamProvoked",nil)
 self.night:SetAttribute("LearnedHide",nil)
 if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("FearInTests") then return end
 local expansion=self.town:FindFirstChild("Expansion")
 local sets=expansion and expansion:FindFirstChild("Fears")
 local f={memory={},beams={},ceilings={},doors={},nextScene=self.startTime+72}
 self.fear=f
 for _,p in sets and sets:GetDescendants() or {} do
  if not p:IsA("BasePart") then continue end
  if p.Name=="Ceiling" then table.insert(f.ceilings,p)
  elseif p.Name=="DoorWatch" then table.insert(f.doors,p) end
 end
 if self.beamEvent then return end
 -- Only vertical camera pitch is missing server-side. A player can provoke
 -- the monster for themselves, never send a target, source or distance.
 local beam=Instance.new("RemoteEvent")
 self.beamEvent=beam
 beam.Name="TorchSight"
 beam.OnServerEvent:Connect(function(player,direction)
  if not self.fear or not self.crew or not self.crew[player] or self.night:GetAttribute("Phase")~="Night" then return end
  if typeof(direction)~="Vector3" or not (math.abs(direction.Magnitude-1)<.01) then return end
  local now=workspace:GetServerTimeNow()
  local prev=self.fear.beams[player]
  if prev and now-prev.t<.1 then return end
  self.fear.beams[player]={t=now,dir=direction,since=prev and now-prev.t<.42 and prev.since or nil}
 end)
 beam.Parent=self.night
end

-- Per player, per hiding method. Seeing three different beds used by
-- different people does not teach him that any one of them favours beds.
function Keeper:rememberHides()
 local memory=self.fear.memory
 for p,e in self.crew do
  local spot=e.hiding
  local m=memory[p]
  if not spot then
   if m then m.current=nil end
  elseif not m or m.current~=spot then
   local kind=family(spot)
   memory[p]={current=spot,kind=kind,n=m and m.kind==kind and m.n+1 or 1}
  end
 end
end
function Keeper:habit(spot)
 if not self.fear then return false end
 for p,m in self.fear.memory do
  if self.crew[p] and m.current==spot and m.n>=2 then return true end
 end
 return false
end
function Keeper:followHabit(t)
 if t-self.lastSearch<48 or self.searches>=math.max(self.nightmare and 4 or 2,self:trait("searches",0)) then return false end
 for p,m in self.fear.memory do
  if m.n>=2 and m.current and m.current~=self.lastSearched and self.crew[p] and t>=self.crew[p].safe then
   return self:searchHide(t,2)
  end
 end
 return false
end
function Keeper:heldStill(p,t)
 local e=self.crew[p]
 return e.hiding and e.breath and t<e.breath and not (e.drag and t<e.drag) and (self.despairStage or 0)<3 and p:GetAttribute("HoldingBreath")==true
end

-- Only after breaking his line of sight. Keep him in place and let him
-- walk to the noise instead of spawning a fresh investigator.
function Keeper:divertToBottle(t)
 if self.climaxOn or self.onRest or self.castleInfo or self.lunging then return false end
 local at=self.night:GetAttribute("BottleAt")
 if not at or at~=self.night:GetAttribute("LureTime") or at<=self.lureSeen or t-at>6 or at<(self.chaseStart or 0) then return false end
 local point=self.night:GetAttribute("LurePos")
 if typeof(point)~="Vector3" or point.Y< -100 or (point-self.token.Position).Magnitude>70 then return false end
 self.lureSeen=at
 self:mode("Watch")
 self.target,self.heard,self.searching=nil,nil,nil
 self.bottleTrail=true
 self.investigating=true
 self.goal=self:ground(point,2)
 self.stopAt=4
 self.routeTime=0
 self.nextTime=t+9
 self.night:SetAttribute("LostTarget",t)
 return true
end

function Keeper:litFace(p,t)
 local beam=self.fear.beams[p]
 if not self.crew[p] or not beam or t-beam.t>.42 or not p:GetAttribute("LightOn") or p:GetAttribute("Hiding")
  or p:GetAttribute("SecurityFeed") or p:GetAttribute("Venting") then return false end
 local r=self.root(p)
 if not r or (r.CFrame.LookVector*XZ):Dot(beam.dir*XZ)<.62 then return false end
 local eye=r.Position+V(0,1.4,0)
 local pos=self.token.Position+V(0,self.state=="Sprawl" and -2 or 2.1,0)
 local v=pos-eye
 return v.Magnitude<57 and v.Magnitude>.1 and beam.dir:Dot(v.Unit)>.965 and self.clear(eye,pos)
end
-- Choose a crawl on the longest axis of a clear underside. The token
-- tracks the chest, so there is no special vertical offset in sensors.
function Keeper:ceilingRoute(p)
 local r=self.root(p)
 if not r then return end
 local eye=r.Position+V(0,1.4,0)
 for _,part in self.fear.ceilings do
  if not part.Parent then continue end
  local mid=part.Position-UP
  if (mid-eye).Magnitude>37 or not self.clear(eye,mid) then continue end
  local length=math.max(part.Size.X,part.Size.Z)
  local axis=part.Size.X>part.Size.Z and part.CFrame.RightVector or part.CFrame.LookVector
  if axis:Dot(eye-mid)<0 then axis=-axis end
  local leg=math.min(11,length*.5-4.8)
  if leg<1 then continue end
  local a,b=mid-axis*leg,mid+axis*leg
  if self.clear(a,b) and not self:crowded(a,6) then return a,b end
 end
end
function Keeper:doorLurk(p)
 local r=self.root(p)
 if not r then return end
 for _,part in self.fear.doors do
  if not part.Parent then continue end
  local point=part.Position+UP
  local delta=r.Position-point
  if delta.Magnitude>46 or math.abs(delta.Y)>5 or self:crowded(point,12) then continue end
  if self.clear(point,r.Position) then return point end
 end
end
function Keeper:streetTrap(p)
 local r=self.root(p)
 if not r then return end
 local pick,best
 for _,q in self.nav do
  local ray=q-r.Position
  if ray.Magnitude<23 or ray.Magnitude>56 or ray.Unit:Dot(r.CFrame.LookVector)<.5 then continue end
  local s=math.abs(ray.Magnitude-35)
  if best and best<s then continue end
  local point=self:ground(q,4)
  if self:standable(point,r.Position) and not self:crowded(point,19) and self.clear(r.Position,point-V(0,2,0)) then
   best,pick=s,point
  end
 end
 return pick
end
function Keeper:stageHaunt(t,p,requested)
 local f=self.fear
 if not f or self.castleInfo or self.climaxOn or self.drifting or t<f.nextScene or self.state~="Quiet" then return false end
 local r=self.root(p)
 if not r then return false end
 local kind,a,b
 local lean=self.night:GetAttribute("HauntFirst") -- the director's choice of two such coin flips, or nil
 if not requested and (lean=="Doorway" or lean==nil and rng:NextNumber()<.5) then
  a=self:doorLurk(p)
  if a then kind="Doorway" end
 end
 if not kind and (not requested or requested=="Ceiling") then
  a,b=self:ceilingRoute(p)
  if a then kind="Ceiling" end
 end
 if not kind and (not requested or requested=="Doorway") then
  a=self:doorLurk(p)
  if a then kind="Doorway" end
 end
 if not kind and (requested=="Sprawl" or not requested and rng:NextNumber()<.36) then
  a=self:streetTrap(p)
  if a then kind="Sprawl" end
 end
 if not kind then return false end
 f.nextScene=t+rng:NextNumber(58,96)
 self:mode(kind)
 self.target=p
 self.token.CFrame=face(a,b or r.Position)
 self.haunt={at=t,a=a,b=b,duration=b and math.max(2.4,(b-a).Magnitude/4) or (kind=="Doorway" and 6 or 10)}
 if kind~="Sprawl" then self:focus(p) end
 if b then self:cry("Click",10) end
 self.sightings+=1
 self.night:SetAttribute("Sightings",self.sightings)
 return true
end
function Keeper:hauntStep(t,dt)
 local scene=self.haunt
 local target=self.target
 local kind=self.state
 -- Only a continuous, direct beam from a visible survivor counts.
 if (kind=="Watch" and not self.investigating) or kind=="Doorway" or kind=="Sprawl" or kind=="Stare" then
  local f=self.fear
  for player,beam in f.beams do
   if t-beam.t>.42 then f.beams[player]=nil continue end
   if not self:litFace(player,t) then beam.since=nil continue end
   beam.since=beam.since or t
   if t-beam.since<.65 then continue end
   if kind=="Stare" then
    if self.stareInfo and player==target and not self.stareInfo.dazzled then
     self.stareInfo.provoke+=1.3
     self.stareInfo.dazzled=true
     self.night:SetAttribute("BeamProvoked",t)
     self:act("Flinch",self.root(player).Position,.56)
    end
   elseif self:stare(t,player,"beam",self.token.Position) then
    self.night:SetAttribute("BeamProvoked",t)
    self:act("Flinch",self.root(player).Position,.56)
    return true
   end
  end
 end
 if not scene then return false end
 local age=t-scene.at
 if kind=="Ceiling" then
  local u=math.clamp(age/scene.duration,0,1)
  local point=scene.a:Lerp(scene.b,u)
  self.token.CFrame=face(point,point+scene.b-scene.a)
 elseif age>1.35 and self.unleashed then
  for p,e in self.crew do
   local r=self.root(p)
   if r and t>=e.safe and (r.Position-scene.a).Magnitude<(kind=="Sprawl" and 13 or 9) and self.clear(scene.a,r.Position) then
    if self:stare(t,p,kind=="Sprawl" and "rising" or "doorway",scene.a) then return true end
   end
  end
 end
 if age>=scene.duration then self:rest(t,7) end
 return true
end
end
