-- tools/lune run assets/meshes. Binary glTF 2.0, one UV-mapped primitive
-- per rigid segment. +Y is dorsal height, -Z is forward.
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local V=require("@lune/roblox").Vector3.new
local pi,sin,cos=math.pi,math.sin,math.cos
local manifest={}
for _,e in serde.decode("json",fs.readFile("assets/manifest.json")) do
 if e.type~="Mesh" then table.insert(manifest,e) end
end
local points,normals,uv,faces={},{},{},{}
local function vert(p,u,v)
 local i=#points+1
 points[i]=p normals[i]=V(0,0,0)
 uv[i]=string.pack("<ff",u,v)
 return i
end
local function tri(a,b,c)
 local normal=(points[b]-points[a]):Cross(points[c]-points[a])
 if normal.Magnitude<1e-8 then return end
 for _,i in {a,b,c} do normals[i]+=normal end
 table.insert(faces,string.pack("<I2I2I2",a-1,b-1,c-1))
end
local function surface(width,height,fn)
 local start=#points
 for i=0,height do
  for j=0,width do
   local u,v=j/width,i/height
   local p=vert(fn(u*2*pi,v),u,1-v)
   if j>0 and i>0 then
    tri(p-width-2,p,p-1)
    tri(p-width-2,p-width-1,p)
   end
  end
 end
 for i=0,height do
  local k=start+1+i*(width+1)
  local sum=normals[k]+normals[k+width]
  normals[k]=sum normals[k+width]=sum
 end
