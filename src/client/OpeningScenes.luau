-- The five ways a night can begin. Intro.client picks one by the Night attribute Opening and runs it.
-- A scene is function(show): it sets the stage, books its beats with show.at(seconds, action) and returns
-- update(t, dt), which aims the camera with show.view. Every scene is written for LENGTH seconds.
-- Positions are studs from the parked Last Bus: +X is its front, -Z the side with the door and the town, Y the ground.
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local unit,ease,span=Stagecraft.unit,Stagecraft.ease,Stagecraft.span
local V,C,Angles,rad=Vector3.new,CFrame.new,CFrame.Angles,math.rad
local rgb=Color3.fromRGB
local WARM,COLD,RED,AMBER=rgb(255,204,132),rgb(150,190,226),rgb(255,54,30),rgb(255,176,72)
local LENGTH=5.5
local Scenes={LENGTH=LENGTH}

-- What the card at the bottom says while the scene plays.
Scenes.goals={
 Crash="The driver is gone. Relight the town and catch the last bus out.",
 Blackout="The grid is dead. Relight three districts before the last bus leaves.",
 Passenger="Don't stand still. Relight the town and catch the last bus out.",
 Broadcast="Nobody is coming. Relight the town and catch the last bus out.",
 Watching="You are not alone. Relight the town and catch the last bus out.",
}

local function facing(from,to) return CFrame.lookAt(from,V(to.X,from.Y,to.Z)) end

