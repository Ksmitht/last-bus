-- The guided first night: one short line at the top of the screen, only while it matters, gone once you have done it.
-- What the lines say and which goes first is in TourBeats. This script reads the game's own state (it never asks the
-- server for anything new, and never says where the Night Caller is), draws the prompt and saves finished beats through
-- the ordinary Setting signal (GuideBeats, GuideMode). Classic nights only; it changes nothing for anyone else.
-- Skip: K, the button on the prompt (touch), or the button on the how-to-win paper and the depot's How to play card.
-- The same two buttons play it again. While the guide runs, or once it was skipped, Nightfall's own tips stay quiet
-- (player attribute GuideOwns, local only). Off in Studio tests unless workspace.GuideInTests is set.
if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("GuideInTests") then return end
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Text=game:GetService("TextService")
local Tween=game:GetService("TweenService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Config=require(Storage:WaitForChild("Config"))
local Tour=require(script.Parent:WaitForChild("TourBeats"))
local town=workspace:WaitForChild("Briar Glen")
local pg=me:WaitForChild("PlayerGui")
local hud=pg:WaitForChild("LastBus")
local screen=hud:WaitForChild("Root")
local U,hex=UDim2.new,Color3.fromHex
local ink,paper,gold,teal,muted=hex("101e26"),hex("fff2d9"),hex("ffc273"),hex("7de6c6"),hex("a1b8bb")
local bold,plain=Enum.Font.GothamBold,Enum.Font.GothamMedium
local function attr(k) return me:GetAttribute(k) end
local function gentle() return attr("ReduceFlicker")==true or Gui.ReducedMotionEnabled end
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function inputKind()
 if hud:GetAttribute("ForceInput") then return hud:GetAttribute("ForceInput") end
 if hud:GetAttribute("ForceTouch") then return "touch" end
 local p=Input.PreferredInput
 return p==Enum.PreferredInput.Touch and "touch" or p==Enum.PreferredInput.Gamepad and "pad" or "keys"
end
-- The prompt -------------------------------------------------------------------------------------------------
local gui=new("ScreenGui",pg,{Name="LastBusGuide",ResetOnSpawn=false,DisplayOrder=8,Enabled=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local HEIGHT,SIZE=36,15
local box=new("Frame",gui,{Name="Prompt",BackgroundColor3=ink,BackgroundTransparency=.1,BorderSizePixel=0,Size=U(0,300,0,HEIGHT)})
local scale=new("UIScale",box,{Scale=1})
new("UICorner",box,{CornerRadius=UDim.new(0,8)})
local edge=new("UIStroke",box,{Color=gold,Thickness=1.5,Transparency=.45})
local line=new("TextLabel",box,{Name="Line",BackgroundTransparency=1,Position=U(0,14,0,0),Size=U(1,-90,1,0),Text="",Font=plain,TextSize=SIZE,
 TextColor3=paper,TextXAlignment=Enum.TextXAlignment.Left})
local skip=new("TextButton",box,{Name="Skip",BackgroundTransparency=1,AnchorPoint=Vector2.new(1,.5),Position=U(1,0,.5,0),Size=U(0,64,0,44),
 Text="Skip",Font=bold,TextSize=12,TextColor3=muted,Selectable=false})
new("Frame",box,{Name="Rule",BackgroundColor3=muted,BackgroundTransparency=.7,BorderSizePixel=0,AnchorPoint=Vector2.new(0,.5),
 Position=U(1,-65,.5,0),Size=U(0,1,0,18)})
-- Saved state ------------------------------------------------------------------------------------------------
local mask,mode=0,Tour.Auto
local function whole(k) return tonumber(attr(k)) or 0 end
-- Finished beats only ever add up here, so a late answer from the server can't bring one back.
local function loadBeats() mask=bit32.bor(mask,whole("GuideBeats")) end
local function loadMode() mode=whole("GuideMode") end
loadBeats() loadMode()
me:GetAttributeChangedSignal("GuideBeats"):Connect(loadBeats)
me:GetAttributeChangedSignal("GuideMode"):Connect(loadMode)
local function save(k,v)
 me:SetAttribute(k,v)
 signal:FireServer("Setting",k,v)
end
local function active() return Tour.on(mode,attr("NightsPlayed"),mask) end
local resting,shownFor={},{}
local current,praise,praiseUntil=nil,nil,0 -- the beat on screen; the one just finished, ticked for a moment
local calmAt,restStart=0,0
local function note(id)
 if not active() or Tour.has(mask,id) then return end
 mask=Tour.add(mask,id)
 save("GuideBeats",mask)
 if current and current.id==id and gui.Enabled then praise,praiseUntil=current,os.clock()+.9 end
 -- A replay with nothing left to show is over.
 if mode==Tour.Replay and bit32.band(mask,Tour.All)==Tour.All then mode=Tour.Auto save("GuideMode",mode) end
end
local function clear()
 table.clear(resting) table.clear(shownFor)
 current,praise,praiseUntil=nil,nil,0
end
local function say(text)
 local toast=hud:FindFirstChild("Toast")
 if toast and toast:IsA("BindableEvent") then toast:Fire(text,4) end
end
local function skipTour()
 if not active() then return end
 mode=Tour.Skipped
 save("GuideMode",mode)
 clear()
 local kind=inputKind()
 say("Tips off  •  Bring them back from the "..(kind=="touch" and "📜 guide" or kind=="pad" and "guide (D-pad down)" or "guide (N)"))
end
local function replay()
 if attr("NightsPlayed")==nil then return end
 clear()
 mask,mode=0,Tour.Replay
 save("GuideBeats",0)
 save("GuideMode",mode)
end
skip.Activated:Connect(skipTour)
-- Tests (and other local scripts) can press it: gui.Act:Fire("skip").
new("BindableEvent",gui,{Name="Act"}).Event:Connect(function(what) if what=="skip" then skipTour() elseif what=="replay" then replay() end end)
Input.InputBegan:Connect(function(k,processed)
 if k.KeyCode==Enum.KeyCode.K and not processed and gui.Enabled and not Input:GetFocusedTextBox() then skipTour() end
end)
-- Skip / replay buttons on the two guides that already exist.
local switches={}
local function switch(parent,props)
 local b=new("TextButton",parent,props)
 new("UICorner",b,{CornerRadius=UDim.new(0,8)})
 table.insert(switches,b)
 b.Activated:Connect(function() if active() then skipTour() else replay() end end)
 return b
end
task.spawn(function()
 local sheet=pg:WaitForChild("LastBusFX"):WaitForChild("HowToWin"):WaitForChild("Paper")
 switch(sheet,{Name="GuideSwitch",Text="",Font=Enum.Font.PatrickHand,TextSize=20,TextColor3=hex("2b2620"),BackgroundColor3=hex("e6d6ae"),
  BorderSizePixel=0,Size=U(0,170,0,42),Position=U(0,608,0,484),ZIndex=63,AutoButtonColor=true,Selectable=true})
end)
task.spawn(function()
 local help=pg:WaitForChild("LastBusLobby"):WaitForChild("Root"):FindFirstChild("HowTo",true)
 while not help do task.wait(.5) help=pg.LastBusLobby:FindFirstChild("HowTo",true) end
 switch(help,{Name="GuideSwitch",Text="",Font=bold,TextSize=14,TextColor3=paper,BackgroundColor3=hex("26363d"),
  BorderSizePixel=0,Size=U(0,150,0,40),Position=U(0,316,0,18),ZIndex=12,AutoButtonColor=true,Selectable=true})
end)
-- What you just did ------------------------------------------------------------------------------------------
local live=false -- you are out there in a Classic night with the guide on
local entered,round=0,nil
local hidAt,fixAt,fixing=0,-10,nil
local modes={} -- relay -> last Mode
local lastCharge,ran,downAt,far=nil,0,nil,false -- far: the marked fuse box was a walk away
local tools={}
local function body()
 local c=me.Character
 return c and c:FindFirstChild("HumanoidRootPart"),c and c:FindFirstChildOfClass("Humanoid")
end
local function out() return night:GetAttribute("Phase")=="Night" and not attr("InDepot") and night:GetAttribute("Mode")~="Hunter" and attr("Role")~="Keeper" end
me:GetAttributeChangedSignal("LightOn"):Connect(function()
 -- Only your own switch: not the game turning it on as the night starts, a hiding place, a vent, an empty battery or being caught.
 if live and attr("Status")=="Playing" and (attr("LightOn")==false or os.clock()-entered>1.5) and os.clock()-hidAt>1 and not attr("Hiding") and not attr("Venting")
  and (attr("Battery") or 0)>0 then note("Light") end
end)
me:GetAttributeChangedSignal("Hiding"):Connect(function()
 hidAt=os.clock()
 if live and attr("Hiding")==true then note("Hide") end
end)
me:GetAttributeChangedSignal("TotalRescues"):Connect(function() if live then note("Help") end end)
me:GetAttributeChangedSignal("BusKey"):Connect(function() if live and attr("BusKey")==true then note("Castle") end end)
me:GetAttributeChangedSignal("Status"):Connect(function()
 if attr("Status")=="Escaped" and out() then note("Bus") end
 if attr("Status")=="Playing" and downAt and out() then note("Crawl") end
 if attr("Status")~="Down" then downAt=nil end
end)
for _,id in {"Bottle","Camera","Trap"} do
 me:GetAttributeChangedSignal("Tool"..id):Connect(function()
  local n=attr("Tool"..id) -- nil = the night took it back, not used
  if live and n and n<(tools[id] or 0) then note(id) end
  tools[id]=n or 0
 end)
 tools[id]=attr("Tool"..id) or 0
end
task.spawn(function()
 local supply=night:WaitForChild("Supply",60)
 if not supply then return end
 local finds={Found=true,None=true,Clue=true,Full=true}
 supply.OnClientEvent:Connect(function(what) if live and finds[what] then note("Search") end end)
end)
-- Things that are easier to watch than to hear about.
local function watch(dt,root,hum)
 local status=attr("Status")
 if status=="Down" then
  downAt=downAt or root.Position
  if ((root.Position-downAt)*Vector3.new(1,0,1)).Magnitude>4 and not attr("CarriedBy") then note("Crawl") end
  return
 end
 local charge=attr("Battery")
 if charge and lastCharge and charge-lastCharge>=10 then note("Battery") end
 lastCharge=charge
 if hum and hum.WalkSpeed>Config.Move.Walk+2 and (root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude>Config.Move.Walk then
  ran+=dt
  if ran>1 then note("Sprint") end
 end
 local boxes,relays=town:FindFirstChild("Cabinets"),town:FindFirstChild("Relays")
 if (attr("Fixing") or "")~="" then
  fixAt=os.clock()
  if not fixing then
   for _,p in boxes and boxes:GetChildren() or {} do if p:GetAttribute("FixingBy")==me.UserId then fixing=p end end
  end
 elseif fixing then
  if fixing:GetAttribute("Mode")=="Done" then note("Repair") fixing=nil elseif os.clock()-fixAt>1.5 then fixing=nil end
 end
 for _,p in relays and relays:GetChildren() or {} do
  if not p:IsA("BasePart") then continue end
  local now=p:GetAttribute("Mode")
  if modes[p]=="Ready" and now=="Done" and (p.Position-root.Position).Magnitude<13 then note("Relay") end
  modes[p]=now
 end
end
-- What is going on -------------------------------------------------------------------------------------------
local container,containerAt=false,0
local function nearContainer(pos)
 if os.clock()-containerAt<.5 then return container end
 containerAt=os.clock()
 container=false
 local folder=town:FindFirstChild("Searchables")
 for _,m in folder and folder:GetChildren() or {} do
  if not m:IsA("Model") or m:GetAttribute("Open")==true then continue end
  local front=m:FindFirstChild("Front")
  local use=front and front:FindFirstChild("Use",true)
  if use and use.Enabled and (m:GetPivot().Position-pos).Magnitude<11 then container=true break end
 end
 return container
end
local function observe(root)
 local goal,dist=(hud:GetAttribute("Waypoint") or ""):match("^(.*)@(%d+)$")
 local dread=hud:GetAttribute("Dread") or 0
 local other=pg:FindFirstChild("LastBusSurvival")
 local kit=other and other:FindFirstChild("Kit")
 local use=kit and kit:FindFirstChild("Use")
 local held=use and use.Text or ""
 return {goal=goal or "",dist=tonumber(dist) or 0,relay=(goal or ""):find(" relay$")~=nil,
  -- The same sign the player already gets: the edges closing in (and the heartbeat) while he is near.
  danger=dread>=.15,close=dread>=.35,
  down=attr("Status")=="Down",solo=night:GetAttribute("Roster")==1,climax=night:GetAttribute("Climax")==true,race=Config.Climax or 90,
  bus=night:GetAttribute("Bus")==true and (goal=="Bus" or goal=="Board"),key=attr("BusKey")==true,
  container=nearContainer(root.Position),stamina=tonumber(attr("Energy")) or 100,
  charge=(tonumber(attr("Battery")) or 100)/(Config.Battery and Config.Battery.Max or 100),
  kit=kit~=nil and kit.Visible and attr("Status")=="Playing",tools=tools,
  tool=held:find("Bottle",1,true) and "Bottle" or held:find("Flash",1,true) and "Camera" or held:find("Tripwire",1,true) and "Trap" or nil}
end
-- Someone else has the screen: a repair, the paper, the map, settings, cameras, a hiding place, a title card.
local function covered()
 if hud:GetAttribute("HudVisible")~=true or hud:GetAttribute("PaperOpen") or attr("FuseOpen") or attr("Hiding") or attr("SecurityFeed")
  or attr("Venting") or attr("BusFilm") then return true end
 return os.clock()-(hud:GetAttribute("LastUnleashed") or -100)<8.5
end
-- Top centre: the highest free strip near the middle, clear of the chat window and every panel of the HUD.
local function place(width,height)
 local size,origin=screen.AbsoluteSize,screen.AbsolutePosition
 local s=math.clamp(math.min(size.X/790,size.Y/480),.86,1.14)
 s=math.min(s,(size.X-24)/width)
 local w,h=width*s,height*s
 local taken,ys={},{12}
 local function block(x,y,bw,bh)
  table.insert(taken,{x-8,y-6,x+bw+8,y+bh+6})
  if y+bh<size.Y*.6 then table.insert(ys,y+bh+7) end
 end
 local chat=hud:GetAttribute("ChatZone")
 if typeof(chat)=="Vector2" and chat.X>0 then block(0,0,chat.X,chat.Y) end
 for _,name in {"Goal","District","Status","Pack","Settings","NoteButton","Buttons","Toast"} do
  local o=screen:FindFirstChild(name)
  if o and o:IsA("GuiObject") and o.Visible then
   local a=o.AbsolutePosition-origin
   block(a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
  end
 end
 table.insert(taken,{size.X/2-12,size.Y/2-7,size.X/2+12,size.Y/2+7}) -- the reticle
 table.sort(ys)
 local px,py,free=(size.X-w)/2,ys[#ys],false
 for _,y in ys do
  if y+h>size.Y*.62 then continue end
  -- Free stretches of this strip; take the spot closest to the middle.
  local row={}
  for _,b in taken do if y<b[4] and b[2]<y+h then table.insert(row,b) end end
  table.sort(row,function(a,b) return a[1]<b[1] end)
  local from,best=8,nil
  local function gap(to)
   if to-from>=w then
    local x=math.clamp((size.X-w)/2,from,to-w)
    if not best or math.abs(x-(size.X-w)/2)<math.abs(best-(size.X-w)/2) then best=x end
   end
  end
  for _,b in row do gap(b[1]) from=math.max(from,b[3]) end
  gap(size.X-8)
  if best then px,py,free=best,y,true break end
 end
 scale.Scale=s
 -- px, py are in the HUD's space. This gui can sit lower than the HUD (the top bar inset), so line the two up.
 local shift=origin-gui.AbsolutePosition
 box.Position=U(0,math.floor(px+shift.X+.5),0,math.floor(py+shift.Y+.5))
 return free
end
local painted=nil
local function paint(text,done)
 local kind=inputKind()
 local key=text..kind..tostring(done)
 if painted~=key then
  painted=key
  line.Text=(done and "✓  " or "")..text
  line.TextColor3=done and teal or paper
  skip.Text=kind=="touch" and "Skip" or kind=="pad" and "▼ Guide" or "K  Skip"
  edge.Color=done and teal or gold
  if gentle() then edge.Transparency=.45
  else
   edge.Transparency=0
   Tween:Create(edge,TweenInfo.new(1.1),{Transparency=.45}):Play()
  end
 end
 local width=math.ceil(Text:GetTextSize(line.Text,SIZE,plain,Vector2.new(2000,HEIGHT)).X)+14+10+68
 box.Size=U(0,width,0,HEIGHT)
 line.TextWrapped=false
 if place(width,HEIGHT) then return end
 -- No strip is wide enough (a small window with the chat open): the same words on two lines.
 local room=math.ceil((width-92)/2)
 while room<width-92 and Text:GetTextSize(line.Text,SIZE,plain,Vector2.new(room,200)).Y>SIZE*2.6 do room+=8 end
 line.TextWrapped=true
 box.Size=U(0,room+94,0,HEIGHT+16)
 place(room+94,HEIGHT+16)
end
local function hide()
 gui.Enabled=false
 painted=nil
 gui:SetAttribute("Beat","")
 gui:SetAttribute("Text","")
end
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.1 then return end
 dt,elapsed=elapsed,0
 local running=active()
 -- Nightfall's one-line tips on the objective card cover the same ground, so only one of the two speaks.
 local owns=attr("NightsPlayed")~=nil and night:GetAttribute("Mode")~="Hunter" and (running or mode==Tour.Skipped)
 if (attr("GuideOwns")==true)~=owns then me:SetAttribute("GuideOwns",owns or nil) end
 for _,b in switches do
  b.Visible=attr("NightsPlayed")~=nil and not (night:GetAttribute("Phase")=="Night" and night:GetAttribute("Mode")=="Hunter")
  b.Text=running and "Skip the tips" or "Replay the tips"
 end
 local status=attr("Status")
 local root,hum=body()
 local was=live
 live=running and out() and (status=="Playing" or status=="Down") and root~=nil
 if round~=night:GetAttribute("Round") or not out() then
  round=night:GetAttribute("Round")
  clear()
  table.clear(modes)
  entered=os.clock()
 end
 if live and not was then
  entered=os.clock()
  lastCharge,fixing,ran,far=nil,nil,0,false
  table.clear(modes)
 end
 if not live then
  current=nil
  hide()
  return
 end
 watch(dt,root,hum)
 if not active() or covered() or (attr("MinimalGuide")==true and mode~=Tour.Replay) then hide() return end
 local t=os.clock()
 -- A beat you just finished gets a tick before the next one.
 if praise then
  if t<praiseUntil then
   gui.Enabled=true
   gui:SetAttribute("Beat",praise.id)
   gui:SetAttribute("Done",true)
   return paint(line.Text:gsub("^✓  ",""),true)
  end
  praise,current=nil,nil
  restStart=t
 end
 gui:SetAttribute("Done",false)
 local s=observe(root)
 if s.goal=="Fuse box" then
  if s.dist>16 then far=true elseif far then note("Follow") end
 end
 if s.danger then calmAt=t+4 end
 local beat=Tour.pick(s,mask,resting,t,current and current.id)
 -- Lessons wait for the opening message, for a breath between two prompts and for calm after a scare.
 if beat and beat.rank==3 and beat~=current then
  local opening=t-entered<16 and (hud:GetAttribute("Toast") or "")~=""
  if opening or t-entered<4 or t-restStart<1.2 or t<calmAt then beat=nil end
 end
 if beat~=current then
  if current and not beat then restStart=t end
  current=beat
  if beat then gui:SetAttribute("Since",t) end
 end
 if not beat then hide() return end
 local seen=(shownFor[beat.id] or 0)+dt
 shownFor[beat.id]=seen
 if beat.seen and seen>=beat.seen then note(beat.id) end
 if beat.rest and seen>=beat.rest then
  shownFor[beat.id]=0
  resting[beat.id]=t+Tour.RestFor
 end
 gui.Enabled=true
 local text=beat.text(inputKind(),s)
 gui:SetAttribute("Beat",beat.id)
 gui:SetAttribute("Text",text)
 paint(text,false)
end)
