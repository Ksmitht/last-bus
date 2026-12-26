local rb=require("@lune/roblox")
local C,A,V=rb.CFrame.new,rb.CFrame.Angles,rb.Vector3.new
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local ink,iron,cream,gold,teal,ice,red="111d26","414c54","eadcb9","ffb95e","275754","81efda","cd4a3a"
return function(k)
 local T,F,R,D=k.zones.Tools,k.zones.Fears,k.zones.Regions,k.zones.Architecture
 local box,s,l,use=k.box,k.solid,k.label,k.use
 local function point(u,z) return C(k.Land.point(u,z)) end
 local function locker(cf,monitor)
  local b=box(D,cf)
  s(b,"Chest",0,1.42,0,4.27,2.84,2.4,teal,"DiamondPlate")
  b("Lid",0,2.92,0,4.4,.29,2.55,iron)
  for _,a in {-1,1} do b("Latch",a*1.75,2.49,-1.29,.31,1.16,.21,gold) end
  if monitor then
   b("Housing",0,4.37,0,4.08,2.57,2.27,ink)
   local tube=use(box(T,cf)("Monitor",0,4.4,-1.16,3.72,2.17,.19,"193b39"),"View cameras","CCTV")
   l(tube,"CAM  01\nLIVE",ice)
   tube.Reflectance=.09
   b("Tally",-1.78,5.52,-1.25,.19,.09,.06,red,"Neon")
   b("Visor",0,5.66,-1.2,4.16,.18,.93,iron)
   b("Keyboard",0,3.22,-1.44,3.51,.26,.96,iron)
   for j=-1,1 do b("Key row",0,3.36,-1.48+j*.26,3.21,.06,.19,ink,"Plastic") end
  else
   l(use(box(T,cf)("Supplies",0,1.65,-1.24,2.95,1.44,.23,ink),"Restock","Field kit"),"SUPPLIES",gold)
  end
 end
 locker(point(-42,186)*yaw(-pi/2))
 locker(point(75,-110)*yaw(pi))
 locker(point(113,46))
 local function camera(cf,name)
  local b=box(D,cf)
  b("Body",0,0,.99,1.18,.88,1.91,iron)
  b("Lens",0,0,0,.29,.57,.57,ink,"Metal",yaw(pi/2),"Cylinder")
  b("Live",.42,.29,0,.11,.12,.12,red,"Neon")
  b("Bracket",0,-.71,1.51,.31,.68,.31,iron)
  k.marker(T,"CCTV",cf*C(0,0,-.36)):SetAttribute("Label",name)
 end
 for _,a in {{-176,-145,"West Market"},{48,-145,"East Market"},{-112,3,"Juniper"},{112,141,"Willow"}} do
  local x=a[2]==141 and pi or 0
  camera(point(a[1],a[2])*yaw(x)*C(-8,10.4,21.24)*yaw(pi+.33)*A(-.37,0,0),a[3])
 end
 for j,u in k.Land.lots do
  local cf=point(u,-145)
  local b=box(D,cf)
  local f=box(F,cf)
  k.marker(F,"Ceiling",cf*C(-2.5,11.77,7),V(6.2,.1,14))
  k.marker(F,"DoorWatch",cf*C(0,.26,17.42)*yaw(pi))
  for n=1,7 do k.marker(F,"Print",cf*C((n%2-.5)*.68,.29,15-1.75*n)) end
  local at=cf*C(-21,0,-6)*yaw(-pi/2)
  local frame=box(D,at)
  frame("Rim",0,5.35,0,5.7,7,.47,"936f47")
  box(F,at)("Mirror",0,5.35,-.28,5.25,6.55,.16,"52656e","Glass")
  if j==1 or j==6 then
   local unit=cf*C(13,0,-17.4)*yaw(pi)
   local tv=box(D,unit)
   s(tv,"Console",0,1.49,0,5,2.98,2.73,iron)
   tv("CRT",0,4.49,0,4.66,3.19,2.65,ink)
   box(F,unit)("TV",0,4.52,-1.37,4.21,2.68,.22,"233335","Glass")
  end
  if j~=3 then k.visitor(F,cf*C(17,.22,15)*yaw(.91),true) end
  if j==3 or j==5 then continue end
  if j==1 or j==4 then locker(cf*C(-18,.2,14)*yaw(-pi/2),true) end
  local vent=cf*C(6.2,0,-19)*yaw(pi)
  local grate=box(D,vent)
  grate("Rim",0,2.37,0,4.05,4.36,.47,iron)
  local panel=use(box(T,vent)("Vent",0,2.37,-.28,3.63,3.96,.25,ink),"Crawl through","Service duct",6,.39)
  panel:SetAttribute("Pair",j<=2 and "West" or "East")
  panel:SetAttribute("Landing",vent*C(0,3.34,-4.77))
  for h=1,7 do grate("Louver",0,.5+h*.45,-.46,3.4,.16,.31,h%3==0 and "775340" or "62727c",h%3==0 and "CorrodedMetal" or "Metal",A(.43,0,0)) end
  l(grate("Service plate",0,4.17,-.48,2.93,.52,.2,teal),"SERVICE DUCT",cream)
  grate("Grip",0,.61,-.61,1.47,.16,.25,gold)
  for _,a in {-1,1} do grate("Hinge",a*1.85,2.36,-.33,.26,.94,.34,"988862","CorrodedMetal") end
  local door
  for _,d in k.town.Doors:GetChildren() do
   if (d.Panel.CFrame.Position-(cf*C(0,4.53,20)).Position).Magnitude<1 then door=d.Panel break end
  end
  assert(door,"Missing shop door")
  local home=cf*C(-7.12,2.33,17.65)
  local shelf,make=k.rig(T,"Barricade",home)
  shelf.PrimaryPart:Destroy()
  shelf.PrimaryPart=use(s(make,"Cart",0,0,0,6.36,3.68,2.39,"714b36","WoodPlanks"),"Barricade","Rolling cabinet",6,.6)
  k.make("ObjectValue",shelf,"Door",{Value=door})
  shelf:SetAttribute("Blocked",cf*C(0,2.33,17.65))
  make("Worktop",0,1.86,0,6.49,.18,2.56,"603f31","Wood")
  for h=-1,1 do
   make("Drawer",0,1.15*h,-1.21,6.11,1.01,.14,h==0 and "906141" or "956f4d","Wood")
   make("Pull",0,1.15*h,-1.39,1.33,.16,.24,gold)
   l(make("Index",1.89,1.15*h,-1.31,1.07,.41,.09,cream,"Cardboard"),({"R – Z","H – Q","A – G"})[h+2],ink)
  end
  for _,a in {-1,1} do
   make("Wheel",2.64*a,-1.87,-.87,.5,.59,.59,ink,"Rubber",yaw(pi/2),"Cylinder")
   make("Corner",3.09*a,0,-1.28,.19,3.76,.17,"765b40","CorrodedMetal")
  end
 end
 for i,v in {{"Quake",-105,-70},{"Quake",98,70},{"Quarantine",217,12},{"Quarantine",-217,120},{"Floodplain",-173,70},{"Floodplain",103,-70}} do
  local cf=point(v[2],v[3])*yaw(math.abs(v[2])>200 and 0 or pi/2)
  local m,b=k.rig(R,"Blockade",cf)
  m:SetAttribute("Variant",v[1])
  if v[1]=="Quake" then
   for j=-3,3 do s(b,"Rubble",j*2.23,1.16,j%2,3,4.71-j%2,3.34,iron,"Slate",A(.18*j,.15,.27*j)) end
  else
   for _,a in {-1,1} do
    s(b,"Leg",a*5,1.98,0,.65,4,.56,iron)
    b("Shoe",a*5,.21,0,1,.39,3.44,ink)
    b("Flasher",a*5,4.26,0,.63,.79,.61,gold,"Neon")
   end
   s(b,"Rail",0,2.41,0,13,2.16,.72,v[1]=="Floodplain" and teal or red)
   for _,face in {"Front","Back"} do l(b("Warning",0,2.41,face=="Front" and -.41 or .41,9,1.54,.09,ink),
    v[1]=="Floodplain" and "HIGH WATER" or "QUARANTINE",cream,face) end
  end
 end
 local bus=k.rep.PolishArt.Coach:Clone()
 bus.Name="FalseBus"
 local pose=point(112,-70)
 -- The decoy is viewed from the street. Combine the seat grips with
 -- their brackets and omit the thin piping behind the tinted panes.
 -- Leave the rideable coach and all evacuation markings intact.
 local trim={Lug=true,Headrest=true,["Seat leg"]=true,["Hand hold"]=true,Hub=true,Rim=true}
 for _,o in bus:GetDescendants() do
  if o:IsA("BasePart") then
   if o.Name=="Bracket" or o.Name=="Piping" then o:Destroy() continue end
   if o.Name=="Hand hold" then
    o.Size=V(.32,.14,1.49)
    o.CFrame+=V(.1,0,0)
   end
   if o.Parent==bus and trim[o.Name] then o.CastShadow=false end
   o.Anchored=true o.CanTouch=false o.CanCollide=false o.CanQuery=false
   local x=o.CFrame.X
   o.CFrame=pose*o.CFrame
   if o.Name=="Side route" or o.Name=="Route" then
    o.Lettering.Type.Text=o.Name=="Side route" and "07   /   BRIAR GLEN" or "07   /   EVACUATION"
   elseif o.Name=="Window" then
    o.Color=rb.Color3.fromHex("405450")
    o.Transparency=.61
   elseif o.Name=="Tube" and o:FindFirstChild("Glow") then
    o.Color=rb.Color3.fromHex("b2efdf")
    if x==-6 then
     o.Glow:Destroy()
    else
     o.Glow.Color=o.Color
     if x<10 then o.Glow.Range=15 o.Glow.Brightness=1 end
    end
   elseif o.Name=="Validator" then
    o.Glow:Destroy()
   elseif o.Name=="Sill" or o.Name=="Nose" then
    o.Material=rb.Enum.Material.CorrodedMetal
   end
  elseif o:IsA("ProximityPrompt") then o:Destroy() end
 end
 local b=box(bus,pose)
 for _,a in {-1,1} do
  -- Both surfaces must clear the enamel side and its raised trim.
  l(b("Banner",0,4.18,5.78*a,16,2,.16,ink),"EVACUATION",gold,a<0 and "Front" or "Back")
  k.shade(b("Hazard",9.41,4.16,a*5.77,.39,.52,.38,red,"Neon"),red,2,16)
 end
 bus.Parent=R
end
