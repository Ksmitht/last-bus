-- Survey coordinates are distances across the valley and upstream (+Z).
-- This module also runs under Lune when the place is assembled.
local V=(Vector3 or require("@lune/roblox").Vector3).new
local sin,cos,abs=math.sin,math.cos,math.abs
local function ramp(x,a,b)
 local f=math.clamp((x-a)/(b-a),0,1)
 return f*f*(3-2*f)
end
local Land={extent=512,waterLevel=0}
-- Shoulders of three glacial terraces. The flats hold level foundations,
-- with most of the bends concentrated in the green space between blocks.
function Land.shift(z)
 return -84+49*ramp(z,-108,-38)+48*ramp(z,40,102)+18*ramp(z,183,274)-46*ramp(-z,201,346)
end
function Land.channel(z)
 return Land.shift(z)+4+2.8*sin(z/29)+1.8*sin(z/14)+19*sin(z/44)*ramp(abs(z),235,335)
end
local function tributary(x)
 return -246+5*sin(x/19)-8*cos(x/37)-.22*(x+72)
end
Land.river={points={},width=11,halfWidth=11}
Land.creek={points={},width=6,halfWidth=6}
for z=-512,512,8 do table.insert(Land.river.points,V(Land.channel(z),0,z)) end
for x=-92,180,8 do table.insert(Land.creek.points,V(x,0,tributary(x))) end
function Land.distance(x,z)
 local river=abs(x-Land.channel(z))-11
 local creek=math.max(abs(z-tributary(x))-6,-92-x,x-180)
 return math.min(river,creek),creek<river
end
function Land.inWater(pos)
 -- Root centres are ~3 studs above the bed. Reject bridge decks and jumps.
 if pos.Y>3.35 or pos.Y< -4 then return 0 end
 local d,small=Land.distance(pos.X,pos.Z)
 return (small and 2.42 or 2.85)*ramp(-d,0,small and 3.6 or 8)
end
-- The east road meets a cut platform. Blend the shoulders back into
-- the hillside beyond the foundations, including the circular stair.
function Land.terrace(x,z)
 return ramp(x,222,300)*(1-ramp(x,442,487))*(1-ramp(abs(z-24),55,94))
end
function Land.grade(x,z)
 local u=x-Land.shift(z)
 local a=abs(u)
 local west=u<0
 local shelf=(west and 3.2 or 2.5)*ramp(a,69,89)+(west and 4.2 or 5.4)*ramp(a,132,153)
 local toe=math.max(0,a-257,abs(z)-237)
 local east=ramp(x,215,260)*(1-ramp(abs(z-39),39,85))
 local north=ramp(-z,225,258)*(1-ramp(abs(u+66),61,117))
 local hill=ramp(toe,0,174)*(1-.91*math.max(east,north))
 local shoulder=hill*(107+29*sin(x/39+z/73)+17*cos(z/18-x/52)+11*sin(z/13+x/9))
 local knoll=10*ramp(a,254,344)+10*ramp(-z,240,320)
 local natural=3.7+shelf+shoulder+knoll
 -- Ease the full approach into one grade. The underlying knoll otherwise
 -- puts a steep lip across the inner lane at the first bend.
 local approach=ramp(x,213,224)*(1-ramp(x,300,314))*(1-ramp(abs(z-56),39,61))
 natural+=(11.6-natural)*approach
 return natural+(24-natural)*Land.terrace(x,z)
end
function Land.height(x,z)
 local d,small=Land.distance(x,z)
 if d<0 then return -(small and 2.42 or 2.85)*ramp(-d,0,small and 3.6 or 8) end
 local grade=Land.grade(x,z)
 return grade*ramp(d,0,small and 29 or 11)
end
function Land.point(u,z)
 local x=u+Land.shift(z)
 return V(x,Land.grade(x,z),z)
end
Land.lots={-176,-112,-48,48,112,176}
Land.rows={-145,3,141}
local p=Land.point
Land.crossings={}
for i,row in {{-211,-222,-207,-218,-204},{-82,-65,-72,-58,-74},{80,61,71,65,85},{201,215,209,220,202}} do
 -- Keep the deck level across the cut. The edge intersections fan out.
 local z=row[3]
 Land.crossings[i]={p(-220,row[1]),p(-112,row[2]),p(-18,z),p(26,z),p(112,row[4]),p(220,row[5])}
end
Land.lanes={}
for _,j in {1,3,6} do
 local line={}
 local offset=({[1]=-217,[3]=-18,[6]=217})[j]
 for i,row in Land.crossings do
  table.insert(line,row[j])
  if i<=3 then
   local z=Land.rows[i]
   for _,dz in {-38,0,38} do
    table.insert(line,p(offset+(j==3 and 0 or 4*sin((z+dz)/36)),z+dz))
   end
  end
 end
 table.insert(Land.lanes,line)
end
Land.spurs={
 {Land.crossings[1][2],p(-101,-256),p(-73,-277),p(-49,-312)},
 {Land.crossings[3][6],p(267,67),p(307,34),p(333,24),p(353,24)},
}
Land.outline={}
for _,pair in {
 {-254,-219},{-202,-250},{-132,-262},{-81,-309},{-43,-338},{-10,-320},{34,-276},{110,-296},
 {219,-255},{251,-224},{267,-147},{253,-73},{301,-52},{393,-47},{475,-26},{484,37},
 {418,90},{326,101},{264,112},{273,153},{238,222},{144,250},{76,268},{10,264},{-79,258},
 {-156,255},{-227,230},{-271,174},{-270,101},{-291,35},{-277,-37},{-251,-90},{-278,-156},
} do table.insert(Land.outline,p(pair[1],pair[2])) end
return Land
