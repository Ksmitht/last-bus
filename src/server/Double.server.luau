-- The Double (Classic): the Night Caller wears a teammate's face. Now and then one survivor sees a copy of a living
-- teammate who is really far away and out of their sight: at the end of a street, outside a window or down a hallway.
-- Rarely it is a copy of themselves, across the street. This script picks who, whom, where and when it ends;
-- Double.client draws it for that one player. Nothing here touches the AI, and nobody can be hurt by it.
--   Night.Double -> client: "Show", data {id, kind, variant, who, pos, time, at} | "Break", id, "Lit"|"Near" | "End", id
--   kind = Street | Window | Hall; variant = Still | Mirror (copies you, a moment late) | Wave; who = the Player it copies.
-- Clients send nothing: the light and the distance are judged from the server's own view of the player.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local night=Storage:WaitForChild("Night")
local Land=require(Storage:WaitForChild("Land"))
local town=workspace:WaitForChild("Briar Glen")
local V,C=Vector3.new,CFrame.new
local flat=V(1,0,1)
local rng=Random.new()
local MAX=2 -- per player per night (of those, at most one of themselves)
local QUIET=95 -- nothing in the first seconds of the night: the opening and his first walk past are over by then
local CALM=20 -- seconds since his last stare or chase
local GAP=60 -- between two for the same player, even when the Director asks
local LIT=.9 -- seconds of torchlight that break it
local GRACE=1.6 -- it needs a moment to be seen first
local NEAR={Street=13,Window=8,Hall=9}
local remote=Instance.new("RemoteEvent")
remote.Name="Double"
remote.Parent=night
local function now() return workspace:GetServerTimeNow() end
local function testing() return workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("DoubleInTests") end

local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={town,workspace.Terrain}
rays.IgnoreWater=true
rays.RespectCanCollide=true
local standing=OverlapParams.new()
standing.FilterType=Enum.RaycastFilterType.Include
standing.FilterDescendantsInstances={town}
standing.RespectCanCollide=true
-- In plain sight, looking through window glass.
local function sees(a,b)
 local glass=town:FindFirstChild("Windows")
 for _=1,5 do
  local d=b-a
  local hit=workspace:Raycast(a,d,rays)
  if not hit then return true end
  if not glass or not hit.Instance:IsDescendantOf(glass) then return false end
  if (b-hit.Position).Magnitude<.4 then return true end
  a=hit.Position+d.Unit*.3
 end
 return false
end
local function root(p)
 local c=p.Character
 return c and c:FindFirstChild("HumanoidRootPart")
end
local function flatTo(a,b) return ((a-b)*flat).Magnitude end
local function inCastle(pos)
 local castle=town:FindFirstChild("Castle")
 local slots=castle and castle:FindFirstChild("Slots")
 for _,o in slots and slots:GetChildren() or {} do
  if o.Name~="Inside" then continue end
  local q,h=o.CFrame:PointToObjectSpace(pos),o.Size/2
  if math.abs(q.X)<=h.X and math.abs(q.Y)<=h.Y+1 and math.abs(q.Z)<=h.Z then return true end
 end
 return false
end
-- Up, free and in the open town. Hands: also not busy with a fuse box, a carry or a tool.
local function abroad(p,hands)
 local r=root(p)
 if not r or p.Parent~=Players or p:GetAttribute("Status")~="Playing" or p:GetAttribute("Role")=="Keeper" or p:GetAttribute("InDepot") then return nil end
 for _,k in {"Hiding","Venting","SecurityFeed","CarriedBy"} do if p:GetAttribute(k) then return nil end end
 if (p:GetAttribute("FieldRoom") or "")~="" or r.Position.Y< -100 or inCastle(r.Position) then return nil end
 if hands and (p:GetAttribute("Carrying") or (p:GetAttribute("Fixing") or "")~="" or (p:GetAttribute("FieldUse") or "")~="") then return nil end
 return r
end

-- The real one ------------------------------------------------------------------------------------------------
local lastDanger=-math.huge
local function token()
 local marks=town:FindFirstChild("Marks")
 return marks and marks:FindFirstChild("Presence") or workspace:FindFirstChild("Presence")
end
local function danger()
 local tok=token()
 local mode=tok and tok:GetAttribute("Mode")
 return mode=="Hunt" or mode=="Take" or night:GetAttribute("Stare")~=nil or (night:GetAttribute("StalkPhase") or "")~=""
