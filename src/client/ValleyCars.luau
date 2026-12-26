-- The cars people left behind (used by ValleyLife). Some still have a little charge: dim headlights, a single eye, hazard
-- lights. A supply van standing in town (town.Field, two parts named Headlight) keeps its lights on.
-- The server's "Alarm" town event names one car by the position of its body: Atmos plays the sound there and the lights
-- here answer. If that car hasn't streamed in, no other car takes its place; it starts flashing when it arrives.
local Cars={}
Cars.Reach=6 -- studs between the event and its car: less than a car's width, so never a neighbour
Cars.Length=9 -- seconds of flashing, as long as Score's alarm sounds
local WARM,AMBER,RED=Color3.fromRGB(255,221,164),Color3.fromRGB(255,158,54),Color3.fromRGB(255,62,38)
local FLAT=Vector3.new(1,0,1)
local MOODS={"Dying","Single","Hazard","Dead"}

local function sedans()
 local town=workspace:FindFirstChild("Briar Glen")
 local streets=town and town:FindFirstChild("Streets")
 local out={}
 for _,m in streets and streets:GetChildren() or {} do
  local body=m.Name=="Abandoned sedan" and m:FindFirstChild("Body")
  if body then out[m]=body end
 end
 return out
end
-- The body of the closest car within reach of pos, or nil.
function Cars.near(pos)
 local best,bd=nil,Cars.Reach
 for _,body in sedans() do
  local d=((body.Position-pos)*FLAT).Magnitude
  if d<bd then best,bd=body,d end
 end
 return best
end

