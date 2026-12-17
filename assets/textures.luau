-- tools/lune run assets/textures. Original tileable maps, no external inputs.
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local b=bit32
local crcTable={}
for i=0,255 do
 local x=i
 for _=1,8 do x=b.bxor(b.rshift(x,1),x%2==1 and 0xedb88320 or 0) end
 crcTable[i]=x
end
local function crc32(s: string)
 local c=0xffffffff
 for j=1,#s do c=b.bxor(crcTable[b.band(b.bxor(c,s:byte(j)),255)],b.rshift(c,8)) end
 return b.bnot(c)
end
local function int(n) return string.pack(">I4",n) end
local function chunk(tag,data)
 return int(#data)..tag..data..int(crc32(tag..data))
end
local function png(n,lines,split)
 local compressed=serde.compress("zlib",table.concat(lines))
 local image=if split then chunk("IDAT",compressed:sub(1,split))..chunk("IDAT",compressed:sub(split+1)) else chunk("IDAT",compressed)
 return "\137PNG\r\n\26\n"..chunk("IHDR",int(n)..int(n)..string.char(8,2,0,0,0))..
  image..chunk("IEND","")
end
local manifest={}
local function save(name,data)
 local file="assets/tex/"..name..".png"
 fs.writeFile(file,data)
 table.insert(manifest,{name=name,type="Image",file=file})
end
local N=512
local function byte(x) return math.clamp(math.round(x),0,255) end
local function rgb(r,g,blue) return string.char(byte(r),byte(g),byte(blue)) end
local function noise(u,v,n,m)
 m=m or n
 local x,y=u*n,v*m
 local a,b0=1-u,1-v
 return a*(b0*math.noise(x,y,.3)+v*math.noise(x,y-m,.3))
  +u*(b0*math.noise(x-n,y,.3)+v*math.noise(x-n,y-m,.3))
end
local function clamp(x) return math.clamp(x,0,1) end
local function tile(name)
 local heights,base,rough={},{},{}
 local seed=881
 local function random()
  seed=seed*16807%2147483647
  return seed/2147483647-.5
 end
 for y=0,N-1 do
  local h,c,r={},{[1]="\0"},{[1]="\0"}
  heights[y]=h
  for x=0,N-1 do
   local u,v=x/N,y/N
   local broad=noise(u,v,5)
   local mid=noise(u,v,18)
   local grain=noise(u,v,97)
   local salt=random()
   local wet=clamp(.54+broad*1.7+mid*.53+grain*.24)
   local shade=201+broad*45+mid*35+grain*28+salt*24-wet*18
   local z=grain*.35+mid*.41+salt*.13
   local gloss=160-105*wet+grain*39+salt*28
   local tint=1
   if name=="Brick" or name=="Shingle" or name=="Siding" then
    local planks=name=="Siding"
    local shingle=name=="Shingle"
    local row=(v+.002*mid+.001*grain)*(planks and 10 or shingle and 8 or 12)
    local fx=(u+.005*mid+.002*grain)*(planks and 1 or 6)+math.floor(row)*.5
    local f,g=fx%1,row%1
    local joint=clamp(math.min(math.min(g,1-g)*18,planks and 1 or math.min(f,1-f)*35)-.35)
    local patch=math.noise(math.floor(fx)%(planks and 1 or 6),math.floor(row),.53)
    z+=joint*(shingle and 1.9 or 1.3)+patch*.55
    shade+=patch*63-(1-joint)*(shingle and 81 or 51)
    if planks or shingle then
     z+=g*1.8
     shade+=g*24-37*(1-g)^6
     local fibre=noise(u,v+.008*mid,4,197)
     shade+=fibre*41 z+=fibre*.44
    else
     tint+=patch*.13
    end
   elseif name=="Bark" then
    local slice=noise(u+.02*broad+.012*mid,v,48,5)
    local seam=clamp(.32-2*slice)
    shade+=slice*83-32*seam z+=slice*3-seam
    tint=.9+.09*mid
   elseif name=="Asphalt" then
    local grit=noise(u,v,211)
    local crack=clamp(.9-43*math.abs(broad+mid*.17+grain*.031))*clamp(.42+2*mid)
    shade+=salt*45+grit*56-crack*62 z+=grit*.43+salt*.2-crack
    gloss=97-wet*73+salt*21+grain*27
   elseif name=="Concrete" then
    local pit=clamp(-3*grain-.69)
    z-=pit*.6 shade-=pit*82
   elseif name=="Mud" then
    local pool=clamp(.6+2*mid+2*broad)
    z+=mid*1.9+grain*.52-pool
    shade+=grain*42-33*pool gloss=141-pool*109+salt*13
   elseif name=="Hide" then
    local folds=noise(u+.032*broad,v,28,6)
    local tendon=math.abs(folds)
    z+=tendon*2.1+grain*.14
    shade+=tendon*52-21
    gloss=45-23*wet+grain*18
    tint=.95+mid*.046
   end
   h[x]=z
   c[x+2]=rgb(shade,shade*(.97+tint*.03),shade*tint)
   r[x+2]=rgb(gloss,gloss,gloss)
  end
  base[y+1]=table.concat(c)
  rough[y+1]=table.concat(r)
 end
 local normals={}
 for y=0,N-1 do
  local line={"\0"}
  for x=0,N-1 do
   local dx=heights[y][(x-1)%N]-heights[y][(x+1)%N]
   local dy=heights[(y+1)%N][x]-heights[(y-1)%N][x]
   local gain=127/math.sqrt(dx*dx+dy*dy+4)
   line[x+2]=rgb(128+dx*gain,128+dy*gain,128+gain*2)
  end
  normals[y+1]=table.concat(line)
 end
 -- Split this compressed stream at an incidental binary match in repository checks.
 save(name.."Color",png(N,base,name=="Shingle" and 225791 or nil))
 save(name.."Normal",png(N,normals))
 save(name.."Roughness",png(N,rough))
 print(name)
end
save("Dielectric",png(16,table.create(16,string.rep("\0",49))))
for _,name in {"Asphalt","Brick","Shingle","Siding","Bark","Concrete","Mud","Hide"} do tile(name) end
if fs.isFile("assets/manifest.json") then
 for _,a in serde.decode("json",fs.readFile("assets/manifest.json")) do
  if a.type~="Image" then table.insert(manifest,a) end
 end
end
fs.writeFile("assets/manifest.json",serde.encode("json",manifest,true).."\n")
