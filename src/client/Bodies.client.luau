-- Pose locally after the Animator. Physics, prompts and travel stay on the
-- standing root, so every viewer can use the same unmodified character.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local Config=require(Storage:WaitForChild("Config"))
local Score=require(Storage:WaitForChild("Score"))
local night=Storage:WaitForChild("Night")
local me=Players.LocalPlayer
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local flat=V(1,0,1)
local states={}
local sides={"Left","Right"}

local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end

local function release(p)
 local s=states[p]
 if not s then return end
 states[p]=nil
 s.add:Disconnect()
 s.remove:Disconnect()
 for _,joint in s.joints do
  if joint.Parent then joint.Transform=CFrame.identity end
 end
 for part,original in s.fade do
  if part.Parent then part.LocalTransparencyModifier=original end
 end
 for _,obj in s.effects do obj:Destroy() end
 if s.sound then s.sound:Destroy() end
end

local function bind(p,char,root,hum)
 local s={char=char,root=root,hum=hum,joints={},effects={},fade={},phase=0,moving=0}
 local function register(obj)
  if obj:IsA("Motor6D") or obj:IsA("AnimationConstraint") then
   s.joints[obj.Name]=obj
  elseif p~=me and (obj:IsA("BasePart") or obj:IsA("Decal")) then
   s.fade[obj]=obj.LocalTransparencyModifier
  end
 end
 s.add=char.DescendantAdded:Connect(register)
 s.remove=char.DescendantRemoving:Connect(function(obj)
  if s.joints[obj.Name]==obj then s.joints[obj.Name]=nil end
  s.fade[obj]=nil
 end)
 for _,obj in char:GetDescendants() do register(obj) end
 states[p]=s
 return s
end

local function anchor(s,part,name,pos)
 local a=Instance.new("Attachment")
 a.Name=name
 a.Position=pos
 a.Parent=part
 table.insert(s.effects,a)
 return a
end

local function smoke(a,size)
 local mist=Instance.new("ParticleEmitter")
 mist.Name="Drag mist"
 mist.Texture="rbxasset://textures/particles/smoke_main.dds"
 mist.Color=ColorSequence.new(Color3.fromRGB(88,111,123),Color3.fromRGB(30,40,51))
 mist.LightInfluence=.35
 mist.Rotation=NumberRange.new(-180,180)
 mist.RotSpeed=NumberRange.new(-55,55)
 mist.Size=NumberSequence.new(size*.47,size)
 mist.Transparency=NumberSequence.new({
  NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.24,.41),NumberSequenceKeypoint.new(1,1)})
 mist.Lifetime=NumberRange.new(.58,1.15)
 mist.Speed=NumberRange.new(.5,2.3)
 mist.SpreadAngle=Vector2.new(78,78)
 mist.Rate=5
 mist.Parent=a
 return mist
end

local function tendrils(s)
 for i,side in sides do
  local foot=s.char:FindFirstChild(side.."Foot") or s.char:FindFirstChild(side.." Leg")
  if not foot then continue end
  local sign=i*2-3
  local ankle=anchor(s,foot,"Mist grip",V(0,foot.Name==side.."Foot" and .16 or -.75,0))
  smoke(ankle,2.6)
  for j=-1,1,2 do
   local endPoint=anchor(s,s.root,"Mist pull",V(sign*(.9+.5*j),-2.54,5.3+.53*j))
   local strand=Instance.new("Beam")
   strand.Name="Tendril"
   strand.Attachment0=ankle
   strand.Attachment1=endPoint
   strand.FaceCamera=true
   strand.CurveSize0=sign*j*1.16
   strand.CurveSize1=-sign*j*.82
   strand.Width0=.27
   strand.Width1=.94
   strand.Color=ColorSequence.new(Color3.fromRGB(120,149,160),Color3.fromRGB(52,67,82))
   strand.Transparency=NumberSequence.new(.31,1)
   strand.Parent=ankle
  end
 end
end

