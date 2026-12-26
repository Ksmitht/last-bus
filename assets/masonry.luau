-- One indexed primitive per reusable section. Local +Z faces the street.
return function(V,vert,tri,emit)
 local seed=28153
 local function rand()
  seed=seed*16807%2147483647
  return seed/2147483647
 end
 local function mortar(x,y,w,h)
  local a=vert(V(x,y,0),.02,.77)
  local b=vert(V(x+w,y,0),.98,.77)
  local c=vert(V(x+w,y+h,0),.98,.98)
  local d=vert(V(x,y+h,0),.02,.98)
  tri(a,b,c)
  tri(a,c,d)
 end
 -- Three uneven octagonal rings and a raised crown. Keep the back closed
 -- so the noses and returns read correctly along an opening or a corner.
 local function rock(x,y,w,h,d,cut)
  local patch=cut and ({1,3,6,8,10})[math.ceil(rand()*5)] or math.floor(rand()*12)
  local u,v=(patch%4+.5)/4,(math.floor(patch/4)+.5)/4
  local cx,cy=x+w*.5,y+h*.5
  local slope=(rand()-.5)*(cut and .045 or .127)
  local outline={}
  for i,p in {{-1,-.6},{-.63,-1},{.61,-1},{1,-.58},{1,.61},{.57,1},{-.65,1},{-1,.59}} do
   local function chip(k) return math.sign(k)*(math.abs(k)==1 and 1-.064*rand() or (cut and .82 or .42)+rand()*(cut and .13 or .4)) end
   outline[i]={chip(p[1]),chip(p[2])}
  end
  local prev
  for j,r in {cut and .92 or .81,1,cut and .9 or .72} do
   local ring={}
   for i,p in outline do
    local a,b=p[1]*r,p[2]*r
    if cut and w>4 then a=math.sign(a)*(1-(1-math.abs(a))*1.72/w) end
    local z=if j==1 then -.018 elseif j==2 then d*(.51+.2*rand()) else d*(.8+.17*rand())
    ring[i]=vert(V(cx+a*(w-.041)*.5,cy+b*(h-.041)*.5+a*slope,z),u+.111*a,v-.111*b)
   end
   if prev then
    for i=1,8 do
     local k=i%8+1
     tri(prev[i],prev[k],ring[k])
     tri(prev[i],ring[k],ring[i])
    end
   else
    for i=2,7 do tri(ring[1],ring[i+1],ring[i]) end
   end
   prev=ring
  end
  local top=vert(V(cx+(rand()-.5)*w*.31,cy+(rand()-.5)*h*.35,d),u,v)
  for i=1,8 do tri(prev[i],prev[i%8+1],top) end
 end
 for _,spec in {{"Pier",4,12},{"Narrow",2,12},{"Span",9,12},{"Course",10,3}} do
  local name,w,h=table.unpack(spec)
  mortar(0,0,w,h)
  local y=0
  for j=1,h do
   local nextY=j==h and h or j+(rand()-.5)*.24
   local count=math.floor(w/1.78)+(j%2)
   local x=0
   for k=1,count do
    local right=k==count and w or (k+(rand()-.5)*.39)*w/count
    rock(x,y,right-x,nextY-y,.23+.155*rand(),false)
    x=right
   end
   y=nextY
  end
  emit("Stone"..name)
 end
 for _,door in {false,true} do
  local w,h=door and 6.2 or 10.1,door and 9 or 6.35
  for _,x in {-.76,w} do
   mortar(x,0,.76,h)
   local rows=door and 7 or 5
   for i=1,rows do rock(x,(i-1)*h/rows,.76,h/rows,.48+.08*rand(),true) end
  end
  mortar(-.96,h,w+1.92,.91)
  rock(-.96,h,w+1.92,.91,.59,true)
  if not door then
   mortar(-.94,-.56,w+1.88,.56)
   rock(-.94,-.56,w+1.88,.56,.62,true)
  end
  emit(door and "StonePortal" or "StoneWindow")
 end
 for i=0,9 do
  -- Turn dressed blocks around the return. A bevel at both ends
  -- gives the two exposed faces the same relief and texel density.
  local first
  local u,v=(rand()>.5 and .375 or .625),.375
  local w,d=2.55-.26*(i%2),2.29+.26*(i%2)
  local prev
  for j,y in {0,.155,.99,1.173} do
   local ring={}
   local bevel=(j==1 or j==4) and .143 or 0
   for k=0,8 do
    local a=math.pi*k/4
    local x,z=math.sin(a),math.cos(a)
    local function corner(t) return math.sign(t)*math.abs(t)^.37 end
    local p=V((w/2-bevel)*corner(x)-w/2,1.2*i+y+.023*math.cos(a*3+i),(d/2-bevel)*corner(z)-d/2)
    ring[k]=vert(p,u+.221*(k/8-.5),v+.108-.18*y)
    if k>0 and prev then
     tri(prev[k-1],prev[k],ring[k])
     tri(prev[k-1],ring[k],ring[k-1])
    end
   end
   first=first or ring
   prev=ring
  end
  for k=1,6 do
   tri(first[0],first[k+1],first[k])
   tri(prev[0],prev[k],prev[k+1])
  end
 end
 emit("StoneCorner")
end
