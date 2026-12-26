-- Test the baked world with its normal terrain and no round scripts.
local test=game:GetService("StudioTestService")
local town=workspace["Briar Glen"]
local castle=town.Castle
local slots=castle.Slots
local doors,rooms,levels,patrols={},{},{0,0,0},{}
local parts,sections,lights=0,0,0
for _,o in castle:GetDescendants() do
 if o:IsA("BasePart") then parts+=1 end
 if o:IsA("Light") then lights+=1 end
 if o.Name=="Drum" or o.Name=="Newel" then assert(o.CanCollide and o.Shape==Enum.PartType.Cylinder) end
 if o:IsA("Configuration") and o.Parent:HasTag("Masonry") then
  assert(o:GetAttribute("At") and o:GetAttribute("Size") and require(game.ReplicatedStorage.AssetIds)[o.Name],o.Name)
  sections+=1
 end
end
local triangles=castle:GetAttribute("Triangles")
assert(sections==castle:GetAttribute("Sections") and triangles>0 and triangles<400000)
print("CASTLE",#castle:GetDescendants(),"instances",parts,"parts",lights,"lights",sections,"meshes",triangles,"triangles")
local keys,inside=0,0
local function contains(box,p)
 local q=box.CFrame:PointToObjectSpace(p)
 return math.abs(q.X)<=box.Size.X/2 and math.abs(q.Y)<=box.Size.Y/2 and math.abs(q.Z)<=box.Size.Z/2
end
for _,p in slots:GetChildren() do
 assert(p:IsA("BasePart") and p.Anchored and not p.CanQuery and not p.CanTouch and not p.CanCollide and p.Transparency==1,p.Name)
 local room,level=p:GetAttribute("Room"),p:GetAttribute("Floor")
 if p.Name=="RoomVolume" then
  assert(room and not rooms[room])
  rooms[room]=p
 elseif p.Name=="Inside" then
  assert(not contains(p,town.Marks.CastleGate.Position))
  inside+=1
 else
  assert((p.Size-Vector3.new(.4,.4,.4)).Magnitude<.001,p.Name.." "..tostring(p.Size))
  if p.Name=="RoomDoor" or p.Name=="KeyDoor" then
   assert(room and not doors[room])
   doors[room]=p
   levels[level]+=1
   if p.Name=="KeyDoor" then
    keys+=1
    assert(level==3 and room=="Key Room")
   end
  elseif p.Name=="Patrol" then
   assert(levels[level])
   table.insert(patrols,p)
  else assert(p.Name=="BusKey" or p.Name=="Gate",p.Name) end
 end
end
assert(keys==1 and inside>0 and #patrols>=12 and #patrols<=30)
for _,n in levels do assert(n>=4) end
for name,p in doors do
 local volume=assert(rooms[name],name)
 assert(contains(volume,p.CFrame*Vector3.new(0,3,-5)) and not contains(volume,p.CFrame*Vector3.new(0,3,3)),name)
end
for name in rooms do assert(doors[name],name) end
assert(contains(rooms["Key Room"],slots.BusKey.Position))
local gate=slots.Gate
assert(gate:GetAttribute("Height")>=9.4 and gate:GetAttribute("Width")>=6.6)
assert(gate.CFrame.LookVector:Dot((gate.Position-town.Marks.CastleGate.Position).Unit)>.8)
assert(castle.Portcullis.PrimaryPart.CanCollide)
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=false end
end
local server=Instance.new("Script")
server.Source=[=[
local test=game:GetService("StudioTestService")
task.delay(80,function() test:EndTest("timeout") end)
local ok,result=pcall(function()
 local town=workspace["Briar Glen"]
 local castle=town.Castle
 local slots=castle.Slots
 local gate=slots.Gate
 local up=Vector3.yAxis
 local port=castle.Portcullis
 port:PivotTo(port:GetPivot()+up*(gate:GetAttribute("Height")+1))
 local params=OverlapParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 params.FilterDescendantsInstances={castle}
 params.RespectCanCollide=true
 local function clear(frame,size)
  for _,p in workspace:GetPartBoundsInBox(frame,size,params) do
   if p.Name=="Curtain" or p:IsDescendantOf(port) then error("obstruction "..p:GetFullName()) end
  end
 end
 clear(gate.CFrame*CFrame.new(0,5,0),Vector3.new(11.8,9.8,5.5))
 for _,p in slots:GetChildren() do
  if p.Name=="RoomDoor" or p.Name=="KeyDoor" then
   clear(p.CFrame*CFrame.new(0,4.8,2.6),Vector3.new(6.6,9.4,6.8))
  end
 end
 -- The player opens the door. Check access through the whole opening.
 for _,m in town.Doors:GetChildren() do
  if m:FindFirstChild("Panel") and m.Panel:GetAttribute("Room") then
   m.Panel.CanCollide=false
   m:PivotTo(m.Panel.CFrame*CFrame.new(-3,0,0)*CFrame.Angles(0,-math.pi/2,0)*CFrame.new(3,0,0))
  end
 end
 repeat task.wait(.25) until workspace:GetAttribute("TerrainReady")
 task.wait(2)
 local start=town.Marks.CastleGate.Position
 local reached,patrols,failed,climb=0,0,{},0
 local keyPath
 local function path(a,b,name)
  local p=game:GetService("PathfindingService"):CreatePath({AgentRadius=1.7,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5})
  p:ComputeAsync(a,b)
  if p.Status~=Enum.PathStatus.Success then table.insert(failed,name) return end
  local points=p:GetWaypoints()
  for _,w in points do assert(w.Action~=Enum.PathWaypointAction.Jump) end
  return points
 end
 local road=path(town.Marks.BusStop.Position,start,"road")
 local length=0
 for i,w in road or {} do
  if i>1 then length+=(w.Position-road[i-1].Position).Magnitude end
 end
 for _,p in slots:GetChildren() do
  local name=p:GetAttribute("Room")
  if p.Name=="RoomDoor" or p.Name=="KeyDoor" then
   local points=path(start,p.Position+up*2+p.CFrame.LookVector*4,name)
   if points then
    reached+=1
    if p.Name=="KeyDoor" then
     keyPath=points
     climb=#points
     assert(points[climb].Position.Y-points[1].Position.Y>30)
     path(p.Position+up*2+p.CFrame.LookVector*4,start,"descent")
    end
   end
  elseif p.Name=="Patrol" then
   if path(start,p.Position+up*2,"patrol "..(name or tostring(p.Position))) then patrols+=1 end
  end
 end
 -- Replay the computed route with a server-owned copy of the test avatar.
 -- This also catches ramp seams that the navigation voxel grid smooths over.
 if keyPath then
  local player=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
  local character=player.Character or player.CharacterAdded:Wait()
  character.Archivable=true
  local walker=character:Clone()
  for _,o in walker:GetDescendants() do if o:IsA("LuaSourceContainer") then o:Destroy() end end
  local humanoid,root=walker.Humanoid,walker.HumanoidRootPart
  humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false)
  humanoid.WalkSpeed=14
  walker:PivotTo(CFrame.new(start+up))
  walker.Parent=workspace
  root:SetNetworkOwner(nil)
  for i,w in keyPath do
   humanoid:MoveTo(w.Position)
   local deadline=os.clock()+2
   repeat task.wait(.04) until ((root.Position-w.Position)*Vector3.new(1,0,1)).Magnitude<1.4 or os.clock()>deadline
   assert(os.clock()<=deadline,"stuck at "..i.." from "..tostring(root.Position).." to "..tostring(w.Position))
  end
  assert(root.Position.Y>start.Y+30,"did not ascend")
  walker:Destroy()
 end
 local headroom=100
 for _,p in castle:GetDescendants() do
  if p.Name=="Spiral ramp" then
   for _,z in {-4,0,4} do
    local hit=workspace:Raycast(p.CFrame*Vector3.new(0,.7,z),up*22)
    if hit then headroom=math.min(headroom,hit.Distance) end
   end
  end
 end
 return string.format("%d doors %d patrols %d key waypoints %.1f headroom %.1f to bus >> %s",reached,patrols,climb,headroom,length,
  #failed==0 and headroom>=8 and "OK" or "FAILED "..table.concat(failed,", "))
end)
test:EndTest(tostring(result))
]=]
server.Parent=game.ServerScriptService
print("E_CASTLE",test:ExecuteMultiplayerTestAsync(1,"e_castle"))
