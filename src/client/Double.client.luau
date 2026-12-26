-- Draws the double that Double.server shows this one player: a copy of a teammate (or of you) that is not them.
-- What gives it away: no footsteps, no torch, no breath in the cold, it isn't there on the map, the head sits a little
-- crooked, the arms hang too still, and its eyes close one at a time. Light it or walk up to it and it comes apart.
-- The copy is local, can't be touched or used, and carries no scripts, sounds, prompts or lights.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local Gui=game:GetService("GuiService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local remote=night:WaitForChild("Double",60)
if not remote then return end
local town=workspace:WaitForChild("Briar Glen")
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local flat=V(1,0,1)
local DELAY=.45 -- how late the copying one is
local ROAM=4 -- studs it may drift from its spot while copying
local folder=Instance.new("Folder")
folder.Name="Doubles"
folder.Parent=workspace
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.IgnoreWater=true
walls.RespectCanCollide=true
local function gentle() return me:GetAttribute("ReduceFlicker")==true or Gui.ReducedMotionEnabled end
local function ease(t)
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end

-- The body ----------------------------------------------------------------------------------------------------
-- Only what you can see of a person comes along, and the joints that hold it together.
local KEEP={"BasePart","Accoutrement","Humanoid","Model","DataModelMesh","SurfaceAppearance","Decal","BaseWrap","Clothing",
 "ShirtGraphic","BodyColors","CharacterMesh","Attachment","JointInstance","WeldConstraint","RigidConstraint",
 "AnimationConstraint","BallSocketConstraint","FaceControls"}
local function wanted(o)
 if o:IsA("BackpackItem") then return false end
 for _,class in KEEP do if o:IsA(class) then return true end end
 return false
end
local function strip(model)
 for _,o in model:GetDescendants() do
  if o.Parent and not wanted(o) then o:Destroy() end
 end
 local root,hum=model:FindFirstChild("HumanoidRootPart"),model:FindFirstChildOfClass("Humanoid")
 local torso=model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
 if not root or not hum or not torso or not model:FindFirstChild("Head") then
  model:Destroy()
  return nil
 end
 for _,o in model:GetDescendants() do
  if o:IsA("JointInstance") or o:IsA("WeldConstraint") then
   -- Never held to something outside the copy.
   if not o.Part0 or not o.Part1 or not o.Part0:IsDescendantOf(model) or not o.Part1:IsDescendantOf(model) then o:Destroy() end
  elseif o:IsA("BasePart") then
   o.Anchored=o==root
   o.Massless=true
   o.CanCollide=false
   o.CanTouch=false
   o.CanQuery=false
  end
 end
 hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 hum.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff
 hum.RequiresNeck=false
 hum.BreakJointsOnDeath=false
 hum.EvaluateStateMachine=false
 model.Name="Double"
 return model
end
local function copy(char)
 if not char or not char:FindFirstChild("HumanoidRootPart") or not char:FindFirstChild("Head") then return nil end
 local was=char.Archivable
 char.Archivable=true
 local ok,model=pcall(char.Clone,char)
 char.Archivable=was
 return ok and model and strip(model) or nil
end
-- Teammates across town may be streamed out by the time they are needed, so keep one copy of each body seen tonight.
local kept={}
local function forget(p)
 if not kept[p] then return end
 kept[p].model:Destroy()
 kept[p]=nil
end
local function remember()
 for _,p in Players:GetPlayers() do
  local char=p.Character
  if p==me or not char or p:GetAttribute("Status")~="Playing" or p:GetAttribute("Hiding") or (kept[p] and kept[p].char==char) then continue end
  local model=copy(char)
  if model then
   forget(p)
   kept[p]={char=char,model=model}
   return -- one a turn
  end
 end
end
-- Last resort: the figure from the opening, a dark shape under a familiar name.
local function shape()
 local art=Storage:FindFirstChild("OpeningArt")
 local source=art and art:FindFirstChild("Passenger")
 if not source or not source:IsA("Model") then return nil end
 local model=source:Clone()
 for _,o in model:GetDescendants() do
  if o:IsA("LuaSourceContainer") or o:IsA("Sound") or o:IsA("Light") or o:IsA("ProximityPrompt") then o:Destroy()
  elseif o:IsA("BasePart") then
   o.Anchored=true
   o.CanCollide=false
   o.CanTouch=false
   o.CanQuery=false
  end
 end
 model.Name="Double"
 return model
