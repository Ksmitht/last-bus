local rb=require("@lune/roblox")
local fs=require("@lune/fs")
local I,V,C,R,E=rb.Instance,rb.Vector3.new,rb.CFrame,rb.Color3.fromRGB,rb.Enum
local function make(kind,parent,name,props)
 local o=I.new(kind)
 o.Name=name
 for k,v in pairs(props or {}) do o[k]=v end
 o.Parent=parent
 return o
end
local game=I.new("DataModel")
local world=game:GetService("Workspace")
world.StreamingEnabled=true
world.StreamingMinRadius=96
world.StreamingTargetRadius=320
world.StreamingIntegrityMode=E.StreamingIntegrityMode.PauseOutsideLoadedArea
local voice=game:GetService("VoiceChatService")
voice.UseAudioApi=E.AudioApiRollout.Enabled
voice.EnableDefaultVoice=false
world.Gravity=196.2
local rep=game:GetService("ReplicatedStorage")
local player=game:GetService("StarterPlayer")
local scripts=make("StarterPlayerScripts",player,"StarterPlayerScripts")
player.CameraMode=E.CameraMode.LockFirstPerson
player.CharacterWalkSpeed=15
player.EnableMouseLockOption=false
local lighting=game:GetService("Lighting")
lighting.TimeOfDay="02:42:00"
lighting.Technology=E.Technology.Future
lighting.LightingStyle=E.LightingStyle.Realistic
lighting.PrioritizeLightingQuality=true
lighting.Brightness=1.23
lighting.ShadowSoftness=.37
world.GlobalWind=V(5.3,0,1.2)
lighting.ColorShift_Top=R(26,36,51)
lighting.GlobalShadows=true
lighting.Ambient=R(10,11,15)
lighting.OutdoorAmbient=R(22,30,41)
lighting.ExposureCompensation=-.42
lighting.EnvironmentDiffuseScale=.28
lighting.EnvironmentSpecularScale=1
lighting.FogColor=R(36,48,57)
lighting.FogStart=7
lighting.FogEnd=92
lighting.GeographicLatitude=38
make("Atmosphere",lighting,"Valley mist",{Density=.52,Offset=.17,Color=R(124,146,159),Decay=R(45,56,69),Haze=3.6,Glare=0})
make("BloomEffect",lighting,"Lamp halos",{Intensity=.23,Size=32,Threshold=1.14})
make("ColorCorrectionEffect",lighting,"Midnight film",{Contrast=.076,Saturation=-.28,TintColor=R(226,242,246)})
make("DepthOfFieldEffect",lighting,"Night focus",{FocusDistance=22,InFocusRadius=24,FarIntensity=.14,NearIntensity=.035})
make("Sky",lighting,"October sky",{StarCount=105,MoonAngularSize=11})
local cam=make("Camera",world,"Camera",{CFrame=C.lookAt(V(-30,13,5),V(-64,10,-73)),Focus=C.new(-64,10,-73),FieldOfView=72})
world.CurrentCamera=cam
local town=make("Model",world,"Briar Glen")
local function folder(parent,n) return make("Folder",parent,n) end
-- These compact registries also supply HUD and walkie pings from across town.
local function persistent(name)
 return make("Model",town,name,{ModelStreamingMode=E.ModelStreamingMode.Persistent})
end
local streets=folder(town,"Streets")
local lots=folder(town,"Lots")
local doors=folder(town,"Doors")
local glass=folder(town,"Windows")
local boxes=persistent("Cabinets")
local relays=persistent("Relays")
local lights=folder(town,"Grid")
local woods=folder(town,"Woodland")
local hidesF=persistent("Hides")
local batteriesF=persistent("Batteries")
local keysF=persistent("Keys")
local keySpotsF=folder(town,"KeySpots")
local walkiesF=persistent("Walkies")
local bus=persistent("Last Bus")
local opening=require("./assets/opening")(rep,persistent("Searchables"),make)
local details,field=persistent("Details"),persistent("Field")
local function hex(code) return R(tonumber(code:sub(1,2),16),tonumber(code:sub(3,4),16),tonumber(code:sub(5,6),16)) end
local ink,steel,ivory,wood,oak,amber,mint,red="222733","515965","e9dbba","734c38","aa7850","ffb258","7fffe1","bd4639"
local ids=require("./src/shared/AssetIds")
local materials=game:GetService("MaterialService")
local prototypes=folder(rep,"ValleyArt")
-- Roblox centres imported parts. Preserve each sculpt's authored pivot in
-- joint space and its size in studs, independently of the import units.
for _,key in {"Gaunt","Deltoid","Radius","Throat","Canid","Umber","Dentition","Digits","Onyx","Paw","Cowl","Mantle","Hackles"} do
 local bytes=fs.readFile("assets/models/"..key..".glb")
 local length=string.unpack("<I4",bytes,13)
 local bounds=require("@lune/serde").decode("json",bytes:sub(21,20+length)).accessors[1]
 local lo,hi=V(table.unpack(bounds.min)),V(table.unpack(bounds.max))
 prototypes:SetAttribute("Centre"..key,(hi+lo)*.5)
 prototypes:SetAttribute("Size"..key,hi-lo)
end
local variants={}
local function maps(key)
 if ids[key.."Color"] and ids[key.."Normal"] and ids[key.."Roughness"] and ids.Dielectric then
  return {ColorMap=ids[key.."Color"],NormalMap=ids[key.."Normal"],RoughnessMap=ids[key.."Roughness"],MetalnessMap=ids.Dielectric}
 end
 return nil
end
-- Mesh-only finishes do not need a second texture pack for tiled Parts.
local finishes=folder(prototypes,"Finishes")
for _,name in {"Fieldstone","Dermis","Pelt"} do
 local data=maps(name)
 if data then make("SurfaceAppearance",finishes,name,data) end
end
for name,info in {
 Asphalt={"Asphalt",13},Brick={"Brick",11},Concrete={"Concrete",15},Bark={"Wood",8},
 Siding={"WoodPlanks",11},Shingle={"Slate",9},Mud={"Mud",14},Hide={"SmoothPlastic",2.8},
} do
 local data=maps(name)
 if data then
  local variant="Glen "..name
  if name=="Hide" then make("SurfaceAppearance",prototypes,name,data) end
  data.BaseMaterial=E.Material[info[1]]
  data.StudsPerTile=info[2]
  make("MaterialVariant",materials,variant,data)
  variants[name]=variant
 end
end
local base=C.new()
local function part(parent,n,x,y,z,w,h,d,color,material,rot,decor,shape)
 local p=make(shape=="Wedge" and "WedgePart" or shape=="Hip" and "CornerWedgePart" or "Part",parent,n,{
 Anchored=true,Size=V(w,h,d),CFrame=base*C.new(x,y,z)*(rot or C.new()),
 Color=hex(color),Material=E.Material[material or "SmoothPlastic"],
 TopSurface=E.SurfaceType.Smooth,BottomSurface=E.SurfaceType.Smooth,
 CanCollide=not decor,CanTouch=false,CanQuery=not decor,CastShadow=not decor or math.min(w,h,d)>.6 and math.max(w,h,d)>2.5})
 if shape and shape~="Wedge" and shape~="Hip" then p.Shape=E.PartType[shape] end
 local key=if n=="Bark" then "Bark" elseif n=="Roof" and material=="Slate" then "Shingle"
  elseif material=="WoodPlanks" and (n=="Wall" or n=="Gable") then "Siding" else material
 if variants[key] then p.MaterialVariant=variants[key] end
 if material=="Metal" or material=="Asphalt" then p.Reflectance=.1 end
 return p
end
local function deco(par,n,x,y,z,w,h,d,col,mat,rot,shape)
 return part(par,n,x,y,z,w,h,d,col,mat,rot,true,shape)
end
local pi=math.pi
local cf,ang=C.new,C.Angles
local function yaw(a) return ang(0,a,0) end
local function roll(a) return ang(0,0,a) end
local function lamp(p,c,b,r,circuit)
 local id=circuit or p:GetAttribute("Circuit")
 if id then p:SetAttribute("Circuit",id) end
 p:AddTag("Lamp")
 return make("PointLight",p,"Glow",{Color=hex(c),Range=r,Brightness=b,Shadows=false,Enabled=id==nil})
end
local function sign(p,str,c,face)
 local gui=make("SurfaceGui",p,"Lettering",{Face=E.NormalId[face or "Back"],CanvasSize=rb.Vector2.new(640,math.max(60,640*p.Size.Y/p.Size.X)),LightInfluence=.65,MaxDistance=85})
 make("TextLabel",gui,"Type",{BackgroundTransparency=1,Size=rb.UDim2.fromScale(.92,.87),Position=rb.UDim2.fromScale(.04,.065),TextScaled=true,Text=str,FontFace=rb.Font.fromEnum(E.Font.GothamBold),TextColor3=hex(c)})
 return gui
end
local function prompt(p,action,name,hold,dist)
 return make("ProximityPrompt",p,"Use",{ObjectText=name,ActionText=action,MaxActivationDistance=dist or 9,HoldDuration=hold or 0,RequiresLineOfSight=false,KeyboardKeyCode=E.KeyCode.E,GamepadKeyCode=E.KeyCode.ButtonX})
end
local function zone(p,i) p:SetAttribute("Circuit",i); return p end
local seed=1701
local function rng(lo,hi)
 seed=seed*16807%2147483647
 return lo+(hi-lo)*seed/2147483647
