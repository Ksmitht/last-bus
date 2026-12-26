-- Tickets, gear, challenges, records and the journal. Depot kiosks and the trophy open one panel.
-- A small card next to the results shows what the night paid, a chip in the
-- depot shows level and tickets, and other players wear their level and title over their heads there.
-- Mouse, touch and gamepad. The server decides everything (Rewards.server); this only asks and draws.
-- Tests: gui attributes TestViewport, Open (page or ""), Message, Payout, Rendered; BindableEvent gui.Show (page or nil).
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Actions=game:GetService("ContextActionService")
local GuiService=game:GetService("GuiService")
local Tween=game:GetService("TweenService")
local SoundService=game:GetService("SoundService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Rules=require(Storage:WaitForChild("Rewards"))
local playTape=require(script.Parent:WaitForChild("TapeDeck"))
local Score=require(Storage:WaitForChild("Score"))
local call=night:WaitForChild("RewardsCall",60)
local news=night:WaitForChild("RewardsNews",60)
if not call or not news then return end
local U,V,hex=UDim2.new,Vector3.new,Color3.fromHex
local ink,well,tile,slate,paper,muted,dim,teal,green,gold,alert="101e26","0b161c","172a33","26363d","fff2d9","a1b8bb","5c6b70","7de6c6","2f6b5c","ffc273","ff947e"
local bold,mono,plain=Enum.Font.GothamBold,Enum.Font.Code,Enum.Font.GothamMedium
local left,center,right=Enum.TextXAlignment.Left,Enum.TextXAlignment.Center,Enum.TextXAlignment.Right
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function corner(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r or 8)}) return o end
local function frame(parent,name,fill,size,pos)
 return new("Frame",parent,{Name=name,BorderSizePixel=0,BackgroundColor3=hex(fill or ink),BackgroundTransparency=fill and 0 or 1,
  Size=size or U(1,0,1,0),Position=pos or U()})
