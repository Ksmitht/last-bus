-- Six connected municipal shelters. Room coordinates are relative to the finished floor.
local rb=require("@lune/roblox")
local C,A,V=rb.CFrame.new,rb.CFrame.Angles,rb.Vector3.new
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local ink,iron,cream,gold,teal,ice,red="111d26","414c54","eadcb9","ffb95e","275754","81efda","cd4a3a"
local wall,stone,rust="52595a","48473f","7b4935"
local names={"Hospital","Sewers","Police","School","Bunker","Cemetery"}
local hues={"85dcd4","95b879","9abcf6","ffc27c","fd7c5a","c9adaa"}
local floors={"Marble","Concrete","Concrete","WoodPlanks","DiamondPlate","Cobblestone"}
local finishes={
 {"b2c4b6","CeramicTiles",teal,"CeramicTiles"},
 {"686653","Brick","414c35","CorrodedMetal"},
 {"77818a","Concrete","28384c","Brick"},
 {"968360","Plaster","5c3b2b","WoodPlanks"},
 {"585759","Concrete","3c4344","DiamondPlate"},
 {"625e56","Slate","48443b","Cobblestone"},
}
local addresses={{-144,-101,"West Market","Quarantine"},{-53,-35,"Juniper"},{163,-101,"East Market","Floodplain"},{-128,101,"West Willow","Floodplain"},{162,101,"East Willow"},{-242,-43,"Old churchyard"},{-163,44,"Mill Road"},{165,44,"East Road","Quarantine"}}
return function(k)
 local z=k.zones
 local arch,R,S=z.Architecture,z.Regions,z.Story
 local box,s,l,light,use=k.box,k.solid,k.label,k.shade,k.use
 local function gate(origin,id,dest,below)
  local b=box(arch,origin)
  local tint=below and ice or gold
  s(b,"Housing",0,4.85,.83,9,10.3,2.36,stone,"Concrete")
  b("Shutter",0,4,-.42,6.52,8,.2,iron,"DiamondPlate")
  for j=1,7 do b("Slat",0,j,-.55,6.6,.08,.12,ink) end
  for _,a in {-1,1} do
   b("Channel",3.39*a,4,-.57,.31,8.16,.37,ink)
   b("Guide",3.4*a,below and 4.1 or 5.9,-.78,.14,below and 7.5 or 3.73,.1,tint,"Neon")
   if below then
    -- Paired strokes point at the shutter. The floor remains flat across the landing.
    b("Exit inlay",1.14*a,.026,-6.8,2.7,.046,.29,ice,"Neon",yaw(.55*a))
   end
  end
  local panel=use(box(R,origin)("Gate",0,3.97,-.79,3.63,1.53,.34,ink),below and "Return" or "Descend",dest,8,.42)
  l(panel,below and "↑  EXIT" or "↓  LOWER LINE",tint)
  panel:SetAttribute("Landing",origin*C(0,3.18,-5.35))
  panel:SetAttribute("Destination",dest)
  panel:SetAttribute("Link","Line"..id)
  if not below and addresses[id][4] then panel:SetAttribute("ClosedOn",addresses[id][4]) end
  l(b("Station",0,8.94,-.71,9.41,1.85,.61,below and "124842" or ink),string.upper(dest),below and "efffdf" or tint)
  b("Visor",0,10,-1.12,10,.21,3,iron)
  light(b("Tube",0,9.8,-2.42,5.7,.19,.18,tint,"Neon"),tint,1.35,16)
  k.emergency(origin*C(0,7.38,-.82))
  if not below then
   s(b,"Footing",0,-1.98,.36,9.14,4.12,3.6,stone,"Concrete")
   for j=1,3 do b("Tread",0,.16,-1.33-j*.26,6.2,.12,.2,iron,"DiamondPlate") end
  end
 end
 for i,a in addresses do
  -- Face the two southern Juniper shutters out to the road, away from the yard fences.
  local angle=if i==6 then -pi/2 elseif a[2]<0 or i==7 or i==8 then pi else 0
  gate(C(k.Land.point(a[1],a[2]))*yaw(angle),i,names[i] or "Sewers",false)
 end
 local function tube(origin,len)
  local b=box(arch,origin)
  s(b,"Walk",0,-.55,0,12,1.1,len,iron,"DiamondPlate")
  s(b,"Crown",0,11.5,0,12,1,len,stone,"Concrete")
  for _,a in {-1,1} do
   s(b,"Lining",a*5.5,5.5,0,1,11,len,stone,"Brick")
   b("Mains",4.45*a,7.7,0,len,.9,.9,rust,"CorrodedMetal",yaw(pi/2),"Cylinder")
   b("Waylight",4.96*a,1.27,0,.09,.12,len,ice,"Neon")
   for j=-1,1 do b("Collar",4.45*a,7.7,j*len*.33,.38,1.21,1.21,iron,"Metal",yaw(pi/2),"Cylinder") end
  end
  light(b("Lamp",0,10.5,0,1.26,.34,3.47,cream,"Neon"),"f7c582",1.63,22)
 end
 for _,x in {-72,0,72} do tube(C(x,-164,0),26) end
 for _,x in {-36,36} do for _,a in {-34,34} do tube(C(x,-164,a)*yaw(pi/2),24) end end
 for i,name in names do
  local col=(i-1)%3-1
  local side=i<=3 and -1 or 1
  local cf=C(col*72,-164,side*34)
  local room=k.make("Folder",arch,name)
  local b=box(room,cf)
  local tint=hues[i]
  local finish=finishes[i]
  s(b,"Floor",0,-.5,0,48,1,42,i==1 and "839890" or "4a4743",floors[i])
  local ceiling=s(b,"Ceiling",0,15.5,0,48,1,42,iron,"Concrete")
  for j,d in {0,pi/2,pi,-pi/2} do
   local a=({-1,-1,1,1})[j]
   local horiz=j%2==0
   local len=horiz and 42 or 48
   local place=cf*yaw(d)*C(0,0,horiz and -23.5 or -20.5)*yaw(pi)
   local w=box(room,place)
   local open=if horiz then a~=col else a~=side
   local width=open and (len-10)*.5 or len
   for _,sign in (open and {-1,1} or {0}) do
    local x=sign*(width*.5+5)
    s(w,"Wall",x,7.5,0,width,15,1,finish[1],finish[2])
    w("Wainscot",x,2.35,-.54,width,4.7,.13,finish[3],finish[4])
    w("Band",x,4.61,-.65,width,.18,.12,tint)
   end
   if open then
    s(w,"Header",0,13,0,10,4,1,iron)
    l(w("Direction",0,11.98,-.66,10.94,1.47,.32,ink),"↑   "..string.upper(names[i+(horiz and a or -side*3)]),cream)
    for _,sign in {-1,1} do w("Pillar",sign*5.17,5.51,-.62,.36,11,.45,iron) end
   end
  end
  local outer=cf*C(0,0,side*18)*yaw(side<0 and pi or 0)
  gate(outer,i,addresses[i][3],true)
  if i==2 then for _,a in {-1,1} do gate(outer*C(15*a,0,0),a<0 and 7 or 8,addresses[a<0 and 7 or 8][3],true) end end
  l(box(room,cf*yaw(side<0 and pi or 0))("Name",0,12.8,17.7,18,2.59,.39,ink),"0"..i.."    /    "..name:upper(),tint)
  -- Keep the two emitting strips visible. Only the school animates them
  -- independently. Elsewhere share the fill and keep local task lighting.
  if i~=4 then light(ceiling,tint,i==1 and 1.65 or i==6 and 1.32 or 3.75,35) end
  for _,a in {-1,1} do
   b("Rib",a*12,14.42,0,.66,.97,41,ink)
   local lamp=b(i==4 and "SchoolTube" or "Strip",a*12,13.8,0,.86,.25,6,tint,"Neon")
   if i==4 then light(lamp,tint,2.46,29) end
   k.emergency(cf*C(a*12,13.76,5),true)
  end
  local tx,tz=-14,-side*12
  s(b,"Case",tx,1.47,tz,4,2.94,2.32,iron,"DiamondPlate")
  local desk=cf*C(tx,3.69,tz)*yaw(side==1 and pi or 0)*A(-.21,0,0)
  local tape=use(box(S,desk)("Tape",0,0,0,2.42,1.39,.39,"10131b","Plastic"),"Collect tape",name.."  /  0"..i,7,.24)
  tape:SetAttribute("Index",i) tape:SetAttribute("Place",name)
  local v=box(room,desk)
  for _,a in {-1,1} do
   v("Reel",.8*a,0,-.19,.067,.52,.52,"c5b79e","Metal",yaw(pi/2),"Cylinder")
   v("Hub",.8*a,0,-.23,.06,.24,.24,"23242b","Plastic",yaw(pi/2),"Cylinder")
  end
  v("Flap",0,.58,-.18,2.45,.21,.13,"30363d","Plastic")
  l(v("Sticker",0,.09,-.224,.98,.64,.07,cream),"VHS  0"..i,ink)
  -- From the side or back the warm pool is the only cue to the tape.
  light(v("Record",0,-.42,-.23,1.72,.09,.04,red,"Neon"),gold,.72,8)
  local function cabinet(folder,kind,title,x,y,front)
   local pivot=cf*C(x,0,y)*yaw(front or 0)
   local u=box(room,pivot)
   s(u,"Console",0,2.54,0,5,5.08,2.75,iron)
   local face=use(box(folder,pivot)(kind,0,3.39,-1.46,4.7,2.99,.26,ink),"Use",title,7,.38)
   if kind=="Monitor" then
    face.Color=rb.Color3.fromHex("163d3c")
    face.Reflectance=.09
    u("Tally",-2.08,4.61,-1.61,.23,.12,.07,red,"Neon")
    u("Visor",0,4.98,-1.77,4.98,.17,.91,ink)
   end
   l(face,title,kind=="Seal" and red or ice)
   for j=-2,2 do u("Key",j*.78,1.42,-1.43,.53,.21,.19,j==1 and red or ice,"Neon") end
   u("Peak",0,5.23,0,5.2,.39,3.1,teal)
   return face
  end
  if i==1 then
   cabinet(R,"Aid","FIRST AID",-18,-12,pi)
   -- The empty bed and the light that never went out are in the first recording.
   b("Cross",-18,8.1,-19.12,4.15,1.27,.17,ice,"Neon")
   b("Cross",-18,8.1,-19.11,1.27,4.15,.17,ice,"Neon")
   l(b("Ward clock",14,10.32,-19.09,5.42,2.19,.45,ink),"02:11",red,"Back")
   for _,a in {-1,1} do
    local u=box(room,cf*C(a*11,0,0)*yaw(.23*a))
    s(u,"Gurney",0,2.87,0,4,1,8,cream,"Fabric")
    if a<0 then
     u("Hood",0,3.54,-2.78,3.28,.5,1.73,"c6cfb9","Fabric",yaw(.1),"Ball")
     u("Sheet",0,3.51,2.32,3.8,.32,2.32,"5c8986","Fabric",yaw(-.08))
    else
     u("Hood",0,3.96,-2.6,1.7,1.66,1.7,"a1a18c","Fabric",nil,"Ball")
     u("Sheet",0,3.52,.68,3.48,2.42,6.46,"94a499","Fabric",nil,"Ball")
    end
    u("Undercarriage",0,1,0,3.48,.19,6.22,"687674","CorrodedMetal")
    u("Footboard",0,3.21,4,4.15,1.67,.16,teal)
    l(u("Chart",.38,3.23,4.13,1.84,1.08,.06,cream,"Cardboard",A(0,0,.08*a)),a<0 and "BED  07\nDISCHARGED" or "BED  08\nOBSERVATION",ink,"Back")
    for _,sideX in {-1,1} do
     u("Rail",sideX*2,3.48,0,.13,.46,8.17,iron)
     for _,sideZ in {-1,1} do u("Leg",sideX*1.6,1.2,sideZ*3,.3,2.5,.3,iron) end
    end
    u("Boom",0,11.89,0,.32,6,.32,iron)
    u("Dome",0,8.89,0,.84,4.32,4.32,teal,"Metal",A(0,0,pi/2),"Cylinder")
    light(u("Lens",0,8.36,0,.41,1.44,1.44,cream,"Neon",A(0,0,pi/2),"Cylinder"),"d8fff1",1.52,13)
    for j=1,6 do u("Bulb",1.38*math.sin(j*pi/3),8.43,1.38*math.cos(j*pi/3),.26,1,1,cream,"Neon",A(0,0,pi/2),"Cylinder") end
    u("Monitor",2.7,5.47,-3,2.4,1.87,.34,ink)
    u("Stand",2.7,2.76,-3,.16,5.52,.16,iron)
    u("Flatline",2.7,5.47,-2.81,2.08,.055,.05,ice,"Neon")
   end
   b("Call plate",14,7.43,-19.47,12,3.81,.22,iron,"CorrodedMetal")
   light(b("Red light",14,8.6,-19.1,2.46,.72,.85,red,"Neon",nil,"Ball"),red,2.1,17)
   l(b("Warning",14,7.06,-19.23,11,1.89,.4,ink),"SURGERY  •  OCCUPIED",red,"Back")
  elseif i==2 then
   for _,a in {-1,1} do
    local x=a*9
    b("Drain",x,.04,0,6,.08,37,"163431","Glass").Reflectance=.19
    for j=-18,18,2 do b("Grate",x,.12,j,6.09,.17,.18,j%6==0 and rust or iron,"CorrodedMetal") end
    for _,edge in {-1,1} do
     b("Drain lip",x+edge*3,.145,0,.21,.26,37,"a07839","DiamondPlate")
    end
    local p=box(R,cf)("Danger",x,.24,0,6,.12,13,"93bb3b","Neon")
    p.Transparency=.57
    light(p,"a7c046",1.48,13)
    for j=1,3 do
     local y=8.8+j*1.54
     b("Drain pipe",a*20,y,0,39,1.44,1.44,rust,"CorrodedMetal",yaw(pi/2),"Cylinder")
     for n=-1,1 do b("Band",a*20,y,n*13,.47,1.67,1.67,ink,"Metal",yaw(pi/2),"Cylinder") end
    end
    -- Keep the skyline of all three exits clear. Mark both approaches to the gas.
    local sign=b("Caution",x,9.85,0,5.65,1.5,.21,ink)
    for _,face in {"Front","Back"} do l(sign,"GAS   /   KEEP CLEAR",gold,face) end
    for _,signX in {-1,1} do b("Hanger",x+signX*2.55,12.77,0,.08,4.53,.08,iron) end
    -- A high return riser, cast flanges and a handwheel over the channel.
    b("Feed",x,12.65,0,4.68,2.31,2.31,"73503a","CorrodedMetal",A(0,0,pi/2),"Cylinder")
    for _,y in {10.85,14.24} do
     b("Flange",x,y,0,.41,2.83,2.83,iron,"Metal",A(0,0,pi/2),"Cylinder")
    end
    b("Wheel",x,12.47,1.3,.4,2,2,"ab492b","Metal",yaw(pi/2),"Cylinder")
    b("Inset",x,12.47,1.51,.04,1.6,1.6,ink,"Metal",yaw(pi/2),"Cylinder")
    for j=0,2 do b("Spoke",x,12.47,1.57,1.76,.13,.1,"ab492b","Metal",A(0,0,j*pi/3+.22)) end
    b("Hub",x,12.47,1.64,.21,.54,.54,gold,"Metal",yaw(pi/2),"Cylinder")
    for j=-1,1 do
     b("Haunch",a*17.66,13.32,j*10,11,.79,1.23,"5a5344","Concrete",A(0,0,-a*.32))
    end
   end
   local radio=box(room,cf*C(-9,.55,9.8)*yaw(.39))
   radio("Dispatch",0,0,0,2.28,.67,1.41,ink,"CorrodedMetal")
   radio("Tuner",0,.34,0,1.48,.07,.37,gold,"Neon")
   radio("Aerial",.91,.92,0,.067,2.18,.067,iron,"Metal",A(0,0,-.42))
  elseif i==3 then
   cabinet(z.Tools,"Monitor","SECURITY   /   04",-14,-13,pi)
   cabinet(R,"Loot","EVIDENCE",14,14,0)
   -- Case board over the evidence station. Six last sightings along route 07.
   local board=box(room,cf*C(14,9.23,19.33))
   board("Oak frame",0,0,0,14.56,6.97,.52,"704535","Wood")
   board("Cork",0,0,-.28,13.93,6.37,.1,"85664b","Fabric")
   l(board("Case number",0,2.24,-.37,11,1.13,.12,ink),"MISSING PERSONS    /    ROUTE 07",cream)
   for j=1,6 do
    local x,y=(3.5-j)*2.14,j%2==1 and -.24 or -1.19
    local file=box(room,cf*C(14+x,9.23+y,18.92)*A(0,0,.11*math.sin(j*4)))
    l(file("Report",0,0,0,1.72,2.26,.085,cream,"Cardboard"),"0"..j.."\n"..({"MARKET","MARKET","JUNIPER","JUNIPER","WILLOW","WILLOW"})[j],ink)
    file("Thumbtack",0,.97,-.08,.19,.19,.18,red,"SmoothPlastic",nil,"Ball")
   end
   for _,a in {-1,1} do
    local hood=box(room,cf*C(14*a,12.89,17.73*a))
    hood("Hood",0,0,0,10,.46,1.84,ink)
    light(hood("Task light",0,-.33,0,8.92,.23,.58,cream,"Neon"),a>0 and "ffcc85" or "b5dafa",1.67,15)
   end
   l(b("Dispatch", -14,8.86,-19.24,12,2.6,.39,ink),"BRIAR GLEN POLICE\nDISPATCH",gold,"Back")
   for j=0,1 do
    local zc=-12+12*j
    s(b,"Cell",20,2,zc,5,.42,8,iron)
    b("Bunk",20,2.4,zc,4.85,.5,7.86,"847f6e","Fabric")
    b("Pillow",20,2.81,zc-2.61,3.77,.57,1.79,"a79d87","Fabric",yaw(.07),"Ball")
    b("Blanket",20,2.78,zc+2.38,4.72,.28,2.85,"48576c","Fabric")
    b("Skid",14,1,zc-j*3,.38,.25,j==0 and 12 or 6,"725149","CorrodedMetal")
    b("Lintel",14,12.44,zc,.7,1.57,11.98,"293546","DiamondPlate")
    for n=-5,5 do
     if j==1 and n>0 then continue end
     s(b,"Bars",14,5.65,zc+n,.21,11.3,.21,n%4==0 and "564840" or iron,n%4==0 and "CorrodedMetal" or "Metal")
    end
    s(b,"Crossbar",14,11.42,zc,.48,.48,12,iron)
    s(b,"Partition",18.74,5.77,zc-5.89,9.48,11.54,.38,wall,"Concrete")
    l(b("Cell tag",13.83,6.42,zc-2.55,3.22,1,.24,ink,"Metal",yaw(pi/2)),"CELL  0"..(2-j),cream)
   end
   for j=1,4 do b("File",12+j*.85,5.89,14,.69,1,1.76,j==2 and red or cream,"Cardboard",A(0,0,-.12)) end
  elseif i==4 then
   -- School colours and the last roll call. Hang everything above locker height.
   for j=-2,2 do
    local x=-j*4.67
    local u=box(room,cf*C(-22.6,11.46,x)*yaw(-pi/2))
    local dye=j%2==0 and "883e31" or teal
    u("Dowel",0,2.23,0,3.87,.17,.19,gold,"Wood")
    l(u("Pennant",0,0,0,3.29,4.39,.11,dye,"Fabric"),({"B","R","I","A","R"})[j+3],cream)
    u("Hem",0,-1.93,-.08,3.28,.18,.06,gold,"Fabric")
   end
   for j=-5,5 do
    local p=box(room,cf*C(-20.87,0,j*3.31)*yaw(-pi/2))
    s(p,"Locker",0,3.71,0,3.26,7.42,3.23,j%2==1 and teal or "465d66")
    for h=1,3 do p("Slots",0,5.15+h*.48,-1.66,2.15,.17,.1,ink,"CorrodedMetal",A(.29,0,0)) end
    if j%3==0 then l(p("Locker tag",0,4.64,-1.66,1.19,.62,.07,cream),"1"..(15+j),ink) end
    p("Handle",.97,3.81,-1.74,.21,.78,.26,cream)
   end
   for x=9,17,8 do for j=-1,1 do
    local deskZ=j*10-2
    s(b,"Desk",x,2.69,deskZ,4.31,.46,2.61,"986947","Wood")
    local paper=box(room,cf*C(x+.44*j,2.96,deskZ)*yaw(.18*j))
    paper("Workbook",0,0,0,1.38,.07,1.82,cream,"Cardboard")
    paper("Spine",-.61,.036,0,.17,.04,1.83,j>0 and teal or red,"Fabric")
    paper("Pencil",.92,.025,0,.086,.089,1.24,gold,"Wood",yaw(.13*j))
    for _,a in {-1,1} do b("Foot",x+1.72*a,1.23,deskZ,.32,2.46,2.2,iron) end
    local _,u=k.rig(room,"Chair",cf*C(x,0,deskZ+3.17))
    u("Seat",0,1.6,0,2.16,.33,2.16,teal)
    u("Back",0,2.75,.99,2.16,2.41,.22,teal)
    for _,a in {-1,1} do u("Leg",.8*a,.77,0,.22,1.54,1.96,iron) end
   end end
   b("Oak frame",13,6,-19.36,15.75,6.69,.44,"694533","Wood")
   l(b("Board",13,6,-19,15,6,.48,"1f3631","Slate"),"ABSENT  /  24\nPRESENT  /  1","e1e1ca","Back")
   b("Chalk tray",13,2.97,-18.71,15.23,.18,.86,"bb9664","Wood")
   b("Eraser",17,3.26,-18.61,1.61,.4,.59,ink,"Fabric")
   b("Chalk",11.8,3.14,-18.6,.61,.13,.13,cream,"Limestone",yaw(.23))
   b("Wall clock",13,11.83,-19.21,.55,4.11,4.11,ink,"Metal",yaw(pi/2),"Cylinder")
   b("Enamel",13,11.83,-18.9,.13,3.73,3.73,cream,"Metal",yaw(pi/2),"Cylinder")
   b("Hand",13.46,12.1,-18.79,1.24,.21,.09,ink,"Metal",A(0,0,.53))
   b("Hand",13.72,12.14,-18.68,1.78,.09,.11,red,"Metal",A(0,0,.42))
  elseif i==5 then
   cabinet(S,"Decoder","DECODE   /   06",-15,12)
   cabinet(S,"Seal","RELEASE   /   02",15,12)
   for _,a in {-1,1} do
    local x=a*16
    local signal=a<0 and ice or "ff6b45"
    local shell=box(room,cf*C(x,0,-2))
    -- Keep the sight glass clear. The service chase runs from the cap to the ceiling.
    shell("Riser",0,13.5,0,3,3.23,3.23,"775c44","CorrodedMetal",A(0,0,pi/2),"Cylinder")
    shell("Gasket",0,12.23,0,.54,4.32,4.32,ink,"Rubber",A(0,0,pi/2),"Cylinder")
    for _,n in {-1,1} do
     shell("Tie rod",n*3.79,6,3.77,.37,8.27,.37,"879290","Metal")
     shell("Manifold",n*2.85,13.5,0,3,.63,.63,iron,"Metal",A(0,0,pi/2),"Cylinder")
     shell("Brace",n*2.65,11.8,2.85,3.55,.39,.47,ink,"Metal",A(0,0,-n*.59))
     shell("Pressure band",0,6+n*4.15,0,8.17,.32,8.17,"1d262c","DiamondPlate")
    end
    for _,y in {1,11} do s(b,"Collar",x,y,-2,8,2,8,iron,"DiamondPlate") end
    for j=-1,1,2 do b("Indicator",x+j*3.5,6,-5.88,.14,8,.17,signal,"Neon") end
    local glass=s(b,"Containment",x,6,-2,7.6,8,7.6,"458784","Glass")
    glass.Transparency=.67
    light(b("Uplight",x,2.18,-2,6,.31,6,signal,"Neon"),signal,2,14)
    local tag=b("Tag",x,11,-6.06,7,1.42,.17,ink)
    l(tag,a<0 and "01   /   OCCUPIED" or "02   /   VACANT",cream)
    l(shell("Status",0,11,4.07,7,1.42,.17,ink),a<0 and "01   /   OCCUPIED" or "02   /   VACANT",cream,"Back")
    l(shell("Aisle panel",-a*4.07,1,0,6.49,1.35,.17,ink,"Metal",yaw(a*pi/2)),a<0 and "01    /    OCCUPIED" or "02    /    VACANT",signal)
    local panel=box(room,cf*C(a*15,0,12))
    panel("Guard",0,5.48,0,4.96,.13,2.98,signal,"Neon")
    if a<0 then
     panel("Recorder",0,6.45,0,4.62,1.86,2.51,ink)
     for _,n in {-1,1} do
      panel("Spool",n*1.15,6.47,-1.32,.17,1.59,1.59,"bdab89","Metal",yaw(pi/2),"Cylinder")
      panel("Hub",n*1.15,6.47,-1.45,.14,.67,.67,iron,"Metal",yaw(pi/2),"Cylinder")
     end
    else
     for _,n in {-1,1} do
      panel("Key cover",n*2.23,3.38,-1.67,.22,3.46,.64,"b35237","DiamondPlate")
     end
    end
   end
   k.visitor(room,cf*C(-16,2.39,-2),false)
  else
   cabinet(R,"Loot","BURIAL CACHE",14,-13,pi)
   -- The ribs turn up before reaching the aisle. Nothing hangs across a sign.
   for _,depth in {-10,-4,9} do
    for _,a in {-1,1} do
     b("Vault spring",a*19.84,11.48,depth,9.4,1.42,1.32,"736f62","Limestone",A(0,0,-a*.54))
     b("Vault rib",a*7.96,14.29,depth,16.04,1.08,1.24,"655f54","Limestone",A(0,0,-a*.07))
    end
   end
   for _,a in {-1,1} do
    for j=-1,1 do
     local x=a*(j<0 and 20 or 13)
     local u=box(room,cf*C(x,0,j*10)*yaw(.12*j))
     s(u,"Tomb",0,1.13,0,4.61,2.26,7.55,stone,"Slate")
     u("Hollow",0,2.28,0,4,.07,7,ink)
     local lid=u("Lid",.88,2.62,.75,4.84,.62,7.78,"6a675f","Slate",A(.06,.41,.13))
     u("Headstone",0,3.17,3.66,2.75,6.34,.69,wall,"Concrete")
     u("Crown",0,6.29,3.66,.71,2.75,2.75,wall,"Concrete",yaw(pi/2),"Cylinder")
     u("Plinth",0,.28,0,4.93,.52,7.83,"565248","Cobblestone")
     local id=j+2+(a==1 and 3 or 0)
     l(u("Inscription",0,5.22,3.27,2.19,1.88,.11,"383734","Slate"),"UNKNOWN\n0"..id,"bdb59b")
     -- Rest wax on the tilted stone, keeping the flames vertical.
     local wax=box(room,C(lid.CFrame*V(-.76,.31,.04)))
     for n=1,3 do
      local h=.52+.24*((n+id)%3)
      local y=.062*(n-2)
      wax("Wax",(n-2)*.48,y+h*.5,0,h,.31,.31,cream,"SmoothPlastic",A(0,0,pi/2),"Cylinder")
      local flame=wax("Flame",(n-2)*.48,y+h+.16,0,.14,.36,.14,"ffce78","Neon",nil,"Ball")
      if n==2 then light(flame,gold,1.41,9) end
     end
    end
   end
  end
 end
end
