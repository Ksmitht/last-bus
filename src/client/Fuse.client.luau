-- Fuse box mini-games. The server opens one ("Fuse", part, kind, id) when a survivor uses a ready fuse box:
--   Skill    a needle sweeps a dial; press when it is in the amber zone, three times (the zone shrinks each time).
--   Wire     tap a wire, then the terminal with the same colour and symbol; four wires.
--   Sequence watch the lamps blink, then repeat the order (4, then 5 long).
--   Hold     hold to raise a drifting pressure needle; keep it in the band for 5 s; the top overloads.
-- Every kind is a few seconds to ~25 s for most people. A fail sparks the box (loud: he may come) and they go again.
-- Also plays the everyone-hears "Spark" burst on fuse boxes.
-- The training box in the waiting room (town.Lobby.Practice) runs the same four games with nothing at stake: no server
-- messages, no noise, one after another until you back away.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Actions=game:GetService("ContextActionService")
local Storage=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Score=nil
pcall(function() Score=require(Storage:WaitForChild("Score",10)) end)
local function sound(name,...)
 if Score and type(Score[name])=="function" then pcall(Score[name],...) end
end
local V2,U,C3=Vector2.new,UDim2.new,Color3.fromHex
local ink,paper,gold,teal,alert,muted,steel="101e26","fff2d9","ffc273","7de6c6","ff947e","a1b8bb","2a3a42"
local bold,mono,plain=Enum.Font.GothamBold,Enum.Font.Code,Enum.Font.GothamMedium
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function round(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r or 8)}) return o end
local function text(parent,t,x,y,w,h,size,col,font,align)
 return new("TextLabel",parent,{BackgroundTransparency=1,Position=U(0,x,0,y),Size=U(0,w,0,h),Text=t,TextSize=size,
  TextColor3=C3(col),Font=font or plain,TextXAlignment=align or Enum.TextXAlignment.Center,TextWrapped=true})
end

local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="FuseGame",ResetOnSpawn=false,DisplayOrder=12,Enabled=false,
 IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local panel=round(new("Frame",gui,{Name="Panel",AnchorPoint=V2(.5,.5),Position=U(.5,0,.52,0),Size=U(0,460,0,360),
 BackgroundColor3=C3(ink),BackgroundTransparency=.06}),12)
new("UIStroke",panel,{Color=C3(gold),Thickness=2,Transparency=.25})
local scale=new("UIScale",panel,{Scale=1})
local title=text(panel,"FUSE BOX",0,12,460,24,20,gold,bold)
local hint=text(panel,"",20,38,420,36,14,paper,plain)
local board=new("Frame",panel,{Name="Board",BackgroundTransparency=1,Position=U(0,20,0,80),Size=U(0,420,0,220),ClipsDescendants=false})
local status=text(panel,"",20,304,280,40,14,muted,mono,Enum.TextXAlignment.Left)
local back=round(new("TextButton",panel,{Name="Back",Position=U(1,-140,1,-50),Size=U(0,120,0,36),BackgroundColor3=C3(steel),
 Text="Back away",TextColor3=C3(paper),Font=bold,TextSize=14,AutoButtonColor=true,Modal=true}),6)
local nextButton=round(new("TextButton",panel,{Name="NextBox",Position=U(1,-268,1,-50),Size=U(0,120,0,36),BackgroundColor3=C3(steel),
 Text="Next box",TextColor3=C3(gold),Font=bold,TextSize=14,AutoButtonColor=true,Visible=false}),6)
local shake=0

local session=nil -- {part, kind, id, done, practice, cleanup={}}
local practice={order={"Skill","Wire","Sequence","Hold"},turn=0,best={}}
local function report(s,what) if not s.practice then signal:FireServer("Fuse",what,s.id) end end
local function fit()
 local cam=workspace.CurrentCamera
 if not cam then return end
 local vp=cam.ViewportSize
 scale.Scale=math.clamp(math.min(vp.X/520,vp.Y/430),.58,1.35)
end

local function clearBoard()
 for _,c in board:GetChildren() do c:Destroy() end
