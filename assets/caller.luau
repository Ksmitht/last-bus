-- Original creature sculpt. Measurements are in each procedural joint's space.
return function(V,surface,profile,emit)
 local sin,cos,pi,exp=math.sin,math.cos,math.pi,math.exp
 local function hill(x) return exp(-x*x) end
 local function oval(p,x,y,z,segments)
  surface(segments or 12,8,function(a,t)
   local r=sin(t*pi)
   return p+V(x*r*sin(a),-y*cos(t*pi),z*r*cos(a))
  end)
 end
 local function sweep(p,q,r,h,curve,shape,n,m)
  local axis=(q-p).Unit
  local right=(math.abs(axis.X)<.91 and V(1,0,0) or V(0,1,0)):Cross(axis).Unit
  local across=right:Cross(axis)
  surface(n or 10,m or 9,function(a,t)
   return p:Lerp(q,t)+curve*(4*t*(1-t))+
    (right*(sin(a)*r)+across*(cos(a)*h))*shape(t)
  end)
 end
 local function round(t) return sin(pi*t)^.46 end
 local function pointed(t) return (1-t)^.74*math.min(1,10*t)^.5 end
 local zero=V(0,0,0)
 -- Rib folds wrap around the chest into a smooth hollow under the sternum.
 local chest={{0,0,0},{.64,.44,.04},{.73,.49,.06},{.54,.39,.06},{.44,.36,.12},
  {.55,.45,.08},{.81,.55,.04},{.99,.64,0},{1.13,.68,-.03},{1.36,.65,0},
  {1.33,.53,.04},{.65,.4,.07},{0,0,.05}}
 surface(60,74,function(a,t)
  local w,d,z=profile(chest,t)
  local x,f=sin(a),-cos(a)
  local front=math.max(0,f)
  local rib=hill((t-.597)*6.5)*(.024+.039*math.abs(x))*
   cos(97*t+4.6*f+2.12*front^10+.47*sin(2*a))*(1-front^30)
  local sternum=.092*front^52*hill((t-.69)*6)
  local hollow=.20*front^5*hill((t-.38)*8)
  local spine=math.max(0,-f)^44*(.105+.034*cos(94*t))
  local ridge=.09*hill((t-.82+.082*front)*44)*front
  return V((w+rib)*x,3.78*t-.55,z-(d+rib+ridge)*f-sternum+hollow+spine)
 end)
 emit("Gaunt")
 -- The two tapers carry broad knuckles over the pivot, then narrow to cords.
 for _,upper in {true,false} do
  local contour=upper and {{0,0,0},{.91,.91,0},{1,1,.04},{.79,.86,.06},{.71,.81,.04},
   {.68,.72,-.03},{.49,.53,-.07},{.5,.54,-.04},{.57,.62,0},{0,0,0}}
   or {{0,0,0},{.82,.88,0},{.92,.94,0},{1,.95,.05},{.84,.81,.07},
    {.58,.62,.06},{.46,.53,.04},{.42,.48,.01},{.53,.52,0},{0,0,0}}
  surface(18,36,function(a,t)
   local w,h,y=profile(contour,t)
   local crease=hill((t-(upper and .855 or .15))*12)
   local tendon=.074*sin(5*a+3*t)+.045*cos(3*a-6*t)+.042*sin(8*a+t)
   local factor=1+tendon*sin(t*pi)+crease*(.056*cos(143*t+.8*cos(a))+.098*cos(3*a))
   -- Round off the ends with quarter circles beyond the joint centres.
   -- Straight tapers would project a point through the opposite segment
   -- when the forearm folds back against the upper arm in pursuit.
   local z
   if t<1/9 then
    local angle=t*9*pi*.5
    local section=contour[2]
    w,h=section[1]*sin(angle),section[2]*sin(angle)
    z=(upper and .132 or .086)*cos(angle)
   elseif t>8/9 then
    local angle=(1-t)*9*pi*.5
    local section=contour[9]
    w,h=section[1]*sin(angle),section[2]*sin(angle)
    z=-1-(upper and .093 or .062)*cos(angle)
   else
    z=-(t*9-1)/7
   end
   return V(w*factor*sin(a),(h*cos(a)+y)*factor,z)
  end)
  emit(upper and "Deltoid" or "Radius")
 end
 surface(26,30,function(a,t)
  local r=round(t)*(.375+.103*cos(6*t)+.047*cos(5*a+2*t)+.022*sin(a*9))
  return V(sin(a)*r,cos(a)*r+.064*sin(pi*t),1.17-2.34*t)
 end)
 emit("Throat")
 -- The skull, zygomatic arch, brow and upper lip share one surface.
 -- Cross sections from the nape to the incisors at .15 stud intervals.
 local mask={{0,0,.08},{.511,.527,.1},{.657,.674,.107},{.7,.703,.075},
  {.695,.687,.051},{.672,.661,.035},{.629,.631,.034},{.575,.589,.025},
  {.502,.546,-.008},{.425,.472,-.088},{.34,.398,-.178},{.295,.345,-.223},
  {.261,.305,-.269},{.226,.266,-.317},{.204,.24,-.363},{.198,.222,-.394},
  {.206,.202,-.426},{.184,.164,-.473},{0,0,-.539}}
 local function signedRoot(x,p) return math.sign(x)*math.abs(x)^p end
 surface(60,54,function(a,t)
  local w,h,mid=profile(mask,t)
  local d=2.7*t-.6
  local s,c=sin(a),cos(a)
  local fade=math.min(1,w*6)
  local muzzle=math.clamp((d-.55)*2,0,1)*fade
  local y=mid+h*signedRoot(c,1-.28*muzzle)
  local orbitalY=y-.026+.208*(d-.68)
  local r=((d-.688)/.325)^2+(orbitalY/.185)^2
  local hollow=.269*exp(-1.37*r*r)
  local brow=.105*hill((orbitalY-.196)*10)*hill((d-.574)*4.7)
  local arch=.151*hill((y+.194+.11*(d-.52))*10)*hill((d-.429)*3.1)
  local cheek=.142*hill((y+.34)*8)*hill((d-.647)*5)
  local rim=.044*hill((r-1.18)*2.15)
  local lid=.071*hill((orbitalY+.117+.023*cos(14*d))*17)*hill((d-.702)*4.6)
  -- Two nasal rails flank a shallow sulcus. The sides hollow out below
  -- them, over the roots of the cheek teeth and behind each canine.
  local root=hill((d-1.367)*2.89)
  local rail=hill((math.abs(s)-.46)*6.2)*math.max(0,c)
  local plane=.059*hill((c-.07)*3.4)*root+.038*hill((c-.65)*5)*muzzle
  local lip=hill((c+.745)*4.7)*muzzle
  local furrow=hill((c+.443)*8.4)*muzzle
  local edge=.011*cos(23*d+1.6*s)+.006*sin(38*d-3*s)
  local jowl=hill((d-.971)*3.67)
  local x=(w-plane+lip*(.06+edge+.045*jowl)-.018*furrow)*signedRoot(s,1-.31*muzzle)
  x+=s*(brow+arch+rim+lid-hollow-cheek+.008*sin(5*a+19*d))*fade
  y+=rail*(.049*root+.047*hill((d-.791)*4))
  y-=.04*hill(s*7)*math.max(0,c)*hill((d-.94)*2.5)
  y+=.012*sin(7*a+d*14)*math.abs(s)*fade+edge*lip
  y-=(.034+.093*jowl+.017*sin(13*d+s))*lip+.052*jowl*math.max(0,-c)^4
  local tip=math.max(0,(d-1.8)/.3)
  return V(x,y,-d+.061*tip^5)
 end)
 -- Heavy ramus at the hinge, narrowing to a single shallow jaw under
 -- the premolars. The lower incisors sit behind the upper ones.
 local jaw={{0,0,-.26},{.458,.278,-.308},{.489,.266,-.369},
  {.417,.227,-.454},{.341,.164,-.564},{.269,.122,-.665},
  {.213,.116,-.719},{.185,.11,-.769},{.163,.108,-.819},
  {.151,.113,-.843},{.157,.115,-.865},{.149,.099,-.867},{0,0,-.861}}
 surface(24,24,function(a,t)
  local w,h,y=profile(jaw,t)
  local s,c=sin(a),cos(a)
  local tendon=.031*hill((c+.3)*4)*hill((t-.39)*5)
  local lip=.021*hill((c-.617)*6)*math.min(1,w*7)
  local d=2.16*t-.096-.118*math.max(0,1-9*(1-t))^1.6
  return V(signedRoot(s,.79)*(w+tendon+lip),y+h*(signedRoot(c,.77)+.08*sin(28*t+3*s)),-d)
 end)
 emit("Canid")
 for _,s in {-1,1} do
  -- Dark sloping recess behind the orbital margin, open toward the nose.
  surface(20,10,function(a,t)
   local f=sin(pi*t)
   local u=.256*sin(a)*f*s
   local v=-.036*cos(a)*f+.023*(u/.245)^2+.015*cos(pi*t)^2
   local y=.018-.157*cos(pi*t)+.152*u-.04*(u/.22)^2+.013*sin(21*u)
   return V(s*(.324+.754*u+.657*v),y,-.685+.657*u-.754*v)
  end)
 end
 -- Thin nasal pad. Pinch the lower border, roll the alae into inset
 -- nostrils, then cut the midline groove down through the tip.
 surface(36,16,function(a,t)
  local r=sin(pi*t)^.63
  local x=.136*r*sin(a)*(1+.35*cos(a))
  local y=.069*r*signedRoot(cos(a),.79)
  local cleft=hill(x*65)*math.max(0,-y+.017)
  local nostril=hill((math.abs(x)-.095)*25)*hill((y-.012-.32*(math.abs(x)-.085))*35)
  local depth=.068*cos(t*pi)+(.058*nostril+.31*cleft)*math.max(0,-cos(t*pi))
  return V(x,-.435+y+.36*depth+.19*cleft,-2.031+depth-.11*y+.024*(x/.136)^2)
 end)
 -- The inner lip closes the corners behind the teeth.
 local palate={{0,0,-.483},{.229,.13,-.557},{.199,.135,-.598},{.161,.137,-.621},
  {.123,.14,-.642},{.102,.143,-.671},{.091,.149,-.686},{.093,.106,-.69},{0,0,-.712}}
 surface(14,16,function(a,t)
  local w,h,y=profile(palate,t)
  return V(w*sin(a),y+h*cos(a),-.623-1.329*t)
 end)
 emit("Umber")
 -- Mixed crowns, a gap behind the canines, and short, blunt incisors.
 local function crown(t) return math.min(1,t*9)^.5*(1-t^2)^.44 end
 for _,s in {-1,1} do
  for j,p in {{1.082,.206,.069,.116},{1.24,.184,.065,.117},{1.367,.152,.062,.142},
   {1.503,.136,.035,.098},{1.766,.149,.056,.217},{1.881,.133,.034,.114}} do
   local d,x,w,len=unpack(p)
   local fang=j==5
   local top=V(s*(x-.035),-.442-(d-1)*.09,-d)
   local offset=V(s*.042,-len-.083-.019*sin(j*2+s),fang and .058 or .012)
   sweep(top,top+offset,w,.039,V(s*.003,0,fang and -.034 or -.008),fang and pointed or crown,8,6)
   if j>1 and j~=5 then
    local low=V(s*(x-.062),-.753-(d-1)*.127,-d+.024)
    sweep(low,low+V(.029*s,j==6 and .207 or .119+.026*cos(j+s),-.013),.035,.028,zero,
     j==6 and pointed or crown,7,5)
   end
  end
  for j=0,2 do
   local p=V(s*(.023+j*.043),-.539,-1.993+.012*j*j)
   sweep(p,p+V(s*.005,-.152+.014*cos(j*3+s),.012),.029,.023,zero,crown,7,5)
   local lower=V(s*(.021+j*.039),-.84,-1.898+.009*j*j)
   sweep(lower,lower+V(s*.004,.118+.012*sin(j+s),-.01),.023,.018,zero,crown,6,4)
  end
 end
 emit("Dentition")
 -- Long phalanges, thickened middle knuckles and hooked dark tips.
 local function finger(j)
  local x=(j-2.5)*.127
  local root=V(x,-.335,-.026)
  local mid=V(x*1.75,-1.147+.123*math.abs(j-2.38),-.03)
  return root,mid,mid+V(.12*x,-.298,-.13)
 end
 oval(V(0,-.176,0),.265,.426,.169)
 for j=1,4 do
  local p,q,tip=finger(j)
  sweep(p+V(0,.272,-.042),q+V(0,-.085,0),.065,.064,V(0,0,.041),
   function(t) return round(t)*(1.1+.17*cos(4*pi*t)+.18*hill((t-.9)*17)) end,9,14)
  sweep(q+V(0,.086,0),tip+V(0,-.065,-.013),.059,.058,V(0,0,.018),round,8,7)
 end
 emit("Digits")
 for j=1,4 do
  local _,_,p=finger(j)
  sweep(p+V(0,.095,.04),p+V(0,-.261,-.203),.061,.054,V(0,-.049,.025),pointed,9,8)
 end
 emit("Onyx")
 sweep(V(0,.426,.264),V(0,-.149,-.521),.236,.254,V(0,-.08,0),round,14,10)
 for j=-1,1 do
  sweep(V(j*.126,-.05,-.132),V(.187*j,-.166,-.811+.095*math.abs(j)),.115,.11,V(0,.017,0),round)
 end
 emit("Paw")
 -- Dense overlapping tufts around a continuous hide. Irregular ear edges,
 -- broken hems and uneven lateral lengths also read in silhouette.
 local seed=62731
 local function rand()
  seed=seed*16807%2147483647
  return seed/2147483647
 end
 local function tuft(p,dir,w)
  sweep(p,p+dir,w*.43,w*.69,V((rand()-.5)*.105,.056,(rand()-.5)*.093),pointed,5,4)
 end
 oval(V(0,.304,.233),.841,.656,.779,24)
 for _,s in {-1,1} do
  local tip=V(s*1.014,s>0 and 1.376 or 1.193,.293)
  sweep(V(s*.414,.52,.05),tip,.154,.297,V(.04*s,.06,-.081),pointed,14,12)
  for j=1,107 do
   local a=rand()*2.74-.97
   local y=.08+.679*rand()
   local radius=.847*math.sqrt(1-((y-.304)/.68)^2)
   local p=V(radius*s*cos(a)*.94,y,.18+.91*radius*sin(a))
   tuft(p,V(s*(.06+rand()*.233),-.34-rand()*.83,.106+.11*rand()),.045+.105*rand())
  end
 end
 emit("Cowl")
 oval(V(0,2.685,.225),1.584,.616,.793,26)
 oval(V(0,1.961,.609),1.041,1.293,.457,18)
 for j=1,288 do
  local a=rand()*2*pi
  local x=sin(a)
  local z=cos(a)
  local back=j>181
  local y=back and 1.3+rand()*1.3 or 2.65+.42*rand()
  local p=if back then V(x*.93,y,.58+math.abs(z)*.371) else V(x*1.426,y,.178+z*.705)
  local len=if back then .62+rand()*.86 else .42+.962*rand()*(.51+.49*math.max(z,math.abs(x)))
  tuft(p,V(x*(.14+rand()*.35),-len,.03+z*.399),.061+.147*rand())
 end
 emit("Mantle")
 -- Continuation from nape to hood, aligned with the head lead in both gaits.
 sweep(V(0,.244,1.33),V(0,.33,-1.32),.383,.525,zero,round,20,14)
 for i=1,72 do
  local a=(rand()-.5)*3.98
  tuft(V(.428*sin(a),.282+.29*cos(a),rand()*1.74-.94),
   V(.216*sin(a),.17*cos(a),.33+.56*rand()),.078+.094*rand())
 end
 emit("Hackles")
end