end
local function busy()
 local tok=token()
 local mode=tok and tok:GetAttribute("Mode") or "Quiet"
 return mode~="Quiet" and mode~="Patrol"
end
local function live()
 return night:GetAttribute("Phase")=="Night" and night:GetAttribute("Mode")~="Hunter" and not night:GetAttribute("Climax")
end
local rows={} -- player -> {count, own, nextAt, last}
local active={} -- player -> the double they are seeing
local serial=0
-- nil when this player may see one now, else why not.
local function refused(p,t)
 local row=rows[p]
 if not live() then return "phase" end
 local from=night:GetAttribute("OpeningAt")
 if not from or t-from<QUIET then return "opening" end
 if (night:GetAttribute("Ends") or 0)-t<40 then return "ending" end
 if not row or row.count>=MAX then return "limit" end
 if active[p] then return "active" end
 if row.last and t-row.last<GAP then return "gap" end
 if danger() or busy() or t-lastDanger<CALM then return "danger" end
 if t<(night:GetAttribute("Quiet") or 0) or t-(night:GetAttribute("ScareAt") or 0)<12 or t-(night:GetAttribute("LastEncounterAt") or 0)<12 then return "quiet" end
 if not abroad(p,true) then return "busy" end
 return nil
end

-- Places ------------------------------------------------------------------------------------------------------
local function feetAt(x,z,y,drop)
 local hit=workspace:Raycast(V(x,y,z),V(0,-drop,0),rays)
 if not hit or hit.Normal.Y<.8 then return nil end
 local feet=hit.Position
 if Land.inWater and Land.inWater(feet+V(0,3,0))>.1 then return nil end
 if #workspace:GetPartBoundsInBox(C(feet+V(0,3.4,0)),V(2.6,4.6,2.6),standing)>0 then return nil end
 return feet
end
local function roofed(pos) return workspace:Raycast(pos,V(0,14,0),rays)~=nil end
local roads
local function streets()
 if roads then return roads end
 roads={}
 local nav=town:FindFirstChild("Nav")
 for _,q in nav and nav:GetChildren() or {} do
  if q:IsA("BasePart") and not q:GetAttribute("Ford") then table.insert(roads,q.Position) end
 end
 return roads
end
-- Each returns samples {x, z, y to look down from, how far down, indoors}.
local places={}
function places.Street(pos,_,own)
 local out={}
 local lo,hi=28,47
 if night:GetAttribute("Modifier")=="ThickFog" or night:GetAttribute("RegionEvent")=="Heavy Fog" then lo,hi=22,31
 elseif own then lo,hi=22,38 end
 for _,q in streets() do
  local d=flatTo(q,pos)
  if d>=lo and d<=hi and math.abs(q.Y-pos.Y)<9 then table.insert(out,{q.X,q.Z,q.Y+2,8,false}) end
 end
 return out
end
-- Outside a ground-floor pane of the room they are in. Window frames are built facing +Z, away from the room.
function places.Window(pos)
 local out={}
 local glass=town:FindFirstChild("Windows")
 for _,pane in glass and glass:GetChildren() or {} do
  if not pane:IsA("BasePart") then continue end
  local d=pos-pane.Position
  local outward=-pane.CFrame.LookVector
  if d.Magnitude>26 or d.Magnitude<4 or outward:Dot(d.Unit)>-.35 then continue end
  for _,away in {5,8,11} do
   if d.Magnitude+away<11 then continue end
   local q=pane.Position+outward*away
   table.insert(out,{q.X,q.Z,pane.Position.Y+1,8,false})
  end
 end
 return out
end
function places.Hall(pos,look)
 local out={}
 for a=-4,4 do
  local dir=CFrame.Angles(0,a*.2,0):VectorToWorldSpace(look)
  for _,d in {34,29,24,19} do
   local q=pos+dir*d
   table.insert(out,{q.X,q.Z,pos.Y+1,6,true})
  end
 end
 return out
