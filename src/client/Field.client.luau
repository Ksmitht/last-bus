-- Exploration on the client: the field items you carry (a small row beside the supplies, clear of the HUD), throwing
-- them, flashbang light, the fade between the town and the attic or cellar, and the distress signal's radio.
-- Keys: Z flashbang, X glow stick, V lockpick. Gamepad: R1, L1, D-pad left. Touch: tap the item. Server: Field.server.
-- Server messages (Night.Field): "Found",{kinds}  "Full"  "Mine"  "Empty"  "Note",id,pages,count  "Radio",coil,crystal
-- "Tuning",seconds  "Lost"  "Signal","Coil"|"Crystal"|"Note"|"Sent",...  "No","Key"|"Chased"|"Shut"|"Rest",seconds
-- "Moved",room,"In"|"Out"|"Forced"  "Warn",room,seconds  "Outside",room  "Throw",kind,points,dt,thrower  "Burst",pos,hit
-- "Hit" "Miss" "Dud"  "NoLock" "Picking" "PickStop" "PickFail" "Picked",lock
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Tween=game:GetService("TweenService")
local Storage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local remote=night:WaitForChild("Field",60)
if not remote then return end
local V,C,U,hex=Vector3.new,CFrame.new,UDim2.new,Color3.fromHex
local town=workspace:WaitForChild("Briar Glen")
local now=function() return workspace:GetServerTimeNow() end
local ink,paper,gold,teal="101e26","fff2d9","ffc273","7de6c6"
local bold,plain=Enum.Font.GothamBold,Enum.Font.GothamMedium
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function gentle() return me:GetAttribute("ReduceFlicker")==true or game:GetService("GuiService").ReducedMotionEnabled end
local function eye()
 local cam=workspace.CurrentCamera
 return cam and cam.CFrame or CFrame.identity
end
local function clip(parent,name,gain,speed,life,own)
 local s=Score.play(name,parent,gain,speed,own)
 if not s then return end
 task.delay(life,function()
  if not s.Parent then return end
  Tween:Create(s,TweenInfo.new(.15),{Volume=0}):Play()
  task.delay(.2,function() s:Destroy() end)
 end)
end
local function hudGui() return me.PlayerGui:FindFirstChild("LastBus") end
-- What you carry ---------------------------------------------------------------------------------------------
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBusField",ResetOnSpawn=false,DisplayOrder=7,Enabled=false,
 ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local WIDTH=226 -- four chips
