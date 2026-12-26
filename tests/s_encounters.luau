-- Town encounters with one client: the timer, none while he hunts, and each of the seven kinds found a place in the real
-- town, drawn by the client, harmless and cleaned up afterwards. Needs a place built with OpeningArt.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0)
cfg:SetAttribute("EventGapMin",900) cfg:SetAttribute("EventGapMax",901)
cfg:SetAttribute("EncounterFirst",5) cfg:SetAttribute("EncounterGapMin",5) cfg:SetAttribute("EncounterGapMax",6)
local report=Instance.new("RemoteEvent")
report.Name="EncounterReport"
report.Parent=game.ReplicatedStorage
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Config=require(game.ReplicatedStorage.Config)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(270,function() finish("timeout") end)
local seen
game.ReplicatedStorage.EncounterReport.OnServerEvent:Connect(function(_,s) seen=s end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local V=Vector3.new
 local night,town,now,playRoot=H.night,H.town,H.now,H.playRoot
 local art=game.ReplicatedStorage:FindFirstChild("OpeningArt")
 assert(art and art:FindFirstChild("Shadow") and art:FindFirstChild("Passenger"),"no OpeningArt in this place")
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 local root=playRoot(p)
 H.ai:rest(now(),999)
 H.crew[p].safe=now()+999
 local nav={}
 for _,q in H.nav() do if not q:GetAttribute("Ford") then table.insert(nav,q) end end
 local rng=Random.new(7)
 for i=#nav,2,-1 do local j=rng:NextInteger(1,i) nav[i],nav[j]=nav[j],nav[i] end
 root.Anchored=true
 local function stand(q,angle)
  local g=H.ground(q.Position) or q.Position-V(0,3,0)
  root.CFrame=CFrame.new(g+V(0,3,0))*CFrame.Angles(0,angle,0)
 end
 stand(nav[1],0)
 -- 1. Not while he hunts, then by itself
 local token=town.Marks.Presence
 token:SetAttribute("Mode","Hunt")
 task.wait(9)
 assert(token:GetAttribute("Mode")=="Hunt","the AI reset the mode; the check below means nothing")
 assert(night:GetAttribute("LastEncounterAt")==nil,"encounter during a hunt: "..tostring(night:GetAttribute("LastEncounter")))
 token:SetAttribute("Mode","Quiet")
 local t=now()+45
 repeat task.wait(.2) until night:GetAttribute("LastEncounterAt") or now()>t
 assert(night:GetAttribute("LastEncounterAt"),"no encounter by itself")
 table.insert(checks,"timer: "..night:GetAttribute("LastEncounter"))
 Config.TownEvents=false
 task.wait(1.5)
 -- 2. Each kind
 p:SetAttribute("Walkie",true)
 -- Surge needs working lamps: switch district 1 on by hand.
 night:SetAttribute("Lit1",true)
 local lamps={}
 for _,o in town:GetDescendants() do
  if o:IsA("PointLight") and o.Parent:HasTag("Lamp") and o.Parent:GetAttribute("Circuit")==1 then o.Enabled=true table.insert(lamps,o) end
 end
 for _,kind in {"Runner","Stranger","Waiting","Footsteps","Door","Surge","Static"} do
  local tries,got=0,nil
  local lure=night:GetAttribute("LureTime")
  for i=1,math.min(#nav,40) do
   local q=nav[i]
   if kind=="Surge" then
    local close=0
    for _,o in lamps do if (o.Parent.Position-q.Position).Magnitude<65 then close+=1 end end
    if close<3 then continue end
   end
   stand(q,0)
   task.wait(.6) -- the client's camera has to follow, or it is out of range
   for turn=0,5 do
    stand(q,turn*math.pi/3)
    tries+=1
    night:SetAttribute("LastEncounter","")
    night:SetAttribute("EncounterTest",kind)
    local limit=os.clock()+2
    repeat task.wait() until night:GetAttribute("LastEncounter")~="" or os.clock()>limit
    got=night:GetAttribute("LastEncounter")
    if got==kind then break end
    assert(got=="None",kind.." gave "..tostring(got))
   end
   if got==kind then break end
  end
  assert(got==kind,"no room anywhere for "..kind.." ("..tries.." tries)")
  local limit=os.clock()+4
  repeat task.wait(.1) until seen and seen.last==kind or os.clock()>limit
  assert(seen and seen.last==kind,"the client did not draw "..kind)
  if kind=="Runner" or kind=="Stranger" or kind=="Waiting" then
   limit=os.clock()+2
   repeat task.wait(.1) until seen.figures>0 or os.clock()>limit
   assert(seen.figures==1,kind.." figures: "..seen.figures)
   assert(seen.solid==0,kind.." can be touched")
   assert(seen.ground and seen.ground<1.5,kind.." stands "..tostring(seen.ground).." studs off the ground")
   limit=os.clock()+16
   repeat task.wait(.2) until seen.figures==0 or os.clock()>limit
   assert(seen.figures==0,kind.." never left")
  elseif kind=="Door" then
   assert(night:GetAttribute("LureTime")~=lure and night:GetAttribute("LurePos"),"knocking is not a lure")
   task.wait(3)
  elseif kind=="Surge" then
   task.wait(1.5)
   local off=0
   for _,o in lamps do if not o.Enabled then off+=1 end end
   assert(off>0,"no lamp went out")
   task.wait(8)
   for _,o in lamps do assert(o.Enabled and not o.Parent:GetAttribute("Snapped"),"a lamp stayed out") end
  else task.wait(3) end
  table.insert(checks,kind.." ("..tries..")")
 end
 assert(H.crew[p].status=="Playing","an encounter hurt someone")
 -- 3. Nothing outlives the night
 night:SetAttribute("EncounterTest","Waiting")
 night:SetAttribute("Ends",now())
 local limit=now()+20
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" or now()>limit
 task.wait(.6)
 assert(seen.figures==0,"a figure is left in the lobby")
 assert(seen.errors=="","client errors: "..seen.errors)
 table.insert(checks,"cleaned up")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="EncounterReporter"
client.Source=[=[
local folder=workspace:WaitForChild("Encounters")
local errors=""
game:GetService("LogService").MessageOut:Connect(function(text) if text:find("Last Bus encounter",1,true) then errors=text end end)
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={workspace:WaitForChild("Briar Glen"),workspace.Terrain}
rays.IgnoreWater=true
rays.RespectCanCollide=true
while task.wait(.15) do
 local s={last=folder:GetAttribute("Last"),figures=0,solid=0,errors=errors}
 for _,m in folder:GetChildren() do
  if m:IsA("Model") then
   s.figures+=1
   for _,o in m:GetDescendants() do if o:IsA("BasePart") and (o.CanCollide or o.CanTouch or o.CanQuery) then s.solid+=1 end end
   local at=m:GetPivot().Position
   local hit=workspace:Raycast(at+Vector3.new(0,2.5,0),Vector3.new(0,-20,0),rays)
   s.ground=hit and math.abs(hit.Position.Y-at.Y) or 99
  end
 end
 game.ReplicatedStorage.EncounterReport:FireServer(s)
end
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("S_ENCOUNTERS",test:ExecuteMultiplayerTestAsync(1,"s_encounters"))
