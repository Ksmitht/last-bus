-- Route 07 departs. Only the moving copy and its sound sources belong to this shot.
local me=game:GetService("Players").LocalPlayer
local storage=game:GetService("ReplicatedStorage")
local run=game:GetService("RunService")
local input=game:GetService("UserInputService")
local night=storage:WaitForChild("Night",30)
if not night then return end
local V=Vector3.new
local function unit(x) return math.clamp(x,0,1) end
local function ease(x) x=unit(x) return x*x*(3-2*x) end
local function frame(parent,name,x,y,w,h,color)
 local f=Instance.new("Frame")
 f.Name=name f.BorderSizePixel=0 f.BackgroundColor3=color
 f.Position=UDim2.fromScale(x,y) f.Size=UDim2.fromScale(w,h)
 f.Parent=parent
 return f
end
local function label(parent,name,text,x,y,w,h,font,color)
 local l=Instance.new("TextLabel")
 l.Name=name l.Text=text l.Font=font l.TextScaled=true l.TextColor3=color
 l.Position=UDim2.fromScale(x,y) l.Size=UDim2.fromScale(w,h)
 l.BackgroundTransparency=1 l.TextTransparency=1
 l.Parent=parent
 return l
end

local active
local function finish(shot,skipped)
 if active~=shot then return end
 active=nil
 -- Release input first, even if a prop was removed mid-shot.
 for _,c in shot.events do c:Disconnect() end
 if shot.controls then pcall(function() shot.controls:Enable() end) end
 local cam=workspace.CurrentCamera
 if cam then
  cam.CameraType=Enum.CameraType.Custom
  if shot.fov then cam.FieldOfView=shot.fov end
  local human=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
  if human then cam.CameraSubject=human end
 end
 for part,old in shot.hidden do
  if part.Parent then
   if part:IsA("BasePart") then part.LocalTransparencyModifier=old else part.Enabled=old end
  end
 end
 if shot.bus then shot.bus:Destroy() end
 if shot.gui then shot.gui:Destroy() end
 if shot.wind then shot.wind:Destroy() end
 me:SetAttribute("IntroSkipped",skipped==true)
 me:SetAttribute("IntroDone",true)
end