end
local function close(reason)
 local s=session
 if not s then return end
 session=nil
 for _,f in s.cleanup do pcall(f) end
 Actions:UnbindAction("FuseAction")
 Actions:UnbindAction("FuseBack")
 Actions:UnbindAction("FuseNext")
 if reason~="Done" and reason~="Server" then report(s,"Cancel") end
 gui.Enabled=false
 clearBoard()
 me:SetAttribute("FuseOpen",nil)
 me:SetAttribute("FuseId",nil)
end
local function fail(why)
 local s=session
 if not s then return end
 report(s,"Fail")
 sound("miniFail")
 if s.practice then practice.spark(s.part) end
 shake=.35
 status.TextColor3=C3(alert)
 status.Text="ZAP! "..(why or "Try again")
end
local function done()
 local s=session
 if not s or s.done then return end
 s.done=true
 report(s,"Done")
 sound("miniGood")
 status.TextColor3=C3(teal)
 if s.practice then
  local took=os.clock()-s.started
  local best=practice.best[s.kind]
  practice.best[s.kind]=math.min(best or took,took)
  status.Text=string.format("FIXED in %.1f s\n%s",took,(not best or took<best) and "Your best so far" or string.format("Best %.1f s",best))
  task.delay(1.6,function() if session==s then practice.next() end end)
  return
 end
 status.Text="FIXED  •  Power restored to this box"
 task.delay(.7,function() if session==s then close("Done") end end)
end
local function good(msg)
 sound("miniTick","Good")
 status.TextColor3=C3(teal)
 status.Text=msg
end
-- The action key (E / Space / gamepad X, A or R2) goes to the open game: press (Begin) and release (End).
local function bindAction(f)
 Actions:BindActionAtPriority("FuseAction",function(_,state)
  if state==Enum.UserInputState.Begin then f(true) elseif state==Enum.UserInputState.End then f(false) end
  return Enum.ContextActionResult.Sink
 end,false,3000,Enum.KeyCode.E,Enum.KeyCode.Space,Enum.KeyCode.ButtonX,Enum.KeyCode.ButtonA,Enum.KeyCode.ButtonR2)
end
local function bigButton(label,x,y,w,h)
 local b=round(new("TextButton",board,{Position=U(0,x,0,y),Size=U(0,w,0,h),BackgroundColor3=C3(gold),Text=label,
  TextColor3=C3(ink),Font=bold,TextSize=18,AutoButtonColor=true}),8)
 return b
end
local function keyName()
 local k=Input.PreferredInput
 return k==Enum.PreferredInput.Touch and "Tap" or k==Enum.PreferredInput.Gamepad and "Press X" or "Press E"
end

-- Skill check ---------------------------------------------------------------------------------------------------
local Games={}
function Games.Skill(s)
 title.Text="FUSE BOX  •  SKILL CHECK"
 hint.Text=keyName().." (or SNAP) when the needle is inside the amber zone. 3 in a row."
 local ring=round(new("Frame",board,{AnchorPoint=V2(.5,.5),Position=U(0,130,0,110),Size=U(0,190,0,190),
  BackgroundColor3=C3("16262f")}),95)
 new("UIStroke",ring,{Color=C3(muted),Thickness=3,Transparency=.3})
 local zone=new("Frame",ring,{Name="Zone",BackgroundTransparency=1,Size=U(1,0,1,0)})
 local hand=new("Frame",ring,{Name="Hand",BackgroundTransparency=1,Size=U(1,0,1,0)})
 new("Frame",hand,{AnchorPoint=V2(.5,1),Position=U(.5,0,.5,0),Size=U(0,5,0,86),BackgroundColor3=C3(paper),BorderSizePixel=0})
 round(new("Frame",ring,{AnchorPoint=V2(.5,.5),Position=U(.5,0,.5,0),Size=U(0,16,0,16),BackgroundColor3=C3(paper)}),8)
 local pips={}
 for i=1,3 do
  pips[i]=round(new("Frame",board,{Position=U(0,270+(i-1)*44,0,40),Size=U(0,32,0,32),BackgroundColor3=C3(steel)}),16)
 end
 local snap=bigButton("SNAP",262,110,128,56)
 local angle,stage,from,width=math.random(0,359),1,0,0
 local speeds,widths={190,235,285},{56,44,34}
 local function place()
  for _,c in zone:GetChildren() do c:Destroy() end
  width=widths[stage]
  from=(angle+70+math.random()*190)%360
  -- The zone: short amber ticks on the rim.
  for k=0,width,4 do
   local a=math.rad(from+k)
   new("Frame",zone,{AnchorPoint=V2(.5,.5),Position=U(.5,math.sin(a)*86,.5,-math.cos(a)*86),Size=U(0,9,0,9),
    BackgroundColor3=C3(gold),BorderSizePixel=0,Rotation=from+k})
  end
 end
 place()
 local function press(down)
  if not down or s.done then return end
  local inside=((angle-from)%360)<=width
  if inside then
   pips[stage].BackgroundColor3=C3(teal)
   sound("miniTick","Skill")
   if stage==3 then done() return end
   stage+=1
   good("Good! "..(4-stage).." more")
   place()
  else
   fail("Missed the zone")
   place()
  end
 end
 bindAction(press)
 snap.Activated:Connect(function() press(true) end)
 local c=Run.RenderStepped:Connect(function(dt)
  if s.done then return end
  angle=(angle+speeds[stage]*dt)%360
  hand.Rotation=angle
 end)
 table.insert(s.cleanup,function() c:Disconnect() end)
