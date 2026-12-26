-- The old municipal line. All static geometry is authored here, never rebuilt on a client.
local rb=require("@lune/roblox")
local V,C,A,E=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles,rb.Enum
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local function roll(a) return A(0,0,a) end
local ink,iron,cream,gold,teal,ice,red="111d26","414c54","eadcb9","ffb95e","275754","81efda","cd4a3a"
local function box(parent,pose)
 return function(name,x,y,z,w,h,d,col,mat,rot,shape,solid)
  local p=rb.Instance.new(shape=="Wedge" and "WedgePart" or "Part")
  p.Name=name p.Size=V(w,h,d) p.Anchored=true
  p.CFrame=pose*C(x,y,z)*(rot or C())
  p.CanCollide=solid==true p.CanTouch=false p.CanQuery=p.CanCollide
  p.CastShadow=solid or math.min(w,h,d)>.39
  p.Color=rb.Color3.fromHex(col or ink)
  p.Material=E.Material[mat or "Metal"]
  if mat=="Concrete" or mat=="Brick" then p.MaterialVariant="Glen "..mat end
  if shape and shape~="Wedge" then p.Shape=E.PartType[shape] end
  p.Parent=parent
  return p
 end
end
local function solid(b,...) -- a rectangular collision solid
 local p=b(...) p.CanCollide=true p.CanQuery=true p.CastShadow=true return p
end
local function marker(parent,name,pose,size)
 local v=size or V(.2,.2,.2)
 local p=box(parent,pose)(name,0,0,0,v.X,v.Y,v.Z)
 p.Transparency=1 p.CastShadow=false
 return p
end
local function shade(parent,tint,brightness,range,on)
 local l=rb.Instance.new("PointLight") l.Name="Glow" l.Color=rb.Color3.fromHex(tint)
 l.Range=range l.Brightness=brightness l.Enabled=on~=false l.Shadows=false l.Parent=parent return l
end
local function use(p,action,what,distance,hold)
 local u=rb.Instance.new("ProximityPrompt") u.Name="Use"
 u.ActionText=action u.ObjectText=what u.KeyboardKeyCode=E.KeyCode.E u.GamepadKeyCode=E.KeyCode.ButtonX
 u.RequiresLineOfSight=false u.MaxActivationDistance=distance or 7 u.HoldDuration=hold or .25 u.Parent=p
 p.CanQuery=true
 return p
end
local function rig(parent,name,cf)
 local m=rb.Instance.new("Model") m.Name=name m.Parent=parent
 m.PrimaryPart=marker(m,"Pivot",cf)
 return m,box(m,cf)
end
local function limb(b,a,z,r,c)
 local mid=(a+z)/2
 return b("Joint",mid.X,mid.Y,mid.Z,r,r,(a-z).Magnitude+r*.68,c,"SmoothPlastic",rb.CFrame.lookAt(V(),z-a),"Ball")
end
local function visitor(parent,pose,dummy)
 local m,b=rig(parent,dummy and "Mannequin" or "Visitor",pose)
 local skin=dummy and "d8c3a6" or "281f1f"
 local bone=dummy and "e7d0ad" or "a89d81"
 local tall=dummy and 0 or .98
 local chest=3.99+tall
 b("Ribs",0,chest,0,1.89,2.2,.96,skin,"SmoothPlastic",A(-.12,0,0),"Ball")
 b("Waist",0,chest-1,.12,1.19,1.76,.83,skin,"SmoothPlastic",nil,"Ball")
 limb(b,V(0,chest+.6,0),V(0,chest+1.4,-.33),.55,skin)
 b("Brow",0,chest+1.69,-.47,1.12,1.37,1.14,bone,"SmoothPlastic",A(-.16,0,-.18),"Ball")
 if not dummy then
  b("Muzzle",0,chest+1.43,-1.04,.76,.62,.99,bone,"Limestone",A(-.31,0,0),"Ball")
  b("Snout",0,chest+1.33,-1.51,.43,.28,.21,"0b0d0e","SmoothPlastic",nil,"Ball")
  b("Mouth",0,chest+1.06,-1.2,.51,.24,.46,"160e0c","SmoothPlastic",nil,"Ball")
 end
 for _,s in {-1,1} do
  local knee=V(.52*s,1.52+tall*.38,-.29)
  limb(b,V(.32*s,chest-1.3,.15),knee,.59,skin)
  limb(b,knee,V(.65*s,.32,0),.4,skin)
  b("Foot",.65*s,.16,-.23,.49,.38,1,skin,"SmoothPlastic",nil,"Ball")
  local elbow=V(1.21*s,chest-1,.25)
  limb(b,V(.78*s,chest+.59,.03),elbow,.45,skin)
  local wrist=V(1.11*s,1.95,-.41)
  limb(b,elbow,wrist,.34,skin)
  b("Palm",wrist.X,1.84,-.44,.41,.54,.33,skin,"Leather",nil,"Ball")
  if not dummy then
   for k=-1,1 do limb(b,wrist+V(.13*k,-.2,0),wrist+V(.24*k,-1.03+.12*math.abs(k),-.22),.095,bone) end
   b("Ear",s*.46,chest+2.24,-.36,.32,.98,.53,bone,"Slate",roll(-s*.45),"Wedge")
   b("Orbit",.31*s,chest+1.79,-.921,.41,.46,.23,"080909","SmoothPlastic",nil,"Ball")
   b("Glint",.31*s,chest+1.83,-1.04,.069,.064,.04,"f3dfb2","Neon",nil,"Ball")
   for k=1,4 do limb(b,V(.12*s,chest+.56-k*.28,-.48),V((.99-.07*k)*s,chest+.72-k*.28,-.28),.089,"625346") end
  end
 end
 return m