-- Crash ------------------------------------------------------------------------------------------------------
-- You wake in the aisle of the bus. It goes through a road closure and slides to a stop. The lights fail for a
-- moment, and when they come back the driver's seat is empty.
function Scenes.Crash(show)
 local stage=show.stage
 local LANE,START,HIT,STOP=-17,-119,-43,-12
 local IMPACT,SLIDE=1.65,1.55
 local EYE=V(9,7.7,-.6) -- standing height: over the dashboard, so the closure stays in sight
 local wreckArt,blockArt=show.template("Wreck"),show.template("Roadblock")
 stage:hide(show.bus)

 -- Read the road once and smooth it, so the bus rides over the joints between slabs.
 local heights={}
 for i=0,62 do heights[i]=show.ground(-150+i*3,LANE).Y end
 local function road(x)
  local at=math.clamp((x+150)/3,1,60)
  local i=math.floor(at)
  local function soft(j) return (heights[j-1]+heights[j]+heights[j+1])/3 end
  return soft(i)+(soft(i+1)-soft(i))*(at-i)
 end
 local base=show.origin.Position.Y
 local function ride(t)
  local u=unit((t-IMPACT)/SLIDE)
  local x=if t<IMPACT then START+(HIT-START)*t/IMPACT else HIT+(STOP-HIT)*(1-(1-u)^2)
  local front,rear=road(x+13),road(x-13)
  local rumble=math.sin(t*31)*.035*(1-u)
  return show.origin*C(x,(front+rear)/2-base+rumble,LANE-2.5*ease(u))
   *Angles(0,rad(17)*ease(u),0)*Angles(0,0,math.atan2(front-rear,26))
 end

 local wreck=stage:prop(wreckArt,ride(0))
 local driver,damage=wreck.model:FindFirstChild("Driver"),wreck.model:FindFirstChild("Damage")
 if damage then damage.Parent=nil end
 local cabin,beams={}, {}
 for _,o in wreck.model:GetDescendants() do
  if o:IsA("SpotLight") then table.insert(beams,o)
  elseif o:IsA("PointLight") then cabin[o]=o.Brightness end
 end
 local function cabinLight(level)
  for bulb,full in cabin do
   bulb.Brightness=full*level
   if bulb.Parent.Name=="Tube" then
    bulb.Parent.Material=level>.2 and Enum.Material.Neon or Enum.Material.SmoothPlastic
   end
  end
 end

 local blockAt=show.origin*C(-21,road(-21)-base,LANE)
 local wings={}
 for _,name in {"Left","Right"} do
  local wing=blockArt:FindFirstChild(name)
  if wing then
   wings[name]=stage:prop(wing,blockAt*blockArt:GetPivot():ToObjectSpace(wing:GetPivot()))
  end
 end

 local engine=stage:sound("Engine",wreck.model.PrimaryPart,.9,.92,90)
 local revs=engine and engine.PlaybackSpeed
 show.at(1.15,function()
  stage:sound("Horn",wreck.model.PrimaryPart,.42,1.06,120)
  show.note("The bus horn blares")
 end)
 show.at(1.42,function() stage:sound("AirBrake",nil,.95,1.5) end)
 show.at(IMPACT,function()
  local at=wreck.frame
  if damage then damage.Parent=wreck.model end
  local floor=road(-20)
  if wings.Left then stage:throw(wings.Left,at:VectorToWorldSpace(V(47,19,-21)),V(-3.4,2.1,-5.2),floor+1.1) end
  if wings.Right then stage:throw(wings.Right,at:VectorToWorldSpace(V(43,23,18)),V(2.7,-1.8,-6.1),floor+1.1) end
  local nose,screen=at*V(21.5,3.6,0),at*V(21,7.5,-2.6)
  stage:shatter(show.template("WoodBurst"),CFrame.lookAt(nose,nose+at.RightVector),{speed=52,floor=floor})
  -- The glass keeps most of the bus's own speed, so from the aisle it sprays inward.
  stage:shatter(show.template("GlassBurst"),CFrame.lookAt(screen,screen+at.RightVector),{speed=27,floor=floor})
  stage:sound("Boom",nil,1.25,.82)
  stage:sound("DoorShut",nil,1,.62)
  stage:sound("GlassTap",nil,.9,.78)
  stage:sound("ValleySnap",nil,.8,.8)
  stage:sound("AirBrake",nil,.8,1.86)
  stage:sound("DoorCreak",nil,.8,2.3)
  show.jolt(1)
  show.flash(.3)
  show.note("Wood and glass shatter. Tyres screech")
  if beams[1] then beams[1].Enabled=false end
 end)
 show.at(IMPACT+SLIDE,function()
  stage:sound("DoorShut",nil,.7,.8)
  stage:hush(engine,.5)
  show.jolt(.4)
 end)
 show.at(3.62,function()
  if driver then driver.Parent=nil end
  stage:sound("DoorCreak",nil,.9,.9)
 end)
 show.at(3.42,function() stage:sound("Buzz",nil,.7,.8) end)
 show.at(4.05,function()
  local out=wreck.frame*V(44,5,10)
  stage:sound("ValleyScream",out,1.15,1,170)
  show.score.distress(out,true)
  show.note("A scream outside")
 end)
 local caller
 show.at(4.4,function()
  caller=stage:nightCaller()
  caller:feet(show.stand(wreck.frame*V(29,0,12)))
  caller:show("Glimpse",true)
 end)
 show.at(5.05,function() for _,b in beams do b.Enabled=false end end)

 return function(t)
  wreck.move(ride(t))
  if engine and engine.Parent then engine.PlaybackSpeed=revs*(1-.45*span(t,IMPACT,IMPACT+SLIDE)) end
  -- Lights fail as the bus settles and come back weaker.
  local power=if t<3.35 then 1 else math.max(1-span(t,3.35,3.5),.62*span(t,3.78,3.98))
  cabinLight(power)
  if caller then
   local step=unit((t-4.4)/.75)
   local from,to=wreck.frame*V(29,0,12),wreck.frame*V(27,0,-15)
   local at=show.stand(from:Lerp(to,step))
   caller:feet(facing(at.Position,at.Position+(to-from)))
   if step>=1 then
    caller:vanish()
    caller=nil
   end
  end
  -- Heavy eyes: they part, sink, then open wide.
  show.lids(math.max(.34*span(t,.1,.34)*(1-span(t,.36,.52)),span(t,.52,.92)))
  local ahead=V(34,2.4+3.5*span(t,.2,.95),-1.2)
  local seat=V(16.2,5.5,2.9)
  local aim=ahead:Lerp(seat,span(t,3.3,3.8)):Lerp(V(34,5.2,-1),span(t,4.1,4.45))
  local lurch=span(t,IMPACT,IMPACT+.16)*(1-span(t,IMPACT+.3,IMPACT+1))
  show.view(wreck.frame*(EYE+V(1.5*lurch,-.5*lurch,0)),wreck.frame*aim,72-12*span(t,3.35,3.9)+10*span(t,4.1,4.4),
   math.sin(t*2.1)*.03*(1-span(t,.4,1.2))+.06*lurch,wreck.frame.UpVector)
  show.dark(span(t,5.08,5.4))
 end
