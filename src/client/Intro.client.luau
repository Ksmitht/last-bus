-- The opening shot. Runs one of the five OpeningScenes on this client while Phase is Intro, then hands the camera and
-- the controls back. Hold Space, A or a finger to skip.
local me=game:GetService("Players").LocalPlayer
local storage=game:GetService("ReplicatedStorage")
local run=game:GetService("RunService")
local input=game:GetService("UserInputService")
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local Scenes=require(script.Parent:WaitForChild("OpeningScenes"))
local night=storage:WaitForChild("Night",30)
if not night then return end
local V,C=Vector3.new,CFrame.new
local HOLD=.55 -- seconds to skip
local BLACK,PAPER,AMBER=Color3.fromRGB(4,8,11),Color3.fromRGB(247,234,203),Color3.fromRGB(245,176,80)
local active

-- Screen -----------------------------------------------------------------------------------------------------
local function frame(parent,name,x,y,w,h,color)
 local f=Instance.new("Frame")
 f.Name=name
 f.BorderSizePixel=0
 f.BackgroundColor3=color
 f.Position=UDim2.fromScale(x,y)
 f.Size=UDim2.fromScale(w,h)
 f.Parent=parent
 return f
end
local function label(parent,name,text,x,y,w,h,font,color,largest)
 local l=Instance.new("TextLabel")
 l.Name=name
 l.Text=text
 l.Font=font
 l.TextColor3=color
 l.TextScaled=true
 l.BackgroundTransparency=1
 l.Position=UDim2.fromScale(x,y)
 l.Size=UDim2.fromScale(w,h)
 local limit=Instance.new("UITextSizeConstraint")
 limit.MaxTextSize=largest
 limit.Parent=l
 l.Parent=parent
 return l
end
local function skipHint()
 local kind=input.PreferredInput
 local action=if kind==Enum.PreferredInput.Touch then "TOUCH AND HOLD" elseif kind==Enum.PreferredInput.Gamepad then "HOLD A" else "HOLD SPACE"
 return action.."   /   SKIP"
end
local function screen(name,parent)
 local gui=Instance.new("ScreenGui")
 gui.Name="Departure"
 gui.IgnoreGuiInset=true
 gui.ResetOnSpawn=false
 gui.DisplayOrder=20
 local ui={gui=gui}
 ui.shade=frame(gui,"Shutter",0,0,1,1,BLACK)
 ui.pop=frame(gui,"Flash",0,0,1,1,PAPER)
 ui.pop.BackgroundTransparency=1
 ui.upper=frame(gui,"Upper lid",0,0,1,0,BLACK)
 ui.lower=frame(gui,"Lower lid",0,1,1,0,BLACK)
 ui.lower.AnchorPoint=Vector2.new(0,1)
 frame(gui,"Top",0,0,1,.1,BLACK)
 frame(gui,"Bottom",0,.86,1,.14,BLACK)
 ui.place=label(gui,"Town","BRIAR GLEN   /   11:52 PM",.2,.035,.6,.034,Enum.Font.RobotoMono,AMBER,22)
 -- Up the whole time: the one line a new player has to read.
 ui.goal=label(gui,"Objective",Scenes.goals[name],.06,.876,.88,.046,Enum.Font.GothamBold,PAPER,30)
 ui.hint=label(gui,"Skip",skipHint(),.26,.94,.48,.027,Enum.Font.GothamMedium,PAPER,18)
 ui.hint.TextTransparency=.25
 ui.line=frame(gui,"Progress",.41,.98,0,.004,AMBER)
 ui.speech=label(gui,"Subtitle","",.1,.775,.8,.05,Enum.Font.GothamMedium,PAPER,30)
 ui.speech.TextStrokeTransparency=.45
 ui.cue=label(gui,"Cue","",.2,.735,.6,.032,Enum.Font.Gotham,PAPER,20)
 ui.cue.TextStrokeTransparency=.45
 gui.Parent=parent
 return ui
end

-- Everybody else is still standing at the stop. Keep them out of frame; the scenes bring their own people.
-- The camera scripts keep touching our own character, so that one is redone every frame and the others now and then.
local function hideCharacters(shot)
 local now=os.clock()
 local everyone=now>=(shot.nextCloak or 0)
 if everyone then shot.nextCloak=now+.25 end
 for _,p in game:GetService("Players"):GetPlayers() do
  if not p.Character or not (everyone or p==me) then continue end
  for _,o in p.Character:GetDescendants() do
   if o:IsA("BasePart") or o:IsA("Decal") then
    if shot.cloaked[o]==nil then shot.cloaked[o]=o.LocalTransparencyModifier end
    if o.LocalTransparencyModifier~=1 then o.LocalTransparencyModifier=1 end
   end
  end
 end
