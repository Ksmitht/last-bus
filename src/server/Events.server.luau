-- Town events: every 40-70 s of night something happens near a random playing survivor (a phone ringing in a house, a
-- car alarm, a dog, a porch light snapping off, a distant howl, crows, or a "mimic" voice calling from the fog).
-- Clients play the 3D sound via Night.TownEvent. Lure events set Night.LurePos/LureTime and the Night Caller drifts there.
-- Mimic: a voice ("over here…", "help me…") from a walkable spot 30-60 studs away that the player can't see.
-- Crows: also burst out wherever he begins a watch (a tell), without a lure.
-- Encounters (second half of this file): from 70-90 s in, every 50-85 s, something is seen or felt near one survivor.
-- The server picks the spot or path; Encounters.client draws it from Night.Encounter (kind, data).
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local town=workspace:WaitForChild("Briar Glen")
local Director=require(script.Parent:WaitForChild("Director")) -- Director.live (Classic nights) decides who, which and when
local remote=night:FindFirstChild("TownEvent") or Instance.new("RemoteEvent")
remote.Name="TownEvent" remote.Parent=night
local now=function() return workspace:GetServerTimeNow() end
local rng=Random.new()
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={town,workspace.Terrain} -- hills hide a calling voice too
rays.IgnoreWater=true
rays.RespectCanCollide=true
local standing=OverlapParams.new()
standing.FilterType=Enum.RaycastFilterType.Include
standing.FilterDescendantsInstances={town}
standing.RespectCanCollide=true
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
local skip={Cabinets=true,Relays=true,["Last Bus"]=true,Lobby=true,Expansion=true}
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
-- The car whose alarm goes off: an abandoned sedan CAR_NEAR-CAR_FAR studs from a survivor (`first` if they have one, else
-- anyone), the one that has been quiet longest. No car sounds twice within CAR_REST s, unless a test asks (`again`).
local CAR_NEAR,CAR_FAR,CAR_REST=24,110,240
local rang={} -- body -> server time of its last alarm
local function alarmCar(first,everyone,again)
 local streets=town:FindFirstChild("Streets")
 local flat=Vector3.new(1,0,1)
 local function pick(origin)
  local best,oldest={},nil
  for _,m in streets and streets:GetChildren() or {} do
   local body=m.Name=="Abandoned sedan" and m:FindFirstChild("Body")
   if not body or not body:IsA("BasePart") then continue end
   local d=((body.Position-origin)*flat).Magnitude
   local last=rang[body] or -math.huge
   if d<CAR_NEAR or d>CAR_FAR or (not again and now()-last<CAR_REST) then continue end
   if not oldest or last<oldest then best,oldest={},last end
   if last==oldest then table.insert(best,body) end
  end
  return #best>0 and best[rng:NextInteger(1,#best)] or nil
 end
 local body=pick(first)
 for _,origin in everyone do body=body or pick(origin) end
 if body then rang[body]=now() end
 return body
