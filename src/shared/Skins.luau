-- Grip is the origin, with the lens pointing down local -Z.
-- Only Nightfall projects light, so cosmetics never add shadow casters.
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local M=Enum.Material
local metal,rubber,neon=M.Metal,M.Rubber,M.Neon
local dark,steel,brass="20252a","88969e","d49a4c"
local skins,index={},{}
local function design(id,name,beam,body,trim,finish,style)
 local color=Color3.fromHex(beam)
 local function build(parent)
  local model=Instance.new("Model")
  model.Name="Torch • "..name
  local grip
  local function part(label,size,pose,paint,material,round)
   local p=Instance.new("Part")
   p.Name=label
   if round then p.Shape=Enum.PartType.Cylinder end
   p.Size=size p.CFrame=pose
   p.Color=Color3.fromHex(paint) p.Material=material
   p.Anchored=false p.Massless=true p.CastShadow=false
   p.CanCollide=false p.CanTouch=false p.CanQuery=false
   p.Parent=model
   if grip then
    local joint=Instance.new("WeldConstraint")
    joint.Part0=grip joint.Part1=p joint.Parent=p
   end
   return p
  end
  local function ring(label,z,length,width,paint,material)
   return part(label,V(length,width,width),C(0,0,z)*A(0,math.pi/2,0),paint,material,true)
  end
  -- Keep the hand weld axis-aligned regardless of the cylinder axes.
  grip=part("Grip",V(.25,.25,.84),C(),dark,rubber)
  model.PrimaryPart=grip
  ring("Barrel",0,1.44,.39,body,finish)
  ring("Cap",.68,.13,.46,trim,metal)
  ring("Shoulder",-.52,.16,.51,trim,metal)
  ring("Reflector",-.83,.5,.64,body,finish)
  ring("Bezel",-1.09,.12,.72,trim,metal)
  ring("Lens",-1.15,.035,.57,beam,neon)
  if style=="cage" then
   ring("Mantle",-.83,.41,.66,beam,neon)
   for i=1,4 do
    part("Guard",V(.064,.08,.55),A(0,0,i*math.pi/2)*C(0,.34,-.83),trim,metal)
   end
   ring("Gallery",-.6,.09,.75,trim,metal)
  elseif style=="cracked" then
   for _,v in {{-.075,.16,.27,-.28},{-.02,-.03,.19,-.97},{.056,-.18,.19,.1},{.08,.049,.21,1.38}} do
    part("Fracture",V(.025,v[3],.014),C(v[1],v[2],-1.174)*A(0,0,v[4]),"245045",M.Glass)
   end
   ring("Seep",-.76,.052,.67,beam,neon)
  elseif style=="rescue" then
   for _,side in {-1,1} do
    part("Cross arm",V(.04,.075,.33),C(side*.323,0,-.82),"f8efe2",M.SmoothPlastic)
    part("Cross stem",V(.04,.34,.074),C(side*.323,0,-.82),"f8efe2",M.SmoothPlastic)
   end
   ring("Signal",.6,.09,.42,beam,neon)
  elseif style=="ribbed" then
   for i=1,5 do ring("Fin",-.54-i*.089,.043,.71,dark,rubber) end
   part("Switch",V(.17,.07,.23),C(0,.21,-.32),"da7032",rubber)
  elseif style=="ivory" then
   for i=-1,1 do ring("Flute",-.81+i*.12,.068,.68,"fff5de",M.Marble) end
   ring("Seal",.53,.08,.42,brass,metal)
  elseif style=="rail" then
   for _,side in {-1,1} do
    part("Yoke",V(.06,.46,.084),C(.24*side,.18,.56),trim,metal)
    part("Number strip",V(.04,.11,.37),C(.32*side,0,-.82),dark,rubber)
   end
   part("Loop",V(.55,.07,.09),C(0,.43,.56),trim,metal)
  else
   for _,z in {-.36,.4} do ring("Tape",z,.148,.42,dark,M.Fabric) end
   part("Clip",V(.15,.075,.75),C(0,.24,.29)*A(.14,0,0),trim,metal)
   ring("Oxide",-.92,.08,.69,"9c4d33",M.CorrodedMetal)
  end
  model.Parent=parent
  return model
 end
 local skin={Id=id,Name=name,Beam=color,Brightness=2.4,build=build}
 table.insert(skins,skin)
 index[id]=skin
end
design("rust","Scrapyard","ffd3a1","844229",steel,M.CorrodedMetal,"rust")
design("brass","Gaslight","ffbd68","653a1a",brass,metal,"cage")
design("black","Night Shift","ddeaff","1c2129","444e5a",rubber,"ribbed")
design("bone","Porcelain","fff9df","e6dbc4",brass,M.Marble,"ivory")
design("jade","Fault Line","7dfac3","16493e","84b69d",metal,"cracked")
design("red","First Aid","ff8375","b22d25","e76242",M.SmoothPlastic,"rescue")
design("route","Route 07","ffe49c","d89431",steel,M.DiamondPlate,"rail")
-- Keep generic iteration limited to designs, including for the shop grid.
return setmetatable(skins,{__index={byId=index}})
