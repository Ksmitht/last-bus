-- Drive the real clients against an isolated copy of town hardware above the map.
local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=false end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="World" or s.Name=="Atmos" or s.Name=="Nightfall" or s.Name=="Captions" end
end
local storage=game.ReplicatedStorage
local report=Instance.new("RemoteEvent",storage)
report.Name="MotionCheck"
Instance.new("RemoteEvent",storage.Night).Name="TownEvent"
local platform=Instance.new("Part")
platform.Name="Course"
platform.Anchored=true
platform.Size=Vector3.new(95,1,95)
platform.Material=Enum.Material.Asphalt
platform.Position=Vector3.new(0,26,0)
platform.Parent=workspace
workspace.Arrival.CFrame=CFrame.new(0,26,0)
local town=workspace["Briar Glen"]
local door=town.Doors:GetChildren()[1]
door.Name="Sample"
door:PivotTo(CFrame.new(-9,30,-9))
local function move(p,cf)
 for _,v in p:GetChildren() do
  if v:IsA("BasePart") then v.CFrame=cf*p.CFrame:ToObjectSpace(v.CFrame) end
 end
 p.CFrame=cf
 p:SetAttribute("Mode","Off")
end
move(town.Cabinets:GetChildren()[1],CFrame.new(0,30,-9))
move(town.Relays.Market,CFrame.new(9,30,-9))
local server=Instance.new("Script",game.ServerScriptService)
server.Source=[=[
local test=game:GetService("StudioTestService")
local town=workspace["Briar Glen"]
local report=game.ReplicatedStorage.MotionCheck
local night=game.ReplicatedStorage.Night
local signal=night.Signal
local panel=town.Doors.Sample.Panel
local box
for _,v in town.Cabinets:GetChildren() do if v.Position.Y==30 then box=v end end
local relay=town.Relays.Market
local land=require(game.ReplicatedStorage.Land)
local ford=Vector3.new(land.channel(3),.35,3)
local bed=Instance.new("Part")
bed.Anchored=true
bed.Size=Vector3.new(18,1,32)
bed.Position=ford-Vector3.yAxis*3.55
bed.Parent=workspace
night:SetAttribute("Phase","Night")
night:SetAttribute("Need",2)
night:SetAttribute("Power",0)
night:SetAttribute("Ends",workspace:GetServerTimeNow()+500)
night:SetAttribute("Mode","Classic")
task.delay(85,function() test:EndTest("timeout") end)
report.OnServerEvent:Connect(function(p,act)
 if act=="start" then
  p:SetAttribute("Status","Playing")
  p:SetAttribute("Captions",true)
  p:SetAttribute("Battery",100)
  box:SetAttribute("Mode","Ready")
 elseif act=="lock" then
  panel:SetAttribute("RattleAt",workspace:GetServerTimeNow())
 elseif act=="open" then
  signal:FireClient(p,"Door",panel,true)
 elseif act=="repair" then
  box:SetAttribute("Mode","Done")
  signal:FireClient(p,"Click",box)
 elseif act=="ready" then
  relay:SetAttribute("Mode","Ready")
 elseif act=="power" then
  relay:SetAttribute("Mode","Done")
  signal:FireClient(p,"Power",relay)
 elseif act=="trip" then
  relay:SetAttribute("Mode","Ready")
  signal:FireClient(p,"Trip",relay)
 elseif act=="events" then
  p:SetAttribute("Keys","Cinema")
  p:SetAttribute("Battery",18)
  signal:FireClient(p,"Glass",panel)
  signal:FireClient(p,"Search",panel)
  signal:FireClient(p,"Unleashed")
  signal:FireClient(p,"Blackout",panel.Position)
  signal:FireClient(p,"Captured",nil,panel.Position)
  night:SetAttribute("Climax",true)
 elseif act=="wet" or act=="dry" then
  p.Character:PivotTo(CFrame.new(act=="wet" and ford or Vector3.new(0,30,0)))
  p:SetAttribute("Wading",act=="wet")
 else
  test:EndTest(act)
 end
end)
]=]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local storage=game.ReplicatedStorage
local report=storage:WaitForChild("MotionCheck")
local me=game.Players.LocalPlayer
local out,errors={},{}
game:GetService("LogService").MessageOut:Connect(function(s,k)
 if k==Enum.MessageType.MessageError and not s:find("ContentProvider") then table.insert(errors,s) end
end)
local function waitFor(name,pred,limit)
 local t=os.clock()
 repeat
  if pred() then return end
  task.wait()
 until os.clock()-t>(limit or 3)
 error(name,0)