end
local function choose(t) return t[math.floor(rng(1,#t+1))] end
local function beam(par,n,a,b,s,c,mat)
 local mid=(a+b)/2
 return deco(par,n,mid.X,mid.Y,mid.Z,s,s,(b-a).Magnitude,c,mat or "Wood",C.lookAt(V(0,0,0),b-a))
end
local function pumpkin(par,x,y,z,s)
 for j=-1,1 do deco(par,"Squash",x+j*s*.43,y+s*.64,z,s*.94,s*1.27,s*1.62,"d66523","SmoothPlastic",nil,"Ball") end
 deco(par,"Stem",x,y+s*1.35,z,.24*s,.48*s,.27*s,"596043","Wood",roll(.22))
 deco(par,"Crease",x,y+.44*s,z+.78*s,.55*s,.09*s,.08*s,wood,"Wood")
end
-- Pickup / key / hiding spot registries (filled while lots are furnished; placed at the end).
local surfaces={} -- site -> {CFrame}
local outdoors={} -- extra battery spots outside
local function surface(site,x,y,z)
 surfaces[site]=surfaces[site] or {}
 table.insert(surfaces[site],base*cf(x,y,z))
end
-- A hiding place: the part itself is the cover; View is the hidden camera pose, looking out of its front (LookVector) face.
local function hideSpot(name,x,y,z,w,h,d,col,mat,rot,eye)
 local p=part(hidesF,name,x,y,z,w,h,d,col,mat,rot)
 prompt(p,"Hide",name,.3,7)
 make("Attachment",p,"View",{CFrame=cf(0,eye or 1.4,-d/2+.3)})
 return p
end
local function door(x,z,dir,site,y,lock)
 local save=base
 base*=cf(x,y or 0,z)*yaw(dir)
 local m=make("Model",doors,site,{ModelStreamingMode=E.ModelStreamingMode.Atomic})
 local p=part(m,"Panel",0,4.53,0,6,8.7,.46,"573f34","WoodPlanks")
 m.PrimaryPart=p
 for _,side in {-1,1} do
  for _,a in {-1,1} do
   deco(m,"Panel trim",a*1.34,4.46,side*.25,2.29,7.4,.12,"906048","Wood")
  end
  deco(m,"Handle",2.2,4.4,side*.43,.48,.48,.48,amber,"Metal",nil,"Ball")
 end
 prompt(p,"Open",site,.12,8.5)
 make("PathfindingModifier",p,"Doorway",{PassThrough=true})
 if lock then
  p:SetAttribute("Lock",lock)
  deco(m,"Padlock",2.2,3.6,.5,.5,.62,.22,"c9a24a","Metal")
 end
 base=save
 return m
end
local function window(par,x,z,dir,site,shop,y)
 local save=base
 base*=cf(x,y or 0,z)*yaw(dir)
 local pane=part(glass,site,0,5.6,0,10,6.2,.16,"9ebdce","SmoothPlastic")
 pane.Transparency=.77
 pane.Reflectance=.18
 -- Upper windows have divided lights. Downstairs a single pane can break cleanly out of the surround.
 if (y or 0)>6 then
  deco(par,"Meeting rail",0,5.64,.16,9.95,.18,.24,ivory,"Wood")
  deco(par,"Mullion",0,5.6,.15,.16,6.09,.22,ivory,"Wood")
 else
  deco(par,"Transom",0,8.44,.16,9.95,.19,.24,shop and steel or ivory,"Wood")
 end
 deco(par,"Drip cap",0,9,.26,11.19,.13,1.18,"8c8874","Metal",ang(.09,0,0))
 pane.CastShadow=false
 if (y or 0)>6 then pane:SetAttribute("Upper",true) end
 for _,a in {-1,1} do
  deco(par,"Casing",a*5.06,5.6,0,.42,6.68,.96,ivory,"Wood")
  deco(par,"Sill",0,5.6+a*3.13,0,10.7,.42,1.16,ivory,"Wood")
  if not shop then
   deco(par,"Shutter",a*6.34,5.65,.52,1.87,6.6,.3,ink,"WoodPlanks")
   if (y or 0)<6 then
    local dynamic=a==1 and math.abs(dir)<.01
    local p=deco(dynamic and details or par,dynamic and "Curtain" or "Drape",a*4.21,5.69,-.67,1.31,6.42,.24,"ac7255","Fabric")
    if dynamic then zone(p,site:find("Willow") and 3 or 2) end
   end
  end
 end
 base=save
end
local function electricity(parent,site,x,z,i,relay,y)
 y=y or 0
 local p=zone(part(parent,site,x,3.8+y,z,3.45,4.55,1.3,"3d4951","DiamondPlate"),i)
 local strip=deco(p,"Beacon",x,5.53+y,z+.71,2.9,.34,.16,amber,"Neon")
 make("PointLight",strip,"Glow",{Color=hex(amber),Range=13,Brightness=1.35,Shadows=false})
 if not relay then
  for _,side in {-1,1} do
   deco(p,"Channel",x+side*1.22,y+.88,z-.33,.29,1.45,.46,steel,"Metal")
  end
  deco(p,"Conduit",x,y+8.9,z-.42,.19,5.82,.19,"767870","Metal")
 end
 for j=-1,1 do deco(p,"Fuse",x+j*.8,4.1+y,z+.75,.48,1.54,.21,ivory,"Metal") end
 deco(p,"Band",x,4.03+y,z+.88,2.1,.45,.08,red,"Plastic")
 sign(deco(p,"Tag",x,2.4+y,z+.72,3.12,.7,.14,ink),relay and "RELAY" or "FUSES",ivory).LightInfluence=.12
 prompt(p,relay and "Energize" or "Repair",site,relay and 3 or .2,8).Enabled=false
 return p
end
local sites={{"FABLE BOOKS","MOTH CAFE","REEL CINEMA","NIGHT OWL","ROSE FLORAL","VINYL 45"},{"11 Juniper","13 Juniper","15 Juniper","17 Juniper","19 Juniper","21 Juniper"},{"2 Willow","4 Willow","6 Willow","8 Willow","10 Willow","12 Willow"}}
local colors={{"89443c","397777","9e5042","526e83","853f55","ab733c"},{"6a8483","944f48","72819a","ad8754","53726c","887688"},{"774843","68817e","a07553","696986","687765","985d4e"}}
local Land=require("./src/shared/Land")
local zs,xs=Land.rows,Land.lots
local function ground(x,z) return cf(x,Land.height(x,z),z) end
-- Locked buildings: their fuse boxes need a key found elsewhere (keys are never behind a lock).
local locks={["REEL CINEMA"]="Cinema",["ROSE FLORAL"]="Florist",["17 Juniper"]="17 Juniper"}
local keyHomes={Cinema={"FABLE BOOKS","NIGHT OWL","11 Juniper","2 Willow"},Florist={"MOTH CAFE","VINYL 45","15 Juniper","6 Willow"},["17 Juniper"]={"13 Juniper","19 Juniper","4 Willow","10 Willow"}}

-- Furniture. fy = floor-top offset above the default ground floor (raised houses, upper storeys).
local function box(m,n,x,y,z,w,h,d,c,mat) return deco(m,n,x,y,z,w,h,d,c,mat or "Wood") end
local function shelf(m,x,z,fy,rot)
 local save=base
 base*=cf(x,fy or 0,z)*(rot or cf())
 part(m,"Bookcase",0,3.85,0,9,7.3,1.3,wood,"WoodPlanks")
 for k=1,3 do
  box(m,"Shelf",0,k*2-.3,.83,9,.18,1,oak)
  for t=-1,1 do
   local h=rng(.9,1.6)
   box(m,"Volumes",t*2.95,k*2-.21+h/2,.84,2.7,h,.6,choose({red,ink,ivory,"54807c","a3844c"}),"Fabric")
  end
 end
 base=save
end
local function seat(m,x,z,c,fy)
 fy=fy or 0
 part(m,"Seat",x,1.33+fy,z,8,2.23,3.8,c,"Fabric")
 box(m,"Back",x,3.2+fy,z-1.48,8,2.35,1,c,"Fabric")
 for _,s in {-1,1} do box(m,"Arm",x+3.58*s,2.35+fy,z,.96,1.34,3.82,c,"Fabric") end
end
local function tableTop(m,x,z,site,fy)
 fy=fy or 0
 part(m,"Table",x,1.58+fy,z,.8,2.8,.8,steel,"Metal")
 box(m,"Top",x,3+fy,z,5.45,.35,4,oak)
 box(m,"Mug",x+1.6,3.56+fy,z-.8,.66,.83,.66,ivory,"CeramicTiles")
 box(m,"Newspaper",x-1.2,3.23+fy,z-.6,2,.08,2.9,ivory,"SmoothPlastic")
 -- Pickup frames lie on the tabletop. The key, battery and radio each
 -- supply their own half-height when placed.
 surface(site,x+.6,3.175+fy,z+1.2)
 for j=0,3 do
  box(m,"Newsprint",x-1.2,3.276+fy,z-1.56+j*.48,1.68,.012,j==0 and .28 or .1,ink,"SmoothPlastic")
 end
 deco(m,"Coffee",x+1.6,3.977+fy,z-.8,.025,.53,.53,"3c2721","SmoothPlastic",roll(pi/2),"Cylinder")
end
local function bed(m,x,z,col,fy,hideName)
 fy=fy or 0
 if hideName then
  -- Under the bed: the frame is the cover; the camera peeks out past the footboard.
  hideSpot(hideName,x,1.58+fy,z,9,2.83,12,wood,"Wood",yaw(pi),-.75)
 else
  part(m,"Bed",x,1.58+fy,z,9,2.83,12,wood,"Wood")
 end
 box(m,"Quilt",x,3.14+fy,z+1,9.2,.8,10,col,"Fabric")
 box(m,"Pillow",x,3.38+fy,z-4.7,6.4,1,2.32,ivory,"Fabric")
 box(m,"Headboard",x,3+fy,z-6.2,9.2,5.7,.48,wood)
end
local function wardrobe(m,x,z,rot,fy,col,name)
 local p=hideSpot(name or "Wardrobe",x,3.95+(fy or 0),z,4.2,7.5,2.4,col or "5b3d2e","WoodPlanks",rot)
 local save=base
 base=p.CFrame
 deco(m,"Wardrobe seam",0,0,-1.22,.12,7.1,.06,"2c1d16","Wood")
 for _,s in {-1,1} do deco(m,"Knob",s*.35,.2,-1.28,.22,.22,.14,amber,"Metal",nil,"Ball") end
 deco(m,"Crown",0,3.85,0,4.6,.3,2.7,"3e2a20","Wood")
 base=save
 return p
end
-- Straight wall from `from` to `to` (along x or z at `fixed`), from y0 to y1, with door/window holes {c,w,b,t}.
local function wallLine(m,along,fixed,from,to,y0,y1,holes,col,mat)
 table.sort(holes,function(a,b) return a.c<b.c end)
 local function seg(s,e,yb,yt)
  if e-s<.05 or yt-yb<.05 then return end
  local c,cy=(s+e)/2,(yb+yt)/2
  if along=="x" then part(m,"Wall",c,cy,fixed,e-s,yt-yb,1,col,mat)
  else part(m,"Wall",fixed,cy,c,1,yt-yb,e-s,col,mat) end
 end
 local cursor=from
 for _,o in holes do
  local s,e=o.c-o.w/2,o.c+o.w/2
  seg(cursor,s,y0,y1)
  seg(s,e,y0,o.b)
  seg(s,e,o.t,y1)
  cursor=e
 end
 seg(cursor,to,y0,y1)
end
local function roof(m,kind,w,d,top,col,mat,roofc,trim,steep)
 local hw,hd=w/2,d/2
 local h=steep and 11 or 8
 if kind=="gable" then
  local slope=math.atan(h/hw)
  local len=math.sqrt(hw^2+h^2)+3
  for _,a in {-1,1} do
   deco(m,"Gable",a*hw/2,top+h/2,0,d,h,hw,col,mat,yaw(-a*pi/2),"Wedge")
   deco(m,"Roof",a*hw/2,top+.39+h/2,0,len,.84,d+6,roofc,"Slate",roll(-a*slope))
   deco(m,"Bargeboard",a*hw/2,top+.32+h/2,hd+3.04,len,.74,.39,trim,"Wood",roll(-a*slope))
  end
  deco(m,"Attic trim",0,top+h*.42,hd+.25,.55,3.6,3.6,trim,"Wood",yaw(pi/2),"Cylinder")
  deco(m,"Attic",0,top+h*.42,hd+.56,.22,2.9,2.9,ink,"Glass",yaw(pi/2),"Cylinder")
 elseif kind=="side" then
  local slope=math.atan(h/hd)
  for _,a in {-1,1} do
   deco(m,"Gable",0,top+h/2,a*hd/2,w,h,hd,col,mat,yaw(a==1 and pi or 0),"Wedge")
   deco(m,"Roof",0,top+.39+h/2,a*hd/2,w+6,.84,math.sqrt(hd^2+h^2)+3,roofc,"Slate",ang(a*slope,0,0))
  end
  deco(m,"Ridge",0,top+h+.55,0,w+6.2,.5,.9,trim,"Wood")
 elseif kind=="hip" then
  for k=0,3 do
   local a=yaw(k*pi*.5)
   local x0,z0=(k%2==0 and hw or hd)+2,(k%2==0 and hd or hw)+2
   local q=a*V(-x0*.5,0,z0*.5)
   deco(m,"Roof",q.X,top+4.5,q.Z,x0,9,z0,roofc,"Slate",a,"Hip")
   beam(m,"Hip flashing",V(0,top+9,0),V(q.X*2,top,q.Z*2),.29,ink,"Metal")
  end
  deco(m,"Finial",0,top+9.8,0,.5,1.6,.5,trim,"Metal")
 else
  deco(m,"Roof",0,top+.6,0,w+1.6,.5,d+1.6,"3a3d42","Slate")
  for _,a in {-1,1} do
   deco(m,"Parapet",0,top+1.5,a*(hd+.6),w+2.2,2,.6,col,mat)
   deco(m,"Parapet",a*(hw+.6),top+1.5,0,.6,2,d+1,col,mat)
  end
  deco(m,"Rooftop unit",hw/3,top+2.4,-hd/3,6,3,5,steel,"Metal")
 end
 if kind=="gable" or kind=="side" then
  deco(m,"Chimney",hw-7,top+h*.6,-hd/3,3.6,h*1.3,3.6,"80483d","Brick")
  deco(m,"Chimney cap",hw-7,top+h*1.27,-hd/3,4.1,.6,4.1,steel,"Concrete")
 end
end
local function fenceRun(m,x1,x2,z,style)
 local len=x2-x1
 if len<1 then return end
 local x=(x1+x2)/2
 if style=="picket" then
  part(m,"Fence",x,1.6,z,len,3.2,.4,"e6dcc6","WoodPlanks")
  for k=x1+1,x2,5 do deco(m,"Picket",k,3.4,z,.7,.6,.5,"f0e6d0","Wood",ang(0,0,pi/4)) end
 elseif style=="iron" then
  part(m,"Railing",x,2,z,len,4,.25,"1d2024","Metal").Transparency=.35
  deco(m,"Rail",x,3.9,z,len,.18,.3,"1d2024","Metal")
  for k=x1,x2,4 do deco(m,"Finial",k,4.2,z,.3,.6,.3,"1d2024","Metal") end
 elseif style=="hedge" then
  part(m,"Hedge",x,1.7,z,len,3.4,2.6,"354c3e","Grass")
  for k=x1+2,x2-1,5 do deco(m,"Leaves",k,3.3,z,4.3,rng(1.4,2.4),3.2,"405944","Grass",nil,"Ball") end
 else
  part(m,"Stone wall",x,1.2,z,len,2.4,1.2,"77736b","Slate")
  deco(m,"Coping",x,2.5,z,len+.4,.25,1.5,"8c877d","Concrete")
 end
end
local function ramp(m,x,z,w,rise,run,rot)
 -- Invisible walkable wedge under decorative steps (navmesh- and humanoid-friendly at any rise).
 local save=base
 base*=cf(x,0,z)*(rot or cf())
 local p=part(m,"Ramp",0,rise/2,0,w,rise,run,"79746c","Concrete",nil,false,"Wedge")
 p.Transparency=1
 local n=math.max(1,math.ceil(rise/.45))
 for k=1,n do
  local h=rise*k/n
  deco(m,"Step",0,h/2,(k-.5)*run/n-run/2,w,h,run/n+.01,"908b82","Concrete")
 end
 base=save
end
local function shed(m,x,z,rot,site)
 local p=hideSpot("Shed",x,3.6,z,7,7.2,6,choose({"6d5546","4f5f52","7a4a3c"}),"WoodPlanks",rot,1.2)
 local save=base
 base=p.CFrame
 deco(m,"Shed roof",0,3.95,0,8,.5,7.2,ink,"Slate",ang(.12,0,0))
 deco(m,"Shed door",0,-.6,-3.02,3,5.6,.12,"3b2b22","WoodPlanks")
 deco(m,"Shed latch",1.1,-.6,-3.12,.2,.5,.12,amber,"Metal")
 base=save
 if site then surface(site.."-yard",x,.4,z) end
 return p
end
local function swingSet(m,x,z)
 for _,s in {-1,1} do
  beam(m,"Swing leg",V(x+s*4,0,z-2),V(x+s*4,7,z),.35,steel,"Metal")
  beam(m,"Swing leg",V(x+s*4,0,z+2),V(x+s*4,7,z),.35,steel,"Metal")
 end
 deco(m,"Swing bar",x,7,z,8.4,.35,.35,steel,"Metal")
 for _,s in {-1,1} do
  deco(m,"Swing chain",x+s*1.6,4.8,z,.08,4.4,.08,steel,"Metal")
  deco(m,"Swing seat",x+s*1.6,2.6,z,1.5,.2,.7,red,"Plastic")
 end
end
local function car(x,z,angle,col,open)
 local save=base
 base=ground(x,z)*yaw(angle)
 local m=make("Model",streets,"Abandoned sedan")
 part(m,"Body",0,2.19,0,7.5,2.8,15.8,col,"Metal")
 part(m,"Cab",0,4.5,-.44,6.61,2.69,8.66,"263748","Glass")
 deco(m,"Roof",0,5.98,-.4,6.86,.36,8.99,col,"Metal")
 if open then
  local frame=base
  base*=cf(open*3.79,0,3.7)*yaw(-open*1.03)*cf(0,0,-2.22)
  deco(m,"Open door",0,2.79,0,.34,2.14,4.44,col,"CorrodedMetal")
  for _,s in {-1,1} do deco(m,"Frame",0,4.77,2.1*s,.21,2.1,.2,col,"Metal") end
  deco(m,"Frame",0,5.81,0,.21,.19,4.42,col,"Metal")
  deco(m,"Grip",open*.2,3.28,-1.44,.17,.19,.93,steel,"Metal")
  base=frame
 end
 for k=-1,1 do deco(m,"Grille",0,2.32+k*.26,7.94,3.44,.13,.13,"14191a","Metal") end
 for _,s in {-1,1} do
  deco(m,"Bumper",0,1.59,7.97*s,7.62,.66,.45,steel,"Metal")
  for _,a in {-1,1} do
   deco(m,"Tyre",s*3.65,1.54,a*5,1.04,3.12,3.12,ink,"Rubber",nil,"Cylinder")
   deco(m,"Lens",s*2.64,2.68,a*7.96,1.63,.8,.22,a==1 and ivory or red,"SmoothPlastic")
  end
 end
 base=save
end

-- Shops ------------------------------------------------------------------------------------------------------
local function shopInterior(m,j,col,site)
 box(m,"Runner",0,.228,3,9,.055,27,col,"Fabric")
 part(m,"Counter",-12,2.05,5,12,3.74,3.3,col,"WoodPlanks")
 box(m,"Countertop",-12,4,5,12.55,.4,3.8,ivory,"Marble")
 box(m,"Register",-9,4.85,5,2.75,1.33,1.8,ink,"Metal")
 box(m,"Screen",-9,5,5.97,2.17,.54,.11,"334443","Glass")
 surface(site,-14.5,4.2,5.6)
 for k=0,2 do
  box(m,"Till slip",-11+k*.25,4.217+k*.025,5.7,.57,.024,1.26,ivory,"SmoothPlastic")
 end
 for _,side in {-1,1} do
  if side==1 then
   opening.drawer(site,base*cf(-12+side*2.95,2.28,6.7))
  else
   box(m,"Drawer",-12+side*2.95,2.28,6.7,5.54,2.37,.17,oak)
   box(m,"Pull",-12+side*2.95,3,6.86,1.54,.18,.22,amber,"Metal")
  end
 end
 shelf(m,-12.5,-18.7)
 wardrobe(m,-19.4,-18.3,yaw(pi),0,"4a4f55","Stock closet")
 if j==1 or j==6 then
  shelf(m,13,-5)
  seat(m,13,9,wood)
  if j==6 then
   for a=-1,1 do
    local x=-13+a*3
    deco(m,"Sleeve",x,8.39,-17.96,2.92,2.92,.17,oak,"Wood")
    deco(m,"Record",x,8.39,-17.81,.13,2.73,2.73,ink,"Metal",yaw(pi/2),"Cylinder")
    deco(m,"Label",x,8.39,-17.73,.05,.88,.88,a==0 and mint or amber,"Plastic",yaw(pi/2),"Cylinder")
   end
  end
 elseif j==2 then
  for _,k in {-7,7} do tableTop(m,13,k,site); seat(m,13,k-4.35,"944f41") end
  sign(box(m,"Menu",-13,9,-17.9,10,2.4,.42,ink),"COFFEE    •    PIE",ivory)
 elseif j==3 then
  for k=0,2 do seat(m,13,8-k*6,red) end
  box(m,"Silver screen",13,6.5,16,13,7,.33,"c0cadd","SmoothPlastic")
  sign(box(m,"Poster",-13,9,-17.9,11,2.33,.3,ink),"THE BLUE HOUR",amber)
 else
  for a=-1,1 do
   local z=a*7
   part(m,"Display",13,1.6,z,10,3,4,oak,"WoodPlanks")
   for k=-2,2,2 do
    if j==5 then
     box(m,"Pot",13+k*1.86,3.8,z,1.38,1.6,1.38,"a15537","Brick")
     deco(m,"Bouquet",13+k*1.86,5.4,z,2.1,2,2,choose({red,ivory,"e39cc6"}),"Grass",nil,"Ball")
    else pumpkin(m,13+k*1.91,3.1,z,rng(.7,1.05)) end
   end
  end
 end
end
local function shop(m,i,j,site,col)
 local mat="Brick"
 local lock=locks[site]
 part(m,"Floor",0,.06,0,44,.29,40,"756c60",j%2==0 and "Slate" or "WoodPlanks")
 for _,a in {-1,1} do
  for _,b in {-1,1} do
   local z=a*20
   part(m,"Pier",b*5,6.1,z,4,12,1,col,mat)
   part(m,"Corner",b*19.5,6.1,z,5,12,1,col,mat)
   part(m,"Apron",b*12,1.3,z,10,2.45,1,col,mat)
   part(m,"Header",b*12,10.45,z,10,3.3,1,col,mat)
   window(m,b*12,z,a==1 and 0 or pi,site,true)
   deco(m,"Door trim",b*3.1,4.6,z,.37,9.3,1.24,ivory,"Wood")
   deco(m,"Quoin",b*21.86,6.06,z,.63,12.05,1.37,ivory,"Wood")
  end
  part(m,"Lintel",0,10.48,a*20,6.1,3.2,1,col,mat)
  door(0,a*20,a==1 and 0 or pi,site,0,lock)
  for _,b in {-1,1} do
   part(m,"Side pier",a*22,6.1,b*17.5,1,12,5,col,mat)
   part(m,"Side apron",a*22,1.3,b*10,1,2.45,10,col,mat)
   part(m,"Side lintel",a*22,10.45,b*10,1,3.3,10,col,mat)
   window(m,a*22,b*10,a*pi/2,site,true)
  end
  part(m,"Side pier",a*22,6.1,0,1,12,10,col,mat)
  deco(m,"Foundation",a*22.55,.65,0,.27,1.28,40,"756f66","Concrete")
  if a==-1 then
   sign(deco(m,"Back number",0,11.18,-20.73,9,1.46,.32,ink,"Metal"),site,ivory,"Front")
  end
 end
 local bulb=deco(m,"Porch globe",4.7,7,20.86,.69,1.56,.71,amber,"Neon")
 lamp(bulb,amber,1.85,19,i)
 deco(m,"Cap",4.7,7.91,20.86,1,.32,1,ink,"Metal")
 local light=deco(m,"Pendant",0,10.3,0,2.52,.44,2.52,"ffe9ba","Neon")
 beam(m,"Flex",V(0,10.4,0),V(0,12,0),.12,ink,"Metal")
 lamp(light,"ffce90",1.2,24,i)
 part(m,"Ceiling",0,12.21,0,46,.55,42,"c1b5a0","Wood")
 lamp(zone(deco(lights,"Ceiling light",0,10.82,0,4,.37,2,steel,"Metal"),i),"ffe5b0",2.6,34).Enabled=false
 part(m,"Parapet",0,14.6,0,46,4.66,42,col,"Brick")
 deco(m,"Cornice",0,17,0,47,.7,43,ivory,"Concrete")
 local fascia=deco(m,"Fascia",0,14.36,21.53,42,4.2,1,ink,"Metal")
 zone(deco(details,"ShopLight",0,16.4,22.08,41.7,.19,.22,j%2==0 and mint or amber,"Glass"),i)
 sign(fascia,site,j%2==0 and mint or amber)
 lamp(fascia,j%2==0 and mint or amber,1.6,18,i)
 for k=-7,7,2 do
  deco(m,"Canopy",k*2.95,10.36,23.4,5.9,.36,6.7,(k+7)%4==0 and col or ivory,"Fabric",ang(.21,0,0))
 end
 if j==3 then
  for k=-10,10,2 do deco(fascia,"Marquee",k*2,12.52,22.11,.42,.42,.33,amber,"Glass") end
  sign(deco(m,"Now playing",0,19.36,19,21,4.3,1,red,"Metal"),"★  OPEN LATE  ★",ivory)
 end
 deco(m,"AC",9,18.84,-7,9,3.8,8,steel,"Metal")
 pumpkin(m,-5,.13,22.2,1.36)
 part(m,"Front path",0,-.31,30,7,1,20,"908d86","Concrete")
 part(m,"Back path",0,-.33,-30,6,1,20,"817b73","Concrete")
 shopInterior(m,j,col,site)
 -- The record shop's old circuit now runs to the south feeder at the bus approach.
 if site~="VINYL 45" then electricity(boxes,site,8.2,-18.6,i,false):SetAttribute("Lot",base.Position) end
 if j==2 or j==5 or j==6 then
  -- Alley dumpster behind the block: an outdoor hiding place.
  local p=hideSpot("Dumpster",14,2.3,-28,7,4.6,4,"2f5246","DiamondPlate",nil,1.3)
  local save=base
  base=p.CFrame
  deco(m,"Lid",0,2.45,.3,7.2,.3,4.4,"24403a","Plastic",ang(-.12,0,0))
  base=save
 end
end

-- Houses: every lot has its own footprint, storeys, roof, porch, fence and yard. Local +Z faces the street.
local houseSpecs={
 ["11 Juniper"]={w=44,d=40,roof="gable",porch="deck",fence="picket",yard="shed",layout="split"},
 ["13 Juniper"]={w=40,d=36,two=true,roof="side",porch="stoop",fence="hedge",yard="swing",layout="hall",fx=-7},
 ["15 Juniper"]={w=46,d=38,lift=1.2,roof="hip",porch="wrap",fence="iron",yard="shed",layout="open",mat="Brick"},
 ["17 Juniper"]={w=42,d=42,two=true,roof="gable",steep=true,porch="deck",fence="wall",yard="car",layout="split",upper=true,underBed=true},
 ["19 Juniper"]={w=38,d=34,roof="flat",porch="stoop",fence="hedge",yard="garden",layout="open",fx=6,mat="Plaster"},
 ["21 Juniper"]={w=44,d=40,two=true,lift=1.2,roof="hip",porch="deck",fence="picket",yard="shed",layout="hall"},
 ["2 Willow"]={w=42,d=38,roof="side",porch="stoop",fence="iron",yard="patch",layout="split",fx=-6,underBed=true},
 ["4 Willow"]={w=46,d=40,two=true,roof="gable",porch="wrap",fence="picket",yard="shed",layout="hall",upper=true},
 ["6 Willow"]={w=40,d=36,lift=1.2,roof="gable",steep=true,porch="deck",fence="hedge",yard="trampoline",layout="open"},
 ["8 Willow"]={w=44,d=42,two=true,roof="side",porch="stoop",fence="wall",yard="car",layout="split",fx=7,mat="Brick"},
 ["10 Willow"]={w=38,d=36,roof="hip",porch="deck",fence="picket",yard="shed",layout="hall",underBed=true},
 ["12 Willow"]={w=42,d=40,two=true,roof="flat",porch="none",fence="iron",yard="garden",layout="open",fx=-6,mat="Plaster"},
}
local function house(m,i,j,site,col)
 local s=houseSpecs[site]
 local w,d=s.w,s.d
 local hw,hd=w/2,d/2
 local lift=s.lift or 0
 local fl=lift+.205
 local mat=s.mat or "WoodPlanks"
 local trim=choose({ivory,"d9cfb8","c9d3cf","eed8ac"})
 local roofc=choose({"2a2f3a","4b302c","34403a","3b3550","574636"})
 local top1=lift+12.2
 local top=s.two and lift+23.8 or top1
 local fx=s.fx or 0
 local lock=locks[site]
 part(m,"Floor",0,fl-(lift+.29)/2,0,w,lift+.29,d,"936f53","WoodPlanks")
 -- Ground storey walls with doors and windows.
 local function windowsAlong(hwide,avoid)
  local list={}
  for _,c in {-hwide+9,hwide-9} do
   if not avoid or math.abs(c-avoid)>=9 then table.insert(list,c) end
  end
  return list
 end
 local function storey(y0,y1,wy,front,back)
  local holes={front={},back={},left={},right={}}
  if front then table.insert(holes.front,{c=fx,w=6.2,b=y0+lift,t=y0+lift+9}) end
  if back then table.insert(holes.back,{c=0,w=6.2,b=y0+lift,t=y0+lift+9}) end
  local win={b=wy+2.45,t=wy+8.8,w=10.1}
  for _,c in windowsAlong(hw,front and fx) do table.insert(holes.front,{c=c,w=win.w,b=win.b,t=win.t}); window(m,c,hd,0,site,false,wy) end
  for _,c in windowsAlong(hw,back and 0) do table.insert(holes.back,{c=c,w=win.w,b=win.b,t=win.t}); window(m,c,-hd,pi,site,false,wy) end
  for _,a in {-1,1} do
   for _,b in {-1,1} do
    table.insert(a==-1 and holes.left or holes.right,{c=b*hd/2,w=win.w,b=win.b,t=win.t})
    window(m,a*hw,b*hd/2,a*pi/2,site,false,wy)
   end
  end
  wallLine(m,"x",hd,-hw-.5,hw+.5,y0,y1,holes.front,col,mat)
  wallLine(m,"x",-hd,-hw-.5,hw+.5,y0,y1,holes.back,col,mat)
  wallLine(m,"z",-hw,-hd+.5,hd-.5,y0,y1,holes.left,col,mat)
  wallLine(m,"z",hw,-hd+.5,hd-.5,y0,y1,holes.right,col,mat)
 end
 storey(0,top1,lift,true,true)
 door(fx,hd,0,site,lift,lock)
 door(0,-hd,pi,site,lift,lock)
 for _,b in {-1,1} do
  deco(m,"Door trim",fx+b*3.1,lift+4.6,hd,.37,9.3,1.24,trim,"Wood")
  deco(m,"Door trim",b*3.1,lift+4.6,-hd,.37,9.3,1.24,trim,"Wood")
  deco(m,"Corner board",b*(hw+.55),top/2,hd+.55,.5,top,.5,trim,"Wood")
 end
 local light=deco(m,"Pendant",-hw/2,lift+10.3,hd/3,2.52,.44,2.52,"ffe9ba","Neon")
 beam(m,"Flex",V(-hw/2,lift+10.4,hd/3),V(-hw/2,top1+.3,hd/3),.12,ink,"Metal")
 lamp(light,"ffce90",1.2,24,i)
 lamp(zone(deco(lights,"Ceiling light",0,lift+10.82,0,4,.37,2,steel,"Metal"),i),"ffe5b0",2.6,34).Enabled=false
 local fy=lift -- furniture offset (floor top minus .205)
 -- Ground floor interior.
 box(m,"Runner",fx/2,fl+.025,hd/2-2,7,.055,hd,col,"Fabric")
 bed(m,-hw+6.5,-hd+7.5,col,fy,(not s.two and s.underBed) and "Under bed" or nil)
 if s.layout=="hall" then
  local px=-hw/3
  local z1,z2=-hd+.5,hd-14
  part(m,"Partition",px,fl+5.9,(z1-3)/2,.53,11.8,-3-z1,ivory,"Plaster")
  part(m,"Partition",px,fl+5.9,(3+z2)/2,.53,11.8,z2-3,ivory,"Plaster")
  wardrobe(m,-hw+1.7,-hd+16,yaw(-pi/2),fy)
 else
  if s.layout=="split" then
   local len=hw-7
   part(m,"Partition",-6.5-len/2,fl+5.9,0,len,11.8,.53,ivory,"Plaster")
   box(m,"Frame",-6.5-len/2,fl+6.8,.38,6,4,.25,oak)
   box(m,"Landscape",-6.5-len/2,fl+6.8,.54,5.54,3.5,.12,"495469","Slate")
   if not s.two then part(m,"Partition",6.5+len/2,fl+5.9,0,len,11.8,.53,ivory,"Plaster") end
  else
   tableTop(m,-2,2,site,fy)
  end
  wardrobe(m,-hw+13.2,-hd+1.7,yaw(pi),fy)
 end
 seat(m,-hw+9,math.max(hd-16,3.6),choose({"64736b","995f4c","41556b"}),fy)
 tableTop(m,-hw+9,hd-9.5,site,fy)
 -- Against the inside of the front wall, away from the stairs and the door swing.
 local storageX=fx>0 and -1 or 6.5
 if s.two then
  opening.fridge(site,base*cf(storageX,fl,hd-2.9)*yaw(pi))
 else
  opening.cabinet(site,base*cf(storageX,fl+2.95,hd-1.62)*yaw(pi))
  -- In split kitchens the partition is close to the island. Open toward the wider rear aisle.
  local face=s.layout=="split" and yaw(pi) or cf()
  opening.drawer(site,base*cf(hw-7,fl+2.1,-6.5)*face*cf(0,0,1.85))
 end
 if s.two then
  part(m,"Counter",hw-4.5,fl+1.85,-hd+1.8,6,3.7,2.6,oak,"WoodPlanks")
  box(m,"Counter top",hw-4.5,fl+3.8,-hd+1.8,6.4,.3,2.9,ivory,"Marble")
  surface(site,hw-4,fl+3.95,-hd+2)
 else
  shelf(m,hw-9,1.3,fy)
  tableTop(m,hw-9,hd-9,site,fy)
  part(m,"Kitchen island",hw-7,fl+1.8,-6.5,10,3.65,3.6,oak,"WoodPlanks")
  box(m,"Butcher block",hw-7,fl+3.8,-6.5,10.5,.33,4,ivory,"Marble")
  box(m,"Radio",hw-5,fl+4.7,-6.5,2.6,1.66,1.2,ink,"Metal")
  box(m,"Dial",hw-5,fl+4.8,-5.87,1.96,.28,.08,amber,"Glass")
  surface(site,hw-9.5,fl+3.965,-6.5)
 end
 local cabinetY=fy
 if s.two then
  -- Stair ramp along the right wall, rising toward the back; an opening in the upper floor above it.
  local uy=lift+12.5
  local rise=uy-fl
  local z0,z1=hd-5,hd-26
  local stair=part(m,"Stairs",hw-3.75,fl+rise/2,(z0+z1)/2,5.5,rise,z0-z1,"6b4b39","WoodPlanks",yaw(pi),false,"Wedge")
  stair.CastShadow=true
  for k=1,10 do
   local f=(k-.5)/10
   deco(m,"Tread",hw-3.75,fl+rise*f+.1,z0-(z0-z1)*f,5.5,.22,1.2,"8c6a4f","WoodPlanks",ang(math.atan(rise/(z0-z1)),0,0))
  end
  deco(m,"Stringer",hw-6.55,fl+rise/2,(z0+z1)/2,.3,1,math.sqrt(rise^2+(z0-z1)^2),wood,"Wood",ang(math.atan(rise/(z0-z1)),0,0))
  local hx=hw-7
  part(m,"Upper floor",(-hw+hx)/2,uy-.15,0,hx+hw,.3,d,"8a6a50","WoodPlanks")
  part(m,"Upper floor",(hx+hw)/2,uy-.15,(-hd+z1)/2,hw-hx,.3,z1+hd,"8a6a50","WoodPlanks")
  part(m,"Upper floor",(hx+hw)/2,uy-.15,(hd-4+hd)/2,hw-hx,.3,4,"8a6a50","WoodPlanks")
  part(m,"Banister",hx-.15,uy+1.5,(z1+hd-4)/2,.3,3,hd-4-z1,wood,"Wood")
  part(m,"Banister",(hx+hw)/2,uy+1.5,hd-4.15,hw-hx,3,.3,wood,"Wood")
  storey(top1,top,top1+.2,false,false)
  local uf=uy-.205
  bed(m,-hw+6.5,-hd+7.5,col,uf,s.underBed and "Under bed" or nil)
  wardrobe(m,-hw+13.2,-hd+1.7,yaw(pi),uf,"6b4a3a")
  shelf(m,-hw+1.2,hd-9,uf,yaw(-pi/2))
  tableTop(m,-2,hd-10,site,uf)
  part(m,"Ceiling",0,top+.275,0,w+2,.55,d+2,"c1b5a0","Wood")
  local up=deco(m,"Pendant",-hw/2,uy+9.8,0,2.2,.4,2.2,"ffe9ba","Neon")
  beam(m,"Flex",V(-hw/2,uy+9.8,0),V(-hw/2,top+.3,0),.12,ink,"Metal")
  lamp(up,"ffce90",2.1,28,i)
  if s.upper then cabinetY=uf end
 else
  part(m,"Ceiling",0,top+.275,0,w+2,.55,d+2,"c1b5a0","Wood")
 end
 local box0=electricity(boxes,site,s.upper and 0 or 7,-hd+1.4,i,false,cabinetY)
 box0:SetAttribute("Lot",base.Position)
 roof(m,s.roof,w,d,top+.55,col,mat,roofc,trim,s.steep)
 -- Porch, steps and back landing.
 local deckTop=lift+.25
 local function deck(x,z,dw,dd)
  part(m,"Porch",x,deckTop-(lift+.9)/2,z,dw,lift+.9,dd,"88847e","Concrete")
 end
 local frontEdge=hd
 if s.porch=="deck" or s.porch=="wrap" then
  local dw=s.porch=="wrap" and w+2 or math.min(w-8,26)
  local dx=s.porch=="wrap" and 0 or fx
  deck(dx,hd+4.5,dw,9)
  if s.porch=="wrap" then deck((site=="15 Juniper" and -1 or 1)*(hw+4.5),0,9,d) end
  for _,a in {-1,1} do part(m,"Post",dx+a*(dw/2-.6),lift+5.2,hd+8.4,.6,9.7,.6,trim,"Wood") end
  deco(m,"Shelter",dx,lift+10.3,hd+4.6,dw+1,.6,10,roofc,"Slate",ang(.14,0,0))
  for _,side in {-1,1} do
   local finish=dx+side*(dw/2-.6)
   local start=fx+side*3.5
   deco(m,"Rail",(start+finish)/2,lift+3,hd+8.4,math.abs(finish-start),.25,.3,trim,"Wood")
   deco(m,"Newel",start,lift+1.75,hd+8.4,.47,3,.47,trim,"Wood")
  end
  frontEdge=hd+9
 elseif s.porch=="stoop" then
  deck(fx,hd+2.75,9,5.5)
  deco(m,"Awning",fx,lift+9.7,hd+2.4,8,.4,4.6,roofc,"Slate",ang(.25,0,0))
  frontEdge=hd+5.5
 end
 if lift>0 then
  local run=(deckTop)*3.6
  ramp(m,fx,frontEdge+run/2,6,deckTop,run,yaw(pi))
  frontEdge+=run
  part(m,"Landing",0,deckTop-(lift+.9)/2,-hd-2,8,lift+.9,4,"88847e","Concrete")
  ramp(m,0,-hd-4-run/2,6,deckTop,run)
 end
 local bulb=deco(m,"Porch globe",fx+4.7,lift+7,hd+.86,.69,1.56,.71,amber,"Neon")
 lamp(bulb,amber,1.85,19,i)
 deco(m,"Cap",fx+4.7,lift+7.91,hd+.86,1,.32,1,ink,"Metal")
 local edge=frontEdge>hd and (s.porch=="stoop" and 4.9 or 9.65) or .75
 sign(deco(m,"Address",fx,lift+(edge>.8 and 9.12 or 11.24),hd+edge,7,1.25,.3,wood,"Wood"),site,ivory)
 local narrow=s.porch=="stoop" or s.porch=="none"
 local topY=s.porch=="none" and .19 or deckTop
 pumpkin(m,fx-(narrow and 3.35 or 5),topY,hd+2.2,narrow and .88 or 1.36)
 pumpkin(m,fx-(narrow and 3.53 or 6.9),topY,hd+(narrow and 3.84 or 3.1),.74)
 part(m,"Front path",fx,-.31,(frontEdge+40)/2,6,1,40-frontEdge,"908d86","Concrete")
 local backEdge=hd+(lift>0 and 4+deckTop*3.6 or 0)
 part(m,"Back path",0,-.33,-(backEdge+40)/2,6,1,40-backEdge,"817b73","Concrete")
 -- Front fence with a gate gap on the path.
 local fz=hd+16
 fenceRun(m,-hw-3,fx-4,fz,s.fence)
 fenceRun(m,fx+4,hw+3,fz,s.fence)
 -- Yard: something to recognise the house by.
 local side=i==2 and 1 or -1
 if s.yard=="shed" then shed(m,side*(hw-5),-hd-8,yaw(side*pi/2),site)
 elseif s.yard=="swing" then swingSet(m,side*(hw-6),-hd-8)
 elseif s.yard=="car" then
  local drive=hw+(i==2 and 4.7 or 6)
  part(m,"Driveway",drive,-.42,hd+10,8.2,1,24,"5d5d60","Concrete")
  local c=base*cf(drive,0,hd+8)
  car(c.Position.X,c.Position.Z,(i==3 and pi or 0),choose({red,"38516b","c39b57","a8aaa0"}))
 elseif s.yard=="garden" then
  for k=-1,1 do
   part(m,"Planter",side*(hw-6)+k*4,.6,-hd-7,3,1.2,7,"6d5240","WoodPlanks")
   deco(m,"Greens",side*(hw-6)+k*4,1.5,-hd-7,2.6,1,6.4,"4d7a42","Grass")
  end
 elseif s.yard=="patch" then
  for k=0,4 do pumpkin(m,side*(hw-10)+k*2.2,.05,-hd-6-(k%2)*2.5,rng(.8,1.3)) end
  beam(m,"Scarecrow post",V(side*(hw-4),0,-hd-8),V(side*(hw-4),6.5,-hd-8),.35,wood)
  deco(m,"Scarecrow arms",side*(hw-4),5,-hd-8,5,.3,.3,wood,"Wood")
  deco(m,"Scarecrow coat",side*(hw-4),4.3,-hd-8,2,2.6,1,"5b6b3a","Fabric")
  deco(m,"Scarecrow hat",side*(hw-4),6.9,-hd-8,1.8,.6,1.8,ink,"Fabric")
 elseif s.yard=="trampoline" then
  -- Keep the service cabinet and its approach clear on the other side of the rear walk.
  local tx=-side*(hw-7)
  deco(m,"Trampoline",tx,2.2,-hd-8,.35,9,9,ink,"Fabric",roll(pi/2),"Cylinder")
  deco(m,"Trampoline rim",tx,2.1,-hd-8,.5,9.6,9.6,"3d6fa1","Plastic",roll(pi/2),"Cylinder")
  for _,a in {-1,1} do for _,b in {-1,1} do
   deco(m,"Trampoline foot",tx+a*3,1,-hd-8+b*3,.19,2,.19,steel,"Metal")
  end end
 end
 for k=0,1 do part(m,"Trash can",-side*(hw+2.4),1.6,-hd+3+k*2.6,2,3.2,2,choose({"3f4a44","2b3445"}),"Metal") end
end
local shells=require("./assets/architecture")
local masonry=require("./assets/stoneLots")
local function shell(m,s,hw,hd)
 local key=if not s then "Mercantile" elseif s.two then "Foursquare" elseif s.roof=="gable" then "GlenGable" else "GlenCottage"
 local template=shells[key]
 local scale=V(hw/22,(s and ((s.lift or 0)+(s.two and 24.25 or 12.65)) or 17.6)/template.height,hd/20)
 local group=make("Model",m,key)
 local bottom,top=V(999,999,999),V(-999,-999,-999)
 local colour=not s and "716654" or s.two and "81908a" or "908374"
 local function bounds(p)
  bottom=V(math.min(bottom.X,p.X),math.min(bottom.Y,p.Y),math.min(bottom.Z,p.Z))
  top=V(math.max(top.X,p.X),math.max(top.Y,p.Y),math.max(top.Z,p.Z))
 end
 -- Measure the complete kit, including the trim the loaded mesh will supply.
 -- The distant stand-in uses a single fascia per side and plain corner posts.
 for _,piece in template.pieces do
  local size,frame=piece.size,piece.frame
  for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
   bounds((frame*(V(x,y,z)*size*.5))*scale)
  end end end
  if piece.fine or piece.name=="Plinth" or piece.name=="Capital" or piece.name=="Cornice" or piece.name=="Side cornice" then continue end
  if piece.name=="Gutter" then
   frame-=V(0,.115,.405*math.sign(frame.Position.Z))
   size=V(size.X,.65,1.37)
  elseif piece.name=="Eaves" then
   frame-=V(.365*math.sign(frame.Position.X),.1125,0)
   size=V(1.26,.645,size.Z)
  end
  local pos=frame.Position*scale
  size*=scale
  local trim=deco(group,piece.name,pos.X,pos.Y,pos.Z,size.X,size.Y,size.Z,colour,"Metal",frame-frame.Position)
  if piece.name=="Gutter" or piece.name=="Eaves" then trim.CastShadow=false end
  if piece.name=="Shoe" then
   local pipe=deco(m,"Rainwater outlet",pos.X,1.16,pos.Z+math.sign(pos.Z)*.68,.37,.17,.4,ink,"Metal")
   pipe:AddTag("Outlet")
  end
 end
 group:SetAttribute("Fit",base*cf((bottom+top)*.5))
 group:SetAttribute("Bounds",top-bottom)
 group:SetAttribute("Finish",hex(colour))
 group:AddTag("ValleyMesh")
end
for i,row in sites do
 for j,site in row do
  local col=colors[i][j]
  local m=make("Model",lots,site,{ModelStreamingMode=E.ModelStreamingMode.Atomic})
  base=cf(Land.point(xs[j],zs[i]))*yaw(i==3 and pi or 0)
  if i==1 then shop(m,i,j,site,col) else house(m,i,j,site,col) end
  local s=houseSpecs[site]
  local hw=s and s.w/2 or 22
  local hd=s and s.d/2 or 20
  opening.polish.lot(field,details,base,site,i,j,hw,hd,s)
  -- Emergency placards stay legible without district power. Put one at
  -- each entrance so an upstairs cabinet isn't a dead end from the alley.
  for _,side in {-1,1} do
   local x=side==1 and (s and s.fx or 0) or 0
   local overhang=side==1 and s and s.porch~="none"
   local y=(s and s.lift or 0)+(overhang and 8.02 or 9.68)
   local edge=overhang and (s.porch=="stoop" and 4.9 or 9.65) or .81
   local plate=deco(m,"Fuse guide",x,y,side*(hd+edge),5.7,.92,.18,ink,"Metal")
   if not overhang then deco(m,"Mount",x,y,side*(hd+.6),4.8,.68,.25,steel,"Metal") end
   local msg=s and s.upper and "FUSES   /   UPSTAIRS" or "FUSES   /   REAR"
   if site=="VINYL 45" then msg="SUPPLIES   /   TILL" end
   sign(plate,msg,amber,side==1 and "Back" or "Front").LightInfluence=.04
  end
  part(m,"Foundation",0,-1.1,0,hw*2+.36,2.18,hd*2+.36,"68645b","Concrete")
  shell(m,s,hw,hd)
  masonry(m,base,s,hw,hd)
  -- Rain stains around trim, chips exposing old layers at the foot of each facade.
  for _,side in {-1,1} do
   local px=side*(hw-1.54)
   local face=hd+.528
   local gap=(s and s.fx or 0)+side*3.2
   deco(m,"Damp course",(side*hw+gap)/2,.48,face,hw-side*gap,.9,.04,"292a24","Rock").Transparency=.55
   -- Pair neighbouring chips, retaining the two random draws per original
   -- chip so later site placements and street details keep their seed.
   for k=1,4,2 do
    local h,fade=rng(.4,3),rng(.2,.6)
    local h2,fade2=rng(.4,3),rng(.2,.6)
    h=(h+h2)*.5
    deco(m,"Flaking paint",px-side*(k+.5)*.29,.6+h/2,face+.034,.51,h,.04,k==1 and "3f4032" or "635949","Wood",roll(side*.033)).Transparency=(fade+fade2)*.5
   end
   deco(m,"Runoff",px,8.4,face+.02,.37,6.7,.045,"23241e","Concrete").Transparency=.63
  end
 end
end

base=cf()
local marks,nav=persistent("Marks"),persistent("Nav")
local function marker(parent,name,pos)
 local p=deco(parent,name,0,0,0,.4,.4,.4,ink)
 p.CFrame=cf(pos)
 p.CastShadow=false
 p.Transparency=1
 return p
end
local stop=Land.point(-50,234)
local spawnAt=Land.point(-26,180)
do
 -- The first amber box faces the spawn aisle, between a tree and the path behind 6 Willow.
 base=cf(Land.point(-38,171))*yaw(.58)
 opening.feeder(base)
 local panel=electricity(boxes,"South Feeder",0,0,1,false)
 panel:SetAttribute("Lot",base.Position)
 base=cf()
end
marker(marks,"PlayerSpawn",spawnAt+V(0,3.4,0))
marker(marks,"KeeperStart",Land.point(-232,40)+V(0,3.1,0))
marker(marks,"BusStop",stop+V(18,3.1,-13))
local rows,avenues=Land.crossings,Land.lanes
local nodes={}
local paving={}
-- Sample the uppermost paving at tight junctions (especially where the
-- sloping paths cross the camber), with clearance for the agent radius.
local function paved(p)
 local y=-math.huge
 for _,lane in paving do
  local cf0=lane.CFrame
  local q=cf0:PointToObjectSpace(p)
  local h=(lane.Size.Y*.5-q.Y)/cf0.UpVector.Y
  local localPos=cf0:PointToObjectSpace(p+V(0,h,0))
  if math.abs(localPos.X)<lane.Size.X*.5+1.8 and math.abs(localPos.Z)<lane.Size.Z*.5+1.8 then
   y=math.max(y,p.Y+h+.25)
  end
 end
 return if y==-math.huge then p else V(p.X,y,p.Z)
end
local function streetNode(p,kind)
 for _,existing in nodes do if (existing-p).Magnitude<3 then return end end
 table.insert(nodes,p)
 local mark=marker(nav,"Street",p+V(0,3.1,0))
 if kind then mark:SetAttribute(kind,true) end
end
local function along(line,amount,axis)
 for j=2,#line do
  local a,b=line[j-1],line[j]
  if b[axis]>=amount then
   return a:Lerp(b,(amount-a[axis])/(b[axis]-a[axis])),math.atan2(b.X-a.X,b.Z-a.Z)
  end
 end
 error("Beyond street end")
end
-- Split the centreline at changes in grade. Every deck, lane marking,
-- reflection and pathfinding point follows the same inclined frame.
local function road(line,width,offset,cross)
 local sequence=0
 for j=2,#line do
  local from,to=line[j-1],line[j]
  local bridge=cross and j==4
  local pieces=bridge and 1 or math.ceil((to-from).Magnitude/26)
  local a=from
  local shoulders={}
  for k=1,pieces do
   sequence+=1
   local q=from:Lerp(to,k/pieces)
   local b=V(q.X,Land.grade(q.X,q.Z),q.Z)
   local length=(b-a).Magnitude
   local links=math.ceil(length/20)
   for t=0,links do streetNode(a:Lerp(b,t/links),bridge and "Bridge" or nil) end
   base=C.lookAt((a+b)*.5,b)
   local y=.086+offset+.006*(sequence%2)
   local h=bridge and .76 or 1.76
   local lane=part(streets,bridge and "Bridge" or "Blacktop",0,y-h/2,0,width,h,length+1.2,bridge and "505960" or "343a3c",bridge and "Metal" or "Asphalt")
   lane.Reflectance=.19
   table.insert(paving,lane)
   for _,s in {-1,1} do
    -- Only the paint spans paving joints. Restart on every bend or grade
    -- change, keeping the stripe above both phases of the .006 camber.
    local stripe=shoulders[s]
    if stripe and (stripe.CFrame.LookVector-base.LookVector).Magnitude<.00001 then
     stripe.Size+=V(0,0,length)
     stripe.CFrame+=base.LookVector*(length*.5)
    else
     shoulders[s]=deco(streets,"Shoulder",s*(width*.5-1.2),.108+offset,0,.18,.027,length-.3,"aaa591","Concrete")
    end
    if bridge then
     local x=s*(width*.5-.37)
     deco(streets,"Bridge standard",x,4.06,s*18,.38,8.1,.38,"4b5047","Metal")
     local globe=deco(streets,"Bridge lantern",x,8.55,s*18,.95,1.7,.95,"eabab0","Neon")
     lamp(globe,"efb273",1.08,25)
     deco(streets,"Cap",x,9.54,s*18,1.29,.16,1.29,steel,"Metal")
     part(streets,"Parapet",x,y+.39,0,.84,.8,length-16,"777b74","Concrete")
     deco(streets,"Plate girder",x,y-.88,0,.69,1.46,length,"523f35","CorrodedMetal")
     for n=-2,2 do deco(streets,"Stanchion",x,1.77,n*10,.38,2.65,.42,steel,"Metal") end
     for _,z in {-18,18} do
      part(streets,"Abutment",x*.67,-2.84,z,5.3,5.72,3.2,"665f53","Rock")
     end
     for _,e in {1.57,2.86} do deco(streets,"Guard rail",x,e,0,.32,.26,length-1,steel,"Metal") end
    end
   end
   for z=-length/2+length/(2*links),length/2,length/links do
    if width>=16 then
     local stripe=deco(streets,"Stripe",0,y+.028,z,.33,.026,math.min(6,length*.54),"b69756","Concrete")
     stripe.Transparency=rng(.16,.47)
    end
    local x=choose({-1,1})*rng(width*.15,width*.34)
    local puddle=deco(streets,"Standing water",x,y+.012,z,rng(1.6,4.8),.055,rng(3.7,8),"22313a","SmoothPlastic",yaw(rng(-.5,.5)),"Ball")
    puddle.Reflectance=.39
    puddle.Transparency=.17
    puddle:AddTag("Puddle")
   end
   a=b
  end
 end
end
for _,line in rows do road(line,23,0,true) end
for i,line in avenues do road(line,i==2 and 11 or 21,.015) end
for _,line in Land.spurs do road(line,16,.035) end
require("./assets/castle")(town,part,make,marker,lamp,Land)
for _,u in {-144,-80,80,144} do
 for i,z in zs do
  local x=u+Land.shift(z)
  local route={along(rows[i],u+Land.shift(rows[i][3].Z),"X")}
  route[2]=Land.point(u,z-38)
  route[3]=Land.point(u,z+38)
  route[4]=along(rows[i+1],u+Land.shift(rows[i+1][3].Z),"X")
  for j=2,4 do
   local a,b=route[j-1],route[j]
   local n=math.ceil((b-a).Magnitude/19)
   for k=0,n do
    local p=a:Lerp(b,k/n)
    streetNode(paved(V(p.X,Land.grade(p.X,p.Z),p.Z)))
   end
  end
  base=cf(x,Land.grade(x,z)-.035,z)
  part(streets,"Cinder path",0,-.39,0,3.2,1,77,"60584c","Pebble")
 end
end
for _,z in zs do
 -- Connect the west approach at the edge of the paved lane. Keep the
 -- east landing in the open strip between the meander and the nearest wall.
 local mid=Land.channel(z)
 local west=Land.shift(z)-14.5
 local east=math.min(mid+17,Land.shift(z)+21.75)
 streetNode(paved(V(west,Land.grade(west,z),z)))
 streetNode(V(mid,Land.height(mid,z),z),"Ford")
 streetNode(V(east,Land.height(east,z),z))
end
base=cf(stop)
part(streets,"Lay-by",-6,-.58,-5,61,1.26,26,"383d3d","Asphalt")
local function tree(x,z,s,evergreen,distant)
 base=ground(x,z)*yaw(rng(0,pi*2))
 local m=woods
 if evergreen then
  local key=rng(0,1)>.48 and "Spruce1" or "Spruce2"
  local crown=make("Model",woods,key,{ModelStreamingMode=E.ModelStreamingMode.Atomic})
  if not distant then
   part(m,"Bark",0,5*s,0,15*s,1.34*s,1.34*s,"463b32","Wood",roll(pi/2),false,"Cylinder")
  end
  local green=choose({"283e35","243c34","32483c","1c3732","284438"})
  crown:SetAttribute("Fit",base*cf(0,15.2*s,0))
  crown:SetAttribute("Bounds",V(rng(13,18)*s,32*s,rng(13,18)*s))
  crown:SetAttribute("Finish",hex(green))
  crown:AddTag("ValleyMesh")
  -- The spruce mesh has its own trunk. Outside the perimeter, extend the
  -- fallback down to the hillside. Inside, retain every solid trunk and
  -- the original lower bough, combining only the two upper lobes.
  local function tier(y,h,w,a)
   local r=w*s
   local fir=deco(crown,"Fir",math.sin(a)*r*.085,y*s,math.cos(a)*r*.085,r,h*s,r*.8,green,"LeafyGrass",ang(.14,a,-.13),"Ball")
   fir.CastShadow=not distant
  end
  if distant then
   tier(15,33.5,11.16,2.4)
  else
   tier(5+21*.68/2.68,14,19-14*.68/2.68,2.4)
   tier(21.7,22.6,9.17,4.8)
  end
  return
 end
 part(m,"Bark",0,5.4*s,0,13.3*s,1.42*s,1.42*s,"493936","Wood",roll(pi/2),false,"Cylinder")
 do
  -- A split crown and bare twigs make a readable silhouette in ground fog.
  for j=0,3 do
   local f=pi*(j/2+rng(-.16,.16))
   local out=V(math.sin(f),0,math.cos(f))
   local fork=(out*rng(2,4)+V(0,rng(10,14),0))*s
   local twig=fork+(out*rng(2,5)+V(0,rng(3,8),0))*s
   beam(m,"Fork",V(0,(6+j)*s,0),fork,.73*s,"39302b")
   beam(m,"Bough",fork,twig,.36*s,"392f2b")
   if j%2==0 then beam(m,"Twig",fork:Lerp(twig,.61),twig+V(-out.Z*2,2,out.X*2)*s,.155*s,"3a3633") end
  end
  beam(m,"Snag",V(0,11*s,0),V(-1,18,1)*s,.63*s,"3b312a")
 end
end
local wayColor={"ffac58","7ae0cf","b6a2ff"}
local function streetlight(x,z,a,i)
 base=ground(x,z)*yaw(a)
 part(streets,"Post",0,8,0,.49,16,.49,ink,"Metal")
 deco(streets,"Pedestal",0,1.46,0,1.14,2.92,1.14,steel,"Metal")
 -- Count the reflective bands even when the district is dark.
 for k=1,i do deco(streets,"Route band",0,4.6+k*.42,0,.57,.21,.57,wayColor[i],"Neon") end
 beam(streets,"Bracket",V(0,13,0),V(0,16,4),.42,ink,"Metal")
 deco(streets,"Arm",0,16,3,.48,.49,6.5,ink,"Metal")
 deco(streets,"Hood",0,15.87,6,2.2,.76,3.9,steel,"Metal")
 local bulb=zone(deco(lights,"Street lamp",0,15.38,6,1.71,.34,3.5,"ffdc99","Neon"),i)
 lamp(bulb,"ffd394",3.35,43).Shadows=true
end
local function fence(x,z,length,rotation)
 base=ground(x,z)*yaw(rotation)
 part(streets,"Fence",0,1.86,0,length,3.7,.5,"79604e","WoodPlanks")
 for k=-length/2,length/2,9 do deco(streets,"Picket",k,2,0,.86,4.48,.88,"b69269","Wood") end
 deco(streets,"Rail",0,3.73,0,length+.3,.26,.78,oak,"Wood")
end
for i,z in zs do
 for _,x in xs do
  local lot=cf(Land.point(x,z))*yaw(i==3 and pi or 0)
  base=lot
  for _,s in {-1,1} do
   part(streets,"Sidewalk",0,-.42,s*43,51,1,6,"787775","Concrete")
   for k=-1,1 do deco(streets,"Joint",k*12.75,.086,s*43,.07,.018,5.98,steel) end
  end
  if i>1 then
   part(streets,"Letterbox",6,1.8,37,.43,3.6,.43,wood,"Wood")
   deco(streets,"Mail",6,4,37,1.46,1.32,2.52,ink,"Metal")
   deco(streets,"Flag",6.81,4.6,37.5,.16,1.19,.58,red,"Metal")
   table.insert(outdoors,base*cf(6,4.66,37))
   fence(x+Land.shift(z)-15,z+(i==3 and 34 or -34),18,0)
  else
   part(streets,"Paving",0,-.37,30.5,50,1,19,"817f79","Concrete")
   part(streets,"Bench",12,1.19,37,9,2.23,2.44,wood,"WoodPlanks")
   deco(streets,"Seat back",12,3.1,36,9,2,.52,wood,"Wood")
   table.insert(outdoors,base*cf(10,2.305,37))
   part(streets,"Bin",-12,1.9,37,2.64,3.8,2.64,"314445","DiamondPlate")
  end
  for _,s in {-1,1} do
   local a=lot*V(s*21,0,s*32)
   tree(a.X,a.Z,rng(.81,1.37))
  end
 end
 for j,line in avenues do
  for _,s in {-1,1} do
   local p,a=along(line,z+s*26,"Z")
   local side=j==2 and -1 or s
   local c=cf(p)*yaw(a)*V((j==2 and 7 or 14)*side,0,0)
   streetlight(c.X,c.Z,a-side*pi/2,i)
  end
 end
end
for i,line in rows do
 for _,u in {-163,-55,48,155} do
  local p,a=along(line,u+Land.shift(line[3].Z),"X")
  local side=u>0 and 1 or -1
  local c=cf(p)*yaw(a)*V(side*14,0,0)
  streetlight(c.X,c.Z,a-side*pi/2,math.min(i,3))
 end
 for _,j in {1,3,6} do
  local p=line[j]
  local _,a=along(line,p.X,"X")
  base=cf(p)*yaw(a-pi/2)
  for k=-4,4 do deco(streets,"Crosswalk",j==6 and -16 or 16,.16,k*2.56,5.5,.043,1.2,"968f7d","Concrete") end
  -- The south curb keeps the Willow sign out of the shot looking north from the bus.
  local curb=i==4 and j==3 and 15 or -15
  deco(streets,"Street post",-15,5,curb,.3,10,.3,steel,"Metal")
  local name=({"NORTH RIDGE","MARKET ST","JUNIPER RD","WILLOW ST"})[i]
  local blade=deco(streets,"Street blade",-15,9.2,curb,8.5,1.69,.32,"26403b","Metal")
  sign(blade,name,ivory)
  sign(blade,name,ivory,"Front")
 end
end
local boundary=Land.outline
for i,a in boundary do
 local b=boundary[i%#boundary+1]
 local v=b-a
 local len=v.Magnitude
 local edge=cf((a+b)*.5)*yaw(math.atan2(v.X,v.Z))
 base=edge
 local limit=part(woods,"Perimeter",0,58,0,2,155,len+4,ink)
 limit.Transparency=1
 limit.CastShadow=false
 local cuts=math.ceil(len/14)
 for j=1,cuts do
  local z=len*((j-.5)/cuts-.5)
  local p=edge*V(rng(-3,5),0,z+rng(-2,2))
  tree(p.X,p.Z,rng(1.2,2.25),true)
  if j%2==0 then
   p=edge*V(rng(14,22),0,z+5)
   tree(p.X,p.Z,rng(2.14,3.08),true)
  end
  local centre=edge*V(0,0,z)
  base=edge+V(0,Land.height(centre.X,centre.Z)-edge.Y,0)
  local h=rng(4,10)
  deco(woods,"Outcrop",2,h*.17,z,12,h,len/cuts+7,choose({"333c37","31373b","3c4241"}),"Rock",ang(.21,0,rng(-.21,.21)),"Ball")
 end
end
-- Additional ranks are scenery only. Jittered spacing breaks up repeated
-- outlines as the tree line crosses the ridge and the creek.
local forestSeed=seed
for i,a in boundary do
 local b=boundary[i%#boundary+1]
 local v=b-a
 local edge=cf((a+b)*.5)*yaw(math.atan2(v.X,v.Z))
 for rank=1,3 do
  for t=-v.Magnitude*.5+7,v.Magnitude*.5,24 do
   local p=edge*V(24+rank*32+rng(-14,15),0,t+rng(-9,9))
   if Land.distance(p.X,p.Z)>5 and math.abs(p.X)<493 and math.abs(p.Z)<493 then
    tree(p.X,p.Z,rng(1.12,2.78),true,true)
   end
  end
 end
end
for _,stream in {Land.river,Land.creek} do
 for _,a in stream.points do
  if math.abs(a.Z)>307 then continue end
  for _,side in {-1,1} do
   local d=side*(stream.width+rng(-2,3))
   local x,z=a.X+(stream==Land.river and d or 0),a.Z+(stream==Land.creek and d or 0)
   local y=Land.height(x,z)
   base=cf(x,y-.16,z)*yaw(rng(0,6))
   local k=rng(.5,1.6)
   local reeds=rng(0,1)>.31
   -- Keep each clump in place. Skip submerged stones and small ones
   -- beneath the reeds. A single broader blade reads at the smallest scale.
   if y+.8*k>.16 and (not reeds or k>=.96) then
    deco(woods,"Shingle",0,0,0,3.2*k,1.22*k,2.42*k,"555752","Rock",ang(.24,0,-.31),"Ball").CastShadow=false
   end
   if reeds then
    local small=k<.96
    for j=1,small and 1 or 3,2 do
     deco(woods,"Rush",.28*j,1.04*k,0,small and .51 or .34,2.44*k,.27,"645f3a","Grass",ang(.31*j-.54,j,-.21*j),"Wedge")
    end
   end
  end
 end
end
seed=forestSeed
for _,place in {{1,57,1},{2,-98,-1},{2,122,1},{3,-154,-1},{3,71,1},{4,130,-1},{4,-78,1}} do
 local p,a=along(rows[place[1]],place[2]+Land.shift(rows[place[1]][3].Z),"X")
 local c=cf(p)*yaw(a)*V(place[3]*8,0,0)
 car(c.X,c.Z,a+rng(-.12,.12),choose({"6a3933","354755","817157","777d78"}),place[3])
end
for _,x in {-227,203} do car(x+Land.shift(7),7,0,"505f6f",1) end
-- A trail of abandoned things. Keep them off pathfinding and interaction rays.
local debris=folder(town,"Remains")
local function crow(x,y,z,a)
 local save=base
 base*=cf(x,y,z)*yaw(a)
 deco(debris,"Crow",0,.52,0,.55,.76,1.26,"12151a","Fabric",ang(-.4,0,0),"Ball")
 deco(debris,"Head",0,.99,.47,.52,.54,.55,"111418","Fabric",nil,"Ball")
 deco(debris,"Bill",0,.99,.87,.18,.16,.41,"292d32","Slate",nil,"Wedge")
 deco(debris,"Tail",0,.28,-.69,.36,.12,.94,"0d1114","Fabric",ang(-.34,0,0))
 for _,s in {-1,1} do deco(debris,"Claw",s*.13,.13,0,.056,.29,.061,ink,"Wood") end
 base=save
end
local function missing(x,z,a,id)
 base=ground(x,z)*yaw(a)*roll(rng(-.055,.055))
 local paper=deco(debris,"Weathered notice",0,5.4,0,2.25,3.21,.05,"b8aa8b","Fabric")
 local poster=make("SurfaceGui",paper,"Notice",{Face=E.NormalId.Back,CanvasSize=rb.Vector2.new(240,340),LightInfluence=.85,MaxDistance=42})
 local function stamp(x0,y0,w,h,col,str)
  local o=make(str and "TextLabel" or "Frame",poster,"Ink",{Position=rb.UDim2.fromOffset(x0,y0),Size=rb.UDim2.fromOffset(w,h),BorderSizePixel=0,BackgroundColor3=hex(col)})
  if str then
   o.Text=str
   o.TextColor3=hex(col)
   o.TextScaled=true
   o.BackgroundTransparency=1
   o.FontFace=rb.Font.fromEnum(E.Font.GothamBold)
  end
  return o
 end
 stamp(7,11,226,46,"753e31","MISSING")
 stamp(11,62,218,3,"332e2b")
 stamp(52,75,136,144,"786f60")
 local function oval(x0,y0,w,h)
  make("UICorner",stamp(x0,y0,w,h,"343331"),"Round",{CornerRadius=rb.UDim.new(.5,0)})
 end
 oval(88,86,64,85)
 oval(64,161,112,57)
 stamp(104,145,32,43,"343331")
 stamp(6,224,228,34,"332e2b",({"EVAN COLE","IDA MARSH","SAM PYKE"})[id])
 stamp(11,267,218,2,"332e2b")
 stamp(12,277,216,18,"453f32","LAST SEEN   /   ROUTE 07")
 stamp(12,302,216,22,"753e31","BRIAR GLEN  •  555 0147")
end
for j,x in xs do
 missing(x+Land.shift(-145)+19.1,-124.39,0,1+j%3)
 base=cf(Land.point(x,-145))
 if j%2==0 then
  crow(12,4.12,36,.6*j)
  crow(14,4.12,36,.8*j)
 end
end
for j,p in {{-37,-30},{52,106},{154,43},{-124,98},{-163,-182},{101,-102}} do
 base=cf(Land.point(p[1],p[2]))*yaw(j*2.4)
 deco(debris,"Overturned bin",0,1.21,0,3.5,2.42,2.42,"455051","CorrodedMetal",nil,"Cylinder")
 deco(debris,"Open rim",1.76,1.21,0,.06,2.15,2.15,"151a1c","Metal",nil,"Cylinder")
 deco(debris,"Lid",3.5,.17,2,.27,2.68,2.68,steel,"Metal",roll(pi/2),"Cylinder")
 for k=1,4 do
  deco(debris,"Refuse",rng(1.8,6),.12,rng(-2,2),.63,.15,.84,choose({"887e6f","736753","3c443d"}),"Fabric",yaw(k))
 end
 if j%2==1 then crow(0,2.4,0,j) end
end
for _,p in {{-49,-312,-.53},{344,24,-1.29}} do
 base=cf(Land.point(p[1],p[2]))*yaw(p[3])
 for _,s in {-1,1} do part(debris,"Bollard",s*6,1.8,0,.61,3.6,.6,wood,"Wood") end
 sign(deco(debris,"Closure",0,2.63,0,14,1.84,.36,"8b5323","WoodPlanks"),"ROAD CLOSED",ivory)
 crow(-3.4,3.55,0,.18)
end
-- Substations and district silhouettes
local masts=persistent("Masts")
-- Keep the loose supplies on low service cases on the uneven riverbank.
local function serviceCase(x,z)
 deco(streets,"Service case",x,-.22,z,1.84,1.24,1.47,"424d4c","Metal")
 deco(streets,"Case lid",x,.45,z,1.9,.1,1.51,"7d805e","Metal")
 deco(streets,"Clasp",x,.28,z+.76,.27,.36,.07,amber,"Metal")
 return base*cf(x,.5,z)
end
for i,z in zs do
 local x=({-31,29,-31})[i]
 base=cf(Land.point(x,z+({-37,-40,-40})[i]))*yaw(pi)
 local name=({"Market","Juniper","Willow"})[i]
 part(masts,"Relay plinth",0,3.92,0,10,7.82,4.2,steel,"DiamondPlate")
 table.insert(outdoors,i==1 and serviceCase(3.6,3.2) or base*cf(3.6,.5,3.2))
 local board=deco(masts,"Relay sign",0,8.75,0,13,2.1,4.33,ink)
 for _,face in {"Back","Front"} do
  sign(board,string.upper(name).."   /   0"..i,wayColor[i],face).LightInfluence=.08
 end
 -- A marquee star, a radio aerial and a water tank above the roofline.
 -- The separate red/green status beacons still belong to the circuit.
 local hue=wayColor[i]
 deco(masts,"Crossbeam",0,24,0,10,.5,1,steel,"Metal")
 if i==1 then
  for k=0,9 do
   local function point(n)
    local r=n%2==0 and 7 or 3.16
    return V(r*math.sin(n*pi/5),30+r*math.cos(n*pi/5),0)
   end
   beam(masts,"Market star",point(k),point(k+1),.58,hue,"Neon")
  end
 elseif i==2 then
  for _,s in {-1,1} do
   beam(masts,"Aerial",V(4*s,24,0),V(0,39,0),.41,steel,"Metal")
   for j=1,3 do
    local r=j*1.4
    for n=-3,2 do
     local function point(k) return V(s*(2+r*math.cos(k*.31)),33+r*math.sin(k*.31),0) end
     beam(masts,"Radio wave",point(n),point(n+1),.32,hue,"Neon")
    end
   end
  end
 else
  deco(masts,"Cistern",0,29,0,9.6,11,11,"564e4d","Metal",roll(pi/2),"Cylinder")
  for _,y in {25,32} do deco(masts,"Tank stripe",0,y,0,.48,11.3,11.3,hue,"Neon",roll(pi/2),"Cylinder") end
  for k=0,3 do deco(masts,"Cistern cap",0,34+k*.72,0,.78,13-k*3,13-k*3,steel,"Metal",roll(pi/2),"Cylinder") end
 end
 lamp(deco(masts,"District light",0,24.5,0,.83,1.42,1.25,hue,"Neon"),hue,1.5,19)
 electricity(relays,name,0,2.78,i,true)
 for _,s in {-1,1} do
  part(masts,"Mast",s*4,13,0,.58,26,.58,steel,"Metal")
  local b=zone(deco(masts,"Mast beacon",s*4,26,0,.77,1.64,.77,red,"Neon"),i)
  lamp(b,red,1.8,11)
 end
 for k=1,4 do beam(masts,"Truss",V(-4,9+k*3,0),V(4,12+k*3,0),.32,steel,"Metal") end
end
base=cf(Land.point(242,-145))
part(streets,"Clock tower",0,20,0,21,40,21,"754638","Brick")
table.insert(outdoors,serviceCase(-11.6,4))
for k=0,3 do
 base=cf(Land.point(242,-145))*yaw(k*pi/2)
 lamp(deco(streets,"Clock",0,32,10.72,.66,12,12,"ffc774","Neon",yaw(pi/2),"Cylinder"),amber,1.1,13,1)
 beam(streets,"Minute",V(0,32,11.12),V(3.45,28.6,11.12),.49,ink)
 beam(streets,"Hour",V(0,32,11.12),V(-1.56,34.67,11.12),.66,ink)
 for j=1,12,3 do deco(streets,"Tick",5*math.sin(j*pi/6),32+5*math.cos(j*pi/6),11.11,.25,.95,.17,ink,nil,roll(-j*pi/6)) end
end
for i=0,5 do deco(streets,"Spire",0,41+i*2.6,0,26-i*4,2.66,26-i*4,ink,"Slate") end
base=cf(Land.point(242,141))
for _,a in {-1,1} do for _,b in {-1,1} do part(streets,"Tank legs",a*8,16,b*8,1.38,32,1.38,steel,"Metal") end end
for k=0,3 do
 base=cf(Land.point(242,141))*yaw(k*pi/2)
 beam(streets,"Bracing",V(-8,4,8),V(8,32,8),.7,steel,"Metal")
 beam(streets,"Bracing",V(8,4,8),V(-8,32,8),.7,steel,"Metal")
end
base=cf(Land.point(242,141))
deco(streets,"Water tank",0,40,0,18,27,27,"92705b","Metal",roll(pi/2),"Cylinder")
for k=0,2 do deco(streets,"Tank band",0,32+8*k,0,1.3,28,28,steel,"Metal",roll(pi/2),"Cylinder") end
sign(deco(streets,"Town",0,40,13,19,4,.7,ink),"BRIAR GLEN",ivory)
local tankSpot=serviceCase(-10,-10)
for k=1,3 do for j=-3,3 do
 base=cf(Land.point(-230-8*k,j*10))
 part(streets,"Memorial",0,2,0,3.9,4,1.34,"827f79","Slate")
 deco(streets,"Arch",0,3.79,0,1.36,3.94,3.94,"827f79","Slate",yaw(pi/2),"Cylinder")
end end
-- Cemetery groundskeeper's shed (outdoor hiding place) and Hunter spawn.
base=cf(Land.point(-247,46))
local yard=make("Model",streets,"Groundskeeper")
shed(yard,0,0,yaw(pi))
local cemeterySpot=serviceCase(0,5.5)
base=cf()

-- Southbound bus with boarding point facing the approaching players.
base=cf(stop)
local yellow="d39236"
local body=part(bus,"Coach",0,3.38,0,42,4.96,11,yellow,"Metal")
bus.PrimaryPart=body
opening.parked(bus,base)
part(bus,"Cabin",0,8.21,0,42,5.1,11,"213548","Glass")
deco(bus,"Roof",0,10.88,0,42.5,.62,11.54,ivory,"Metal")
for _,a in {-1,1} do
 for k=-5,5,2 do deco(bus,"Pillar",k*4,8.03,a*5.59,.46,5.2,.36,yellow,"Metal") end
 for k=1,2 do deco(bus,"Stripe",0,3.4+k*.86,a*5.58,42,.37,.25,ink,"Metal") end
 for _,b in {-1,1} do
  deco(bus,"Tyre",a*13,2.44,b*5.52,1.33,4.88,4.88,ink,"Rubber",yaw(pi/2),"Cylinder")
  local l=deco(bus,"Light",a*21.11,3.22,b*3.81,.36,1.2,1.4,a==1 and ivory or red,"Neon")
  lamp(l,a==1 and ivory or red,1.3,13)
 end
end
local step=deco(bus,"Board",18,5,-5.85,5.24,9.92,.45,ink,"Metal")
for k=-1,1,2 do deco(bus,"Pane",18+k*1.21,6,-6.12,2.11,7.48,.23,"49616a","Glass") end
sign(deco(bus,"Route",0,8.34,-5.97,21,3.29,.44,ink,"Metal"),"07   /   LAST BUS",amber,"Front")
prompt(step,"Board bus","Route 07",1,12).Enabled=false
base=cf(stop-V(0,0,234))
part(streets,"Stop",26,6,228,.5,12,.5,steel,"Metal")
sign(deco(streets,"Stop sign",26,10.8,228,6.4,4.61,.48,"215967","Metal"),"BUS   07",ivory,"Front")
lamp(deco(streets,"Bus beacon",26,13.5,228,1.1,1.1,1.1,mint,"Neon"),mint,1.7,15)
-- Depot waiting room: everyone gathers here during the lobby, looking out at Route 07.
-- Set the platform above the crown of the curved roadway and the rising ground behind it.
base=cf(69,6.8,235)
local lobby=persistent("Lobby")
part(lobby,"Floor",0,.15,0,48,.3,26,"524c45","WoodPlanks")
-- A flush neon rim around each boarding bay. The server uses the outer discs as the join volumes.
do
 local bays=folder(lobby,"Bays")
 for i,tint in {mint,amber} do
  local x=(i*2-3)*6.3
  local pad=deco(bays,tostring(i),x,.321,-2.9,.04,8.4,8.4,tint,"Neon",roll(pi/2),"Cylinder")
  deco(pad,"Inlay",x,.353,-2.9,.04,7.92,7.92,"203037","Metal",roll(pi/2),"Cylinder")
  for side=-1,1,2 do
   deco(pad,"Chevron",x+side*.48,.39,-.42,1.18,.04,.18,tint,"Neon",yaw(-side*.53))
  end
  local panel=deco(pad,"Board",x,8.8,-8.3,8,2.1,.24,ink,"Metal")
  deco(pad,"Stripe",x,9.9,-8.3,8,.1,.25,tint,"Neon")
  local face=sign(panel,"BAY 0"..i.."   •   WALK IN",tint)
  face.LightInfluence=.1
  face.MaxDistance=28
 end
end
opening.polish.terminal(lobby,base,lamp)
opening.polish.expedition(field,Land)
require("./assets/expansion")(town,rep,persistent("Expansion"),make,sign,Land)
base=cf()

-- Pickups ------------------------------------------------------------------------------------------------------
local function pickup(parent,name,c,size,col,mat,action,objectText,shape)
 local p=make("Part",parent,name,{Anchored=true,CanCollide=false,CanTouch=false,CanQuery=true,CastShadow=false,Size=size,CFrame=c,Color=hex(col),Material=E.Material[mat]})
 if shape then p.Shape=E.PartType[shape] end
 prompt(p,action,objectText,.2,8)
 return p
end
-- Keys: one per lock, placed on a surface in an unlocked building; the other candidate surfaces become KeySpots.
for id,homes in keyHomes do
 local first=true
 for _,site in homes do
  local c=surfaces[site] and surfaces[site][1]
  assert(c and not locks[site],"key spot "..site)
  if first then
   local k=pickup(keysF,id.." key",c*cf(0,.1,0),V(1.3,.2,.45),"e2bb63","Neon","Take key",id.." key")
   local beacon=make("Attachment",k,"Beacon",{Position=V(0,.48,0)})
   make("PointLight",beacon,"Glow",{Color=hex("ffbf62"),Range=10,Brightness=1.72,Shadows=false})
   k:SetAttribute("KeyId",id)
   first=false
  else
   make("Part",keySpotsF,id.." spot",{Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,Transparency=1,Size=V(1,.2,1),CFrame=c*cf(0,.1,0)}):SetAttribute("KeyId",id)
  end
 end
end
-- Batteries: about 14, spread over every district and a few outdoor spots.
local pool={}
for _,site in {"FABLE BOOKS","MOTH CAFE","VINYL 45","13 Juniper","15 Juniper","21 Juniper","4 Willow","8 Willow"} do
 local list=surfaces[site]
 table.insert(pool,list[#list]*(#list==1 and cf(1.8,0,0) or cf()))
end
for _,k in {2,9,16,19,22} do table.insert(pool,outdoors[k]) end
table.insert(pool,tankSpot)
for k=1,math.min(14,#pool) do
 pickup(batteriesF,"Battery",pool[k]*cf(0,.75,0)*roll(pi/2),V(1.5,.6,.6),"e7c84a","Neon","Take battery","Battery","Cylinder")
end
-- Walkie-talkies: four, one per area of town.
for _,c in {surfaces["NIGHT OWL"][1]*cf(1.6,0,0),surfaces["11 Juniper"][#surfaces["11 Juniper"]],surfaces["10 Willow"][#surfaces["10 Willow"]],cemeterySpot} do
 pickup(walkiesF,"Walkie-talkie",c*cf(0,.75,0),V(.7,1.5,.4),"3d5a46","Neon","Take walkie","Walkie-talkie")
end

-- Castle gameplay hookups (pass 5, lead): Astra's castle (town.Castle) leaves invisible Slots. Each RoomDoor / KeyDoor
-- gets a door like the houses' (town.Doors, Panel attr Room) plus a Bolt prompt used from inside the room; BusKey gets
-- the bus key (Persistent "Bus Key" model, so the HUD guide can find it from anywhere).
do
 local castle=town:FindFirstChild("Castle")
 local slots=castle and castle:FindFirstChild("Slots")
 if slots then
  local keyModel=persistent("Bus Key")
  for _,slot in slots:GetChildren() do
   local kind=slot.Name
   if kind=="RoomDoor" or kind=="KeyDoor" then
    local room=slot:GetAttribute("Room") or "Room"
    local save=base
    base=slot.CFrame
    local m=door(0,0,0,room,0)
    base=save
    local panel=m.Panel
    panel:SetAttribute("Room",room)
    panel:SetAttribute("Floor",slot:GetAttribute("Floor") or 1)
    if kind=="KeyDoor" then panel:SetAttribute("KeyRoom",true) end
    -- The bolt: iron bar on the room side.
    local bar=make("Part",m,"Bolt bar",{Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,Size=V(1.6,.22,.22),
     CFrame=slot.CFrame*cf(-1.4,4.9,-.36),Color=hex("3b3f44"),Material=E.Material.Metal})
    bar:SetAttribute("Bar",true)
    make("ProximityPrompt",panel,"Bolt",{ObjectText=room,ActionText="Bolt door",MaxActivationDistance=7,HoldDuration=.15,
     RequiresLineOfSight=false,KeyboardKeyCode=E.KeyCode.F,GamepadKeyCode=E.KeyCode.ButtonY,UIOffset=rb.Vector2.new(0,60)})
   elseif kind=="BusKey" then
    local k=pickup(keyModel,"Bus key",slot.CFrame*cf(0,.2,0),V(1.9,.28,.7),"ffd36b","Neon","Take bus key","Bus key")
    make("PointLight",k,"Glint",{Color=hex("ffd36b"),Range=9,Brightness=1.2,Shadows=false})
    k:SetAttribute("Home",slot.CFrame*cf(0,.2,0))
   end
  end
 end
end

make("SpawnLocation",world,"Arrival",{Anchored=true,Size=V(6,1,6),CFrame=cf(spawnAt+V(0,-.46,7)),Transparency=1,CanCollide=false,Duration=0,Neutral=true})
local state=folder(rep,"Night")
make("RemoteEvent",state,"Signal")
for _,entry in {{"ServerScriptService","Script","Rounds"},{"ServerScriptService","ModuleScript","Keeper"},{"Client","LocalScript","Nightfall"},{"ReplicatedStorage","ModuleScript","Score"},{"ReplicatedStorage","ModuleScript","Effigy"}} do
 local path="src/"..entry[3]..".luau"
 if fs.isFile(path) then make(entry[2],entry[1]=="Client" and scripts or game:GetService(entry[1]),entry[3],{Source=fs.readFile(path)}) end
end
-- Extra scripts by folder: src/shared -> ReplicatedStorage, src/server -> ServerScriptService, src/client -> StarterPlayerScripts.
-- Name.server.luau -> Script, Name.client.luau -> LocalScript, Name.luau -> ModuleScript.
for dir,parent in {shared=game:GetService("ReplicatedStorage"),server=game:GetService("ServerScriptService"),client=scripts} do
 local folderPath="src/"..dir
 if fs.isDir(folderPath) then
  for _,file in fs.readDir(folderPath) do
   local name,kind=file:match("^(.-)%.server%.luau$"),"Script"
   if not name then name,kind=file:match("^(.-)%.client%.luau$"),"LocalScript" end
   if not name then name,kind=file:match("^(.+)%.luau$"),"ModuleScript" end
   if name then make(kind,parent,name,{Source=fs.readFile(folderPath.."/"..file)}) end
  end
 end
end
-- Proximity chat (ChatRange.server) needs the modern chat system; ChatVersion is not writable at runtime.
game:GetService("TextChatService").ChatVersion=E.ChatVersion.TextChatService
local data=rb.serializePlace(game)
-- Optional output name: `lune run build LastBus_A.rbxl` (defaults to LastBus.rbxl).
local out=require("@lune/process").args[1] or "LastBus.rbxl"
fs.writeFile(out,data)
local count,lightsN,parts=0,0,0
for _,o in world:GetDescendants() do
 count+=1
 if o:IsA("Light") then lightsN+=1 elseif o:IsA("BasePart") then parts+=1 end
end
print("Last Bus",count,"instances",parts,"parts",lightsN,"lights",#hidesF:GetChildren(),"hides",#batteriesF:GetChildren(),"batteries",#keysF:GetChildren(),"keys",#walkiesF:GetChildren(),"walkies",#data,"bytes")
