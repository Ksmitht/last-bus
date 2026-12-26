-- Exercise each entrance in a real server, including one-way closures and the air timer.
if not game then
 local r=require("../src/server/RegionRules")
 local rng={NextInteger=function(_,a,b) return b end}
 for _,map in {"Briar Glen","Quarantine","Floodplain"} do
  local links={}
  for i=1,8 do links[i]={id=i,closedOn=i<3 and "Quarantine" or i>6 and "Floodplain" or nil} end
  local n=0
  for _ in r.closures(links,map) do n+=1 end
  assert(n==(map=="Briar Glen" and 0 or 2))
 end
 local deck=table.clone(r.events)
 for i=1,4 do local e=r.draw(deck,rng,300,false,false,0) assert(e and e~="Blackout" and e~="Blood Moon") end
 assert(not r.draw(deck,rng,300,false,true,0))
 assert(r.draw(deck,rng,300,true,false,1) and r.draw(deck,rng,300,true,false,1))
 print("X_REGIONS rules OK")
 return
end
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
for k,v in {Intro=0,Modifier="None",Glimpses=0,TownEvents=false,Round=600} do cfg:SetAttribute(k,v) end
local report=Instance.new("RemoteEvent",game.ReplicatedStorage)
report.Name="RegionTest"
local client=Instance.new("LocalScript")
client.Source=[=[
local rs=game.ReplicatedStorage
local me=game.Players.LocalPlayer
local town=game.SoundService:WaitForChild("World"):WaitForChild("Town")
local grade=game.Lighting:WaitForChild("LowerLine")
local map=me.PlayerGui:WaitForChild("LastBus"):WaitForChild("Root"):WaitForChild("Map")
local monitor=game.ReplicatedStorage:FindFirstChild("TestFrames")~=nil
while task.wait(.12) do
 if monitor and me:GetAttribute("Status")=="Playing" then map.Visible=true end
 local event=rs.Night:GetAttribute("RegionEvent") or ""
 local tinted=event=="Heavy Fog" or event=="Blood Moon" or event=="Blackout" or event=="Silent Night"
 if grade.Enabled==tinted and town.Volume==(event=="Silent Night" and 0 or 1) then
  rs.RegionTest:FireServer(event,game.Lighting.FogEnd,map.RouteName.Text)
 end
end
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
local runner=Instance.new("Script")
runner.Source=[=[
local H=require(game.ServerScriptService.Hook)
local service=game:GetService("StudioTestService")
local stop,seen,fog,title=false
local checks={}
local function finish(s)
 if stop then return end
 stop=true
 service:EndTest(table.concat(checks," | ").." >> "..s)
end
game.ReplicatedStorage.RegionTest.OnServerEvent:Connect(function(_,e,f,s) seen,fog,title=e,f,s end)
task.delay(170,function() finish("FAIL timeout") end)
local function waitFor(why,f,seconds)
 local untilTime=os.clock()+(seconds or 6)
 repeat if f() then return end task.wait(.08) until os.clock()>untilTime
 error(why)
end
local ok,problem=pcall(function()
 waitFor("ready",function() return H.ready and seen=="" end,60)
 assert(H.waitTerrain(40))
 H.startRound(1)
 waitFor("night",H.active,35)
 local p=game.Players:GetPlayers()[1]
 local r=H.playRoot(p)
 r.Anchored=true
 H.ai:rest(H.now(),1e6)
 local fn=game.ServerScriptService.Regions.Test
 local n=H.night
 local world=H.town.Expansion.Regions
 local function call(...) return fn:Invoke(...) end
 local above,below={},{}
 for _,o in world:GetChildren() do
  if o.Name=="Gate" then
   local set=o.Position.Y< -100 and below or above
   set[o:GetAttribute("Link")]=o
  end
 end
 for _,map in {"Quarantine","Floodplain","Briar Glen"} do
  n:SetAttribute("Map",map) call("step")
  for i=1,8 do
   local id="Line"..i
   assert(above[id].Use.Enabled==(above[id]:GetAttribute("ClosedOn")~=map),map..id)
   assert(below[id].Use.Enabled,"exit "..id)
  end
  assert((world:FindFirstChild("Blockade")~=nil)==(map~="Briar Glen"))
 end
 table.insert(checks,"3 layouts")
 for i=1,8 do
  local id="Line"..i
  local a,b=above[id],below[id]
  call("rested",p)
  r.CFrame=a:GetAttribute("Landing")
  assert(call("use",p,a),"enter "..id)
  assert(p:GetAttribute("FieldRoom")=="Underground" and (r.Position-b:GetAttribute("Landing").Position).Magnitude<1,"landing "..id)
  if i==1 and game.ReplicatedStorage:FindFirstChild("TestFrames") then
   waitFor("floor plan",function() return title=="LOWER LINE" end)
  end
  if i==2 then
   local left=p:GetAttribute("FieldLeave")
   r.CFrame=world.Danger.CFrame+CFrame.new(0,3,0).Position
   call("step")
   assert(p:GetAttribute("FieldLeave")<=left-8,"gas")
   call("air",p,-1) call("step")
  else
   call("rested",p)
   assert(call("use",p,b),"exit "..id)
  end
  assert(p:GetAttribute("FieldRoom")=="" and r.Position.Y>0,"surface "..id)
  if i==1 and game.ReplicatedStorage:FindFirstChild("TestFrames") then
   waitFor("street map",function() return title=="BRIAR GLEN" end)
   table.insert(checks,"map change")
  end
 end
 table.insert(checks,"8 passages, gas and rescue")
 for _,event in require(game.ServerScriptService.RegionRules).events do
  assert(call("start",event,20),"start "..event)
  assert(not call("start",event,2),"overlap")
  waitFor("client "..event,function() return seen==event and (event~="Heavy Fog" or fog<60) end)
  assert(world.Emergency.Glow.Enabled==(event=="Blackout"),"lights")
  assert((world:FindFirstChild("FalseBus")~=nil)==(event=="False Evacuation"),"bus")
  assert((world:FindFirstChild("Blockade")~=nil)==(event=="Earthquake"),"quake")
  call("stop")
  waitFor("restore "..event,function() return seen=="" end)
  assert(not world.Emergency.Glow.Enabled and not world:FindFirstChild("FalseBus") and not world:FindFirstChild("Blockade"),"cleanup")
  table.insert(checks,event)
 end
end)
finish(ok and "OK" or "FAIL "..tostring(problem))
]=]
runner.Parent=game.ServerScriptService
print("X_REGIONS",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_regions"))