end
local function label(parent,name,text,size,tint,font,box,pos,align)
 return new("TextLabel",parent,{Name=name,Text=text,TextSize=size,TextColor3=hex(tint or paper),Font=font or bold,BackgroundTransparency=1,
  Size=box,Position=pos or U(),TextXAlignment=align or left,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,name,text,size,box,pos)
 return corner(new("TextButton",parent,{Name=name,Text=text,TextSize=size,Font=bold,TextColor3=hex(paper),BackgroundColor3=hex(slate),
  BorderSizePixel=0,AutoButtonColor=true,Selectable=true,Size=box,Position=pos or U()}))
end
local function number(n)
 local s=tostring(math.floor(n))
 local done
 repeat s,done=s:gsub("^(%d+)(%d%d%d)","%1 %2") until done==0
 return s
end
local function pad() return Input.PreferredInput==Enum.PreferredInput.Gamepad end
local function sound(name,gain,speed) pcall(Score.play,name,SoundService,gain,speed,true) end

local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBusRewards",ResetOnSpawn=false,DisplayOrder=11,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
gui:SetAttribute("Open","")
local screen=frame(gui,"Root")
local S=nil -- the server's last state
local page="" -- open page, "" when closed
local from=nil -- the kiosk it was opened at

-- The panel ----------------------------------------------------------------------------------------------------
local shade=frame(screen,"Shade","060c10",U(1,0,1,80),U(0,0,0,-80))
shade.BackgroundTransparency=.42 shade.Active=true shade.Visible=false
local panel=corner(frame(screen,"Book",ink,U(0,720,0,440)),10)
panel.Visible=false panel.Active=true
panel.SelectionGroup=true
for _,side in {"Up","Down","Left","Right"} do panel["SelectionBehavior"..side]=Enum.SelectionBehavior.Stop end
local scale=new("UIScale",panel,{Scale=1})
new("UIStroke",panel,{Color=hex("3a4d55"),Thickness=1})
frame(panel,"Tick",gold,U(0,43,0,4),U(0,20,0,14))
local who=label(panel,"Level","",19,paper,bold,U(1,-250,0,24),U(0,20,0,22))
local track=corner(frame(panel,"Track",slate,U(0,190,0,6),U(0,20,0,52)),3)
local fill=corner(frame(track,"Fill",teal,U(0,0,1,0)),3)
local toNext=label(panel,"Next","",11,muted,mono,U(1,-380,0,14),U(0,220,0,48))
local purse=label(panel,"Tickets","",20,gold,bold,U(0,150,0,40),U(1,-220,0,14),right)
-- Modal: frees the mouse from first person while the panel is open.
local close=button(panel,"Close","✕",18,U(0,52,0,48),U(1,-64,0,10))
close.Modal=true
local tabs=frame(panel,"Tabs",nil,U(1,-40,0,40),U(0,20,0,66))
new("UIListLayout",tabs,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
local message=label(panel,"Message","",12,muted,plain,U(1,-40,0,22),U(0,20,1,-28))
message.TextWrapped=true
local pages,tabButtons,order={},{},{"Gear","Challenges","Records","Titles","Journal"}
for i,name in order do
 local b=button(tabs,name,name,14,U(1/#order,-5,1,0))
 b.LayoutOrder=i
 tabButtons[name]=b
 pages[name]=new("ScrollingFrame",panel,{Name=name.."Page",BackgroundTransparency=1,BorderSizePixel=0,Position=U(0,20,0,114),Size=U(1,-32,1,-146),
  CanvasSize=U(),ScrollBarThickness=5,ScrollBarImageColor3=hex(muted),ScrollingDirection=Enum.ScrollingDirection.Y,Selectable=false,Visible=false})
end
local hints={Journal="Find tapes in town. Witness the Night Caller to learn his habits.",Gear="Everyone sees your pack and outfit. Your flashlight is yours to see.",Challenges="Finish a night to get paid. Weekly runs reset Mondays at 00:00 UTC.",
 Records="Hard escapes pay "..Rules.AchievementTickets.." tickets once, and unlock a title.",Titles="Your title shows under your name in the depot."}
local messageUntil=0
local function say(text,tint,seconds)
 message.Text=text
 message.TextColor3=hex(tint or muted)
 messageUntil=os.clock()+(seconds or 4)
 gui:SetAttribute("Message",text)
end
local function ready() return S~=nil and S.ready==true end

-- Asking the server: one request at a time.
local waiting=false
local armed,armedUntil=nil,0 -- a purchase takes a second press
local paint
local laidOut=nil -- panel width the pages were last laid out for
local function ask(action,a,b,done)
 if waiting then return end
 waiting=true
 task.spawn(function()
  local sent,ok,text=pcall(function() return call:InvokeServer(action,a,b) end)
  waiting=false
  if not sent then ok,text=false,"No answer from the server. Try again." end
  if ok then done(text) elseif text and text~="" then say(text,alert) sound("Click",.35,.7) end
  paint()
 end)
end

-- Gear: a row per slot, the default first. Each card shows the real model.
local cards={}
local looks={Torch=V(-.85,.38,-.6),Pack=V(.5,.32,.85),Coat=V(-.38,.2,-.93)}
local function preview(card,name,slot)
 task.spawn(function()
  local art=Storage:WaitForChild("PolishArt",60)
  local source=art and art:FindFirstChild(name)
  if not source or not source:IsA("Model") then return end
  local model=source:Clone()
  model.Parent=card.view
  local at,size=model:GetBoundingBox()
  local cam=new("Camera",card.view,{FieldOfView=28})
  card.view.CurrentCamera=cam
  local away=size.Magnitude*.5/math.tan(math.rad(14))*.92
  function card.turn(angle)
   cam.CFrame=CFrame.lookAt(at.Position+CFrame.Angles(0,angle,0)*looks[slot].Unit*away,at.Position)
  end
  card.turn(0)
  card.empty.Visible=false
 end)
end
local function gearCard(slot,item,index)
 local id=item and item.Id or ""
 local b=button(pages.Gear,item and "Item_"..id or "Default_"..slot.Id,"",14,U(0,160,0,166))
 b.BackgroundColor3=hex(tile)
 local card={button=b,slot=slot.Id,item=item,id=id}
 card.edge=new("UIStroke",b,{Color=hex(teal),Thickness=2,Transparency=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
 card.view=corner(new("ViewportFrame",b,{Name="View",BackgroundColor3=hex(item and Rules.Sets[item.Style].Hex or well):Lerp(hex(well),.72),BorderSizePixel=0,
  Size=U(1,-12,0,78),Position=U(0,6,0,6),Ambient=Color3.fromRGB(150,158,168),LightColor=Color3.fromRGB(255,240,214),LightDirection=V(.6,-1,.75)}),6)
 card.empty=label(card.view,"Empty",item and Rules.Sets[item.Style].Name:upper() or "NONE",12,muted,mono,U(1,0,1,0),nil,center)
 label(b,"Slot",(item and Rules.Sets[item.Style].Name or slot.Name):upper(),10,item and Rules.Sets[item.Style].Trim or teal,mono,U(1,-16,0,12),U(0,8,0,87))
 label(b,"Name",item and item.Name or slot.Base,13,paper,bold,U(1,-14,0,16),U(0,8,0,99))
 local blurb=label(b,"Blurb",item and item.Blurb or "Comes with every survivor.",10,muted,plain,U(1,-14,0,24),U(0,8,0,115))
 blurb.TextWrapped=true blurb.TextYAlignment=Enum.TextYAlignment.Top
 card.pill=corner(new("TextLabel",b,{Name="Action",Font=bold,TextSize=12,Text="",TextColor3=hex(paper),BackgroundColor3=hex(slate),BorderSizePixel=0,
  Size=U(1,-12,0,22),Position=U(0,6,1,-27)}),5)
 card.index=index
 if item or slot.Id=="Torch" then preview(card,slot.Id..(item and item.Style or 0),slot.Id) end
 local function press()
  if waiting then return end
  if not ready() then say("Your saved progress is still loading.",alert) return end
  if S.equip[slot.Id]==id then return end
  if not item or S.owned[id] then
   ask("Equip",slot.Id,id,function() sound("Rustle",.4,1.2) say(item and "Wearing the "..item.Name.."." or slot.Name.." back to the default.",teal) end)
   return
  end
  local ok,why=Rules.canBuy({Owned=S.owned,Tickets=S.tickets,XP=S.xp},id)
  if not ok then
   armed=nil
   say(why,alert)
   sound("Click",.35,.7)
  elseif armed~=id then
   armed,armedUntil=id,os.clock()+4
   say("Press again to buy the "..item.Name.." for "..item.Cost.." tickets.",gold)
   sound("Click",.4,1.2)
  else
   armed=nil
   ask("Buy",id,nil,function(text)
    sound("Keys",.5,1.1)
    say(text,teal,6)
    card.edge.Transparency=0
    card.view.BackgroundColor3=hex(gold)
    Tween:Create(card.view,TweenInfo.new(.8),{BackgroundColor3=hex(Rules.Sets[item.Style].Hex):Lerp(hex(well),.72)}):Play()
   end)
  end
  paint()
 end
 b.Activated:Connect(press)
 b.MouseEnter:Connect(function() card.hover=true end)
 b.MouseLeave:Connect(function() card.hover=false end)
 table.insert(cards,card)
end
do
 local i=0
 for _,slot in Rules.Slots do
  i+=1
  gearCard(slot,nil,i)
  for _,item in Rules.Items do
   if item.Slot==slot.Id then i+=1 gearCard(slot,item,i) end
  end
 end
end

-- Challenges, and what a night pays.
local rows,pays={},{}
local resets,payHead,payExtra
do
 local p=pages.Challenges
 label(p,"Head","TODAY",12,teal,mono,U(.5,0,0,18))
 resets=label(p,"Resets","",12,gold,mono,U(.5,-10,0,18),U(.5,0,0,0),right)
 for i=1,3 do
  local f=corner(frame(p,"Challenge"..i,tile,U(1,-10,0,54),U(0,0,0,24+(i-1)*60)),7)
  local text=label(f,"Text","",15,paper,bold,U(1,-130,0,22),U(0,12,0,7))
  text.TextWrapped=true
  local pay=label(f,"Pay","",13,gold,bold,U(0,110,0,22),U(1,-122,0,7),right)
  local bar=corner(frame(f,"Bar",slate,U(1,-110,0,8),U(0,12,0,36)),4)
  local inside=corner(frame(bar,"Fill",gold,U(0,0,1,0)),4)
  local have=label(f,"Have","",12,muted,mono,U(0,80,0,16),U(1,-92,0,32),right)
  rows[i]={frame=f,text=text,pay=pay,bar=bar,fill=inside,have=have}
 end
 payHead=label(p,"PayHead","WHAT A NIGHT PAYS",12,teal,mono,U(1,-10,0,18))
 local P=Rules.Pay
 local list={P.Show,P.Escaped,P.Clean,P.Boxes,P.Relays,P.Rescues,P.Keys,P.Field,P.Minutes,P.Takes}
 for i,e in list do
  local f=frame(p,"Pay"..i,nil,U(.5,-10,0,20))
  label(f,"Name",e[1],12,paper,plain,U(1,-70,1,0))
  label(f,"Value",e[2]..(e[3] and " each" or ""),12,gold,mono,U(0,66,1,0),U(1,-66,0,0),right)
  pays[i]=f
 end
 payExtra=label(p,"Extra","Nightmare pays half as much again. Every new level pays "..Rules.LevelTickets..".",12,muted,plain,U(1,-10,0,32))
 payExtra.TextWrapped=true payExtra.TextYAlignment=Enum.TextYAlignment.Top
end

-- Records: lifetime numbers, last night, hard escapes.
local facts,feats={},{}
local recordsHead,lastLine
do
 local p=pages.Records
 for i,f in {{"Escapes","ESCAPES"},{"Nights","NIGHTS"},{"Clean","NEVER CAUGHT"},{"BestStreak","BEST STREAK"},{"Nightmare","NIGHTMARES"},{"Rescues","RESCUES"},
  {"Boxes","FUSE BOXES"},{"Relays","RELAYS"},{"Keys","KEYS FOUND"},{"Seconds","OUT THERE"},{"Best","BEST NIGHT"},{"Takes","TAKEN AS HIM"}} do
  local box=corner(frame(p,"Stat_"..f[1],tile,U(0,100,0,50)),6)
  local value=label(box,"Value","0",20,paper,bold,U(1,0,0,28),U(0,0,0,3),center)
  label(box,"Name",f[2],10,muted,mono,U(1,0,0,14),U(0,0,0,31),center)
  facts[i]={frame=box,value=value,key=f[1]}
 end
 lastLine=label(p,"Last","",12,gold,plain,U(1,-10,0,18))
 lastLine.TextWrapped=true
 recordsHead=label(p,"Head","",12,teal,mono,U(1,-10,0,18))
 for i,a in Rules.Achievements do
  local f=corner(frame(p,"Feat_"..a.Id,tile,U(0,300,0,46)),7)
  local mark=label(f,"Mark","",18,gold,bold,U(0,30,1,0),U(0,4,0,0),center)
  local name=label(f,"Name",a.Name,13,paper,bold,U(1,-44,0,18),U(0,38,0,5))
  local text=label(f,"Text",a.Text,11,muted,plain,U(1,-44,0,24),U(0,38,0,22))
  text.TextWrapped=true
  feats[i]={frame=f,mark=mark,name=name,text=text,id=a.Id}
 end
end

-- Titles.
local titles={}
do
 for i,t in table.clone(Rules.Titles) do titles[i+1]={title=t,id=t.Id} end
 titles[1]={id=""}
 for i,e in titles do
  local b=button(pages.Titles,"Title_"..(e.id=="" and "None" or e.id),"",14,U(0,200,0,56))
  b.BackgroundColor3=hex(tile)
  e.button=b
  e.name=label(b,"Name",e.title and e.title.Name or "No title",14,paper,bold,U(1,-24,0,20),U(0,12,0,5))
  e.note=label(b,"Note","",11,muted,plain,U(1,-20,0,26),U(0,12,0,26))
  e.note.TextWrapped=true e.note.TextYAlignment=Enum.TextYAlignment.Top
  b.Activated:Connect(function()
   if waiting or not S or S.equip.Title==e.id then return end
   ask("Equip","Title",e.id,function() sound("Click",.45,1.3) say(e.title and "You are now the "..e.title.Name.."." or "Title off.",teal) end)
  end)
 end
end

local show
local weekly,prestige,gestures,paintBook,stopTape
do
 local p=pages.Journal
 local y=0
 local function heading(text)
  local h=label(p,"Header",text,13,teal,mono,U(1,-10,0,28),U(0,0,0,y))
  y+=30
  return h
 end
 local header=heading("ROUTE 07   /   VHS")
 local function entry(parent,id,height)
  local b=button(parent,id,"",13,U(1,-10,0,height),U(0,0,0,y))
  b.BackgroundColor3=hex(tile)
  local cap=label(b,"Heading","",13,gold,mono,U(1,-20,0,20),U(0,10,0,5))
  local body=label(b,"Body","",13,paper,plain,U(1,-20,0,height-31),U(0,10,0,24))
  body.TextTruncate=Enum.TextTruncate.None
  body.TextWrapped=true
  return {box=b,cap=cap,body=body}
 end
 local tapes,notes={},{}
 local playing
 stopTape=function()
  if playing then
   local i=playing.i
   if playing.close then playing.close() end
   playing=nil
   tapes[i].body.Text="▶   "..Rules.Tapes[i][2]
   tapes[i].box.BackgroundColor3=hex(tile)
   tapes[i].cap.Text=("%02d   /   %s"):format(i,Rules.Tapes[i][1]:upper())
  end
 end
 for i,tape in Rules.Tapes do
  local row=entry(p,"Tape"..i,84)
  y+=90
  tapes[i]=row
  row.box.Activated:Connect(function()
   if not S or not S.archive["Tape"..i] then say("Find this VHS at the "..tape[1].." location.",gold) return end
   local again=playing and playing.i==i
   stopTape()
   if again then return end
   local session={i=i}
   playing=session
   row.box.BackgroundColor3=hex(well)
   sound("Click",.3,.85)
   session.close=playTape(panel,i,tape,stopTape)
  end)
 end
 for _,section in {{"ESCAPES   /   BUNKER CIRCUITS",Rules.Endings},{"THE NIGHT CALLER   /   FIELD NOTES",Rules.Notes}} do
  heading(section[1])
  for _,data in section[2] do
   local row=entry(p,data[1],99)
   y+=105
   row.box.AutoButtonColor=false
   row.box.Selectable=false
   row.data=data
   notes[data[1]]=row
  end
 end
 p.CanvasSize=U(0,0,0,y)
 weekly=entry(pages.Challenges,"Weekly",104)
 weekly.box.Activated:Connect(function()
  if not ready() then return end
  local week=Rules.week(S.day)
  if S.completed>=week then return end
  ask("Weekly",S.weekly~=week,nil,function(text) say(text,teal) end)
 end)
 prestige=entry(pages.Records,"Prestige",108)
 prestige.box.Activated:Connect(function()
  if not ready() then return end
  if Rules.level(S.xp)<Rules.MaxLevel then say("Reach level 50 to prestige.",gold) return end
  if armed~="Prestige" or os.clock()>armedUntil then
   armed,armedUntil="Prestige",os.clock()+5
   say("Press again to reset your level and XP.",alert,5)
   paint()
   return
  end
  armed=nil
  ask("Prestige",S.prestige,nil,function(text) say(text,teal,6) end)
 end)
 gestures={}
 for i,id in {"Shiver","Salute"} do
  local b=button(pages.Titles,id,id,13,U(.5,-8,0,54),U((i-1)*.5,0,0,2))
  b.TextWrapped=true
  gestures[id]=b
  b.Activated:Connect(function()
   if not ready() then return end
   ask("Gesture",id,nil,function() show(nil) end)
  end)
 end
 paintBook=function(r)
  header.Text=("ROUTE 07   /   VHS   %d OF 6"):format(Rules.tapes(S.archive))
  for i,row in tapes do
   if playing and playing.i==i then continue end
   local tape=Rules.Tapes[i]
   local owned=S.archive["Tape"..i]
   row.cap.Text=("%02d   /   %s"):format(i,tape[1]:upper())
   row.body.Text=owned and "▶   "..tape[2] or "Missing tape"
   row.body.TextColor3=hex(owned and paper or muted)
  end
  local clues={Escape="Leave town on the last bus.",Truth="Decode six tapes in the bunker, then escape.",Release="Try the other circuit with two tapes, then escape."}
  for id,row in notes do
   local found=S.archive[id]
   row.cap.Text=found and row.data[2]:upper() or "—   UNRECORDED"
   row.body.Text=found and row.data[3] or clues[id] or "Witness this behavior in the valley."
   row.body.TextColor3=hex(found and paper or muted)
  end
  local week=Rules.week(S.day)
  local contract=Rules.contract(week)
  local done,active=S.completed>=week,S.weekly==week
  weekly.cap.Text="WEEKLY   /   "..contract.Name:upper()
  weekly.body.Text=contract.Text.."  +100 tickets and the "..Rules.ItemById[contract.Item].Name..".\n"..(done and "Completed  ✓" or active and "Active  •  Press to opt out" or "Press to take this run")
  weekly.box.BackgroundColor3=hex((done or active) and green or tile)
  prestige.cap.Text=("PRESTIGE  %d   /   %s"):format(S.prestige,armed=="Prestige" and "CONFIRM RESET" or "LEVEL 50")
  prestige.body.Text="Reset to level 1 and zero XP. Keep tickets, gear, titles and records. Unlock Last Dispatcher and Salute at prestige 1, Keeper of the Seal at 3."
  for id,b in gestures do
   local unlocked=Rules.emote(r,id)
   b.Text=id.."\n"..(unlocked and "Play emote" or id=="Salute" and "Prestige once" or "Find a tape")
   b.BackgroundColor3=hex(unlocked and green or slate)
  end
 end
end

-- Drawing -----------------------------------------------------------------------------------------------------
local function level(xp)
 local n,into,need=Rules.level(xp)
 return n,need>0 and into/need or 1,into,need
end
local shownTickets=nil
local awards={}
local function lightAwards()
 if not S then return end
 for part,award in awards do
  local unlocked=S.ach[award.id]~=nil
  part.Color=unlocked and hex(gold) or award.color
  part.Material=unlocked and Enum.Material.Neon or award.material
 end
end
paint=function()
 for name,b in tabButtons do
  b.BackgroundColor3=hex(name==page and green or slate)
  b.TextColor3=hex(name==page and paper or muted)
  pages[name].Visible=name==page
 end
 if not S then
  who.Text,toNext.Text,purse.Text="Loading…","",""
  return
 end
 local n,part,into,need=level(S.xp)
 -- On a narrow panel the title goes under the level.
 local title=me:GetAttribute("Title") or ""
 local slim=laidOut~=nil and laidOut<560
 who.Text="LEVEL "..n..(title~="" and (slim and "\n" or "   •   ")..title or "")
 who.TextSize=slim and title~="" and 14 or 19
 fill.Size=U(part,0,1,0)
 toNext.Text=need>0 and into.." / "..need.." TO LEVEL "..n+1 or "TOP LEVEL"
 gui:SetAttribute("Tickets",S.tickets)
 for _,c in cards do
  local item=c.item
  local worn=S.equip[c.slot]==c.id
  if worn==false and c.id=="" then worn=Rules.style({Equip=S.equip,Owned=S.owned},c.slot)==0 end
  local text,tint,back="Wear",paper,slate
  if worn then text,tint,back="Wearing  ✓",paper,green
  elseif item and not S.owned[c.id] then
   if item.Weekly then text,tint,back="Weekly run",teal,well
   elseif n<item.Level then text,tint,back="🔒  Level "..item.Level,muted,well
   elseif armed==c.id then text,tint,back="Buy for "..item.Cost.."?",ink,teal
   elseif S.tickets<item.Cost then text,tint,back=item.Cost.." tickets",muted,slate
   else text,tint,back=item.Cost.." tickets",ink,gold end
  end
  c.pill.Text,c.pill.TextColor3,c.pill.BackgroundColor3=text,hex(tint),hex(back)
  c.edge.Transparency=worn and .15 or 1
 end
 for i,c in Rules.challenges(S.day) do
  local d,r=S.daily[i],rows[i]
  local unit=c.Unit or 1
  r.text.Text=c.Text
  r.pay.Text=d.Done and "PAID  ✓" or "+"..c.Tickets.." tickets"
  r.pay.TextColor3=hex(d.Done and teal or gold)
  r.fill.Size=U(d.Done and 1 or math.clamp(d.Have/c.Goal,0,1),0,1,0)
  r.fill.BackgroundColor3=hex(d.Done and teal or gold)
  r.have.Text=(d.Done and c.Goal or d.Have)//unit.." / "..c.Goal//unit
 end
 for _,f in facts do
  local v=f.key=="Escapes" and S.escapes or f.key=="Rescues" and S.rescues or S.stats[f.key] or 0
  f.value.Text=f.key=="Seconds" and string.format("%dh %02dm",v//3600,v%3600//60) or number(v)
 end
 local got=0
 for _,f in feats do
  local at=S.ach[f.id]
  if at then got+=1 end
  f.mark.Text=at and "★" or "☆"
  f.mark.TextColor3=hex(at and gold or dim)
  f.name.TextColor3=hex(at and paper or muted)
  f.frame.BackgroundColor3=hex(at and "2b2a22" or tile)
 end
 recordsHead.Text="HARD ESCAPES   "..got.." / "..#feats
 lightAwards()
 lastLine.Text=S.last and "Last night: "..(S.last.Outcome=="Missed" and "missed the bus" or S.last.Outcome:lower()).."  •  +"..S.last.Total.." tickets  •  +"..S.last.XP.." experience" or "Your first night is still ahead of you."
 local r={Ach=S.ach,XP=S.xp,Archive=S.archive,Prestige=S.prestige}
 paintBook(r)
 for _,e in titles do
  local open=e.id=="" or Rules.titleOpen(r,e.id)
  local worn=S.equip.Title==e.id
  e.note.Text=worn and "Wearing  ✓" or open and "Wear" or e.title.Hint or e.title.Level and "Level "..e.title.Level or Rules.AchievementById[e.title.Achievement].Text
  e.note.TextColor3=hex(worn and paper or open and teal or muted)
  e.name.TextColor3=hex(open and paper or muted)
  e.button.BackgroundColor3=hex(worn and green or tile)
  e.button.AutoButtonColor=open and not worn
 end
end

-- Lays the pages out for a panel `w` units wide.
local function arrange(w)
 if laidOut==w then return end
 laidOut=w
 local inner=w-32-12 -- 2 on the left for outlines, 10 on the right for the scroll bar
 local function grid(list,columns,height,top)
  local gap=8
  local size=math.floor((inner-(columns-1)*gap)/columns)
  for i,o in list do
   o.Size=U(0,size,0,height)
   o.Position=U(0,2+(i-1)%columns*(size+gap),0,top+math.floor((i-1)/columns)*(height+gap))
  end
  return top+math.ceil(#list/columns)*(height+gap)
 end
 local function each(list,key) local out={} for i,e in list do out[i]=e[key] end return out end
 pages.Gear.CanvasSize=U(0,0,0,grid(each(cards,"button"),w>=600 and 4 or 2,166,2))
 -- Narrow: challenges and hints get two lines, and what a night pays is one column.
 local narrow=w<480
 for name,b in tabButtons do
  b.Text=w<570 and name=="Challenges" and "Goals" or name
  b.TextSize=w<420 and 11 or w<570 and 12 or 14
 end
 local tall=narrow and 68 or 54
 for i,r in rows do
  r.frame.Size=U(1,-10,0,tall)
  r.frame.Position=U(0,0,0,24+(i-1)*(tall+6))
  r.text.Size=U(1,-130,0,tall-32)
  r.pay.Size=U(0,110,0,tall-32)
  r.bar.Position=U(0,12,0,tall-18)
  r.have.Position=U(1,-92,0,tall-22)
 end
 local top,columns=54+3*(tall+6),narrow and 1 or 2
 weekly.box.Position=U(0,0,0,top-24)
 top+=116
 payHead.Position=U(0,0,0,top-22)
 for i,f in pays do
  f.Size=U(1/columns,-10,0,20)
  f.Position=U((i-1)%columns/columns,0,0,top+math.floor((i-1)/columns)*21)
 end
 top+=math.ceil(#pays/columns)*21+4
 payExtra.Position=U(0,0,0,top)
 pages.Challenges.CanvasSize=U(0,0,0,top+36)
 local y=grid(each(facts,"frame"),w>=600 and 6 or w>=430 and 4 or 3,50,0)
 lastLine.Position=U(0,0,0,y+2)
 lastLine.Size=U(1,-10,0,narrow and 30 or 18)
 if narrow then y+=12 end
 prestige.box.Position=U(0,0,0,y+24)
 y+=116
 recordsHead.Position=U(0,0,0,y+28)
 pages.Records.CanvasSize=U(0,0,0,grid(each(feats,"frame"),w>=600 and 2 or 1,46,y+50))
 pages.Titles.CanvasSize=U(0,0,0,grid(each(titles,"button"),w>=600 and 3 or w>=430 and 2 or 1,56,64))
 message.Size=U(1,-40,0,narrow and 32 or 22)
 message.Position=U(0,20,1,narrow and -36 or -28)
 for _,p in pages do p.Size=U(1,-32,1,narrow and -154 or -146) end
 local slim=w<560
 who.Size=slim and U(1,-204,0,32) or U(1,-250,0,24)
 who.Position=U(0,20,0,slim and 18 or 22)
 purse.Size=U(0,slim and 110 or 150,0,40)
 purse.Position=U(1,slim and -180 or -220,0,14)
 track.Size=U(0,slim and 90 or 190,0,6)
 toNext.Position=U(0,slim and 120 or 220,0,48)
 toNext.Size=U(1,slim and -190 or -380,0,14)
 paint()
end

-- Opening and closing --------------------------------------------------------------------------------------------
local lobbyGui=nil
local function lobbyAttr(name) return lobbyGui and lobbyGui:GetAttribute(name) end
-- The training fuse box and the bus films (BusRide) take the whole screen.
local function busy() return me:GetAttribute("FuseOpen")~=nil or me:GetAttribute("BusFilm")~=nil or me:GetAttribute("ConcourseOpen")~=nil end
local function allowed()
 return me:GetAttribute("InDepot")==true and not me:GetAttribute("Departing") and lobbyAttr("CardOpen")~=true and not busy()
end
local function firstButton()
 if page=="Gear" then return cards[1].button elseif page=="Titles" then return titles[1].button end
 return tabButtons[page]
end
local function hotkey(name,inputState,input)
 if inputState~=Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
 local k=input.KeyCode
 if k==Enum.KeyCode.ButtonL1 or k==Enum.KeyCode.ButtonR1 then
  local i=table.find(order,page) or 1
  show(order[(i-1+(k==Enum.KeyCode.ButtonR1 and 1 or -1))%#order+1])
 elseif k==Enum.KeyCode.E or k==Enum.KeyCode.Backspace or k==Enum.KeyCode.ButtonB then show(nil) end
 -- The rest (emotes, help) is only swallowed so the lobby underneath doesn't answer.
 return Enum.ContextActionResult.Sink
end
show=function(name,kiosk)
 if name and not pages[name] then return end
 if name and not allowed() then return end
 local was=page
 if was=="Journal" and name~="Journal" then stopTape() end
 page=name or ""
 gui:SetAttribute("Open",page)
 panel.Visible,shade.Visible=name~=nil,name~=nil
 armed=nil
 if name then
  if kiosk~=nil then from=kiosk end
  if was=="" then
   Actions:BindActionAtPriority("RewardsPanel",hotkey,false,3000,Enum.KeyCode.E,Enum.KeyCode.Backspace,Enum.KeyCode.B,Enum.KeyCode.H,
    Enum.KeyCode.ButtonB,Enum.KeyCode.ButtonX,Enum.KeyCode.ButtonL1,Enum.KeyCode.ButtonR1)
   sound("DoorCreak",.18,1.9)
   task.spawn(function()
    local ok,s=pcall(function() return call:InvokeServer("State") end)
    if ok and type(s)=="table" then S=s paint() end
   end)
  end
  messageUntil=0
  paint()
  if pad() then GuiService.SelectedObject=firstButton() end
 elseif was~="" then
  from=nil
  Actions:UnbindAction("RewardsPanel")
  if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then GuiService.SelectedObject=nil end
 end
end
close.Activated:Connect(function() show(nil) end)
for name,b in tabButtons do b.Activated:Connect(function() if page~=name then show(name) sound("Click",.3,1.4) end end) end
new("BindableEvent",gui,{Name="Show"}).Event:Connect(function(name) show(name) end)

local prompts={}
task.spawn(function()
 local lobby=workspace:WaitForChild("Briar Glen"):WaitForChild("Lobby")
 for name,first in {Wardrobe="Gear",Records="Records",Trophy="Journal"} do
  task.spawn(function()
   local part=lobby:WaitForChild(name,120)
   if name=="Trophy" and part then
    for _,o in part:GetDescendants() do
     if o:IsA("BasePart") and o.Name=="Award" then
      local achievement=Rules.Achievements[o:GetAttribute("Index")]
      if achievement then awards[o]={id=achievement.Id,color=o.Color,material=o.Material} end
     end
    end
    lightAwards()
   end
   if part and part:IsA("Model") then part=part.PrimaryPart end
   local prompt=part and part:WaitForChild("Use",30)
   if not prompt then return end
   table.insert(prompts,prompt)
   prompt.Triggered:Connect(function(p) if (p==nil or p==me) and page=="" then show(first,part) end end)
  end)
 end
end)

-- What the night paid, beside the results card ---------------------------------------------------------------------
-- frames: how many frames have been drawn since Results began. at: when the card first showed, nil until then.
local pay={report=nil,at=nil,frames=0,lines={}}
local LineH=19
do
 local f=corner(frame(screen,"Payout",ink,U(0,270,0,200)),10)
 f.BackgroundTransparency=.05 f.Visible=false
 pay.frame=f
 pay.scale=new("UIScale",f,{Scale=1})
 new("UIStroke",f,{Color=hex("5b4a2e"),Thickness=1})
 label(f,"Head","TONIGHT'S PAY",12,gold,mono,U(1,-28,0,16),U(0,14,0,10))
 pay.list=frame(f,"Lines",nil,U(1,-28,0,0),U(0,14,0,32))
 pay.foot=frame(f,"Foot",nil,U(1,-28,0,74),U(0,14,1,-80))
 frame(pay.foot,"Rule","45565b",U(1,0,0,1))
 label(pay.foot,"TotalName","Tickets",15,paper,bold,U(.5,0,0,24),U(0,0,0,6))
 pay.total=label(pay.foot,"Total","",20,gold,bold,U(.6,0,0,24),U(.4,0,0,6),right)
 pay.level=label(pay.foot,"Level","",12,teal,bold,U(1,0,0,16),U(0,0,0,34))
 pay.xp=label(pay.foot,"XP","",12,muted,mono,U(.5,0,0,16),U(.5,0,0,34),right)
 local bar=corner(frame(pay.foot,"Bar",slate,U(1,0,0,8),U(0,0,0,56)),4)
 pay.fill=corner(frame(bar,"Fill",teal,U(0,0,1,0)),4)
end
local function payRows(count)
 for i=#pay.lines+1,count do
  local f=frame(pay.list,"Line"..i,nil,U(1,0,0,LineH),U(0,0,0,(i-1)*LineH))
  pay.lines[i]={frame=f,name=label(f,"Name","",13,paper,plain,U(1,-44,1,0)),value=label(f,"Value","",13,gold,bold,U(0,42,1,0),U(1,-42,0,0),right)}
 end
end
-- The chat window sits top-left on desktop; the main HUD measures it.
local function chatZone()
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local zone=hud and hud:GetAttribute("ChatZone")
 if typeof(zone)=="Vector2" then return zone.X,zone.Y end
 return 0,0
end
local function resultsCard()
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local root=hud and hud:FindFirstChild("Root")
 return root and root:FindFirstChild("Title"),root
end
-- Only together with the results card. The drive into the fog comes first (BusFilm "Outro", then "Card" behind the
-- results). Results can arrive a frame before the film starts, so let the camera script see it first.
local function payTime()
 local film=me:GetAttribute("BusFilm")
 if night:GetAttribute("Phase")~="Results" or me:GetAttribute("InDepot") or pay.frames<2 or (film~=nil and film~="Card") then return false end
 local card=resultsCard()
 return not card or card.Visible
end
-- The roomiest free rectangle around the results card (and clear of the chat window).
local function payArea(area)
 local card,root=resultsCard()
 local cw,ch=chatZone()
 if not card or not card.Visible then return {area.X-300,12,288,area.Y-24} end
 local p=card.AbsolutePosition-root.AbsolutePosition
 local s=card.AbsoluteSize
 local best,score=nil,0
 for _,r in {{p.X+s.X+12,12,area.X-p.X-s.X-24,area.Y-24},{12,ch+12,p.X-24,area.Y-ch-24},{12,p.Y+s.Y+10,area.X-24,area.Y-p.Y-s.Y-20},
  {cw+12,12,area.X-cw-24,p.Y-22}} do
  local fit=math.min(r[3]/270,r[4]/240,1.1)
  if fit>score then best,score=r,fit end
 end
 return best or {12,12,area.X-24,area.Y-24}
end
local function payStep(area)
 local r=pay.report
 local on=r~=nil and payTime()
 if r and me:GetAttribute("InDepot") then pay.report=nil end
 pay.frame.Visible=on
 if not on then return end
 -- Counting starts when you can see it.
 if not pay.at then pay.at=os.clock() sound("Click",.4,1.1) end
 local box=payArea(area)
 -- As many lines as fit at a readable size; the rest are summed up in the last one.
 local s=math.clamp(math.min(box[3]/270,box[4]/(120+#r.lines*LineH)),.74,1.1)
 local room=math.max(2,math.floor((box[4]/s-120)/LineH))
 local count=math.min(#r.lines,room)
 -- Long challenge names get a wider card, or lose the word in front of them where there is no room for one.
 local long=false
 for _,l in r.lines do long=long or #l.Name>28 end
 local w=math.min(long and 340 or 270,box[3]/s)
 payRows(count)
 local t=os.clock()-pay.at
 local rest=0
 for i=count,#r.lines do rest+=r.lines[i].Value end
 for i,l in pay.lines do
  l.frame.Visible=i<=count and t>=.25+i*.13
  if i>count then continue end
  local squeezed=i==count and #r.lines>count
  local name=r.lines[i].Name
  if w<340 and #name>28 then name=name:gsub("^%a+: ","") end
  l.name.Text=squeezed and "And "..#r.lines-count+1 .." more" or name
  l.value.Text="+"..(squeezed and rest or r.lines[i].Value)
 end
 local f=math.clamp((t-.4)/1.6,0,1)
 f=1-(1-f)^3
 pay.total.Text="+"..number(math.floor(r.total*f+.5))
 local n,part=level(math.floor(r.before+(r.after-r.before)*f))
 pay.fill.Size=U(part,0,1,0)
 local up=n>r.from
 pay.level.Text=up and "LEVEL "..n.."  •  LEVEL UP" or "LEVEL "..n
 pay.level.TextColor3=hex(up and gold or teal)
 pay.level.Size=U(up and 1 or .5,0,0,16)
 pay.xp.Visible=not up
 pay.xp.Text="+"..r.xp.." XP"
 if up and not pay.cheered then pay.cheered=true sound("Keys",.5,1.25) end
 local h=120+count*LineH
 pay.scale.Scale=s
 pay.frame.Size=U(0,w,0,h)
 pay.list.Size=U(1,-28,0,count*LineH)
 pay.frame.Position=U(0,box[1]+math.max(0,(box[3]-w*s)/2),0,box[2]+math.max(0,(box[4]-h*s)/2))
end
news.OnClientEvent:Connect(function(kind,data)
 if type(data)~="table" then return end
 if kind=="State" then
  S=data
  paint()
 elseif kind=="Payout" then
  pay.report,pay.at,pay.cheered=data,nil,false
  gui:SetAttribute("Payout",data.total)
 end
end)

-- Depot chip and name plates -------------------------------------------------------------------------------------
local chip=corner(frame(screen,"Chip",ink,U(0,196,0,34)),8)
chip.BackgroundTransparency=.12 chip.Visible=false
local chipScale=new("UIScale",chip,{Scale=1})
local chipLevel=label(chip,"Level","",13,teal,bold,U(.5,-12,1,0),U(0,12,0,0))
local chipTickets=label(chip,"Tickets","",14,gold,bold,U(.6,-12,1,0),U(.4,0,0,0),right)
local plates={}
local function plate(p)
 local head=p.Character and p.Character:FindFirstChild("Head")
 local on=p~=me and head~=nil and me:GetAttribute("InDepot")==true and p:GetAttribute("InDepot")==true
 local o=plates[p]
 if not on then
  if o then o.Enabled=false end
  return
 end
 if not o then
  o=new("BillboardGui",gui,{Name="Plate",Size=U(0,200,0,40),StudsOffset=V(0,1.9,0),MaxDistance=42,LightInfluence=0,ResetOnSpawn=false})
  label(o,"Who","",14,paper,bold,U(1,0,0,20),nil,center).TextStrokeTransparency=.55
  label(o,"Title","",12,gold,plain,U(1,0,0,18),U(0,0,0,20),center).TextStrokeTransparency=.6
  plates[p]=o
 end
 o.Enabled=true
 o.Adornee=head
 o.Who.Text=p.DisplayName
 local title=p:GetAttribute("Title") or ""
 local rank=p:GetAttribute("Prestige") or 0
 o.Title.Text=(rank>0 and "★"..rank.."  " or "").."Level "..(p:GetAttribute("SurvivorLevel") or 1)..(title~="" and "  •  "..title or "")
end
Players.PlayerRemoving:Connect(function(p)
 if plates[p] then plates[p]:Destroy() plates[p]=nil end
end)

-- Every tenth of a second ------------------------------------------------------------------------------------------
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.1 then return end
 elapsed=0
 lobbyGui=me.PlayerGui:FindFirstChild("LastBusLobby")
 local test=gui:GetAttribute("TestViewport")
 local area=typeof(test)=="Vector2" and test or screen.AbsoluteSize
 screen.Size=typeof(test)=="Vector2" and U(0,test.X,0,test.Y) or U(1,0,1,0)
 -- Walking off, stepping into a circle or opening the lobby card closes the panel.
 if page~="" then
  local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
  if not allowed() or (from and root and (root.Position-from.Position).Magnitude>16) then show(nil) end
 end
 local can=allowed() and page==""
 for _,prompt in prompts do if prompt.Enabled~=can then prompt.Enabled=can end end
 if page~="" then
  -- Text never goes below 80%: a small screen gets a smaller page that scrolls, not smaller letters.
  local s=math.clamp(math.min(area.X/800,area.Y/500),.8,1.2)
  local function fit(x,y,aw,ah)
   local w,h=math.min(720,(aw-20)/s),math.min(area.X<area.Y and 620 or 480,(ah-16)/s)
   return w,h,x+(aw-w*s)/2,y+(ah-h*s)/2
  end
  local w,h,x,y=fit(0,0,area.X,area.Y)
  local cw,ch=chatZone()
  if x<cw and y<ch then
   -- Beside the chat window, or below it when that leaves more room.
   local aw,ah,ax,ay=fit(cw,0,area.X-cw,area.Y)
   local bw,bh,bx,by=fit(0,ch,area.X,area.Y-ch)
   if aw*ah>=bw*bh then w,h,x,y=aw,ah,ax,ay else w,h,x,y=bw,bh,bx,by end
  end
  scale.Scale=s
  panel.Size=U(0,w,0,h)
  panel.Position=U(0,x,0,y)
  arrange(math.floor(w))
  local clock=os.clock()
  if armed and clock>armedUntil then armed=nil paint() end
  if clock>messageUntil then
   message.Text=not S and "Loading…" or not S.ready and "Your saved progress is still loading. Tickets you earn are kept." or not S.keeps and "This session isn't saved." or hints[page]
   message.TextColor3=hex(muted)
  end
  if S then
   local t=workspace:GetServerTimeNow()
   local wait=86400-t%86400
   resets.Text=string.format("NEW IN %02d:%02d:%02d",wait//3600,wait%3600//60,wait%60)
   -- The purse counts towards the real number.
   shownTickets=shownTickets or S.tickets
   local gap=S.tickets-shownTickets
   shownTickets+=math.abs(gap)<3 and gap or math.round(gap*.4)
   purse.Text="🎟 "..number(shownTickets)
  end
  -- The lobby's emote wheel shares the gamepad's X with the prompts.
  local wheel=lobbyGui and lobbyGui:FindFirstChild("EmoteWheel",true)
  if wheel and wheel.Visible then wheel.Visible=false end
  local chosen=GuiService.SelectedObject
  if pad() and (not chosen or not chosen:IsDescendantOf(panel)) then GuiService.SelectedObject=firstButton() end
 end
 payStep(area)
 chip.Visible=me:GetAttribute("InDepot")==true and page=="" and S~=nil and lobbyAttr("CardOpen")~=true and not busy()
 if chip.Visible then
  local s=math.clamp(math.min(area.X/790,area.Y/480),.62,1.14)
  chipScale.Scale=s
  chip.Position=U(0,area.X-16-196*s,0,12+52*s)
  chipLevel.Text=(S.prestige>0 and "★"..S.prestige.."  L" or "LEVEL ")..(Rules.level(S.xp))
  chipTickets.Text="🎟 "..number(S.tickets)
 end
 for _,p in Players:GetPlayers() do plate(p) end
 gui:SetAttribute("Rendered",true)
end)
Run.PreRender:Connect(function()
 pay.frames=night:GetAttribute("Phase")=="Results" and pay.frames+1 or 0
 -- Out of the way of a film or the fuse box at once, not on the next tenth of a second.
 if pay.frame.Visible and not payTime() then pay.frame.Visible=false end
 if chip.Visible and busy() then chip.Visible=false end
 -- Turn the model you're looking at.
 if page=="Gear" then
  local chosen=GuiService.SelectedObject
  for _,c in cards do
   if not c.turn then continue end
   if c.hover or chosen==c.button then
    c.angle=(c.angle or 0)+.015
    c.turn(math.sin(c.angle)*.9)
   elseif c.angle then
    c.angle=nil
    c.turn(0)
   end
  end
 end
 -- Your own gear is seen exactly when your own head is: never in first person, always in cutaways.
 local char=me.Character
 local head=char and char:FindFirstChild("Head")
 if not head then return end
 local v=head.LocalTransparencyModifier
 for _,name in {"GearPack","GearCoat"} do
  local model=char:FindFirstChild(name)
  for _,o in model and model:GetChildren() or {} do
   if o:IsA("BasePart") and o.LocalTransparencyModifier~=v then o.LocalTransparencyModifier=v end
  end
 end
end)
paint()
task.spawn(function()
 local ok,s=pcall(function() return call:InvokeServer("State") end)
 if ok and type(s)=="table" and not S then S=s paint() end
end)