end

-- Blackout ---------------------------------------------------------------------------------------------------
-- The town is lit and quiet. Then it goes out, street by street, toward you. Someone stands under the last lamp.
function Scenes.Blackout(show)
 local stage=show.stage
 local eye=show.ground(16,-42)+V(0,6.5,0)
 local aim=show.ground(0,-92)+V(0,8,0)
 local look=(aim-eye).Unit
 local lights={}
 local function collect(folder,name,color,range,brightness)
  if not folder then return end
  for _,p in folder:GetChildren() do
   if not p:IsA("BasePart") or (name and p.Name~=name) then continue end
   local d=p.Position-eye
   if d.Magnitude<118 and d.Unit:Dot(look)>.45 then
    table.insert(lights,{source=p,far=d.Magnitude,color=color,range=range,brightness=brightness})
   end
  end
 end
 collect(show.town:FindFirstChild("Grid"),"Street lamp",WARM,34,2.2)
 collect(show.town:FindFirstChild("Windows"),nil,AMBER,13,1.1)
 table.sort(lights,function(a,b) return a.far>b.far end)

 -- The last lamp to go is the one on the lane.
 local post=show.origin*V(20,15.4,-67)
 local last
 for _,l in lights do
  if l.source.Name=="Street lamp" and (l.source.Position-post).Magnitude<9 then last=l end
 end
 local under=if last then last.source.Position-V(2.5,0,-1.5) else show.origin*V(17.5,0,-65)
 local rest={}
 local most=show.simple and 8 or 18
 for i,l in lights do
  -- Keep the nearest ones when there are too many.
  if l==last or #lights-i<most then
   l.lamp=stage:overlay(l.source,l.color,l.range,l.brightness)
   if l~=last then table.insert(rest,l) end
  end
 end
 local lastLamp=last and last.lamp
 local fill=stage:light(eye+look*24+V(0,9,0),COLD,46,.55)
 stage:sound("Hum",show.ground(4,-52)+V(0,6,0),.9,1,120)
 stage:sound("Wind",nil,.35,.9)

 -- Slow at first, then faster and faster.
 for i,l in rest do
  local u=(i-1)/math.max(1,#rest-1)
  show.at(1.05+1.55*(1-(1-u)^1.7),function()
   stage:kill(l.lamp,.22)
   if i%2==1 or l.source.Name=="Street lamp" then
    stage:sound("Breaker",l.lamp.position,.9,.72+.5*u,230)
    stage:sound("Lamp",l.lamp.position,.7,.9+.2*u,200)
   end
  end)
 end
 show.at(1.1,function() show.note("Breakers trip, one after another") end)
 local caller
 show.at(2.55,function()
  caller=stage:nightCaller()
  local at=show.stand(under)
  caller:feet(facing(at.Position,eye))
  caller:show("Watch")
  stage:sound("Exhale",nil,.5,.62)
 end)
 show.at(3.7,function()
  if lastLamp then stage:kill(lastLamp,.3) end
  stage:sound("Boom",nil,.8,.72)
  stage:sound("Lamp",under,1,.8,160)
  show.note("The last lamp dies")
 end)
 show.at(4,function() if caller then caller:vanish() end end)
 -- The box across the road spits: that is where the night starts.
 local cabinets=show.town:FindFirstChild("Cabinets")
 local feeder=cabinets and cabinets:FindFirstChild(show.night:GetAttribute("FirstFuse") or "")
 local box=feeder and feeder.Position or show.ground(1.4,-62)+V(0,4,0)
 local glow
 show.at(4.3,function()
  stage:sparks(box+V(0,1,2),38)
  stage:sound("ValleyArc",box,1.1,1,120)
  glow=stage:light(box+V(0,1,4),AMBER,18,0)
  show.note("Sparks crack from a fuse box")
 end)
 return function(t)
  fill.Brightness=.55-.33*span(t,1.2,3)
  if glow then glow.Brightness=3*(span(t,4.3,4.36)-.7*span(t,4.4,5)) end
  local lampAim=under-V(0,under.Y-eye.Y+2.5,0)
  local target=aim:Lerp(lampAim,span(t,2.2,3.1)*.8):Lerp(box,span(t,4,4.45)*.85)
  show.view(eye+look*(3.5*ease(t/LENGTH)),target,64-17*span(t,2.4,3.5)+9*span(t,4,4.5))
  show.dark(math.max(1-span(t,0,.7),span(t,5.1,5.42)))
 end
end

-- Passenger --------------------------------------------------------------------------------------------------
-- Another passenger waves you over from behind the bus. Something in the trees was waiting for them to turn round.
function Scenes.Passenger(show)
 local stage=show.stage
 local SEIZE,HAUL=2.05,2.42
 -- The way into the woods bends through the gap between two boulders.
 local function trail(z) return show.ground(-27+3.8*span(z,-2,13),z) end
 local stand,trees=trail(-2),trail(20)
 local passenger=stage:figure(show.template("Passenger"))
 local key=stage:light(show.ground(-23,-12)+V(0,8.5,0),WARM,30,2)
 stage:light(show.ground(-31,14)+V(0,9,0),COLD,34,1.5)
 stage:sound("Wind",nil,.45,.84)
 show.at(.35,function() show.say("“Over here! It's not locked, I think we can—”",1.45) end)
 show.at(1.2,function()
  stage:sound("ValleySnap",trees+V(0,3,0),1.2,.9,120)
  stage:sound("Rustle",trees+V(0,3,0),1.2,.7,120)
  show.note("Branches snap in the trees")
 end)
 local caller
 show.at(1.62,function()
  caller=stage:nightCaller()
  caller:feet(facing(trees,stand))
  caller:show("Hunt")
 end)
 show.at(SEIZE,function()
  caller:act("Grab",stand+V(0,3.4,0))
  stage:sound("Boom",nil,1,.8)
  stage:sound("ValleyScream",stand+V(0,4,0),1.1,1.12,150)
  show.jolt(.45)
  show.note("They scream")
 end)
 local pack
 show.at(HAUL,function()
  caller:act("Drag",trees)
  show.score.drag(stand,2.2)
  pack=passenger.drop({"Rucksack","Flap","Buckle"})
  if pack then
   stage:throw(pack,show.origin:VectorToWorldSpace(V(5,9,-7)),V(-2.4,1.2,1.7),stand.Y+.8)
  end
 end)
 show.at(3.5,function() stage:sound("ValleyChoke",trees+V(0,3,4),.9,.9,130) end)
 show.at(4.25,function()
  caller:vanish()
  caller=nil
  passenger.show(false)
  stage:sound("Rustle",trees+V(0,4,8),1.3,.55,140)
  show.note("Something is dragged into the woods")
 end)
 return function(t)
  -- How far the pair has been hauled toward the trees: a heavy first tug, then fast.
  local pulled=30*unit((t-HAUL)/1.85)^1.7
  local spot=trail(-2+pulled)
  if t<HAUL then
   local wave=span(t,.15,.45)*(1-span(t,1.15,1.4))
   local turn=span(t,1.3,1.68)
   local lifted=span(t,SEIZE,HAUL)
   -- Faces the camera, looks round at the noise, and is spun about when he grabs them.
   passenger.pose(show.origin.Rotation*Angles(0,rad(12)+turn*rad(168)+lifted*rad(180),0)+stand+V(0,lifted*1.1,0),{
    RightArm=wave*(2.5+.45*math.sin(t*13))+lifted*1.5,
    LeftArm=.12+.1*math.sin(t*3)+lifted*1.9,
    RightLeg=lifted*.7*math.sin(t*22),
    LeftLeg=-lifted*.7*math.sin(t*22),
   },-.12*lifted)
  elseif t<4.25 then
   -- Face down with the feet toward the trees, clawing at the ground.
   local down=span(t,HAUL,HAUL+.24)
   passenger.pose(show.origin.Rotation*Angles(-math.pi/2*down*.96,math.sin(t*9)*.09*down,0)+spot+V(0,.62*down,-1.6*down),{
    RightArm=2.7+.5*math.sin(t*15),LeftArm=2.7+.5*math.sin(t*15+2.4),
    RightLeg=.1*math.sin(t*11),LeftLeg=-.1*math.sin(t*11),
   })
  end
  if caller then
   if t<HAUL then
    local rush=unit((t-1.62)/(SEIZE-1.62))
    local at=show.origin.Rotation+trail(20-18.8*rush)
    caller:feet(facing(at.Position,at.Position+show.origin:VectorToWorldSpace(V(0,0,-1))))
   else
    local at=trail(2.6+pulled)
    caller:feet(show.origin.Rotation+at)
   end
  end
  key.Brightness=2-1.2*span(t,3,4.2)
  local closer=span(t,2.4,4.6)
  local eye=(show.origin*V(-31,0,-21)):Lerp(show.origin*V(-28,0,-14),closer)
  eye=V(eye.X,stand.Y+5.2-1.7*closer,eye.Z)
  local body=stand+V(0,3.6,0)
  local target=body:Lerp(spot+V(0,2,0),span(t,HAUL,3.2))
  if pack then target=target:Lerp(pack.frame.Position,span(t,4.3,4.75)) end
  show.view(eye,target,52-10*span(t,1.2,2)+8*span(t,2.4,3))
  show.dark(math.max(1-span(t,0,.45),span(t,5.12,5.45)))
 end
end

-- Broadcast --------------------------------------------------------------------------------------------------
-- The old civil defence horn turns over and starts to read. The last people outside run for a door, and it shuts.
function Scenes.Broadcast(show)
 local stage=show.stage
 local CUT=2.35
 local foot=show.ground(-17,-40)
 local siren=stage:prop(show.template("Siren"),show.origin.Rotation+foot)
 -- The head of the horn turns on its pole.
 local head,rest={}, {}
 for _,p in siren.model:GetDescendants() do
  if p:IsA("BasePart") and siren.frame:PointToObjectSpace(p.Position).Y>10.1 and p.Name~="Pole" then
   table.insert(head,p)
   table.insert(rest,siren.frame:ToObjectSpace(p.CFrame))
  end
 end
 local lampPoint=siren.model:FindFirstChild("Beacon") or siren.model.PrimaryPart
 local beam=Instance.new("SpotLight")
 beam.Face=Enum.NormalId.Front
 beam.Angle=74
 beam.Range=60
 beam.Color=RED
 local turret=stage:point(foot+V(0,12.8,0))
 beam.Parent=turret
 local pool=Instance.new("PointLight")
 pool.Color=RED
 pool.Range=24
 pool.Parent=lampPoint
 stage:light(foot+V(3,4,8),COLD,26,1.3)

 -- The house across the verge: its door stands open and its windows are lit.
 local town=show.town
 local door=show.nearest(town:FindFirstChild("Doors"),show.origin*V(-9,5.7,-75),9)
 local doorAt=door and door:GetPivot().Position or show.ground(-9,-74)+V(0,4.3,0)
 if door then stage:hide(door) end
 local hall=stage:light(V(doorAt.X,doorAt.Y+1,doorAt.Z)+show.origin:VectorToWorldSpace(V(0,0,1.5)),AMBER,22,2.4)
 local panes={}
 for _,at in {V(-20,6.8,-75),V(2,6.8,-75)} do
  local pane=show.nearest(town:FindFirstChild("Windows"),show.origin*at,6)
  if pane and pane:IsA("BasePart") then table.insert(panes,stage:overlay(pane,AMBER,15,1.4)) end
 end

 local runners={}
 for i=1,show.simple and 2 or 3 do
  local f=stage:figure(show.template("Passenger"))
  f.show(false)
  runners[i]={figure=f,side=(i-2)*4,start=-49+i*2.6,pace=15+i*.6}
 end

 local voice=stage:sound("RadioStatic",foot+V(0,11,0),1.7,.82,210)
 local wail=stage:sound("Siren",foot+V(0,11.5,0),.75,.35,320)
 show.note("A siren winds up")
 show.at(.4,function() show.say("THIS IS NOT A TEST.",.95) end)
 show.at(1.4,function() show.say("GET INDOORS. LOCK YOUR DOORS.",1.75) end)
 show.at(3.2,function()
  stage:sound("RadioStatic",nil,1.2,.9)
  show.say("IF YOU HEAR A VOICE YOU KNOW, DO NOT ANS—",1.35)
 end)
 show.at(CUT,function()
  for _,r in runners do r.figure.show(true) end
  stage:sound("Step2",show.ground(-9,-58),1,1.6,90)
 end)
 show.at(4.15,function()
  if door then stage:unhide(door) end
  stage:sound("DoorShut",doorAt,1.4,.86,120)
  hall.Brightness=0
  show.note("A door slams and locks")
 end)
 for i,pane in panes do show.at(4.3+i*.16,function() stage:kill(pane,.12) end) end
 show.at(4.55,function()
  stage:sound("Breaker",nil,.8,.7)
  if voice then stage:hush(voice,.05) end
  show.say("",0)
 end)
 local watcher
 show.at(4.45,function()
  watcher=stage:nightCaller()
  local at=show.stand(show.origin*V(-15.5,0,-56))
  watcher:feet(facing(at.Position,show.origin*V(0,0,-38)))
  watcher:show("Glimpse")
 end)

 local frames={}
 return function(t)
  local spin=if show.gentle then t*.5 else 1.9*t+.35*t*t
  for i,offset in rest do frames[i]=siren.frame*Angles(0,spin,0)*offset end
  workspace:BulkMoveTo(head,frames,Enum.BulkMoveMode.FireCFrameChanged)
  if wail and wail.Parent then
   wail.PlaybackSpeed=.35+.63*span(t,0,1.5)-.5*span(t,4.5,5.5)
  end
  -- A lighthouse sweep. With reduced flicker the red stays on and only drifts.
  turret.CFrame=C(turret.Position)*Angles(0,show.gentle and .6 or -t*4.4,0)*Angles(rad(-16),0,0)
  beam.Brightness=5
  pool.Brightness=if show.gentle then 1.6 else 1.2+.9*math.sin(t*8.8)
  for _,r in runners do
   if t<CUT then continue end
   local z=r.start-(t-CUT+.35)*r.pace
   if z<-73.5 then
    r.figure.show(false)
    continue
   end
   local x=-9+r.side*(1-unit((-z-55)/14))
   local at=show.ground(x,z)
   r.figure.stride(show.origin.Rotation+at,(t-CUT)*r.pace,.95,.16)
  end
  if t<CUT then
   show.view(foot+show.origin:VectorToWorldSpace(V(5.5-1.3*ease(t/CUT),1.9,12.5)),foot+V(0,10.2,0),58-6*ease(t/CUT))
  else
   local push=ease((t-CUT)/(LENGTH-CUT))
   local eye=show.ground(1-2.5*push,-38-3*push)+V(0,5.6,0)
   show.view(eye,show.origin*V(-10,0,-74)+V(0,doorAt.Y-show.origin.Position.Y,0),50-6*push)
  end
  show.dark(math.max(1-span(t,0,.4),span(t,5.1,5.42)))
 end
end

-- Watching ---------------------------------------------------------------------------------------------------
-- The others walk up to the bus with their bags. From behind it, you see what they don't.
function Scenes.Watching(show)
 local stage=show.stage
 local hidden,corner=show.origin*V(-16,0,9.5),show.origin*V(-24.6,0,8)
 stage:light(show.ground(17,-10)+V(0,8.5,0),WARM,34,2.3)
 local rim=stage:light(show.ground(-29,1)+V(0,8,0),COLD,26,1.7)
 stage:sound("Wind",nil,.4,.8)
 local engine=stage:sound("Engine",show.ground(10,0)+V(0,3,0),.5,.62,90)
 local people={}
 for i=1,show.simple and 2 or 4 do
  people[i]={figure=stage:figure(show.template("Passenger")),start=-24-i*5.2,x=20-(i%2)*3.1,pace=4.3+i*.14}
 end
 for i=0,3 do
  show.at(.5+i*.55,function() stage:sound("Step",show.ground(17,-14),.8,1.1+i*.06,80) end)
 end
 show.at(.5,function() show.say("“Is this the last one?”   “It has to be.”",1.7) end)
 local caller
 show.at(1.25,function()
  caller=stage:nightCaller()
  caller:feet(show.stand(hidden))
  caller:show("Watch")
 end)
 show.at(2,function()
  stage:sound("Rasp",corner+V(0,5,0),.8,.72,90)
  show.note("Slow breathing, very close")
 end)
 show.at(3.5,function() stage:sound("Exhale",nil,.9,.6) end)
 show.at(4.45,function()
  caller:vanish()
  caller=nil
  stage:sound("Boom",nil,.55,.66)
  if engine then stage:hush(engine,.3) end
  show.note("The engine dies")
 end)
 return function(t)
  for _,p in people do
   -- They file up to the door and wait there.
   local line=-9.4-(p.x>18 and 1.6 or 0)
   local z=math.min(line,p.start+t*p.pace)
   local walking=z<line
   local at=show.ground(p.x,z)
   local frame=show.origin.Rotation*Angles(0,math.pi,0)+at
   if walking then p.figure.stride(frame,t*p.pace,.52,.04) else p.figure.pose(frame,{RightArm=.08*math.sin(t*2+p.x)}) end
  end
  if caller then
   local out=span(t,1.5,3)
   local at=show.stand(hidden:Lerp(corner,out))
   -- First he watches them. Then he notices you.
   local them,you=show.origin*V(17,0,-12),show.eye or corner+V(0,0,-20)
   caller:feet(facing(at.Position,them:Lerp(you,span(t,3.25,3.9))))
  end
  -- Everything dims for a breath, and the corner is empty.
  rim.Brightness=1.7*(1-span(t,4.2,4.45)*(1-span(t,4.6,4.8)))
  local push=ease(t/LENGTH)
  local eye=show.ground(-37+3*push,-20+3.5*push)+V(0,5.2,0)
  local aim=(show.origin*V(5,3.6,-9)):Lerp(corner+V(0,4.6,0),span(t,1.4,3.1)*.86)
  show.view(eye,aim,54-8*span(t,1.6,3.6))
  show.dark(math.max(1-span(t,0,.5),show.gentle and 0 or .6*span(t,4.25,4.45)*(1-span(t,4.5,4.75)),span(t,5.1,5.42)))
 end
end

-- Night attribute Opening -> scene. An unknown name still opens on something, the same one for everybody.
local ORDER={"Crash","Blackout","Passenger","Broadcast","Watching"}
function Scenes.pick(name,round)
 if type(name)=="string" and table.find(ORDER,name) then return name end
 return ORDER[(tonumber(round) or 0)%#ORDER+1]
end
return Scenes
