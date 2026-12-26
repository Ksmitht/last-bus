-- The fast start. Rolls tonight's opening scenario (clients stage it from Night attrs Opening and OpeningAt) and, in
-- Classic, runs the first real encounter in place of the AI's own step, in seconds from OpeningAt (Config.Stalk):
--   Wait     he stays off stage until At
--   Stalk    he walks in out of the fog toward the group, in view
--   Stare    he stops and looks at one of them
--   Charge   he runs at them (doors and windows break as in any hunt); they can outrun him or hide
--   Retreat  he backs off into the fog on foot and is gone by End
-- Nobody can be caught before Grace, so a charge that lands only brushes past them.
local Config=require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local V=Vector3.new
local FLAT=V(1,0,1)
local rng=Random.new()
local Opening={}
local run=nil

function Opening.roll()
 local list=Config.Openings
 if table.find(list,Config.Opening) then return Config.Opening end
 return list[rng:NextInteger(1,#list)]
end

local function facing(a,b)
 local d=(b-a)*FLAT
 return d.Magnitude<.01 and CFrame.new(a) or CFrame.lookAt(a,a+d)
end
local function enter(r,phase,t)
 r.phase=phase
 r.since=t
 r.night:SetAttribute("StalkPhase",phase=="Wait" and "" or phase)
end
-- Take the token over in an upright, visible pose. State "Opening" keeps the AI's own branches (and hide()) off it.
local function pose(ai)
 ai:mode("Watch")
 ai.state="Opening"
end
local function release(r)
 r.ai.onRest=nil
 if r.lope then r.ai.lope=r.lope r.lope=nil end
end

-- Hand the AI back as it is (the final run or the castle began, or the night is over).
function Opening.stop()
 local r=run
 if not r then return end
 run=nil
 release(r)
 r.night:SetAttribute("StalkPhase","")
 if r.ai.crew and r.ai.state=="Opening" then r.ai:rest(workspace:GetServerTimeNow(),1.5) end
end
function Opening.phase() return run and run.phase or nil end

-- After ai:start(crew). at = OpeningAt. Returns whether tonight has the encounter.
function Opening.begin(ai,crew,night,at)
 Opening.stop()
 local S=Config.Stalk
 night:SetAttribute("StalkPhase","")
 night:SetAttribute("StalkResult","")
 if S.Enabled==false or (workspace:GetAttribute("LastBusTest") and S.InTests~=true) then return false end
 for _,e in crew do e.safe=math.max(e.safe or 0,at+S.Grace) end
 run={ai=ai,crew=crew,night=night,at=at,nextTry=0}
 enter(run,"Wait",at)
 return true
end

-- The survivor in the open with the others closest around them, so most of the group sees him.
local function pick(r)
 local list={}
 for p in r.crew do
  local root=r.ai.root(p)
  if root then table.insert(list,{p,root.Position}) end
 end
 local best,score
 for _,a in list do
  local s=rng:NextNumber(0,4)
  for _,b in list do s+=(a[2]-b[2]).Magnitude end
  if not score or s<score then best,score=a[1],s end
 end
 return best
end
local function nearest(r,pos)
 local best,bd=nil,math.huge
 for p in r.crew do
  local root=r.ai.root(p)
  local d=root and (root.Position-pos).Magnitude
  if d and d<bd then best,bd=root,d end
 end
 return best,bd
end

-- Dry open ground in plain view of p, as far out as possible and close to where they are looking.
local function entrance(r,p)
 local S,ai=Config.Stalk,r.ai
 local root=ai.root(p)
 local here=root.Position
 local look=root.CFrame.LookVector*FLAT
 look=look.Magnitude>.1 and look.Unit or V(0,0,-1)
 for _,far in {S.From,S.From-9,S.From-18} do
  local best,score
  for i=0,12 do
   local a=math.rad(28*math.ceil(i/2))*(i%2==0 and 1 or -1)
   local goal=ai:ground(here+CFrame.Angles(0,a,0):VectorToWorldSpace(look)*far+V(0,4,0),2)
   local rise=goal.Y-here.Y
   if rise>16 or rise<-9 or not ai:inTown(goal) or ai:wet(goal) or ai:covered(goal) then continue end
   if not ai.clear(here+V(0,1.4,0),goal+V(0,1.2,0)) then continue end
   local _,close=nearest(r,goal)
   if close<28 then continue end
   local s=i+rng:NextNumber(0,1.5)-(ai:lit(goal) and 2 or 0)
   if not score or s<score then best,score=goal,s end
  end
  if best then return best end
 end
 -- Indoors, or walled in on every side: he comes from somewhere out of sight, or up the street.
 local spot=ai:shadow(p,38)
 if spot and (spot-here).Magnitude>=22 then return spot end
 return ai:unseen(here,44,26) or ai:street(here)
end

-- Somewhere dry down the streets, away from whoever is nearest.
local function exit(r)
 local ai=r.ai
 local pos=ai.token.Position
 local root=nearest(r,pos)
 local away=root and (pos-root.Position)*FLAT or -ai.token.CFrame.LookVector*FLAT
 away=away.Magnitude>.1 and away.Unit or V(0,0,-1)
 local best,score
 for _,q in ai.nav do
  local v=(q-pos)*FLAT
  local d=v.Magnitude
  if d<28 or d>100 or ai:wet(q) then continue end
  local dot=v.Unit:Dot(away)
  if dot<.15 then continue end
  local s=math.abs(d-62)-dot*28
  if not score or s<score then best,score=q,s end
 end
 return best and ai:ground(best+V(0,4,0),2)
end

local function finish(r,t)
 local S,ai=Config.Stalk,r.ai
 run=nil
 release(r)
 ai:mode("Quiet")
 -- A breather, then the normal night. Anything loud or luring from before this moment is forgotten.
 ai.nextTime=math.max(t+10,r.at+S.End+rng:NextNumber(8,16))
 ai.noiseAt=math.max(ai.noiseAt or 0,r.at+S.Grace)
 ai.lureSeen=math.max(ai.lureSeen or 0,r.night:GetAttribute("LureTime") or 0)
 ai.nextGlimpse=math.max(ai.nextGlimpse,ai.nextTime+20)
 r.night:SetAttribute("StalkPhase","")
end
local function retreat(r,t,why)
 local S,ai=Config.Stalk,r.ai
 release(r)
 ai:clearAct()
 pose(ai)
 r.goal=exit(r)
 r.night:SetAttribute("StalkResult",why)
 enter(r,"Retreat",t)
 ai:cry("Howl",20)
 -- The body takes about 2 s to fade once he goes Quiet.
 r.untilTime=math.max(t,math.min(t+9,r.at+S.End-2))
end
local function charge(r,t,p)
 local S,ai=Config.Stalk,r.ai
 local seconds=math.min(S.Charge,r.at+S.Away-t)
 if not p or seconds<3 then retreat(r,t,"None") return end
 -- A chase everyone gets doesn't count against the "never seen" badge or tonight's grudges.
 local seen=ai.counts[p]
 ai:hunt(t,p,seconds,ai.token.Position)
 ai.counts[p]=seen
 r.lope=ai.lope
 ai.lope=S.Speed/Config.Chase.Lope*(ai.nightmare and 1.08 or 1)
 ai.onRest=function(at)
  local root=ai.root(p)
  local hit=root~=nil and (root.Position-ai.token.Position).Magnitude<7
  if hit then r.night.Signal:FireClient(p,"Brush",ai.token.Position) end
  retreat(r,at,hit and "Swipe" or "Lost")
  return true
 end
 enter(r,"Charge",t)
end

-- Runs him while the encounter lasts. Returns false when the AI should take its own step.
function Opening.step(t,dt)
 local r=run
 if not r then return false end
 local S,ai=Config.Stalk,r.ai
 if ai.climaxOn or ai.castleInfo then Opening.stop() return false end
 local elapsed=t-r.at
 if r.phase=="Wait" then
  if elapsed<S.At or t<r.nextTry then return true end
  if elapsed>S.At+10 then
   -- Nobody was out in the open the whole time.
   r.night:SetAttribute("StalkResult","None")
   finish(r,t)
   return true
  end
  r.nextTry=t+.5
  local p=pick(r)
  local spot=p and entrance(r,p)
  if spot then
   ai.target=p
   ai.token.CFrame=facing(spot,ai.root(p).Position)
   pose(ai)
   enter(r,"Stalk",t)
  end
  return true
 end
 if r.phase=="Charge" then
  if ai.state=="Take" then ai:carry(t) else ai:pursue(t,dt) end
  return true
 end
 local pos=ai.token.Position
 if r.phase=="Retreat" then
  local left=0
  if r.goal then
   ai.door(pos)
   local v=r.goal-pos
   left=ai:walk(t,dt,r.goal,S.Back,v.Magnitude<32 and ai.clear(pos,r.goal) and ai:smooth(pos,r.goal))
  else ai.token:SetAttribute("Walk",false) end
  if t>=r.untilTime or (t-r.since>2.5 and (left<4 or not ai:seen(ai.token.Position))) then finish(r,t) end
  return true
 end
 local root=ai.root(ai.target)
 if not root then
  -- They hid or left: someone else then, or nobody.
  local p=pick(r)
  if not p then retreat(r,t,"None") return true end
  ai.target=p
  root=ai.root(p)
 end
 local live=ai:ground(root.Position,0)
 local dist=(live-pos).Magnitude
 local visible=ai.clear(pos,live)
 if r.phase=="Stalk" then
  local late=t>=math.min(r.since+11,r.at+S.At+12)
  local _,close=nearest(r,pos)
  if late or close<20 or (visible and (dist<=S.To or t-r.since>=7)) then
   ai.token:SetAttribute("Walk",false)
   ai:cry("Stare",6,true)
   enter(r,"Stare",t)
  else
   ai.door(pos)
   ai:walk(t,dt,live,S.Walk,visible and dist<70 and ai:smooth(pos,live))
  end
  return true
 end
 -- Stare
 ai.token.CFrame=facing(pos,root.Position)
 if t-r.since>=S.Stare or (dist<12 and t-r.since>=2) then charge(r,t,ai.target) end
 return true
end
return Opening