end
local function appearance(p)
 if not (workspace:GetAttribute("LastBusTest") and workspace:GetAttribute("DoubleNoClone")) then
  local model=copy(p.Character)
  if model then return model end
  if kept[p] then return kept[p].model:Clone() end
 end
 -- Their saved avatar. This can hang on the web, so it only gets a moment.
 local result,done,late=nil,false,false
 task.spawn(function()
  local ok,model=pcall(function() return Players:CreateHumanoidModelFromUserId(p.UserId) end)
  model=ok and model and strip(model) or nil
  if late then
   if model then model:Destroy() end
   return
  end
  result,done=model,true
 end)
 local limit=os.clock()+2.5
 while not done and os.clock()<limit do task.wait() end
 late=not done
 return result or shape()
end

-- Something to pose: its origin is at the feet, facing -Z.
local function bind(model)
 local b={model=model,joints={},solid={},limbs={}}
 for _,o in model:GetDescendants() do
  if o:IsA("Motor6D") or o:IsA("AnimationConstraint") then b.joints[o.Name]=o
  elseif o:IsA("BasePart") or o:IsA("Decal") then table.insert(b.solid,o)
  elseif o:IsA("FaceControls") then b.face=o end
 end
 local root=model:FindFirstChild("HumanoidRootPart")
 local hum=model:FindFirstChildOfClass("Humanoid")
 b.rigged=root~=nil and hum~=nil and b.joints.Neck~=nil
 b.legacy=b.joints.RootJoint~=nil
 if b.rigged then
  b.root=root
  b.height=hum.HipHeight+root.Size.Y*.5+(b.legacy and 2 or 0)
 else
  local centre=Instance.new("Part")
  centre.Name="Centre"
  centre.Transparency=1
  centre.Size=V(.2,.2,.2)
  centre.Anchored,centre.CanCollide,centre.CanTouch,centre.CanQuery=true,false,false,false
  b.root=centre
  b.height=3
 end
 for _,side in {"Left","Right"} do
  for _,name in {"UpperArm","LowerArm"," Arm","UpperLeg","LowerLeg"," Leg"} do
   local part=model:FindFirstChild(side..name)
   if b.rigged and part and part:IsA("BasePart") then b.limbs[part]={size=part.Size,leg=name:find("Leg")~=nil,ends={}} end
  end
 end
 for part,limb in b.limbs do
  for _,j in b.joints do
   if j:IsA("Motor6D") then
    if j.Part0==part then table.insert(limb.ends,{j,"C0",j.C0}) end
    if j.Part1==part then table.insert(limb.ends,{j,"C1",j.C1}) end
   else
    for _,k in {"Attachment0","Attachment1"} do
     local at=j[k]
     if at and at.Parent==part then table.insert(limb.ends,{at,"CFrame",at.CFrame}) end
    end
   end
  end
 end
 function b.place(cf)
  if b.rigged then root.CFrame=cf*C(0,b.height,0)
  else
   model:PivotTo(cf)
   b.root.CFrame=cf*C(0,3,0)
  end
 end
 function b.turn(name,rotation)
  local j=b.joints[name]
  if j then j.Transform=rotation end
 end
 -- Same angles for both rigs, in the torso's own axes.
 function b.bend(r15,r6,rotation)
  local j=b.joints[r15]
  if j and not b.legacy then
   j.Transform=rotation
   return
  end
  j=b.joints[r6]
  if j and j:IsA("Motor6D") then j.Transform=j.C0.Rotation:Inverse()*rotation*j.C0.Rotation end
 end
 function b.fade(seen)
  if b.seen==seen then return end
  b.seen=seen
  for _,o in b.solid do o.LocalTransparencyModifier=1-seen end
 end
 -- A Humanoid turns its torso solid when it enters the world, and may do so again.
 function b.ghost()
  for _,o in b.solid do if o:IsA("BasePart") and o.CanCollide then o.CanCollide=false end end
 end
 -- Longer limbs. Returns how much taller it stands.
 function b.stretch(k)
  local grown=0
  for part,limb in b.limbs do
   part.Size=limb.size*V(1,k,1)
   for _,e in limb.ends do e[1][e[2]]=C(e[3].Position*V(1,k,1))*e[3].Rotation end
   if limb.leg then grown+=limb.size.Y*(k-1)/2 end
  end
  return grown
 end
 b.fade(0)
 b.root.Parent=model
 if me:GetAttribute("LowQuality") then
  for _,o in b.solid do if o:IsA("BasePart") then o.CastShadow=false end end
 end
 return b