end
-- A spot in view, but not dead ahead, where someone could stand and nobody else is near.
local function findSpot(p,kind,own)
 local r=root(p)
 local look=r.CFrame.LookVector*flat
 look=look.Magnitude>.1 and look.Unit or V(0,0,-1)
 local eye=r.Position+V(0,1.5,0)
 local list=places[kind](r.Position,look,own)
 rng:Shuffle(list)
 local tok=token()
 local best,score
 local tried=0
 for _,q in list do
  local d=(V(q[1],0,q[2])-r.Position)*flat
  local aim=d.Magnitude>1 and look:Dot(d.Unit) or 0
  if aim<.5 then continue end
  tried+=1
  if tried>40 then break end
  local s=math.abs(aim-.83)+rng:NextNumber()*.25
  if score and s>=score then continue end
  local feet=feetAt(q[1],q[2],q[3],q[4])
  if not feet or q[5]~=roofed(feet+V(0,3,0)) or inCastle(feet+V(0,3,0)) then continue end
  if not sees(eye,feet+V(0,4.6,0)) or not sees(eye,feet+V(0,3,0)) then continue end
  if q[5] and math.abs(feet.Y-(r.Position.Y-3))>1.5 then continue end
  if tok and flatTo(tok.Position,feet)<18 then continue end
  local clear=true
  for _,o in Players:GetPlayers() do
   local other=o~=p and root(o)
   if other and flatTo(other.Position,feet)<16 then clear=false break end
  end
  if clear then best,score=feet,s end
 end
 return best
end
-- Living teammates who can't be seen from here, far enough that a copy of them could be anywhere.
local function mates(p)
 local r=root(p)
 local out={}
 if not r then return out end
 for _,o in Players:GetPlayers() do
  local q=o~=p and abroad(o)
  local d=q and (q.Position-r.Position).Magnitude
  if d and d>70 and (d>115 or not sees(r.Position+V(0,1.5,0),q.Position+V(0,1.5,0))) then table.insert(out,o) end
 end
 return out
end

