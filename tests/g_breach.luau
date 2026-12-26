-- Breaking in: hunting, the Night Caller smashes an ordinary shut door and a ground-floor window between him and his
-- prey (after a wind-up, with a Breach signal to clients); locked and castle doors hold; all of it mends next round.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local reports={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(_,cf,kind) table.insert(reports,{cf=cf,kind=kind}) end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(200,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night,town,Breach=H.crew,H.ai,H.now,H.playRoot,H.night,H.town,H.Breach
 local V=Vector3.new
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 local r=playRoot(p)
 crew[p].safe=now()+1e6
 r.Anchored=true
 ai:rest(now(),1e6)
 assert(night:GetAttribute("Breaches")==0,"breaches at the start")
 local function report(kind)
  local t=os.clock()
  repeat
   for _,x in reports do if x.kind==kind then return x end end
   task.wait(.1)
  until os.clock()-t>5
 end
 -- Both sides of a panel or pane: token positions `near` and `far` studs out, on the floor.
 local function sides(cf,near,far)
  return ai:ground(cf*V(0,1,near),1),ai:ground(cf*V(0,1,-far),1)
 end
 local function mark(p1) return p1-V(0,.1,0) end -- the player's root for a token-height point
 -- 1. A door he runs into while hunting.
 local door,from,to
 for _,d in H.doors do
  if not Breach.can(d) then continue end
  for _,flip in {1,-1} do
   local cf=d.closed*CFrame.Angles(0,flip==1 and 0 or math.pi,0)
   local a,b=sides(cf,6,9)
   local flat=math.abs(a.Y-b.Y)<1.5 and math.abs(a.Y-d.closed.Position.Y)<3
   if flat and not ai.clear(a,b) and ai.clear(a,b,d.panel) then door,from,to=d,a,b break end
  end
  if door then break end
 end
 assert(door,"no ordinary door with room on both sides")
 r.CFrame=CFrame.new(mark(to))
 local start=now()
 ai:hunt(start,p,20,from)
 repeat task.wait(.05) until door.broken or now()-start>12
 assert(door.broken,"door held: "..door.site)
 local took=now()-start
 ai:rest(now(),1e6)
 assert(took>=(Config.Breach.Wind or .35)-.05,"no wind-up "..took)
 assert(door.panel.CanCollide==false and door.panel.Transparency==1 and not door.panel.Use.Enabled and door.panel:GetAttribute("Broken")==true,"broken door state")
 H.setDoor(door,false)
 assert(door.open and door.panel.CanCollide==false,"a broken door shut again")
 local wood=report("Wood")
 assert(wood and (wood.cf.Position-door.closed.Position).Magnitude<4,"no Wood signal")
 assert((to-from):Dot(wood.cf.LookVector)>0,"pieces fly back at him")
 table.insert(checks,string.format("door %s smashed in %.1fs",door.site,took))
 -- 2. A window between them.
 local pane
 for _,w in town.Windows:GetChildren() do
  if not w:IsA("BasePart") or w:GetAttribute("Upper") then continue end
  for _,flip in {1,-1} do
   local cf=w.CFrame*CFrame.Angles(0,flip==1 and 0 or math.pi,0)
   local a,b=sides(cf,7,3)
   if math.abs(a.Y-b.Y)<3 and not ai.clear(a,b) and ai:paneAhead(a,b)==w then pane,from,to=w,a,b break end
  end
  if pane then break end
 end
 assert(pane,"no window he could go through")
 r.CFrame=CFrame.new(mark(to))
 start=now()
 ai:hunt(start,p,20,from)
 repeat task.wait(.05) until pane:GetAttribute("Broken") or now()-start>12
 assert(pane:GetAttribute("Broken") and pane.CanCollide==false and pane.Transparency==1,"window held")
 took=now()-start
 ai:rest(now(),1e6)
 assert(took>=Config.Breach.Wind-.05,"no wind-up at the glass "..took)
 local glass=report("Glass")
 assert(glass and (glass.cf.Position-pane.Position).Magnitude<1,"no Glass signal")
 assert(night:GetAttribute("Breaches")==2,"breach count "..tostring(night:GetAttribute("Breaches")))
 assert(crew[p].status=="Playing","caught while immune")
 table.insert(checks,string.format("window smashed in %.1fs",took))
 -- 3. Locked and castle doors hold, whoever is behind them.
 local locked,castle=0,0
 for _,d in H.doors do
  if not (d.lockId or d.room or d.bolt) or d.open then continue end
  local cf=d.closed
  for _=1,3 do H.passDoor(cf*V(0,0,3),false,cf*V(0,0,-6)) task.wait(.2) end
  assert(not d.broken and Breach.door(d,cf*V(0,0,3))==false,"smashed "..d.site)
  if d.lockId then locked+=1 assert(not d.open,"a locked door opened "..d.site) else castle+=1 end
 end
 assert(locked>0,"no locked doors tried")
 table.insert(checks,string.format("%d locked and %d castle doors held",locked,castle))
 -- 4. The next round starts with everything whole.
 night:SetAttribute("Ends",now())
 repeat task.wait(.1) until not H.active()
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 assert(not door.broken and not door.open and door.panel.CanCollide and door.panel.Transparency<1 and door.panel.Use.Enabled and not door.panel:GetAttribute("Broken"),"door not mended")
 assert(pane.CanCollide and pane.Transparency<1 and not pane:GetAttribute("Broken"),"window not mended")
 assert(night:GetAttribute("Breaches")==0,"count not reset")
 table.insert(checks,"mended")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local remote=game.ReplicatedStorage:WaitForChild("Checks")
game.ReplicatedStorage:WaitForChild("Night"):WaitForChild("Signal").OnClientEvent:Connect(function(kind,cf,what)
 if kind=="Breach" then remote:FireServer(cf,what) end
end)
]]
print("G_BREACH",test:ExecuteMultiplayerTestAsync(1,"g_breach"))
