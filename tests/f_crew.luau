-- A second listener verifies remote footsteps, stealth and distress without local-player sounds.
local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=false end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="World" or s.Name=="Atmos" end
end
local storage=game.ReplicatedStorage
Instance.new("RemoteEvent",storage.Night).Name="TownEvent"
local rem=Instance.new("RemoteEvent",storage)
rem.Name="CrewCheck"
workspace.Arrival.CFrame=CFrame.new(0,60,0)
local stage=Instance.new("Part")
stage.Name="Stage"
stage.Anchored=true
stage.Size=Vector3.new(65,1,50)
stage.CFrame=CFrame.new(0,60,0)
stage.Material=Enum.Material.Asphalt
stage.Parent=workspace
local server=Instance.new("Script",game.ServerScriptService)
server.Source=[=[
local test=game:GetService("StudioTestService")
local storage=game.ReplicatedStorage
local rem=storage.CrewCheck
storage.Night:SetAttribute("Phase","Night")
local ready={}
local actor,ear
task.delay(80,function() test:EndTest("timeout") end)
rem.OnServerEvent:Connect(function(p,cmd)
 if cmd=="ready" then
  table.insert(ready,p)
  if #ready<2 then return end
  actor,ear=ready[1],ready[2]
  for i,player in ready do
   player:SetAttribute("Status","Playing")
   player.Character:PivotTo(CFrame.new(i==1 and -13 or 0,64,i==1 and -8 or 3))
  end
  task.wait(1)
  rem:FireClient(ear,"listen")
 elseif p==ear then
  if cmd=="walk" then rem:FireClient(actor,13)
  elseif cmd=="wood" then
   workspace.Stage.Material=Enum.Material.WoodPlanks
   rem:FireClient(actor,-13)
  elseif cmd=="hide" then
   actor:SetAttribute("Hiding",true)
   rem:FireClient(actor,13)
  elseif cmd=="keeper" then
   actor:SetAttribute("Role","Keeper")
   actor:SetAttribute("Hiding",false)
   rem:FireClient(actor,-13)
  elseif cmd=="Down" or cmd=="Taken" then
   actor:SetAttribute("Role","Survivor")
   actor:SetAttribute("Status",cmd)
  else test:EndTest(cmd) end
 end
end)
]=]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local storage=game.ReplicatedStorage
local me=game.Players.LocalPlayer
local rem=storage:WaitForChild("CrewCheck")
local score=require(storage:WaitForChild("Score"))
local char=me.Character or me.CharacterAdded:Wait()
local hum=char:WaitForChild("Humanoid")
char:WaitForChild("HumanoidRootPart")
local heard={}
workspace.Terrain.ChildAdded:Connect(function(a)
 task.defer(function()
  if a.Name:find(" contact",1,true) then heard[a.Name]=(heard[a.Name] or 0)+1 end
 end)
end)
local cries=0
score.onCue(function(kind) if kind=="Scream" then cries+=1 end end)
local function check()
 local counts={}
 for _,cmd in {"walk","wood","hide","keeper"} do
  table.clear(heard)
  rem:FireServer(cmd)
  task.wait(2.28)
  if cmd=="walk" or cmd=="wood" then
   local n=heard[cmd=="walk" and "Road contact" or "Wood contact"] or 0
   assert(n>=2,"remote "..cmd.." "..n)
   table.insert(counts,n)
  else
   assert(not next(heard),cmd.." audible")
  end
 end
 rem:FireServer("Down")
 task.wait(1.85)
 assert(cries==1,"missing down")
 rem:FireServer("Taken")
 task.wait(.55)
 assert(cries==2,"missing taken")
 return "road "..counts[1]..", wood "..counts[2]..", hidden and keeper silent, Down + Taken >> OK"
end
rem.OnClientEvent:Connect(function(cmd)
 if cmd=="listen" then
  local ok,msg=pcall(check)
  rem:FireServer(ok and msg or "FAIL "..tostring(msg))
 else
  hum:MoveTo(Vector3.new(cmd,63,-8))
 end
end)
rem:FireServer("ready")
]=]
print("F_CREW",test:ExecuteMultiplayerTestAsync(2,"f_crew"))