-- One double --------------------------------------------------------------------------------------------------
local function stage(p,own,kind,variant)
 local r=root(p)
 local who=p
 if not own then
  local list=mates(p)
  if #list==0 then return nil,"mate" end
  who=list[rng:NextInteger(1,#list)]
 end
 local kinds=if kind then {kind} elseif own then {"Street"} elseif roofed(r.Position) then {"Window","Hall"} else {"Street"}
 rng:Shuffle(kinds)
 local pos
 for _,k in kinds do
  pos=findSpot(p,k,own)
  if pos then kind=k break end
 end
 if not pos then return nil,"spot" end
 if not own and flatTo(root(who).Position,pos)<45 then return nil,"mate" end
 local t=now()
 local row=rows[p]
 row.count+=1
 row.own=row.own or own
 row.last=t
 serial+=1
 variant=variant or (own and (rng:NextNumber()<.6 and "Still" or "Mirror")) or ({"Still","Mirror","Wave"})[rng:NextInteger(1,3)]
 local data={id=serial,kind=kind,variant=variant,who=who,pos=pos,time=rng:NextNumber(13,19),at=t}
 active[p]={data=data,char=p.Character,lit=0,away=0}
 night:SetAttribute("ScareAt",t)
 p:SetAttribute("DoubleWanted",nil)
 remote:FireClient(p,"Show",data)
 return data
end
local function finish(p,reason)
 local a=active[p]
 if not a then return end
 active[p]=nil
 if rows[p] then rows[p].ended=reason end
 if p.Parent~=Players then return end
 if reason=="Lit" or reason=="Near" then remote:FireClient(p,"Break",a.data.id,reason)
 else remote:FireClient(p,"End",a.data.id) end
end
-- Why this double is over, or nil. Lit and Near break it in front of them; anything else just takes it away.
local function judge(p,a,t,dt)
 local data=a.data
 local pos=data.pos
 local r=abroad(p,true)
 if not live() or not r or p.Character~=a.char or danger() then return "Cut" end
 local tok=token()
 if tok and busy() and (flatTo(tok.Position,r.Position)<45 or flatTo(tok.Position,pos)<30) then return "Cut" end
 if data.who~=p then
  -- The real one must not walk into the picture.
  local q=abroad(data.who)
  if not q or (q.Position-r.Position).Magnitude<52 or flatTo(q.Position,pos)<35 then return "Cut" end
 end
 for _,o in Players:GetPlayers() do
  local other=o~=p and root(o)
  if other and (other.Position-pos).Magnitude<11 then return "Cut" end
 end
 local d=(pos-r.Position)*flat
 if d.Magnitude<NEAR[data.kind] and math.abs(pos.Y-(r.Position.Y-3))<7 then return "Near" end
 local age=t-data.at
 if age>data.time then return "Time" end
 local look=r.CFrame.LookVector*flat
 local aim=look.Magnitude>.1 and look.Unit:Dot(d.Unit) or 0
 if age>GRACE and p:GetAttribute("LightOn") and d.Magnitude<52 and aim>.97 and sees(r.Position+V(0,1.5,0),pos+V(0,4,0)) then
  a.lit+=dt
  if a.lit>=LIT then return "Lit" end
 else a.lit=math.max(0,a.lit-dt*.5) end
 -- Look away for a moment and nobody is there any more.
 a.away=aim<.1 and a.away+dt or 0
 if age>5 and a.away>1 then return "Away" end
 return nil
end

-- Schedule ----------------------------------------------------------------------------------------------------
local function clear()
 for p in active do finish(p,"Cut") end
 table.clear(rows)
end
local function plan(first) return now()+(first and rng:NextNumber(QUIET+20,250) or rng:NextNumber(150,280)) end
local function consider(p,t)
 local row=rows[p]
 local wanted=p:GetAttribute("DoubleWanted")
 wanted=type(wanted)=="number" and math.abs(t-wanted)<=20 and wanted or nil
 if not wanted and t<row.nextAt then return end
 if refused(p,t) then return end
 -- One roll per request or turn, so that retrying doesn't make a copy of themselves any likelier.
 local turn=wanted or row.nextAt
 if row.turn~=turn then
  row.turn=turn
  row.roll=rng:NextNumber()
 end
 local own=not row.own and row.roll<(#mates(p)>0 and .1 or .3)
 if stage(p,own) then
  row.nextAt=plan()
  row.tries=0
 elseif not wanted then
  -- No teammate far away, or no room here: keep trying for a while, then wait for another turn.
  row.tries=(row.tries or 0)+1
  if row.tries>=25 then
   row.tries=0
   row.nextAt=t+rng:NextNumber(45,90)
  end
 end
end
night:GetAttributeChangedSignal("Phase"):Connect(clear)
night:GetAttributeChangedSignal("Round"):Connect(clear)
Players.PlayerRemoving:Connect(function(p)
 finish(p,"Cut")
 rows[p]=nil
end)
if Run:IsStudio() and workspace:GetAttribute("LastBusTest") then
 local acts={}
 function acts.stage(p,own,kind,variant)
  local why=refused(p,now())
  if why then return nil,why end
  return stage(p,own,kind,variant)
 end
 function acts.refused(p) return refused(p,now()) end
 function acts.row(p) return rows[p] and table.clone(rows[p]) end
 function acts.active(p) return active[p]~=nil end
 -- Forget the count, the gap and the last danger. The other rules stay.
 function acts.fresh(p)
  finish(p,"Cut")
  rows[p]={count=0,nextAt=math.huge}
  lastDanger=-math.huge
  night:SetAttribute("ScareAt",0)
 end
 function acts.cap(p) rows[p].count,rows[p].last=MAX,nil end
 local fn=Instance.new("BindableFunction")
 fn.Name="Test"
 fn.OnInvoke=function(name,...) return acts[name](...) end
 fn.Parent=script
end
local slow=0
local before=now()
while true do
 task.wait(.1)
 local t=now()
 local dt=math.clamp(t-before,0,.3)
 before=t
 if not live() or testing() then
  -- The final run keeps the count: only a new phase or round clears it.
  for p in table.clone(active) do finish(p,"Cut") end
  continue
 end
 if danger() then lastDanger=t end
 for p,a in table.clone(active) do
  local ok,why=pcall(judge,p,a,t,dt)
  if not ok then warn("Last Bus double: "..tostring(why)) end
  if not ok or why then finish(p,ok and why or "Cut") end
 end
 slow+=dt
 if slow<1 then continue end
 slow=0
 for _,p in Players:GetPlayers() do
  if not rows[p] then rows[p]={count=0,nextAt=plan(true)} end
  local ok,err=pcall(consider,p,t)
  if not ok then warn("Last Bus double: "..tostring(err)) end
 end
end
