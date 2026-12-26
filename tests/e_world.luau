-- Check the actual colliders (Humanoid.FloorMaterial), district lighting,
-- the local role/weather transition and the same rig a Keeper player sees.
local test=game:GetService("StudioTestService")
local town=workspace["Briar Glen"]
local mat=Enum.Material
local surfaces={
 Blacktop=mat.Asphalt,["Lay-by"]=mat.Asphalt,Sidewalk=mat.Concrete,Driveway=mat.Concrete,
 ["Front path"]=mat.Concrete,["Back path"]=mat.Concrete,Paving=mat.Concrete,
 Porch=mat.Concrete,Landing=mat.Concrete,Ramp=mat.Concrete,Bridge=mat.Metal,
 ["Cinder path"]=mat.Pebble,Stairs=mat.WoodPlanks,["Upper floor"]=mat.WoodPlanks,
}
local seen={}
local parts,lights,signs,floors,maxDistance=0,0,0,0,0
local tops={Top=true,Countertop=true,["Counter top"]=true,["Butcher block"]=true,["Case lid"]=true,Bench=true,Mail=true}
local supports={}
local expansion=town:FindFirstChild("Expansion")
local rooms=town:FindFirstChild("Field")
for _,o in town:GetDescendants() do
 -- The Lower Line, annex and hidden rooms have their own floors, checked by x_regions, x_lobby and p_routes.
 if (expansion and o:IsDescendantOf(expansion)) or (rooms and o:IsDescendantOf(rooms)) then continue end
 if o:IsA("BasePart") then
  parts+=1
  if tops[o.Name] then table.insert(supports,o) end
  local expected=surfaces[o.Name]
  if expected then
   assert(o.CanCollide and o.CanQuery and o.Material==expected,o:GetFullName())
   seen[o.Name]=true
  elseif o.Name=="Floor" then
   assert(o.CanCollide and (o.Material==mat.WoodPlanks or o.Material==mat.Slate),o:GetFullName())
   floors+=1
  elseif o.Name=="Fuse guide" then
   assert(o.Lettering.LightInfluence<.15,"unreadable guide")
   signs+=1
  end
 elseif o:IsA("Light") then lights+=1 end
end
for name in surfaces do assert(seen[name],"missing "..name) end
for group,offset in {Keys=.1,KeySpots=.1,Walkies=.75,Batteries=.75} do
 for _,item in town[group]:GetChildren() do
  local found=false
  for _,o in supports do
   local pos=o.CFrame:PointToObjectSpace(item.Position)
   if math.abs(pos.X)<=o.Size.X*.5 and math.abs(pos.Z)<=o.Size.Z*.5 and math.abs(pos.Y-o.Size.Y*.5-offset)<.02 then
    found=true
    break
   end
  end
  assert(found,"floating "..item.Name)
 end
end
assert(floors==19 and signs==36,"entrances or floors "..floors.."/"..signs)
for _,o in town.Keys:GetChildren() do
 assert(o.Beacon.Glow.Range>=9 and o.Beacon.Glow.Color.R>o.Beacon.Glow.Color.B,"key light")
end
for _,o in town.Cabinets:GetChildren() do
 assert(o.Beacon.Glow.Range>=12 and o.Tag.Lettering.Type.Text=="FUSES","cabinet")
 local relay=town.Relays[({"Market","Juniper","Willow"})[o:GetAttribute("Circuit")]]
 maxDistance=math.max(maxDistance,(o.Position-relay.Position).Magnitude)