end

local function finish(shot,skipped)
 if active~=shot then return end
 active=nil
 -- Give the controls back first, even if a prop was removed mid-shot.
 for _,c in shot.events do c:Disconnect() end
 if shot.controls then pcall(function() shot.controls:Enable() end) end
 local cam=workspace.CurrentCamera
 if cam then
  cam.CameraType=Enum.CameraType.Custom
  if shot.fov then cam.FieldOfView=shot.fov end
  local human=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
  if human then cam.CameraSubject=human end
 end
 for part,old in shot.cloaked do part.LocalTransparencyModifier=old end
 if shot.stage then
  local ok,err=pcall(shot.stage.destroy,shot.stage)
  if not ok then warn("Opening cleanup",err) end
 end
 if shot.ui then shot.ui.gui:Destroy() end
 me:SetAttribute("IntroSkipped",skipped==true)
 me:SetAttribute("IntroDone",true)
end

-- What a scene may use ---------------------------------------------------------------------------------------
local function newShow(shot,bus,town,cam)
 local origin=bus:GetPivot()*C(0,-3.38,0)
 local ui=shot.ui
 local show={
  stage=shot.stage,origin=origin,bus=bus,town=town,night=night,score=require(storage:WaitForChild("Score",3)),
  gentle=Stagecraft.gentle(),simple=Stagecraft.simple(),
  beats={},shaking=0,flashing=0,speechEnds=0,cueEnds=0,clock=0,
 }
 function show.at(time,action) table.insert(show.beats,{time=time,action=action}) end
 function show.template(name) return assert(Stagecraft.template(name),"missing prop "..name) end
 function show.ground(x,z)
  local p=origin*V(x,0,z)
  return V(p.X,Stagecraft.ground(p.X,p.Z),p.Z)
 end
 -- The ground under a world position, turned like the bus.
 function show.stand(pos) return origin.Rotation+V(pos.X,Stagecraft.ground(pos.X,pos.Z),pos.Z) end
 function show.nearest(folder,pos,limit)
  local best,far=nil,limit
  for _,o in folder and folder:GetChildren() or {} do
   if not o:IsA("PVInstance") then continue end
   local d=(o:GetPivot().Position-pos).Magnitude
   if d<far then best,far=o,d end
  end
  return best
 end
 -- Spoken words are always written out. Sounds are described only for players who turned captions on.
 function show.say(text,seconds)
  ui.speech.Text=text
  show.speechEnds=show.clock+seconds
 end
 function show.note(text)
  if me:GetAttribute("Captions")~=true then return end
  ui.cue.Text="["..text.."]"
  show.cueEnds=show.clock+1.6
 end
 function show.jolt(amount) show.shaking=math.max(show.shaking,show.gentle and amount*.12 or amount) end
 function show.flash(amount) if not show.gentle then show.flashing=amount end end
 function show.dark(level) ui.shade.BackgroundTransparency=1-level end
 function show.lids(open)
  ui.upper.Size=UDim2.fromScale(1,.52*(1-open))
  ui.lower.Size=UDim2.fromScale(1,.52*(1-open))
 end
 function show.view(eye,aim,fov,roll,up)
  local shake=show.shaking^2
  local n=show.clock*31
  local frameAt=CFrame.lookAt(eye,aim,up or Vector3.yAxis)*CFrame.Angles(0,0,roll or 0)
  frameAt*=C(math.noise(n,1)*shake*.9,math.noise(n,7)*shake*.9,0)*CFrame.Angles(math.noise(n,3)*shake*.09,math.noise(n,5)*shake*.09,math.noise(n,9)*shake*.12)
  show.eye=eye
  -- Narrow and upright screens see a wider angle so the scene still fits.
  local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
  cam.FieldOfView=math.min(100,fov*math.clamp(1.6/aspect,1,1.5))
  cam.CFrame=frameAt
  cam.Focus=C(aim)
 end
 return show
end

