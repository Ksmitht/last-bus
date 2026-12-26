-- Project the actual local Watch and Hunt joints and the baked 11 Juniper lot
-- into draw lists for the offline renderer. No Roblox assets are downloaded.
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local rb=require("@lune/roblox")
local place=rb.deserializePlace(fs.readFile(require("@lune/process").args[1] or "LastBus_A.rbxl"))
local art=place:GetService("ReplicatedStorage").ValleyArt
local V,C=rb.Vector3.new,rb.CFrame.new
local function item(name,frame,size,tone,mesh,finish,shape)
 return {name=name,frame={frame:GetComponents()},size={size.X,size.Y,size.Z},
  color=tone:ToHex(),mesh=mesh,finish=finish,shape=shape}
end
local data={}
local t=2.62
local origin=C(0,3.38,0)
-- Keep the gallery's original 16:9 still reproducible after the old intro is retired.
local u=(t-2.2)/3.25
local pan=u*u*(3-2*u)
local at=origin*C(22.25,-3.33,-2)*rb.CFrame.Angles(0,2.49,0)
local eye=origin*V(23.4-.8*pan,.12+.62*pan,-17+1.8*pan)
local aim=origin*V(19.7+1.65*pan,.01,-1.65)
local fov=math.deg(2*math.atan(.391))
data.camera={eye={eye.X,eye.Y,eye.Z},aim={aim.X,aim.Y,aim.Z},fov=fov}
local function caller()
 -- Use the same sculpt placements, bends and posture as the client.
 local source=fs.readFile("src/Effigy.luau")
 local function section(start,finish)
  return source:sub(assert(source:find(start,1,true)),assert(source:find(finish,1,true))-1)
 end
 local script=[[
 local art,record,V,C,A,at,t=...
 local sin,cos=math.sin,math.cos
 local parts,frames,limbs={},{},{}
 local trunk,neck,face={},{},{}
 local function group() return {} end
 local function piece(g,name,offset,w,h,d,color)
  local i=#parts+1
  parts[i]={Name=name,Size=V(w,h,d),Color=Color3.fromHex(color)}
  g[i]=offset
  return i
 end
 local function sculpt(g,name,key,finish,color,scale)
  scale=scale or V(1,1,1)
  local i=#parts+1
  parts[i]={Name=name,Size=art:GetAttribute("Size"..key)*scale,Color=Color3.fromHex(color or "ffffff"),key=key,finish=finish}
  g[i]=C(art:GetAttribute("Centre"..key)*scale)
 end
 ]]..section("local function pose(","local trunk,neck,face")..
  section(' sculpt(trunk,"Overcoat"',"\nend\nlocal function loadCaller")..
  "\n"..section("local function bend(","-- Plant one")..section("local function smooth(","local function newDancer")..[[
 for _,low in {0,1} do
  draw(C(),4.4,2.29,low,0,nil,nil,0,V(0,0,0),0)
  for i,p in parts do record(low,p,frames[i]) end
 end
 dance(at,t-2.2,trunk,neck,face,limbs,frames)
 for i,p in parts do record(2,p,frames[i]) end
 ]]
 local render=require("@lune/luau").load(script,{environment={Color3=rb.Color3,Enum=rb.Enum,CFrame=rb.CFrame,Vector3=rb.Vector3}})
 data.watch={}
 data.hunt={}
 data.dance={}
 render(art,function(low,p,frame)
  table.insert(low==0 and data.watch or low==1 and data.hunt or data.dance,item(p.Name,frame,p.Size,p.Color,p.key,p.finish,"Ball"))
 end,V,C,rb.CFrame.Angles,at,t)
end
caller()
local town=place:GetService("Workspace")["Briar Glen"]
local bus=town["Last Bus"]
local rolling=t-.85
for _,p in bus:GetChildren() do
 if p:IsA("BasePart") then
  local offset=bus.PrimaryPart.CFrame:ToObjectSpace(p.CFrame)
  local frame=origin*offset+V(-2*offset.X-2.12*rolling^2,.033*math.sin(rolling*7),0)
  local color=p.Name=="Light" and rb.Color3.fromHex(offset.X<0 and "ff3318" or "ffdfa0") or p.Color
  table.insert(data.dance,item(p.Name,frame,p.Size,color,nil,nil,p.Shape.Name))
 end
end
local m=town.Lots["11 Juniper"]
local kit=m.Masonry
local base=kit:GetAttribute("Origin")
data.house={}
for _,stamp in kit:GetChildren() do
 table.insert(data.house,item(stamp.Name,base:ToObjectSpace(stamp:GetAttribute("At")),stamp:GetAttribute("Size"),
  kit:GetAttribute("Tone"),stamp.Name,"Fieldstone"))
end
local skip={Shutter=true,["Drip cap"]=true,["Corner board"]=true,["Flaking paint"]=true,Runoff=true,["Damp course"]=true}
local function add(p)
 if not p:IsA("BasePart") or skip[p.Name] or p.Transparency>=1 then return end
 local frame=base:ToObjectSpace(p.CFrame)
 if p.Name=="Fuse guide" then frame+=V(0,0,.57*math.sign(frame.Z)) end
 local shape=p.ClassName=="Part" and p.Shape.Name or p.ClassName
 local finish=p.MaterialVariant:match("^Glen (.*)")
 table.insert(data.house,item(p.Name,frame,p.Size,p.Color,nil,finish,shape))
end
for _,p in m:GetDescendants() do add(p) end
for _,door in town.Doors:GetChildren() do
 if door.Name==m.Name then for _,p in door:GetChildren() do add(p) end end
end
for _,p in town.Windows:GetChildren() do if p.Name==m.Name then add(p) end end
local castle=town:FindFirstChild("Castle")
if castle then
 local gateFrame=castle:GetAttribute("Origin")
 local land=require("../src/shared/Land")
 data.heights={}
 for i=0,180 do
  for j=0,180 do
   local p=gateFrame*V((j-90)*2,0,(i-90)*2)
   table.insert(data.heights,land.height(p.X,p.Z)-gateFrame.Y-.53)
  end
 end
 data.castle={}
 local function capture(p)
  if p:IsA("Configuration") and p.Parent:HasTag("Masonry") then
   local frame=gateFrame:ToObjectSpace(p:GetAttribute("At"))*rb.CFrame.Angles(0,math.pi,0)
   table.insert(data.castle,item(p.Name,frame,p:GetAttribute("Size"),p.Parent:GetAttribute("Tone"),p.Name,"Fieldstone"))
  elseif p:IsA("BasePart") and p.Transparency<1 then
   local shape=p.ClassName=="Part" and p.Shape.Name or p.ClassName
   local row=item(p.Name,gateFrame:ToObjectSpace(p.CFrame),p.Size,p.Color,nil,nil,shape)
   row.glow=p.Material==rb.Enum.Material.Neon
   table.insert(data.castle,row)
  end
 end
 for _,p in castle:GetDescendants() do capture(p) end
 for _,door in town.Doors:GetChildren() do
  if door.Panel:GetAttribute("Room") then for _,p in door:GetChildren() do capture(p) end end
 end
 for _,p in town.Streets:GetChildren() do
  if p:IsA("BasePart") and p.CFrame.X>261 and p.CFrame.Z<81 then capture(p) end
 end
end
fs.writeFile("art/.cache/scene.js","const sceneData="..serde.encode("json",data)..";")
print("Render lists",#data.watch,#data.hunt,#data.house)
