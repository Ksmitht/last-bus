-- The Night Caller's temperaments and the habits they weight (Config.Caller). Adds methods to Keeper:
--   Peek    he leans out from behind a corner or a tree, and ducks back when somebody looks straight at him
--   Feign   he seems to give up a chase, walks off, and waits out of sight for them to come out
--   Inspect he goes to look at furniture somebody opened and at hiding places somebody just left
--   React   the lights of a district come back: he is caught in the open, shields his face and backs into the dark
-- and, whatever his temperament, Desperation in the final run. Every attack still starts from a stare (Stare.Min) or
-- from a hunt with its cry and slow first steps, so each of these can be escaped like any other chase.
-- Tests run without a temperament (night CallerStyle "") unless Caller.InTests is set.
local Config=require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local V=Vector3.new
local FLAT=V(1,0,1)
local lastStyle=nil
local function facing(a,b)
 local d=(b-a)*FLAT
 return d.Magnitude<.01 and CFrame.new(a) or CFrame.lookAt(a,a+d)
end
local function set(o,k,v) if o:GetAttribute(k)~=v then o:SetAttribute(k,v) end end

return function(Keeper)
-- Tonight's temperament. Never the same one twice in a row.
function Keeper:pickTemper()
 local C=Config.Caller
 self.temper=nil
 local style=""
 if C.Enabled~=false and (C.InTests==true or not workspace:GetAttribute("LastBusTest")) then
  if C.Styles[C.Style] then style=C.Style
  else
   local list={}
   for name in C.Styles do if name~=lastStyle then table.insert(list,name) end end
   table.sort(list)
   style=list[math.random(#list)]
  end
  lastStyle=style
  self.temper=C.Styles[style]
 end
 self.style=style
 self.traces,self.powered={},nil
 self.peekNext,self.feignNext=0,0
 self.climaxAt,self.desperate,self.despairStage,self.despairCry=nil,0,0,0
 self.blindUntil,self.blindNext=nil,0
 self.token:SetAttribute("BlindedUntil",nil)
 self.night:SetAttribute("CallerStyle",style)
 self.night:SetAttribute("Desperation",0)
 -- Trunks big enough to stand behind.
 self.trunks={}
 local woods=self.town:FindFirstChild("Woodland")
 for _,o in woods and woods:GetDescendants() or {} do
  if o.Name=="Bark" and o:IsA("BasePart") and o.CanCollide and o.Size.Y>1 then table.insert(self.trunks,o.Position) end
 end
end
function Keeper:trait(name,default)
 local v=self.temper and self.temper[name]
 if v==nil then return default end
 return v
end
-- The head follows this player on the clients (token attr Focus = user id), ahead of the body and before any strike.
function Keeper:focus(p)
 local id=p and p.UserId or nil
 if self.focusId==id then return end
 self.focusId=id
 self.focusSince=workspace:GetServerTimeNow()
 self.token:SetAttribute("Focus",id)
end
-- Is somebody looking straight at this spot?
function Keeper:watched(pos)
 for p in self.crew do
  local r=self.root(p)
  local v=r and pos-r.Position
  if v and v.Magnitude<90 and r.CFrame.LookVector:Dot(v.Unit)>.9 and self.clear(r.Position+V(0,1.4,0),pos+V(0,1.2,0)) then return p end
 end
 return nil
end
local solid=OverlapParams.new()
solid.FilterType=Enum.RaycastFilterType.Include
solid.RespectCanCollide=true
-- Dry, open ground in town with room for him to stand.
function Keeper:standable(spot,near)
 if math.abs(spot.Y-near.Y)>14 or not self:inTown(spot) or self:wet(spot) or self:covered(spot) then return false end
 solid.FilterDescendantsInstances={self.town}
 return #workspace:GetPartBoundsInBox(CFrame.new(spot),V(1.5,3.6,1.5),solid)==0
end
function Keeper:crowded(spot,far)
 for p in self.crew do
  local r=self.root(p)
  if r and (r.Position-spot).Magnitude<far then return true end
 end
 return false
end
-- Peek ----------------------------------------------------------------------------------------------------------
-- A place out of p's sight right behind something solid, and the step sideways that brings him into view.
function Keeper:corner(p,lo,hi)
 local r=self.root(p)
 if not r then return nil end
 local pos=r.Position
 local eye=pos+V(0,1.4,0)
 local look=r.CFrame.LookVector*FLAT
 look=look.Magnitude>.1 and look.Unit or V(0,0,-1)
 local list={}
 for _,q in self.trunks do
  local v=(q-pos)*FLAT
  if v.Magnitude>=lo and v.Magnitude<=hi and v.Unit:Dot(look)>-.2 then table.insert(list,{pos+v+v.Unit*2.1,true}) end
 end
 for i=#list,2,-1 do local j=math.random(i) list[i],list[j]=list[j],list[i] end
 while #list>12 do table.remove(list) end
 for _=1,30 do
  local dir=CFrame.Angles(0,(math.random()-.5)*math.pi*1.25,0):VectorToWorldSpace(look)
  table.insert(list,{pos+dir*(lo+math.random()*(hi-lo)),false})
 end
 local best,score
 for _,c in list do
  local hide=self:ground(c[1]+V(0,3,0),2)
  local head=hide+V(0,1.2,0)
  local hit=workspace:Raycast(head,eye-head,self.rays)
  if not hit or hit.Distance>7 or not self:standable(hide,pos) or self:crowded(hide,18) or self:seen(hide) then continue end
  local toward=((pos-hide)*FLAT).Unit
  local right=V(-toward.Z,0,toward.X)
  local first=math.random()<.5 and 1 or -1
  for _,side in {first,-first} do
   for _,reach in {1.5,2.3,3.2} do
    local out=self:ground(hide+right*side*reach,1)
    if math.abs(out.Y-hide.Y)>1 or self:wet(out) or not self.clear(hide,out) or not self.clear(eye,out+V(0,1.2,0)) then continue end
    local s=reach+math.random()*2-(c[2] and 1.6 or 0)+(self:lit(out) and 1.5 or 0)+toward:Dot(look)*1.5
    if not score or s<score then best,score={hide=hide,out=out,side=side,tree=c[2]},s end
    break
   end
  end
 end
 return best
end
function Keeper:peek(t,p,hops)
 local c=self:corner(p,20,46)
 if not c then return false end
 hops=hops or 0
 self.target=p
 if hops==0 then
  self.counts[p]=(self.counts[p] or 0)+1
  self.sightings+=1
  self.night:SetAttribute("Sightings",self.sightings)
 end
 self.token.CFrame=facing(c.hide,self.root(p).Position)
 self:mode("Watch") -- clients render it as a watch; token attr Peek (-1 | 1) leans him out to his left | right
 self.state="Peek"
 self:focus(p)
 self.peekInfo={player=p,hide=c.hide,out=c.out,side=c.side,tree=c.tree,phase="Hide",at=t+.5+math.random()*.9,
  ends=t+24,looks=0,seen=0,noticed=0,hops=hops}
 self.peekNext=t+25
 return true
end
function Keeper:peekStep(t,dt)
 local k=self.peekInfo
 local r=self.root(k.player)
 local pos=self.token.Position
 -- They walked around the corner: he is right there, and stares.
 for p,e in self.crew do
  local q=self.root(p)
  if q and (q.Position-pos).Magnitude<13 and self.clear(pos,q.Position) then
   if not (self.unleashed and t>=e.safe and self:stare(t,p,"corner",pos)) then self:rest(t,8) end
   return
  end
 end
 if not r or t>=k.ends then self:rest(t,8) return end
 local out=k.phase=="Out"
 local v=(out and k.out or k.hide)-pos
 if v.Magnitude>.05 then pos+=v.Unit*math.min(v.Magnitude,(out and 6 or 14)*math.min(dt,.14)) end
 self.token.CFrame=facing(pos,r.Position)
 set(self.token,"Peek",out and k.side or nil)
 if out then
  k.noticed=if self:watched(pos) then k.noticed+dt else math.max(0,k.noticed-dt*.5)
  if k.noticed>=.4 then
   -- Seen: straight back behind it.
   k.seen+=1
   k.phase="Hide"
   k.at=t+1.6+math.random()*2.2
   k.leave=k.seen>=2 or math.random()<.35
   self.night:SetAttribute("PeekSeen",t)
  elseif t>=k.at then
   -- Nobody noticed. Later in the night he may step out and stare.
   local e=self.crew[k.player]
   if self.unleashed and t>=e.safe and self.sightings>=3 and t-self.startTime>=72 and (r.Position-pos).Magnitude>=18
    and math.random()<.3+self:trait("attack",0) then
    self:stare(t,k.player,"peek",pos)
    return
   end
   k.phase="Hide"
   k.at=t+1.2+math.random()*2
   k.leave=k.looks>=3
  end
 elseif t>=k.at then
  if k.leave then
   -- Gone from there; sometimes he turns up behind something else.
   if not (k.hops<2 and math.random()<.5 and self:peek(t,k.player,k.hops+1)) then self:rest(t,8) end
   return
  end
  k.phase="Out"
  k.at=t+3+math.random()*2.5
  k.looks+=1
  k.noticed=0
  if k.looks==1 and self.style~="Stalker" then self:cry("Click",10) end
 end
end
-- Feign ---------------------------------------------------------------------------------------------------------
-- Somewhere nobody can see, lo-hi studs from `from`; `about` (optional) = a place to stay 14-44 studs away from.
function Keeper:lair(from,lo,hi,about)
 local best,score
 for k=1,22 do
  local a=k*2.39996+math.random()
  local spot=self:ground(from+V(math.cos(a),0,math.sin(a))*(lo+math.random()*(hi-lo))+V(0,3,0),2)
  local d=about and ((about-spot)*FLAT).Magnitude or 26
  if d<14 or d>44 or not self:standable(spot,from) or self:crowded(spot,14) or self:seen(spot) then continue end
  local s=math.abs(d-26)+(spot-from).Magnitude*.4+math.random()*6
  if not score or s<score then best,score=spot,s end
 end
 return best
end
-- He has just lost them. True when he only pretends to leave.
function Keeper:feign(t)
 if not self.temper or self.onRest or self.climaxOn or self.castleInfo or t<self.feignNext then return false end
 local go=self.forceFeign
 if go==nil then go=math.random()<self:trait("feign",0) end
 if not go then return false end
 local last=self.lost or self.seenPos or self.token.Position
 local spot=self:lair(self.token.Position,8,30,last)
 if not spot then return false end
 self.feignNext=t+70
 self.night:SetAttribute("LostTarget",t)
 self:mode("Watch")
 self.state="Feign"
 self.feignInfo={spot=spot,last=last,phase="Leave",ends=t+9}
 return true
end
function Keeper:feignStep(t,dt)
 local k=self.feignInfo
 local pos=self.token.Position
 if k.phase=="Leave" then
  self.door(pos)
  local left=self:walk(t,dt,k.spot,8,false)
  if left<2.6 or (t>=k.ends and not self:seen(self.token.Position)) then
   k.phase="Wait"
   k.ends=t+10+math.random()*7
   self.token:SetAttribute("Walk",false)
   -- Once he actually reaches cover, false footfalls carry on past him. The last clicks give away his lair.
   if self:tell("Retreat",self.token.Position) then k.quietUntil=t+3.5 end
  elseif t>=k.ends then self:rest(t,10) end
  return
 end
 self.token.CFrame=facing(pos,k.last)
 local closest=math.huge
 for p,e in self.crew do
  local r=self.root(p)
  if not r then continue end
  local d=(r.Position-pos).Magnitude
  closest=math.min(closest,d)
  if t>=e.safe and d<=44 and self.clear(pos,r.Position) then
   self.night:SetAttribute("Ambush",t)
   -- Someone who walks right into him gets the stare first.
   if d<13 then self:stare(t,p,"ambush",pos) else self:hunt(t,p,16,pos) end
   return
  end
 end
 if closest<24 and t>=(k.quietUntil or 0) then self:cry("Breath",4) end
 if t>=k.ends then self:rest(t,10) end
end
-- Inspect -------------------------------------------------------------------------------------------------------
-- pos = where whoever did it stood (a root position), look = the thing itself, spot = the hiding place (or nil).
function Keeper:trace(pos,look,spot)
 if not self.crew or not self.temper then return end
 table.insert(self.traces,{pos=pos,look=look,spot=spot,at=workspace:GetServerTimeNow()})
 if #self.traces>8 then table.remove(self.traces,1) end
end
function Keeper:inspect(t)
 for i=#self.traces,1,-1 do
  local k=self.traces[i]
  if t-k.at>100 then table.remove(self.traces,i)
  elseif t-k.at>6 and not self:crowded(k.pos,18) then
   table.remove(self.traces,i)
   self.inspecting=k
   self.nextTime=t+4
   return self:drift(t,k.pos,4.5,nil,"inspect")
  end
 end
 return false
end
-- Called by investigate once he is there (self.lookInto). Leans in and moves his head about (token attr Scan).
function Keeper:lookStep(t)
 local k=self.lookInto
 local pos=self.token.Position
 if not self.lookUntil then
  self.lookUntil=t+3.4
  self.token:SetAttribute("Scan",true)
  self.night:SetAttribute("Inspected",t)
  self:cry("Breath",5,true)
 end
 self.token:SetAttribute("Walk",false)
 self.token.CFrame=facing(pos,k.look)
 for p,e in self.crew do
  local r=self.root(p)
  if r and (r.Position-pos).Magnitude<14 and self.clear(pos,r.Position) then
   if not (self.unleashed and t>=e.safe and self:stare(t,p,"found",pos)) then self:rest(t,8) end
   return
  end
 end
 if t<self.lookUntil then return end
 -- Someone is in there again: he tries the door like any other check, and they get the same warning.
 local id=self.unleashed and k.spot and k.spot:GetAttribute("Occupant")
 local inside=id and game:GetService("Players"):GetPlayerByUserId(id)
 self.token:SetAttribute("Scan",nil)
 self.lookInto,self.lookUntil=nil,nil
 if inside and self.crew[inside] and t>=self.crew[inside].safe then
  self.night.Signal:FireClient(inside,"Search",k.spot)
  self:cry("Rattle",6,true)
  self.searching=k.spot
  self.searchUntil=t+3.4
  return
 end
 self:rest(t,8)
end
-- One of his habits instead of the usual watch or hunt, as often as tonight's temperament has it.
function Keeper:outing(t,p,early)
 if not self.temper or self.drifting then return false end
 if math.random()<self:trait("nose",0) then
  if self:inspect(t) then return true end
  if not early and t-self.lastSearch>35 and self.searches<self:trait("searches",2) and self:searchHide(t,1) then return true end
 end
 return t>=self.peekNext and math.random()<self:trait("peek",0) and self:peek(t,p)
end
-- React ---------------------------------------------------------------------------------------------------------
-- step() calls this while a relay switched on in the last few seconds is on his mind. True when he takes over.
function Keeper:powerReaction(t)
 local info=self.powered
 local age=t-info.at
 if age>9 or self.climaxOn or self.castleInfo then self.powered=nil return false end
 if self.state=="Hunt" then
  -- Mid-chase the light staggers him: a moment's head start.
  self.powered=nil
  self.lunging=nil
  self.stumble=t+1.5
  self:act("Flinch",info.pos,1.3)
  self:cry("Howl",10,true)
  self.night:SetAttribute("PowerReaction",t)
  return false
 end
 if age<1.7 or self.state=="Stare" or self.drifting then return false end
 self.powered=nil
 local p,bd=info.player,nil
 if not (p and self.root(p)) then
  p=nil
  for q in self.crew do
   local r=self.root(q)
   local d=r and (r.Position-info.pos).Magnitude
   if d and (not bd or d<bd) then p,bd=q,d end
  end
 end
 if not p then return false end
 local here=self.root(p).Position
 local pos=self.token.Position
 local shown=self.state~="Quiet" and (pos-here).Magnitude<80 and self.clear(here+V(0,1.4,0),pos+V(0,1.2,0))
 if not shown then pos=self:shadow(p,30+math.random()*9) end
 if not pos or (not shown and self:crowded(pos,20)) then
  self.farAt=t -- nowhere to be seen from: they hear him instead
  return false
 end
 self.target=p
 self.counts[p]=(self.counts[p] or 0)+1
 self.sightings+=1
 self.night:SetAttribute("Sightings",self.sightings)
 self.token.CFrame=facing(pos,info.pos)
 self:mode("Watch")
 self.state="React"
 self.reactInfo={flee=t+2.1,ends=t+9}
 self:act("Flinch",info.pos,2)
 self:cry("Howl",10,true)
 self.night:SetAttribute("PowerReaction",t)
 return true
end
function Keeper:reactStep(t,dt)
 local k=self.reactInfo
 if t<k.flee then return end
 local pos=self.token.Position
 if not k.goal then
  k.goal=self:lair(pos,14,34) or self:street(pos)
  if not k.goal then self:rest(t,12) return end
 end
 self.door(pos)
 local left=self:walk(t,dt,k.goal,11,false)
 if left<3 or t>=k.ends or (t-k.flee>2.5 and not self:seen(self.token.Position)) then self:rest(t,12) end
end
-- Blinded by a flash (Rounds' FieldAction). Returns false when he isn't there to be blinded.
function Keeper:blind(t,seconds,from)
 if not self.crew or self.state=="Quiet" or self.state=="Take" or self.state=="Glimpse" or t<self.blindNext then return false end
 self.blindUntil=t+seconds
 self.blindNext=t+seconds+((Config.Flash or {}).Rest or 6)
 self.token:SetAttribute("BlindedUntil",self.blindUntil)
 self.token:SetAttribute("Walk",false)
 self.lunging,self.breaking=nil,nil
 self:act("Flinch",from,seconds)
 self:cry("Shriek",6,true)
 return true
end
-- True while he can't see. Coming round mid-chase he has lost the trail unless they are still in front of him.
function Keeper:dazed(t)
 if not self.blindUntil then return false end
 if t<self.blindUntil then self.token:SetAttribute("Walk",false) return true end
 self.blindUntil=nil
 self.token:SetAttribute("BlindedUntil",nil)
 self.stumble=t+1.2
 self.seenAt=t-((Config.Chase or {}).Scent or 2.5)
 return false
end
-- Desperation ---------------------------------------------------------------------------------------------------
-- The final run gets worse by the second: shorter breaths between attacks, a slightly faster lope (always slower than a
-- sprint), more screaming, and from stage 2 he tears open hiding places. Night attr Desperation = 1..3.
function Keeper:despair(t)
 self.climaxAt=self.climaxAt or t
 self.desperate=math.clamp((t-self.climaxAt)/math.max(1,Config.Climax*.8),0,1)
 local stage=self.desperate<.34 and 1 or self.desperate<.72 and 2 or 3
 if stage~=self.despairStage then
  self.despairStage=stage
  self.night:SetAttribute("Desperation",stage)
  if stage>1 then self:cry(stage==3 and "Shriek" or "Howl",8,true) end
  self.despairCry=t+8
 elseif stage>1 and t>=self.despairCry then
  self.despairCry=t+(stage==3 and 5 or 8)+math.random()*3
  self:cry(math.random()<.5 and "Groan" or "Howl",4)
 end
end
-- A pause between attacks in the final run.
function Keeper:pause(seconds)
 return seconds*(1-.55*(self.desperate or 0))
end
end
