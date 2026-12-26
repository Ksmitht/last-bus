-- Two real clients, anchored only to isolate pose from locomotion. Exercise
-- our own rig and the other player's rig in the same simulation step.
local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="Bodies" end
end
-- A test-only entry point times the actual pose loop on twelve copies of
-- the streamed R15 rig, without launching twelve additional Studio clients.
local bodies=game.StarterPlayer.StarterPlayerScripts.Bodies
bodies.Source..=[=[

local benchmark=Instance.new("BindableFunction")
benchmark.Name="Bench"
benchmark.OnInvoke=function(char)
 local group=Instance.new("Folder")
 local actors={}
 local original=char.Archivable
 char.Archivable=true
 local now=workspace:GetServerTimeNow()
 for i=1,12 do
  local rig=char:Clone()
  rig.Parent=group
  -- Studio's current R15 defaults to AnimationConstraint. Keep a classic
  -- Motor6D rig in the batch to exercise both joint representations.
  if i==1 then
   for _,joint in rig:GetDescendants() do
    if joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
     local motor=Instance.new("Motor6D")
     motor.Name=joint.Name
     motor.Part0=joint.Attachment0.Parent
     motor.Part1=joint.Attachment1.Parent
     motor.C0=joint.Attachment0.CFrame
     motor.C1=joint.Attachment1.CFrame
     motor.Parent=joint.Parent
     joint:Destroy()
    end
   end
  end
  local actor={Character=rig,GetAttribute=function(_,name)
   if name=="Status" then return "Down" elseif name=="DownAt" then return now-2 end
  end}
  actors[i]=actor
  step(actor,now,1/60)
  assert(states[actor] and states[actor].joints.Root,"unbound R15 copy")
 end
 char.Archivable=original
 local elapsed=os.clock()
 for frame=1,90 do
  for _,actor in actors do step(actor,now+frame/60,1/60) end
 end
 elapsed=(os.clock()-elapsed)*1000/90
 local testMotor=states[actors[1]].joints.Root
 assert(testMotor:IsA("Motor6D") and testMotor.Transform.Position.Magnitude>1,"classic root")
 for _,actor in actors do release(actor) end
 assert(testMotor.Transform==CFrame.identity,"classic cleanup")
 group:Destroy()
 return elapsed
end
benchmark.Parent=script
]=]
local report=Instance.new("RemoteEvent",game.ReplicatedStorage)
report.Name="PoseReport"
local server=Instance.new("Script")
server.Source=[=[
local test=game:GetService("StudioTestService")
local players=game.Players
local results={}
local function spawnRig(p)
 local char=p.Character or p.CharacterAdded:Wait()
 local root=char:WaitForChild("HumanoidRootPart")
 root.Anchored=true
 root.CFrame=workspace["Briar Glen"].Marks.PlayerSpawn.CFrame
 p:SetAttribute("RigReady",true)
end
players.PlayerAdded:Connect(spawnRig)
for _,p in players:GetPlayers() do task.spawn(spawnRig,p) end
task.delay(80,function() test:EndTest("timeout") end)
game.ReplicatedStorage.PoseReport.OnServerEvent:Connect(function(_,line)
 table.insert(results,line)
 if #results==2 then test:EndTest(table.concat(results," / ")) end
end)
]=]
server.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Source=[=[
local storage=game.ReplicatedStorage
local players=game.Players
local me=players.LocalPlayer
local report=storage:WaitForChild("PoseReport")
local out={}
local function now() return workspace:GetServerTimeNow() end
local function check()
 local other
 repeat
  task.wait(.1)
  for _,p in players:GetPlayers() do
   if p~=me and p:GetAttribute("RigReady") and p.Character then other=p end
  end
 until other and me:GetAttribute("RigReady")
 local char=other.Character
 local hum=char:WaitForChild("Humanoid")
 local root=char:WaitForChild("HumanoidRootPart")
 local joint=char:WaitForChild("LowerTorso",5)
 assert(joint,"expected R15, got "..tostring(hum.RigType))
 local pelvis=joint
 joint=pelvis:WaitForChild("Root",5)
 assert(joint,"no root joint")
 table.insert(out,joint.ClassName)
 local shoulder=char:WaitForChild("RightUpperArm"):WaitForChild("RightShoulder")
 local bench=me.PlayerScripts:WaitForChild("Bodies"):WaitForChild("Bench",8)
 local cost=bench:Invoke(char)
 table.insert(out,("12 poses incl Motor6D %.2f ms/frame"):format(cost))
 assert(cost<8,"pose loop over budget")
 -- Studio can pause the first client while the second joins and the map
 -- streams. Start the timed fall only after terrain and both rigs settle.
 if not game:IsLoaded() then game.Loaded:Wait() end
 repeat task.wait(.1) until workspace:GetAttribute("TerrainReady")
 local stable=0
 repeat
  local dt=game:GetService("RunService").PreSimulation:Wait()
  stable=dt<.12 and stable+dt or 0
 until stable>.8
 local score=require(storage:WaitForChild("Score"))
 local thuds,crawls,drags=0,0,0
 score.collapse=function() thuds+=1 end
 score.crawl=function() crawls+=1 end
 score.drag=function() drags+=1 end
 local function down(p,age)
  p:SetAttribute("DownAt",now()-age)
  p:SetAttribute("Status","Down")
 end
 down(other,.07)
 task.wait(.1)
 assert(joint.Transform.Position.Magnitude<1.8,"instant collapse")
 task.wait(.56)
 assert(joint.Transform.Position.Magnitude>1,"no fall")
 assert(pelvis.CFrame.UpVector:Dot(root.CFrame.LookVector)>.8,"not prone")
 local still=shoulder.Transform
 task.wait(.23)
 assert(shoulder.Transform~=still,"no shiver")
 assert(thuds==1,("impact count %d after %.2f s"):format(thuds,now()-other:GetAttribute("DownAt")))
 local move=game:GetService("RunService").PreAnimation:Connect(function() hum:Move(Vector3.xAxis) end)
 task.wait(1.52)
 move:Disconnect()
 hum:Move(Vector3.zero)
 assert(crawls>0 and shoulder.Transform~=still,"no crawl strokes "..crawls)
 other:SetAttribute("Status","Playing")
 other:SetAttribute("DownAt",nil)
 task.wait(.1)
 assert(joint.Transform.Position.Magnitude<.75,"stand failed")
 table.insert(out,"fall, shiver, crawl, stand")
 storage.Night:SetAttribute("Mode","Hunter")
 local function take(p,age)
  p:SetAttribute("TakenAt",now()-age)
  p:SetAttribute("TakenFrom",root.Position)
  p:SetAttribute("TakenStart",root.Position+Vector3.xAxis*3)
  p:SetAttribute("TakenTo",root.Position+Vector3.zAxis*18)
  p:SetAttribute("Status","Taken")
 end
 local limb=char.RightHand
 limb.LocalTransparencyModifier=.1
 take(other,1)
 take(me,1)
 task.wait(.21)
 assert(char.RightFoot:FindFirstChild("Mist grip") and char.LeftFoot:FindFirstChild("Mist grip"),"ankles")
 assert(drags==2,"drag count "..drags)
 assert(pelvis.CFrame.UpVector.Z<-.85 and pelvis.CFrame.LookVector.Y<-.8,"feet-first face-down")
 assert(char.RightFoot.Position.Z>pelvis.Position.Z and limb.Position.Z<pelvis.Position.Z,"reach")
 local wrist=limb.RightWrist.Transform
 task.wait(.27)
 assert(limb.RightWrist.Transform~=wrist,"no clawing")
 table.insert(out,"feet first + wrist flex")
 local own=me.Character.RightHand
 local before=own.LocalTransparencyModifier
 take(other,3.7)
 take(me,3.7)
 task.wait(.12)
 assert(root:FindFirstChild("Shroud") and limb.LocalTransparencyModifier>.46,"no fade")
 assert(own.LocalTransparencyModifier==before,"local cutaway overwritten")
 other:SetAttribute("Status","Out")
 task.wait(.12)
 assert(math.abs(limb.LocalTransparencyModifier-.1)<.02 and not root:FindFirstChild("Shroud"),"fade cleanup")
 assert(not char.LeftFoot:FindFirstChild("Mist grip"),"grip cleanup")
 storage.Night:SetAttribute("Mode","Classic")
 take(other,1)
 task.wait(.12)
 assert(not char.LeftFoot:FindFirstChild("Mist grip"),"AI got tendrils")
 assert(joint.Transform.Position.Magnitude>1,"missing second pose")
 char.Parent=nil
 task.wait(.14)
 assert(joint.Transform.Position.Magnitude<.75,"removal cleanup")
 table.insert(out,"Taken, grips, fade, removal")
end
local ok,err=pcall(check)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
print("E_POSES",test:ExecuteMultiplayerTestAsync(2,"e_poses"))
