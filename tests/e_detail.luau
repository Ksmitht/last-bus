-- Positive-path streaming test for an approved build. The missing-ID cases
-- have independent coverage in a_assets and a_assets2.
local test=game:GetService("StudioTestService")
local lots=workspace["Briar Glen"].Lots
local n=0
for _,m in lots:GetChildren() do
 if m:FindFirstChild("Masonry") then
  n+=1
  m.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
 end
end
assert(n==6,"stone lots")
local castle=workspace["Briar Glen"].Castle
castle["Spiral 1"].ModelStreamingMode=Enum.ModelStreamingMode.Persistent
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="Graphics" end
end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="DetailReport"
local server=Instance.new("Script")
server.Source=[=[
local test=game:GetService("StudioTestService")
task.delay(95,function() test:EndTest("timeout") end)
game.ReplicatedStorage.DetailReport.OnServerEvent:Connect(function(_,line) test:EndTest(line) end)
]=]
server.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Source=[=[
local storage=game.ReplicatedStorage
local report=storage:WaitForChild("DetailReport")
local out={}
local function check()
 local cam=workspace.CurrentCamera
 local lots=workspace:WaitForChild("Briar Glen"):WaitForChild("Lots")
 local art=storage:WaitForChild("ValleyArt")
 local draw=require(storage:WaitForChild("Effigy"))
 for _,name in {"StoneWindow","StonePortal","StoneCorner","StonePier","StoneNarrow","StoneCourse","StoneSpan"} do
  assert(art:WaitForChild(name,25),"missing "..name)
 end
 task.wait(1)
 cam.CameraType=Enum.CameraType.Scriptable
 for _,name in {"6 Willow","10 Willow","11 Juniper","15 Juniper","MOTH CAFE","FABLE BOOKS"} do
  local m=lots:WaitForChild(name,10)
  cam.CFrame=m.Masonry:GetAttribute("Origin")*CFrame.new(0,8,52)
  local layer=assert(m:WaitForChild("Stonework",18),name.." absent")
  local counts={}
  for _,p in layer:GetChildren() do
   assert(p:IsA("MeshPart") and p.Anchored and not p.CanTouch and not p.CanQuery and not p.CanCollide,"physics")
   assert(p.CollisionFidelity==Enum.CollisionFidelity.Box,tostring(p.CollisionFidelity))
   assert(p.RenderFidelity==Enum.RenderFidelity.Automatic,tostring(p.RenderFidelity))
   assert(p:FindFirstChildOfClass("SurfaceAppearance"),"finish")
   counts[p.Name]=(counts[p.Name] or 0)+1
  end
  assert(counts.StoneCorner==4 and counts.StoneWindow==8 and counts.StonePortal==2,"openings")
  table.insert(out,name.." "..#layer:GetChildren())
  cam.CFrame=CFrame.new(0,500,0)
  local untilTime=os.clock()+4
  repeat task.wait(.1) until not layer.Parent or os.clock()>untilTime
  assert(not m:FindFirstChild("Stonework") and m["Drip cap"].LocalTransparencyModifier==0,"restore")
 end
 local stair=workspace["Briar Glen"]:WaitForChild("Castle",15):WaitForChild("Spiral 1",15)
 local origin=stair.Masonry:GetAttribute("Origin")
 cam.CFrame=origin
 local layer=assert(stair:WaitForChild("Stonework",18),"missing spiral")
 local flights=0
 for _,mesh in layer:GetChildren() do
  assert(not mesh.CanQuery and not mesh.CanTouch and not mesh.CanCollide and mesh:FindFirstChildOfClass("SurfaceAppearance"),mesh.Name)
  if mesh.Name=="StoneFlight" then flights+=1 end
 end
 assert(flights==10,"incomplete stair")
 cam.CFrame=origin*CFrame.new(0,180,0)
 task.wait(1.1)
 assert(not layer.Parent,"stair did not unload")
 table.insert(out,"spiral loaded and cleared")
 cam.CFrame=CFrame.new(0,7,13)
 local token=Instance.new("Part")
 token.CFrame=CFrame.new(0,3.1,0)
 local rig
 for i=1,30 do
  token:SetAttribute("Mode","Watch")
  draw(token,1/20)
  rig=workspace["The Night Caller"]
  if rig:FindFirstChild("Hood") then break end
  token:SetAttribute("Mode","Quiet")
  draw(token,2)
  task.wait(.6)
 end
 local meshes,coats,eyes=0,0,0
 local eyeSum=Vector3.zero
 local scales={Biceps=Vector3.new(.324,.355,2.55),Forearm=Vector3.new(.234,.238,2.61),
  Thigh=Vector3.new(.395,.42,2.13),Calf=Vector3.new(.28,.275,1.88),Hock=Vector3.new(.164,.178,1.39)}
 for _,p in rig:GetChildren() do
  if p:IsA("MeshPart") then
   meshes+=1
   local ratio=p.Size/p.MeshSize
   assert((ratio-(scales[p.Name] or Vector3.one)).Magnitude<.001,p.Name.." scale "..tostring(ratio))
  end
  if p:FindFirstChildOfClass("SurfaceAppearance") then coats+=1 end
  if p.Name=="Pinpoint" then eyes+=1 eyeSum+=p.Position end
  assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery,"rig physics")
 end
 assert(meshes==24 and coats==20 and eyes==2,"detail missing "..meshes.."/"..coats)
 assert(rig.Cranium.Position.Y>8,"watch")
 -- Sample actual imported vertices in Play. At the front of the face the
 -- nasal pad should lead the skull, with the incisors just behind it.
 local head=CFrame.new(eyeSum/2)*rig.Cranium.CFrame.Rotation*CFrame.Angles(0,math.pi,0)
 assert(head.LookVector:Dot(token.CFrame.LookVector)>.9,"backwards skull")
 for name,goal in {Cranium=Vector3.new(0,-.56,-1.301),Socket=Vector3.new(0,-.48,-1.361),
  Teeth=Vector3.new(0,-.61,-1.28)} do
  local p=rig[name]
  local mesh=game:GetService("AssetService"):CreateEditableMeshAsync(p.MeshContent)
  local frame=head:ToObjectSpace(p.CFrame)
  local nose
  for _,id in mesh:GetVertices() do
   local v=frame*(mesh:GetPosition(id)*p.Size/p.MeshSize)
   if not nose or v.Z<nose.Z then nose=v end
  end
  mesh:Destroy()
  table.insert(out,string.format("%s %.2f/%.2f/%.2f",name,nose.X,nose.Y,nose.Z))
  assert((nose-goal).Magnitude<.09,name.." misplaced")
 end
 token:SetAttribute("Mode","Hunt")
 for i=1,60 do draw(token,1/60) end
 assert(rig.Cranium.Position.Y<4.2 and rig.Palm.Position.Y<2,"hunt")
 table.insert(out,"Caller 24 meshes / 20 surfaces")
end
local ok,err=pcall(check)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
print("E_DETAIL",test:ExecuteMultiplayerTestAsync(1,"e_detail"))