end
return function(town,rep,root,make,sign,Land)
 local zones={}
 for _,name in {"Regions","Story","Tools","Fears","Architecture"} do zones[name]=make("Folder",root,name) end
 local art=make("Folder",rep,"ExpansionArt")
 local function label(part,text,tint,face)
  local gui=sign(part,text,tint or cream,face or "Front") gui.LightInfluence=.2 gui.MaxDistance=72
  return part
 end
 local function emergency(pose,ceiling)
  local p=box(zones.Regions,pose)("Emergency",0,0,0,1.51,.46,.49,"883e2b","Glass")
  -- A ceramic backplate on the shutter, or a dropped mount on the ceiling rib.
  local b=box(zones.Architecture,pose)
  if ceiling then
   b("Drop mount",0,.36,0,1.92,.51,.79,iron,"DiamondPlate")
  else
   b("Backplate",0,0,.29,1.93,.78,.31,ink,"CorrodedMetal")
  end
  shade(p,"ff6637",1.8,25,false)
  return p
 end
 local k={box=box,solid=solid,marker=marker,shade=shade,use=use,rig=rig,visitor=visitor,label=label,
  make=make,Land=Land,town=town,rep=rep,root=root,art=art,zones=zones,emergency=emergency}
 visitor(art,C(),false)
 local _,b=rig(art,"Bottle",C())
 for _,v in {{-.13,1.01,.44},{.49,.31,.2},{.71,.15,.23}} do
  local glass=b("Glass",0,v[1],0,v[2],v[3],v[3],"417464","Glass",roll(pi/2),"Cylinder")
  glass.Transparency=.21 glass.Reflectance=.14
 end
 b("Shoulder",0,.32,0,.42,.35,.42,"356557","Glass",nil,"Ball").Transparency=.17
 b("Base",0,-.59,0,.11,.46,.46,"1f4840","Glass",roll(pi/2),"Cylinder")
 b("Crimp",0,.8,0,.076,.27,.27,red,"DiamondPlate",roll(pi/2),"Cylinder")
 b("Band",0,-.14,0,.41,.46,.46,cream,"Fabric",roll(pi/2),"Cylinder")
 b("Band",0,-.08,0,.16,.47,.47,red,"Fabric",roll(pi/2),"Cylinder")
 _,b=rig(art,"Camera",C())
 b("Case",0,0,0,1.36,.84,.48,gold,"Plastic")
 b("Grip",.52,0,0,.37,.855,.56,ink,"Rubber")
 b("Lens",-.18,0,-.31,.19,.59,.59,ink,"Metal",yaw(pi/2),"Cylinder")
 b("Iris",-.18,0,-.42,.04,.37,.37,"486a7e","Glass",yaw(pi/2),"Cylinder")
 b("Flash",.36,.24,-.299,.43,.18,.05,cream,"Neon")
 b("Release",.41,.48,0,.13,.2,.2,red,"Metal",roll(pi/2),"Cylinder")
 _,b=rig(art,"Trap",C())
 for _,s in {-1,1} do
  b("Pin",3.4*s,.6,0,.14,1.2,.16,iron)
  b("Foot",3.4*s,.071,0,.14,.53,.53,ink,"Rubber",roll(pi/2),"Cylinder")
  b("Cap",3.4*s,1.19,0,.14,.26,.26,gold,"Metal",roll(pi/2),"Cylinder")
  b("Reel",3.4*s,.77,0,.46,.57,.38,teal)
  b("Spindle",3.4*s,.74,0,.46,.27,.27,"b2ae98","Metal",yaw(pi/2),"Cylinder")
  b("Lamp",3.4*s,.93,0,.47,.076,.4,red,"Neon")
  b("Crimp",3.07*s,.75,0,.23,.096,.096,gold,"Metal",nil,"Cylinder")
 end
 b("Wire",0,.75,0,6.76,.044,.044,"e59572","Neon")
 marker(rep.PolishArt.Coach,"PassengerSpot",C(-17.5,3.12,0)*yaw(-pi/2))
 marker(town["Last Bus"],"PassengerSpot",C(Land.point(-50,234))*C(-17.5,3.12,0)*yaw(-pi/2))
 require("./concourse")(k)
 require("./lower")(k)
 require("./streetkit")(k)
end