end
for _,name in {"Market star","Aerial","Cistern"} do assert(town.Masts:FindFirstChild(name),name) end
assert((town.Relays.Juniper.Position-town.Relays.Willow.Position).Magnitude>120,"bunched relays")
assert(parts<14000 and lights<190,"town budget "..parts.."/"..lights)
print("E_MAP",parts,lights,signs,"signs",math.ceil(maxDistance),"max cabinet span")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="Graphics" end
end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="SightReport"
local server=Instance.new("Script")
server.Source=[=[
local test=game:GetService("StudioTestService")
local terrain
task.delay(90,function() test:EndTest("timeout") end)
game.ReplicatedStorage.SightReport.OnServerEvent:Connect(function(_,line)
 if not terrain or not terrain:find("grass") then test:EndTest("ground check failed: "..tostring(terrain))
 else test:EndTest(terrain.." | "..line) end
end)
repeat task.wait() until workspace:GetAttribute("TerrainReady")
local land=require(game.ReplicatedStorage.Land)
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Include
params.FilterDescendantsInstances={workspace.Terrain}
params.IgnoreWater=true
local dry,mud=0,0
for _,z in land.rows do
 for u=-206,206,4 do
  local p=land.point(u,z)
  local hit=workspace:Raycast(p+Vector3.yAxis*12,-Vector3.yAxis*45,params)
  if hit and hit.Material==Enum.Material.Grass then dry+=1
  elseif hit and hit.Material==Enum.Material.Mud then mud+=1
  else terrain="wrong lawn material" return end
 end
end
terrain=dry>20 and mud>3 and ("grass "..dry.." mud "..mud) or "no ground"
]=]
server.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Source=[=[
local storage=game.ReplicatedStorage
local me=game.Players.LocalPlayer
local night=storage:WaitForChild("Night")
local report=storage:WaitForChild("SightReport")
local lighting=game.Lighting
local out={}
local function check()
 local film=me:WaitForChild("PlayerGui"):WaitForChild("Film",15)
 local grade=lighting:WaitForChild("Night exposure",15)
 assert(film and grade,"missing Graphics")
 local ambient,sky,fog=lighting.Ambient,lighting.OutdoorAmbient,lighting.FogColor
 -- Hold the rig in the near field. A spawn camera follows the default
 -- character back into town and activates Effigy's distant-frame cap.
 workspace.CurrentCamera.CameraType=Enum.CameraType.Scriptable
 workspace.CurrentCamera.CFrame=CFrame.new(0,6,14)
 night:SetAttribute("Phase","Night")
 night:SetAttribute("Mode","Hunter")
 me:SetAttribute("Role","Survivor")
 task.wait(.4)
 assert(lighting.FogEnd<150 and grade.TintColor==Color3.new(1,1,1),"survivor")
 local normal=lighting.ExposureCompensation
 me:SetAttribute("Role","Keeper")
 night:SetAttribute("Mode","Classic")
 task.wait(.25)
 assert(lighting.Ambient==ambient and lighting.ExposureCompensation==normal,"Classic override")
 night:SetAttribute("Mode","Hunter")
 task.wait(.3)
 assert(lighting.FogEnd>270 and lighting.FogStart>50 and lighting.Ambient.B>ambient.B,"fog")
 assert(grade.TintColor.B>grade.TintColor.R and grade.Saturation>0 and grade.Contrast<0,"cold grade")
 assert(film.Falloff.ImageTransparency>.84 and lighting.ExposureCompensation>normal,"exposure")
 table.insert(out,"Keeper sight")
 local draw=require(storage:WaitForChild("Effigy"))
 local score=require(storage:WaitForChild("Score"))
 local strikes,grabs=0,0
 score.lunge=function() strikes+=1 end
 score.grab=function() grabs+=1 end
 local token=Instance.new("Part")
 token.Anchored=true
 token.CFrame=CFrame.new(0,3.1,0)
 token:SetAttribute("Mode","Watch")
 for _=1,90 do draw(token,1/60) end
 local model=workspace["The Night Caller"]
 local palm=model.Palm
 local home=palm.Position
 local function act(name,age)
  token:SetAttribute("ActTarget",Vector3.new(0,3,-4.5))
  token:SetAttribute("ActAt",workspace:GetServerTimeNow()-age)
  token:SetAttribute("Act",name)
  -- Even if PlayerModule replaces the camera on spawn, each sample must
  -- include a full distant update interval. Repeat to check cue deduplication.
  draw(token,1/20)
  draw(token,1/20)
 end
 act("Lunge",.17)
 assert(palm.Position.Z<home.Z-3.5,"no reach")
 local reach=palm.Position
 act("Lunge",.34)
 assert(math.abs(palm.Position.X)>math.abs(reach.X)+1,("miss %.2f to %.2f"):format(reach.X,palm.Position.X))
 act("",0)
 assert((palm.Position-home).Magnitude<.35,"strike reset")
 act("Grab",.32)
 local spread=math.abs(palm.Position.X)
 act("Grab",.64)
 assert(math.abs(palm.Position.X)<spread and palm.Position.Z< -3,"grip")
 act("Drag",.55)
 local skull=model.Cranium.Position.Y
 local toe=model.Toe.Position.Y
 token.CFrame+=Vector3.zAxis*2.1
 for _=1,12 do draw(token,1/20) end
 assert(skull<7 and math.abs(toe-model.Toe.Position.Y)>.03,"backward steps")
 act("",0)
 assert(model.Cranium.Position.Y>8 and math.abs(palm.Position.Z-home.Z-2.1)<.4,"reset")
 assert(strikes==2 and grabs==1,"repeated cues")
 table.insert(out,"reach, miss, seize, haul, reset")
 local rain=Color3.fromRGB(14,26,45)
 lighting.OutdoorAmbient=rain
 task.wait(.22)
 assert(lighting.OutdoorAmbient~=rain,"lost override")
 me:SetAttribute("Role","Survivor")
 task.wait(.25)
 assert(lighting.Ambient==ambient and lighting.OutdoorAmbient==rain and lighting.FogColor==fog,"weather restore")
 assert(lighting.FogEnd<150 and grade.Saturation==0,"role restore")
 me:SetAttribute("Role","Keeper")
 task.wait(.2)
 night:SetAttribute("Phase","Lobby")
 task.wait(.28)
 assert(lighting:FindFirstChild("Valley mist") and lighting.Ambient==ambient and lighting.OutdoorAmbient~=sky,"lobby")
 assert(lighting.ExposureCompensation==normal and film.Falloff.ImageTransparency<.8,"film restore")
 table.insert(out,"weather, role and lobby restored")
end
local ok,err=pcall(check)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
print("E_WORLD",test:ExecuteMultiplayerTestAsync(1,"e_world"))
