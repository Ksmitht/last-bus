-- Build once on the server. Tile the field to bound peak memory and yield
-- between strips. Liquid shares partially occupied bed cells at Y=-4..0.
local Land=require(game.ReplicatedStorage:WaitForChild("Land"))
local terrain=workspace.Terrain
local started=os.clock()
local M=Enum.Material
terrain.WaterColor=Color3.fromRGB(25,46,47)
terrain.WaterWaveSize=.085
terrain.WaterWaveSpeed=3
terrain.WaterReflectance=.94
terrain.WaterTransparency=.47
for material,rgb in {
 [M.Grass]={75,85,59},[M.LeafyGrass]={53,69,48},[M.Ground]={88,73,59},
 [M.Mud]={68,55,47},[M.Rock]={78,80,77},[M.Sandstone]={95,89,74}
} do terrain:SetMaterialColor(material,Color3.fromRGB(table.unpack(rgb))) end
local storage=game:GetService("ReplicatedStorage")
local art=storage:WaitForChild("ValleyArt")
local ids=require(storage:WaitForChild("AssetIds"))
if game:GetService("MaterialService"):FindFirstChild("Glen Mud") then
 game:GetService("MaterialService"):SetBaseMaterialOverride(M.Mud,"Glen Mud")
end
-- Optional imports never hold up terrain. Only extract geometry, never
-- parent a downloaded model or any of its descendants to the DataModel.
local function resolveMesh(name)
 -- Only request explicit numeric entries from the generated manifest. A
 -- missing or malformed key must never turn into a content request.
 local function asset(t)
  local uri=type(t)=="table" and rawget(t,name)
  if type(uri)=="string" and uri:match("^rbxassetid://[1-9]%d+$") then return uri end
  return nil
 end
 local source=asset(ids)
 local stone=name:sub(1,5)=="Stone"
 local function create(content)
  return game:GetService("AssetService"):CreateMeshPartAsync(content,{
   CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=Enum.RenderFidelity.Automatic,
  })
 end
 local mesh
 if source then
  local ok,part=pcall(function()
   return create(Content.fromUri(source))
  end)
  if ok then mesh=part end
 end
 -- The owner may be allowed to insert the container even when delivery
 -- of the individual mesh is unavailable to the current experience.
 if not mesh then
  local modelId=asset(rawget(ids,"_model"))
  if not modelId then return end
  local model=game:GetService("InsertService"):LoadAsset(tonumber(modelId:match("%d+")))
  local original=model:FindFirstChildWhichIsA("MeshPart",true)
  if original and stone then
   local ok,part=pcall(create,original.MeshContent)
   if ok then mesh=part end
  elseif original then
   mesh=Instance.new("MeshPart")
   mesh:ApplyMesh(original)
   mesh.TextureID=""
  end
  model:Destroy()
 end
 if not mesh then return end
 mesh.Name=name
 mesh.Anchored=true
 mesh.CanCollide=false
 mesh.CanTouch=false
 mesh.CanQuery=false
 mesh.Parent=art
end
for _,name in {"Gaunt","Deltoid","Radius","Throat","Canid","Umber","Dentition","Digits","Onyx","Paw","Cowl","Mantle","Hackles",
 "Spruce1","Spruce2","GlenCottage","GlenGable","Foursquare","Mercantile",
 "StonePier","StoneNarrow","StoneSpan","StoneCourse","StoneWindow","StonePortal","StoneCorner",
 "StoneKeep","StoneFlags","StoneCrown","StoneArch","StoneFlight"} do
 task.spawn(function()
  local ok=pcall(resolveMesh,name)
  art:SetAttribute(name,ok and art:FindFirstChild(name)~=nil)
  if not ok then warn("Valley art unavailable: "..name) end
 end)
end
local clouds=Instance.new("Clouds")
clouds.Cover=.52
clouds.Density=.34
clouds.Color=Color3.fromRGB(165,183,203)
clouds.Parent=terrain

