-- Keep on the east terrace. Local -Z runs from the gate to the stair.
-- Solid cores also serve as the distant / missing-asset silhouette.
local rb=require("@lune/roblox")
local fs,serde=require("@lune/fs"),require("@lune/serde")
local V,C,A=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles
local pi=math.pi
local function yaw(angle) return A(0,math.rad(angle),0) end
local up=A(-pi/2,0,0)
local function bounds(name)
 local blob=fs.readFile("assets/models/Stone"..name..".glb")
 local gl=serde.decode("json",blob:sub(21,20+string.unpack("<I4",blob,13)))
 local a=gl.accessors[1]
 local lo,hi=V(table.unpack(a.min)),V(table.unpack(a.max))
 return (lo+hi)*.5,hi-lo,gl.accessors[4].count/3
end
local centre,size,cost={},{},{}
for _,name in {"Keep","Flags","Crown","Arch","Flight"} do
 centre[name],size[name],cost[name]=bounds(name)
end
return function(town,part,make,marker,lamp,Land)
 local castle=make("Model",town,"Castle")
 local slots=make("Folder",castle,"Slots")
 local base=C(Land.point(359,24)+V(0,.36,0))*yaw(-90)
 castle:SetAttribute("Origin",base)
 local section,kit
 local count,triangles=0,0
 local function group(name,frame,tone)
  section=make("Model",castle,name,{ModelStreamingMode=rb.Enum.ModelStreamingMode.Atomic})
  kit=make("Folder",section,"Masonry")
  kit:SetAttribute("Origin",base*frame)
  kit:SetAttribute("Tone",rb.Color3.fromHex(tone or "deded4"))
  kit:AddTag("Masonry")
 end
 local function stamp(name,frame,fit)
  local o=make("Configuration",kit,"Stone"..name)
  -- The importer turns the glTF halfway around its centred vertical axis.
  o:SetAttribute("At",base*frame*yaw(180))
  o:SetAttribute("Size",fit)
  count+=1
  triangles+=cost[name]
 end
 local function block(name,frame,w,h,d,tone,material,solid,shape,parent)
  local p=part(parent or section,name,0,0,0,w,h,d,tone or "514f4b",material or "Slate",nil,not solid,shape)
  p.CFrame=base*frame
  return p
 end
 local function slot(name,frame,floor,room,volume)
  local p=marker(slots,name,V(0,0,0))
  p.CFrame=base*frame
  if floor then p:SetAttribute("Floor",floor) end
  if room then p:SetAttribute("Room",room) end
  if volume then p.Size=volume end
  return p
 end
 local function skin(frame,w,h,floor)
  local nx,ny=math.ceil(w/21),math.ceil(h/18)
  local depth=floor and .11 or .34
  for i=1,nx do
   for j=1,ny do
    stamp(floor and "Flags" or "Keep",frame*C(w*((i-.5)/nx-.5),h*((j-.5)/ny-.5),depth/2+.012),V(w/nx,h/ny,depth))
   end
  end
 end
 local function wall(frame,w,h,d,outerOnly)
  block("Curtain",frame,w,h,d,nil,nil,true)
  skin(frame*C(0,0,d/2),w,h)
  if not outerOnly then skin(frame*yaw(180)*C(0,0,d/2),w,h) end
 end
 local function arch(frame,w,h)
  local scale=V(w/6.84,h/9.6,.79)
  stamp("Arch",frame*C(centre.Arch*scale),size.Arch*scale)
 end
 local function crown(frame,width,n)
  block("Parapet",frame*C(0,.3,0),width,1.32,2.2)
  for i=1,n do
   local bay=frame*C(width*((i-.5)/n-.5),0,0)
   stamp("Crown",bay*C(0,centre.Crown.Y,0),V(width/n,size.Crown.Y,3.5))
   for _,s in {-1,1} do block("Merlon",bay*C(width/n*(s*.25-.125),2.33,0),width/n*.19,3.34,1.86) end
  end
 end
 local function slit(frame,w,h,lit)
  arch(frame,w,h)
  block("Recess",frame*C(0,h*.54,.14),w,h*1.08,.24,"161e22","Metal")
  block("Arrow loop",frame*C(0,h*.54,.29),w*.26,h*.86,.09,lit and "f5b566" or "364552",lit and "Neon" or "Glass")
 end
 local function lantern(frame,warm)
  local col=warm and "ffc077" or "a3d7f2"
  block("Bracket",frame*C(0,1,-.6),.25,.26,2.3,"372d25","Metal")
  for _,s in {-1,1} do block("Hood",frame*C(0,s*.85,0),1.27,.26,1.27,"423b2e","Metal") end
  local p=block("Lantern",frame,.79,1.52,.79,col,"Neon")
  lamp(p,col,1.7,25)
 end
 local function banner(frame)
  block("Crossbar",frame,5.6,.27,.27,"9a774b","Metal")
  block("Standard",frame*C(0,-6,0),4.5,11.8,.15,"632937","Fabric")
  for _,x in {-1,1} do
   block("Fringe",frame*C(1.98*x,-6,.1),.17,11.8,.08,"b6894c","Fabric")
   block("Chevron",frame*C(x*.82,-5,.1)*A(0,0,-x*.67),2.32,.56,.08,"d6b576","Fabric")
  end
 end
 -- Gate throat projects far enough that the raised grille clears every slab.
 group("Gatehouse",C(0,20,2))
 local gate=slot("Gate",C(0,0,3))
 gate:SetAttribute("Width",12)
 gate:SetAttribute("Height",11)
 marker(town.Marks,"CastleGate",base*V(0,3.1,10))
 slot("Inside",C(0,24,-36),nil,nil,V(80,48,72))
 slot("Inside",C(0,7,1.5),nil,nil,V(12,14,3))
 local port=make("Model",castle,"Portcullis",{ModelStreamingMode=rb.Enum.ModelStreamingMode.Atomic})
 local barrier=block("Grille",C(0,5.5,3),12,11,.65,nil,nil,true,nil,port)
 barrier.Transparency=1
 barrier.CastShadow=false
 port.PrimaryPart=barrier
 for i=-4,4 do
  block("Pale",C(i*1.32,5.68,3),.39,10.64,.46,"433c34","Metal",false,nil,port)
  block("Spike",C(i*1.32,.47,3),.38,.94,.47,"817863","Metal",false,"Wedge",port)
 end
 for i=1,5 do block("Brace",C(0,i*2-.4,3),12,.41,.63,"66503c","Metal",false,nil,port) end
 block("Threshold",C(0,-.69,3.8),19,1.38,8,nil,nil,true)
 skin(C(0,0,3.8)*up,19,8,true)
 for _,s in {-1,1} do
  wall(C(s*9,27,2.8),6,54,5.6,true)
  skin(C(s*12,27,2.8)*yaw(90*s),5.6,54)
  skin(C(s*6,11.6,2.8)*yaw(-90*s),5.6,23.2)
  lantern(C(s*8.6,7,7.2),true)
  banner(C(s*9,33,6.1))
 end
 wall(C(0,38.5,2.8),12,31,5.6,true)
 wall(C(0,17,5.12),12,12,.96,true)
 arch(C(0,0,5.96),12,11)
 for i=-1,1 do slit(C(i*3.7,34,5.97),1.96,7,i==0) end
 crown(C(0,54,5.3),25,2)
 -- The two gate turrets have solid drums. The taller rear drum contains
 -- the walkable spiral and is open at each of the three landings.
 for _,s in {-1,1} do
  local origin=C(40*s,0,7)
  group("Flanker",origin*C(0,30,0),"c4c8c4")
  block("Drum",origin*C(0,30,0)*A(0,0,pi/2),64,21,21,nil,nil,true,"Cylinder")
  for i=0,9 do
   local face=origin*yaw(i*36)*C(0,0,10.54)
   skin(face*C(0,31,0),6.99,62)
   for _,h in {2.4,41} do
    block("String course",face*C(0,h,0),7.29,1.3,1.19,"807561")
    skin(face*C(0,h,.6),7.31,1.47)
   end
   crown(face*C(0,62,0),7.31,1)
   if i%2==0 then
    slit(face*C(0,49,.39),2.16,6.25,i%4==0)
    slit(face*C(0,22,.39),2.16,6.25,i%4~=0)
   end
  end
 end
 local rooms={
  {"Kitchens","Guardroom","Armoury","Cell"},
  {"Library","Gallery","Chapel","Archives"},
  {"Solar","Bedchamber","Key Room","Council"},
 }
 for level,names in rooms do
  local y=(level-1)*16
  group("Gallery "..level,C(0,y+7,-36))
  local floor=C(0,y,-36)
  block("Flagstones",floor*C(0,-.65,0),80,1.3,72,nil,nil,true)
  skin(floor*up,80,72,true)
  skin(floor*C(0,14.7,0)*A(pi/2,0,0),80,72,true)
  for _,z in {-8,-36,-64} do slot("Patrol",C(0,y,z),level) end
  for _,s in {-1,1} do
   wall(C(s*39.2,y+8,-36)*yaw(s*90),72,16,1.6)
   wall(C(s*25,y+8,-36),29,16,1.2)
   wall(C(s*23,y+8,-.8),34,16,1.6)
   wall(C(s*22.5,y+8,-71.2)*yaw(180),35,16,1.6)
   for row=1,2 do
    local z=18-36*row
    local room=names[(row-1)*2+(s<0 and 1 or 2)]
    local at=C(s*10.5,y,z)*yaw(-s*90)
    slot(room=="Key Room" and "KeyDoor" or "RoomDoor",at,level,room)
    slot("RoomVolume",C(s*24.5,y+7.35,z),level,room,V(28,14.7,35.8))
    slot("Patrol",C(20*s,y,z),level,room)
    for _,side in {-1,1} do wall(at*C(side*10.75,8,0),14.5,16,1.2) end
    wall(at*C(0,12.8,0),7,6.4,1.2)
    for _,a in {0,180} do arch(at*yaw(a)*C(0,0,.98),7,9.6) end
    local outside=C(s*40,y+3,z)*yaw(s*90)
    slit(outside*C(0,0,.4),2.6,6.4,(row+level)%2==1)
    slit(outside*yaw(180)*C(0,0,2),2.6,6.4,false)
    local front=C(s*22,y+3,row==1 and .4 or -72.4)*yaw(row==1 and 0 or 180)
    slit(front,3,6.6,level%2==0)
    -- Furnish the perimeter. The centre stays clear for patrol and escape.
    local bay=C(31*s,y,z)*yaw(-90*s)
    if room=="Key Room" then
     for i,b in {{.4,.8,5.5},{1.9,2.2,3.4},{3.3,.6,5}} do
      block("Plinth",bay*C(0,b[1],0),b[3],b[2],b[3],i==2 and "655848" or "b7a88d","Marble",true)
     end
     slot("BusKey",bay*C(0,3.88,0))
     lantern(bay*C(0,6,-5.8),true)
    elseif room=="Library" or room=="Archives" or room=="Armoury" then
     local rack=bay*C(9,0,-5.4)
     block("Cabinet",rack*C(0,4,0),9,8,1.9,"402f28","WoodPlanks",true)
     for j=0,3 do
      block("Shelf",rack*C(0,j*2+.4,1),9,.23,1.3,"8b653d","Wood")
      block("Volumes",rack*C(j%2-.5,j*2+1.23,1),6.3,1.42,.82,j%2==0 and "713933" or "32433c","WoodPlanks")
     end
    elseif room=="Bedchamber" or room=="Cell" then
     block("Cot",bay*C(6,1,0),10,2,5,"513d30","Wood",true)
     block("Straw",bay*C(6,2.4,0),9.7,.8,4.8,"918770","Fabric")
     block("Cover",bay*C(4,2.86,0),5,.24,4.8,"38454b","Fabric")
    else
     block("Oak table",bay*C(0,3,0),12,.56,4.5,"714f37","WoodPlanks",true)
     for _,i in {-1,1} do
      block("Trestle",bay*C(4.55*i,1.4,0),.63,2.8,4,"483429","Wood",true)
      block("Bench",bay*C(0,1,4*i),9,2,1.53,"594031","WoodPlanks",true)
     end
     block("Cloth",bay*C(1.4,3.32,0),2.7,.08,4.6,"713735","Fabric")
    end
   end
  end
  if level==1 then wall(C(0,13.5,-.8),12,5,1.6)
  else wall(C(0,y+8,-.8),12,16,1.6) end
  wall(C(0,y+13,-71.2),10,6,1.6)
  arch(C(0,y,-69.99),10,9.7)
  lantern(C(-8.3,y+7,-33)*yaw(90),false)
  lantern(C(8.3,y+7,-61)*yaw(-90),false)
 end
 group("Roof",C(0,48,-36),"d2d4cb")
 block("Roof slab",C(0,47.35,-36),80,1.3,72,nil,nil,true)
 for _,s in {-1,1} do
  crown(C(40*s,48,-36)*yaw(s*90),72,5)
  crown(C(21*s,48,0),18,2)
  crown(C(30*s,48,-72)*yaw(180),20,2)
 end
 local tower=C(0,0,-91)
 group("Stair tower",tower*C(0,30,0),"d7d7ce")
 for i=1,11 do
  local side=tower*yaw(i*30)*C(0,0,19)
  wall(side*C(0,34,0),10.64,72,1.6)
  crown(side*C(0,70,0),10.96,1)
  if i%2==0 then slit(side*C(0,55,1.2),2.58,7,i%4==0) end
 end
 wall(tower*C(0,59,19),10.64,22,1.6)
 crown(tower*C(0,70,19),10.96,1)
 for _,r in {0,45} do slot("Inside",tower*yaw(r)*C(0,24,0),nil,nil,V(36,48,36)) end
 local function drum(y,h,d)
  block("Newel",tower*C(0,y,0)*A(0,0,pi/2),h,d,d,nil,nil,true,"Cylinder")
 end
 drum(-.7,1.4,38)
 drum(34,70,11.5)
 drum(69,2,39.6)
 for i=0,9 do skin(tower*yaw(i*36)*C(0,25,5.78),3.83,50) end
 for j=0,2 do
  local y=16*j
  group("Spiral "..(j+1),tower*C(0,y+7,0))
  slot("Patrol",tower*C(0,y,13),j+1)
  lantern(tower*C(0,y+6,7.1),j==2)
  for _,a in {-15,15} do
   local bay=tower*yaw(a)*C(0,y,12.5)
   block("Stair landing",bay*C(0,-.54,0),9.9,1.08,14,nil,nil,true)
   skin(bay*up,9.9,14,true)
  end
  if j==2 then break end
  for i=0,9 do
   local sector=tower*yaw(45+i*30)*C(0,y+i*1.6,0)
   stamp("Flight",sector*up*C(centre.Flight),size.Flight)
   for k=0,2 do
    local tread=sector*yaw((k-1)*10)*C(0,(k+.5)*1.6/3-.69,12.2)
    block("Tread",tread,2.82,.91,12.9)
   end
   for k=0,1 do
    local slope=math.atan(.8/(24.6*math.tan(pi/24)))
    local mid=sector*yaw((k-.5)*15)*C(0,.4+k*.8,12.3)
    local ramp=block("Spiral ramp",mid*A(0,0,slope)*C(0,-.5,0),5.36,1,13.7,nil,nil,true)
    ramp.Transparency=1
    ramp.CastShadow=false
   end
  end
 end
 -- Close the undercroft and guard the high end of the last landing.
 for _,pair in {{-30,7,14},{30,34,4}} do
  local a,y,h=table.unpack(pair)
  wall(tower*yaw(a)*C(0,y,12.1)*yaw(90),13.1,h,.7)
 end
 castle:SetAttribute("Sections",count)
 castle:SetAttribute("Triangles",triangles)
 print("Castle",#castle:GetDescendants(),"instances",count,"meshes",triangles,"triangles")
 assert(triangles<400000,"castle geometry budget")
end
