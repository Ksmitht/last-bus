-- Depot and boarding circles: party, mode + difficulty votes, torch color, shop (flashlight skins, emotes pass),
-- town map preview and the emote wheel. Mouse, touch and gamepad.
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Config=require(Storage:WaitForChild("Config"))
local Terminals=require(script.Parent:WaitForChild("Terminals")) -- departure board and vote consoles
local U=UDim2.new
local color=Color3.fromHex
local ink,paper,teal,gold,muted,slate="101e26","fff2d9","7de6c6","ffc273","a1b8bb","26363d"
local bold,mono,plain=Enum.Font.GothamBold,Enum.Font.Code,Enum.Font.GothamMedium
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function label(parent,str,x,y,w,h,size,tint,font,align)
 return new("TextLabel",parent,{Text=str,Font=font or bold,TextSize=size,TextColor3=color(tint or paper),
  TextXAlignment=align or Enum.TextXAlignment.Left,BackgroundTransparency=1,Size=U(0,w,0,h),Position=U(0,x,0,y)})
end
local function corner(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r or 8)}) return o end
local function button(parent,text,x,y,w,h)
 return corner(new("TextButton",parent,{Text=text,Font=bold,TextSize=15,TextColor3=color(paper),BackgroundColor3=color(slate),
  BorderSizePixel=0,Size=U(0,w,0,h),Position=U(0,x,0,y),AutoButtonColor=true,Selectable=true}))
end
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBusLobby",ResetOnSpawn=false,DisplayOrder=9,Enabled=false})
local screen=new("Frame",gui,{Name="Root",BackgroundTransparency=1,Size=U(1,0,1,0)})
local W,H=640,446
local card=corner(new("Frame",screen,{Name="Lobby",BackgroundColor3=color(ink),BackgroundTransparency=.05,BorderSizePixel=0,Size=U(0,W,0,H)}),10)
card:SetAttribute("Panel",true)
local scale=new("UIScale",card,{Scale=1})
new("Frame",card,{BackgroundColor3=color(gold),BorderSizePixel=0,Size=U(0,43,0,4),Position=U(0,24,0,20)})
label(card,"ROUTE 07 DEPOT   /   WAITING ROOM",24,30,420,22,14,teal,mono)
local heading=label(card,"",24,52,300,34,26,paper,bold)
local hostLine=label(card,"",330,58,286,24,15,gold,mono,Enum.TextXAlignment.Right)
hostLine.TextTruncate=Enum.TextTruncate.AtEnd
local helpButton=button(card,"How to play",W-24-150,16,150,34)
helpButton.Name="HowToPlay" helpButton.TextSize=14
helpButton.BackgroundColor3=color("3a3020")
local partyButton=button(card,"Party",330,16,128,34)
partyButton.Name="Party"
local mapButton=button(card,"Vote for a map",330,264,286,36)
mapButton.Name="MapBallot"
local function station(kind)
 local panel=me.PlayerGui:FindFirstChild("Concourse")
 local event=panel and panel:FindFirstChild("Open")
 if event then event:Fire(kind) end