end

-- Wire match ----------------------------------------------------------------------------------------------------
function Games.Wire(s)
 title.Text="FUSE BOX  •  WIRE MATCH"
 hint.Text="Tap a wire on the left, then the terminal with the same colour and symbol."
 local kinds={{"d8574a","▲"},{"4f8fe0","●"},{"f0c541","■"},{"58c27a","◆"}}
 local right={1,2,3,4}
 for i=4,2,-1 do local j=math.random(i) right[i],right[j]=right[j],right[i] end
 local left,terms,joined,picked={}, {}, 0, nil
 local lines=new("Frame",board,{BackgroundTransparency=1,Size=U(1,0,1,0),ZIndex=1})
 for i,k in kinds do
  local b=round(new("TextButton",board,{Position=U(0,10,0,8+(i-1)*52),Size=U(0,110,0,42),BackgroundColor3=C3(k[1]),
   Text=k[2],TextColor3=C3(ink),Font=bold,TextSize=24,AutoButtonColor=true,ZIndex=2}),6)
  left[i]=b
  b.Activated:Connect(function()
   if s.done or b:GetAttribute("Joined") then return end
   if picked then left[picked].BackgroundTransparency=0 end
   picked=i
   b.BackgroundTransparency=.45
   sound("miniTick","Pick")
   status.TextColor3=C3(muted)
   status.Text="Now tap the matching terminal"
  end)
 end
 for slot,i in right do
  local k=kinds[i]
  local b=round(new("TextButton",board,{Position=U(0,300,0,8+(slot-1)*52),Size=U(0,110,0,42),BackgroundColor3=C3("16262f"),
   Text=k[2],TextColor3=C3(k[1]),Font=bold,TextSize=24,AutoButtonColor=true,ZIndex=2}),6)
  new("UIStroke",b,{Color=C3(k[1]),Thickness=2})
  terms[slot]=b
  b.Activated:Connect(function()
   if s.done or b:GetAttribute("Joined") then return end
   if not picked then status.TextColor3=C3(muted) status.Text="Tap a wire on the left first" return end
   local from=left[picked]
   if picked==i then
    b:SetAttribute("Joined",true)
    from:SetAttribute("Joined",true)
    from.BackgroundTransparency=0
    b.BackgroundColor3=C3(k[1])
    b.TextColor3=C3(ink)
    -- Draw the wire between the two (board coordinates).
    local a=V2(120,8+(picked-1)*52+21)
    local z=V2(300,8+(slot-1)*52+21)
    local mid,len=(a+z)/2,(z-a).Magnitude
    new("Frame",lines,{AnchorPoint=V2(.5,.5),Position=U(0,mid.X,0,mid.Y),Size=U(0,len,0,6),BackgroundColor3=C3(k[1]),
     BorderSizePixel=0,Rotation=math.deg(math.atan2(z.Y-a.Y,z.X-a.X))})
    picked=nil
    joined+=1
    sound("miniTick","Wire")
    if joined==4 then done() else good(string.format("Connected  •  %d to go",4-joined)) end
   else
    from.BackgroundTransparency=0
    picked=nil
    fail("Wrong terminal")
   end
  end)
 end
 bindAction(function() end) -- E/Space do nothing here, but must not trigger prompts or jump.
