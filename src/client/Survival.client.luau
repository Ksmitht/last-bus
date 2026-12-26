-- The quick kit. Inputs request actions only. Counts, thrown paths, camera views, hits and passages come from the server.
local Players=game:GetService("Players")
local Rep=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Prompts=game:GetService("ProximityPromptService")
local Gui=game:GetService("GuiService")
local Tween=game:GetService("TweenService")
local me=Players.LocalPlayer
local night=Rep:WaitForChild("Night")
local remote=night:WaitForChild("Survival")
local art=Rep:WaitForChild("ExpansionArt")
local Score=require(Rep:WaitForChild("Score"))
local gui=me:WaitForChild("PlayerGui")
local C,V,A,U,hex=CFrame.new,Vector3.new,CFrame.Angles,UDim2.new,Color3.fromHex
local function attr(k) return me:GetAttribute(k) end
local function now() return workspace:GetServerTimeNow() end
local function gentle() return attr("ReduceFlicker") or Gui.ReducedMotionEnabled end
local function new(kind,parent,t)
 local o=Instance.new(kind)
 for k,v in t do o[k]=v end
 o.Parent=parent
 return o
end
local ink,teal,gold=hex("101e26"),hex("85edcf"),hex("ffca80")
local ui=new("ScreenGui",gui,{Name="LastBusSurvival",DisplayOrder=8,ResetOnSpawn=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local veil=new("ScreenGui",gui,{Name="LastBusPassage",DisplayOrder=18,ResetOnSpawn=false,IgnoreGuiInset=true})
local wash=new("Frame",veil,{Name="Exposure",Size=U(1,0,1,0),BorderSizePixel=0,BackgroundColor3=hex("ffeed6"),BackgroundTransparency=1})
local dark=new("Frame",veil,{Name="Duct",Size=U(1,0,1,0),BorderSizePixel=0,BackgroundColor3=hex("050b0f"),Visible=false})
local function label(parent,name,size,pos,color)
 return new("TextLabel",parent,{Name=name,Position=pos,Size=size,Text="",TextColor3=color,Font=Enum.Font.Code,BackgroundTransparency=1,TextSize=15})
end
local ventText=label(dark,"Crawl",U(0,220,0,24),U(.5,-110,.6,0),teal)
ventText.Text="CRAWLING THROUGH DUCT"
local meter=new("Frame",dark,{Name="Distance",Position=U(.5,-100,.6,28),BorderSizePixel=0,BackgroundColor3=teal})
local monitor=new("Frame",ui,{Name="CCTV",Size=U(1,0,1,0),Visible=false,BorderSizePixel=0,BackgroundColor3=hex("093f3b"),BackgroundTransparency=.79})
for i=0,50 do
 new("Frame",monitor,{Name="Line",Position=U(0,0,i/51,0),Size=U(1,0,0,1),BackgroundColor3=ink,BorderSizePixel=0,BackgroundTransparency=.82})
end
local feedText=label(monitor,"Channel",U(1,-32,0,38),U(0,16,0,14),teal)
feedText.TextXAlignment=Enum.TextXAlignment.Right
feedText.TextSize=18
feedText.TextStrokeTransparency=.1
local tray=new("Frame",ui,{Name="Kit",BackgroundTransparency=1,Size=U(0,183,0,45),Visible=false})
local scale=new("UIScale",tray,{})
local function button(name,x,w,color)
 local o=new("TextButton",tray,{Name=name,Size=U(0,w,1,0),Position=U(0,x,0,0),BackgroundTransparency=.09,
  BackgroundColor3=ink,BorderSizePixel=0,Text="",TextColor3=color,TextSize=14,Selectable=false,Font=Enum.Font.GothamBold})
 new("UICorner",o,{CornerRadius=UDim.new(0,8)})
 new("UIStroke",o,{Color=color,Transparency=.48,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
 return o
end
local swap=button("Swap",0,63,teal)
local use=button("Use",69,114,gold)
local list={"Bottle","Camera","Trap"}
local names={Bottle="Bottle",Camera="Flash",Trap="Tripwire"}
local choice,feeds,channel,duct,view=1,nil,1,nil,nil
local carryPrompts={}
Prompts.PromptShown:Connect(function(p)
 if p.Name=="Carry" then carryPrompts[p]=true end
end)
Prompts.PromptHidden:Connect(function(p) carryPrompts[p]=nil end)
local function showArea(pos)
 if workspace.StreamingEnabled then
  task.spawn(function() pcall(me.RequestStreamAroundAsync,me,pos,3) end)
 end
end
local function channelChange()
 if not feeds or #feeds==0 then return end
 local f=feeds[channel]
 showArea(f.view.Position)
 feedText.Text=string.format("● LIVE    CAM %02d    %s",channel,string.upper(f.name or "Briar Glen"))
 monitor:SetAttribute("Channel",channel)
end
local function selectItem(from)
 for n=0,#list-1 do
  local index=(from+n-1)%#list+1
  if (attr("Tool"..list[index]) or 0)>0 then choice=index return true end
 end
 return false
end
local function mode()
 if night:GetAttribute("Phase")~="Night" or attr("InDepot") or attr("Role")=="Keeper" or attr("FuseOpen") or attr("Venting") then return end
 if attr("SecurityFeed") and feeds then return "Feeds" end
 local hud=gui:FindFirstChild("LastBus")
 local screen=hud and hud:FindFirstChild("Root")
 if not screen or hud:GetAttribute("PaperOpen") then return end
 local map=screen:FindFirstChild("Map")
 if map and map.Visible then return end
 if attr("Carrying") or attr("CarriedBy") then return "Drop" end
 if attr("Status")~="Playing" or attr("ToolBottle")==nil or (attr("FieldRoom") or "")~="" or (attr("FieldUse") or "")~="" then return end
 if attr("Hiding") then return "Breath" end
 if selectItem(choice) then return "Tools" end
 return nil
end
local function act(nextItem)
 local state=mode()
 if state=="Feeds" then
  if nextItem then channel=channel%#feeds+1 channelChange() else remote:FireServer("Exit") end
 elseif state=="Tools" then
  if nextItem then selectItem(choice+1)
  else remote:FireServer(list[choice],workspace.CurrentCamera.CFrame.LookVector) end
 elseif state and not nextItem then remote:FireServer(state) end
end
swap.Activated:Connect(function() act(true) end)
use.Activated:Connect(function() act(false) end)
local K=Enum.KeyCode
Input.InputBegan:Connect(function(key,processed)
 if processed or Input:GetFocusedTextBox() then return end
 local code=key.KeyCode
 if code==K.B or code==K.ButtonL2 or (code==K.E and attr("SecurityFeed")) then act(true)
 elseif code==K.ButtonR2 then
  -- A rescue prompt owns this trigger while it is on screen.
  if not next(carryPrompts) or attr("Carrying") or attr("CarriedBy") then act(false) end
 elseif code==K.H and (attr("Carrying") or attr("CarriedBy")) then act(false)
 elseif code==K.T then act(false) end
end)
-- Fit the two controls around the main HUD, the field chips and the supply card. Preserve the centre for aiming.
local function place(state)
 local size,origin=ui.AbsoluteSize,ui.AbsolutePosition
 local s=math.clamp(math.min(size.X/800,size.Y/500),.79,1.1)
 scale.Scale=s
 local w,h=183*s,45*s
 if state=="Feeds" then tray.Position=U(.5,-w/2,1,-h-18) return end
 local hud=gui.LastBus
 local obstacles={}
 local function block(x,y,bw,bh) table.insert(obstacles,{x-5,y-5,x+bw+5,y+bh+5}) end
 local function panel(o)
  if not o or not o.Visible then return end
  local p=o.AbsolutePosition-origin
  block(p.X,p.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
 end
 for _,name in {"Goal","District","Status","Pack","Settings","NoteButton","Buttons","Toast","Stamina"} do
  panel(hud.Root:FindFirstChild(name))
 end
 local supplies=gui:FindFirstChild("LastBusSupplies")
 local field=gui:FindFirstChild("LastBusField")
 local guide=gui:FindFirstChild("LastBusGuide") -- the first-night prompt
 if guide and guide.Enabled then panel(guide.Prompt) end
 if supplies and supplies.Enabled then panel(supplies:FindFirstChild("Tray")) end
 if field and field.Enabled then
  local row=field:FindFirstChild("Row")
  if row then for _,o in row:GetChildren() do if o:IsA("GuiObject") then panel(o) end end end
 end
 local chat=hud:GetAttribute("ChatZone")
 if chat then block(0,0,chat.X,chat.Y) end
 block(size.X/2-55,size.Y/2-42,110,84)
 if Input.PreferredInput==Enum.PreferredInput.Touch then block(0,size.Y-110,125,110) block(size.X-110,size.Y-105,110,105) end
 local best,bx,by=math.huge,12,12
 local function consider(x,y)
  x=math.clamp(x,8,math.max(8,size.X-w-8))
  y=math.clamp(y,8,math.max(8,size.Y-h-8))
  local cost=(size.X-x)*.01+(size.Y-y)*.02
  for _,b in obstacles do
   cost+=math.max(0,math.min(x+w,b[3])-math.max(x,b[1]))*math.max(0,math.min(y+h,b[4])-math.max(y,b[2]))
  end
  if cost<best then best,bx,by=cost,x,y end
 end
 for _,b in obstacles do
  consider(size.X-w-16,b[2]-h) consider(size.X-w-16,b[4])
  consider(b[1]-w,b[2]+5) consider(b[3],b[2]+5)
  consider(16,b[4]) consider(16,b[2]-h)
 end
 tray.Position=U(0,bx,0,by)
end
local function refresh()
 local state=mode()
 tray.Visible=state~=nil
 if not state then return end
 place(state)
 local pad=Input.PreferredInput==Enum.PreferredInput.Gamepad
 local touch=Input.PreferredInput==Enum.PreferredInput.Touch
 local key=touch and "" or pad and "RT  " or state=="Drop" and "H  " or "T  "
 swap.Visible=state=="Tools" or state=="Feeds"
 swap.Text=(touch and "" or pad and "LT " or "B ")..(state=="Feeds" and "Cam" or "Swap")
 if state=="Tools" then
  local id=list[choice]
  use.Text=key..names[id].." ×"..attr("Tool"..id)
 elseif state=="Breath" then
  local ready=math.ceil((attr("BreathReady") or 0)-now())
  if attr("HoldingBreath") then use.Text=key.."Exhale "..math.max(0,math.ceil((attr("BreathUntil") or 0)-now()))
  elseif ready>0 then use.Text="Breathe  "..ready.."s"
  else use.Text=key.."Hold breath" end
 elseif state=="Drop" then use.Text=key.."Put down"
 else use.Text=key.."Exit feed" end
end
-- For thrown and held props, render only the path or pose. The server resolves the impact and stun.
local flights={}
local function play(name,pos,gain,pitch) Score.play(name,Score.at(pos,4),gain,pitch) end
local function photo(pos,p)
 if (workspace.CurrentCamera.CFrame.Position-pos).Magnitude>85 then return end
 play("Click",pos,1.1,1.24)
 local point=Score.at(pos,.32)
 local light=new("PointLight",point,{Color=hex("fff1db"),Range=24,Brightness=gentle() and .6 or 4,Shadows=true})
 Tween:Create(light,TweenInfo.new(.24),{Brightness=0}):Play()
 if p==me then
  wash.BackgroundTransparency=gentle() and .94 or .66
  Tween:Create(wash,TweenInfo.new(.25),{BackgroundTransparency=1}):Play()
  local prop=art.Camera:Clone()
  table.insert(flights,{model=prop,held=true,at=os.clock()})
 end
end
local function trip(pos)
 play("Breaker",pos,1.2,1.4)
 local point=Score.at(pos,4)
 local pin=new("BillboardGui",gui,{Adornee=point,AlwaysOnTop=true,Size=U(0,126,0,28),StudsOffset=V(0,4,0),Name="Trip"})
 local line=label(pin,"Tripwire",U(1,0,1,0),U(),gold)
 line.Text="!  TRIPWIRE"
 line.BackgroundColor3=ink
 line.BackgroundTransparency=.18
 task.delay(3.5,function() pin:Destroy() end)
end
remote.OnClientEvent:Connect(function(kind,a,b,c)
 if me:GetAttribute("InDepot") then return end
 if kind=="Feeds" then
  feeds,channel=a,1
  channelChange()
 elseif kind=="Duct" then
  showArea(b)
  duct={front=a,finish=c}
  play("DoorCreak",a.Position,.7,.83)
 elseif kind=="Throw" then
  if (workspace.CurrentCamera.CFrame.Position-a[1]).Magnitude>160 then return end
  local prop=art.Bottle:Clone()
  table.insert(flights,{model=prop,path=a,step=b,at=os.clock()})
  play("Whoosh",a[1],.55,1.1)
 elseif kind=="Photo" then photo(a,b)
 elseif kind=="Trip" then trip(a)
 elseif kind=="Shatter" then
  play("GlassTap2",a,1,1.32)
  play("ValleySnap",a,.75,1.14)
 elseif kind=="Break" then
  play("DoorShut",a,1,.82)
  play("ValleySnap",a,.9,.74)
 end
end)
local function updateProps(cam)
 for i=#flights,1,-1 do
  local f=flights[i]
  local t=os.clock()-f.at
  local cf
  if f.held then
   if t<.35 then cf=cam.CFrame*C(.36,-.43-t*t*6,-1.46)*A(-.06,0,.04) end
  else
   local u=t/f.step+1
   local j=math.floor(u)
   if j<#f.path then cf=C(f.path[j]:Lerp(f.path[j+1],u-j))*A(7*t,2*t,3*t) end
  end
  if cf and night:GetAttribute("Phase")=="Night" then
   f.model:PivotTo(cf)
   if not f.model.Parent then f.model.Parent=workspace end
  else f.model:Destroy() table.remove(flights,i) end
 end
end
-- Inventory and controls update independently of the camera, even during
-- camera handoffs, background rendering or a paused viewport.
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed>=.1 then elapsed=0 refresh() end
end)
-- Nightfall yields camera control only for these two server-authorized modes.
Run:BindToRenderStep("KitView",Enum.RenderPriority.Camera.Value+3,function(dt)
 local cam=workspace.CurrentCamera
 if not cam then return end
 local feed=attr("SecurityFeed") and feeds and feeds[channel]
 local vent=attr("Venting") and duct
 monitor.Visible=feed~=nil and feed~=false
 dark.Visible=vent~=nil and vent~=false
 if feed or vent then
  if not view then view={at=cam.CFrame,focus=cam.Focus} end
  cam.CameraType=Enum.CameraType.Scriptable
  if feed then
   cam.CFrame=feed.view
   cam.Focus=feed.view*C(0,0,-32)
  else
   local u=math.clamp(1-(vent.finish-now())/1.45,0,1)
   local fade=math.clamp(u*4,0,1)
   local front=vent.front*C(0,0,-2)*A(0,math.pi,0)
   cam.CFrame=view.at:Lerp(front,gentle() and 0 or fade*.8)
   dark.BackgroundTransparency=1-fade
   ventText.TextTransparency=1-fade
   meter.Size=U(0,200*u,0,2)
  end
 elseif view then
  -- A vent already teleported us. Keep the player's heading, but leave position to the normal camera.
  if cam.CameraType==Enum.CameraType.Scriptable and attr("Status")=="Playing" and night:GetAttribute("Phase")=="Night" then
   cam.CameraType=Enum.CameraType.Custom
   cam.CFrame=view.at
   cam.Focus=view.focus
  end
  view,duct,feeds=nil,nil,nil
 end
 updateProps(cam)
end)