end
local function vector(v) return string.pack("<fff",v.X,v.Y,v.Z) end
local function array(v) return {v.X,v.Y,v.Z} end
local function emit(name)
 local min,max=points[1],points[1]
 local xyz,nrm={},{}
 for i,p in points do
  min=V(math.min(p.X,min.X),math.min(p.Y,min.Y),math.min(p.Z,min.Z))
  max=V(math.max(p.X,max.X),math.max(p.Y,max.Y),math.max(p.Z,max.Z))
  xyz[i]=vector(p)
  nrm[i]=vector(normals[i].Magnitude>1e-8 and normals[i].Unit or V(0,1,0))
 end
 local views,accessors={},{}
 local blob=""
 local function add(values,count,kind,component)
  local data=table.concat(values)
  table.insert(views,{buffer=0,byteOffset=#blob,byteLength=#data})
  table.insert(accessors,{bufferView=#views-1,count=count,type=kind,componentType=component})
  blob..=data..string.rep("\0",(-#data)%4)
 end
 add(xyz,#xyz,"VEC3",5126)
 accessors[1].min=array(min) accessors[1].max=array(max)
 add(nrm,#xyz,"VEC3",5126)
 add(uv,#xyz,"VEC2",5126)
 add(faces,#faces*3,"SCALAR",5123)
 local info=serde.encode("json",{
  asset={version="2.0",generator="Briar Glen"},scene=0,scenes={{nodes={0}}},nodes={{name=name,mesh=0}},
  meshes={{name=name,primitives={{attributes={POSITION=0,NORMAL=1,TEXCOORD_0=2},indices=3}}}},
  buffers={{byteLength=#blob}},bufferViews=views,accessors=accessors,
 })
 info..=string.rep(" ",(-#info)%4)
 local header=string.pack("<c4I4I4I4c4","glTF",2,28+#blob+#info,#info,"JSON")
 local file="assets/models/"..name..".glb"
 fs.writeFile(file,header..info..string.pack("<I4c4",#blob,"BIN\0")..blob)
 table.insert(manifest,{name=name,type="Mesh",file=file})
 print(name,#xyz,"vertices",#faces,"triangles")
 points,normals,uv,faces={},{},{},{}
end
-- Cubic anatomical contours. Entries are lateral/depth radii and centre offset.
local function profile(knots,t)
 local f=math.clamp(t,0,.999999)*(#knots-1)
 local i=1+math.floor(f)
 f%=1
 local function sample(j)
  local a,b,c,d=knots[math.max(1,i-1)][j],knots[i][j],knots[i+1][j],knots[math.min(#knots,i+2)][j]
  return b+.5*f*(c-a+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))
 end
 return math.max(.001,sample(1)),math.max(.001,sample(2)),sample(3)
end
local thorax={{0,0,0},{.68,.45,0},{.71,.54,0},{.42,.36,.08},{.39,.34,.08},
 {.54,.41,.06},{.77,.49,.07},{.92,.58,.07},{1.09,.62,.02},{1.34,.61,.02},{1.23,.51,0},{.42,.36,-.05},{0,0,0}}
surface(48,64,function(a,v)
 local w,d,z=profile(thorax,v)
 local front=math.max(0,-cos(a))
 local hollow=front^5*.22*math.exp(-((v-.59)*6)^2)
 local rib=.062*cos(79*v+cos(a)*3.2)*math.exp(-((v-.61)*6)^4)
 local blade=.14*(1-front)*math.exp(-((v-.76)*8)^2)*math.cos(a*6)
 return V(sin(a)*(w+rib),v*3.59-1.795,cos(a)*(d+rib+blade)+z+hollow)
end)
emit("Thorax")
local head={{0,0,0},{.64,.46,0},{.72,.65,.02},{.72,.68,.02},{.59,.62,.02},{.51,.46,-.06},{.23,.27,-.11},{0,0,-.12}}
surface(48,35,function(a,v)
 local w,h,y=profile(head,v)
 local orbit=.24*math.exp(-((math.abs(sin(a))-.72)*5)^2-((v-.62)*8)^2)
 return V(sin(a)*(w-orbit),y+cos(a)*(h-orbit*.6),-v*1.51)
end)
emit("Calvarium")
local nasal={{0,0,0},{.34,.27,0},{.39,.36,.03},{.34,.29,.04},{.27,.26,0},{.25,.19,-.01},{.26,.13,-.06},{0,0,-.09}}
surface(32,32,function(a,v)
 local w,h,y=profile(nasal,v)
 return V(sin(a)*w,y+cos(a)*h-.08*math.exp(-((sin(a))*6)^2)*v,-v*1.86)
end)
emit("Nasal")
for _,name in {"Flexor","Shank","Claw"} do
 local knots=if name=="Claw" then {{0,0,0},{.14,.18,0},{.12,.16,0},{.085,.1,.04},{.03,.04,.15},{0,0,.29}}
  elseif name=="Shank" then {{0,0,0},{.19,.22,0},{.22,.26,.04},{.16,.17,.03},{.11,.095,0},{.095,.09,0},{.11,.12,0},{0,0,0}}
  else {{0,0,0},{.32,.32,0},{.33,.38,.03},{.29,.33,.05},{.23,.27,.01},{.17,.15,0},{.14,.14,0},{0,0,0}}
 surface(20,24,function(a,v)
  local w,h,y=profile(knots,v)
  local r=1+.089*cos(5*a+v*2.4)*sin(v*pi)
  return V(sin(a)*w*r,y+cos(a)*h*r,-v*2.6)
 end)
 emit(name)
end
-- A crooked trunk with descending branch sprays. Each twig tapers to a
-- closed tip. Radial spacing follows a golden angle to avoid stacked rings.
for kind=1,2 do
 local function axis(t) return V(.68*sin(t*3+kind),t*32,.31*cos(t*7)) end
 surface(10,16,function(a,v)
  local r=.59*(1-v)+.01
  return axis(v)+V(sin(a)*r,0,cos(a)*r)
 end)
 for i=1,47 do
  local t=.16+i/58
  local a=i*2.39996+kind
  local out,side=V(sin(a),0,cos(a)),V(cos(a),0,-sin(a))
  local len=(1-t)^.74*(8.3+1.42*sin(i*15+kind))
  local start=axis(t)
  surface(7,6,function(angle,v)
   local r=.01+len*.26*sin(v*pi)^.65*(.85+.18*sin(i+angle*3+v*18))
   return start+out*len*v+side*(cos(angle)*r+.25*sin(v*4+i))+
    V(0,math.sin(angle)*r*.64+len*(.4*v*v-.82*v)+v*.85,0)
  end)
 end
 emit("Spruce"..kind)
end
for key,shell in require("./architecture") do
 points,normals,uv,faces={},{},{},{}
 for _,piece in shell.pieces do
  for _,axis in {"X","Y","Z"} do
   for _,s in {-1,1} do
    local start=#points
    for _,corner in {{-1,-1},{1,-1},{1,1},{-1,1}} do
     local x,y=corner[1],corner[2]
     local dir=axis=="X" and V(s,x,y) or axis=="Y" and V(y,s,x) or V(x,y,s)
     vert(piece.frame*(piece.size*dir*.5),(x+1)*.5,(y+1)*.5)
    end
    local a,c=start+1,start+3
    local b,d=start+2,start+4
    if s<0 then b,d=d,b end
    tri(a,b,c) tri(a,c,d)
   end
  end
 end
 emit(key)
end
require("./masonry")(V,vert,tri,emit)
require("./keep")(V,vert,tri,emit)
require("./caller")(V,surface,profile,emit)
fs.writeFile("assets/manifest.json",serde.encode("json",manifest,true).."\n")