end
-- Where he walks to for that car: standing room right beside it. The car itself is solid, so no route ends inside it.
local function besideCar(body)
 local side,nose=body.Size.X/2+2.5,body.Size.Z/2+2.5
 local fallback
 for _,o in {Vector3.new(side,0,0),Vector3.new(-side,0,0),Vector3.new(0,0,nose),Vector3.new(0,0,-nose)} do
  local at=body.CFrame:PointToWorldSpace(o)
  local spot=floorAt(at.X,at.Z,body.Position.Y)
  fallback=fallback or spot
  local hit=workspace:Raycast(spot,body.Position-spot,rays)
  if math.abs(spot.Y-3-(body.Position.Y-body.Size.Y/2))<3 and (not hit or hit.Instance:IsDescendantOf(body.Parent))
   and #workspace:GetPartBoundsInBox(CFrame.new(spot+Vector3.new(0,.2,0)),Vector3.new(2,4.6,2),standing)==0 then return spot end
 end
 return fallback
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
function trigger(kind,ask)
 local list={}
 local chosen
 for _,p in Players:GetPlayers() do
  local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if p:GetAttribute("Status")=="Playing" and r and p:GetAttribute("Role")~="Keeper" and p:GetAttribute("FieldRoom")~="Underground" then
   table.insert(list,r.Position)
   if ask and ask.who==p.UserId then chosen=r.Position end
  end
 end
 if #list==0 then return nil end
 local origin=chosen or list[rng:NextInteger(1,#list)]
 local asked=kind~=nil and not ask
 -- The director may want it from another side than the last one. Same distances, a few more tries.
 local away=ask and ask.away
 local function spot(f,...)
  local pos
  for _=1,away and 6 or 1 do
   pos=f(origin,...)
   local d=pos-origin
   if not away or d.X*away.x+d.Z*away.z<0 then break end
  end
  return pos
 end
 if not kind then
  local pool=rotation()
  kind=pool[rng:NextInteger(1,#pool)]
 end
 local pos
 local lure -- where he goes, if that isn't where the sound is
 -- An alarm needs a car. With none in range a dog barks instead.
 local car=kind=="Alarm" and alarmCar(origin,list,asked)
 if kind=="Alarm" and not car then kind="Dog" end
 if kind=="Phone" then
  local panel=nearestDoor(origin)
  pos=panel and panel.Position-panel.CFrame.LookVector*6 or spot(around,30,60)
 elseif kind=="Lamp" then
  local lights=candidates(origin,18,95)
  if #lights==0 then kind="Mimic" pos=spot(hiddenCall)
  else
   local light=lights[rng:NextInteger(1,#lights)]
   local p=light.Parent
   snapped[light]={enabled=light.Enabled}
   pos=p.Position
   task.delay(.55,function()
    if snapped[light] then light.Enabled=false p:SetAttribute("Snapped",true) end
   end)
  end
 elseif kind=="Mimic" then pos=spot(hiddenCall)
 elseif kind=="Crows" then pos=spot(around,20,60)+Vector3.new(0,9,0)
 elseif kind=="Alarm" then pos=car.Position lure=besideCar(car) -- clients flash and sound the car at pos
 elseif kind=="Howl" then pos=spot(around,110,160)
 else pos=spot(around,40,85) end
 if lureKinds[kind] and not (ask and ask.quiet) then
  night:SetAttribute("LurePos",lure or pos)
  night:SetAttribute("LureTime",now())
 end
 night:SetAttribute("LastEvent",kind)
 night:SetAttribute("ScareAt",now())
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
-- Encounters ---------------------------------------------------------------------------------------------------
--   Runner     a shadow stands in the road looking at you, then flees down the street into the fog.
--   Stranger   someone behind a dark window; the room is lit for as long as they stand there.
--   Waiting    a passenger in the road with their back to you, who slowly turns round.
--   Footsteps  steps come up behind you and stop.
--   Door       knocking and a rattling handle on a shut door nearby. He hears it too (a lure).
--   Surge      the working lamps around you die one after another, toward you, then come back.
--   Static     your walkie wakes up by itself.
-- None of them hurt. No encounters during the final run, or while he is already hunting someone.
local V=Vector3.new
local flat=V(1,0,1)
local stage=night:FindFirstChild("Encounter") or Instance.new("RemoteEvent")
stage.Name="Encounter" stage.Parent=night
local function template(name)
 local art=Storage:FindFirstChild("OpeningArt")
 return art~=nil and art:FindFirstChild(name)~=nil
end
-- What stands between two points, looking through window glass. nil = in plain sight.
local function sight(a,b)
 local glass=town:FindFirstChild("Windows")
 for _=1,5 do
  local d=b-a
  local hit=workspace:Raycast(a,d,rays)
  if not hit then return nil end
  if not glass or not hit.Instance:IsDescendantOf(glass) then return hit end
  if (b-hit.Position).Magnitude<.4 then return nil end
  a=hit.Position+d.Unit*.3
 end
 return nil
end
local function survivors()
 local list={}
 for _,p in Players:GetPlayers() do
  local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if r and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper" and not p:GetAttribute("Hiding") and p:GetAttribute("FieldRoom")~="Underground" then
   table.insert(list,{p=p,root=r,pos=r.Position,eye=r.Position+V(0,1.5,0),look=(r.CFrame.LookVector*flat)})
  end
 end
 return list
end
local function clearOf(list,pos,dist)
 for _,s in list do if ((s.pos-pos)*flat).Magnitude<dist then return false end end
 return true
end
local function facing(s,pos)
 local d=(pos-s.pos)*flat
 return d.Magnitude>.1 and s.look.Magnitude>.1 and s.look.Unit:Dot(d.Unit) or 0
end
local function shuffled(list)
 for i=#list,2,-1 do local j=rng:NextInteger(1,i) list[i],list[j]=list[j],list[i] end
 return list
end
local function dry(feet) return not (Land and Land.inWater and Land.inWater(feet+V(0,3,0))>.3) end
-- Street points (feet height) between lo and hi studs from pos. The points never move, so read them once.
local roads
local function streets(pos,lo,hi)
 if not roads then
  roads={}
  local nav=town:FindFirstChild("Nav")
  for _,q in nav and nav:GetChildren() or {} do
   if q:IsA("BasePart") and not q:GetAttribute("Ford") then table.insert(roads,q.Position) end
  end
 end
 local out={}
 for _,q in roads do
  local d=((q-pos)*flat).Magnitude
  if d<lo or d>hi or math.abs(q.Y-pos.Y)>14 then continue end
  local feet=floorAt(q.X,q.Z,q.Y)-V(0,3,0)
  if math.abs(feet.Y+3.1-q.Y)<1.6 and dry(feet) then table.insert(out,feet) end
 end
 return shuffled(out)
end
-- Ground samples from a to b every ~6 studs, or nil if someone couldn't run there.
local function walk(a,b)
 if workspace:Raycast(a+V(0,2.6,0),b-a,rays) then return nil end
 local out={}
 local n=math.max(1,math.ceil((b-a).Magnitude/6))
 local last=a
 for i=1,n do
  local q=a:Lerp(b,i/n)
  local feet=floorAt(q.X,q.Z,q.Y)-V(0,3,0)
  if math.abs(feet.Y-last.Y)>2.4 or not dry(feet) then return nil end
  table.insert(out,feet)
  last=feet
 end
 return out
end
local build={}
function build.Runner(s,all)
 if not template("Shadow") then return nil end
 local starts=streets(s.pos,24,44)
 for i=1,math.min(#starts,10) do
  local from=starts[i]
  if facing(s,from)<.6 or not clearOf(all,from,20) or sight(s.eye,from+V(0,4,0)) then continue end
  local points,here,length={from},from,0
  local heading=((from-s.pos)*flat).Unit
  while length<62 do
   local best,score
   for _,q in streets(here,9,27) do
    local step=(q-here)*flat
    local dir=step.Unit
    local v=dir:Dot(heading)+.6*dir:Dot(((here-s.pos)*flat).Unit)
    if v>.5 and (not score or v>score) and clearOf(all,q,20) then
     local path=walk(here,q)
     if path then best,score={q=q,path=path,dir=dir,step=step.Magnitude},v end
    end
   end
   if not best then break end
   for _,q in best.path do table.insert(points,q) end
   here,heading=best.q,best.dir
   length+=best.step
  end
  if length>=28 then return {points=points,look=s.pos,speed=rng:NextNumber(21,25)} end
 end
 return nil
end
function build.Waiting(s,all)
 if not template("Passenger") then return nil end
 for _,feet in streets(s.pos,24,42) do
  if facing(s,feet)>.6 and clearOf(all,feet,20) and not sight(s.eye,feet+V(0,4,0)) then
   return {pos=feet,look=feet+(feet-s.pos)*flat,time=rng:NextNumber(9,12)}
  end
 end
 return nil
end
function build.Stranger(s,all)
 if not template("Passenger") then return nil end
 local panes={}
 local glass=town:FindFirstChild("Windows")
 for _,pane in glass and glass:GetChildren() or {} do
  if not pane:IsA("BasePart") then continue end
  local d=(s.pos-pane.Position).Magnitude
  -- Window frames are built facing +Z, away from the room.
  if d>16 and d<50 and facing(s,pane.Position)>.55 and -pane.CFrame.LookVector:Dot((s.pos-pane.Position).Unit)>.45 then table.insert(panes,pane) end
 end
 for _,pane in shuffled(panes) do
  local out=-pane.CFrame.LookVector
  local inside=pane.Position-out*2.1
  local floor=workspace:Raycast(inside,V(0,-8,0),rays)
  if not floor or pane.Position.Y-floor.Position.Y<4 then continue end
  local feet=floor.Position
  if not clearOf(all,feet,14) or sight(s.eye,inside) then continue end
  if #workspace:GetPartBoundsInBox(CFrame.lookAt(feet,feet+out)+V(0,3.4,0),V(2,4.6,1.4),standing)>0 then continue end
  return {pos=feet,look=feet+out*flat,pane=pane.Position,time=rng:NextNumber(9,12)}
 end
 return nil
end
function build.Footsteps(s)
 local back=s.look.Magnitude>.1 and -s.look.Unit or V(0,0,1)
 for _,turn in {0,.5,-.5} do
  local dir=CFrame.Angles(0,turn,0):VectorToWorldSpace(back)
  local from,to=s.pos+dir*28,s.pos+dir*8
  local a=floorAt(from.X,from.Z,s.pos.Y)-V(0,3,0)
  local b=floorAt(to.X,to.Z,s.pos.Y)-V(0,3,0)
  local path=dry(a) and walk(a,b)
  if path then
   table.insert(path,1,a)
   return {points=path,speed=rng:NextNumber(8,10)}
  end
 end
 return nil
end
function build.Door(s,all,ask)
 local list={}
 local doors=town:FindFirstChild("Doors")
 for _,d in doors and doors:GetChildren() or {} do
  local panel=d:FindFirstChild("Panel")
  if not panel or panel:GetAttribute("Open") or panel:GetAttribute("Room") or panel:GetAttribute("Bolted") then continue end
  local dist=(panel.Position-s.pos).Magnitude
  if dist>9 and dist<42 and clearOf(all,panel.Position,7) then table.insert(list,panel) end
 end
 local panel=shuffled(list)[1]
 if not panel then return nil end
 for i=0,1 do
  task.delay(.9+i*1.9,function()
   if night:GetAttribute("Phase")=="Night" and not panel:GetAttribute("Open") then panel:SetAttribute("RattleAt",now()) end
  end)
 end
 local spot=panel.Position-panel.CFrame.LookVector*5
 if not (ask and ask.quiet) then
  night:SetAttribute("LurePos",floorAt(spot.X,spot.Z,spot.Y))
  night:SetAttribute("LureTime",now())
 end
 return {pos=panel.Position}
end
function build.Surge(s)
 -- Rounds darkens lamps itself for a Blackout; don't fight over them in Hunter mode.
 if night:GetAttribute("Mode")=="Hunter" then return nil end
 local lights={}
 for _,light in candidates(s.pos,0,72) do
  if light.Parent:HasTag("Lamp") and light.Parent:GetAttribute("Circuit") then table.insert(lights,light) end
 end
 if #lights<3 then return nil end
 table.sort(lights,function(a,b) return (a.Parent.Position-s.pos).Magnitude>(b.Parent.Position-s.pos).Magnitude end)
 local spots={}
 local n=math.min(#lights,9)
 for i=1,n do
  local light=lights[#lights-n+i]
  local lamp=light.Parent
  local entry={enabled=true}
  snapped[light]=entry
  spots[i]=lamp.Position
  task.delay(i*.32,function()
   if snapped[light]==entry then light.Enabled=false lamp:SetAttribute("Snapped",true) end
  end)
  task.delay(n*.32+3.4+(n-i)*.2,function()
   if snapped[light]~=entry then return end -- the night ended; restore() already did it
   snapped[light]=nil
   lamp:SetAttribute("Snapped",nil)
   light.Enabled=night:GetAttribute("RegionEvent")~="Blackout" and night:GetAttribute("Lit"..lamp:GetAttribute("Circuit"))==true
  end)
 end
 return {spots=spots,every=.32}
end
function build.Static(s)
 return s.p:GetAttribute("Walkie") and {only=s.p} or nil
end
local kinds={"Runner","Stranger","Waiting","Footsteps","Door","Surge","Static"}
local recent={}
local turns={} -- user id -> when they last had one, so everyone gets a turn
local function encounter(kind,ask)
 local all=survivors()
 if #all==0 then return nil end
 shuffled(all)
 table.sort(all,function(a,b) return (turns[a.p.UserId] or 0)<(turns[b.p.UserId] or 0) end)
 if ask then ask.recent=recent end
 for i,s in ask and ask.people(all) or all do
  local order=kind and {kind} or shuffled(table.clone(kinds))
  -- The last three kinds wait at the back of the queue.
  if not kind then
   table.sort(order,function(a,b) return (table.find(recent,a) or 9)>(table.find(recent,b) or 9) end)
  end
  if ask then order=ask.kinds(order,i) end
  for _,k in order do
   local data=build[k] and build[k](s,all,ask)
   if not data then continue end
   table.insert(recent,1,k)
   recent[4]=nil
   turns[s.p.UserId]=now()
   data.at=now()
   for _,p in Players:GetPlayers() do
    if (not data.only or data.only==p) and not p:GetAttribute("InDepot") and p:GetAttribute("Role")~="Keeper" then stage:FireClient(p,k,data) end
   end
   night:SetAttribute("LastEncounter",k)
   night:SetAttribute("LastEncounterAt",data.at)
   night:SetAttribute("ScareAt",data.at)
   return k,data,s
  end
 end
 return nil
end
-- Tests may set Night attr EncounterTest = kind. LastEncounter then holds the kind, or "None" if it had no room here.
night:GetAttributeChangedSignal("EncounterTest"):Connect(function()
 local k=night:GetAttribute("EncounterTest")
 if typeof(k)~="string" or k=="" then return end
 night:SetAttribute("EncounterTest","")
 if not encounter(k) then night:SetAttribute("LastEncounter","None") end
end)
-- He is busy with someone: a hunt, or the opening encounter. A Night Caller player's token says "Hunt" whenever they walk,
-- so in Hunter mode it is his distance that counts.
local function hunted()
 if (night:GetAttribute("StalkPhase") or "")~="" then return true end
 local marks=town:FindFirstChild("Marks")
 local token=marks and marks:FindFirstChild("Presence")
 if not token then return false end
 if night:GetAttribute("Mode")=="Hunter" then return not clearOf(survivors(),token.Position,45) end
 return token:GetAttribute("Mode")=="Hunt"
end
local nextAt,nextSight,lastEvent=math.huge,math.huge,0
local function plan()
 if night:GetAttribute("Phase")=="Night" then
  nextAt=now()+gap()
  nextSight=now()+(Config.EncounterFirst or rng:NextNumber(70,90))
 else
  nextAt,nextSight=math.huge,math.huge
  restore()
 end
end
night:GetAttributeChangedSignal("Phase"):Connect(plan)
if night:GetAttribute("Phase")=="Night" then plan() end
-- What the director uses of this file.
local api={pool=rotation,gap=gap,hunted=hunted}
function api.sightGap()
 return rng:NextNumber(Config.EncounterGapMin or 50,Config.EncounterGapMax or 85)*(night:GetAttribute("Difficulty")=="Nightmare" and .8 or 1)
end
function api.event(kind,ask)
 local ok,k,pos=pcall(trigger,kind,ask)
 if not ok then warn("Last Bus town event: "..tostring(k)) return nil end
 if k then return k,ask.who,pos.X,pos.Z end
 return nil
end
function api.sight(ask)
 local ok,k,data,s=pcall(encounter,nil,ask)
 if not ok then warn("Last Bus encounter: "..tostring(k)) return nil end
 if not k then return nil end
 local pos=data.pos or (data.points and data.points[1]) or s.pos
 return k,s.p.UserId,pos.X,pos.Z
end
while true do
 task.wait(1)
 if night:GetAttribute("Phase")~="Night" or Config.TownEvents==false then continue end
 local director=Director.live
 if director then
  api.first,api.firstSight=nextAt,Config.Encounters~=false and nextSight or math.huge
  local ok,err=pcall(director.tick,director,now(),api)
  if not ok then warn("Last Bus director: "..tostring(err)) Director.live=nil plan() end
  continue
 end
 if now()>=nextAt then
  nextAt=now()+gap()
  lastEvent=now()
  local ok,err=pcall(trigger)
  if not ok then warn("Last Bus town event: "..tostring(err)) end
 end
 if now()>=nextSight and Config.Encounters~=false then
  -- Leave room around a town event, a chase and the final run; otherwise try again shortly.
  nextSight=now()+7
  if night:GetAttribute("Climax") or hunted() or now()-lastEvent<6 then continue end
  local ok,kind=pcall(encounter)
  if not ok then warn("Last Bus encounter: "..tostring(kind)) end
  if ok and kind then
   local scale=night:GetAttribute("Difficulty")=="Nightmare" and .8 or 1
   nextSight=now()+rng:NextNumber(Config.EncounterGapMin or 50,Config.EncounterGapMax or 85)*scale
  end
 end
end
