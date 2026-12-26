-- Supplies on the client: swings the fronts of searched furniture, shows what you carry (a small row on the left, clear
-- of the HUD and the thumbstick), lights flares. R, D-pad right or a tap on the flare uses it. Server: Supplies.server.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Tween=game:GetService("TweenService")
local Storage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local remote=night:WaitForChild("Supply",60)
if not remote then return end
local C,U,hex=CFrame.new,UDim2.new,Color3.fromHex
local now=function() return workspace:GetServerTimeNow() end
local function near(pos,limit)
 local cam=workspace.CurrentCamera
 return cam and (cam.CFrame.Position-pos).Magnitude<limit
end
-- A library clip cut to `life` seconds.
local function clip(parent,name,gain,speed,life,own)
 local s=Score.play(name,parent,gain,speed,own)
 if not s then return end
 task.delay(life,function()
  if not s.Parent then return end
  Tween:Create(s,TweenInfo.new(.15),{Volume=0}):Play()
  task.delay(.2,function() s:Destroy() end)
 end)
end
-- Furniture --------------------------------------------------------------------------------------------------
local moving={}
local noises={
 Drawer={{0,"DoorCreak",.36,1.75,.3},{.04,"Rustle",.42,1.3,.45},{.3,"Click",.4,.8,.15}},
 Fridge={{0,"DoorOpen",.42,1.4,.25},{.12,"DoorCreak",.3,1.1,.5},{.34,"Keys",.3,.72,.35}},
 Cabinet={{0,"Click",.35,1.1,.12},{.05,"DoorCreak",.6,1.25,.6},{.4,"Rustle",.35,1.1,.4}},
}
local function furnish(model)
 local front=model:WaitForChild("Front",30)
 local handle=front and front:WaitForChild("Handle",30)
 if not handle then return end
 -- The server never moves a front, so this is always its shut pose.
 local home=front:GetPivot()
 local kind=model:GetAttribute("Kind")
 local drawer=kind=="Drawer"
 local shown=0
 local function pose(f)
  shown=f
  front:PivotTo(home*(if drawer then C(0,0,1.15*f) else CFrame.Angles(0,-math.rad(95)*f,0)))
 end
 local function changed()
  local goal=model:GetAttribute("Open")==true and 1 or 0
  if goal==shown and not moving[model] then return end
  if goal==0 or night:GetAttribute("Phase")~="Night" or not near(home.Position,110) then
   moving[model]=nil
   pose(goal)
   return
  end
  moving[model]={t=0,from=shown,time=drawer and .42 or .72,pose=pose}
  if near(home.Position,55) then
   for _,n in noises[kind] or noises.Cabinet do task.delay(n[1],clip,handle,n[2],n[3],n[4],n[5]) end
  end
 end
 model:GetAttributeChangedSignal("Open"):Connect(changed)
 changed()
end
Run.PreRender:Connect(function(dt)
 for model,m in moving do
  m.t+=dt
  local x=math.min(1,m.t/m.time)
  -- Out fast, a touch past the end, then settles.
  local f=1-(1-x)^3+.05*math.sin(math.pi*x)*x
  if x>=1 then moving[model]=nil f=1 end
  m.pose(m.from+(1-m.from)*f)
 end
end)
task.spawn(function()
 local folder=workspace:WaitForChild("Briar Glen"):WaitForChild("Searchables",60)
 if not folder then return end
 folder.ChildAdded:Connect(function(m) if m:IsA("Model") then furnish(m) end end)
 for _,m in folder:GetChildren() do if m:IsA("Model") then task.spawn(furnish,m) end end
end)
-- What you carry ---------------------------------------------------------------------------------------------
local ink,paper,gold,teal,alert="101e26","fff2d9","ffc273","7de6c6","ff947e"
local bold,plain=Enum.Font.GothamBold,Enum.Font.GothamMedium
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBusSupplies",ResetOnSpawn=false,DisplayOrder=7,
 Enabled=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local tray=new("Frame",gui,{Name="Tray",BackgroundTransparency=1,Position=U(0,16,0,12),Size=U(0,250,0,112)})