end
local ok,err=pcall(function()
 local score=require(storage:WaitForChild("Score"))
 local seen={}
 score.onCue(function(kind) seen[kind]=true end)
 local char=me.Character or me.CharacterAdded:Wait()
 local root=char:WaitForChild("HumanoidRootPart")
 local hum=char:WaitForChild("Humanoid")
 local gui=me.PlayerGui:WaitForChild("LastBus",20)
 local town=workspace:WaitForChild("Briar Glen")
 local fx=workspace:WaitForChild("Local motion",12)
 local panel=town:WaitForChild("Doors"):WaitForChild("Sample",12).Panel
 local box
 for _,p in town:WaitForChild("Cabinets"):GetChildren() do if p.Position.Y==30 then box=p end end
 local relay=town:WaitForChild("Relays").Market
 local function prop(name,base)
  for _,v in fx:GetChildren() do
   if v.Name==name and (v.Position-base.Position).Magnitude<5 then return v end
  end
 end
 report:FireServer("start")
 waitFor("setup",function() return me:GetAttribute("Captions") and prop("Access door",box) and prop("Relay lever",relay) end)
 task.wait(.5)
 local home=panel.CFrame
 for _,act in {"lock","open"} do
  report:FireServer(act)
  waitFor(act.." start",function() return panel.LocalTransparencyModifier==1 and fx:FindFirstChild("Door Panel") end)
  local proxy=fx["Door Panel"]
  waitFor(act.." movement",function() return (proxy.Position-home.Position).Magnitude>.01 end)
  assert(not proxy.CanCollide and not proxy.CanQuery,"proxy collision")
  waitFor(act.." restore",function() return not proxy.Parent and panel.LocalTransparencyModifier==0 end)
  assert(panel.CFrame==home,"hinge changed")
 end
 assert(seen.Rattling and seen.Door,"door captions")
 table.insert(out,"lock and hinge restore")
 local cover=prop("Access door",box)
 local closed=cover.CFrame
 assert(cover.Transparency==0,"cover hidden")
 report:FireServer("repair")
 waitFor("cartridge",function() return fx:FindFirstChild("Cartridge") end)
 local fuse=fx.Cartridge
 local start=fuse.Position
 waitFor("fuse movement",function() return (start-fuse.Position).Magnitude>.25 and (closed.Position-cover.Position).Magnitude>.3 end)
 waitFor("sparks and blink",function() return workspace.Terrain:FindFirstChild("Sparks") and box.Beacon.LocalTransparencyModifier>.35 end)
 waitFor("restore grid",function() return not fuse.Parent and box.Beacon.LocalTransparencyModifier==0 end)
 for _,p in box:GetChildren() do
  if p.Name=="Fuse" then assert(p.LocalTransparencyModifier==0,"fuse hidden") end
 end
 assert(seen.Switch and seen.Fuse,"repair captions")
 table.insert(out,"cover, fuse, sparks, blink, restore")
 local arm=prop("Relay lever",relay)
 local up=arm.Position
 report:FireServer("ready")
 waitFor("ready caption",function() return seen.Relay end)
 report:FireServer("power")
 waitFor("lever throw",function() return arm.Position.Y<up.Y-.9 and seen.Power end)
 task.wait(.72)
 report:FireServer("trip")
 waitFor("lever reset",function() return (arm.Position-up).Magnitude<.01 and seen.Thud end)
 table.insert(out,"ready, power, trip")
 report:FireServer("events")
 waitFor("events",function() return seen.Siren and seen.Key and seen.Battery end)
 for _,kind in {"Knock","Unleashed","Blackout","Captured","Glass"} do assert(seen[kind],kind) end
 assert(gui:GetAttribute("Caption"),"HUD captions")
 table.insert(out,"keys, low charge, search, glass, release, blackout, capture, siren")
 local default=Instance.new("Sound")
 default.Name="Running"
 default.Parent=root
 task.wait(.1)
 assert(default.Volume==0,"stock sound audible")
 hum:MoveTo(root.Position-Vector3.xAxis*17)
 waitFor("asphalt steps",function() return workspace.Terrain:FindFirstChild("Road contact") end)
 hum:MoveTo(root.Position)
 waitFor("ground",function() return hum.FloorMaterial~=Enum.Material.Air end)
 hum:ChangeState(Enum.HumanoidStateType.Jumping)
 waitFor("takeoff",function() return seen.Scrape end)
 waitFor("landing",function() return seen.Jump and workspace.Terrain:FindFirstChild("Dust") end)
 table.insert(out,"default muted, road, takeoff and landing")
 report:FireServer("wet")
 waitFor("water state",function() return me:GetAttribute("Wading") end)
 waitFor("water entry "..tostring(root.Position),function() return seen.Wade end)
 assert(fx:FindFirstChild("Ripple"),"ring missing")
 hum:MoveTo(root.Position+Vector3.zAxis*13)
 waitFor("wake",function() return fx:FindFirstChild("Wake") and seen.Splash end)
 report:FireServer("dry")
 waitFor("drips",function() return workspace.Terrain:FindFirstChild("Drops") end)
 task.wait(2.8)
 assert(not fx:FindFirstChild("Wake") and not fx:FindFirstChild("Ripple") and not workspace.Terrain:FindFirstChild("Drops"),"water cleanup")
 table.insert(out,"entry, wake, drips, cleanup")
 assert(#errors==0,"client errors "..#errors)
end)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
print("F_WORLD",test:ExecuteMultiplayerTestAsync(1,"f_world"))
