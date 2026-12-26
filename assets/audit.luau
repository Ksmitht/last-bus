-- Offline geometry + PBR budget. Run with the built place as the argument.
local fs=require("@lune/fs")
local rb=require("@lune/roblox")
local serde=require("@lune/serde")
local assets=serde.decode("json",fs.readFile("assets/manifest.json"))
local game=rb.deserializePlace(fs.readFile(require("@lune/process").args[1] or "LastBus_C.rbxl"))
local ids=require("../src/shared/AssetIds")
local tris={}
local bytes,images,files=0,0,0
for _,a in assets do
 local content=fs.readFile(a.file)
 assert(#content<20*1024*1024,a.file)
 bytes+=#content
 if a.type=="Mesh" then
  local magic,version,total,size=string.unpack("<c4I4I4I4",content)
  assert(magic=="glTF" and version==2 and total==#content,a.file)
  local gltf=serde.decode("json",content:sub(21,20+size))
  local p=gltf.meshes[1].primitives[1]
  local index=gltf.accessors[p.indices+1]
  local pos=gltf.accessors[p.attributes.POSITION+1]
  local vertices=pos.count
  assert(vertices==gltf.accessors[p.attributes.NORMAL+1].count and vertices==gltf.accessors[p.attributes.TEXCOORD_0+1].count,a.name)
  assert(index.count%3==0 and index.componentType==5123 and index.count/3<10000,a.name)
  local offset=gltf.bufferViews[index.bufferView+1].byteOffset+29+size
  for i=0,index.count-1 do
   assert(string.unpack("<I2",content,offset+2*i)<vertices,a.name.." index")
  end
  tris[a.name]=index.count/3
  files+=1
 elseif a.type=="Image" then
  assert(content:sub(1,8)=="\137PNG\r\n\26\n",a.name)
  images+=1
 end
end
local counts={parts=0,meshParts=0,lights=0,shadowLights=0,materials=0,base=0}
local stamps={}
local stoneInstances=0
local keep,modulesTotal=0,0
for _,o in game:GetService("Workspace"):GetDescendants() do
 if o.Name=="Masonry" and o:IsA("Folder") then
  local count=0
  local modules=o:GetChildren()
  for _,module in modules do count+=assert(tris[module.Name]) end
  if o:FindFirstAncestor("Castle") then
   keep+=count
   modulesTotal+=#modules
   continue
  end
  stoneInstances+=2+3*#modules
  print(o.Parent.Name,#modules,"sections",count,"stone triangles")
  assert(count<60000,o.Parent.Name)
 elseif o:IsA("BasePart") then
  counts.parts+=1
  if o:IsA("MeshPart") then counts.meshParts+=1 end
  -- Approximate native primitive cost. Actual tessellation varies by engine LOD.
  counts.base+=if o.ClassName=="Part" and o.Shape==rb.Enum.PartType.Ball then 224
   elseif o.ClassName=="Part" and o.Shape==rb.Enum.PartType.Cylinder then 60 else 12
 elseif o:IsA("Light") then
  counts.lights+=1
  if o.Shadows then counts.shadowLights+=1 end
 elseif o:IsA("Model") and o:GetAttribute("Fit") then
  assert(tris[o.Name],o.Name)
  table.insert(stamps,o)
 end
end
for _,v in game:GetService("MaterialService"):GetChildren() do
 if v:IsA("MaterialVariant") then
  local key=v.Name:sub(6)
  assert(v.ColorMap==ids[key.."Color"] and v.MetalnessMap==ids.Dielectric,key)
  assert(v.NormalMap==ids[key.."Normal"] and v.RoughnessMap==ids[key.."Roughness"],key)
  counts.materials+=1
 end
end
local finishes=game:GetService("ReplicatedStorage").ValleyArt.Finishes
for _,surface in finishes:GetChildren() do
 local key=surface.Name
 assert(surface.ColorMap==ids[key.."Color"] and surface.MetalnessMap==ids.Dielectric,key)
 assert(surface.NormalMap==ids[key.."Normal"] and surface.RoughnessMap==ids[key.."Roughness"],key)
end
local peak,instances=0,0
print("Stone instances including stamps and surfaces",stoneInstances)
assert(stoneInstances<1500)
print("Castle",modulesTotal,"mesh parts",keep,"triangles")
assert(keep<400000)
for _,m in stamps do
 local sum,n=0,0
 local eye=m:GetAttribute("Fit").Position
 for _,b in stamps do
  local range=if b.Name:find("^Spruce") then 159 else 220
  if (b:GetAttribute("Fit").Position-eye).Magnitude<=range then
   sum+=tris[b.Name] n+=1
  end
 end
 peak=math.max(peak,sum) instances=math.max(instances,n)
end
local rig=tris.Gaunt+tris.Mantle+tris.Throat+tris.Hackles+tris.Canid+tris.Umber+tris.Dentition+tris.Cowl
 +4*tris.Deltoid+6*tris.Radius+2*(tris.Digits+tris.Onyx+tris.Paw)
assert(rig<60000)
print("Art",images,"images",files,"GLBs",bytes,"bytes",#stamps,"groups")
print("Full map (native primitive estimate, excluding voxels)",serde.encode("json",counts))
print("Optional detail at densest sampled group centre (before culling)",instances,"mesh parts",peak,"triangles")
print("Optional rig",24,"mesh parts",rig,"triangles")
