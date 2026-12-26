-- Route 07 | physical set dressing and film props. Baked by Lune, no runtime geometry generator.
-- The bus travels along +X. Other props use -Z forward, except hinged doors which open towards +Z.
local rb=require("@lune/roblox")
local V,C,A,E=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles,rb.Enum
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local function roll(a) return A(0,0,a) end
local function pitch(a) return A(a,0,0) end
local function hex(s) return rb.Color3.fromHex(s) end
local black,rubber,steel,chrome,cream,ochre,hot,red="111a21","151920","455461","a5afa9","efe3bd","d89232","ffb352","aa3325"
local function build(storage,search,make)
 local kit=make("Folder",storage,"OpeningArt")
 local function model(parent,name) return make("Model",parent,name) end
 local function piece(parent,name,frame,size,tone,material,shape)
  local p=make(shape=="Wedge" and "WedgePart" or "Part",parent,name,{
   Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=math.min(size.X,size.Y,size.Z)>.21,
   CFrame=frame,Size=size,Color=hex(tone),Material=E.Material[material or "Metal"],
   TopSurface=E.SurfaceType.Smooth,BottomSurface=E.SurfaceType.Smooth})
  if shape and shape~="Wedge" then p.Shape=E.PartType[shape] end
  return p
 end
 local function at(m,frame)
  return function(name,x,y,z,w,h,d,col,mat,rot,shape)
   return piece(m,name,frame*C(x,y,z)*(rot or C()),V(w,h,d),col,mat,shape)
  end
 end
 local function rig(parent,name,frame)
  local m=model(parent,name)
  local root=piece(m,"Pivot",frame,V(.1,.1,.1),black)
  root.Transparency=1
  m.PrimaryPart=root
  return m,at(m,frame)
 end
 local function bar(m,name,first,last,girth,tone,mat)
  local between=rb.CFrame.lookAt((first+last)*.5,last)
  return piece(m,name,between,V(girth,girth,(last-first).Magnitude),tone,mat)
 end
 local function plate(p,face,words,tint)
  local width=face=="Left" or face=="Right"
  local gui=make("SurfaceGui",p,"Lettering",{Face=E.NormalId[face],LightInfluence=.15,
   CanvasSize=rb.Vector2.new(640,math.max(55,640*p.Size.Y/(width and p.Size.Z or p.Size.X))),MaxDistance=110})
  make("TextLabel",gui,"Type",{BackgroundTransparency=1,Size=rb.UDim2.fromScale(.91,.87),Position=rb.UDim2.fromScale(.045,.065),
   FontFace=rb.Font.fromEnum(E.Font.GothamBold),TextColor3=hex(tint),TextScaled=true,Text=words})
 end
 local function case(kind,site,frame,body,size,col,mat)
  local m=model(search,site.." "..kind)
  m:SetAttribute("Kind",kind)
  m:SetAttribute("Site",site)
  m.PrimaryPart=piece(m,"Case",frame*body,size,col,mat)
  return m,at(m,frame)
 end
 local function use(handle,kind)
  make("ProximityPrompt",handle,"Use",{Enabled=false,ActionText="Search",ObjectText=kind,
   HoldDuration=.55,MaxActivationDistance=7,RequiresLineOfSight=false,KeyboardKeyCode=E.KeyCode.E,GamepadKeyCode=E.KeyCode.ButtonX})
 end
 local props={}
 function props.drawer(site,cf)
  local m=case("Drawer",site,cf,C(0,0,-.05),V(5.75,2.56,.12),"392a23","Wood")
  local front,f=rig(m,"Front",cf)
  f("Oak",0,0,.06,5.54,2.37,.18,"996c47","Wood")
  f("Inset",0,0,.17,5.03,1.85,.08,"714932","WoodPlanks")
  f("Escutcheon",0,.23,.235,1.91,.56,.065,"443328")
  use(f("Handle",0,.23,.4,1.56,.22,.3,"e6b462"),"Drawer")
  f("Felt",0,.1,-.63,5.31,.13,1.38,"2a3d37","Fabric")
  for _,s in {-1,1} do f("Side",s*2.6,.51,-.64,.16,.97,1.33,"724931","Wood") end
  f("Tickets",-.83,.28,-.49,1.36,.19,.69,cream,"SmoothPlastic",yaw(.18))
  f("D cell",.95,.38,-.55,1.1,.4,.4,"b08a55","Metal",yaw(-.15),"Cylinder")
 end

 -- Both doors hinge about the left jamb. Their handles stay on the moving leaf.
 function props.fridge(site,cf)
  local enamel="98b5a6"
  local m,b=case("Fridge",site,cf,C(0,3.64,-1.78),V(4.2,7.25,.33),enamel)
  local inner=b("Liner",0,3.57,-1.58,3.88,6.76,.16,"bac5b4","SmoothPlastic")
  inner.CastShadow=false
  for _,s in {-1,1} do
   local p=b("Jamb",s*1.99,3.64,.02,.25,7.25,3.63,enamel)
   p.CanCollide=true p.CanQuery=true
  end
  for _,y in {.52,2.22,4.06,5.35,7.15} do
   local rack=b("Rack",0,y,.03,4.06,.2,3.59,y==7.15 and enamel or "d8e1ce")
   rack.CanCollide=true rack.CanQuery=true
  end
  local grille=b("Kick plate",0,.32,0,4.18,.62,3.74,steel)
  -- The plinth and spine keep the aisle clear when the fridge swings open.
  for _,p in {grille,m.Case} do p.CanCollide=true p.CanQuery=true end
  b("Milk",-1.08,3.04,.91,1.04,1.45,1.15,cream,"SmoothPlastic")
  b("Band",-1.08,3.26,.91,1.06,.44,1.17,"518197")
  b("Tin",.74,2.85,1.04,1.07,.83,.83,red,"Metal",roll(pi/2),"Cylinder")
  b("Cold packs",.47,4.43,.58,1.96,.55,1.71,"79a5b0","SmoothPlastic")
  local _,f=rig(m,"Front",cf*C(-2.08,.67,1.92))
  f("Enamel",2.08,2.36,0,4.13,4.72,.41,enamel)
  f("Seal",2.08,4.75,0,4.15,.14,.38,black,"Rubber")
  f("Ice box",2.08,5.63,0,4.15,1.68,.42,enamel)
  f("Chrome",2.08,4.9,.23,4.1,.085,.09,chrome)
  f("Emblem",1.1,5.91,.23,1.42,.29,.08,"f3d994")
  f("List",2.04,3.31,.24,1.14,1.59,.055,cream,"SmoothPlastic",roll(-.12))
  f("Magnet",2,3.94,.32,.44,.44,.15,red,"SmoothPlastic",yaw(pi/2),"Cylinder")
  for _,y in {2.17,4.01} do f("Mount",3.56,y,.37,.32,.31,.47,steel) end
  use(f("Handle",3.56,3.09,.61,2.03,.23,.23,"e1d6ab","Metal",roll(pi/2),"Cylinder"),"Fridge")
 end

 function props.cabinet(site,cf)
  local m,b=case("Cabinet",site,cf,C(0,1.71,-.85),V(3.58,3.42,.28),"65312b")
  b("Stand",0,-1.46,-.02,3.37,2.96,1.61,"384342","DiamondPlate")
  b("Foot",0,-2.84,-.02,3.58,.23,1.81,black)
  for _,s in {-1,1} do b("Jamb",1.7*s,1.71,.01,.18,3.42,1.66,"7e3027") end
  for _,y in {.09,1.6,3.33} do b("Shelf",0,y,-.05,3.43,.17,1.77,"c6baa3") end
  b("Gauze",-.59,2.07,.07,1.59,.76,1.08,cream,"Fabric")
  for _,x in {-.77,.1,.96} do b("Vial",x,.72,.25,1.06,.57,.57,x==.1 and "f4e3b1" or "cb9153","Plastic",roll(pi/2),"Cylinder") end
  local _,f=rig(m,"Front",cf*C(-1.79,0,.92))
  f("Baked enamel",1.79,1.71,0,3.55,3.38,.24,"973829")
  f("Band",1.79,.37,.14,3.54,.1,.04,hot,"Neon")
  for _,r in {0,pi/2} do f("Rescue",1.58,1.86,.14,1.79,.55,.05,cream,"SmoothPlastic",roll(r)) end
  use(f("Handle",3.15,1.81,.29,.2,1,.39,chrome),"Cabinet")
 end

 function props.feeder(frame)
  local m=model(search.Parent,"South service")
  local b=at(m,frame)
  local pad=b("Footing",0,-.26,-.6,8.25,.8,3.87,"626463","Concrete")
  local tower=b("Transformer",0,3.46,-1.63,6.85,6.94,1.88,"384e51","DiamondPlate")
  for _,p in {pad,tower} do p.CanCollide=true p.CanQuery=true end
  b("Eave",0,7.24,-.73,7.46,.36,4.15,"43575c","Metal",pitch(.08))
  b("Edge",0,7.04,1.31,7.4,.2,.14,ochre)
  for _,s in {-1,1} do
   b("Jamb",s*3.23,3.51,-.23,.3,6.95,1.05,steel)
   for _,y in {2.37,2.66,2.95,3.24,3.53} do b("Louver",s*2.47,y,-.54,1.09,.11,.47,black,"Metal",pitch(.43)) end
   for i=1,3 do b("Ceramic",s*2.32,7.38+.34*i,-1.34,.22,1,1,"b5ada1","CeramicTiles",roll(pi/2),"Cylinder") end
   b("Contact",s*2.32,7.99,-1.34,.34,2.15,.34,"7a644b")
  end
  plate(b("Circuit",0,6.4,.22,5.95,.9,.45,black),"Back","01   •   SOUTH FEEDER",hot)
  plate(b("Voltage",2.44,4.91,-.48,1.18,1.52,.13,ochre),"Back","⚡",black)
  b("Busbar",0,9.04,-1.34,4.93,.22,.22,"886143")
 end
 -- Original cast. Individual limb names are animation bindings, the feet straddle the origin.
 for _,name in {"Passenger","Shadow"} do
  local actor,b=rig(kit,name,C())
  local shadow=name=="Shadow"
  local coat=shadow and "11181d" or "b96a22"
  local skin=shadow and "05080c" or "a87557"
  local hat=shadow and "0b1116" or "254e52"
  local cloth=shadow and "090d0f" or "253443"
  local hip=shadow and 3.03 or 2.32
  local arms=shadow and 3.2 or 2.23
  b("Coat",0,hip+1.04,0,1.85,2.13,1.03,coat,"Fabric")
  b("Hem",0,hip+.01,0,2.04,.4,1.19,coat,"Fabric")
  b("Hood",0,hip+1.93,.26,2.02,.97,1.34,coat,"Fabric",pitch(-.32),"Ball")
  b("Head",0,hip+2.7,-.07,1.34,1.33,1.28,skin,"SmoothPlastic",nil,"Ball")
  b("Knit",0,hip+3.1,-.02,1.49,.93,1.43,hat,"Fabric",nil,"Ball")
  b("Cuff",0,hip+2.96,-.05,.31,1.54,1.51,hat,"Fabric",roll(pi/2),"Cylinder")
  for _,s in {-1,1} do
   local side=s<0 and "Left" or "Right"
   b(side.."Arm",s*1.265,hip+2.02-arms/2,0,.7,arms,.9,coat,"Fabric",roll(s*.067))
   b(side.."Leg",s*.48,hip/2,0,.81,hip,.93,cloth,"Fabric")
   if not shadow then
    b("Eye",s*.235,hip+2.66,-.658,.102,.17,.077,black,"SmoothPlastic",nil,"Ball")
    b("Yoke",s*.63,hip+1.51,-.525,.26,1.14,.045,"deca83","Fabric")
    b("Pocket",s*.57,hip+.59,-.572,.55,.42,.13,"8e491d","Fabric",roll(-s*.12))
    b("Snap",s*.56,hip+.67,-.653,.08,.08,.04,chrome)
   end
  end
  if not shadow then
   b("Zip",0,hip+.94,-.552,.044,1.98,.08,steel)
   b("Scarf",0,hip+2,-.17,.41,1.74,1.41,hat,"Fabric",roll(pi/2),"Cylinder")
   b("Scarf end",.26,hip+1.47,-.69,.36,.91,.15,hat,"Fabric",roll(.14))
   b("Rucksack",0,hip+.9,.82,1.77,1.85,.94,"374942","Fabric")
   b("Flap",0,hip+1.18,1.31,1.81,.73,.12,"596651","Fabric")
   b("Buckle",0,hip+.86,1.4,.43,.38,.1,chrome)
   b("Label",.43,hip+3.01,-.693,.23,.24,.08,cream,"Fabric",yaw(-.5))
  else
   b("Collar",0,hip+2,-.05,.78,1.78,1.43,black,"Fabric",roll(pi/2),"Cylinder")
  end
 end

 -- Hinged road closure. Two independent bases let the halves tumble in opposite directions.
 do
  local m=rig(kit,"Roadblock",C())
  for _,s in {-1,1} do
   local frame=C(0,0,s*5.45)
   local wing,b=rig(m,s<0 and "Left" or "Right",frame)
   for _,z in {-4.04,4.04} do
    b("Foot",0,.19,z,3.8,.36,1.18,rubber)
    for _,side in {-1,1} do
     b("Brace",side*.65,2.04,z,.33,4.58,.5,"8b7560","Wood",roll(side*.285))
    end
    b("Pin",0,4.03,z,.54,.54,.87,chrome,"Metal",yaw(pi/2),"Cylinder")
   end
   for _,y in {1.51,3.55} do
    b("Reflector",-.73,y,0,.34,1.19,10.72,"e9cda2","Wood")
    for k=-3,3 do b("Chevron",-.912,y,k*1.43,.045,1.43,.81,"c4471f","SmoothPlastic",pitch(s*.58)) end
    for _,z in {-4.04,4.04} do b("Bolt",-.96,y,z,.12,.17,.17,steel,"Metal",nil,"Cylinder") end
   end
   b("Case",0,5.29,s*4,.89,2.68,1.12,black)
   b("Beacon",-.39,6.89,s*4,.43,1.68,1.68,steel,"Metal",nil,"Cylinder")
   b("Lens",-.64,6.89,s*4,.33,1.34,1.34,hot,"Neon",nil,"Cylinder")
   plate(b("Closure",-.95,7.49,-s*1.13,.25,2.26,6.54,"76271f"),"Left",s<0 and "ROAD" or "CLOSED",cream)
   for _,z in {-2,2} do b("Bracket",-.79,5.67,-s*1.13+z,.14,4.8,.19,steel) end
  end
 end

 -- Weathered pole with back-to-back civil defence horns.
 do
  local m,b=rig(kit,"Siren",C())
  local function disk(n,x,y,r,w,tint)
   return b(n,x,y,0,w,r,r,tint,"Metal",nil,"Cylinder")
  end
  for k=0,2 do b("Foot",0,.2+.39*k,0,.4,3.34-.72*k,3.34-.72*k,steel,"Metal",roll(pi/2),"Cylinder") end
  b("Pole",0,5.76,0,10.79,.57,.57,"667476","Metal",roll(pi/2),"Cylinder")
  b("Junction",0,3.65,-.52,1.92,2.25,.93,"435458")
  plate(b("Frequency",0,3.72,-1.03,1.69,.94,.105,black),"Front","EAS   /   07",hot)
  b("Wire",0,7.91,-.48,.11,6.72,.11,black)
  b("Rotator",0,11.26,0,1.57,2.12,1.47,"825836")
  for _,s in {-1,1} do
   for k=1,5 do disk("Horn flare",s*(.55+k*.48),11.54,.78+.084*k*k,.51,"a99974") end
   disk("Rim",s*3.12,11.54,3.12,.23,chrome)
   disk("Mouth",s*3.25,11.54,2.83,.06,black)
   disk("Driver",s*3.31,11.54,1.04,.24,"92836c")
  end
  b("Beacon",0,12.86,0,1.34,1.15,1.15,"ff4b24","Neon",roll(pi/2),"Cylinder")
  b("Cap",0,13.52,0,.18,1.35,1.35,steel,"Metal",roll(pi/2),"Cylinder")
 end

 -- Fracture fragments, centred at the original panel, long grain for wood, angular flints for glass.
 for _,name in {"GlassBurst","WoodBurst"} do
  local glass=name=="GlassBurst"
  local m,b=rig(kit,name,C())
  for j=0,23 do
   local a=j*2.39996
   local x,y=math.sin(a)*math.sqrt(j/24),math.cos(a)*math.sqrt(j/24)
   local w=.19+(j*7%11)*.059
   local h=glass and .37+j%5*.21 or .63+j%7*.39
   local tone=glass and (j%3==0 and "d2edf8" or "86acbb") or (j%2==0 and "9b6747" or "66422c")
   local p=b(glass and "Shard" or "Splinter",x*(glass and 4.2 or 2.19),y*(glass and 2.44 or 3.2),
    math.sin(a*4)*.17,glass and .072 or .18,h,w,tone,glass and "SmoothPlastic" or "Wood",
    roll(glass and a or x*.15)*A(.16*math.sin(a),pi/2+.21*x,0),if j%3==1 then nil else "Wedge")
   if glass then p.Transparency=.22 p.Reflectance=.33 end
  end
 end
 -- Full-scale 42-stud coach for the arrival. No collision mesh is needed on the film copy.
 do
  local coach,b=rig(kit,"Wreck",C())
  local enamel,vinyl,lining,paint="c98127","325253","a5ab99","786147"
  local function glass(p,t)
   p.Transparency=t or .67 p.Reflectance=.075 p.CastShadow=false
  end
  local function glow(p,col,range,strength)
   make("PointLight",p,"Glow",{Color=hex(col),Brightness=strength,Range=range,Shadows=false})
  end
  b("Chassis",0,1.58,0,40.94,1.06,9.72,black)
  b("Deck",0,2.53,0,41.9,1.03,10.92,steel,"DiamondPlate")
  b("Aisle",-.4,3.07,0,40.63,.07,3.25,"212e33","Rubber")
  b("Roof",0,10.83,0,42.56,.54,11.29,cream)
  b("Headlining",0,10.47,0,41.54,.22,10.79,lining)
  for _,s in {-1,1} do
   b("Sill",0,3.95,s*5.32,42,4.5,.47,enamel)
   b("Lining",0,4.46,s*5.01,41.4,3.02,.15,lining)
   b("Drip rail",0,10.39,s*5.31,42,.59,.61,ochre)
   b("Window rim",0,5.93,s*5.12,41.9,.2,.67,black)
   for _,y in {2.95,4.84,5.41} do b("Coach stripe",0,y,s*5.59,41.98,.29,.17,black) end
   for j=0,10 do
    local x=j*4.1-20.5
    b("Frame",x,8.11,s*5.26,.36,4.56,.56,ochre)
    b("Gasket",x,8.08,s*5,.44,4.28,.16,rubber,"Rubber")
    if j<10 then
     glass(b("Window",x+2.05,8.1,s*5.25,3.86,4.12,.13,"587381","SmoothPlastic"),.69)
     b("Rail",x+2.05,8.96,s*5.24,3.97,.12,.24,steel)
    end
   end
   b("Aisle rail",-1,9.46,s*1.96,36.4,.135,.135,chrome,"Metal",nil,"Cylinder")
   for k=-3,3 do
    b("Stanchion",k*5.1,9.91,s*1.96,.12,.96,.12,steel)
    if k<3 then
     b("Loop",k*5.1+1,9.01,s*1.96,.11,1,.07,"513e2e","Leather",roll(-.13))
     b("Grip",k*5.1+1.06,8.53,s*1.96,.12,.14,.72,cream)
    end
   end
   for _,x in {-13,13} do
    local z=s*5.47
    b("Wheel well",x,2.5,z,1.41,5.27,5.27,"262b2f","Metal",yaw(pi/2),"Cylinder")
    b("Tyre",x,2.44,z+s*.3,1.45,4.88,4.88,rubber,"Rubber",yaw(pi/2),"Cylinder")
    b("Rim",x,2.44,z+s*1.04,.22,2.89,2.89,chrome,"Metal",yaw(pi/2),"Cylinder")
    b("Hub",x,2.44,z+s*1.19,.33,1.97,1.97,steel,"Metal",yaw(pi/2),"Cylinder")
    for j=0,5 do
     b("Lug",x+math.cos(j*pi/3)*.69,2.44+math.sin(j*pi/3)*.69,z+s*1.4,.16,.22,.22,chrome,"Metal",yaw(pi/2),"Cylinder")
    end
   end
   -- The two banks leave an unobstructed centre aisle and standing space by the driver.
   for k=0,6 do
    local x=-17.91+4.57*k
    local z=s*3.32
    b("Seat leg",x,3.61,z,.63,1.18,2.35,steel)
    b("Cushion",x,4.29,z,2.62,.54,3.22,vinyl,"Fabric")
    b("Seat back",x-1.24,5.51,z,.54,3.55,3.3,vinyl,"Fabric",roll(.065))
    b("Piping",x-1.35,7.26,z,.59,.12,3.38,"577060","Fabric")
    b("Headrest",x-1.33,6.86,z,.63,.77,2.86,"3c5e58","Fabric",roll(.065))
    b("Hand hold",x-1.73,6.7,z,.12,.14,1.49,chrome)
    for _,d in {-1,1} do b("Bracket",x-1.62,6.7,z+d*.69,.32,.14,.14,chrome) end
   end
   for _,x in {-21,21} do
    b("Lamp bezel",x,3.52,3.86*s,.56,1.46,1.46,black,"Metal",nil,"Cylinder")
    local lens=b("Lamp",x*1.016,3.52,s*3.86,.24,1.16,1.16,x>0 and "ffdf9e" or "ef3926","Neon",nil,"Cylinder")
    if x>0 then
     make("SpotLight",lens,"Headlight",{Face=E.NormalId.Right,Range=49,Angle=52,Color=hex("ffdea1"),Brightness=4})
    end
    b("Marker",x*1.011,9.95,s*4.33,.16,.43,.76,x>0 and hot or red,"Neon")
   end
   b("Bumper",21*s,1.94,0,.86,.92,11.53,steel)
   b("Rub strip",21.47*s,1.93,0,.14,.46,11.4,black,"Rubber")
   b("Mirror arm",20.35,7.38,s*6.04,.23,.24,1.78,steel)
   b("Mirror",20.41,7.52,s*6.99,.42,2.09,1.1,rubber,"Rubber",yaw(-s*.29))
   b("Silver",20.19,7.52,s*6.93,.06,1.85,.88,"708e95","Metal",yaw(-s*.29)).Reflectance=.4
  end
  for _,x in {-15,-6,3,12,18} do
   b("Fixture",x,10.31,0,2.84,.13,1.65,steel)
   local tube=b("Tube",x,10.21,0,2.44,.08,1.28,x==12 and "554e3d" or "ffe9bf",x==12 and "Plastic" or "Neon")
   if x~=12 then glow(tube,"fbd6a1",12,.86) end
  end
  b("Rear wall",-20.72,6,0,.51,8.96,10.8,enamel)
  b("Emergency exit",-20.4,6.71,0,.24,6.96,4.16,steel)
  glass(b("Rear pane",-20.24,7.5,0,.11,3.37,3.42,"42515c","SmoothPlastic"),.26)
  plate(b("Exit",-20.24,9.64,0,.18,.68,4.18,"932e1e"),"Right","EMERGENCY EXIT",cream)
  b("Nose",20.51,3.47,0,.98,4.53,10.84,enamel)
  b("Radiator",21.06,3.76,0,.16,2.33,5.08,black)
  for j=-2,2 do b("Grille",21.19,3.76+j*.41,0,.17,.12,4.87,steel) end
  b("Destination box",20.26,9.93,0,1.47,1.47,10.7,enamel)
  plate(b("Side route",0,8.34,-5.97,21,3.29,.44,black),"Front","07   /   LAST BUS",hot)
  b("Entry",18,5,-5.85,5.24,9.92,.45,black)
  for _,side in {-1,1} do
   b("Pane",18+side*1.21,6,-6.12,2.11,7.48,.23,"49616a","Glass")
   b("Seal",18+side*1.21,4.91,-6.28,2.11,.17,.13,rubber)
  end
  plate(b("Route",21.06,9.92,0,.23,1.07,7.59,black),"Right","07   BRIAR GLEN",hot)
  for _,s in {-1,1} do
   glass(b("Windshield",20.86,7.42,s*2.63,.1,3.49,5.17,"607986","SmoothPlastic"),.86)
   b("Windshield seal",20.66,7.43,s*5.14,.55,3.57,.48,rubber)
   bar(coach,"Wiper",V(20.96,5.63,s*3.54),V(20.96,6.14,s*1.47),.079,black)
   bar(coach,"Blade",V(21,6.18,s*.51),V(21,6.05,s*3.39),.11,rubber)
  end
  b("Centre post",20.82,7.44,0,.15,3.66,.13,black)
  b("Dash",19.68,5.3,0,2.14,1.21,10.23,"29363b")
  b("Ledge",19.27,5.94,0,2.76,.14,10.23,rubber)
  b("Map",19.33,6.04,-2.6,1.4,.05,2.46,cream,"SmoothPlastic",yaw(-.25))
  for k=1,4 do b("Vent",19.45,6.03,1.5+k*.57,.76,.06,.25,steel) end
  plate(b("Notice",19.41,9.88,2.92,.12,.77,3.71,"63271f"),"Left","STAND BEHIND LINE",cream)
  plate(b("Number",19.41,9.88,-3.04,.12,.8,2.43,black),"Left","NO.   0704",hot)
  b("Mirror stalk",18.92,9.69,0,.21,1.53,.18,steel)
  b("Rear view",18.83,9.04,0,.28,.76,2.74,black,"Metal",yaw(.13))
  b("Glass",18.67,9.04,.02,.085,.61,2.52,"7b9296","Metal",yaw(.13)).Reflectance=.37
  b("Step rail",14.65,5.4,-4.7,.15,4.75,.15,ochre)
  b("Safety bar",14.65,7.72,-3.55,.15,.15,2.4,ochre)
  b("Handrail",14.65,5.42,-2.37,.16,4.74,.16,ochre)
  b("Fare box",16.48,4.68,-1.31,1.33,3.31,1.51,steel)
  b("Reader",16.47,6.43,-1.31,1.41,.39,1.56,black)
  glow(b("Validator",15.75,6.4,-1.31,.08,.16,.92,"72ddba","Neon"),"65c5b4",4,.35)
  b("Safety line",13.81,3.131,0,.21,.027,10.03,ochre)
  b("Pedestal",16,3.71,2.92,1.21,1.32,1.49,black)
  b("Driver seat",16,4.41,2.92,2.42,.38,2.66,rubber)
  b("Driver back",14.84,5.63,2.92,.51,2.64,2.66,rubber,"Rubber",roll(.12))
  b("Column",18.14,5.63,2.92,1.87,.29,.29,steel,"Metal",roll(-.56),"Cylinder")
  local center=C(17.81,6.01,2.93)*roll(-.5)
  for j=1,12 do
   local a=j*pi/6
   piece(coach,"Wheel",center*pitch(a)*C(0,1,0),V(.13,.12,.56),rubber,"Rubber")
  end
  piece(coach,"Spoke",center,V(.13,.16,2),steel)
  piece(coach,"Horn",center,V(.36,.64,.64),black,"Rubber","Cylinder")
  for j=0,4 do b("Switch",18.54,5.6,.1+j*.29,.22,.27,.17,j==1 and hot or "64878b","Neon") end
  local driver,d=rig(coach,"Driver",C(16,4.58,2.92))
  d("Uniform",0,1.05,0,1.15,2.32,1.97,"263846","Fabric",roll(-.13))
  d("Collar",.15,2.06,0,1.26,.33,1.69,cream,"Fabric")
  d("Neck",.18,2.24,0,.57,.65,.78,"ac7656","SmoothPlastic")
  d("Head",.22,2.86,0,1.19,1.41,1.32,"a67351","SmoothPlastic",nil,"Ball")
  d("Hair",-.14,3.03,0,.76,1.07,1.37,"392e26","Fabric",nil,"Ball")
  d("Cap",.2,3.43,0,.58,1.67,1.79,"1d2d35","Fabric",roll(pi/2-.12),"Cylinder")
  d("Band",.18,3.28,0,.12,1.7,1.81,"b18643","Fabric",roll(pi/2-.12),"Cylinder")
  d("Visor",.86,3.22,0,.95,.13,1.58,rubber,"SmoothPlastic",roll(-.1),"Ball")
  for _,s in {-1,1} do
   d("Ear",.1,2.85,.63*s,.26,.42,.19,"af8062","SmoothPlastic",nil,"Ball")
   d("Elbow",.42,1.43,1.1*s,.63,1.25,.59,"354954","Fabric",roll(.46))
   d("Sleeve",1.01,1.17,1.06*s,1.18,.48,.52,"354954","Fabric",roll(.39))
   d("Fist",1.71,1.41,.98*s,.56,.51,.45,"a67351","SmoothPlastic",nil,"Ball")
   d("Leg",.91,.18,s*.59,2.07,.69,.76,"263846","Fabric")
  end
  -- Brittle laminated glass: a small star on the passenger side with fine crazing toward the seals.
  local damage,t=rig(coach,"Damage",C())
  local origin=V(20.78,7.67,-3.21)
  for k=0,8 do
   local a=k*2*pi/9
   local len=1.23+.43*math.sin(k*4)
   local first=origin+V(0,.35*math.sin(a),.41*math.cos(a))
   local last=origin+V(0,len*.79*math.sin(a+.23),len*math.cos(a+.23))
   bar(damage,"Star",origin,first,.041,"c9e2e1","SmoothPlastic").Transparency=.16
   bar(damage,"Hairline",first,last,.024,"becfce","SmoothPlastic").Transparency=.32
   bar(damage,"Split",first,first+V(0,.47*math.sin(a-.53),.57*math.cos(a-.53)),.021,"b3c9c7","SmoothPlastic").Transparency=.42
  end
  t("Crumple",21.6,2.8,-3.86,1.16,.64,4.79,steel,"DiamondPlate",A(.3,.39,.17))
  t("Peel",21.44,4.04,-4.46,.62,2.32,2.6,ochre,"Metal",A(-.27,-.49,0),"Wedge")
  t("Broken rail",20.57,4.87,-6.44,.52,1.28,6.25,"a25f35","Wood",A(.55,-.22,.14))
  t("Splinter",18.97,5.74,-6.52,3.44,.46,.38,"e4b480","Wood",A(.33,.4,.4))
  t("Warning",18.26,6.21,.56,.21,.35,.47,"ff4723","Neon")
 end
 -- Reuse the trim on the lightweight parked coach after the opening shot.
 function props.parked(parent,frame)
  local trim={Bumper=true,["Rub strip"]=true,["Mirror arm"]=true,Mirror=true,
   ["Drip rail"]=true,Radiator=true,Grille=true,Route=true,Hub=true,Rim=true}
  for _,p in kit.Wreck:GetChildren() do
   if trim[p.Name] then
    local copy=p:Clone()
    if copy.Name=="Route" then copy.Name="Front route" end
    -- The permanent coach has narrower tyres.
    local dz=(p.Name=="Rim" or p.Name=="Hub") and -.31*math.sign(p.CFrame.Z) or 0
    copy.CFrame=frame*C(0,0,dz)*p.CFrame
    copy.Parent=parent
   end
  end
 end
 props.polish=require("./polish")(storage,make,kit,at,rig,plate,bar)
 return props
end
return build
