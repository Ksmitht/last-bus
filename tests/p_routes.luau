-- Expedition and depot access on the real map: a player-sized path (no jumping, doors unlocked) and room to stand.
--   town:  spawn -> the five transit logs, the rear opening of every supply van, the attic and cellar entrances.
--   rooms: both ends of each hatch (Landing) clear, then Landing -> emergency locker -> Landing, under the terrain.
--   depot: all twelve places in the spawn aisle -> both boarding circles, practice, records and wardrobe.
-- Only the Terrain script runs, so all three vans stay parked and solid (Field.server hides some of them each night).
-- The map is only read. Every problem is collected: one line per target, then the summary with all failures last.
local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=false end
end
game:GetService("Players").CharacterAutoLoads=false
local runner=Instance.new("Script")
runner.Name="RouteRunner"
runner.Source=[=[
local test=game:GetService("StudioTestService")
local Paths=game:GetService("PathfindingService")
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Land=require(game.ReplicatedStorage:WaitForChild("Land"))
local town=workspace:WaitForChild("Briar Glen")
local V,C=Vector3.new,CFrame.new
local flat=V(1,0,1)
local lines,issues,notes={},{},{}
local targets,passed,done=0,0,false
local function finish(extra)
 if done then return end
 done=true
 if extra then table.insert(issues,tostring(extra)) end
 if #notes>0 then table.insert(lines,"NOTES "..table.concat(notes,"; ")) end
 table.insert(lines,string.format("P_ROUTES %d/%d targets good >> %s",passed,targets,#issues==0 and "OK" or "FAIL "..#issues..": "..table.concat(issues,"; ")))
 test:EndTest(table.concat(lines,"\n"))
end
task.delay(280,function() finish("timeout") end)
local function check(good,text) if not good then table.insert(issues,text) end return good end
local function at(p) return string.format("(%.0f, %.0f, %.0f)",p.X,p.Y,p.Z) end
local function audit()
 local ready=H.waitTerrain(60)
 assert(ready,"TerrainReady not set within 60 s")
 local rays=H.rays(town)
 local solid=OverlapParams.new()
 solid.FilterType=Enum.RaycastFilterType.Include
 solid.FilterDescendantsInstances={town}
 solid.RespectCanCollide=true
 -- The same rule Field.server applies before it accepts a prompt.
 local walls=RaycastParams.new()
 walls.FilterType=Enum.RaycastFilterType.Include
 walls.FilterDescendantsInstances={town}
 walls.RespectCanCollide=true
 local function covered(root,part)
  local q,h=part.CFrame:PointToObjectSpace(root),part.Size/2
  local near=part.CFrame:PointToWorldSpace(V(math.clamp(q.X,-h.X,h.X),math.clamp(q.Y,-h.Y,h.Y),math.clamp(q.Z,-h.Z,h.Z)))
  local hit=workspace:Raycast(root,near-root,walls)
  if hit and hit.Instance~=part and (hit.Position-near).Magnitude>=1.8 then return hit.Instance.Name end
  return nil
 end
 -- What a standing body (root position, 3 above the floor) would be stuck in; anything lower than a step is fine.
 local function stuck(root,width)
  local hit=workspace:GetPartBoundsInBox(C(root+V(0,.1,0)),V(width or 2.2,4.4,width or 2.2),solid)[1]
  return hit and hit.Name
 end
 -- Decoration has no collision or queries. A body inside it still looks wrong, so that is reported as a note.
 local decor={}
 for _,o in town:GetDescendants() do
  if o:IsA("BasePart") and not o.CanCollide and o.Transparency<.8 then table.insert(decor,o) end
 end
 local function clips(root)
  for _,o in decor do
   local size=o.Size
   if (o.Position-root).Magnitude>size.Magnitude/2+2.4 then continue end
   for _,y in {-1.4,-.4,.6,1.6} do
    for _,x in {-.7,0,.7} do
     for _,z in {-.7,0,.7} do
      local q=o.CFrame:PointToObjectSpace(root+V(x,y,z))
      if math.abs(q.X)<size.X/2 and math.abs(q.Y)<size.Y/2 and math.abs(q.Z)<size.Z/2 then return o.Name end
     end
    end
   end
  end
  return nil
 end
 -- Studs walked between two floor points, or nil and the reason. A path that stops short of the goal doesn't count.
 local function route(from,to)
  local why="?"
  for try=1,2 do
   local path=Paths:CreatePath({AgentRadius=1.5,AgentHeight=5,AgentCanJump=false})
   local ok,err=pcall(function() path:ComputeAsync(from+V(0,.5,0),to+V(0,.5,0)) end)
   if not ok then why=tostring(err)
   elseif path.Status~=Enum.PathStatus.Success then why=path.Status.Name
   else
    local points=path:GetWaypoints()
    local length=0
    for i=2,#points do length+=(points[i].Position-points[i-1].Position).Magnitude end
    local off=#points>0 and points[#points].Position-to or V(99,99,99)
    if (off*flat).Magnitude<=2 and math.abs(off.Y)<=3 then return length end
    why=string.format("path ends %.1f studs short",off.Magnitude)
   end
   if try==1 then task.wait(.4) end
  end
  return nil,why
 end
 -- Which side of the building's doors the way is lost on.
 local function trace(site,from,to)
  local out={}
  for _,m in site and town.Doors:GetChildren() or {} do
   local panel=m.Name==site and m:FindFirstChild("Panel")
   if not panel then continue end
   for _,d in {4,-4} do
    local g=H.ground(panel.Position+panel.CFrame.LookVector*d,2,12)
    table.insert(out,string.format("%s spawn>%s >target %s",g and at(g) or "no floor",g and route(from,g) and "yes" or "NO",g and route(g,to) and "yes" or "NO"))
   end
  end
  return #out>0 and " [doors: "..table.concat(out,", ").."]" or ""
 end
 local bays=town.Lobby.Bays
 -- The server's boarding rule (Depot.luau).
 local function inBay(pad,root)
  local q=pad.CFrame:PointToObjectSpace(root)
  return q.X>0 and q.X<8 and q.Y*q.Y+q.Z*q.Z<=(pad.Size.Y/2)^2
 end
 local function result(name,good,text)
  targets+=1
  if good then passed+=1 end
  table.insert(lines,string.format("%-15s %-4s %s",name,good and "ok" or "FAIL",text))
 end

 -- One target with a prompt. Every one of them faces its own +Z. o: from = floor points to start at, floor = expected
 -- floor height, tol, sides, dists, back = also walk back, site = building (for the failure text), dry, apart.
 local function visit(name,part,o)
  local before=#issues
  local use=part:FindFirstChild("Use")
  if not check(use and use:IsA("ProximityPrompt"),name..": no Use prompt") then return result(name,false,"no Use prompt") end
  local out=(part.CFrame.LookVector*flat).Unit*(o.front and 1 or -1)
  local side=out:Cross(V(0,1,0))
  local good,first,tried={},nil,0
  for _,s in o.sides or {0,1.2,-1.2,2.4,-2.4} do
   for _,d in o.dists or {3.5,3,4.25,2.5,5} do
    tried+=1
    local p=part.Position+out*d+side*s
    local hit=workspace:Raycast(V(p.X,o.floor+4.5,p.Z),V(0,-12,0),rays)
    local root=hit and hit.Position+V(0,3,0)
    local why
    if not hit then why="no floor"
    elseif math.abs(hit.Position.Y-o.floor)>(o.tol or .5) then why=string.format("%s %.1f studs off the floor",hit.Instance.Name,hit.Position.Y-o.floor)
    elseif (root-part.Position).Magnitude>use.MaxActivationDistance then why=string.format("prompt %.1f studs away, reach %g",(root-part.Position).Magnitude,use.MaxActivationDistance)
    elseif o.dry and Land.inWater(root)>=.6 then why="under water"
    else
     why=stuck(root)
     if why then why="stuck in "..why
     else
      why=covered(root,part)
      if why then why="behind "..why end
     end
     if not why and o.apart then
      for _,pad in bays:GetChildren() do if inBay(pad,root) then why="inside boarding circle "..pad.Name end end
     end
    end
    if why then first=first or string.format("%s at %s",why,at(p))
    else table.insert(good,{floor=hit.Position,root=root,clip=clips(root)}) end
   end
  end
  if not check(#good>0,name..": nowhere to stand, "..tostring(first)) then return result(name,false,"nowhere to stand, "..tostring(first)) end
  -- Clean places first, otherwise in the order above.
  local order={}
  for _,g in good do if not g.clip then table.insert(order,g) end end
  if #order==0 then table.insert(notes,name..": every place to stand is inside "..good[1].clip) end
  for _,g in good do if g.clip then table.insert(order,g) end end
  local spot,length,lost
  for i=1,math.min(5,#order) do
   local n,why=route(o.from[1],order[i].floor)
   if n then spot,length=order[i],n break end
   lost=lost or why
  end
  if not check(spot,name..": no path to "..at(order[1].floor)..", "..tostring(lost)..(spot and "" or trace(o.site,o.from[1],order[1].floor))) then
   return result(name,false,"no path to "..at(order[1].floor)..", "..tostring(lost))
  end
  local far={}
  for i=2,#o.from do
   local n,why=route(o.from[i],spot.floor)
   if not n then table.insert(far,i.." ("..why..")") end
  end
  check(#far==0,name..": no path from start "..table.concat(far,", "))
  local text=string.format("walk %.0f, prompt %.1f of %g, %d/%d places at %s",length,(spot.root-part.Position).Magnitude,use.MaxActivationDistance,#good,tried,at(spot.floor))
  if o.back then
   local n,why=route(spot.floor,o.from[1])
   check(n,name..": no way back, "..tostring(why))
   text..=n and string.format(", back %.0f",n) or ", NO WAY BACK"
  end
  if #good<tried/3 and first then table.insert(notes,string.format("%s tight, %d/%d places (%s)",name,#good,tried,first)) end
  result(name,#issues==before,text)
  return spot
 end

 -- Where a hatch puts a player down: level floor right below, a clear body with a little to spare, back in reach of the
 -- same hatch. Returns the floor point.
 local function landing(name,part,floor)
  local before=#issues
  local mark=part:FindFirstChild("Landing")
  if not check(mark and mark:IsA("Attachment"),name..": no Landing") then result(name.." land",false,"no Landing") return nil end
  local root=mark.WorldPosition
  local hit=workspace:Raycast(root,V(0,-8,0),rays)
  if not check(hit,name.." Landing: no floor below "..at(root)) then result(name.." land",false,"no floor") return nil end
  local gap=root.Y-hit.Position.Y
  check(gap>2.7 and gap<3.6,string.format("%s Landing: %.2f studs above %s instead of about 3",name,gap,hit.Instance.Name))
  check(math.abs(hit.Position.Y-floor)<.5,string.format("%s Landing: on %s, %.1f studs off the floor",name,hit.Instance.Name,hit.Position.Y-floor))
  local why=stuck(root,2.6)
  check(not why,name.." Landing: obstructed by "..tostring(why))
  local wall=covered(root,part)
  check(not wall,name.." Landing: "..tostring(wall).." is between it and the hatch")
  local use=part:FindFirstChild("Use")
  local far=(root-part.Position).Magnitude
  check(use and far<=use.MaxActivationDistance,string.format("%s Landing: %.1f studs from its prompt",name,far))
  local clip=clips(root)
  if clip then table.insert(notes,name.." Landing is inside "..clip) end
  result(name.." land",#issues==before,string.format("%s, %.2f above %s, prompt %.1f",at(root),gap,hit.Instance.Name,far))
  return hit.Position
 end

 -- Unlocked: every door lets the path through.
 for _,m in town.Doors:GetChildren() do
  local panel=m:FindFirstChild("Panel")
  local mod=panel and panel:FindFirstChildOfClass("PathfindingModifier")
  if check(mod,"door of "..m.Name.." has no PathfindingModifier") then mod.PassThrough=true end
 end
 task.wait(2)

 -- 1. Town, from the player spawn.
 local mark=town.Marks.PlayerSpawn.Position
 local spawnFloor=assert(H.ground(mark,2.5,12),"no ground under the spawn")
 local why=stuck(spawnFloor+V(0,3,0))
 check(not why,"spawn: stuck in "..tostring(why))
 local field=assert(town:FindFirstChild("Field"),"no Field in town")
 local start={spawnFloor}
 -- The building a part belongs to.
 local function site(part)
  for _,lot in town.Lots:GetChildren() do
   local fl=lot:FindFirstChild("Floor")
   local q=fl and fl.CFrame:PointToObjectSpace(part.Position)
   if q and math.abs(q.X)<fl.Size.X/2 and math.abs(q.Z)<fl.Size.Z/2 then return lot.Name,fl.Position.Y+fl.Size.Y/2 end
  end
  return nil
 end
 local function piece(name,class,parent)
  local o=(parent or field):FindFirstChild(name)
  if check(o and o:IsA(class),(parent and parent.Name.."." or "")..name..": missing") then return o end
  result(name,false,"missing")
  return nil
 end
 for i=1,5 do
  local note=piece("Note"..i,"BasePart")
  if not note then continue end
  local lot,floor=site(note)
  if check(lot,"Note"..i..": not inside a building") then visit("Note"..i.." "..lot,note,{from=start,floor=floor,site=lot})
  else result("Note"..i,false,"not inside a building") end
 end
 for i=1,3 do
  local van=piece("Van"..i,"Model")
  local cache=van and piece("Cache","BasePart",van)
  if not cache then continue end
  -- Straight behind the open back only. The street may slope a little.
  if check(van.PrimaryPart,"Van"..i..": no PrimaryPart") then
   visit("Van"..i.." rear",cache,{from=start,floor=van.PrimaryPart.Position.Y,tol=1.6,sides={0},dists={4,3.5,4.5,3,5,5.5},dry=true})
  else result("Van"..i.." rear",false,"no PrimaryPart") end
 end
 for _,name in {"Attic","Cellar"} do
  local into=piece(name.."In","BasePart")
  local lot,floor
  if into then lot,floor=site(into) end
  if into and check(lot,name.."In: not inside a building") then
   -- The attic ladder is upstairs: use the storey its foot stands on.
   if name=="Attic" then floor=into.Position.Y-into.Size.Y/2-.2 end
   visit(name.."In",into,{from=start,floor=floor,site=lot})
   local below=landing(name.."In",into,floor)
   if below then
    -- Coming up again must not leave anyone boxed in.
    local n,lost=route(below,spawnFloor)
    check(n,name.."In Landing: no path back to the spawn, "..tostring(lost))
    local m,lost2=route(spawnFloor,below)
    check(m,name.."In Landing: no path from the spawn, "..tostring(lost2))
   end
  end

  -- 2. The room itself.
  local room=piece(name,"Model")
  local exit=piece(name.."Out","BasePart")
  local slab=room and piece("Floor","BasePart",room)
  local cache=room and piece("Cache","BasePart",room)
  if not (exit and slab and cache) then continue end
  local top=slab.Position.Y+slab.Size.Y/2
  check(math.abs(top+52)<.5,string.format("%s: floor at %.1f instead of -52",name,top))
  local foot=landing(name.."Out",exit,top)
  if not foot then continue end
  local q=slab.CFrame:PointToObjectSpace(foot)
  check(math.abs(q.X)<slab.Size.X/2 and math.abs(q.Z)<slab.Size.Z/2,name.."Out Landing: outside the room")
  local shelf=visit(name.." cache",cache,{from={foot},floor=top,back=true})
  -- From the locker to anywhere the way out can be used, not only the exact landing point.
  if shelf then visit(name.."Out",exit,{from={shelf.floor},floor=top}) end
 end

 -- 3. The depot, from every place Rounds.spawnLobby uses.
 local lobby=town.Lobby
 local floor=lobby.Floor
 local top=floor.Position.Y+floor.Size.Y/2
 local aisle={}
 for i=1,12 do
  local p=(floor.CFrame*C(((i-1)%6-2.5)*3.6,floor.Size.Y/2,3.65-math.floor((i-1)/6)%2*1.45)).Position
  local why=stuck(p+V(0,3,0))
  check(not why,"depot spawn "..i..": stuck in "..tostring(why))
  local hit=workspace:Raycast(p+V(0,3,0),V(0,-5,0),rays)
  check(hit and math.abs(hit.Position.Y-top)<.2,"depot spawn "..i..": not on the floor")
  for _,pad in bays:GetChildren() do check(not inBay(pad,p+V(0,3,0)),"depot spawn "..i..": already in boarding circle "..pad.Name) end
  aisle[i]=p
 end
 for _,id in {"1","2"} do
  local name="Pad "..id
  local before=#issues
  local pad=piece(id,"BasePart",bays)
  if not pad then continue end
  local goal=V(pad.Position.X,top,pad.Position.Z)
  -- The middle, and eight people around it.
  local spots={goal}
  for k=0,7 do table.insert(spots,goal+V(math.cos(k*math.pi/4),0,math.sin(k*math.pi/4))*(pad.Size.Y/2-1.1)) end
  local free=0
  for _,p in spots do
   local root=p+V(0,3,0)
   local why=stuck(root)
   local hit=workspace:Raycast(root,V(0,-5,0),rays)
   if check(not why,name..": stuck in "..tostring(why).." at "..at(p))
    and check(hit and math.abs(hit.Position.Y-top)<.2,name..": no level floor at "..at(p))
    and check(inBay(pad,root),name..": "..at(p).." does not count as boarding") then free+=1 end
   local clip=clips(root)
   if clip then table.insert(notes,name.." "..at(p).." is inside "..clip) end
  end
  local longest,lost=0,{}
  for i,from in aisle do
   local n,why=route(from,goal)
   if n then longest=math.max(longest,n) else table.insert(lost,i.." ("..why..")") end
  end
  check(#lost==0,name..": no path from aisle place "..table.concat(lost,", "))
  result(name,#issues==before,string.format("walk up to %.0f from %d/12 aisle places, %d/9 places to stand",longest,12-#lost,free))
 end
 for _,name in {"Practice","Records","Wardrobe"} do
  local part=piece(name,"BasePart",lobby)
  if part then visit(name,part,{from=aisle,floor=top,tol=.2,apart=true}) end
 end
 for _,name in {"Arcade","Vending","Ballot","Party","TrainHide","TrainGear","TrainVault","Trophy"} do
  local part=name=="Trophy" and lobby.Trophy.PrimaryPart or lobby.Annex[name]
  visit(name,part,{from={aisle[1]},floor=top,tol=.3,apart=true,front=name~="TrainVault"})
 end
 local links={}
 local below={V(0,-164,0)}
 for _,part in town.Expansion:GetDescendants() do
  if not part:IsA("BasePart") or not part:FindFirstChild("Use") then continue end
  local deep=part.Position.Y< -100
  local land=part:GetAttribute("Landing")
  local name=part.Name.." "..(part:GetAttribute("Destination") or part:GetAttribute("Place") or at(part.Position))
  if land then
   check(not stuck(land.Position),name.." obstructed landing "..tostring(stuck(land.Position)))
   local floor=workspace:Raycast(land.Position,V(0,-5,0),rays)
   check(floor and math.abs(floor.Distance-3)<1.4,name.." bad landing height")
  end
  if part.Name=="Gate" then
   local link=part:GetAttribute("Link")
   links[link]=(links[link] or 0)+(deep and 1 or 10)
  end
  local grade=deep and -164 or Land.grade(part.Position.X,part.Position.Z)
  visit(name,part,{from=deep and below or start,floor=grade,tol=1.3,front=true})
 end
 local count=0
 for id,n in links do count+=1 check(n==11,"unpaired "..id) end
 check(count==8,"expected eight links")
end
local ok,err=xpcall(audit,function(e) return tostring(e).." "..debug.traceback() end)
finish(not ok and err or nil)
]=]
runner.Parent=game.ServerScriptService
print(test:ExecuteMultiplayerTestAsync(1,"p_routes"))
