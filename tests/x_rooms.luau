-- Isolate the camera and the real room listener from other client scripts.
local server=[=[
local service=game:GetService("StudioTestService")
game.Players.CharacterAutoLoads=false
game.ReplicatedStorage.RoomReport.OnServerEvent:Connect(function(player,message)
 if message=="respawn" then
  player:LoadCharacterAsync()
 else
  service:EndTest(message)
 end
end)
task.delay(90,function() service:EndTest("FAIL timeout") end)
]=]
local client=[=[
local rs=game.ReplicatedStorage
local report=rs:WaitForChild("RoomReport")
local me=game.Players.LocalPlayer
local checks,errors={},{}
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("Rooms") or trace:find("Score") then table.insert(errors,message) end
end)
local function await(label,check,seconds)
 local untilTime=os.clock()+(seconds or 5)
 repeat
  local value=check()
  if value then return value end
  task.wait()
 until os.clock()>untilTime
 error(label,2)
end
local ok,problem=pcall(function()
 local cam=await("camera",function() return workspace.CurrentCamera end)
 cam.CameraType=Enum.CameraType.Scriptable
 local town=workspace:WaitForChild("Briar Glen")
 local arch=town:WaitForChild("Expansion"):WaitForChild("Architecture")
 local machine=town:WaitForChild("Lobby"):WaitForChild("Annex"):WaitForChild("Vending")
 local sites={
  {"WardAir",arch.Hospital.Floor,Vector3.new(-72,-155.5,-34),"ValleyPlea"},
  {"DrainRun",arch.Sewers.Floor,Vector3.new(6,-163.7,-34),"ValleyBawl"},
  {"DispatchFan",arch.Police.Floor,Vector3.new(58,-158.8,-47),"ValleyBolt"},
  {"LockerDraft",arch.School.Floor,Vector3.new(-91.2,-157.9,34),"ValleyKnock"},
  {"SealPlant",arch.Bunker.Floor,Vector3.new(0,-158,32),"ValleyPulse"},
  {"VaultAir",arch.Cemetery.Floor,Vector3.new(72,-156.5,34),"ValleyArc"},
  {"ColaCooler",machine,machine.Position,"ValleySnap"},
 }
 -- Exercise a fully pending bank even after all seven recordings are approved.
 local ids=require(rs:WaitForChild("AssetIds"))
 local original={}
 for _,site in sites do
  original[site[1]]=ids[site[1]]
  ids[site[1]]=nil
 end
 local copy=rs:WaitForChild("Sounds"):Clone()
 copy.Parent=rs
 local pending=require(copy)
 copy:Destroy()
 local substitutes=0
 for _,site in sites do
  local name=site[1]
  assert(pending[name]==nil,"pending "..name)
  if not original[name] then substitutes+=1 end
  ids[name]=original[name] or assert(ids[site[4]])
 end
 local list=require(rs.Sounds)
 local score=require(rs.Score)
 local world=game.SoundService.World
 local bus=world.Town
 local night=rs.Night
 night:SetAttribute("Mode","Classic")
 night:SetAttribute("Phase","Night")
 -- A missing entry must also be safe to request through Score.
 local cooler=list.ColaCooler
 list.ColaCooler=nil
 assert(not score.play("ColaCooler",machine),"played missing id")
 list.ColaCooler=cooler
 table.insert(checks,"7 nil IDs, "..substitutes.." test IDs")
 local function soundAt(site)
  local point=site[2]:FindFirstChild("Room tone")
  return point and point:FindFirstChild(site[1])
 end
 local function alone(site)
  for _,other in sites do
   local count=0
   for _,point in other[2]:GetChildren() do
    if point.Name=="Room tone" then count+=1 end
   end
   if count~=(site==other and 1 or 0) then return false end
  end
  return true
 end
 local function visit(site)
  local name=site[1]
  cam.CFrame=CFrame.new(site[3]+Vector3.new(0,1,1))
  local s=await(name.." inactive or distant loop left behind",function()
   local sound=soundAt(site)
   return sound and sound.Playing and sound.IsLoaded and sound.Volume>=list[name].volume-.0001 and alone(site) and sound
  end,18)
  assert(s.Looped and s.SoundGroup==bus and s.SoundId==ids[name],name.." routing")
  assert((s.Parent.WorldPosition-site[3]).Magnitude<.05,name.." position")
  assert(s.RollOffMinDistance==(site[2]==machine and 4 or 10) and s.RollOffMaxDistance==(site[2]==machine and 14 or 32),name.." range")
  return s
 end
 local listener=me.PlayerScripts:WaitForChild("Rooms")
 listener.Enabled=true
 local ward=visit(sites[1])
 cam.CFrame=CFrame.new(sites[2][3])
 await("crossfade",function()
  local drain=soundAt(sites[2])
  return drain and drain.Volume>0 and drain.Volume<list.DrainRun.volume and ward.Volume>0 and ward.Volume<list.WardAir.volume
 end)
 for i=2,6 do visit(sites[i]) end
 assert(not ward.Parent,"old loop survived")
 table.insert(checks,"6 Lower Line loops, Town, camera crossfade")
 local vault=soundAt(sites[6])
 local function silence(label)
  await(label,function() return bus.Volume==0 end)
  assert(vault.Playing and vault.SoundGroup==bus and world.Volume>0,label.." routing")
  for _,name in {"CallerJaw","Step","Click"} do
   local s=assert(score.play(name,vault.Parent))
   assert(s.SoundGroup==world and s.Playing and s.Volume>0,label.." muted "..name)
   s:Destroy()
  end
 end
 local function restored()
  await("Town did not return",function() return bus.Volume==1 end)
  assert(soundAt(sites[6])==vault and vault.Playing and vault.Volume>0,"restarted loop")
 end
 night:SetAttribute("RegionEvent","Silent Night")
 silence("Silent Night")
 night:SetAttribute("RegionEvent","")
 restored()
 night:SetAttribute("Hush",workspace:GetServerTimeNow()+1.1)
 silence("Hush")
 restored()
 table.insert(checks,"Silent Night and Hush restore, cues on World")
 score.update(.5,8,true,true,nil,true)
 await("threat fade",function() return vault.Volume==0 end)
 score.update(8,1000,false,false,nil,false)
 visit(sites[6])
 local floor=sites[6][2]
 floor.Parent=nil
 await("stream out",function() return not vault.Parent end)
 floor.Parent=arch.Cemetery
 vault=visit(sites[6])
 night:SetAttribute("Round",42)
 await("round reset",function() return not vault.Parent end)
 vault=visit(sites[6])
 report:FireServer("respawn")
 await("respawn",function() return me.Character and not vault.Parent end,25)
 cam.CameraType=Enum.CameraType.Scriptable
 vault=visit(sites[6])
 night:SetAttribute("Mode","Hunter")
 task.wait(.45)
 assert(not vault.Parent and alone(nil),"Hunter")
 night:SetAttribute("Mode","Classic")
 vault=visit(sites[6])
 score.fail("VaultAir")
 task.wait(.45)
 assert(not vault.Parent and alone(nil),"failed id replaced")
 table.insert(checks,"threat, streaming, reset, respawn, Hunter, failed ID")
 night:SetAttribute("Phase","Lobby")
 local cola=visit(sites[7])
 cam.CFrame=CFrame.new(machine.Position+Vector3.new(15,0,0))
 await("vending exit",function() return not cola.Parent and alone(nil) end)
 cola=visit(sites[7])
 night:SetAttribute("Phase","Starting")
 task.wait(.45)
 assert(not cola.Parent and alone(nil),"phase cleanup")
 table.insert(checks,"vending, range and phase cleanup")
end)
report:FireServer(table.concat(checks," | ").." >> "..(not ok and "FAIL "..tostring(problem) or errors[1] and "FAIL "..errors[1] or "OK"))
]=]
if not game then
 local compile=require("@lune/luau").compile
 assert(compile(server) and compile(client))
 print("X_ROOMS scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("RoomsInTests",true)
local scripts=game.StarterPlayer.StarterPlayerScripts
for _,root in {game.ServerScriptService,scripts} do
 for _,s in root:GetDescendants() do
  if s:IsA("Script") or s:IsA("LocalScript") then s.Enabled=false end
 end
end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="RoomReport"
local runner=Instance.new("Script")
runner.Name="RoomRunner"
runner.Source=server
runner.Parent=game.ServerScriptService
local observer=Instance.new("LocalScript")
observer.Name="RoomObserver"
observer.Source=client
observer.Parent=scripts
print("X_ROOMS",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_rooms"))