function Cars.start(env)
 local act={rate=1/24,stats={Cars=0,Beams=0,Alarm=0}}
 local cars={} -- model -> {front, rear, frame, mood, seed}
 local built={} -- lens -> {color, material}
 local rings={} -- {pos, stop}: every alarm still going, whether or not its car is here
 local alarms={} -- model -> os.clock() when it stops
 local lenses={}
 local function paint(p,glow,color)
  local old=built[p]
  if not old then
   if glow<=0 then return end
   old={color=p.Color,material=p.Material}
   built[p]=old
  end
  if old.glow==glow and old.tint==color then return end
  old.glow,old.tint=glow,color
  p.Material=glow>.05 and Enum.Material.Neon or old.material
  p.Color=old.color:Lerp(color,glow)
 end
 local function dark(car)
  for _,list in {car.front,car.rear} do for _,p in list do paint(p,0,WARM) end end
  if car.rig then car.rig:Destroy() end
  car.rig=nil
 end
 -- Which of the cars that are here now have their alarm going.
 local function answer()
  table.clear(alarms)
  for i=#rings,1,-1 do
   local ring=rings[i]
   if os.clock()>=ring.stop then
    table.remove(rings,i)
    continue
   end
   local body=Cars.near(ring.pos)
   if body then alarms[body.Parent]=math.max(alarms[body.Parent] or 0,ring.stop) end
  end
 end
 -- The streets stream in piece by piece, so look again every couple of seconds.
 local function survey()
  local seen={}
  for m,body in sedans() do
   if (body.Position-env.eye).Magnitude>150 then continue end
   local front,rear={}, {}
   for _,p in m:GetChildren() do
    if p.Name=="Lens" then table.insert(body.CFrame:PointToObjectSpace(p.Position).Z>0 and front or rear,p) end
   end
   if #front==0 then continue end
   local seed=math.floor(math.abs(body.Position.X)*3+math.abs(body.Position.Z)*5)
   local nose=body.CFrame*Vector3.new(0,.49,body.Size.Z/2+.3)
   local car=cars[m] or {seed=seed,mood=MOODS[seed%#MOODS+1]}
   car.front,car.rear,car.frame=front,rear,CFrame.lookAt(nose,nose+body.CFrame.ZVector)
   seen[m]=car
  end
  local vans={}
  for p in lenses do
   local m=p:FindFirstAncestorOfClass("Model")
   if not m or p.Transparency>.5 or p.LocalTransparencyModifier>.5 or (p.Position-env.eye).Magnitude>150 then continue end
   vans[m]=vans[m] or {}
   table.insert(vans[m],p)
  end
  for m,front in vans do
   local middle=Vector3.zero
   for _,p in front do middle+=p.Position/#front end
   local out=(middle-m:GetBoundingBox().Position)*FLAT
   out=out.Magnitude>1 and out.Unit or front[1].CFrame.LookVector
   local car=cars[m] or {seed=0,mood="Van"}
   car.front,car.rear,car.frame=front,{},CFrame.lookAt(middle+out*.3,middle+out*1.3)
   seen[m]=car
  end
  for m,car in cars do if not seen[m] then dark(car) end end
  cars=seen
  answer()
 end
 task.spawn(function()
  local field=env.town:WaitForChild("Field",60)
  if not field then return end
  local function watch(p) if p.Name=="Headlight" and p:IsA("BasePart") then lenses[p]=true end end
  field.DescendantAdded:Connect(watch)
  field.DescendantRemoving:Connect(function(p) lenses[p]=nil end)
  for _,p in field:GetDescendants() do watch(p) end
 end)
 task.spawn(function()
  local remote=env.night:WaitForChild("TownEvent",60)
  if not remote then return end
  remote.OnClientEvent:Connect(function(kind,pos)
   if kind~="Alarm" or typeof(pos)~="Vector3" or not env.live then return end
   table.insert(rings,{pos=pos,stop=os.clock()+Cars.Length})
   answer()
  end)
 end)

 -- One lamp per car, and a faint shaft of light in the mist from each headlight.
 local function shine(car,level,color,single)
  if not car.rig then
   car.rig=env.point("Headlights",car.frame)
   local spot=Instance.new("SpotLight")
   spot.Name="Beam"
   spot.Face=Enum.NormalId.Front
   spot.Range=38
   spot.Angle=64
   spot.Shadows=false
   spot.Parent=car.rig
   for i,p in car.front do
    if i>2 or env.low then break end
    local from,to=Instance.new("Attachment"),Instance.new("Attachment")
    from.Parent=car.rig
    from.WorldPosition=p.Position
    to.Parent=car.rig
    to.WorldPosition=p.Position+car.frame.LookVector*17-Vector3.new(0,1.1,0)
    local shaft=Instance.new("Beam")
    shaft.Name="Shaft"
    shaft.Attachment0,shaft.Attachment1=from,to
    shaft.FaceCamera=true
    shaft.Width0,shaft.Width1=.8,6.5
    shaft.LightInfluence=0
    shaft.LightEmission=.6
    shaft.Segments=1
    shaft.Parent=car.rig
   end
  end
  car.rig.CFrame=car.frame
  car.rig.Beam.Brightness=2.1*level
  car.rig.Beam.Color=color
  local i=0
  for _,o in car.rig:GetChildren() do
   if not o:IsA("Beam") then continue end
   i+=1
   o.Color=ColorSequence.new(color)
   o.Transparency=NumberSequence.new(1-.16*level*(single and i>1 and 0 or 1),1)
  end
 end
 -- How bright the front and the rear are now, and their colours.
 local function light(car,now,alarm)
  local gentle=env.gentle
  if alarm then
   local x=.5+.5*math.sin(now*math.pi*2*(gentle and .35 or 1.1))
   x=gentle and .25+.35*x or x*x*(3-2*x)
   return x,x,WARM,RED
  end
  local mood=car.mood
  if mood=="Van" then return .85,0,WARM,RED end
  if mood=="Hazard" then
   local x=.5+.5*math.sin((now+car.seed)*math.pi*2*(gentle and .25 or .7))
   x=gentle and .2+.2*x or .65*x*x*(3-2*x)
   return x,x,AMBER,AMBER
  end
  if mood=="Dead" then return 0,0,WARM,RED end
  local drop=math.max(0,math.noise(now*(gentle and .2 or .8),car.seed))
  return (mood=="Single" and .42 or .5)*(1-drop*(gentle and .3 or 1.1)),0,WARM,RED
 end
 local nextSurvey=0
 function act.update()
  local now=os.clock()
  if now>=nextSurvey then
   nextSurvey=now+1.5
   survey()
  end
  local bright,lit,ringing={}, 0,0
  for m,car in cars do
   local alarm=alarms[m] and now<alarms[m]
   if alarms[m] and not alarm then alarms[m]=nil end
   if alarm then ringing+=1 end
   local front,rear,a,b=light(car,now,alarm)
   front,rear=math.clamp(front,0,1),math.clamp(rear,0,1)
   local single=car.mood=="Single" and not alarm
   for i,p in car.front do paint(p,single and i>1 and 0 or front,a) end
   for _,p in car.rear do paint(p,rear,b) end
   local steady=alarm or car.mood~="Dead"
   if steady then lit+=1 end
   local d=(car.frame.Position-env.eye).Magnitude
   if steady and d<95 then table.insert(bright,{car=car,level=front,color=a,single=single,d=alarm and d-60 or d}) end
   car.near=false
  end
  table.sort(bright,function(x,y) return x.d<y.d end)
  local count=math.min(#bright,env.low and 1 or 2)
  for i=1,count do
   local x=bright[i]
   x.car.near=true
   shine(x.car,x.level,x.color,x.single)
  end
  for _,car in cars do
   if not car.near and car.rig then
    car.rig:Destroy()
    car.rig=nil
   end
  end
  act.stats.Cars,act.stats.Beams,act.stats.Alarm=lit,count,ringing
 end
 function act.rest()
  for _,car in cars do dark(car) end
  table.clear(cars)
  table.clear(rings)
  table.clear(alarms)
  table.clear(built)
  nextSurvey=0
  act.stats.Cars,act.stats.Beams,act.stats.Alarm=0,0,0
 end
 return act
end
return Cars