end

-- The same tag Nightfall hangs over a real teammate.
local function tag(p,adornee)
 local gui=Instance.new("BillboardGui")
 gui.Name="DoubleTag"
 gui.Size=UDim2.fromOffset(150,40)
 gui.StudsOffset=V(0,3.3,0)
 gui.LightInfluence=0
 gui.MaxDistance=60
 gui.ResetOnSpawn=false
 gui.Adornee=adornee
 local function line(name,y,h,size,tint,font,stroke)
  local l=Instance.new("TextLabel")
  l.Name=name
  l.BackgroundTransparency=1
  l.Position=UDim2.fromOffset(0,y)
  l.Size=UDim2.fromOffset(150,h)
  l.Font=font
  l.TextSize=size
  l.TextColor3=Color3.fromHex(tint)
  l.TextStrokeColor3=Color3.fromHex("101e26")
  l.TextStrokeTransparency=stroke
  l.TextTransparency=1
  l.Text=""
  l.Parent=gui
  return l
 end
 local name=line("Name",0,22,15,"fff2d9",Enum.Font.GothamBold,.55)
 local dist=line("Distance",21,16,12,"a1b8bb",Enum.Font.Code,.7)
 name.Text=p.DisplayName
 gui.Parent=me:WaitForChild("PlayerGui")
 return {gui=gui,update=function(d)
  local reach=night:GetAttribute("Modifier")=="ThickFog" and 30 or 45
  gui.Enabled=d<=reach
  local fade=1-math.clamp((d-(reach-14))/14,0,1)
  name.TextTransparency=1-fade*.88
  dist.Text=string.format("%d m",math.floor(d*.28+.5))
  dist.TextTransparency=1-fade*.75
 end}
end

-- One at a time -----------------------------------------------------------------------------------------------
local scene
local function clip(name,pos,gain,speed)
 local s=Score.play(name,Score.at(pos,4),gain,speed)
 if s then s.RollOffMaxDistance=85 end
end
-- The HUD shows it only with Captions on.
local function caption(text,pos)
 local gui=me:FindFirstChild("PlayerGui") and me.PlayerGui:FindFirstChild("LastBus")
 local event=gui and gui:FindFirstChild("Caption")
 if event then event:Fire(text,pos) end
end
local function untag(s)
 if s.tag then s.tag.gui:Destroy() s.tag=nil end
end
local function stop()
 local s=scene
 scene=nil
 folder:SetAttribute("Scene",nil)
 folder:SetAttribute("Variant",nil)
 if not s then return end
 untag(s)
 if s.body then s.body.model:Destroy() end
end
local function myRoot() return me.Character and me.Character:FindFirstChild("HumanoidRootPart") end
local function facing(from,to)
 local d=(to-from)*flat
 return d.Magnitude>.05 and CFrame.lookAt(from,from+d) or C(from)
end
-- Your own last half second, for the one that copies you.
local function record(s,t)
 local root=myRoot()
 if not root then return end
 if s.char~=me.Character then
  s.char,s.from,s.trail,s.mine=me.Character,root.Position,{},{}
  for _,o in me.Character:GetDescendants() do
   if o:IsA("Motor6D") or o:IsA("AnimationConstraint") then s.mine[o.Name]=o end
  end
 end
 local pose={}
 for name,j in s.mine do pose[name]=j.Transform end
 table.insert(s.trail,{t=t,pos=root.Position,look=root.CFrame.LookVector*flat,pose=pose})
 while #s.trail>1 and s.trail[2].t<=t-DELAY do table.remove(s.trail,1) end