local PICK=2.6 -- FieldBook.PickTime, for the bar on the lockpick
local tray=new("Frame",gui,{Name="Row",BackgroundTransparency=1,Size=U(0,WIDTH,0,52)})
local scale=new("UIScale",tray,{Scale=1})
new("UIListLayout",tray,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local chips={}
for i,item in {{"Flash","💥","Z","R1"},{"Glow","✨","X","L1"},{"Pick","📎","V","◀"},{"Signal","📡"}} do
 local button=item[3]~=nil
 local chip=new(button and "TextButton" or "TextLabel",tray,{Name=item[1],LayoutOrder=i,Size=U(0,52,0,52),BorderSizePixel=0,
  BackgroundColor3=hex(ink),BackgroundTransparency=.15,Text=item[2],TextSize=24,Font=plain,TextColor3=hex(paper),Visible=false})
 if button then chip.Selectable=false chip.AutoButtonColor=true end
 new("UICorner",chip,{CornerRadius=UDim.new(0,8)})
 local edge=new("UIStroke",chip,{Color=hex(gold),Thickness=2,Transparency=button and .35 or 1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
 local count=new("TextLabel",chip,{Name="Count",BackgroundTransparency=1,Position=U(1,-40,1,-18),Size=U(0,36,0,14),Text="",
  Font=bold,TextSize=12,TextColor3=hex(gold),TextXAlignment=Enum.TextXAlignment.Right})
 local key=new("TextLabel",chip,{Name="Key",BackgroundTransparency=1,Position=U(0,5,0,3),Size=U(0,24,0,12),Text="",
  Font=bold,TextSize=11,TextColor3=hex(teal),TextXAlignment=Enum.TextXAlignment.Left})
 local bar=new("Frame",chip,{Name="Bar",BorderSizePixel=0,BackgroundColor3=hex(teal),Position=U(0,4,1,-5),Size=U(0,0,0,3),Visible=false})
 chips[item[1]]={frame=chip,count=count,key=key,edge=edge,bar=bar,rest=button and .35 or 1,icon=item[2],keys={item[3],item[4]}}
end
local function pulse(kind)
 local chip=chips[kind]
 if not chip then return end
 chip.edge.Transparency=0
 Tween:Create(chip.edge,TweenInfo.new(1.2),{Transparency=chip.rest}):Play()
end
-- Lines for the HUD's toast, one after another. `urgent` drops whatever was still waiting.
local lines,nextLine={},0
local function say(text,seconds,urgent)
 if urgent then table.clear(lines) nextLine=0 end
 if #lines<4 then table.insert(lines,{text,seconds or 4}) end
end
local function speak()
 local hud=hudGui()
 if #lines==0 or os.clock()<nextLine or not hud or hud:GetAttribute("PaperOpen") then return end
 local toast=hud:FindFirstChild("Toast")
 if not toast then return end
 local line=table.remove(lines,1)
 nextLine=os.clock()+math.min(line[2],6)
 gui:SetAttribute("LastLine",line[1])
 toast:Fire(line[1],line[2])
end
local function press(kind)
 local input=Input.PreferredInput
 if input==Enum.PreferredInput.Touch then return "Tap "..chips[kind].icon end
 if input==Enum.PreferredInput.Gamepad then return "Press "..(kind=="Pick" and "D-pad left" or chips[kind].keys[2]) end
 return "Press "..chips[kind].keys[1]
end
-- Using them -------------------------------------------------------------------------------------------------
local usedAt=0
local function ready(kind)
 return gui.Enabled and me:GetAttribute("Status")=="Playing" and not me:GetAttribute("Hiding") and (me:GetAttribute("FieldUse") or "")==""
  and (me:GetAttribute("Field"..kind) or 0)>0
end
local function use(kind)
 if not ready(kind) or os.clock()-usedAt<.3 then return end
 usedAt=os.clock()
 if kind=="Pick" then remote:FireServer("Pick") else remote:FireServer(kind,eye().LookVector) end
end
for _,kind in {"Flash","Glow","Pick"} do chips[kind].frame.Activated:Connect(function() use(kind) end) end
local K=Enum.KeyCode
local binds={[K.Z]="Flash",[K.ButtonR1]="Flash",[K.X]="Glow",[K.ButtonL1]="Glow",[K.V]="Pick",[K.DPadLeft]="Pick"}
Input.InputBegan:Connect(function(k,processed)
 local kind=binds[k.KeyCode]
 if kind and not processed then use(kind) end
end)
-- A locked door and a pick in the pocket: say how. (Nightfall shows its own line about the key first.)
night:WaitForChild("Signal").OnClientEvent:Connect(function(what)
 if what=="Locked" and (me:GetAttribute("FieldPick") or 0)>0 then
  task.delay(1.2,function() say(press("Pick").." to pick this lock  •  Stand still by the door",4,true) end)
 end
end)
-- Screen: white-out and the fade through a hatch ---------------------------------------------------------------
local veil=new("ScreenGui",me.PlayerGui,{Name="LastBusFieldFX",ResetOnSpawn=false,DisplayOrder=19,IgnoreGuiInset=true})
local sheet=new("Frame",veil,{Name="Sheet",BorderSizePixel=0,Size=U(1,0,1,0),BackgroundTransparency=1,Visible=false})
local fading=nil
local function cover(color,alpha,rise,hold,fall)
 if fading then fading:Cancel() end
 local mine
 sheet.BackgroundColor3=color
 sheet.Visible=true
 local function go(time,goal,after)
  mine=Tween:Create(sheet,TweenInfo.new(time),{BackgroundTransparency=goal})
  fading=mine
  mine.Completed:Once(function(state) if state==Enum.PlaybackState.Completed and fading==mine then after() end end)
  mine:Play()
 end
 go(rise,1-alpha,function()
  task.delay(hold,function()
   if fading~=mine then return end
   go(fall,1,function() sheet.Visible=false end)
  end)
 end)
end
-- Thrown things ----------------------------------------------------------------------------------------------
local props=new("Folder",workspace,{Name="FieldFX"})
local art={Flash="Flashbang",Glow="GlowStick"}
local function prop(kind)
 local shelf=Storage:FindFirstChild("PolishArt")
 local source=shelf and shelf:FindFirstChild(art[kind])
 local model=source and source:Clone() or new("Model",nil,{})
 if not model:FindFirstChildWhichIsA("BasePart",true) then
  model.PrimaryPart=new("Part",model,{Size=V(.3,.3,.9),Color=hex(kind=="Glow" and teal or "515965"),
   Material=kind=="Glow" and Enum.Material.Neon or Enum.Material.Metal})
 end
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then o.Anchored=true o.CanCollide=false o.CanTouch=false o.CanQuery=false o.CastShadow=false end
 end
 model.Parent=props
 return model
end
local flying={}
local function fly(kind,points,dt)
 if type(points)~="table" or #points<1 or (eye().Position-points[1]).Magnitude>170 then return end
 local model=prop(kind)
 model:PivotTo(C(points[1]))
 if kind=="Glow" then
  local body=model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart",true)
  if not model:FindFirstChildWhichIsA("Light",true) then
   new("PointLight",body,{Color=hex(teal),Range=14,Brightness=1.4,Shadows=false})
  end
 end
 table.insert(flying,{model=model,points=points,dt=dt,t=0,kind=kind})
 clip(Score.at(points[1],3),"Whoosh",.4,1.5,.5)
end
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.RespectCanCollide=true
walls.IgnoreWater=true
local function burst(pos,hit)
 local view=eye()
 local to=pos-view.Position
 local far=to.Magnitude
 if far>190 then return end
 local soft=gentle()
 local at=Score.at(pos,4)
 clip(at,"ValleyArc",1,.8,.6)
 clip(at,"Boom",.9,1.35,1.2)
 local lamp=new("PointLight",at,{Color=Color3.fromRGB(235,244,255),Range=soft and 30 or 55,Brightness=soft and 3 or 14,Shadows=false})
 Tween:Create(lamp,TweenInfo.new(soft and 1.1 or .55),{Brightness=0}):Play()
 local keeper=me:GetAttribute("Role")=="Keeper"
 if me:GetAttribute("Status")~="Playing" and me:GetAttribute("Status")~="Down" then return end
 if me:GetAttribute("Hiding") or (far>.1 and workspace:Raycast(view.Position,to*.97,walls)) then return end
 local facing=far<3 and 1 or view.LookVector:Dot(to.Unit)
 local bright=math.clamp(1.15-far/46,0,1)*(facing>.2 and 1 or .35)
 if keeper and hit then
  -- The Night Caller player loses sight for as long as he is stunned. Softly, if flicker is reduced.
  cover(soft and hex("93a3a8") or hex("f4f8ff"),.97,soft and .3 or .05,1.6,1.1)
 elseif bright>.05 then
  cover(hex(soft and "93a3a8" or "f4f8ff"),bright*(soft and .3 or .8),soft and .25 or .04,.1,.9)
 end
end
-- What the server says ----------------------------------------------------------------------------------------
local one={Flash="a flashbang",Pick="a lockpick",Glow="two glow sticks"}
local uses={Flash=" to throw it",Pick=" at a locked door",Glow=" to throw one"}
local function hatch(room,side)
 local f=town:FindFirstChild("Field")
 return f and f:FindFirstChild(room..side)
end
local on={}
function on.Found(kinds)
 local names={}
 for _,k in kinds do table.insert(names,one[k]) pulse(k) end
 say("Found "..table.concat(names," and ").."  •  "..press(kinds[1])..uses[kinds[1]],5)
 clip(SoundService,"Rustle",.5,1.25,.4,true)
end
function on.Full() say("Your pockets are full. Leave it for a friend.",4) end
function on.Mine() say("You already took your share here.",3) end
function on.Empty() say("Picked clean. Nothing left in here.",3) end
function on.Note(id,pages,count)
 table.clear(lines)
 nextLine=0
 for i,page in pages do say((i==1 and "NOTE "..id.." of 5  •  " or "").."“"..page.."”",6) end
 if count==1 then say("The team's notes add up: each one makes the attic radio faster to tune.",5) end
 clip(SoundService,"Rustle",.55,1.6,.5,true)
end
function on.Radio(coil,crystal)
 local need=not coil and not crystal and "an antenna coil (supply van) and a crystal (cellar)" or not coil and "an antenna coil. Search the supply vans"
  or "a crystal. Search the cellar"
 say("An old radio set. It could call for help, but it needs "..need..".",6)
end
function on.Tuning(seconds) say("Tuning  •  Stay by the radio. About "..seconds.." seconds",4,true) end
function on.Lost() say("The channel slips away. What you found so far is kept.",4) end
function on.Signal(what,who,a,b)
 pulse("Signal")
 if what=="Coil" then say(who.." found the antenna coil  •  It fits the radio in the attic",5)
 elseif what=="Crystal" then say(who.." found the radio crystal  •  It fits the radio in the attic",5)
 elseif what=="Note" then say(who.." read a note  •  "..a.." of 5",3)
 elseif what=="Sent" then
  clip(SoundService,"RadioStatic",.9,1.1,1.6,true)
  say("DISTRESS SIGNAL SENT  •  +"..a.." tickets for everyone"..(b and "  •  Your flashlights surge" or ""),7,true)
 end
end
function on.No(why,seconds)
 say(if why=="Key" then "Not with the bus key. Get it to the bus!" elseif why=="Chased" then "He's too close. He'd follow you straight in."
  elseif why=="Shut" then "It won't open again tonight. He has learned this place."
  else "He's still listening here. Try again in "..seconds.." seconds.",3.5,true)
end
function on.Moved(room,how)
 cover(Color3.new(),1,.04,.12,.55)
 clip(SoundService,how=="In" and "DoorCreak" or "DoorShut",.6,1,.9,true)
 local name=room=="Attic" and "attic" or "cellar"
 say(how=="In" and "The "..name.."  •  You can't stay long. He counts how long you hide."
  or how=="Forced" and "He was coming in after you. You're out. MOVE!" or "Back outside. Give the "..name.." time to go quiet.",4,true)
end
function on.Warn(room,seconds)
 local part=hatch(room,"Out")
 clip(part or SoundService,"ValleyKnock",1,.8,1.2,part==nil)
 say("Something scrapes at the way in. Get out: "..seconds.." seconds",3.5,true)
end
function on.Outside(room)
 clip(hatch(room,"Out") or SoundService,"Breath",1,.8,2)
 say("He is right outside. Wait for him to pass, or go now and run.",4,true)
end
function on.Throw(kind,points,dt) if art[kind] then fly(kind,points,dt) end end
function on.Burst(pos,hit) if typeof(pos)=="Vector3" then burst(pos,hit) end end
function on.Hit() say("He's blinded! Run while he can't see you.",3.5,true) end
function on.Miss() say("It went off, but he wasn't in its light.",3) end
function on.Dud() say("It didn't go off. You picked it back up.",3) end
function on.NoLock() say("No locked door within reach.",2.5,true) end
function on.Picking() clip(SoundService,"Keys",.6,1.3,2.4,true) say("Picking the lock  •  Stay by the door",2.6,true) end
function on.PickStop() say("The pick slips. You still have it.",3,true) end
function on.PickFail() say("The lock won't give. You still have your pick.",3,true) end
function on.Picked(lock)
 clip(SoundService,"Click",.8,.9,.5,true)
 say("Unlocked"..(type(lock)=="string" and "  •  "..lock or "").."  •  No key needed",4,true)
end
remote.OnClientEvent:Connect(function(what,...)
 gui:SetAttribute("LastField",tostring(what)..":"..tostring((...)))
 -- The Night Caller player sees things fly and flash, nothing else.
 if me:GetAttribute("Role")=="Keeper" and what~="Throw" and what~="Burst" then return end
 if on[what] then on[what](...) end
end)
-- The radio hisses while someone turns the dial.
local hiss=nil
local function radio()
 local tuning=night:GetAttribute("FieldTuning")==true and night:GetAttribute("Phase")=="Night"
 if tuning and not hiss then
  local f=town:FindFirstChild("Field")
  local room=f and f:FindFirstChild("Attic")
  local set=room and room:FindFirstChild("Cache")
  hiss=set and Score.play("RadioStatic",set,1,.9)
  if hiss then hiss.Looped=true end
 elseif not tuning and hiss then
  hiss:Destroy()
  hiss=nil
 end
 if hiss then hiss.PlaybackSpeed=.8+.5*(night:GetAttribute("FieldTune") or 0) end
end
-- Placing the row ---------------------------------------------------------------------------------------------
-- The first free place, top to bottom: beside the supplies, else under them. Chat, HUD panels, the supplies (always
-- with room for all of their items and their card) and the middle of the screen are taken.
local function arrange(hud,screen)
 local size,origin=screen.AbsoluteSize,screen.AbsolutePosition
 local s=math.clamp(math.min(size.X/790,size.Y/480),.8,1.14)
 local w,h=WIDTH*s,52*s
 local taken={}
 local function block(x,y,bw,bh) table.insert(taken,{x,y,bw,bh}) end
 local ys={12}
 local chat=hud:GetAttribute("ChatZone")
 if typeof(chat)=="Vector2" and chat.Y>0 then
  block(0,0,chat.X,chat.Y)
  table.insert(ys,chat.Y+8)
 end
 for _,name in {"Goal","District","Status","Pack","Settings","NoteButton","Buttons","Toast"} do
  local o=screen:FindFirstChild(name)
  if o and o.Visible then
   local a=o.AbsolutePosition-origin
   block(a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
   if a.Y<size.Y*.5 then table.insert(ys,a.Y+o.AbsoluteSize.Y+8) end
  end
 end
 block(size.X/2-50,size.Y/2-50,100,100)
 local guide=me.PlayerGui:FindFirstChild("LastBusGuide") -- the first-night prompt
 if guide and guide.Enabled then
  local o=guide.Prompt
  local a=o.AbsolutePosition-origin
  block(a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
  table.insert(ys,a.Y+o.AbsoluteSize.Y+8)
 end
 local xs={16}
 local other=me.PlayerGui:FindFirstChild("LastBusSupplies")
 local row=other and other:FindFirstChild("Tray")
 if row and other.Enabled then
  local a=row.AbsolutePosition-origin
  block(a.X,a.Y,row.AbsoluteSize.X,row.AbsoluteSize.Y)
  table.insert(xs,1,a.X+row.AbsoluteSize.X+8)
  table.insert(ys,a.Y)
  table.insert(ys,a.Y+row.AbsoluteSize.Y+8)
 end
 table.sort(ys)
 local bx,by=16,ys[#ys]
 local found=false
 for _,y in ys do
  for _,x in xs do
   if found or x+w>size.X-16 or y+h>size.Y-16 then continue end
   local free=true
   for _,b in taken do
    if x<b[1]+b[3] and b[1]<x+w and y<b[2]+b[4] and b[2]<y+h then free=false break end
   end
   if free then found,bx,by=true,x,y end
  end
 end
 scale.Scale=s
 tray.Position=U(0,bx,0,by)
end
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 for i=#flying,1,-1 do
  local f=flying[i]
  f.t+=dt
  local k=f.t/f.dt+1
  local a=math.floor(k)
  if a>=#f.points then
   f.model:Destroy()
   table.remove(flying,i)
  else
   f.model:PivotTo(C(f.points[a]:Lerp(f.points[a+1],k-a))*CFrame.Angles(f.t*9,f.t*5,0))
  end
 end
 elapsed+=dt
 if elapsed<.1 then return end
 elapsed=0
 local hud=hudGui()
 local screen=hud and hud:FindFirstChild("Root")
 local status=me:GetAttribute("Status")
 local on_=screen~=nil and night:GetAttribute("Phase")=="Night" and (status=="Playing" or status=="Down") and me:GetAttribute("Role")~="Keeper"
  and not me:GetAttribute("InDepot") and not me:GetAttribute("FuseOpen")
 if night:GetAttribute("Phase")~="Night" then
  table.clear(lines)
  nextLine=0
 end
 radio()
 speak()
 local map=on_ and screen:FindFirstChild("Map")
 gui.Enabled=on_ and not (map and map.Visible)
 if not gui.Enabled then return end
 arrange(hud,screen)
 local input=Input.PreferredInput
 for _,kind in {"Flash","Glow","Pick"} do
  local chip=chips[kind]
  local n=me:GetAttribute("Field"..kind) or 0
  local using=me:GetAttribute("FieldUse")==kind
  chip.frame.Visible=n>0 or using
  chip.count.Text=n>1 and "×"..n or ""
  chip.key.Text=input==Enum.PreferredInput.Touch and "" or chip.keys[input==Enum.PreferredInput.Gamepad and 2 or 1]
  chip.bar.Visible=using
  if using then
   chip.bar.Size=U(0,44*math.clamp(1-((me:GetAttribute("FieldUntil") or 0)-now())/PICK,0,1),0,3)
  end
 end
 -- The last chip: the time you have left in the attic or cellar, else how far the team is with the distress signal.
 local chip=chips.Signal
 local room=me:GetAttribute("FieldRoom") or ""
 local parts=(night:GetAttribute("FieldCoil") and 1 or 0)+(night:GetAttribute("FieldCrystal") and 1 or 0)
 local tuned=night:GetAttribute("FieldTune") or 0
 local over=night:GetAttribute("FieldSent")==true
 local tuning=night:GetAttribute("FieldTuning")==true
 if room~="" then
  local left=math.max(0,math.ceil((me:GetAttribute("FieldLeave") or 0)-now()))
  chip.frame.Text="⏳"
  chip.count.Text=left.."s"
  chip.count.TextColor3=hex(left<=12 and "ff947e" or gold)
 else
  chip.frame.Text=chip.icon
  chip.count.Text=over and "SENT" or tuned>0 and math.floor(tuned*100).."%" or parts.."/2"
  chip.count.TextColor3=hex(over and teal or gold)
 end
 chip.frame.Visible=room~="" or over or parts>0 or (night:GetAttribute("FieldNotes") or 0)>0
 chip.bar.Visible=tuning
 chip.bar.Size=U(0,44*tuned,0,3)
end)