end

-- Light sequence ------------------------------------------------------------------------------------------------
function Games.Sequence(s)
 title.Text="FUSE BOX  •  LIGHT SEQUENCE"
 hint.Text="Watch the lamps, then tap them in the same order (keys 1-4 work too)."
 local tints={"d8574a","4f8fe0","f0c541","58c27a"}
 local lamps={}
 local busy,want,got,roundNo=true,{},0,1
 local lengths={4,5}
 local function lit(i,on)
  local l=lamps[i]
  l.BackgroundColor3=on and C3(tints[i]) or C3(tints[i]):Lerp(C3(ink),.72)
 end
 local function play()
  busy=true
  got=0
  status.TextColor3=C3(muted)
  status.Text="Watch..."
  task.spawn(function()
   task.wait(.6)
   for _,i in want do
    if session~=s then return end
    lit(i,true) sound("miniTick","Lamp"..i)
    task.wait(.42)
    lit(i,false)
    task.wait(.17)
   end
   if session~=s then return end
   busy=false
   status.Text="Your turn: "..#want.." lamps"
  end)
 end
 local function newRound()
  want={}
  for n=1,lengths[roundNo] do
   local i
   repeat i=math.random(4) until n==1 or i~=want[n-1]
   want[n]=i
  end
  play()
 end
 local function tap(i)
  if busy or s.done then return end
  lit(i,true)
  task.delay(.15,function() if lamps[i].Parent then lit(i,false) end end)
  if want[got+1]==i then
   got+=1
   sound("miniTick","Lamp"..i)
   if got==#want then
    if roundNo==#lengths then done() return end
    roundNo+=1
    busy=true
    good("Good! One more, a bit longer")
    task.delay(.5,function() if session==s then newRound() end end)
   end
  else
   busy=true
   fail("Wrong lamp  •  Watch again")
   task.delay(.5,function() if session==s then play() end end)
  end
 end
 for i=1,4 do
  local b=round(new("TextButton",board,{Position=U(0,12+(i-1)*102,0,40),Size=U(0,90,0,120),Text=tostring(i),
   TextColor3=C3(ink),Font=bold,TextSize=26,AutoButtonColor=false}),10)
  lamps[i]=b
  lit(i,false)
  b.Activated:Connect(function() tap(i) end)
 end
 local keys={[Enum.KeyCode.One]=1,[Enum.KeyCode.Two]=2,[Enum.KeyCode.Three]=3,[Enum.KeyCode.Four]=4,
  [Enum.KeyCode.KeypadOne]=1,[Enum.KeyCode.KeypadTwo]=2,[Enum.KeyCode.KeypadThree]=3,[Enum.KeyCode.KeypadFour]=4}
 local c=Input.InputBegan:Connect(function(io)
  local i=keys[io.KeyCode]
  if i then tap(i) end
 end)
 table.insert(s.cleanup,function() c:Disconnect() end)
 bindAction(function() end)
 newRound()
end

