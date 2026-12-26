-- All six sites have paired ground-floor windows and centred doors.
-- Keep casements, glass, wall physics and interior faces in the original lot.
local rb=require("@lune/roblox")
local V,C,A=rb.Vector3.new,rb.CFrame.new,rb.CFrame.Angles
local palettes={
 ["FABLE BOOKS"]="f1e4d3",["MOTH CAFE"]="dadeda",
 ["11 Juniper"]="f5f0df",["15 Juniper"]="cedae1",
 ["6 Willow"]="e9dbc8",["10 Willow"]="d0d8ce",
}
return function(m,base,s,hw,hd)
 local tone=palettes[m.Name]
 if not tone then return end
 local lift=s and s.lift or 0
 local height=12.2+lift
 local kit=rb.Instance.new("Folder")
 kit.Name="Masonry"
 kit:SetAttribute("Origin",base)
 kit:SetAttribute("Tone",rb.Color3.fromHex(tone))
 local function place(key,frame,w,h,d)
  local stamp=rb.Instance.new("Configuration")
  stamp.Name="Stone"..key
  stamp:SetAttribute("At",base*frame)
  stamp:SetAttribute("Size",V(w,h,d))
  stamp.Parent=kit
 end
 for i=0,3 do
  local front=i%2==0
  local half=front and hw or hd
  local face=A(0,i*math.pi/2,0)*C(0,0,front and hd or hw)
  local function panel(key,x,y,w,h,d,depth)
   place(key,face*C(x,y,depth+d/2),w,h,d)
  end
  local function pier(left,right)
   local w=right-left
   panel(w>6 and "Span" or w<2.8 and "Narrow" or "Pier",(left+right)/2,height/2,w,height,.39,.528)
  end
  local centre=if front then (s and hw-9 or 12) else hd/2
  local radius=s and 5.05 or 5
  local sill=lift+(s and 2.45 or 2.525)
  local head=lift+8.8
  for _,side in {-1,1} do
   local x=side*centre
   panel("Course",x,sill/2,radius*2,sill,.38,.528)
   panel("Course",x,(head+height)/2,radius*2,height-head,.38,.528)
   panel("Window",x,(sill+head+.35)/2,2*radius+1.92,head-sill+1.47,.63,.593)
   local edge=side*(half-.92)
   local jamb=x+side*radius
   pier(math.min(edge,jamb),math.max(edge,jamb))
  end
  local inner=centre-radius
  if front then
   local jamb=s and 3.1 or 3
   pier(-inner,-jamb)
   pier(jamb,inner)
   panel("Course",0,lift+10.6,2*jamb,3.2,.38,.528)
   panel("Portal",0,lift+4.955,jamb*2+1.92,9.91,.61,.595)
   if lift>0 then panel("Course",0,lift/2,2*jamb,lift,.37,.528) end
  else
   pier(-inner,inner)
  end
  place("Corner",face*C(half-.06,height/2,-.06),2.48,height,2.48)
 end
 kit.Parent=m
 kit:AddTag("Masonry")
end