end
-- Left becomes right, as in a mirror.
local function mirrored(cf)
 local x,y,z,a,b,c,d,e,f,g,h,i=cf:GetComponents()
 return C(-x,y,z,a,-b,-c,-d,e,f,-g,h,i)
end
local function copyMe(s,t)
 local b=s.body
 record(s,t)
 local row=s.trail and s.trail[1]
 if not row or row.t>t-DELAY then return end
 local axis=(s.from-s.data.pos)*flat
 axis=axis.Magnitude>.1 and axis.Unit or V(0,0,1)
 local function reflect(v) return v-axis*(2*v:Dot(axis)) end
 local move=reflect((row.pos-s.from)*flat)
 if move.Magnitude>ROAM then move=move.Unit*ROAM end
 local want=s.data.pos+move
 -- It stops where a person would have to.
 if ((want-s.at)*flat).Magnitude>.02 then
  local hip=V(0,2.4,0)
  local floor=workspace:Raycast(want+hip,V(0,-4.5,0),walls)
  local blocked=move.Magnitude>.05 and workspace:Raycast(s.data.pos+hip,move+move.Unit*1.2,walls)
  if floor and not blocked then s.at=floor.Position end
 end
 local look=reflect(row.look)
 b.place(look.Magnitude>.1 and CFrame.lookAt(s.at,s.at+look) or C(s.at))
 if not b.rigged or (s.mine.RootJoint~=nil)~=b.legacy then return end
 for name,cf in row.pose do
  if b.legacy then b.turn(name,cf) continue end
  local other=name
  if name:sub(1,4)=="Left" then other="Right"..name:sub(5) elseif name:sub(1,5)=="Right" then other="Left"..name:sub(6) end
  b.turn(other,mirrored(cf))
 end
end
local function pose(s,t)
 local b=s.body
 if s.data.variant=="Mirror" then copyMe(s,t)
 else
  local root=myRoot()
  b.place(facing(s.data.pos,root and root.Position or workspace.CurrentCamera.CFrame.Position))
  for i,side in {"Left","Right"} do b.bend(side.."Shoulder",side.." Shoulder",A(.05,0,(i*2-3)*.05)) end
  if s.data.variant=="Wave" then
   -- Come here. Always the same beat, never tired.
   local beat=t%5<3.4 and .5-.5*math.cos(t%5*math.pi*2/(gentle() and 1.7 or 1.1333)) or 0
   local up=ease((t-1)/.8)
   if b.legacy then b.bend("","Right Shoulder",A((1.35+.75*beat)*up,0,.1))
   else
    b.turn("RightShoulder",A(1.45*up,0,.12*up))
    b.turn("RightElbow",A((.25+1.45*beat)*up,0,0))
    b.turn("RightWrist",A(.5*beat*up,0,0))
   end
  end
  b.bend("Neck","Neck",A(0,0,.09))
 end
 if b.face then
  -- One eye, then the other.
  local k=t%4.6
  b.face.LeftEyeClosed=k>3 and k<3.5 and 1 or 0
  b.face.RightEyeClosed=k>3.4 and k<3.9 and 1 or 0
 end
end
-- Head over, limbs out, then down into the dark. With reduced motion it only tilts its head and fades.
local function fall(s,u)
 local b=s.body
 local base=s.last
 local tilt=ease(u/(s.gentle and 1 or .32))
 b.bend("Neck","Neck",A(-.12*tilt,0,(s.gentle and .5 or 1.25)*tilt))
 if s.gentle then
  b.fade(1-ease((u-.5)/.9))
  return u<1.4
 end
 local pull=ease((u-.38)/.75)
 local fold=ease((u-1.12)/.62)
 if not b.rigged then b.place(base*C(0,-2*fold,0)*A(-.7*fold,0,.25*tilt))
 else
  local taller=pull>0 and b.stretch(1+.65*pull) or 0
  b.place(base*C(0,taller*(1-fold)-(b.height-.8)*fold,0))
  local shiver=math.sin(u*31)*.05*pull*(1-fold)
  for i,side in {"Left","Right"} do
   local sign=i*2-3
   b.bend(side.."Shoulder",side.." Shoulder",A(.3*pull+1.5*fold,0,sign*(.35*pull-.3*fold)+shiver))
   b.turn(side.."Elbow",A(-.35*pull+1.6*fold,0,0))
   b.bend(side.."Hip",side.." Hip",A(2*fold,0,sign*.1*pull))
   b.turn(side.."Knee",A(-2.3*fold,0,0))
  end
  b.turn("Waist",A(-1.35*fold,0,shiver))
 end
 b.fade(1-ease((fold-.25)/.75))
 return u<1.8
