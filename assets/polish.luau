-- Route 07. Authored in studs, with model pivots shared by the client animators.
local rb=require("@lune/roblox")
local V,C,A,E=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles,rb.Enum
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local function roll(a) return A(0,0,a) end
local function pitch(a) return A(a,0,0) end
local navy,teal,aqua,linen,gold,brass,iron,ash,wood,rust,red="13212a","254b4b","8af2cf","efdfbc","ffbd60","b99056","45515c","8b9b9e","865336","864532","b1382a"
return function(storage,make,film,at,rig,plate,bar)
 local art=make("Folder",storage,"PolishArt")
 local out={}
 local function solid(p)
  p.CanCollide=true p.CanQuery=true p.CastShadow=true
  return p
 end
 local function use(p,action,name,distance,on)
  make("ProximityPrompt",p,"Use",{ActionText=action,ObjectText=name,MaxActivationDistance=distance,Enabled=on==true,
   HoldDuration=.18,RequiresLineOfSight=false,KeyboardKeyCode=E.KeyCode.E,GamepadKeyCode=E.KeyCode.ButtonX})
  return p
 end
 local function label(p,str,tint,face)
  plate(p,face or "Back",str,tint)
  p.Lettering.MaxDistance=60
  return p
 end
 local function power(p,id)
  p:SetAttribute("Circuit",id)
  return p
 end
 local coach=film.Wreck:Clone()
 coach.Name="Coach"
 coach.Damage:Destroy()
 for _,p in coach:GetDescendants() do
  if p.Name=="Window" then p.Transparency=.84 end
 end
 coach.Parent=art
 local function terminal(lobby,origin,lamp)
  local b=at(lobby,origin)
  solid(b("Plinth",0,-2.45,0,49,4.88,26,"4b4843","Concrete"))
  local function truss(x,z,dx,dy,w)
   return b("Knee",x,13+dy*.5,z,math.sqrt(dx*dx+dy*dy),w,.44,brass,"Metal",roll(math.atan2(dy,dx)))
  end
  -- Enamel wainscot, glazed concourse and projecting ticket canopy.
  solid(b("Wall",0,8,13.5,50,16,1,teal,"Brick"))
  solid(b("Roof",0,16.35,0,52,.72,29,navy,"Slate"))
  solid(b("Sill",0,1,-13.5,50,2,1,teal,"Brick"))
  solid(b("Header",0,13.6,-13.5,50,4.8,1,teal,"Brick"))
  local glass=solid(b("Glass",0,6.6,-13.55,48,9.2,.17,"8fadae","SmoothPlastic"))
  glass.Transparency=.85 glass.Reflectance=.05 glass.CastShadow=false
  b("Transom",0,9.48,-13.14,48,.24,.46,brass)
  b("Window seat",0,2,-13.17,48,.27,1.52,wood,"Wood")
  for k=-3,3 do b("Mullion",7*k,6.66,-13.2,.21,9.5,.54,navy) end
  for _,s in {-1,1} do
   local function side(z,width)
    solid(b("Wall",s*24.5,8,z,1,16,width,teal,"Brick"))
    b("Kick",s*23.96,1.83,z,.21,3.14,width,"172e33","WoodPlanks")
    b("Rail",s*23.84,3.45,z,.31,.17,width,brass)
   end
   if s<0 then
    side(-6,16) side(12.5,3)
    solid(b("Lintel",-24.5,13,6.5,1,6,9,teal,"Brick"))
    label(b("Annex sign",-23.72,11.46,6.5,9.65,1.8,.32,navy,"Metal",yaw(pi/2)),"ARCADE  /  GALLERY",gold)
   else side(0,28) end
   for z=-12,12,6 do
    if s<0 and z==6 then continue end
    b("Pier",s*23.6,8,z,.74,15.8,.79,navy)
    b("Ironwork",s*23.58,11.8,z,1.08,.5,1.1,brass)
    truss(s*21.1,z,-s*5,2.7,.44)
    if s>0 then b("Rafter",0,15.7,z,48,.62,.68,iron) end
   end
   local x=s*6.3
   local tint=s<0 and aqua or gold
   local pad=lobby.Bays[s<0 and "1" or "2"]
   local q=at(pad,origin*C(x,0,-8.26))
   for _,h in {-1,1} do
    q("Hanger",h*3.58,12.72,0,.13,5.72,.13,brass)
    q("Column",h*1.84,1.78,0,.44,3,.44,iron)
    q("Foot",h*1.84,.5,0,1.06,.34,1.1,brass)
    local mode=h<0
    local p=q(mode and "Mode" or "Difficulty",h*1.84,3.29,.12,3.37,1.11,.36,navy,"Metal",pitch(-.36))
    label(p,mode and "MODE" or "LEVEL",tint)
    use(p,"Vote",mode and "Mode" or "Difficulty",6,true)
    q("Selector",h*1.84,2.57,.19,2.97,.1,.28,tint,"Neon")
   end
   for i=1,6 do b("Guide",x,.322,1.9+i*1.44,1.14,.033,.38,brass,"Metal") end
   -- Long slatted benches with metal end supports.
   local bench=at(lobby,origin*C(s*14.3,0,10.7))
   solid(bench("Bench",0,1.68,0,10.8,.44,2.9,wood,"WoodPlanks"))
   for j=1,3 do bench("Backrest",0,2.03+.67*j,1.32,10.8,.5,.29,wood,"Wood",pitch(.12)) end
   for _,u in {-1,1} do
    bench("Leg",u*4.32,1.1,0,.34,1.52,2.31,iron)
    bench("Arm",u*4.32,2.78,0,.34,.24,2.9,brass)
    bench("Support",u*4.32,2.91,1.51,.3,3.25,.34,iron)
   end
   for _,z in {-5,6} do
    local x0=s*14.6
    b("Cord",x0,13.71,z,.11,4.43,.11,navy)
    b("Shade",x0,11.62,z,.66,3.68,3.68,teal,"Metal",roll(pi/2),"Cylinder")
    local bulb=b("Oil lamp",x0,11.22,z,.36,2.8,2.8,"ffe3ae","Neon",roll(pi/2),"Cylinder")
    lamp(bulb,"ffe0b3",1.65,25)
   end
  end
  -- Enameled split-flap display, framed by a fine brass line.
  b("Frame",0,13.06,-7.97,20.7,4.76,.45,brass)
  label(b("Timetable",0,13.06,-7.67,20.28,4.4,.33,navy),"ROUTE 07   /   DEPARTURES",gold)
  label(b("Depot sign",0,12.5,-14.34,27,3.44,.55,navy),"BRIAR GLEN   •   ROUTE 07",linen,"Front")
  label(b("Concourse",0,11.6,12.84,22,2.47,.45,navy),"BRIAR GLEN    /    TRANSIT AUTHORITY",gold,"Front")
  -- Each side of the station has a tiled border, route diagram and enamel arrows.
  for _,s in {-1,1} do
   local k=at(lobby,origin*C(s<0 and -61.48 or 23.36,0,6.4)*yaw(-s*pi/2))
   k("Frame",0,6.89,0,8.91,5.52,.32,brass)
   k("Diagram",0,6.89,.18,8.55,5.14,.1,"d2c69d")
   label(k("Line",0,8.64,.26,8.25,1.36,.12,navy),"07    /    BRIAR GLEN",linen)
   for i,stop in {"MARKET","JUNIPER","WILLOW"} do
    local x=(i-2)*2.75
    k("Track",x,6.98,.26,2.8,.21,.08,teal)
    k("Dot",x,6.98,.34,.12,.6,.6,red,"Metal",yaw(pi/2),"Cylinder")
    label(k("Stop",x,5.72,.29,2.59,.77,.11,"d2c69d"),stop,navy)
   end
   local name=s<0 and "‹   OUTFITTER" or "TRAVEL LOG   ›"
   label(b("Directions",s*16.49,12.68,-12.94,9.93,2.06,.29,navy),name,linen)
   b("Border",s*16.25,.31,0,.19,.04,26,brass)
   b("Wall rail",s*12,4.82,12.87,23.96,.16,.21,brass)
   for j=-6,6 do
    b("Tile",s*17.15,.318,j*1.96,1.54,.038,1.56,j%2==0 and "ac9877" or "334642","CeramicTiles")
   end
  end
  -- The hands on the ticket hall clock are stopped just before midnight.
  local dial=at(lobby,origin*C(-15.24,8.76,12.48)*yaw(pi))
  for i,face in {{6.21,navy},{5.94,brass},{5.62,linen}} do
   dial("Clock",0,0,.16*i,.23,face[1],face[1],face[2],"Metal",yaw(pi/2),"Cylinder")
  end
  for k=1,12 do
   local a=pi*k/6
   dial("Hour",2.33*math.sin(a),2.33*math.cos(a),.64,.16,k%3==0 and .61 or .39,.09,navy,"Metal",roll(-a))
  end
  dial("Hand",-.54,.93,.73,.12,2.17,.085,navy,"Metal",roll(.525))
  dial("Hand",-.05,.76,.82,.22,1.57,.085,navy,"Metal",roll(.064))
  dial("Pin",0,0,.91,.14,.42,.42,red,"Metal",yaw(pi/2),"Cylinder")
  local notice=at(lobby,origin*C(14.68,8.03,12.53)*yaw(pi))
  notice("Bulletin",0,0,0,10.91,5.34,.34,wood,"Wood")
  for j=-1,1 do
   local x=3.37*j
   local p=notice("Flyer",x,0,.29,2.9,4.16,.1,j==0 and gold or linen,"SmoothPlastic",roll(.06*j))
   label(p,({"NIGHT\nSERVICE\n07","LAST\nBUS\n11:55","LOST\n&\nFOUND"})[j+2],navy)
   notice("Pin",x,1.82,.42,.16,.16,.13,red)
  end
  -- Each cabinet faces the open aisle. Their prompts stay outside the boarding circles.
  for i,info in {{"Wardrobe","OUTFITTER",aqua},{"Records","TRAVEL LOG",gold},{"Practice","FUSE TRAINING","ff9865"}} do
   local pose=origin*(i==3 and C(0,0,11.39)*yaw(pi) or C(i==1 and -22.26 or 22.26,0,-2)*yaw(i==1 and pi/2 or -pi/2))
   local k=at(lobby,pose)
   solid(k("Kiosk",0,4.45,0,7.68,8.3,2.41,navy))
   k("Rim",0,4.51,1.24,7.25,7.66,.16,teal)
   label(k("Sign",0,7.19,1.42,7,1.68,.2,navy),info[2],info[3])
   local p=k(info[1],0,4.46,1.42,5.84,3.13,.16,"132427","Metal")
   use(p,i==3 and "Practice" or "Browse",info[2],7,true)
   for _,s in {-1,1} do k("Border",3.49*s,4.36,1.41,.12,7.3,.16,brass) end
   k("Desk",0,2.63,1.61,7.43,.28,1.25,wood,"Wood")
   k("Light",0,8.52,1.18,7.72,.21,.66,info[3],"Neon")
   for j=-1,1 do
    local x=j*1.69
    if i==3 then
     k("Fuse socket",x,4.36,1.59,1.11,2.18,.22,iron)
     k("Switch",x,4.42,1.84,.71,1.52,.4,j==0 and red or "688d84","Metal",pitch(j==0 and .43 or -.43))
     k("Fuse light",x,5.76,1.53,.64,.19,.11,j==0 and gold or aqua,"Neon")
    elseif i==1 then
     k("Clip",x,5.53,1.65,.24,.6,.13,brass)
     k("Canvas",x,4.38,1.73,1.51,1.94,.56,({"476055","d26029","283039"})[j+2],"Fabric")
     k("Pocket",x,4.22,2.03,1.27,.89,.18,iron,"Fabric")
     k("Buckle",x,4.6,2.15,.29,.26,.12,brass)
    else
     k("Ribbon",x,4.81,1.64,.92,1.8,.13,j==0 and teal or red,"Fabric")
     k("Medal",x,4.09,1.84,.25,1.32,1.32,({"ae734e","f4be60","b0bcc3"})[j+2],"Metal",yaw(pi/2),"Cylinder")
    end
   end
  end
  -- The windows overlook a paved loading strip.
  local pivot=b("Departure",0,-2.78,-30,.1,.1,.1,navy)
  pivot.Transparency=1
  b("Apron",0,-3,-22,53,.4,17,"32393b","Asphalt")
  for j=-4,4 do b("Edge",j*5.71,-2.78,-19.5,3.76,.07,.34,linen,"Concrete") end
 end
 out.terminal=terminal

 -- Equipment pivots. The light points down local -Z; clothing faces the same direction.
 local kits={
  {"53604c","344233","d4c7a2","9c7854"},
  {"c85522","76391e","ffe39b","ccd7ce"},
  {"252931","12191f","ddb369","a87b42"},
  {"153d48","0e202b","75e4d2","c3a270"}
 }
 for i,theme in kits do
  local col,shade,trim,clasp=table.unpack(theme)
  local _,p=rig(art,"Pack"..i,C())
  p("Canvas",0,0,.47,1.64,1.79,.85,col,"Fabric")
  p("Base",0,-.79,.51,1.7,.3,.91,shade,"Leather")
  p("Zip",0,.6,.91,1.68,.08,.07,shade)
  p("Flap",0,.75,.64,1.73,.45,.79,col,"Fabric",pitch(.16))
  p("Pocket",0,-.19,.97,1.39,.81,.35,shade,"Fabric")
  p("Pocket piping",0,.14,1.16,1.38,.054,.024,trim,"Fabric")
  for _,s in {-1,1} do
   p("Strap",s*.5,.47,1.06,.18,.83,.103,shade,"Leather")
   p("Clip",s*.5,.31,1.13,.227,.21,.11,clasp)
   p("Canvas loop",s*.28,1.03,.47,.087,.27,.16,shade,"Leather")
   p("Side pocket",s*.89,-.39,.46,.24,.84,.62,shade,"Fabric")
  end
  p("Handle",0,1.17,.47,.642,.11,.16,shade,"Leather")
  if i==1 then
   p("Blanket",0,.92,.52,2.14,.5,.5,"79684e","Fabric",nil,"Cylinder")
   for _,s in {-1,1} do p("Wrap",s*.65,.92,.52,.16,.54,.54,shade,"Leather",nil,"Cylinder") end
   p("Canteen",.91,.17,.46,.45,.73,.45,iron,"Metal",roll(pi/2),"Cylinder")
   p("Cap",.91,.61,.46,.15,.27,.27,navy,"Metal",roll(pi/2),"Cylinder")
  elseif i==2 then
   for _,s in {-1,1} do p("Safety stripe",s*.59,-.27,1.16,.12,.61,.04,trim,"SmoothPlastic") end
   p("Cross",0,-.25,1.17,.19,.54,.04,linen)
   p("Cross",0,-.25,1.17,.54,.19,.04,linen)
  elseif i==4 then
   p("Transceiver",.81,.43,.58,.46,.85,.51,shade,"Metal")
   p("Whip",.86,1.37,.57,.057,1.19,.057,iron)
   for j=-2,2 do p("Meter",j*.16,-.29,1.17,.083,.38-.084*math.abs(j),.035,trim,"Neon") end
  else
   for k=0,2 do p("Chevron",0,-.41+k*.16,1.17,.26+k*.16,.064,.042,trim) end
   for _,s in {-1,1} do p("Stud",s*.68,-.79,.99,.124,.124,.08,clasp,"Metal",nil,"Ball") end
  end
  local _,c=rig(art,"Coat"..i,C())
  c("Jacket",0,0,0,2.08,1.93,1.095,col,"Fabric")
  c("Belt",0,-.78,0,2.14,.24,1.14,shade,"Leather")
  c("Clasp",0,-.78,-.606,.46,.26,.09,clasp)
  c("Zip",0,.08,-.566,.065,1.47,.049,clasp)
  for _,s in {-1,1} do
   c("Collar",s*.35,.741,-.602,.66,.27,.134,shade,"Fabric",roll(s*.5))
   c("Hem",s*.925,-.05,-.559,.102,1.59,.06,shade,"Fabric")
   c("Pocket",s*.503,-.256,-.588,.61,.49,.096,shade,"Fabric")
   c("Flap",s*.503,-.092,-.65,.634,.17,.078,col,"Fabric")
   c("Snap",s*.503,-.11,-.7,.072,.072,.061,trim,"Metal",nil,"Ball")
   if i==2 then c("Reflector",s*.71,.46,-.594,.166,1.12,.056,trim,"SmoothPlastic") end
  end
  c("Badge",-.427,.32,-.6,.38,.26,.08,trim,"Metal",i==3 and roll(.77) or C())
  if i==4 then
   for _,s in {-1,1} do
    c("Signal stripe",s*.72,.412,-.589,.11,.79,.047,trim,"Neon",roll(-.32*s))
    c("Epaulette",s*.8,.855,-.45,.44,.124,.37,clasp,"Leather")
   end
  end
  if i==3 then
   for k=-1,1 do c("Button",.17,k*.35,-.6,.11,.11,.06,trim,"Metal",nil,"Ball") end
   c("Sash",.08,.065,-.72,.21,2.47,.045,"864435","Fabric",roll(-.91))
  end
 end
 for i=0,4 do
  local _,b=rig(art,"Torch"..i,C())
  local theme=kits[i] or {iron,navy,"bed8e0","87969e"}
  local function ring(n,z,length,diameter,tone,mat)
   return b(n,0,0,z,length,diameter,diameter,tone,mat or "Metal",yaw(pi/2),"Cylinder")
  end
  ring("Body",0,1.39,.44,theme[1])
  ring("Seal",.62,.17,.5,theme[2],"Rubber")
  ring("End cap",.72,.07,.42,theme[4])
  ring("Neck",-.49,.31,.53,theme[2])
  for j=0,4 do ring("Grip",.012+j*.11,.042,.46,theme[2],"Rubber") end
  for j=1,3 do ring("Heat sink",-.527-j*.079,.065,.53+j*.062,theme[4]) end
  ring("Housing",-.85,.31,.838,theme[1])
  ring("Bezel",-1.018,.111,.877,theme[2])
  ring("Mirror",-1.077,.02,.774,theme[4])
  ring("Lens",-1.096,.023,.688,"ffefc5","Neon")
  b("Switch",0,.241,-.24,.16,.073,.207,theme[3],"SmoothPlastic")
  if i==1 then
   for _,s in {-1,1} do b("Guard",s*.124,0,-1.123,.034,.72,.038,theme[2]) end
  elseif i==2 then
   ring("Reflector",-.871,.092,.849,linen)
   b("Rescue clip",-.25,.01,.366,.053,.13,.71,ash)
  elseif i==4 then
   for _,z in {-.956,-.817} do ring("Signal ring",z,.036,.862,theme[3],"Neon") end
   b("Range finder",0,.462,-.764,.213,.175,.51,theme[1])
   b("Diode",0,.459,-.498,.137,.11,.024,theme[3],"Neon")
  elseif i==3 then
   for j=0,7 do
    local a=j*pi/4
    b("Fin",.417*math.cos(a),.417*math.sin(a),-.84,.042,.089,.24,brass,"Metal",roll(a))
   end
  end
 end
 do
  local _,b=rig(art,"Hand",C())
  -- A gloved right hand, angled wrist, stitched cuff and a folded thumb.
  b("Forearm",.356,-.608,1.051,.63,.62,1.29,"344144","Fabric",A(.44,.36,.18))
  b("Cuff",.204,-.409,.618,.69,.67,.32,navy,"Fabric",A(.44,.36,.18))
  b("Binding",.172,-.366,.53,.702,.692,.058,"9c8262","Fabric",A(.44,.36,.18))
  b("Glove",.161,-.181,.259,.47,.44,.67,"43382e","Leather",roll(.29),"Ball")
  b("Thumb",.257,.102,.046,.186,.256,.54,"544738","Leather",A(.31,.28,.45),"Ball")
  for j=0,3 do
   local z=-.012+j*.15
   b("Finger",-.039,-.229,z,.53,.235,.176,"392d26","Leather",roll(.09),"Ball")
   b("Knuckle",-.243,-.065,z,.175,.328,.17,"493e36","Leather",roll(-.21),"Ball")
  end
  local _,f=rig(art,"Flashbang",C())
  f("Sleeve",0,0,0,1.18,.56,.56,iron,"Metal",roll(pi/2),"Cylinder")
  for _,s in {-1,1} do f("Ring",0,.45*s,0,.14,.61,.61,gold,"Metal",roll(pi/2),"Cylinder") end
  for k=-1,1 do for j=0,5 do
   local a=j*pi/3
   f("Port",.273*math.sin(a),k*.222,.273*math.cos(a),.118,.135,.08,navy,"Metal",yaw(a))
  end end
  f("Spoon",.29,.33,0,.088,.89,.17,ash,"Metal",roll(.27))
  f("Safety",.047,.724,0,.49,.105,.17,ash)
  local _,k=rig(art,"Lockpick",C())
  k("Handle",0,-.27,0,.22,.87,.14,wood)
  k("Pick",0,.54,0,.056,.8,.051,ash)
  k("Hook",.048,.949,0,.169,.045,.05,ash,"Metal",roll(.44))
  k("Wrench",.256,0,0,.062,1.3,.1,iron,"Metal",roll(-.26))
  local _,g=rig(art,"GlowStick",C())
  g("Phosphor",0,0,0,1.43,.21,.21,"5bffb8","Neon",roll(pi/2),"Cylinder")
  for _,s in {-1,1} do g("Stopper",0,s*.729,0,.111,.221,.221,"d2eee6","SmoothPlastic",roll(pi/2),"Cylinder") end
  local _,n=rig(art,"Paper",C())
  label(n("News",0,0,0,2.12,.034,1.59,"aea592","SmoothPlastic"),"GLEN POST",navy,"Top")
  n("Photo",.55,.02,.18,.717,.016,.766,"695f53")
  for j=1,6 do n("Print",-.426,.02,-.38+.145*j,.911,.015,.055,"4f4b48") end
 end


 local function portal(parent,name,pose,ladder)
  local b=at(parent,pose)
  local p
  if ladder then
   p=b(name,0,4.57,0,3.3,8.7,.15,"44362d","WoodPlanks")
   for _,s in {-1,1} do b("Stile",s*1.38,4.58,.23,.26,9.14,.29,wood,"Wood") end
   for k=1,8 do b("Rung",0,k*1.04,.19,2.72,.18,.31,brass,"Metal") end
   b("Hatch",0,10.99,1.44,3.59,.26,3.32,navy,"Wood")
   label(b("Stair notice",0,6.75,.4,2.54,.84,.12,navy),"ATTIC   ↑",gold)
  else
   p=b(name,0,.105,0,4.49,.18,4.43,"594235","WoodPlanks")
   for _,s in {-1,1} do
    b("Hinge",s*1.36,.24,-1.88,.51,.1,.88,brass)
    b("Strap",s*1.36,.23,0,.2,.08,4.43,iron)
   end
   b("Pull",0,.33,1.6,1.13,.21,.24,brass)
   label(b("Stair notice",0,.24,0,2.17,.066,.91,navy),name=="CellarIn" and "CELLAR" or "EXIT",gold,"Top")
  end
  local entry=name:sub(-2)=="In"
  use(p,entry and "Explore" or "Return",name:find("Attic") and "Attic" or "Cellar",8)
  make("Attachment",p,"Landing",{CFrame=p.CFrame:ToObjectSpace(pose*C(0,3.12,3.52))})
 end
 local notes={["FABLE BOOKS"]=1,["VINYL 45"]=2,["11 Juniper"]=3,["19 Juniper"]=4,["10 Willow"]=5}
 function out.lot(field,details,frame,site,i,j,hw,hd,s)
  local fl=(s and s.lift or 0)+.205
  local ground=frame*C(0,fl,0)
  if site=="4 Willow" then portal(field,"AtticIn",frame*C(-hw+1.1,12.5,0)*yaw(pi/2),true) end
  if site=="19 Juniper" then portal(field,"CellarIn",ground*C(-hw+3,0,-.94)*yaw(pi/2),false) end
  local n=notes[site]
  if n then
   local pos=ground*(i==1 and C(-hw+.8,0,-.6)*yaw(pi/2) or C(hw-.86,0,-2.28)*yaw(-pi/2))
   local b=at(field,pos)
   b("Cork",0,5.55,0,3.42,3.78,.18,wood,"Wood")
   local p=b("Note"..n,0,5.46,.14,2.14,2.78,.072,linen,"SmoothPlastic",roll(-.075))
   use(p,"Read","Transit log 0"..n,7)
   label(p,"GLEN   /   0"..n.."\n━━━━━━\nDISPATCH\n07",navy)
   b("Pin",.1,6.68,.23,.174,.17,.089,red)
  end
  local b=at(details,ground)
  if i~=1 then
   -- Bracket-mounted CRT on the solid pier between the side windows.
   local t=at(details,ground*C(-hw+1.36,0,.16)*yaw(pi/2))
   if site~="19 Juniper" and site~="4 Willow" then
    t("CRT",0,6.25,0,4.67,3.26,1.51,navy)
    power(t("Television",.3,6.29,.79,3.47,2.65,.12,"233039","SmoothPlastic",yaw(pi)),i)
    for _,dy in {-.36,.36} do t("Dial",-1.86,6.08+dy,.84,.22,.48,.48,ash,"Metal",yaw(pi/2),"Cylinder") end
    t("Bracket",0,4.49,.03,4.93,.32,1.88,iron)
    for _,a in {-1,1} do t("Antenna",a*.64,8.71,0,.063,2.32,.055,ash,"Metal",roll(-a*.65)) end
   end
   if j%2==0 then
    local p=power(b("Secret",hw-1.2,6.66,-.22,4.7,1.56,.11,"885043","Wood",yaw(-pi/2)),i)
    label(p,i==2 and "NO DRIVER" or "COUNT THE SEATS",linen)
   end
  elseif j%2==0 then
   local k=at(details,ground*C(hw-2.21,0,.12)*yaw(-pi/2))
   k("Vending",0,3.43,0,5.41,6.86,3.17,red)
   label(power(k("VendGlow",0,5.87,1.63,4.97,1.46,.19,"ae4632","Glass"),1),"BRIAR   •   COLA",linen)
   k("Return",0,1.12,1.65,4.21,.89,.22,navy)
   for h=1,4 do k("Drink",-.45,1.98+h*.66,1.67,3.35,.48,.2,h%2==0 and linen or brass) end
   k("Change",1.62,3.67,1.68,.53,1.49,.25,iron)
  end
 end
 local function room(field,name,pose)
  local model=make("Model",field,name)
  local attic=name=="Attic"
  local b=at(model,pose)
  local mat=attic and "WoodPlanks" or "Brick"
  local wall=attic and "573e31" or "4e5652"
  solid(b("Floor",0,-.51,0,26,1.02,24,attic and "72533c" or "484b47",attic and "WoodPlanks" or "Concrete"))
  solid(b("Ceiling",0,13.28,0,26,.66,24,navy,mat))
  for _,s in {-1,1} do
   solid(b("Gable",0,6.5,s*12,26,13,1,wall,mat))
   solid(b("Wall",s*13,6.5,0,1,13,24,wall,mat))
   if attic then
    b("Slope",s*8.5,10.4,0,11,1,24,"463426","WoodPlanks",roll(-s*.55))
    for z=-10,10,5 do b("Rib",s*8.5,9.87,z,11,.69,.52,wood,"Wood",roll(-s*.55)) end
    b("Tie",0,9.55,s*6,24,.74,.7,wood,"Wood")
   else
    for k=0,1 do
     b("Steam",s*9.75,10.25+k*1.31,0,24,.96,.96,k==1 and rust or iron,"CorrodedMetal",yaw(pi/2),"Cylinder")
     for _,z in {-7,0,7} do b("Ring",s*9.75,10.25+k*1.31,z,.29,1.27,1.27,ash,"Metal",yaw(pi/2),"Cylinder") end
    end
   end
   for k=0,2 do
    local x=s*(10.3-k%2*.73)
    local h=3.13+k*.8
    solid(b("Trunk",x,h*.5,-6.2+k*5.89,4.1,h,4.21,attic and wood or iron,attic and "WoodPlanks" or "DiamondPlate"))
    for _,side in {-1,1} do b("Band",x+1.24*side,h*.5,-6.2+k*5.89,.24,h+.08,4.32,brass) end
   end
  end
  local glass=b("Work lamp",0,8.49,-2,.32,2.18,2.18,attic and "ffdb8a" or "b1f0e6","Neon",roll(pi/2),"Cylinder")
  glass:AddTag("Lamp")
  make("PointLight",glass,"Glow",{Brightness=2.5,Range=27,Shadows=false,Color=glass.Color})
  b("Wire",0,10.83,-2,.09,4.34,.1,iron)
  b("Shade",0,8.8,-2,.39,2.86,2.86,iron,"Metal",roll(pi/2),"Cylinder")
  solid(b("Cabinet",0,1.49,-9,7.3,2.98,3.42,wood,"Wood"))
  b("Top",0,3.12,-9,7.61,.27,3.65,brass)
  local p=b("Cache",0,4.12,-8.63,4.02,1.77,2.71,"556355","Metal")
  use(p,"Search","Emergency locker",7)
  label(b("Stamp",0,4.09,-7.23,2.53,.72,.11,navy),"CIVIL DEFENCE",gold)
  for _,s in {-1,1} do b("Strap",s*1.62,4.12,-8.61,.26,1.83,2.8,ash) end
  label(b("Notice",0,7.52,-11.42,9,2.5,.23,navy),attic and "LOST PROPERTY   •   07" or "PUMP STATION  03",gold)
  if attic then
   -- The distress receiver sits above its spare-parts drawer. A broken aerial rests against the rafters.
   b("Radio",0,5.81,-8.68,4.75,1.58,2.28,"44352a","Wood")
   b("Panel",0,5.81,-7.51,4.48,1.39,.14,brass)
   b("Scale",.65,6.08,-7.42,2.47,.39,.09,"efac4f","Neon")
   for j=-4,4 do b("Band",.65+j*.252,6.14,-7.36,.032,j%2==0 and .22 or .11,.03,navy) end
   for j=-2,2 do b("Speaker",-1.38,5.81+j*.17,-7.42,1.07,.094,.07,navy) end
   for k=1,3 do b("Knob",-1.07+.86*k,5.46,-7.28,.32,.4,.4,navy,"Metal",yaw(pi/2),"Cylinder") end
   for _,s in {-1,1} do
    b("Aerial",s*2.18,7.79,-9,.055,3.69,.055,ash,"Metal",roll(-s*.57))
    for n=1,3 do
     local z=-6.2+(n-1)*5.89
     local h=3.93+(n-1)*.8
     local x=s*(10.3-(n-1)%2*.73)
     b("Case",x,h,z,3.5,1.41,2.65,n%2==0 and teal or rust,"Leather",yaw(.073*n))
     b("Latch",x,h,z+1.34,1.05,.24,.21,brass)
     b("Luggage tag",x+1,h,z+1.59,.4,.63,.068,linen,"SmoothPlastic",roll(.29))
    end
   end
   b("Carpet",0,.029,-.37,9.4,.055,10.57,rust,"Fabric")
   b("Border",0,.065,-.37,8.9,.025,10.08,brass,"Fabric")
   b("Pile",0,.085,-.37,8.55,.022,9.72,"713c2c","Fabric")
  else
   -- Both pressure vessels connect to the overhead steam pipes.
   for _,s in {-1,1} do
    local x=s*6.13
    solid(b("Tank",x,4.2,-8.86,8.4,3.45,3.45,iron,"DiamondPlate",roll(pi/2),"Cylinder"))
    for k=0,2 do b("Collar",x,.68+k*3.57,-8.86,.29,3.72,3.72,brass,"Metal",roll(pi/2),"Cylinder") end
    b("Pipe",x,9.2,-8.86,2.38,.74,.74,rust,"CorrodedMetal",roll(pi/2),"Cylinder")
    b("Elbow",s*7.97,10.25,-8.86,4.31,.74,.74,rust,"CorrodedMetal",nil,"Cylinder")
    b("Gauge",x,6.22,-7.03,.5,1.51,1.51,navy,"Metal",yaw(pi/2),"Cylinder")
    b("Face",x,6.22,-6.75,.093,1.24,1.24,linen,"Metal",yaw(pi/2),"Cylinder")
    b("Needle",x+.13*s,6.34,-6.66,.085,.69,.034,red,"Metal",roll(-s*.83))
    b("Spindle",x,3.61,-6.91,.89,.64,.64,ash,"Metal",yaw(pi/2),"Cylinder")
    for j=0,7 do
     local a=j*pi/4
     b("Valve",x+math.cos(a),3.61+math.sin(a),-6.37,.18,.94,.19,red,"Metal",roll(a))
     if j%2==0 then b("Spoke",x+.5*math.cos(a),3.61+.5*math.sin(a),-6.37,1,.17,.16,red,"Metal",roll(a)) end
    end
    b("Drain",s*4.9,.02,0,1.74,.043,21.2,navy,"Metal")
    for k=-12,12 do b("Grate",s*4.9,.056,k*.84,1.79,.044,.18,iron,"Metal") end
   end
  end
  portal(field,name.."Out",pose*C(0,0,attic and 8.58 or 11.26)*yaw(pi),not attic)
 end
 local function van(field,index,pose)
  local m,b=rig(field,"Van"..index,pose)
  local finish=({"9c633d","557675","7b463b"})[index]
  solid(b("Chassis",0,1.58,0,7.56,1.32,15.94,iron,"DiamondPlate"))
  solid(b("Cab",0,3.17,-5.28,7.88,2.41,6.17,finish))
  b("Windscreen",0,5.52,-4.2,7.57,2.73,3.56,"293e4b","Glass")
  b("Roof",0,7,-4.19,8.02,.34,4.42,linen)
  solid(b("Back",0,4.97,-2.21,7.97,6.36,.44,finish))
  b("Top",0,8.24,2.68,8.09,.41,10.22,linen)
  b("Bumper",0,1.88,-8.6,8.52,.72,.62,ash)
  for j=-1,1 do b("Grille",0,2.96+.32*j,-8.39,3.68,.21,.25,navy) end
  for _,s in {-1,1} do
   b("Headlight",s*2.88,3.25,-8.48,1.23,.92,.22,linen,"Glass")
   b("Column",s*3.75,5.48,-5.89,.34,2.92,.39,finish)
   solid(b("Door",s*3.82,5.12,2.65,.39,6.18,10.22,finish,"Metal"))
   b("Stripe",s*4.044,4.19,2.65,.09,.83,10.31,linen)
   label(b("Transit",s*4.057,6.26,2.65,.1,1.79,8.89,navy),"GLEN  /  RESCUE   0"..index,linen,s<0 and "Left" or "Right")
   b("Tail",s*3.76,2.5,7.85,.54,1.13,.24,red,"Glass")
   for _,z in {-5.12,5.08} do
    b("Tyre",s*3.61,1.4,z,1.13,2.82,2.82,navy,"Rubber",nil,"Cylinder")
    b("Hub",s*4.17,1.4,z,.23,1.68,1.68,ash,"Metal",nil,"Cylinder")
   end
   b("Crate",s*1.76,3.66,1.79,3,2.91,4.2,"574434","WoodPlanks")
  end
  local chest=b("Cache",0,3.37,6.14,5.23,2.27,3.07,"596855","Metal")
  use(chest,"Search","Rescue supplies",8)
  label(b("Tag",0,3.44,7.72,3.38,.89,.17,navy),"FIELD KIT   +",gold)
  b("Lid",0,4.56,6.14,5.31,.23,3.12,iron)
  for _,s in {-1,1} do b("Catch",s*2,4.22,7.73,.4,.68,.26,brass) end
 end
 function out.expedition(field,land)
  -- Below the terrain voxel base (-12) so the rooms stay dry and completely enclosed.
  room(field,"Attic",C(-99,-52,141))
  room(field,"Cellar",C(77,-52,3))
  for i,p in {{-95,-180,4.64},{97,43,1.61},{-158.67,99,1.61}} do
   local q=land.point(p[1],p[2])
   van(field,i,C(q.X,land.height(q.X,q.Z),q.Z)*yaw(p[3]))
  end
 end
 return out
end