local function play(shot)
 local scripts=me:WaitForChild("PlayerScripts",3)
 local controls=require(scripts:WaitForChild("PlayerModule",3)):GetControls()
 local town=workspace:WaitForChild("Briar Glen",3)
 local bus=town and town:WaitForChild("Last Bus",3)
 local playerGui=me:WaitForChild("PlayerGui",3)
 if active~=shot then return end
 assert(bus and bus.PrimaryPart and playerGui,"route unavailable")
 local cam=assert(workspace.CurrentCamera,"missing camera")
 -- Fit the scene into what is left of the phase. After a slow load there may be nothing worth starting.
 local stop=night:GetAttribute("IntroEnd") or workspace:GetServerTimeNow()+Scenes.LENGTH
 local left=stop-workspace:GetServerTimeNow()
 if left<1 then return false end
 local rate=math.clamp(Scenes.LENGTH/left,.8,1.6)

 shot.controls=controls
 controls:Disable()
 shot.fov=cam.FieldOfView
 cam.CameraType=Enum.CameraType.Scriptable
 local name=Scenes.pick(night:GetAttribute("Opening"),night:GetAttribute("Round"))
 shot.ui=screen(name,playerGui)
 shot.stage=Stagecraft.new("Opening "..name)
 shot.stage.folder:SetAttribute("Opening",name)

 local held,since
 local function begin(key)
  if not held and (key.KeyCode==Enum.KeyCode.Space or key.KeyCode==Enum.KeyCode.ButtonA or key.UserInputType==Enum.UserInputType.Touch) then
   held=key
   since=os.clock()
  end
 end
 local function release(key)
  if not held then return end
  -- Fingers must match individually. Keyboard and pad releases can arrive as a new InputObject, so compare the
  -- device and button too.
  if held==key or (key.UserInputType~=Enum.UserInputType.Touch and held.UserInputType==key.UserInputType and held.KeyCode==key.KeyCode) then
   held=nil
  end
 end
 table.insert(shot.events,input.InputBegan:Connect(begin))
 table.insert(shot.events,input.InputEnded:Connect(release))
 table.insert(shot.events,input.WindowFocusReleased:Connect(function() held=nil end))
 table.insert(shot.events,input:GetPropertyChangedSignal("PreferredInput"):Connect(function() shot.ui.hint.Text=skipHint() end))

 local show=newShow(shot,bus,town,cam)
 local ui=shot.ui
 hideCharacters(shot)
 local update=Scenes[name](show)
 if active~=shot then return end
 table.sort(show.beats,function(a,b) return a.time<b.time end)
 local start=workspace:GetServerTimeNow()
 local last,nextBeat=0,1
 while active==shot do
  local now=workspace:GetServerTimeNow()
  local progress=held and math.min(1,(os.clock()-since)/HOLD) or 0
  ui.line.Size=UDim2.fromScale(.18*progress,.004)
  if progress>=1 then return true end
  local t=(now-start)*rate
  if t>=Scenes.LENGTH or now>=(night:GetAttribute("IntroEnd") or stop) then break end
  local dt=math.max(0,t-last)
  last=t
  show.clock=t
  while show.beats[nextBeat] and show.beats[nextBeat].time<=t do
   nextBeat+=1
   show.beats[nextBeat-1].action()
  end
  show.shaking=math.max(0,show.shaking-dt*1.5)
  show.flashing=math.max(0,show.flashing-dt*2)
  ui.pop.BackgroundTransparency=1-show.flashing
  update(t,dt)
  shot.stage:step(dt)
  if t>=show.speechEnds then ui.speech.Text="" end
  if t>=show.cueEnds then ui.cue.Text="" end
  hideCharacters(shot)
  run.PreRender:Wait()
 end
 return false
end

local function phase()
 if night:GetAttribute("Phase")~="Intro" or me:GetAttribute("InDepot") then
  if active then finish(active,false) end
  return
 end
 if active then return end
 local shot={events={},cloaked={}}
 active=shot
 me:SetAttribute("IntroSkipped",false)
 me:SetAttribute("IntroDone",false)
 local ok,result=pcall(play,shot)
 finish(shot,ok and result)
 if not ok then warn("Opening interrupted",result) end
end
night:GetAttributeChangedSignal("Phase"):Connect(phase)
me:GetAttributeChangedSignal("InDepot"):Connect(function() if active and me:GetAttribute("InDepot") then phase() end end)
phase()