-- Hold steady ---------------------------------------------------------------------------------------------------
function Games.Hold(s)
 title.Text="FUSE BOX  •  HOLD STEADY"
 hint.Text="Hold "..(keyName()=="Tap" and "the button" or (keyName():gsub("Press ","")).." or the button").." to raise the needle. Keep it in the green band for 5 s. Too high overloads it."
 local gauge=round(new("Frame",board,{Position=U(0,40,0,6),Size=U(0,70,0,208),BackgroundColor3=C3("16262f")}),8)
 new("UIStroke",gauge,{Color=C3(muted),Thickness=2,Transparency=.3})
 local band=new("Frame",gauge,{AnchorPoint=V2(0,.5),Size=U(1,0,.26,0),BackgroundColor3=C3("2f8f5e"),BorderSizePixel=0})
 new("Frame",gauge,{Position=U(0,0,0,0),Size=U(1,0,0,10),BackgroundColor3=C3(alert),BorderSizePixel=0})
 local needle=new("Frame",gauge,{AnchorPoint=V2(.5,.5),Size=U(1,14,0,6),BackgroundColor3=C3(paper),BorderSizePixel=0})
 local bar=round(new("Frame",board,{Position=U(0,140,0,20),Size=U(0,250,0,18),BackgroundColor3=C3(steel)}),6)
 local fill=round(new("Frame",bar,{Size=U(0,0,1,0),BackgroundColor3=C3(teal),BorderSizePixel=0}),6)
 local push=bigButton("HOLD",160,90,210,90)
 local level,vel,held,progress,clockT=.25,0,false,0,math.random()*6
 local need=5
 local function set(v) held=v end
 bindAction(set)
 push.MouseButton1Down:Connect(function() set(true) end)
 push.MouseButton1Up:Connect(function() set(false) end)
 push.MouseLeave:Connect(function() if not Input.TouchEnabled then set(false) end end)
 local touchEnd=Input.TouchEnded:Connect(function() set(false) end)
 local c=Run.RenderStepped:Connect(function(dt)
  if s.done then return end
  dt=math.min(dt,.05)
  clockT+=dt
  -- The band wanders, and the needle has a mind of its own.
  local centre=.55+.17*math.sin(clockT*.9)+.06*math.sin(clockT*2.3)
  local half=.13
  band.Position=U(0,0,1-centre,0)
  local gust=.55*math.sin(clockT*3.1)+.35*math.sin(clockT*5.7+1)
  vel+=((held and 1.75 or -1.35)+gust*.6)*dt
  vel=math.clamp(vel,-.75,.75)
  level+=vel*dt
  if level<=0 then level,vel=0,0 end
  if level>=1 then
   level,vel,progress=.3,0,0
   fail("Overload! The needle hit the top")
  end
  needle.Position=U(.5,0,1-level,0)
  local inside=math.abs(level-centre)<=half
  needle.BackgroundColor3=inside and C3(teal) or C3(paper)
  if inside then progress+=dt else progress=math.max(0,progress-dt*.35) end
  fill.Size=U(math.clamp(progress/need,0,1),0,1,0)
  if progress>=need then done() end
 end)
 table.insert(s.cleanup,function() c:Disconnect() touchEnd:Disconnect() end)
end

-- Open / close --------------------------------------------------------------------------------------------------
local function open(part,kind,id,training)
 if session then close() end
 local g=Games[kind]
 if not g or typeof(part)~="Instance" then if not training then signal:FireServer("Fuse","Cancel",id) end return end
 clearBoard()
 fit()
 status.Text=""
 status.TextColor3=C3(muted)
 local s={part=part,kind=kind,id=id,done=false,practice=training==true,started=os.clock(),cleanup={}}
 session=s
 me:SetAttribute("FuseOpen",kind)
 me:SetAttribute("FuseId",id)
 gui.Enabled=true
 nextButton.Visible=s.practice
 status.Size=U(0,s.practice and 166 or 280,0,40)
 panel.Position=U(.5,0,.56,0)
 Tween:Create(panel,TweenInfo.new(.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=U(.5,0,.52,0)}):Play()
 sound("miniTick","Open")
 Actions:BindActionAtPriority("FuseBack",function(_,state)
  if state==Enum.UserInputState.Begin then close() end
  return Enum.ContextActionResult.Sink
 end,false,3000,Enum.KeyCode.Backspace,Enum.KeyCode.ButtonB)
 g(s)
 if s.practice then
  title.Text=title.Text:gsub("FUSE BOX","TRAINING")
  Actions:BindActionAtPriority("FuseNext",function(_,state)
   if state==Enum.UserInputState.Begin then practice.next() end
   return Enum.ContextActionResult.Sink
  end,false,3000,Enum.KeyCode.N,Enum.KeyCode.ButtonY)
 end
 -- Walk off, go down, hide or the night ends: the game closes.
 local watch=Run.Heartbeat:Connect(function()
  if session~=s then return end
  local r=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
  if shake>0 then
   shake=math.max(0,shake-1/60)
   panel.Rotation=math.sin(os.clock()*60)*shake*6
  else panel.Rotation=0 end
  if s.practice then
   if not r or not practice.allowed() or not part.Parent or (r.Position-part.Position).Magnitude>13 then close() end
   return
  end
  if not r or me:GetAttribute("Status")~="Playing" or me:GetAttribute("Hiding") or night:GetAttribute("Phase")~="Night"
   or not part.Parent or (s.done==false and part:GetAttribute("Mode")~="Ready")
   or (r.Position-part.Position).Magnitude>12 then
   close()
  end
 end)
 table.insert(s.cleanup,function() watch:Disconnect() panel.Rotation=0 end)
