-- Full-perimeter metalwork, corner quoins, eaves and porch joinery.
-- Normalised frame X ±22, Z ±20. Render in one draw per house when
-- imported. Each structural piece also has a native, scalable stand-in.
local rb=require("@lune/roblox")
local V,C,A=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles
local shells={}
for _,key in {"Mercantile","Foursquare","GlenCottage","GlenGable"} do
 local shop=key=="Mercantile"
 local tall=key=="Foursquare"
 local gable=key=="GlenGable"
 local y=shop and 17.6 or tall and 24.1 or 12.6
 local pieces={}
 local function box(name,x,h,z,w,t,d,rot,detail)
  table.insert(pieces,{name=name,frame=C(x,h,z)*(rot or C()),size=V(w,t,d),fine=detail})
 end
 for _,a in {-1,1} do
  -- Shadow lines beneath the fascia and rainwater channels.
  box("Cornice",0,y-.23,20.83*a,45.6,.42,.68)
  box("Side cornice",22.76*a,y-.23,0,.65,.41,41.9)
  box("Gutter",0,y,21.58*a,46.1,.42,.56)
  box("Eaves",23.43*a,y,0,.53,.42,43.5)
  box("Copper lip",0,y+.21,21.9*a,46.5,.09,.09,nil,true)
  box("Shoe",21.6*a,1.51,21.48*a,.43,.46,1.57,A(-a*.23,0,0))
  box("Downpipe",21.6*a,y*.5+.74,20.99*a,.42,y-1.28,.42)
  for k=0,3 do box("Band",21.6*a,2.32+k*(y-3)/3,20.99*a,.52,.12,.52,nil,true) end
  for j=-5,5 do
   local x=j*4.16
   box("Bracket",x,y-.48,21.26*a,.29,.39,1.04,nil,true)
   box("Corbel",22.93*a,y-.5,j*3.74,1.22,.43,.36,nil,true)
  end
  for _,s in {-1,1} do
   box("Quoin",22.26*a,y*.5,20.21*s,.79,y,.86)
   box("Plinth",22.27*a,.78,20.19*s,1.16,1.56,1.19)
   box("Capital",22.26*a,y-1.04,20.21*s,1.28,.46,1.32)
   for i=1,math.floor((y-2)/1.65) do
    box("Joint",22.26*a,i*1.65,20.21*s,.96,.15,.99,nil,true)
   end
  end
  if shop then
   box("Arcade column",19.69*a,4.92,26.42,.52,9.84,.52)
   box("Arcade foot",19.69*a,.69,26.42,.93,1.4,.97)
   box("Brace",17.84*a,8.24,26.42,.33,4.48,.33,A(0,0,a*.91))
   box("Sign return",21.77*a,14.21,21.94,.42,4.45,.42)
   for j=1,6 do
    box("Transom",a*(6+j*1.68),7.85,20.46,.12,1.68,.17,nil,true)
   end
  elseif gable then
   box("Rake",a*11.1,y+4.22,20.9,24.16,.51,.58,A(0,0,-a*.347))
   for j=1,9 do
    local h=8-j*.81
    box("Louvre",j*a*2.1,y+h*.5,20.84,.12,h,.22,nil,true)
   end
  elseif tall then
   box("Belt course",0,12.25,a*20.61,45.1,.49,.53)
   box("Side belt",22.63*a,12.25,0,.61,.49,41.62)
  end
 end
 if shop then
  box("Transom rail",0,9.48,26.41,46,.37,.63)
  for i=-21,21 do box("Dentil",i,16.91,21.66,.47,.47,.61,nil,true) end
 end
 shells[key]={height=y,pieces=pieces}
end
return shells