end
partyButton.Activated:Connect(function() station("Party") end)
mapButton.Activated:Connect(function() station("Ballot") end)
local startButton=button(card,"Start round",24,96,290,52)
startButton.Name="StartRound"
startButton.TextSize=19
label(card,"VOTE FOR THE NEXT NIGHT   /   MODE  •  DIFFICULTY",24,160,290,18,11,muted,mono)
local classic=button(card,"Classic",24,180,142,40)
local hunter=button(card,"Hunter",172,180,142,40)
local normal=button(card,"Normal",24,226,142,36)
local nightmare=button(card,"Nightmare",172,226,142,36)
normal.Name="Normal" nightmare.Name="Nightmare"
-- Live vote counts on each button (players' Vote / DiffVote attributes).
local voteTags={}
for key,b in {Classic=classic,Hunter=hunter,Normal=normal,Nightmare=nightmare} do
 voteTags[key]=label(b,"",0,0,34,b.Size.Y.Offset,13,gold,mono,Enum.TextXAlignment.Center)
 voteTags[key].Name="Votes"
 voteTags[key].Position=U(1,-36,0,0)
end
local modeNote=label(card,"",24,266,290,34,12,muted,plain)
modeNote.TextWrapped=true modeNote.TextYAlignment=Enum.TextYAlignment.Top
-- Right column: town preview.
local preview=corner(new("Frame",card,{BackgroundColor3=color("0b161c"),BorderSizePixel=0,Size=U(0,286,0,166),Position=U(0,330,0,92)}),8)
local field=new("Frame",preview,{BackgroundTransparency=1,Size=U(0,0,0,0),Position=U(0,143,0,80)})
-- The town outline comes from the street points in town.Nav (linked when ≤ 26 studs apart).
local town=workspace:WaitForChild("Briar Glen")
local bays=town:WaitForChild("Lobby"):WaitForChild("Bays")
local function myBay()
 local id=me:GetAttribute("Bay")
 return id and bays:FindFirstChild(id)
end
local navPoints={}
-- Streaming: Nav, Relays and Marks are Persistent but arrive after this script starts.
local navFolder=town:FindFirstChild("Nav") or town:WaitForChild("Nav",15)
for _,p in navFolder and navFolder:GetChildren() or {} do
 if p:IsA("BasePart") then table.insert(navPoints,p.Position) end
end
local lo,hi=Vector3.new(-258,0,-247),Vector3.new(258,0,247)
if #navPoints>0 then
 lo,hi=Vector3.new(math.huge,0,math.huge),Vector3.new(-math.huge,0,-math.huge)
 for _,q in navPoints do lo=Vector3.new(math.min(lo.X,q.X),0,math.min(lo.Z,q.Z)) hi=Vector3.new(math.max(hi.X,q.X),0,math.max(hi.Z,q.Z)) end
end
-- Valley floor and river from Astra's Land survey (optional), drawn under the streets.
local Land=nil
do
 local m=Storage:FindFirstChild("Land") or Storage:WaitForChild("Land",5)
 local ok,v=pcall(function() return m and require(m) end)
 if ok and type(v)=="table" then Land=v end
end
if Land and type(Land.outline)=="table" and #navPoints>0 then
 for _,q in Land.outline do lo=Vector3.new(math.min(lo.X,q.X),0,math.min(lo.Z,q.Z)) hi=Vector3.new(math.max(hi.X,q.X),0,math.max(hi.Z,q.Z)) end
end
local mid=(lo+hi)/2
local fit=math.min(262/math.max(1,hi.X-lo.X),132/math.max(1,hi.Z-lo.Z))
local function mapPos(x,z) return U(0,(x-mid.X)*fit,0,(z-mid.Z)*fit-6) end
-- Several hundred strips of road: drawn the first time the preview shows, and let go when a night starts.
local streets
local function road(a,b)
 local d=(b-a)*Vector3.new(1,0,1)
 local f=new("Frame",streets,{BackgroundColor3=color("36474e"),BorderSizePixel=0,Size=U(0,d.Magnitude*fit+5,0,5),AnchorPoint=Vector2.new(.5,.5)})
 local m=(a+b)/2
 f.Position=mapPos(m.X,m.Z)
 f.Rotation=math.deg(math.atan2(d.Z,d.X))
end
if Land then
 local outline=Land.outline
 if type(outline)=="table" and #outline>=3 then
  local step=14
  for z=lo.Z+step/2,hi.Z,step do
   local xs={}
   for i,a in outline do
    local b=outline[i%#outline+1]
    if (a.Z<=z and b.Z>z) or (b.Z<=z and a.Z>z) then table.insert(xs,a.X+(z-a.Z)/(b.Z-a.Z)*(b.X-a.X)) end
   end
   table.sort(xs)
   for k=1,#xs-1,2 do
    new("Frame",field,{Name="Valley",BackgroundColor3=color("15252b"),BorderSizePixel=0,Size=U(0,(xs[k+1]-xs[k])*fit,0,step*fit+1),
     AnchorPoint=Vector2.new(0,.5),Position=mapPos(xs[k],z)})
   end
  end
 end
 for _,water in {Land.river,Land.creek} do
  if type(water)~="table" or type(water.points)~="table" then continue end
  local width=math.max(2,(tonumber(water.halfWidth) and water.halfWidth*2 or tonumber(water.width) or 12)*fit)
  for i=1,#water.points-1 do
   local a,b=water.points[i],water.points[i+1]
   local m=(a+b)/2
   if m.X>=lo.X and m.X<=hi.X and m.Z>=lo.Z and m.Z<=hi.Z then
    local d=(b-a)*Vector3.new(1,0,1)
    new("Frame",field,{Name="River",BackgroundColor3=color("24576b"),BorderSizePixel=0,Size=U(0,d.Magnitude*fit+width,0,width),
     AnchorPoint=Vector2.new(.5,.5),Position=mapPos(m.X,m.Z),Rotation=math.deg(math.atan2(d.Z,d.X))})
   end
  end
 end
end
streets=new("Frame",field,{Name="Roads",BackgroundTransparency=1,Size=U(0,0,0,0)})
local drawn=false
local function drawRoads(on)
 if drawn==on then return end
 drawn=on
 if not on then streets:ClearAllChildren() return end
 if #navPoints>0 then
  for i,a in navPoints do
   for j=i+1,#navPoints do
    if ((navPoints[j]-a)*Vector3.new(1,0,1)).Magnitude<=26 then road(a,navPoints[j]) end
   end
  end
 else
  for _,x in {-212,0,212} do road(Vector3.new(x,0,-250),Vector3.new(x,0,250)) end
  for _,z in {-214,-66,70,214} do road(Vector3.new(-265,0,z),Vector3.new(265,0,z)) end
 end
end
local relays=town:FindFirstChild("Relays") or town:WaitForChild("Relays",10)
for i,n in {"Market","Juniper","Willow"} do
 local relay=relays and relays:FindFirstChild(n)
 local l=label(field,string.upper(n),0,0,120,14,11,muted,mono,Enum.TextXAlignment.Center)
 l.AnchorPoint=Vector2.new(.5,.5)
 l.Position=relay and mapPos(relay.Position.X,relay.Position.Z)-U(0,0,0,12) or mapPos(-60,({-145,3,141})[i])
end
local marks=town:FindFirstChild("Marks") or town:WaitForChild("Marks",10)
local busMark=marks and marks:FindFirstChild("BusStop")
local stop=label(field,"● YOU / BUS 07",0,0,120,14,11,teal,mono,Enum.TextXAlignment.Center)
stop.AnchorPoint=Vector2.new(.5,.5)
stop.Position=busMark and mapPos(busMark.Position.X,busMark.Position.Z)+U(0,0,0,4) or mapPos(-20,190)
label(preview,"Fuse boxes hide indoors. Relays stand outside.",8,146,270,16,11,gold,plain)
local roster=corner(new("Frame",card,{Name="Riders",BackgroundColor3=color("0b161c"),BorderSizePixel=0,
 Size=preview.Size,Position=preview.Position,Visible=false}))
label(roster,"IN YOUR CIRCLE",12,6,260,20,13,teal,mono)
local riders={}
for i=1,Config.Cap do
 local row=(i-1)%6
 local l=label(roster,"",12+math.floor((i-1)/6)*136,28+row*22,126,21,13,paper,plain)
 l.TextTruncate=Enum.TextTruncate.AtEnd
 riders[i]=l
end
-- Bottom row: torch colors.
label(card,"FLASHLIGHT",24,306,200,18,12,muted,mono)
local swatches={}
for i,t in Config.TorchColors or {} do
 local b=button(card,"",24+(i-1)*120,326,112,52)
 b.TextWrapped=true b.TextSize=12
 local chip=corner(new("Frame",b,{BackgroundColor3=color(t.hex),BorderSizePixel=0,Size=U(0,12,0,12),Position=U(0,8,0,8)}),6)
 chip.Name="Chip"
 swatches[i]={button=b,data=t}
 b.Activated:Connect(function()
  if (me:GetAttribute("TotalEscapes") or 0)>=t.escapes then signal:FireServer("Torch",t.id) end
 end)
end
local hideButton=button(card,"Look around",24,394,142,40)
hideButton.TextSize=13
local shopButton=button(card,"Shop",172,394,142,40)
shopButton.Name="Shop" shopButton.TextSize=13
local note=label(card,"",330,394,286,40,12,muted,plain)
note.TextWrapped=true
local leaveButton=button(card,"Leave circle",330,394,286,40)
leaveButton.Name="LeaveCircle"
leaveButton.Activated:Connect(function()
 local bay=myBay()
 if bay then signal:FireServer("LeaveCircle",bay.Name) end
end)
-- Shop: flashlight skins (Skins module) and the emotes pass. Pass id 0 = not set up yet ("coming soon").
local shop=corner(new("Frame",card,{Name="ShopPanel",BackgroundColor3=color(ink),BorderSizePixel=0,Size=U(1,0,1,0),Visible=false,ZIndex=5}),10)
label(shop,"SHOP",24,18,200,30,24,paper).ZIndex=6
local shopClose=button(shop,"Back",W-24-120,16,120,36)
shopClose.ZIndex=6
local function passRow(y,pass,title)
 label(shop,title,24,y,300,22,15,paper,plain).ZIndex=6
 local info=label(shop,"",24,y+22,300,18,12,muted,plain)
 info.ZIndex=6
 local buy=button(shop,"",W-24-200,y+2,200,36)
 buy.ZIndex=6 buy.Name="Buy"..pass
 buy.Activated:Connect(function() signal:FireServer("Buy",pass) end)
 return buy,info
end
local skinBuy,skinInfo=passRow(64,"FlashlightSkins","Flashlight skins")
local emoteBuy,emoteInfo=passRow(114,"Emotes","Lobby emotes")
label(shop,"SKINS",24,166,200,18,12,muted,mono).ZIndex=6
local skinGrid=new("ScrollingFrame",shop,{BackgroundTransparency=1,BorderSizePixel=0,Size=U(0,W-48,0,H-200),Position=U(0,24,0,188),
 CanvasSize=U(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ZIndex=6,Selectable=false})
new("UIGridLayout",skinGrid,{CellSize=U(0,140,0,56),CellPadding=U(0,8,0,8),SortOrder=Enum.SortOrder.LayoutOrder})
local skinButtons={}
local Skins={}
local function skinCard(id,name,beam,order)
 local b=button(skinGrid,"",0,0,140,56)
 b.ZIndex=7 b.LayoutOrder=order b.TextWrapped=true b.TextSize=13 b.Name="Skin_"..(id=="" and "None" or id)
 if beam then
  local chip=corner(new("Frame",b,{BackgroundColor3=beam,BorderSizePixel=0,Size=U(0,12,0,12),Position=U(0,8,0,8),ZIndex=8}),6)
  chip.Name="Chip"
 end
 b.Activated:Connect(function() signal:FireServer("Skin",id) end)
 skinButtons[id]={button=b,name=name}
end
skinCard("","No skin",nil,0)
task.spawn(function()
 local module=Storage:WaitForChild("Skins",20)
 local ok,list=pcall(function() return module and require(module) end)
 if not ok or type(list)~="table" then return end
 Skins=list
 for i,s in ipairs(list) do
  if type(s)=="table" and type(s.Id)=="string" then skinCard(s.Id,tostring(s.Name or s.Id),typeof(s.Beam)=="Color3" and s.Beam or nil,i) end
 end
end)
local function skinFree(id)
 for _,s in ipairs(Skins) do if s.Id==id then return s.Free==true end end
 return false
end
local shopOpen=false
local function openShop(on)
 shopOpen=on
 shop.Visible=on
 if Input.PreferredInput==Enum.PreferredInput.Gamepad then GuiService.SelectedObject=on and shopClose or shopButton end
end
shopButton.Activated:Connect(function() openShop(true) end)
shopClose.Activated:Connect(function() openShop(false) end)
local function paintShop()
 for pass,b in {FlashlightSkins=skinBuy,Emotes=emoteBuy} do
  local id=Config.Passes and Config.Passes[pass] or 0
  local own=me:GetAttribute("Owns"..pass)==true
  b.Text=own and "Owned  ✓" or id>0 and "Buy" or "Coming soon"
  b.AutoButtonColor=not own and id>0
  b.TextColor3=color((own or id==0) and muted or paper)
 end
 skinInfo.Text="Beams and bodies for your flashlight. Others see it in your hand."
 emoteInfo.Text="Wave and Point are free. Unlock every dance in the waiting room."
 local current=me:GetAttribute("Skin") or ""
 local owns=me:GetAttribute("OwnsFlashlightSkins")==true
 for id,entry in skinButtons do
  local usable=id=="" or owns or skinFree(id)
  entry.button.Text=(id~="" and "    " or "")..entry.name..(id==current and "  ✓" or usable and "" or "  🔒")
  entry.button.BackgroundColor3=color(id==current and "2f6b5c" or slate)
  entry.button.TextColor3=color(usable and paper or "5c6b70")
 end
end
-- How to play: the night in three steps, what to know, and the controls.
local help=corner(new("Frame",card,{Name="HowTo",BackgroundColor3=color(ink),BorderSizePixel=0,Size=U(1,0,1,0),Visible=false,ZIndex=10}),10)
local function hl(str,x,y,w,h,size,tint,font,align)
 local l=label(help,str,x,y,w,h,size,tint,font,align)
 l.ZIndex=11 l.TextWrapped=true l.TextYAlignment=Enum.TextYAlignment.Top
 return l
end
new("Frame",help,{BackgroundColor3=color(gold),BorderSizePixel=0,Size=U(0,43,0,4),Position=U(0,24,0,20),ZIndex=11})
hl("HOW TO PLAY",24,30,300,30,24,paper,bold)
hl("Vote for a map, then walk into a circle. Only the host can start.",24,60,520,18,13,muted,plain)
local helpClose=button(help,"Got it",W-24-140,18,140,40)
helpClose.Name="GotIt" helpClose.ZIndex=12 helpClose.BackgroundColor3=color("2f6b5c")
local steps={
 {"Fix the fuse boxes","Start at South Feeder. Use an amber box and solve its repair puzzle. Search buildings for the rest."},
 {"Switch on the relay","Each district has one relay outside. Switch it on and its streets light up."},
 {"Castle, key, bus","All three lit opens the castle. Take the bus key from the top floor and race it to the bus."},
}
for i,s in steps do
 local tile=corner(new("Frame",help,{BackgroundColor3=color("172a33"),BorderSizePixel=0,Size=U(0,190,0,120),Position=U(0,24+(i-1)*199,0,88),ZIndex=11}),8)
 tile.Name="Step"..i
 local badge=corner(new("TextLabel",tile,{Text=tostring(i),Font=bold,TextSize=20,TextColor3=color(ink),BackgroundColor3=color(gold),
  BorderSizePixel=0,Size=U(0,32,0,32),Position=U(0,10,0,10),ZIndex=12}),16)
 badge.Name="Badge"
 local t=label(tile,s[1],50,10,132,32,15,paper,bold)
 t.ZIndex=12 t.TextWrapped=true
 local b=label(tile,s[2],10,50,172,64,12,muted,plain)
 b.ZIndex=12 b.TextWrapped=true b.TextYAlignment=Enum.TextYAlignment.Top
end
hl("GOOD TO KNOW",24,218,200,16,11,teal,mono)
local tips={
 "Locked house? The gold marker leads you to its key.",
 "He's close: hide in a closet or under a bed.",
 "A teammate is down: hold Use on them to help them up.",
 "Voices in the fog are him. Don't follow them.",
}
for i,t in tips do
 hl("•  "..t,24+((i-1)%2)*298,236+math.floor((i-1)/2)*36,290,34,12,paper,plain)
end
hl("CONTROLS",24,314,200,16,11,teal,mono)
local controlCols={
 {"keys","PC","Move  WASD\nRun  Shift\nUse  hold E\nLight  F   •   Map  M\nPing  G"},
 {"touch","PHONE","Move  left thumbstick\nUse  tap and hold\nRun, Light, Map, Ping:\nthe buttons on screen"},
 {"pad","CONTROLLER","Move  left stick   •   Run  L3\nUse  hold X\nLight  Y   •   Map  B\nPing  D-pad up"},
}
local controlHeads={}
for i,c in controlCols do
 controlHeads[c[1]]=hl(c[2],24+(i-1)*199,332,190,16,12,muted,mono)
 local body=hl(c[3],24+(i-1)*199,350,190,80,12,paper,mono)
 body.TextSize=12 body.LineHeight=1.1
end
local helpOpen=false
local function openHelp(on)
 helpOpen=on
 help.Visible=on
 gui:SetAttribute("HelpOpen",on)
 if not on and me:GetAttribute("SeenGuide")~=true then signal:FireServer("Setting","SeenGuide",true) end
 if Input.PreferredInput==Enum.PreferredInput.Gamepad then GuiService.SelectedObject=on and helpClose or helpButton end
end
helpButton.Activated:Connect(function() openHelp(true) end)
helpClose.Activated:Connect(function() openHelp(false) end)
-- Emote wheel: free emotes for everyone, the rest with the Emotes pass. Plays on your own character in the lobby.
local wheel=new("Frame",screen,{Name="EmoteWheel",BackgroundTransparency=1,Size=U(0,0,0,0),Visible=false})
local wheelScale=new("UIScale",wheel,{Scale=1})
local emoteToggle=corner(new("TextButton",screen,{Name="EmoteButton",Text="Emotes",Font=bold,TextSize=15,TextColor3=color(paper),BackgroundColor3=color(ink),
 BackgroundTransparency=.1,BorderSizePixel=0,Size=U(0,120,0,44),Visible=false,Selectable=true}))
emoteToggle:SetAttribute("Panel",true)
local emoteScale=new("UIScale",emoteToggle,{Scale=1})
local playing,track=nil,nil
local function stopEmote()
 if track then track:Stop(.2) track=nil end
 playing=nil
 gui:SetAttribute("Emote","")
end
local function playEmote(e)
 local own=e.free or me:GetAttribute("OwnsEmotes")==true
 if not own then signal:FireServer("Buy","Emotes") return end
 local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 local animator=h and h:FindFirstChildOfClass("Animator")
 if not animator then return end
 stopEmote()
 local anim=Instance.new("Animation")
 anim.AnimationId="rbxassetid://"..e.anim
 local ok,t=pcall(function() return animator:LoadAnimation(anim) end)
 if not ok or not t then return end
 track=t
 playing=e.id
 t.Priority=Enum.AnimationPriority.Action
 t:Play(.2)
 gui:SetAttribute("Emote",e.id)
 local moved
 moved=h.Running:Connect(function(speed)
  if speed>1.5 and track==t then stopEmote() end
  if track~=t and moved then moved:Disconnect() end
 end)
end
local emoteButtons={}
for i,e in Config.Emotes or {} do
 local a=(i-1)/#Config.Emotes*math.pi*2-math.pi/2
 local b=corner(new("TextButton",wheel,{Name="Emote_"..e.id,Text=e.id,Font=bold,TextSize=14,TextColor3=color(paper),BackgroundColor3=color(ink),
  BackgroundTransparency=.08,BorderSizePixel=0,Size=U(0,96,0,40),AnchorPoint=Vector2.new(.5,.5),Position=U(0,math.cos(a)*120,0,math.sin(a)*120),Selectable=true}),20)
 b.Activated:Connect(function() playEmote(e) wheel.Visible=false end)
 emoteButtons[e.id]={button=b,data=e}
end
local function openWheel(on)
 wheel.Visible=on
 if Input.PreferredInput==Enum.PreferredInput.Gamepad then
  local first=Config.Emotes and Config.Emotes[1] and emoteButtons[Config.Emotes[1].id]
  GuiService.SelectedObject=on and first and first.button or nil
 end
end
emoteToggle.Activated:Connect(function() openWheel(not wheel.Visible) end)
-- Collapsed bar while looking around.
local bar=corner(new("TextButton",screen,{Name="LobbyBar",Text="",Font=bold,TextSize=15,TextColor3=color(paper),BackgroundColor3=color(ink),
 BackgroundTransparency=.1,BorderSizePixel=0,Size=U(0,300,0,44),Visible=false,Selectable=true}))
bar:SetAttribute("Panel",true)
local barScale=new("UIScale",bar,{Scale=1})
-- A visible modal button frees the mouse from first-person lock while the panel is open.
local modal=new("TextButton",screen,{Name="Cursor",Text="",BackgroundTransparency=1,Size=U(0,0,0,0),Modal=true,Visible=false,Selectable=false})
local collapsed=true
classic.Activated:Connect(function() signal:FireServer("Vote","Classic") end)
normal.Activated:Connect(function() signal:FireServer("Difficulty","Normal") end)
nightmare.Activated:Connect(function() signal:FireServer("Difficulty","Nightmare") end)
hunter.Activated:Connect(function()
 local bay=myBay()
 if bay and (bay:GetAttribute("Count") or 0)>=Config.HunterMinPlayers then signal:FireServer("Vote","Hunter") end
end)
local function collapse(on)
 collapsed=on
 if on and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(card) then GuiService.SelectedObject=bar end
 if not on and Input.PreferredInput==Enum.PreferredInput.Gamepad then GuiService.SelectedObject=startButton end
end
startButton.Activated:Connect(function()
 local bay=myBay()
 if not bay then collapse(true)
 elseif bay:GetAttribute("HostId")==me.UserId and night:GetAttribute("Phase")=="Lobby" and (bay:GetAttribute("PartyMissing") or 0)==0 then
  signal:FireServer("StartRound",bay.Name)
 end
end)
hideButton.Activated:Connect(function() collapse(true) end)
bar.Activated:Connect(function()
 if me:GetAttribute("PartyInvite") then station("Party") else collapse(false) end
end)
-- X is also the button for the consoles and kiosks. While one of their prompts is up it belongs to the prompt.
local prompted={}
do
 local service=game:GetService("ProximityPromptService")
 service.PromptShown:Connect(function(p) prompted[p]=true end)
 service.PromptHidden:Connect(function(p) prompted[p]=nil end)
end
Input.InputBegan:Connect(function(k,processed)
 if not gui.Enabled or me:GetAttribute("ConcourseOpen") then return end
 if k.KeyCode==Enum.KeyCode.Tab or (k.KeyCode==Enum.KeyCode.ButtonSelect and not processed) then collapse(not collapsed) end
 if processed then return end
 if k.KeyCode==Enum.KeyCode.B or (k.KeyCode==Enum.KeyCode.ButtonX and next(prompted)==nil) then openWheel(not wheel.Visible) end
 if k.KeyCode==Enum.KeyCode.H and not collapsed then openHelp(not helpOpen) end
end)
local function paint(b,on,enabled)
 b.BackgroundColor3=color(on and "2f6b5c" or slate)
 b.TextColor3=color(enabled==false and "5c6b70" or paper)
 b.AutoButtonColor=enabled~=false
end
local wasOpen,lastBay=false,nil
local function refresh()
 -- The training fuse box and the departing bus take the whole screen.
 local open=(night:GetAttribute("Phase")=="Lobby" or me:GetAttribute("InDepot")==true)
  and not me:GetAttribute("FuseOpen") and not me:GetAttribute("BusFilm")
 local bay=myBay()
 gui.Enabled=open
 if open and not wasOpen then
  collapse(not bay)
 elseif open and bay~=lastBay and not shopOpen and not helpOpen then
  collapse(not bay)
 end
 wasOpen,lastBay=open,bay
 local atStation=me:GetAttribute("ConcourseOpen")~=nil
 screen.Visible=not atStation
 if night:GetAttribute("Phase")=="Night" and not me:GetAttribute("InDepot") then drawRoads(false) end
 if not open or atStation then
  gui:SetAttribute("CardOpen",atStation)
  modal.Visible=false
  wheel.Visible=false
  emoteToggle.Visible=false
  if shopOpen then openShop(false) end
  if helpOpen then help.Visible=false helpOpen=false gui:SetAttribute("HelpOpen",false) end
  if playing then stopEmote() end
  if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then GuiService.SelectedObject=nil end
  return
 end
 local test=gui:GetAttribute("TestViewport")
 local area=typeof(test)=="Vector2" and test or screen.AbsoluteSize
 screen.Size=typeof(test)=="Vector2" and U(0,test.X,0,test.Y) or U(1,0,1,0)
 local main=me.PlayerGui:FindFirstChild("LastBus")
 local zone=main and main:GetAttribute("ChatZone")
 local cw,ch=0,0
 if typeof(zone)=="Vector2" then cw,ch=zone.X,zone.Y end
 -- On touch keep the right edge clear of the jump button.
 local touch=(main and main:GetAttribute("ForceTouch")) or Input.PreferredInput==Enum.PreferredInput.Touch
 local room=area.X-(touch and (math.min(area.X,area.Y+58)<=500 and 95 or 170) or 0)
 local s=math.min((room-24)/W,(area.Y-24)/H,1.15)
 local x,y=room/2-W*s/2,area.Y/2-H*s/2
 if x<cw and y<ch then
  local sa=math.min((room-cw-24)/W,(area.Y-24)/H,1.15)
  local sb=math.min((room-24)/W,(area.Y-ch-24)/H,1.15)
  if sa>=sb then s,x,y=sa,cw+(room-cw)/2-W*sa/2,area.Y/2-H*sa/2
  else s,x,y=sb,room/2-W*sb/2,ch+(area.Y-ch)/2-H*sb/2 end
 end
 scale.Scale=s
 card.Position=U(0,x,0,y)
 local bs=math.clamp(math.min(area.X/790,area.Y/480),.62,1.14)
 barScale.Scale=bs
 bar.Position=U(0,area.X-16-48*bs-300*bs,0,12)
 card.Visible=not collapsed
 gui:SetAttribute("CardOpen",not collapsed)
 bar.Visible=collapsed
 modal.Visible=not collapsed or wheel.Visible
 -- Emotes: a button beside the lobby bar while you look around, and the wheel around the screen centre.
 local hasBody=me.Character and me.Character:FindFirstChildOfClass("Humanoid")~=nil
 emoteToggle.Visible=collapsed and hasBody
 emoteScale.Scale=bs
 emoteToggle.Position=U(0,area.X-16-48*bs-300*bs-8*bs-120*bs,0,12)
 emoteToggle.Text=(Input.PreferredInput==Enum.PreferredInput.Gamepad and "X  " or Input.PreferredInput==Enum.PreferredInput.Touch and "" or "B  ").."Emotes"
 if not collapsed or not hasBody then wheel.Visible=false end
 wheelScale.Scale=bs
 wheel.Position=U(0,area.X/2,0,area.Y/2)
 for id,entry in emoteButtons do
  local own=entry.data.free or me:GetAttribute("OwnsEmotes")==true
  entry.button.Text=id..(own and "" or "  🔒")
  entry.button.BackgroundColor3=color(playing==id and "2f6b5c" or ink)
 end
 gui:SetAttribute("WheelOpen",wheel.Visible)
 gui:SetAttribute("ShopOpen",shopOpen)
 if shopOpen then paintShop() end
 local count=bay and bay:GetAttribute("Count") or 0
 local host=bay and bay:GetAttribute("HostId")
 local busy=night:GetAttribute("Phase")~="Lobby"
 local missing=bay and bay:GetAttribute("PartyMissing") or 0
 local canStart=host==me.UserId and not busy and missing==0
 local leaving=me:GetAttribute("Departing")
 heading.Text=bay and ("BAY 0%s    %d / %d"):format(bay.Name,count,Config.Cap) or "BRIAR GLEN"
 hostLine.Text=bay and (host==me.UserId and "YOU ARE THE HOST" or "HOST  "..(bay:GetAttribute("HostName") or "")) or "ROUTE 07"
 startButton.Text=leaving and "Boarding…" or not bay and "Find a circle" or busy and "Round in progress" or canStart and "Start round" or "Waiting for host"
 if missing>0 then startButton.Text=("Waiting for %d party rider%s"):format(missing,missing==1 and "" or "s") end
 mapButton.Text=bay and ("Map vote    •    "..(bay:GetAttribute("Map") or "Briar Glen"))
  or ("Map vote    •    "..(me:GetAttribute("MapVote") or "Choose"))
 local invited=me:GetAttribute("PartyInvite")
 partyButton.Text=invited and "Invite!" or me:GetAttribute("PartyHostId") and "My party" or "Party"
 partyButton.TextColor3=color(invited and gold or teal)
 paint(startButton,false,canStart or not bay)
 if canStart then startButton.BackgroundColor3=color(gold) startButton.TextColor3=color(ink) end
 leaveButton.Visible=bay~=nil
 note.Visible=not bay
 roster.Visible=bay~=nil
 preview.Visible=not bay
 if not collapsed and not bay then drawRoads(true) end
 for _,l in riders do l.Text="" end
 local index=0
 local tally={Classic=0,Hunter=0,Normal=0,Nightmare=0}
 for _,p in Players:GetPlayers() do
  if not bay or p:GetAttribute("Bay")~=bay.Name then continue end
  index+=1
  local l=riders[index]
  if l then
   l.Text=(p.UserId==host and "★ " or "")..p.DisplayName
   l.TextColor3=color(p.UserId==host and gold or p==me and teal or paper)
  end
  local v,dv=p:GetAttribute("Vote"),p:GetAttribute("DiffVote")
  if tally[v] then tally[v]+=1 end
  if tally[dv] then tally[dv]+=1 end
 end
 for key,tag in voteTags do tag.Text=tally[key]>0 and tostring(tally[key]) or "" end
 local pad0=Input.PreferredInput==Enum.PreferredInput.Gamepad
 helpButton.Text=(pad0 and "" or Input.PreferredInput==Enum.PreferredInput.Touch and "" or "H  ").."How to play"
 local kind=Input.PreferredInput==Enum.PreferredInput.Touch and "touch" or pad0 and "pad" or "keys"
 for k,head in controlHeads do head.TextColor3=color(k==kind and gold or muted) end
 local vote=me:GetAttribute("Vote") or "Classic"
 local hunterOk=count>=(Config.HunterMinPlayers or 3)
 paint(classic,bay and vote=="Classic",bay~=nil)
 paint(hunter,vote=="Hunter" and hunterOk,hunterOk)
 local nextMode=bay and bay:GetAttribute("Mode") or "Classic"
 local level=me:GetAttribute("DiffVote") or ""
 local nextLevel=bay and bay:GetAttribute("Difficulty") or "Normal"
 paint(normal,bay and level=="Normal",bay~=nil)
 paint(nightmare,bay and level=="Nightmare",bay~=nil)
 modeNote.Text=not bay and "Walk into a circle to join or host a group.\nOnly the host can start the round."
  or (hunterOk and "In Hunter, one player is the Night Caller." or "Hunter needs "..Config.HunterMinPlayers.." players.")
  .."\nLeading  "..string.upper(nextMode).."  •  "..string.upper(nextLevel)
 if me:GetAttribute("TravelError") then modeNote.Text="Boarding failed. Please try again." end
 modeNote.TextColor3=color(paper)
 local escapes=me:GetAttribute("TotalEscapes") or 0
 local torch=me:GetAttribute("Torch") or (Config.TorchColors and Config.TorchColors[1].hex)
 for _,sw in swatches do
  local t=sw.data
  local unlocked=escapes>=t.escapes
  sw.button.Text=unlocked and "    "..t.id or "Escape "..t.escapes..(t.escapes==1 and " time" or " times")
  paint(sw.button,torch==t.hex,unlocked)
 end
 note.Text=string.format("%d escapes  •  %d rescues",escapes,me:GetAttribute("TotalRescues") or 0)
 local pad=Input.PreferredInput==Enum.PreferredInput.Gamepad
 hideButton.Text=(pad and "Select  " or Input.PreferredInput==Enum.PreferredInput.Touch and "" or "Tab  ").."Look around"
 local hint=bay and ("Bay 0"..bay.Name.."   •   "..count.." / "..Config.Cap) or "Walk into a circle to join"
 if invited then hint="Party invite  •  View"
 elseif me:GetAttribute("BayBlocked") then hint=me:GetAttribute("BayBlocked")
 elseif not bay and me:GetAttribute("PartyHostId") then hint=me:GetAttribute("PartyHostId")==me.UserId and "Host a private circle" or "Follow your party host" end
 if leaving then hint="Boarding…" elseif me:GetAttribute("TravelError") then hint="Boarding failed. Try again." end
 bar.Text=(pad and "Select   " or touch and "" or "Tab   ")..hint
 if pad and not GuiService.SelectedObject then GuiService.SelectedObject=collapsed and bar or startButton end
 gui:SetAttribute("Rendered",true)
end
local acc=0
Run.Heartbeat:Connect(function(dt)
 Terminals.step(dt,night:GetAttribute("Phase")=="Lobby" or me:GetAttribute("InDepot")==true or me:GetAttribute("BusFilm")=="Depot")
 acc+=dt
 if acc<.1 then return end
 acc=0
 refresh()
end)