end
back.Activated:Connect(function() close() end)
nextButton.Activated:Connect(function() practice.next() end)
-- Tests (and other local scripts) can ask for the next training puzzle: gui.Next:Fire().
new("BindableEvent",gui,{Name="Next"}).Event:Connect(function() if session and session.practice then practice.next() end end)

-- Sparks on a fuse box: everyone nearby sees and hears it.
local function spark(part)
 if typeof(part)~="Instance" or not part:IsA("BasePart") then return end
 sound("spark",part)
 local at=Instance.new("Attachment")
 at.Position=Vector3.new(0,.4,-part.Size.Z/2-.1)
 at.Parent=part
 local e=new("ParticleEmitter",at,{Enabled=false,Color=ColorSequence.new(C3("fff4c8"),C3("ffb04a")),LightEmission=1,
  LightInfluence=0,Size=NumberSequence.new(.16,0),Lifetime=NumberRange.new(.18,.5),Speed=NumberRange.new(14,26),
  SpreadAngle=Vector2.new(70,70),Acceleration=Vector3.new(0,-40,0),Drag=2,Texture="rbxasset://textures/particles/sparkles_main.dds"})
 local l=new("PointLight",at,{Color=C3("ffd89a"),Range=14,Brightness=5,Shadows=false})
 e:Emit(34)
 task.delay(.12,function() l.Brightness=1.5 e:Emit(12) end)
 task.delay(.3,function() l.Enabled=false end)
 game:GetService("Debris"):AddItem(at,1.4)
end

signal.OnClientEvent:Connect(function(kind,a,b,c)
 if kind=="Fuse" then open(a,b,c)
 elseif kind=="FuseEnd" then if session and session.id==a then close("Server") end
 elseif kind=="Spark" then spark(a)
 elseif kind=="Bolt" then sound("bolt",a,b)
 end
end)
-- The training box -----------------------------------------------------------------------------------------------
function practice.allowed()
 return (me:GetAttribute("InDepot")==true or night:GetAttribute("Phase")=="Lobby") and not me:GetAttribute("Departing")
  and not me:GetAttribute("BusFilm")
end
-- A small local shower from the middle switch; nobody else sees it.
function practice.spark(part)
 local at=new("Attachment",part,{Position=Vector3.new(0,.4,part.Size.Z/2+.5)})
 local e=new("ParticleEmitter",at,{Enabled=false,Color=ColorSequence.new(C3("fff4c8"),C3("ffb04a")),LightEmission=1,LightInfluence=0,
  Size=NumberSequence.new(.13,0),Lifetime=NumberRange.new(.18,.45),Speed=NumberRange.new(8,17),SpreadAngle=Vector2.new(60,60),
  Acceleration=Vector3.new(0,-40,0),Drag=2,EmissionDirection=Enum.NormalId.Back,Texture="rbxasset://textures/particles/sparkles_main.dds"})
 e:Emit(18)
 game:GetService("Debris"):AddItem(at,1)
end
function practice.next()
 local part=practice.part
 if not part or not practice.allowed() then return end
 practice.turn=practice.turn%#practice.order+1
 if session then close("Done") end
 open(part,practice.order[practice.turn],nil,true)
end
task.spawn(function()
 local town=workspace:WaitForChild("Briar Glen")
 local lobby=town:WaitForChild("Lobby")
 -- The lobby is Persistent but may still be arriving; a place without the training box simply never gets here.
 local part=lobby:FindFirstChild("Practice") or lobby:WaitForChild("Practice",60)
 local prompt=part and part:WaitForChild("Use",20)
 if not prompt or not prompt:IsA("ProximityPrompt") then return end
 practice.part=part
 prompt.Triggered:Connect(function(p)
  if (p==nil or p==me) and not session and practice.allowed() then practice.next() end
 end)
end)
local cam=workspace.CurrentCamera
if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
