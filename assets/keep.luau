-- Fieldstone atlas. Six-sided faces, cut corners and a chipped projecting
-- bevel. Leave out the buried backs on the large repeating wall panels.
return function(V,vert,tri,emit)
 local seed=817
 local function rand()
  seed=seed*16807%2147483647
  return seed/2147483647
 end
 local function block(points,back,front,bevel,closed)
  local patch=math.floor(rand()*12)
  local u,v=(patch%4+.5)/4,(math.floor(patch/4)+.5)/4
  local x,y=0,0
  for _,p in points do
   x+=p[1]/#points
   y+=p[2]/#points
  end
  local w,h=0,0
  for _,p in points do
   w=math.max(w,math.abs(x-p[1]))
   h=math.max(h,math.abs(y-p[2]))
  end
  local first,prev
  for _,spec in closed and {{back,0},{front-bevel,0},{front,bevel}} or {{back,0},{front,bevel}} do
   local ring={}
   for i,p in points do
    local a,b=(p[1]-x)/w,(p[2]-y)/h
    local chip=spec[2]*(.72+.45*rand())
    ring[i]=vert(V(x+a*(w-chip),y+b*(h-chip),spec[1]),u+.112*a,v-.112*b)
   end
   if prev then
    for i=1,#points do
     local j=i%#points+1
     tri(prev[i],prev[j],ring[j])
     tri(prev[i],ring[j],ring[i])
    end
   end
   first=first or ring
   prev=ring
  end
  for i=2,#points-1 do
   tri(prev[1],prev[i],prev[i+1])
   if closed then tri(first[1],first[i+1],first[i]) end
  end
 end
 local function rect(x,y,w,h,z,d,b)
  block({{x,y},{x+w,y},{x+w,y+h},{x,y+h}},z,z+d,b,true)
 end
 for _,floor in {false,true} do
  local w,h=18,16
  local a=vert(V(0,0,0),.02,.77)
  local b=vert(V(w,0,0),.98,.77)
  local c=vert(V(w,h,0),.98,.98)
  local d=vert(V(0,h,0),.02,.98)
  tri(a,b,c)
  tri(a,c,d)
  local y=0
  local rows=floor and 5 or 7
  for j=1,rows do
   local top=j==rows and h or (j+.18*rand()-.09)*h/rows
   local x=0
   local count=(floor and 3 or 4)+j%2
   for k=1,count do
    local right=k==count and w or (k+.42*rand()-.21)*w/count
    local m,n=.08+.38*rand(),.08+.36*rand()
    local l,r,t,s=x+.023,right-.023,top-.024,y+.024
    block({{l,s+m},{l+m,s},{r,s},{r,t-n},{r-n,t},{l,t}},0,.21+.14*rand(),.16,false)
    x=right
   end
   y=top
  end
  emit(floor and "StoneFlags" or "StoneKeep")
 end
 -- Each pair of merlons rests on a projecting course with dog-tooth corbels.
 for i=0,3 do
  local x=i*3
  rect(x+.02,0,2.96,1.07,-1.5,3,.14)
  rect(x+.68,-1.4,1.64,1.39,-.8,2,.17)
  if i%2==0 then
   for j=0,1 do rect(x+.05,1.1+1.5*j,2.9,1.47,-1.14,2.28,.14) end
   rect(x-.09,4.11,3.18,.55,-1.34,2.68,.12)
  end
 end
 emit("StoneCrown")
 -- Raised voussoirs with a deeper central keystone. The spring line
 -- sits just above the rectangular opening of the working door.
 for _,s in {-1,1} do
  for i=0,5 do rect(s*4.07-.65,i*1.6,1.3,1.55,0,.74+.18*rand(),.12) end
 end
 local function arc(i,r)
  return {math.cos(i*math.pi/11)*r,9.6+math.sin(i*math.pi/11)*r}
 end
 for i=0,10 do
  local a,b=i+.014,i+.986
  local r=i==5 and 5.18 or 4.74
  block({arc(a,3.42),arc(a,r),arc(b,r),arc(b,3.42)},0,i==5 and 1.28 or .93,.105,true)
 end
 emit("StoneArch")
 -- Three individually nosed treads in a 30-degree bay. Rotate local +Z
 -- to vertical at assembly. Negative Y in this plane points radially out.
 for j=0,2 do
  local function tread(angle,r)
   return {math.sin(math.rad(angle))*r,-math.cos(math.rad(angle))*r}
  end
  local a,b=j*10-15,(j+1)*10-15
  local top=(j+.5)*1.6/3
  block({tread(a,5.55),tread(a,18.9),tread(b,18.9),tread(b,5.55)},top-1.04,top-.06,.07,true)
  for i=0,3 do
   local r=5.6+i*3.28
   block({tread(a+.05,r),tread(a+.05,r+3.24),tread(b-.05,r+3.24),tread(b-.05,r)},top-.18,top+.04,.085,true)
  end
 end
 emit("StoneFlight")
end