end
local function crack(s)
 s.broken=0
 s.gentle=gentle()
 s.last=s.body.rigged and s.body.root.CFrame*C(0,-s.body.height,0) or s.body.model:GetPivot()
 untag(s)
 folder:SetAttribute("Scene","Break")
 local head=s.last.Position+V(0,4.6,0)
 caption("Bones crack",head)
 clip("ValleySnap",head,.62,.82)
 if not s.gentle then
  task.delay(.42,clip,"ValleySnap",head,.5,.6)
  task.delay(1.1,clip,"Whoosh",head-V(0,3,0),.8,.55)
 end
end
local function step(dt)
 local s=scene
 if not s or not s.body then return end
 if night:GetAttribute("Phase")~="Night" or me:GetAttribute("InDepot") or me:GetAttribute("Status")~="Playing" then stop() return end
 s.t+=dt
 s.body.ghost()
 if s.broken then
  s.broken+=dt
  if not fall(s,s.broken) then stop() end
  return
 end
 if s.breaking then crack(s) return end
 -- The server ends it. This is only for a message that never came.
 if s.t>s.data.time+3 then s.ending=s.ending or s.t end
 pose(s,s.t)
 local out=s.ending and 1-ease((s.t-s.ending)/.4) or 1
 if out<=0 then stop() return end
 s.body.fade(ease(s.t/.9)*out)
 if s.ending then untag(s) end
 if s.tag then
  local root=myRoot()
  s.tag.update(root and (root.Position-s.body.root.Position).Magnitude or math.huge)
 end
end
-- After the Animator, like Bodies.
Run.PreSimulation:Connect(function(dt)
 local ok,err=pcall(step,dt)
 if ok then return end
 warn("Last Bus double: "..tostring(err))
 stop()
end)
local function show(data)
 stop()
 if night:GetAttribute("Phase")~="Night" or workspace:GetServerTimeNow()-data.at>4 or typeof(data.who)~="Instance" then return end
 local s={data=data,t=0,at=data.pos}
 scene=s
 local model=appearance(data.who)
 if scene~=s then
  if model then model:Destroy() end
  return
 end
 if not model then scene=nil return end
 local body=bind(model)
 local root=myRoot()
 body.place(facing(data.pos,root and root.Position or data.pos))
 model.Parent=folder
 body.ghost()
 if data.who~=me then s.tag=tag(data.who,body.root) end
 folder:SetAttribute("Variant",data.variant)
 folder:SetAttribute("Scene","Show")
 s.body=body
end
remote.OnClientEvent:Connect(function(what,data)
 if what=="Show" then show(data) return end
 local s=scene
 if not s or s.data.id~=data then return end
 -- Still being dressed: then it was never here.
 if not s.body then scene=nil return end
 if what=="Break" then s.breaking=true
 elseif not s.breaking and not s.broken then s.ending=s.ending or s.t end
end)
night:GetAttributeChangedSignal("Phase"):Connect(function()
 if night:GetAttribute("Phase")=="Night" then return end
 stop()
 for p in kept do forget(p) end
end)
me.CharacterRemoving:Connect(stop)
Players.PlayerRemoving:Connect(function(p)
 forget(p)
 if scene and scene.data.who==p then stop() end
end)
while true do
 task.wait(2)
 if night:GetAttribute("Phase")=="Night" and night:GetAttribute("Mode")~="Hunter" and not me:GetAttribute("InDepot")
  and (not workspace:GetAttribute("LastBusTest") or workspace:GetAttribute("DoubleInTests")) then remember() end
end
