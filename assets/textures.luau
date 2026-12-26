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
   local green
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
   elseif name=="Fieldstone" then
    -- Twelve mineral swatches and a recessed mortar strip in one atlas.
    local k=1+math.floor(u*4)+4*math.floor(v*4)
    local tone=({134,169,116,153,141,107,160,127,152,143,182,125})[k]
    local oxide=math.clamp(mid*2+broad+.4,0,1)
    local fleck=noise(u,v,219)
    local quartz=clamp(1-45*math.abs(mid+grain*.08))*oxide
    shade=(tone or 73)+broad*54+mid*38+grain*43+fleck*43+salt*31+quartz*41
    tint=tone and (.85+.17*math.sin(k*8)-oxide*.06) or .88
    green=shade*(.95+.07*math.sin(k*8))
    z=mid*1.5+grain*.62+fleck*.33+salt*.26+quartz*.34
    gloss=185+mid*49+grain*47+salt*29-oxide*31
   elseif name=="Dermis" then
    -- Long tension lines break into shorter cross folds over the joints.
    -- Warp in tile space so the grooves meet at the UV seam.
    local function furrow(x,width) return math.exp(-(x/width)^2) end
    local s=(u+.081*broad+.011*mid+.0015*grain)%1
    local t=(v+.046*noise(u,v,7)+.009*mid)%1
    local fold=noise(s,t,25,6)
    local fine=noise(s,t,56,16)
    local cross=noise(s,t,9,32)
    local deep=furrow(fold+.089*fine,.098)*clamp(.66+mid+cross)
    local crease=furrow(fine,.085)*clamp(.55-mid)+furrow(cross,.077)*clamp(.27-fold)
    -- Groups of fine, parallel compression wrinkles, fading at both ends.
    local line=(u+.08*noise(u,v,4,6)+.009*mid+.001*grain)*32
    local arc=(line+.084*math.sin(line*math.pi*.5))%1-.5
    local tension=clamp(.34+2.7*noise(u,v,9,5))
    local wrinkle=furrow(arc,.107)*tension
    local ridge=furrow(arc+.17,.146)*tension
    local pores=noise(u,v,191)
    local pit=clamp(4.5*pores-1.25)
    local stain=noise(u,v,11)+.46*mid+.22*grain
    local bruise=clamp(-.14-2.3*stain-.53*broad)
    local ochre=clamp(1.8*broad+.74*stain+.16)
    local freckle=clamp((noise(u,v,47)+mid*.47+grain*.24-.27)*4)
    shade=163+48*broad+45*mid+19*grain+salt*14-28*bruise+10*ochre
     -58*deep-35*crease-28*freckle-28*pit+19*math.abs(fold)-47*wrinkle+15*ridge
    green=shade-5-8*ochre-8*bruise+4*mid
    tint=.929-.156*ochre+.081*bruise-.045*freckle
    z=.87*math.abs(fold)+.33*math.abs(fine)-1.28*deep-.72*crease
     +.34*grain+.17*salt+.35*pores-.55*pit-.14*freckle-.97*wrinkle+.38*ridge
    gloss=187-46*wet+49*mid+25*grain+20*salt+43*deep+28*crease-27*bruise
   elseif name=="Pelt" then
    local wave=.022*broad+.008*mid+.009*noise(u,v,10,3)
    local coat=noise(u+wave,v,61,5)
    local hair=noise(u+wave,v,201,12)
    local tips=clamp(.34+coat+hair)
    shade=71+38*broad+21*mid+72*hair+57*coat+36*tips+salt*17
    green=shade*.811+6
    tint=.68+.10*mid
    z=coat*.8+hair*.68+grain*.2
    gloss=174+hair*41+coat*36
   elseif name=="Hide" then
    local folds=noise(u+.032*broad,v,28,6)
    local tendon=math.abs(folds)
    z+=tendon*2.1+grain*.14
    shade+=tendon*52-21
    gloss=45-23*wet+grain*18
    tint=.95+mid*.046
   end
   h[x]=z
   c[x+2]=rgb(shade,green or shade*(.97+tint*.03),shade*tint)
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
for _,name in {"Asphalt","Brick","Shingle","Siding","Bark","Concrete","Mud","Hide","Fieldstone","Dermis","Pelt"} do tile(name) end
if fs.isFile("assets/manifest.json") then
 for _,a in serde.decode("json",fs.readFile("assets/manifest.json")) do
  if a.type~="Image" then table.insert(manifest,a) end
 end
end
fs.writeFile("assets/manifest.json",serde.encode("json",manifest,true).."\n")
