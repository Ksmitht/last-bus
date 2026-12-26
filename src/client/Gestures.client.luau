-- Two earned depot gestures. Each client poses the same avatar against server time.
-- A small live portrait lets the player see their own gesture from first person.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local me=Players.LocalPlayer
local active={}
local A=CFrame.Angles
local function turn(joints,name,angle,weight)
 local joint=joints[name]
 if not joint or not joint.Parent then return end
 if joint:IsA("Motor6D") then
  -- R6 shoulders are attached sideways. Express rotations in the torso's frame.
  local basis=joint.C0.Rotation
  angle=basis:Inverse()*angle*basis
 end
 joint.Transform=joint.Transform:Lerp(angle,weight)
end
local function pose(joints,gesture,t)
 local weight=math.clamp(math.min(t/.28,(2.35-t)/.34),0,1)
 weight=weight*weight*(3-2*weight)
 if gesture=="Salute" then
  turn(joints,"Neck",A(.06,-.12,-.04),weight)
  local legacy=not joints.RightElbow
  turn(joints,"RightShoulder",legacy and A(2.57,0,-.32) or A(1.36,0,1.02),weight)
  turn(joints,"RightElbow",A(1.87,.12,-1.1),weight)
  turn(joints,"RightWrist",A(-.22,0,-.41),weight)
 else
  local shake=math.sin(t*32)*.055
  turn(joints,"Waist",A(-.17,shake,0),weight)
  turn(joints,"Neck",A(-.22,-shake,shake),weight)
  for _,s in {"Left","Right"} do
   local sign=s=="Left" and -1 or 1
   local bend=joints[s.."Elbow"] and -.22 or -.82
   turn(joints,s.."Shoulder",A(.84+shake*sign,-.4*sign,bend*sign),weight)
   turn(joints,s.."Elbow",A(1.32,-.45*sign,-1.28*sign),weight)
  end
 end
end
local function jointsOf(rig)
 local result={}
 for _,o in rig:GetDescendants() do
  if o:IsA("Motor6D") or o:IsA("AnimationConstraint") then result[(o.Name:gsub(" ",""))]=o end
 end
 return result
end
local function portrait(state)
 local char=state.char
 local old=char.Archivable
 char.Archivable=true
 local ok,copy=pcall(function() return char:Clone() end)
 char.Archivable=old
 if not ok or not copy then return end
 local root=copy:FindFirstChild("HumanoidRootPart")
 local head=copy:FindFirstChild("Head")
 if not root or not head then copy:Destroy() return end
 for _,o in copy:GetDescendants() do
  if o:IsA("LuaSourceContainer") or o:IsA("Sound") or o:IsA("Animator") or o:IsA("LayerCollector") or o:IsA("ParticleEmitter") or o:IsA("Tool") then
   o:Destroy()
  elseif o:IsA("BasePart") then
   o.Anchored=o==root
   o.LocalTransparencyModifier=0
   o.CanCollide=false
  elseif o:IsA("Decal") then o.LocalTransparencyModifier=0 end
 end
 local ui=Instance.new("ScreenGui")
 ui.Name="DepotGesture"
 ui.ResetOnSpawn=false
 local frame=Instance.new("ViewportFrame")
 frame.BackgroundColor3=Color3.fromHex("10212a")
 frame.BackgroundTransparency=.13
 frame.Ambient=Color3.fromHex("b7bfc5")
 frame.LightColor=Color3.fromHex("ffe1b0")
 frame.AnchorPoint=Vector2.new(.5,1)
 frame.Position=UDim2.new(.5,0,1,-28)
 frame.Size=UDim2.fromScale(.34,.34)
 frame.Parent=ui
 local aspect=Instance.new("UIAspectRatioConstraint")
 aspect.AspectRatio=1.15
 aspect.Parent=frame
 Instance.new("UICorner",frame)
 local world=Instance.new("WorldModel")
 world.Parent=frame
 copy.Parent=world
 local aim=root.Position:Lerp(head.Position,.5)
 local eye=aim+root.CFrame.LookVector*math.clamp((head.Position-root.Position).Magnitude*5,7,15)
 local cam=Instance.new("Camera")
 cam.FieldOfView=38
 cam.CFrame=CFrame.lookAt(eye,aim)
 cam.Parent=frame
 frame.CurrentCamera=cam
 state.preview=jointsOf(copy)
 state.gui=ui
 ui.Parent=me.PlayerGui
end
local function stop(p)
 local state=active[p]
 if not state then return end
 for _,joint in state.joints do if joint.Parent then joint.Transform=CFrame.identity end end
 if state.gui then state.gui:Destroy() end
 active[p]=nil
end
local function bind(p)
 local function changed()
  stop(p)
  local char=p.Character
  local at=p:GetAttribute("GestureAt")
  local name=p:GetAttribute("Gesture")
  if not at or workspace:GetServerTimeNow()-at>2.35 or not char or not p:GetAttribute("InDepot") then return end
  if name~="Salute" and name~="Shiver" then return end
  local state={name=name,at=at,char=char,joints=jointsOf(char)}
  active[p]=state
  if p==me then portrait(state) end
 end
 p:GetAttributeChangedSignal("GestureAt"):Connect(changed)
 changed()
end
Players.PlayerAdded:Connect(bind)
Players.PlayerRemoving:Connect(stop)
for _,p in Players:GetPlayers() do bind(p) end
Run.PreSimulation:Connect(function()
 if next(active)==nil then return end
 local now=workspace:GetServerTimeNow()
 for p,state in active do
  local t=now-state.at
  if t>=2.35 or state.char~=p.Character or not p:GetAttribute("InDepot") or p:GetAttribute("Departing")
   or (p==me and (p:GetAttribute("BusFilm") or p:GetAttribute("ConcourseOpen") or p:GetAttribute("FuseOpen"))) then
   stop(p)
  else
   pose(state.joints,state.name,t)
   if state.preview then pose(state.preview,state.name,t) end
  end
 end
end)