-- Bed the roads in the hillside without vegetation poking through paving.
local cuts,shoulder={},{}
for _,folder in {workspace["Briar Glen"].Streets} do
 for _,part in folder:GetChildren() do
  if part.Name~="Blacktop" and part.Name~="Lay-by" then continue end
  local frame,size=part.CFrame,part.Size*.5
  local centre=part.Position
  local radius=math.ceil(size.Magnitude/4)+3
  for i=math.floor(centre.X/4)-radius,math.floor(centre.X/4)+radius do
   local row=cuts[i] or {}
   shoulder[i]=shoulder[i] or {}
   cuts[i]=row
   for j=math.floor(centre.Z/4)-radius,math.floor(centre.Z/4)+radius do
    local offset=frame:PointToObjectSpace(Vector3.new(i*4+2,centre.Y,j*4+2))
    local d=math.max(0,math.abs(offset.X)-size.X,math.abs(offset.Z)-size.Z)
    if d<9 then
     local y=centre.Y+(size.Y-offset.Y)/frame.UpVector.Y-.61
     row[j]=math.min(row[j] or 1e4,y+d*.34)
     shoulder[i][j]=math.max(shoulder[i][j] or -1e4,y-d*.34)
    end
   end
  end
 end
end

local span=Land.extent
local tile=32
local count=0
local function column(x,z)
 local h=Land.height(x,z)
 local d=Land.distance(x,z)
 local detail=math.noise(x/27,z/24,13)+.32*math.noise(x/10,z/9,24)
 local wilderness=math.clamp((h-12)/26,0,1)
 h+=wilderness*detail*13*(1-Land.terrace(x,z))
 if d>0 then h-=math.min(.38,d*.065) end
 local cut=cuts[(x-2)/4]
 if cut and d>9 then
  h=math.min(math.max(h,shoulder[(x-2)/4][(z-2)/4] or h),cut[(z-2)/4] or 1e4)
 end
 local mat=if d<5 then M.Mud
  elseif h>34 and detail>-.09 then M.Rock
  elseif detail<-.27 then M.Mud else M.Grass
 -- Mesh extraction centres a partially occupied cell two studs above
 -- its lower plane. Compensate before quantising.
 return h-2,mat
end
for sx=-span,span-1,tile*4 do
 for sz=-span,span-1,tile*4 do
  local heights,top={},4
  for i=1,tile do
   heights[i]={}
   for k=1,tile do
    local h,m=column(sx+i*4-2,sz+k*4-2)
    top=math.max(top,math.ceil(h/4))
    heights[i][k]={h,m}
   end
  end
  local ny=top+3
  local solid,occ,liquid={},{},{}
  for i=1,tile do
   local a,b,c={},{},{}
   solid[i],occ[i],liquid[i]=a,b,c
   for j=1,ny do
    local m,o,w=table.create(tile),table.create(tile),table.create(tile)
    a[j],b[j],c[j]=m,o,w
    local y=(j-4)*4
    for k=1,tile do
     local s=heights[i][k]
     local f=math.clamp((s[1]-y)*.25,0,1)
     m[k]=if f==0 then M.Air elseif y<s[1]-8 then M.Rock else s[2]
     o[k]=f
     w[k]=if y<0 and f<1 then 1 else 0
    end
   end
  end
  local region=Region3.new(Vector3.new(sx,-12,sz),Vector3.new(sx+tile*4,top*4,sz+tile*4))
  terrain:WriteVoxelChannels(region,4,{SolidMaterial=solid,SolidOccupancy=occ,LiquidOccupancy=liquid})
  count+=tile*tile*ny
 end
 task.wait()
end
-- Smooth voxel interpolation shifts the shoulder of a cut by as much as a
-- cell. Seat the helper points on the actual surface used for AI movement.
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={workspace.Terrain,workspace["Briar Glen"].Streets}
rays.IgnoreWater=true
rays.RespectCanCollide=true
for _,node in workspace["Briar Glen"].Nav:GetChildren() do
 local hit=workspace:Raycast(node.Position+Vector3.new(0,1,0),Vector3.new(0,-11,0),rays)
 if hit then node.Position=hit.Position+Vector3.new(0,3.1,0) end
end
workspace:SetAttribute("TerrainVoxels",count)
workspace:SetAttribute("TerrainSeconds",os.clock()-started)
workspace:SetAttribute("TerrainReady",true)
