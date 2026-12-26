-- Two players: door, 3 sightings, chase, rescue, elimination, 6 boxes + 3 relays, bus, results, round reset, client HUD/error report.
-- Uses the Studio test hook (ServerScriptService.Hook) instead of patching Rounds source.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(145,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,town,night,board,ai,now,playRoot,catch=H.crew,H.town,H.night,H.board,H.ai,H.now,H.playRoot,H.catch
 -- Street points from town.Nav (shared map marks) instead of fixed coordinates.
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={H.town,workspace.Terrain}
 rays.IgnoreWater=true
 rays.RespectCanCollide=true
 local function sees(a,b) return workspace:Raycast(a+Vector3.new(0,1.4,0),(b+Vector3.new(0,1.2,0))-(a+Vector3.new(0,1.4,0)),rays)==nil end
 local nav={}
 for _,p in H.town.Nav:GetChildren() do table.insert(nav,p.Position) end
 assert(#nav>10,"no Nav street points")
 -- Central streets first (the edges run into woods and dead ends).
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 local function flat(a,b) return ((b-a)*Vector3.new(1,0,1)).Magnitude end
 -- Two street points lo..hi studs apart with a clear sightline (optionally at least `away` studs from `from`).
 local function pair(lo,hi,from,away)
  for _,a in nav do
   if from and flat(a,from)<(away or 0) then continue end
   for _,b in nav do
    local d=flat(a,b)
    if d>=lo and d<=hi and math.abs(a.Y-b.Y)<2 and sees(a,b) then return a,b end
   end
  end
  error("no clear street pair "..lo.."-"..hi)
 end
 local function farFrom(p,lo)
  for _,a in nav do if flat(a,p)>=lo then return a end end
  error("no street point "..lo.." from "..tostring(p))
 end
 H.startRound(2)
 repeat task.wait(.2) until H.active()
 local a,b=unpack(Players:GetPlayers())
 assert(a and b and playRoot(a) and playRoot(b),"two players did not spawn")
 table.insert(checks,"two active")
 local function move(p,pos)
  local root=playRoot(p)
  root.Anchored=true
  root.CFrame=CFrame.new(pos)
 end
 task.wait(2)
 local d=H.doors[1]
 move(a,d.panel.Position-d.panel.CFrame.LookVector*4)
 H.trigger(d.panel.Use,a)
 task.wait(.84)
 assert(d.open and not d.panel.CanCollide,"door did not open")
 table.insert(checks,"door")
 local pane
 for _,w in town.Windows:GetChildren() do if not w:GetAttribute("Upper") then pane=w break end end
 move(a,pane.Position-pane.CFrame.LookVector*8)
 ai.nextTime=0 ai:step(now(),.1)
 assert(ai.state=="Watch","watch: "..tostring(ai.state))
 for _=1,2 do
  ai:rest(now(),-1) ai.lastWindow=0
  ai:step(now(),.1)
  assert(ai.state=="Glass","glass: "..ai.state)
 end
 table.insert(checks,"3 sightings")
 task.wait(1)
 local A,B=pair(16,24)
 move(a,A)
 move(b,B)
 crew[b].safe=now()+30
 ai.startTime=now()-90
 ai:rest(now(),-1)
 ai:step(now(),.1)
 assert(ai.state=="Stare","stare first: "..tostring(ai.state))
 local stareAt=ai.stareInfo.start
 ai.forceAttack=true
 local t0=now()+9
 repeat task.wait(.1) until ai.state=="Hunt" or now()>t0
 ai.forceAttack=nil
 assert(ai.state=="Hunt","hunt after stare: "..tostring(ai.state))
 assert(now()-stareAt>=2.9,"attacked before 3 s: "..(now()-stareAt))
 table.insert(checks,string.format("stare %.1fs then hunt",now()-stareAt))
 local t=now()+10
 repeat task.wait(.15) until crew[a].status=="Down" or now()>t
 assert(crew[a].status=="Down","did not catch: "..ai.state.." token "..tostring(ai.token.Position).." player "..tostring(A))
 move(b,crew[a].root.Position+Vector3.new(4,0,0))
 H.trigger(crew[a].rescue,b)
 assert(playRoot(a) and crew[a].used,"rescue")
 crew[a].safe=0
 catch(a)
 assert(crew[a].status=="Taken" and a:GetAttribute("TakenAt"),"recapture: "..tostring(crew[a].status))
 local tOut=now()+8
 repeat task.wait(.2) until crew[a].status=="Out" or now()>tOut
 assert(crew[a].status=="Out" and not playRoot(a),"taken then out: "..tostring(crew[a].status))
 table.insert(checks,"chase, rescue and elimination")
 local n=0
 for _,group in {town.Cabinets,town.Relays} do
  for _,p in group:GetChildren() do
   if p:GetAttribute("Mode")~="Ready" then continue end
   move(b,p.Position-p.CFrame.LookVector*4)
   H.trigger(p.Use,b)
   assert(p:GetAttribute("Mode")=="Done","interact "..p.Name)
   n+=1
  end
 end
 assert(n==9 and night:GetAttribute("Power")==3,"grid "..n)
 table.insert(checks,"6 boxes + 3 relays")
 night:SetAttribute("Arrival",now()-.1)
 task.wait(.4)
 move(b,board.Position+board.CFrame.LookVector*5)
 H.trigger(board.Use,b)
 assert(crew[b].status=="Escaped","bus")
 task.wait(1)
 assert(night:GetAttribute("Phase")=="Results","results")
 table.insert(checks,"boarded and results")
 H.startRound(2)
 repeat task.wait(.2) until H.active()
 assert(playRoot(a) and playRoot(b) and not crew[a].used and not board.Use.Enabled and night:GetAttribute("Power")==0 and not d.open,"round reset")
 table.insert(checks,"round reset")
 task.wait(1)
 for _,p in {a,b} do
  local report=tostring(p:GetAttribute("ClientTest"))
  table.insert(checks,p.Name.." "..report)
  assert(report=="HUD OK ","unexpected client report")
 end
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local recorder=Instance.new("Script",game.ServerScriptService)
recorder.Source=[[game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,v) p:SetAttribute("ClientTest",v) end)]]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
local issues={}
game:GetService("LogService").MessageOut:Connect(function(line,kind)
 if kind==Enum.MessageType.MessageError and not line:find("CoreGui",1,true) and not line:find("[Roblox]",1,true) and #issues<3 then table.insert(issues,line) end
end)
while task.wait(.7) do
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local v=gui and gui:GetAttribute("Rendered") and "HUD OK" or "no HUD"
 game.ReplicatedStorage.Checks:FireServer(v.." "..table.concat(issues,"/"))
end
]]
print("PLAYTEST",test:ExecuteMultiplayerTestAsync(2,"Briar Glen"))