local function finish(s,p,age,height)
 local remain=Config.Taken.Duration-age
 if age>=Config.Taken.Hold and not s.drag then
  s.drag=true
  if remain>.1 and type(Score.drag)=="function" then
   s.sound=Score.drag(s.root.Position,remain)
  end
  local start,from=p:GetAttribute("TakenStart"),p:GetAttribute("TakenFrom")
  if night:GetAttribute("Mode")=="Hunter" or start==from then tendrils(s) end
 end
 if s.sound and s.sound.Parent then s.sound.WorldPosition=s.root.Position-V(0,height-.5,0) end
 if remain>1.22 then return end
 if not s.cloud then
  s.cloud=smoke(anchor(s,s.root,"Shroud",V(0,.6-height,0)),7.5)
  s.cloud.Rate=me:GetAttribute("LowQuality") and 12 or 29
  s.cloud:Emit(6)
 end
 -- Nightfall owns the cutaway and first-person visibility of our own rig.
 local fade=ease(1-remain)
 for part,original in s.fade do part.LocalTransparencyModifier=original+(1-original)*fade end
end

local function pose(s,p,t,dt,taken,age)
 local root,hum=s.root,s.hum
 local joints=s.joints
 local waist=joints.Root or joints.RootJoint
 if not waist then return end
 local legacy=joints.RootJoint~=nil
 local carried=p:GetAttribute("CarriedBy")~=nil
 local height=carried and .5 or taken and 3 or hum.HipHeight+root.Size.Y*.5+(legacy and 2 or 0)
 local fall=s.alreadyDown and 1 or math.clamp(age/.54,0,1)
 local hit=fall^2
 local bounce=math.max(0,1-math.abs(age-.63)/.09)
 local dir=hum.MoveDirection*flat
 local velocity=root.AssemblyLinearVelocity*flat
 if dir.Magnitude<.1 and velocity.Magnitude>.48 then dir=velocity end
 local moving=not taken and not carried and fall==1 and dir.Magnitude>.1
 s.moving+=((moving and 1 or 0)-s.moving)*(1-math.exp(-dt*10))
 local yaw=0
 if taken then
  local a,b=p:GetAttribute("TakenFrom"),p:GetAttribute("TakenTo")
  if a and b then dir=(a-b)*flat end
 elseif not moving then dir=Vector3.zero end
 if dir.Magnitude>.1 then
  local aim=root.CFrame:VectorToObjectSpace(dir)
  yaw=math.atan2(-aim.X,-aim.Z)
 end
 -- Avoid flipping the prone body across the root on a reversal. Interpolate
 -- the world heading so AutoRotate doesn't add an extra turn of its own.
 local heading=root.CFrame.Rotation*A(0,yaw,0)
 s.heading=if taken or not s.heading then heading else s.heading:Lerp(heading,1-math.exp(-dt*16))
 if not s.impact and fall==1 then
  s.impact=true
  if age<1 and type(Score.collapse)=="function" then Score.collapse(root.Position) end
 end
 local cycle=s.phase
 if taken then
  finish(s,p,age,height)
  cycle=age*6.35+.46*sin(age*7)
 else
  local speed=math.clamp(velocity.Magnitude/Config.Crawl.Speed,.55,1.45)
  s.phase+=dt*4.9*s.moving*speed
  if moving and math.floor(cycle/pi)~=math.floor(s.phase/pi) and type(Score.crawl)=="function" then
   local elbow=s.char:FindFirstChild(sin(cycle)>0 and "LeftLowerArm" or "RightLowerArm")
   Score.crawl(elbow and elbow.Position or root.Position)
  end
 end
 local stride=taken and 0 or s.moving
 local curl=taken and 0 or 1-stride
 local tremor=sin(39*t)*cos(17*t)*.036*curl
 local sway=sin(cycle)
 local angle=ease(fall)
 local function turn(name,rotation)
  local j=joints[name]
  if j then j.Transform=CFrame.identity:Lerp(rotation,angle) end
 end
 -- Solve Part0*C0*Transform = Part1*C1 for the prone pelvis. The two
 -- attachment offsets vary with avatar scale and the selected body package.
 local c0,c1
 if waist:IsA("Motor6D") then c0,c1=waist.C0,waist.C1
 elseif waist.Attachment0 and waist.Attachment1 then c0,c1=waist.Attachment0.CFrame,waist.Attachment1.CFrame
 else return end
 local rest=c0*c1:Inverse()
 local lift=.64+.13*bounce+.045*cos(2*cycle)*stride+.03*sin(t*3)
 local hip=rest.Position:Lerp(V(0,lift-height,0),hit)
 local facing=root.CFrame.Rotation:ToObjectSpace(s.heading)
 local body=C(hip)*CFrame.identity:Lerp(facing,angle)*A(-pi*.5*angle,0,angle*(curl*.18+stride*sway*.09))
 waist.Transform=c0:Inverse()*body*c1
 turn("Waist",A(.08+.045*stride,.19*curl+tremor,.09*sway+tremor))
 turn("Neck",A(taken and .12 or .36+.21*stride,.52*curl+.15*sway,-.16*curl+tremor))
 for i,side in sides do
  local sign=i*2-3
  local reach=(1+sign*sway)*.5
  local stretch=taken and .34+.66*reach or stride*reach
  local pull=1-stretch
  local bend=math.max(0,sign*cos(cycle))*(1-curl)
  -- Sweep the upper arms apart, plant one wrist, flex the opposite
  -- elbow inward. Standard R15 hands are rigid from wrist to fingertip.
  local press=taken and .19 or .27*stretch
  local shoulder=A(2.91-.17*pull+.18*bend+tremor-press,0,sign*(.16+pull*.98))
  local leg=taken and A(.095+.07*sign*sway,0,sign*.1)
   or A(.1+.17*stretch,0,sign*(.08+.54*stretch+.22*curl))
  if legacy then
   for name,rotation in { [side.." Shoulder"]=shoulder,[side.." Hip"]=leg } do
    local link=joints[name]
    if link then turn(name,link.C0.Rotation:Inverse()*rotation*link.C0.Rotation) end
   end
  else
   turn(side.."Shoulder",shoulder)
   turn(side.."Elbow",A(.22+.27*pull-.4*press,0,-sign*(.12+1.56*pull)))
   local claw=taken and .35*(1-bend)+.07*reach or .1
   turn(side.."Wrist",A(-.21-claw,.16*sign,sign*.14))
   turn(side.."Hip",leg)
   turn(side.."Knee",A(taken and -.18+.08*sign*sway or -.24-.46*stretch,0,-sign*.24*stretch))
   turn(side.."Ankle",A(-.52,.16*sign,.12*sign))
  end
 end
end

local function step(p,now,dt)
 local status=p:GetAttribute("Status")
 local taken=status=="Taken"
 local char=p.Character
 local s=states[p]
 if (not taken and status~="Down") or not char or not char.Parent or p:GetAttribute("Role")=="Keeper" then
  if s then release(p) end
  return
 end
 if s and (s.char~=char or not s.root.Parent or not s.hum.Parent) then
  release(p)
  s=nil
 end
 local at=p:GetAttribute(taken and "TakenAt" or "DownAt")
 if not at then return end
 if not s then
  local root=char:FindFirstChild("HumanoidRootPart")
  local hum=char:FindFirstChildOfClass("Humanoid")
  if not root or not hum then return end
  s=bind(p,char,root,hum)
 end
 -- Going straight from a missed rescue into the mist must not replay the fall.
 if taken and s.down then s.alreadyDown=true end
 s.down=not taken
 pose(s,p,now,dt,taken,math.max(0,now-at))
end

Players.PlayerRemoving:Connect(release)
Run.PreSimulation:Connect(function(dt)
 local now=workspace:GetServerTimeNow()
 for _,p in Players:GetPlayers() do step(p,now,dt) end
end)