local function play(shot)
 local scripts=me:WaitForChild("PlayerScripts",3)
 local controls=require(scripts:WaitForChild("PlayerModule",3)):GetControls()
 local score=require(storage:WaitForChild("Score",3))
 local town=workspace:WaitForChild("Briar Glen",3)
 local parked=town and town:WaitForChild("Last Bus",3)
 local playerGui=me:WaitForChild("PlayerGui",3)
 if active~=shot then return end
 assert(parked and parked.PrimaryPart and playerGui,"route unavailable")
 local cam=assert(workspace.CurrentCamera,"missing camera")
 shot.controls=controls
 controls:Disable()
 shot.fov=cam.FieldOfView
 cam.CameraType=Enum.CameraType.Scriptable
 local bus=parked:Clone()
 shot.bus=bus
 bus.Name="Departure"
 local origin=parked:GetPivot()
 local lamps={}
 -- Depart west along the verge, away from the depot. Keep the route plate
 -- facing the viewer and swap the front and rear of the symmetrical coach.
 for _,p in bus:GetDescendants() do
  if p:IsA("ProximityPrompt") then p:Destroy()
  elseif p:IsA("BasePart") then
   p:RemoveTag("Lamp")
   p.CanCollide=false p.CanTouch=false p.CanQuery=false p.Anchored=true
   local offset=origin:PointToObjectSpace(p.Position)
   p.CFrame+=origin.RightVector*(-2*offset.X)
   if p.Name=="Light" then
    local front=offset.X>0
    p.Color=front and Color3.fromRGB(255,223,160) or Color3.fromRGB(255,51,24)
    p.Material=Enum.Material.Neon
    local bulb=p:FindFirstChildOfClass("PointLight")
    if bulb then
     bulb.Enabled=true bulb.Color=p.Color bulb.Range=front and 22 or 13
     lamps[bulb]=front and 3.6 or 2.7
    end
    if front then
     local beam=Instance.new("SpotLight")
     beam.Face=Enum.NormalId.Left beam.Angle=44 beam.Range=58 beam.Color=p.Color
     beam.Parent=p lamps[beam]=4
    end
   end
  end
 end
 for _,p in parked:GetDescendants() do
  if p:IsA("BasePart") then
   shot.hidden[p]=p.LocalTransparencyModifier p.LocalTransparencyModifier=1
  elseif p:IsA("Light") or p:IsA("SurfaceGui") then
   shot.hidden[p]=p.Enabled p.Enabled=false
  end
 end
 bus.Parent=workspace
 local engine=score.play("Engine",bus.PrimaryPart,1,.71)
 score.play("AirBrake",bus.PrimaryPart)
 shot.wind=score.play("Wind",game:GetService("SoundService"),.33,.88)
 local gui=Instance.new("ScreenGui")
 shot.gui=gui
 gui.Name="Departure" gui.IgnoreGuiInset=true gui.ResetOnSpawn=false gui.DisplayOrder=20
 local black=Color3.fromRGB(4,8,11)
 local paper=Color3.fromRGB(247,234,203)
 local amber=Color3.fromRGB(245,176,80)
 frame(gui,"Top",0,0,1,.105,black)
 frame(gui,"Bottom",0,.895,1,.105,black)
 local shade=frame(gui,"Shutter",0,0,1,1,black)
 local title=label(gui,"Town","B R I A R   G L E N",.12,.38,.76,.091,Enum.Font.GothamBold,paper)
 local time=label(gui,"Time","11:52 PM",.26,.51,.48,.042,Enum.Font.RobotoMono,amber)
 -- The night in one line, so the first thing a new player reads is what to do.
 local goal=label(gui,"Objective","Get the lights back on in all three districts. Then catch the last bus out.",.16,.575,.68,.034,Enum.Font.GothamMedium,paper)
 local action=input.TouchEnabled and "TOUCH AND HOLD" or input.GamepadEnabled and "HOLD A" or "HOLD SPACE"
 local hint=label(gui,"Skip",action.."   /   SKIP",.26,.922,.48,.031,Enum.Font.GothamMedium,paper)
 hint.TextTransparency=.17
 local line=frame(gui,"Progress",.41,.967,0,.004,amber)
 gui.Parent=playerGui
 local held,since
 local function begin(key)
  if not held and (key.KeyCode==Enum.KeyCode.Space or key.KeyCode==Enum.KeyCode.ButtonA or key.UserInputType==Enum.UserInputType.Touch) then
   held=key since=os.clock()
  end
 end
 local function release(key)
  if not held then return end
  -- Fingers must match individually. Keyboard and pad releases can arrive
  -- as a new InputObject, so compare the device and button too.
  if held==key or (key.UserInputType~=Enum.UserInputType.Touch and held.UserInputType==key.UserInputType and held.KeyCode==key.KeyCode) then
   held=nil
  end
 end
 table.insert(shot.events,input.InputBegan:Connect(begin))
 table.insert(shot.events,input.InputEnded:Connect(release))
 table.insert(shot.events,input.WindowFocusReleased:Connect(function() held=nil end))
 local start=workspace:GetServerTimeNow()
 local stop=night:GetAttribute("IntroEnd") or start+10
 while active==shot do
  local now=workspace:GetServerTimeNow()
  stop=night:GetAttribute("IntroEnd") or stop
  if now>=stop or now-start>=11 then break end
  local progress=held and unit(os.clock()-since) or 0
  line.Size=UDim2.fromScale(.18*progress,.004)
  if progress>=1 then return true end
  local t=math.max(0,now-start)
  local rolling=math.max(t-.85,0)
  local travel=2.12*rolling^2
  local fade=ease((t-5.5)/2.1)
  local pan=ease(t/7)
  local rise=.033*math.sin(rolling*7)*unit(rolling)
  bus:PivotTo(origin*CFrame.new(-travel,rise,0))
  for light,power in lamps do light.Brightness=power*(1-fade) end
  engine.PlaybackSpeed=.71+.45*ease(rolling/4)
  engine.Volume=.72*(1-fade)
  shot.wind.Volume=.2*(1-ease((t-8)/2))
  local eye=origin*V(-29+36*pan,1.2+1.9*pan,-26+5*pan)
  local aim=origin*V(-7-51*(1-math.exp(-travel/51)),2.4,0)
  cam.FieldOfView=62-12*pan
  cam.CFrame=CFrame.lookAt(eye,aim)
  cam.Focus=CFrame.new(aim)
  shade.BackgroundTransparency=ease(t/.78)*(1-ease((t-6.35)/1.75))
  title.TextTransparency=1-ease((t-6.2)/1.1)*ease((stop-now)/.62)
  time.TextTransparency=1-ease((t-6.65)/.95)*ease((stop-now)/.62)
  goal.TextTransparency=1-ease((t-7.1)/.9)*ease((stop-now)/.62)
  run.PreRender:Wait()
 end
 return false
end
local function phase()
 if night:GetAttribute("Phase")~="Intro" then
  if active then finish(active,false) end
  return
 end
 if active then return end
 local shot={events={},hidden={}}
 active=shot
 me:SetAttribute("IntroSkipped",false)
 me:SetAttribute("IntroDone",false)
 local ok,result=pcall(play,shot)
 finish(shot,ok and result)
 if not ok then warn("Departure interrupted",result) end
end
night:GetAttributeChangedSignal("Phase"):Connect(phase)
phase()
