local rb=require("@lune/roblox")
local C,A,V=rb.CFrame.new,rb.CFrame.Angles,rb.Vector3.new
local pi=math.pi
local function yaw(a) return A(0,a,0) end
local ink,iron,cream,gold,teal,ice,red="111d26","414c54","eadcb9","ffb95e","275754","81efda","cd4a3a"
return function(k)
 local lobby=k.town.Lobby
 local annex=k.make("Folder",lobby,"Annex")
 local cf=C(69,7.1,235)
 local b=k.box(annex,cf)
 local s,l=k.solid,k.label
 s(b,"Parquet",-43,-2.7,0,38,5.4,26,"574b40","WoodPlanks")
 s(b,"Eaves",-44,16.05,0,38,.72,29,ink,"Slate")
 s(b,"West",-62.5,7.6,0,1,16,26,teal,"Brick")
 for _,a in {-1,1} do
  s(b,"Facade",-44,7.6,13.5*a,38,16,1,teal,"Brick")
  b("Kick",-43,1.2,a*12.89,38,2.4,.2,ink,"Wood")
  b("Brass",-43,2.4,a*12.77,38,.13,.19,gold)
  for x=-59,-27,8 do
   -- Only the ends and centre need visible footings beneath the solid slab.
   if (x+59)%16==0 then b("Pier",x,-6,11*a,2,12,2,iron,"Concrete") end
   b("Post",x,7.75,12.66*a,.51,15.5,.53,iron)
  end
 end
 for x=-56,-29,9 do
  -- Each pair of pendants shares a broad warm pool along the truss.
  k.shade(b("Truss",x,14,0,.43,1,26,iron),"ffdb9a",2.55,21)
  for _,z in {-6,6} do
   b("Cable",x,12.3,z,.09,3,.09,ink)
   b("Reflector",x,10.9,z,.63,2.26,2.26,teal,"Metal",A(0,0,pi/2),"Cylinder")
   b("Opal",x,10.57,z,.42,1.8,1.8,cream,"Neon",A(0,0,pi/2),"Cylinder").CastShadow=false
  end
 end
 for _,z in {3,10} do b("Edge",-42,.027,z,35,.04,.1,gold) end
 for x=-40,-26,3 do
  for _,a in {-1,1} do b("Chevron",x,.04,6.5+.38*a,1.41,.04,.19,cream,"Metal",yaw(-.59*a)) end
 end
 -- Theatre trim and a return sign visible from the back of the arcade.
 l(b("Return",-25.27,11.48,6.5,8.66,1.6,.19,ink,"Metal",yaw(pi/2)),"BOARDING    /    07",ice)
 for _,a in {-1,1} do
  b("Picture rail",-43,8.33,a*12.32,37,.29,.47,"b28956")
  b("Cornice",-43,12.32,a*12.41,37,.53,.66,"764f37","Wood")
 end
 local function machine(name,x,z,angle,color,title,action,accent)
  local make=k.box(annex,cf*C(x,0,z)*yaw(angle))
  s(make,"Cabinet",0,3.5,0,4,7,2.7,color)
  make("Bezel",0,4,-1.39,3.7,4.05,.2,ink)
  local screen=k.use(make(name,0,4,-1.52,3.32,3.61,.1,"172c35","SmoothPlastic"),action,title,6,.14)
  screen.Reflectance=.08
  l(make("Marquee",0,6.64,-1.64,4.14,1.13,.64,ink),title,accent)
  local lamp=make("Tube",0,7.23,-1.67,4.13,.11,.65,accent,"Neon")
  k.shade(lamp,accent,.88,8)
  for _,a in {-1,1} do
   make("Chrome",a*1.91,3.97,-1.51,.14,4.31,.28,"ad9f85").Reflectance=.23
   make("Coach line",a*2.01,3.46,-.14,.06,6.79,.17,accent,"Metal",A(-.22,0,0))
  end
  make("Plinth",0,.29,0,4.08,.53,2.87,ink,"Rubber")
  make("Tray",0,2.22,-1.73,3.88,.37,.92,iron,"DiamondPlate")
  make("Coin",.94,1.45,-1.39,.34,.63,.2,gold)
  make("Slot",.94,1.45,-1.505,.06,.4,.04,ink)
  return make,screen
 end
 local m=machine("Arcade",-29,11.35,0,"973e38","NIGHT SHIFT","Play",gold)
 -- Three lanes and the same yellow coach as the game on the screen.
 for i=1,4 do
  m("Lane",(i-2.5)*.95,4,-1.59,.042,3.3,.05,teal,"Neon")
  m("Headlight",i%2==0 and .19 or -.19,i<=2 and 3.6 or 2.83,-1.69,.13,.1,.06,i<=2 and cream or red,"Neon")
 end
 m("Coach",0,3.21,-1.62,.59,.93,.07,gold,"Neon")
 m("Windshield",0,3.39,-1.67,.48,.18,.045,ink)
 for _,a in {-1,1} do
  m("Roadwork",a*.95,4.79+a*.53,-1.64,.81,.29,.07,red,"Neon")
  m("Fin",a*2.08,5.42,-1.51,.18,2.16,.67,"ac4c39","Metal",A(-.23,0,0))
 end
 m("Stick",-.78,2.72,-1.86,.14,.81,.14,ink)
 m("Ball",-.78,3.13,-1.86,.4,.4,.4,red,"SmoothPlastic",nil,"Ball")
 for i=1,3 do m("Key",.38*i,2.46,-1.9,.28,.19,.28,i==2 and ice or gold,"Neon") end
 m=machine("Vending",-36,11.35,0,teal,"VALLEY COLA","Pack a drink",ice)
 m("Chute",-.45,1.23,-1.41,1.82,.85,.18,ink,"Rubber")
 m("Lip",-.45,.84,-1.57,1.92,.13,.43,"a3a598")
 l(m("Cooler",0,5.8,-1.74,3.44,.47,.26,"93392b"),"ICE COLD     •     07",cream)
 for j=0,2 do
  m("Shelf",0,2.66+j,-1.72,3.4,.08,.4,iron)
  for i=-2,2 do
   local x,y=i*.61,3.11+j
   m("Can",x,y,-1.75,.78,.49,.49,({red,gold,ice})[j+1],"Metal",A(0,0,pi/2),"Cylinder").CastShadow=false
   m("Band",x,y,-1.75,.14,.5,.5,cream,"Metal",A(0,0,pi/2),"Cylinder")
  end
 end
 for i,name in {"Party","Ballot","TrainGear"} do
  local accent=({ice,"a9ccff",gold})[i]
  local unit,screen=machine(name,-23-7*i,-11.2,pi,({teal,"304770","92652c"})[i],({"PARTIES","MAP VOTE","TRAINING"})[i],({"Invite","Vote","Try gear"})[i],accent)
  l(screen,({"PRIVATE CREW\n\n+ INVITE","01   BRIAR GLEN\n02   FLOODPLAIN\n03   QUARANTINE","LIGHT   /   FLARE\n\nTRY GEAR"})[i],accent)
  for j=-2,2 do unit("Switch",j*.49,2.48,-1.8,.32,.18,.37,j==0 and accent or ink) end
  unit("Ticket",-.57,1.43,-1.39,1.33,.21,.2,ink)
  unit("Stub",-.57,1.25,-1.56,1,.49,.06,cream,"Cardboard",A(.43,0,0))
  unit("Stripe",-.57,1.15,-1.64,.95,.08,.04,red,"SmoothPlastic",A(.43,0,0))
 end
 s(b,"Locker",-50,3.68,-11.04,4.4,7.36,3.4,iron)
 k.use(b("TrainHide",-50,3.55,-9.29,4.13,6.94,.16,teal,"Metal",yaw(pi)),"Practice hiding","Locker")
 for i=1,4 do b("Vent slot",-50,5+i*.34,-9.18,2.45,.15,.1,ink) end
 b("Handle",-51.49,3.6,-9.01,.23,1.2,.28,gold)
 k.use(s(b,"TrainVault",-57,2.92,-5,6,.45,.54,gold),"Vault","Practice rail",5)
 for _,x in {-59.65,-54.35} do s(b,"Leg",x,1.4,-5,.41,2.8,.45,iron) end
 for i=-2,2 do b("Grip",-57+i,2.92,-5,.45,.47,.56,ink) end
 k.marker(annex,"TrainLand",cf*C(-57,0,-9))
 l(b("Practice sign",-54.24,9.83,-12.11,12.62,1.85,.3,ink,"Metal",yaw(pi)),"VAULT     /     HIDE",gold)
 for _,a in {-1,1} do
  b("Practice lane",-57+a*2.87,.032,-6.52,.15,.05,9.95,gold)
  b("Practice end",-57,.036,-6.52+a*4.91,5.78,.05,.14,gold)
 end
 l(b("Locker plate",-50,4.37,-9.13,2.06,.78,.11,ink,"Metal",yaw(pi)),"HIDE",ice)
 k.marker(annex,"WindowWatch",cf*C(10,0,-17.4)*yaw(pi))
 -- Keep the view through the centre panes open. Light the street side of the glass.
 for _,a in {-1,1} do
  b("Valance",a*11.84,10.02,-13.81,23.72,1.52,.24,"794335","Fabric")
  b("Piping",a*11.84,9.28,-13.77,23.72,.13,.23,gold)
  local lamp=b("Window light",a*10.5,10.67,-14.32,6.47,.14,.39,"9ccfda","Neon")
  k.shade(lamp,"88bed4",1.23,15)
  b("Sash",a*11.84,2.07,-13.44,23.68,.18,.39,"be955d")
 end
 for j=-3,3 do
  b("Catch",7*j,2.83,-12.99,.39,.41,.21,"be955d")
 end
 local trophy,t=k.rig(lobby,"Trophy",cf*C(-49,0,11.74))
 for _,x in {-61,-40} do s(b,"Divider",x,4.45,8,1,8.9,9,ink,"WoodPlanks") end
 l(b("Gallery",-50,9.45,3.5,21,1.58,.4,ink),"THE NIGHT LINE    /    HALL OF RECORDS",gold)
 s(t,"Credenza",0,1.32,0,18,2.64,2.41,ink,"Wood")
 t("Velvet",0,5,.79,18,5.5,.35,"4d2524","Fabric")
 k.shade(t("Canopy",0,7.97,0,18.62,.55,2.54,"65422d","Wood"),"ffc677",1.65,11.5)
 t("Welting",0,7.76,-1.28,18.44,.09,.07,gold)
 for _,a in {-1,1} do
  t("Pilaster",a*9,5.06,0,.33,5.74,2.12,"986f41","Wood")
  t("Display lamp",a*4.49,7.62,-.84,7.71,.12,.39,cream,"Neon")
 end
 l(t("Collection",0,6.57,.53,15.82,1.16,.18,ink),"BRIAR GLEN     •     HONOUR ROLL",gold)
 for i=1,10 do
  local x=(i-5.5)*1.73
  t("Base",x,2.88,0,1.39,.48,1.36,iron)
  t("Stem",x,3.57,0,.88,.31,.31,gold,"Metal",A(0,0,pi/2),"Cylinder")
  local cup=t("Award",x,4.38,0,1.37,1.46,1.37,"bc914a","Metal",nil,"Ball")
  cup.Reflectance=.17
  cup:SetAttribute("Index",i)
  t("Rim",x,4.9,0,.19,1.34,1.34,gold,"Metal",A(0,0,pi/2),"Cylinder")
  t("Bowl",x,5.07,0,.09,1.08,1.08,"6f492a","Metal",A(0,0,pi/2),"Cylinder")
  l(t("Plate",x,2.83,-.72,1.26,.39,.08,ink),string.format("Nº  %02d",i),gold)
 end
 trophy.PrimaryPart=k.use(l(t("Ledger",0,2.21,-1.28,5,.82,.21,teal),"OPEN JOURNAL",ice),"Read","Journal",8)
end