local scale=new("UIScale",tray,{Scale=1})
local row=new("Frame",tray,{Name="Row",BackgroundTransparency=1,Size=U(1,0,0,52)})
new("UIListLayout",row,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local chips={}
for i,item in {{"Flare","🧨"},{"Cell","🔋"},{"Thermos","☕"}} do
 local button=item[1]=="Flare"
 local chip=new(button and "TextButton" or "TextLabel",row,{Name=item[1],LayoutOrder=i,Size=U(0,52,0,52),BorderSizePixel=0,
  BackgroundColor3=hex(ink),BackgroundTransparency=.15,Text=item[2],TextSize=24,Font=plain,TextColor3=hex(paper),Visible=false})
 if button then chip.Selectable=false chip.AutoButtonColor=true end
 new("UICorner",chip,{CornerRadius=UDim.new(0,8)})
 local edge=new("UIStroke",chip,{Color=hex(gold),Thickness=2,Transparency=button and .35 or 1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
 local count=new("TextLabel",chip,{Name="Count",BackgroundTransparency=1,Position=U(1,-22,1,-18),Size=U(0,18,0,14),Text="",
  Font=bold,TextSize=12,TextColor3=hex(gold),TextXAlignment=Enum.TextXAlignment.Right})
 local key=new("TextLabel",chip,{Name="Key",BackgroundTransparency=1,Position=U(0,5,0,3),Size=U(0,24,0,12),Text="",
  Font=bold,TextSize=11,TextColor3=hex(teal),TextXAlignment=Enum.TextXAlignment.Left})
 chips[item[1]]={frame=chip,count=count,key=key,edge=edge,rest=button and .35 or 1}
end
local card=new("Frame",tray,{Name="Card",BackgroundColor3=hex(ink),BackgroundTransparency=.12,BorderSizePixel=0,
 Position=U(0,0,0,58),Size=U(1,0,0,54),Visible=false})
new("UICorner",card,{CornerRadius=UDim.new(0,8)})
local function line(name,y,h,font,size,tint)
 return new("TextLabel",card,{Name=name,BackgroundTransparency=1,Position=U(0,10,0,y),Size=U(1,-20,0,h),Text="",Font=font,
  TextSize=size,TextColor3=hex(tint),TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true})
end
local title,body=line("Title",6,14,bold,12,gold),line("Body",21,30,plain,12,paper)
new("UITextSizeConstraint",body,{MaxTextSize=12,MinTextSize=9})
body.TextScaled=true
local message,left=nil,0
local function say(head,text,seconds,tint)
 message={head,text}
 left=seconds
 title.Text,body.Text,title.TextColor3=head,text,hex(tint or gold)
end
local function useKey()
 local kind=Input.PreferredInput
 return kind==Enum.PreferredInput.Touch and "Tap it" or kind==Enum.PreferredInput.Gamepad and "D-pad right" or "Press R"
end
local names={Cell="SPARE CELL",Thermos="WARM THERMOS",Flare="ROAD FLARE",Walkie="WALKIE-TALKIE"}
local function about(kind)
 if kind=="Cell" then return "Slots into your flashlight by itself when it runs low." end
 if kind=="Thermos" then return "You drink it when you're out of breath. Full stamina, once." end
 if kind=="Flare" then return useKey().." to light it. He can't take you for 10 seconds." end
 return "Every other walkie in town can hear you."
end
local function pulse(kind)
 local chip=chips[kind]
 if not chip then return end
 chip.edge.Transparency=0
 Tween:Create(chip.edge,TweenInfo.new(1.2),{Transparency=chip.rest}):Play()
end
remote.OnClientEvent:Connect(function(what,kind,where)
 gui:SetAttribute("LastSupply",what..":"..tostring(kind or ""))
 if what=="Start" then
  say("YOU START WITH  •  "..names[kind],about(kind),9)
 elseif what=="Found" then
  say("FOUND  •  "..names[kind],about(kind),6)
  clip(SoundService,"Rustle",.5,1.25,.4,true)
 elseif what=="Used" then
  say(names[kind].." USED",kind=="Cell" and "Your flashlight steadies." or "Your breath comes back.",3,teal)
  clip(SoundService,kind=="Cell" and "Torch" or "Exhale",.7,1.1,.7,true)
 elseif what=="Clue" then
  say("A SCRAP OF PAPER","\"The "..tostring(kind).." key is "..tostring(where)..".\"",9)
  clip(SoundService,"Rustle",.55,1.6,.5,true)
 elseif what=="None" then
  say("EMPTY","Only dust and an old bus ticket.",3,paper)
 elseif what=="Full" then
  say("YOUR POCKET IS FULL","The "..names[kind]:lower().." stays here. Come back or leave it for a friend.",5)
 elseif what=="Fail" then
  say("NOT NOW","Save it. You're safe for the moment.",3,alert)
  return
 end
 pulse(kind)
end)
local function burning(p) return (p:GetAttribute("FlareUntil") or 0)-now() end
local function ready()
 return gui.Enabled and me:GetAttribute("Status")=="Playing" and (me:GetAttribute("SupplyFlare") or 0)>0 and burning(me)<=0
  and not me:GetAttribute("Hiding")
end
local function light() if ready() then remote:FireServer("Flare") end end
chips.Flare.frame.Activated:Connect(light)
Input.InputBegan:Connect(function(k,processed)
 if not processed and (k.KeyCode==Enum.KeyCode.R or k.KeyCode==Enum.KeyCode.DPadRight) then light() end
end)
-- Keep clear of the main HUD: below the objective card or the chat window, left of the status panels.
local function arrange(hud,screen)
 local size=screen.AbsoluteSize
 local s=math.clamp(math.min(size.X/790,size.Y/480),.8,1.14)
 local top,right=12,size.X-16
 for _,name in {"District","Status","Pack","Settings","NoteButton"} do
  local o=screen:FindFirstChild(name)
  if o and o.Visible then right=math.min(right,o.AbsolutePosition.X-12) end
 end
 local width=math.clamp((right-16)/s,150,250)
 local chat=hud:GetAttribute("ChatZone")
 if typeof(chat)=="Vector2" and chat.Y>0 then top=chat.Y+8 end
 local goal=screen:FindFirstChild("Goal")
 if goal and goal.Visible and hud:GetAttribute("GoalTop")==true then
  local a=goal.AbsolutePosition
  if a.X<16+width*s then top=math.max(top,a.Y-screen.AbsolutePosition.Y+goal.AbsoluteSize.Y+8) end
 end
 -- The first-night prompt (FirstNight.client) keeps its place; the row steps below it.
 local guide=me.PlayerGui:FindFirstChild("LastBusGuide")
 if guide and guide.Enabled then
  local a=guide.Prompt.AbsolutePosition-screen.AbsolutePosition
  local bottom=a.Y+guide.Prompt.AbsoluteSize.Y
  if a.X<24+width*s and a.Y<top+112*s and bottom>top-8 then top=bottom+8 end
 end
 scale.Scale=s
 tray.Size=U(0,width,0,112)
 tray.Position=U(0,16,0,top)
end
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.1 then return end
 local passed=elapsed
 elapsed=0
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local screen=hud and hud:FindFirstChild("Root")
 local status=me:GetAttribute("Status")
 local on=screen~=nil and night:GetAttribute("Phase")=="Night" and (status=="Playing" or status=="Down") and me:GetAttribute("Role")~="Keeper"
  and not me:GetAttribute("InDepot") and not me:GetAttribute("FuseOpen")
 if night:GetAttribute("Phase")~="Night" then message=nil end
 local map=on and screen:FindFirstChild("Map")
 gui.Enabled=on and not (map and map.Visible)
 if not gui.Enabled then return end
 arrange(hud,screen)
 local glow=burning(me)
 for kind,chip in chips do
  local n=me:GetAttribute("Supply"..kind) or 0
  local lit=kind=="Flare" and glow>0
  chip.frame.Visible=n>0 or lit
  chip.count.Text=lit and math.ceil(glow).."s" or n>1 and "×"..n or ""
  if kind=="Flare" then
   local input=Input.PreferredInput
   chip.key.Text=(lit or input==Enum.PreferredInput.Touch) and "" or input==Enum.PreferredInput.Gamepad and "▶" or "R"
   chip.frame.BackgroundColor3=hex(lit and "7a2a1c" or ink)
  end
 end
 -- The how-to-win paper covers the screen at the start of a night; the card waits for it to close.
 if message and not hud:GetAttribute("PaperOpen") then
  left-=passed
  if left<=0 then message=nil end
 end
 card.Visible=message~=nil
end)
-- Lit flares, on whoever carries one --------------------------------------------------------------------------
local red=Color3.fromRGB(255,74,44)
local function burn(p)
 local seconds=burning(p)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 if seconds<=.2 or not root then return end
 local low=me:GetAttribute("LowQuality")
 local point=new("Attachment",root,{Name="Flare",Position=Vector3.new(1.1,.4,-1)})
 local lamp=new("PointLight",point,{Color=red,Range=low and 17 or 25,Brightness=0,Shadows=false})
 local sparks=new("ParticleEmitter",point,{Texture="rbxasset://textures/particles/sparkles_main.dds",Color=ColorSequence.new(red),
  LightEmission=.9,LightInfluence=0,Rate=low and 9 or 32,Speed=NumberRange.new(3,7),SpreadAngle=Vector2.new(50,50),
  Acceleration=Vector3.new(0,-16,0),Lifetime=NumberRange.new(.2,.5),Size=NumberSequence.new(.13,.02)})
 clip(point,"ValleyArc",.55,1.5,.5)
 clip(point,"RadioStatic",.5,1.7,math.min(seconds,3))
 local connection
 connection=Run.Heartbeat:Connect(function()
  local t=burning(p)
  if t<=0 or not point:IsDescendantOf(workspace) or night:GetAttribute("Phase")~="Night" then
   connection:Disconnect()
   point:Destroy()
   return
  end
  local shake=me:GetAttribute("ReduceFlicker") and 1 or .88+.12*math.noise(t*9)
  lamp.Brightness=3.1*shake*math.clamp(t/1.5,0,1)
  sparks.Enabled=t>.6
 end)
end
local function watch(p) p:GetAttributeChangedSignal("FlareUntil"):Connect(function() burn(p) end) burn(p) end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end
