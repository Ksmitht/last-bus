local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Storage=game:GetService("ReplicatedStorage")
local StarterGui=game:GetService("StarterGui")
local GuiService=game:GetService("GuiService")
local Lighting=game:GetService("Lighting")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Score=require(Storage:WaitForChild("Score"))
local Config=require(Storage:WaitForChild("Config"))
-- Valley survey (Astra's Land module): river, creek and valley outline for the map. Optional.
local Land=nil
do
 local m=Storage:FindFirstChild("Land") or Storage:WaitForChild("Land",5)
 local ok,v=pcall(function() return m and require(m) end)
 if ok and type(v)=="table" then Land=v end
end
local drawKeeper=require(Storage:WaitForChild("Effigy"))
local town=workspace:WaitForChild("Briar Glen")
-- Streaming: only Persistent models (Marks, Nav, Last Bus, Relays, Cabinets, Hides, Keys, Batteries, Walkies, Lobby)
-- are guaranteed on the client, and they arrive after this script starts. Everything else is looked up lazily.
local relays=town:FindFirstChild("Relays") or Instance.new("Folder")
local cabinets=town:FindFirstChild("Cabinets") or Instance.new("Folder")
-- The Night Caller's token lives in the Persistent Marks model (older places: loose in Workspace).
local blank=Instance.new("Part")
blank:SetAttribute("Mode","Quiet")
local function presence()
 local marks=town:FindFirstChild("Marks")
 return (marks and marks:FindFirstChild("Presence")) or workspace:FindFirstChild("Presence")
end
local token=presence() or blank
local function busPart()
 local model=town:FindFirstChild("Last Bus")
 local board=model and model:FindFirstChild("Board")
 if board then return board end
 local marks=town:FindFirstChild("Marks")
 return marks and marks:FindFirstChild("BusStop")
end
local V,C,U=Vector3.new,CFrame.new,UDim2.new
local now=function() return workspace:GetServerTimeNow() end
local function get(k)
 if k=="Phase" and me:GetAttribute("InDepot") then return "Lobby" end
 return night:GetAttribute(k)
end
local function mine(k) return me:GetAttribute(k) end
local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function clock(n)
 n=math.max(0,math.ceil(n))
 return string.format("%02d:%02d",math.floor(n/60),n%60)
end
local ink,paper,teal,gold,muted,alert="101e26","fff2d9","7de6c6","ffc273","a1b8bb","ff947e"
local color=Color3.fromHex
local bold,mono,plain=Enum.Font.GothamBold,Enum.Font.Code,Enum.Font.GothamMedium
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBus",ResetOnSpawn=false,DisplayOrder=8,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
-- Everything sits in one root frame so tests can lay the HUD out for any viewport (gui attr TestViewport).
local screen=new("Frame",gui,{Name="Root",BackgroundTransparency=1,Size=U(1,0,1,0)})
local fx=new("ScreenGui",me.PlayerGui,{Name="LastBusFX",ResetOnSpawn=false,DisplayOrder=20,IgnoreGuiInset=true})
local function box(parent,x,y,w,h,fill,opacity,ax,ay)
 return new("Frame",parent,{BorderSizePixel=0,BackgroundColor3=color(fill or ink),BackgroundTransparency=opacity or 0,
  Size=U(0,w,0,h),Position=U(ax or 0,x,ay or 0,y)})
end
local function label(parent,str,x,y,w,h,size,tint,font,align)
 return new("TextLabel",parent,{Text=str,Font=font or bold,TextSize=size,TextColor3=color(tint or paper),
  TextXAlignment=align or Enum.TextXAlignment.Left,BackgroundTransparency=1,Size=U(0,w,0,h),Position=U(0,x,0,y)})
end
local center=Enum.TextXAlignment.Center
local function middle(parent,str,y,w,h,size,col,font)
 return label(parent,str,0,y,w,h,size,col,font,center)
end
local function bevel(o,r)
 new("UICorner",o,{CornerRadius=UDim.new(0,r or 6)})
 return o
end
local function dot(parent,sz,c)
 local d=bevel(box(parent,0,0,sz,sz,c),sz)
 d.AnchorPoint=Vector2.new(.5,.5)
 return d
end
local function scaler(o) return new("UIScale",o,{Scale=1}) end
local function panel(o,name) o.Name=name o:SetAttribute("Panel",true) return o end
local hud=panel(bevel(box(screen,0,12,248,126,ink,.09)),"District")
local hs=scaler(hud)
box(hud,0,12,3,22,gold)
label(hud,"ROUTE   /   07",14,6,122,27,15,gold,mono)
local timer=label(hud,"10:00",162,5,82,28,22,paper,mono,center)
box(hud,14,37,220,1,"45565b")
local district={}
local names={"Market","Juniper","Willow"}
for i,n in names do
 local y=44+(i-1)*25
 label(hud,"0"..i,14,y,28,22,14,muted,mono)
 label(hud,n,45,y,95,22,15,paper,plain)
 district[i]=label(hud,"",136,y,96,22,14,gold,mono,Enum.TextXAlignment.Right)
end
local status=panel(bevel(box(screen,0,0,144,40,ink,.15)),"Status")
local ss=scaler(status)
local tally=middle(status,"",0,144,40,15,teal,mono)
-- Inventory (the Pack panel): one row per thing you carry. Flashlight with its battery, the keys you hold, the
-- walkie-talkie, and how much noise you're making. Flashes gold when something is added.
local pack=panel(bevel(box(screen,0,0,144,116,ink,.15)),"Pack")
local ps=scaler(pack)
local inv={seen={keys=-1,walkie=false,battery=nil}}
inv.flash=new("UIStroke",pack,{Color=color(gold),Thickness=2,Transparency=1})
label(pack,"INVENTORY",10,5,124,14,11,teal,mono)
function inv.icon(y,glyph) local l=label(pack,glyph,6,y,20,18,14,paper,plain,center) l.Name="Icon" return l end
inv.icon(20,"🔦")
label(pack,"Flashlight",28,21,70,16,12,paper,bold)
inv.pct=label(pack,"",92,21,44,16,11,gold,mono,Enum.TextXAlignment.Right)
inv.pct.Name="Charge"
local cell=bevel(box(pack,28,40,106,5,"36474e"),3)
local charge=bevel(box(cell,0,0,106,5,gold),3)
inv.icon(50,"🔑")
local held=label(pack,"",28,51,110,28,12,gold,plain)
held.Name="Keys" held.TextWrapped=true held.TextScaled=true held.TextYAlignment=Enum.TextYAlignment.Top
new("UITextSizeConstraint",held,{MaxTextSize=12,MinTextSize=8})
inv.radioIcon=inv.icon(79,"📻")
local radio=label(pack,"",28,80,110,16,12,teal,plain)
radio.Name="Walkie"
label(pack,"NOISE",10,99,44,12,10,muted,mono)
local hum=bevel(box(pack,54,103,80,5,"36474e"),3)
local noise=bevel(box(hum,0,0,0,5,teal),3)
local gear=panel(bevel(new("TextButton",screen,{BackgroundColor3=color(ink),BackgroundTransparency=.15,Size=U(0,40,0,40),
 Text="⚙",Font=bold,TextSize=20,TextColor3=color(paper),BorderSizePixel=0,AutoButtonColor=true})),"Settings")
local gs2=scaler(gear)
-- The objective card: what to do next (step number, task, progress) and where it is. Sits in the top band between the
-- chat window and the district panel when there is room, otherwise at the bottom centre. GW x 74 (x 100 with a tip).
local goal=panel(bevel(box(screen,0,0,470,74,ink,.08),10),"Goal")
local gs=scaler(goal)
local card={w=470,top=false,tip=""}
card.badge=bevel(box(goal,12,15,44,44,gold),22)
card.badge.Name="Step"
card.number=middle(card.badge,"1",0,44,44,22,ink,bold)
card.number.Size=U(1,0,1,0)
local goalTitle=label(goal,"",68,8,390,30,20,paper,bold)
local goalNote=label(goal,"",68,40,390,24,15,gold,mono)
goalNote.Name="GoalNote"
goalTitle.TextTruncate=Enum.TextTruncate.AtEnd
goalNote.TextTruncate=Enum.TextTruncate.AtEnd
card.tipLine=label(goal,"",16,72,438,24,14,teal,plain)
card.tipLine.Name="Tip"
card.tipLine.TextTruncate=Enum.TextTruncate.AtEnd
-- Step badge ("1" fuse boxes, "2" relay, "3" bus, "!" a teammate down); nil hides it (spectating, hiding...).
function card.step(s)
 card.badge.Visible=s~=nil and s~=""
 card.number.Text=s or ""
 local x=card.badge.Visible and 68 or 16
 goalTitle.Position=U(0,x,0,8) goalTitle.Size=U(0,card.w-x-12,0,30)
 goalNote.Position=U(0,x,0,40) goalNote.Size=U(0,card.w-x-12,0,24)
end
local note=panel(bevel(box(screen,0,0,460,36,ink,.24)),"Toast")
local ns=scaler(note)
local news=middle(note,"",0,460,36,15,teal,plain)
news.TextWrapped=true
local newsEnd=0
local function toast(s,seconds)
 news.Text=s newsEnd=os.clock()+(seconds or 4.5)
end
new("BindableEvent",gui,{Name="Toast"}).Event:Connect(function(s,t) if night:GetAttribute("Phase")=="Night" then toast(s,t) end end)
local stamina=panel(bevel(box(screen,0,0,184,4,"576069",.13),3),"Stamina")
local bar=bevel(box(stamina,0,0,184,4,teal),3)
local reticle=dot(screen,4,paper)
reticle.Position=U(.5,0,.5,0)
local title=panel(bevel(box(screen,0,0,528,268,ink,.07),10),"Title")
local ts=scaler(title)
box(title,28,24,43,4,gold)
label(title,"B R I A R   G L E N      /      O C T   3 1",28,36,480,24,15,teal,mono)
local heading=label(title,"LAST BUS",25,61,482,66,60,paper)
local intro=label(title,"",28,137,476,64,17,paper,plain)
intro.TextWrapped=true
local foot=label(title,"",28,219,480,30,17,gold,mono)
-- Results: your night in numbers, the team's districts and one tip (server attr NightSummary).
local res={frame=new("Frame",title,{Name="Summary",BackgroundTransparency=1,Size=U(0,472,0,178),Position=U(0,28,0,202),Visible=false}),stats={},pips={},raw=nil}
do
 for i,k in {"boxes","relays","rescues","keys"} do
  local tile=bevel(box(res.frame,(i-1)*120,0,112,60,"172a33"),6)
  res.stats[k]=label(tile,"0",0,4,112,32,26,paper,bold,center)
  res.stats[k].Name="Stat_"..k
  label(tile,({"FUSE BOXES","RELAYS","RESCUES","KEYS FOUND"})[i],0,38,112,16,11,muted,mono,center)
 end
 res.line=label(res.frame,"",0,70,472,22,15,paper,plain)
 res.line.Name="Line"
 label(res.frame,"DISTRICTS LIT",0,102,120,16,11,muted,mono)
 for i=1,3 do res.pips[i]=bevel(box(res.frame,124+(i-1)*72,103,64,14,"26363d"),4) end
 res.team=label(res.frame,"",346,99,126,22,13,teal,mono,Enum.TextXAlignment.Right)
 res.tip=label(res.frame,"",0,128,472,44,15,gold,plain)
 res.tip.Name="Tip" res.tip.TextWrapped=true res.tip.TextYAlignment=Enum.TextYAlignment.Top
end
-- Action buttons: a 2-column grid bottom-right, filled per situation.
local buttons=panel(box(screen,0,0,206,100,ink,1),"Buttons")
local bs=scaler(buttons)
local allButtons={}
local function button(n)
 local b=new("TextButton",buttons,{BackgroundColor3=color(ink),BackgroundTransparency=.14,Name=n,
  Size=U(0,100,0,46),Font=bold,TextSize=14,TextColor3=color(paper),BorderSizePixel=0,Text=n,Selectable=false})
 allButtons[n]=b
 return bevel(b,9)
end
button("Map")
button("Light")
button("Ping")
button("Run")
button("Leave")
button("Strike")
button("Blackout")
button("Call")
button("Prev")
button("Next")
button("Fly")
button("Seat")
local map=panel(bevel(box(screen,0,0,510,520,ink,.015),9),"Map")
map.Visible=false
local ms=scaler(map)
label(map,"BRIAR GLEN",22,9,328,36,22,paper).Name="RouteName"
label(map,"N   ↑",397,10,56,35,17,muted,mono)
local field=box(map,255,254,0,0)
-- Roads come from the street points in town.Nav (linked when ≤ 26 studs apart), fitted to the map card. Built from
-- whatever has streamed in, and rebuilt once the Persistent Nav/Relays/Cabinets/Marks models arrive.
local navPoints={}
local lo,hi=V(-258,0,-247),V(258,0,247)
local mapMid,mapScale=V(),1
local function mapPos(v) return U(0,(v.X-mapMid.X)*mapScale,0,(v.Z-mapMid.Z)*mapScale) end
local function roads(parent,pos,scale,width)
 if #navPoints==0 then
  for _,x in {-212,0,212} do local f=box(parent,0,0,width,510*scale,"36474e") f.AnchorPoint=Vector2.new(.5,.5) f.Position=pos(V(x,0,0)) end
  for _,z in {-214,-66,70,214} do local f=box(parent,0,0,530*scale,width,"36474e") f.AnchorPoint=Vector2.new(.5,.5) f.Position=pos(V(0,0,z)) end
  return
 end
 for i,a in navPoints do
  for j=i+1,#navPoints do
   local b=navPoints[j]
   local d=(b-a)*V(1,0,1)
   if d.Magnitude<=26 then
    local f=box(parent,0,0,d.Magnitude*scale+width,width,"36474e")
    f.AnchorPoint=Vector2.new(.5,.5)
    f.Position=pos((a+b)/2)
    f.Rotation=math.deg(math.atan2(d.Z,d.X))
   end
  end
 end
end
-- The valley floor (Land.outline, filled in strips) and the water (Land.river / Land.creek centre lines), under the roads.
local function band(parent,pos,scale,a,b,width,hex,name)
 local d=(b-a)*V(1,0,1)
 local f=box(parent,0,0,d.Magnitude*scale+width,width,hex)
 f.AnchorPoint=Vector2.new(.5,.5)
 f.Position=pos((a+b)/2)
 f.Rotation=math.deg(math.atan2(d.Z,d.X))
 f.Name=name
 return f
end
local function valley(parent,pos,scale)
 if not Land then return end
 local outline=Land.outline
 if type(outline)=="table" and #outline>=3 then
  local step=10
  for z=lo.Z+step/2,hi.Z,step do
   local xs={}
   for i,a in outline do
    local b=outline[i%#outline+1]
    if (a.Z<=z and b.Z>z) or (b.Z<=z and a.Z>z) then table.insert(xs,a.X+(z-a.Z)/(b.Z-a.Z)*(b.X-a.X)) end
   end
   table.sort(xs)
   for k=1,#xs-1,2 do
    local f=box(parent,0,0,(xs[k+1]-xs[k])*scale,step*scale+1,"1a2b31")
    f.AnchorPoint=Vector2.new(0,.5)
    f.Position=pos(V(xs[k],0,z))
    f.Name="Valley"
   end
  end
 end
 for _,water in {Land.river,Land.creek} do
  if type(water)~="table" or type(water.points)~="table" then continue end
  local width=(tonumber(water.halfWidth) and water.halfWidth*2 or tonumber(water.width) or 12)*scale
  for i=1,#water.points-1 do
   local a,b=water.points[i],water.points[i+1]
   local m=(a+b)/2
   if m.X>=lo.X and m.X<=hi.X and m.Z>=lo.Z and m.Z<=hi.Z then band(parent,pos,scale,a,b,math.max(3,width),"24576b","River") end
  end
 end
end
local markers={}
local layer
local function buildMap()
 relays=town:FindFirstChild("Relays") or relays
 cabinets=town:FindFirstChild("Cabinets") or cabinets
 table.clear(navPoints)
 local navFolder=town:FindFirstChild("Nav")
 for _,p in navFolder and navFolder:GetChildren() or {} do
  if p:IsA("BasePart") then table.insert(navPoints,p.Position) end
 end
 lo,hi=V(-258,0,-247),V(258,0,247)
 if #navPoints>0 then
  lo,hi=V(math.huge,0,math.huge),V(-math.huge,0,-math.huge)
  local extent=table.clone(navPoints)
  for _,r in relays:GetChildren() do if r:IsA("BasePart") then table.insert(extent,r.Position) end end
  if Land and type(Land.outline)=="table" then for _,q in Land.outline do table.insert(extent,q) end end
  for _,q in extent do lo=V(math.min(lo.X,q.X),0,math.min(lo.Z,q.Z)) hi=V(math.max(hi.X,q.X),0,math.max(hi.Z,q.Z)) end
  lo-=V(16,0,16) hi+=V(16,0,16)
 end
 mapMid=(lo+hi)/2
 mapScale=math.min(440/(hi.X-lo.X),390/(hi.Z-lo.Z),1.3)
 if layer then layer:Destroy() end
 layer=new("Frame",field,{Name="Town",BackgroundTransparency=1,Size=U(0,0,0,0),ZIndex=0})
 valley(layer,mapPos,mapScale)
 roads(layer,mapPos,mapScale,12)
 local region=town:FindFirstChild("Expansion")
 region=region and region:FindFirstChild("Regions")
 for _,part in region and region:GetChildren() or {} do
  if part.Name~="Gate" or part.Position.Y<0 then continue end
  local tag=label(layer,"↓ "..part:GetAttribute("Destination"),0,0,82,16,12,teal,bold,center)
  tag.AnchorPoint=Vector2.new(.5,.5)
  tag.Position=mapPos(part.Position)
  tag.Name="Passage"
  tag:SetAttribute("ClosedOn",part:GetAttribute("ClosedOn"))
  tag.TextStrokeTransparency=.15
 end
 for i,n in names do
  local relay=relays:FindFirstChild(n)
  local l=label(layer,string.upper(n),0,0,200,16,13,muted,mono,center)
  l.AnchorPoint=Vector2.new(.5,.5)
  l.Position=relay and mapPos(relay.Position)-U(0,0,0,24) or U(0,-74,0,({-120,2,117})[i])
 end
 table.clear(markers)
 for _,group in {cabinets,relays} do
  for _,p in group:GetChildren() do
   if not p:IsA("BasePart") then continue end
   local relay=group==relays
   local m=box(layer,0,0,relay and 17 or 38,relay and 17 or 32,"55696b")
   m.AnchorPoint=Vector2.new(.5,.5)
   local lot=p:GetAttribute("Lot")
   m.Position=mapPos(relay and p.Position or typeof(lot)=="Vector3" and lot or p.CFrame:PointToWorldSpace(V(-8.2,0,18.6)))
   m.Rotation=relay and 45 or 0
   if not relay then
    local short=p.Name:match("^%d+") or p.Name:sub(1,3)
    middle(m,short,0,38,32,13,ink,mono)
   end
   new("UIStroke",m,{Color=color(paper),Thickness=0,Name="Pulse"})
   markers[p]=m
  end
 end
 local depot=label(layer,"07   BUS",0,0,92,22,14,teal,mono,center)
 depot.Name="Depot"
 depot.AnchorPoint=Vector2.new(.5,.5)
 local marks=town:FindFirstChild("Marks")
 local stop=marks and marks:FindFirstChild("BusStop") or busPart()
 depot.Position=mapPos(stop and stop.Position or V(18,0,221))+U(0,0,0,14)
end
buildMap()
task.spawn(function()
 local missing=false
 for _,n in {"Nav","Relays","Cabinets","Marks","Expansion"} do
  if not town:FindFirstChild(n) then missing=true town:WaitForChild(n,60) end
 end
 if missing then buildMap() end
end)
local closeMap=new("TextButton",map,{Text="×",TextSize=26,Font=bold,TextColor3=color(paper),BackgroundTransparency=1,Size=U(0,42,0,42),Position=U(1,-46,0,1)})
closeMap.Activated:Connect(function() map.Visible=false end)
local dots={}
local here=dot(field,11,paper)
new("UIStroke",here,{Color=color(ink),Thickness=2})
middle(map,"●  You    ◆  Relay    ■  Repair    +  Rescue    ↓  Passage",473,510,20,15,paper,plain).Name="Legend"
middle(map,"Fuse boxes show once you're near, a teammate pings them, or they're fixed.",494,510,17,13,gold,plain).Name="MapTip"
do
 local plan=box(field,0,0,0,0)
 plan.Name="LowerLine"
 plan.Visible=false
 plan.ZIndex=0
 for _,z in {-34,34} do
  box(plan,-156,z*2.8-6,312,12,"365453")
 end
 for x=-1,1 do box(plan,x*156-6,-95,12,190,"365453") end
 for i,n in {"Hospital","Sewers","Police","School","Bunker","Cemetery"} do
  local x=((i-1)%3-1)*156
  local sign=i<=3 and -1 or 1
  local y=sign*95
  local room=bevel(box(plan,x-54,y-54,108,108,"264448"),6)
  middle(room,n:upper(),13,108,18,14,paper)
  local street=({"West Market","Juniper","East Market","West Willow","East Willow","Churchyard"})[i]
  label(plan,"↑ "..street,x-69,sign*167-10,138,20,13,teal,bold,center)
 end
 label(plan,"Mill Rd   •   East Rd",-78,-201,156,16,12,teal,plain,center)
end
-- Settings: Low quality (manual, default off everywhere), Reduce flicker, Captions and a Brightness slider. The last three are
-- saved per player on the server and published back as LocalPlayer attrs (Graphics/Atmos read them too).
local settings=panel(bevel(box(screen,0,0,300,326,ink,.03),9),"SettingsPanel")
settings.Visible=false
local sps=scaler(settings)
label(settings,"SETTINGS",20,12,200,26,18,paper)
local function toggleRow(y,text)
 label(settings,text,20,y,170,36,15,paper,plain)
 local b=bevel(new("TextButton",settings,{Size=U(0,84,0,34),Position=U(0,196,0,y+1),BackgroundColor3=color("26363d"),
  Font=bold,TextSize=14,TextColor3=color(paper),Text="",BorderSizePixel=0,Selectable=true}),8)
 return b
end
local lowButton=toggleRow(52,"Low quality")
local closeSettings=bevel(new("TextButton",settings,{Size=U(0,260,0,34),Position=U(0,20,0,280),BackgroundColor3=color("26363d"),
 Font=bold,TextSize=14,TextColor3=color(paper),Text="Close",BorderSizePixel=0,Selectable=true,Modal=true}),8)
-- Captions: short lines for important sounds, with a direction ("[A door creaks — behind you]").
local captions=new("Frame",screen,{Name="Captions",BackgroundTransparency=1,Size=U(0,460,0,72),Visible=true})
local cs=scaler(captions)
new("UIListLayout",captions,{VerticalAlignment=Enum.VerticalAlignment.Bottom,HorizontalAlignment=Enum.HorizontalAlignment.Center,
 SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,2)})
-- Effects layer (full screen, ignores inset): fade, vignette, hidden-view edges.
local fade=new("Frame",fx,{Name="Fade",BackgroundColor3=Color3.new(),BackgroundTransparency=1,Size=U(1,0,1,0),BorderSizePixel=0,ZIndex=5})
local vignette=new("Frame",fx,{Name="Vignette",BackgroundTransparency=1,Size=U(1,0,1,0),Visible=false})
for i,spec in {{U(1,0,.32,0),U(0,0,0,0),90},{U(1,0,.32,0),U(0,0,.68,0),-90},{U(.26,0,1,0),U(0,0,0,0),0},{U(.26,0,1,0),U(.74,0,0,0),180}} do
 local f=new("Frame",vignette,{BackgroundColor3=Color3.new(),BorderSizePixel=0,Size=spec[1],Position=spec[2]})
 new("UIGradient",f,{Rotation=spec[3],Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,1)})})
 f.Name="Edge"..i
end
-- Dread: dark edges that close in and throb with your heartbeat while he is near (no blood, just the dark).
local dread=new("Frame",fx,{Name="Dread",BackgroundTransparency=1,Size=U(1,0,1,0),ZIndex=2})
local dreadEdges={}
for i,spec in {{U(1,0,.42,0),U(0,0,0,0),90},{U(1,0,.42,0),U(0,0,.58,0),-90},{U(.36,0,1,0),U(0,0,0,0),0},{U(.36,0,1,0),U(.64,0,0,0),180}} do
 local f=new("Frame",dread,{BackgroundColor3=Color3.fromRGB(4,3,8),BorderSizePixel=0,Size=spec[1],Position=spec[2],BackgroundTransparency=1})
 new("UIGradient",f,{Rotation=spec[3],Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,1)})})
 f.Name="Edge"..i
 dreadEdges[i]=f
end
local slats=new("Frame",vignette,{BackgroundTransparency=1,Size=U(1,0,1,0)})
for i=1,5 do new("Frame",slats,{BackgroundColor3=Color3.new(),BackgroundTransparency=.35,BorderSizePixel=0,Size=U(1,0,.035,0),Position=U(0,0,i*.18-.12,0)}) end
local pinged={}
local function updateMap(pos,known)
 local t=os.clock()
 local below=pos.Y< -100
 local route=get("Map") or "Briar Glen"
 layer.Visible=not below
 field.LowerLine.Visible=below
 map.RouteName.Text=below and "LOWER LINE" or route:upper()
 map.Legend.Text=below and "●  You     •  Teammate     ↑  Exit to street" or "●  You    ◆  Relay    ■  Repair    +  Rescue    ↓  Passage"
 map.MapTip.Text=below and "Avoid the green spills. All exits lead back to town." or "Fuse boxes show once you're near, a teammate pings them, or they're fixed."
 for _,tag in layer:GetChildren() do
  if tag.Name=="Passage" then tag.Visible=tag:GetAttribute("ClosedOn")~=route end
 end
 local function project(v)
  return below and U(0,v.X*156/72,0,v.Z*2.8) or mapPos(v)
 end
 for p,m in markers do
  local mode=p:GetAttribute("Mode")
  m.Visible=known(p)
  m.BackgroundColor3=color(mode=="Done" and teal or mode=="Ready" and gold or "4e6265")
  local stroke=m:FindFirstChild("Pulse")
  local ping=pinged[p]
  stroke.Thickness=ping and t-ping.clock<45 and 2+2*math.abs(math.sin(t*4)) or 0
 end
 local depot=layer and layer:FindFirstChild("Depot")
 if depot then depot.TextColor3=color(get("Power")==3 and gold or muted) end
 here.Position=project(pos)
 for _,m in dots do m.Visible=false end
 for _,p in Players:GetPlayers() do
  local r=root(p)
  if p==me or not r or (r.Position.Y< -100)~=below or p:GetAttribute("Role")=="Keeper" then continue end
  if not dots[p] then dots[p]=label(field,"",0,0,22,22,23,teal,bold,center) end
  local st=p:GetAttribute("Status")
  if st~="Playing" and st~="Down" then continue end
  local down=p:GetAttribute("Status")=="Down"
  local d=dots[p]
  d.Text=down and "+" or "•"
  d.TextColor3=color(down and alert or teal)
  d.Visible=true
  d.Position=project(r.Position)-U(0,11,0,11)
 end
end
Players.PlayerRemoving:Connect(function(p) if dots[p] then dots[p]:Destroy() dots[p]=nil end end)
local flashlight=new("Part",workspace,{Name="Torch",Anchored=true,CanQuery=false,CanTouch=false,CanCollide=false,Size=V(.1,.1,.1),Transparency=1})
local spot=new("SpotLight",flashlight,{Face=Enum.NormalId.Front,Color=color("ffeac4"),Angle=67,Range=57,Brightness=2.4,Shadows=true})
local shade=new("ColorCorrectionEffect",Lighting,{Name="Night vision"})
local G={lockHint=nil,queue={},tipUntil=0,current=nil,tip=nil} -- lockHint = {id, where, holder, untilClock}
-- The bus on film: leaving the depot, the window seat after boarding, the drive that ends the night.
G.bus=require(script.Parent:WaitForChild("BusRide"))
local pulse,flash,running,specIndex=0,true,false,1
local pulseGoal=0
-- Ghost camera (out or on the bus): free flight, watch only. Keyboard WASD + Q/E + right mouse, pad sticks + triggers,
-- touch: drag on the left half to move, the right half to look.
local freeCam,flyCF,flyYaw,flyPitch=false,nil,0,0
local flyStick,flyLook,flyRise=Vector2.zero,Vector2.zero,0
local touchMove,touchLook=nil,nil
-- Same look on every device: Low quality is a manual toggle only, off by default (phones included).
local low=false
local hiding,hideYaw,hidePitch=nil,0,0
local jolt,fadeAt,blackoutAt=0,-10,-10
local dreadLevel,dreadBeat=0,0
-- Breath fog: a faint puff in front of your face every few seconds on a cold night (off in low quality).
local breathPoint=new("Attachment",flashlight,{Name="Breath",CFrame=C(0,-.45,-1.1)})
local breath=new("ParticleEmitter",breathPoint,{Name="Breath fog",Texture="rbxasset://textures/particles/smoke_main.dds",
 Color=ColorSequence.new(Color3.fromRGB(205,214,226)),LightEmission=0,LightInfluence=.8,Rate=0,Enabled=true,
 Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.25,.86),NumberSequenceKeypoint.new(1,1)}),
 Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.12),NumberSequenceKeypoint.new(1,.9)}),
 Lifetime=NumberRange.new(.9,1.3),Speed=NumberRange.new(.9,1.4),SpreadAngle=Vector2.new(14,14),Drag=2.5,
 Acceleration=V(0,.35,0),EmissionDirection=Enum.NormalId.Front,ZOffset=-.5})
local nextBreath=0

-- Tonight's twist (Night attr Modifier), announced when the night starts.
local modifierText={ThickFog="Thick fog tonight  •  Stay near the lamps",TwoVoices="Two voices tonight  •  They call in pairs",
 DeadBatteries="Dead batteries  •  Your flashlight starts low",FaultyGrid="Faulty grid  •  A district may trip off again",
 Restless="A restless night  •  He shows himself more often"}
local function role() return mine("Role") end
local function reduced() return mine("ReduceFlicker")==true end
local function flashScreen(v)
 if reduced() then pulseGoal=math.max(pulseGoal,v*.6) else pulse=math.max(pulse,v) end
end
local function isKeeper() return role()=="Keeper" and get("Mode")=="Hunter" end
local function watching() return get("Phase")=="Night" and (mine("Status")=="Waiting" or mine("Status")=="Escaped" or mine("Status")=="Out") end
local function sprint(on)
 if running==on then return end
 running=on signal:FireServer("Sprint",on)
end
local lightSent=nil
local function setLight(on)
 flash=on
 if lightSent~=on then lightSent=on signal:FireServer("Light",on) end
end
local function battery()
 local b=mine("Battery")
 return b and math.clamp(b/(Config.Battery and Config.Battery.Max or 100),0,1) or nil
end
-- Things you can ping or reveal on the minimap.
local function pingables()
 local out={}
 for _,n in {"Cabinets","Relays","Batteries","Keys","Hides","Walkies"} do
  local f=town:FindFirstChild(n)
  if not f then continue end
  for _,o in f:GetChildren() do
   local p=o:IsA("BasePart") and o or (o:IsA("Model") and (o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")))
   if p then table.insert(out,p) end
  end
 end
 return out
end
local function known(p)
 local mode=p:GetAttribute("Mode")
 if mode=="Done" then return true end
 if p.Parent==relays and mode=="Ready" then return true end
 local ping=pinged[p]
 if ping and os.clock()-ping.clock<45 then return true end
 local r=root(me)
 return r~=nil and (r.Position-p.Position).Magnitude<60
end
local lastPing=0
local function ping()
 local cam=workspace.CurrentCamera
 if not cam or os.clock()-lastPing<1 then return end
 local best,score=nil,math.huge
 local eye,look=cam.CFrame.Position,cam.CFrame.LookVector
 for _,p in pingables() do
  local d=p.Position-eye
  local dist=d.Magnitude
  if dist>45 or dist<.1 then continue end
  local angle=math.deg(math.acos(math.clamp(d.Unit:Dot(look),-1,1)))
  if angle>40 then continue end
  local s=angle*3+dist
  if s<score then best,score=p,s end
 end
 if best then
  lastPing=os.clock()
  signal:FireServer("Ping",best)
 else
  toast("Nothing worth pinging in view.",2)
 end
end
local function showPing(part,from)
 if not part or not part:IsA("BasePart") then return end
 local old=pinged[part]
 if old and old.board then old.board:Destroy() end
 local board=new("BillboardGui",part,{Name="Ping",AlwaysOnTop=true,Size=U(0,120,0,46),StudsOffsetWorldSpace=V(0,3,0),LightInfluence=0,MaxDistance=400})
 local diamond=new("Frame",board,{BackgroundColor3=color(gold),Size=U(0,16,0,16),Position=U(.5,-8,0,2),Rotation=45,BorderSizePixel=0})
 new("UIStroke",diamond,{Color=color(ink),Thickness=2})
 label(board,from and from.DisplayName or "",0,22,120,20,13,paper,bold,center).TextStrokeTransparency=.3
 pinged[part]={clock=os.clock(),board=board}
 task.delay(12,function() if board.Parent then board:Destroy() end end)
 Score.ping(part)
end
-- Hiding: the server stores the character; we only move the camera.
local function stopHiding()
 if not hiding then return end
 hiding=nil
 vignette.Visible=false
 Score.hide(false)
 local cam=workspace.CurrentCamera
 if cam then cam.CameraType=Enum.CameraType.Custom end
end
local function startHiding(part)
 if not part then return end
 hiding=part hideYaw,hidePitch=0,0
 vignette.Visible=true
 map.Visible=false
 sprint(false)
 Score.hide(true)
 toast("Hidden. Stay quiet until he passes.",3.5)
end
local function leave() if hiding then signal:FireServer("Unhide") end end
local lastStrike=0
local function strike()
 if os.clock()-lastStrike<1.5 then return end
 lastStrike=os.clock()
 signal:FireServer("Strike")
end
local function callBlackout()
 if now()>=(mine("BlackoutAt") or 0) then signal:FireServer("Blackout") end
end
-- Hunter "Call": a mimic voice where you aim (up to Config.Call.Range studs away).
local function callVoice()
 local cam=workspace.CurrentCamera
 local r=root(me)
 if not cam or not r or now()<(mine("CallAt") or 0) then return end
 local range=(Config.Call and Config.Call.Range or 80)-2
 local filter=RaycastParams.new()
 filter.FilterType=Enum.RaycastFilterType.Include
 filter.FilterDescendantsInstances={town,workspace.Terrain}
 filter.IgnoreWater=true
 local hit=workspace:Raycast(cam.CFrame.Position,cam.CFrame.LookVector*range,filter)
 local pos=hit and hit.Position+hit.Normal*1.5 or cam.CFrame.Position+cam.CFrame.LookVector*range
 local off=pos-r.Position
 if off.Magnitude>range then pos=r.Position+off.Unit*range end
 signal:FireServer("Call",pos)
end
local function action(which)
 if settings.Visible and which~="settings" then return end
 if watching() then
  if which=="lamp" or which=="fly" then
   freeCam=not freeCam
   G.bus.free=freeCam
   flyCF=nil
   return
  end
  if which=="seat" then
   if freeCam then freeCam=false G.bus.free=false flyCF=nil Input.MouseBehavior=Enum.MouseBehavior.Default G.bus.seated=true else G.bus.toggle() end
   return
  end
  if freeCam then return end
  if which=="next" or which=="run" then specIndex+=1 elseif which=="prev" then specIndex-=1 end
  return
 end
 if hiding then
  if which=="leave" or which=="map" then leave() end
  return
 end
 if mine("Status")~="Playing" then return end
 if isKeeper() then
  if which=="strike" then strike() elseif which=="blackout" then callBlackout() elseif which=="call" then callVoice()
  elseif which=="map" then map.Visible=not map.Visible
  elseif which=="run" then sprint(not running) end
  return
 end
 if which=="lamp" then
  local b=battery()
  if not flash and b and b<=0 then toast("Flashlight battery is dead. Find a battery.",3) return end
  setLight(not flash) Score.torch()
 elseif which=="map" then map.Visible=not map.Visible
 elseif which=="ping" then ping()
 elseif which=="run" then sprint(not running) end
end
for n,b in {Map="map",Light="lamp",Ping="ping",Run="run",Leave="leave",Strike="strike",Blackout="blackout",Call="call",Prev="prev",Next="next",Fly="fly",Seat="seat"} do
 allButtons[n].Activated:Connect(function() action(b) end)
end
-- Tests (and other local scripts) can press a HUD action: gui.Action:Fire("fly").
new("BindableEvent",gui,{Name="Action"}).Event:Connect(function(which) if type(which)=="string" then action(which) end end)
local function setLow(on)
 low=on
 gui:SetAttribute("LowQuality",on)
 me:SetAttribute("LowQuality",on)
 lowButton.Text=on and "On" or "Off"
 lowButton.BackgroundColor3=color(on and "2f6b5c" or "26363d")
end
setLow(low)
lowButton.Activated:Connect(function() setLow(not low) end)
do
local flickerButton=toggleRow(92,"Reduce flicker")
flickerButton.Name="ReduceFlicker"
local captionButton=toggleRow(132,"Captions")
captionButton.Name="Captions"
local guideButton=toggleRow(172,"Minimal guide")
guideButton.Name="MinimalGuide"
label(settings,"Brightness",20,212,170,24,15,paper,plain)
local brightValue=label(settings,"50%",196,212,84,24,14,gold,mono,Enum.TextXAlignment.Right)
local function stepButton(x,text)
 return bevel(new("TextButton",settings,{Size=U(0,34,0,30),Position=U(0,x,0,240),BackgroundColor3=color("26363d"),
  Font=bold,TextSize=18,TextColor3=color(paper),Text=text,BorderSizePixel=0,Selectable=true}),8)
end
local dimmer,brighter=stepButton(20,"−"),stepButton(246,"+")
dimmer.Name="Dimmer" brighter.Name="Brighter"
local track=bevel(new("TextButton",settings,{Name="BrightnessTrack",Size=U(0,190,0,30),Position=U(0,56,0,240),BackgroundColor3=color("1b2a31"),
 Text="",AutoButtonColor=false,BorderSizePixel=0,Selectable=false}),8)
local rail=bevel(box(track,10,13,170,4,"45565b"),2)
local knob=dot(rail,18,gold)
knob.Position=U(.5,0,.5,0)
-- Saved settings: shown from the LocalPlayer attrs the server publishes; changes apply locally at once and are sent.
local function paintToggle(b,on)
 b.Text=on and "On" or "Off"
 b.BackgroundColor3=color(on and "2f6b5c" or "26363d")
end
local function showSettings()
 paintToggle(flickerButton,mine("ReduceFlicker")==true)
 paintToggle(captionButton,mine("Captions")==true)
 paintToggle(guideButton,mine("MinimalGuide")==true)
 local v=tonumber(mine("Brightness")) or .5
 brightValue.Text=math.round(v*100).."%"
 knob.Position=U(math.clamp(v,0,1),0,.5,0)
end
local sentAt,pendingBright=0,nil
local function setSetting(k,v)
 me:SetAttribute(k,v)
 showSettings()
 if k=="Brightness" then
  pendingBright=v
  if os.clock()-sentAt<.25 then return end
  sentAt=os.clock()
  pendingBright=nil
 end
 signal:FireServer("Setting",k,v)
end
for _,k in {"ReduceFlicker","Captions","Brightness","MinimalGuide"} do me:GetAttributeChangedSignal(k):Connect(showSettings) end
showSettings()
flickerButton.Activated:Connect(function() setSetting("ReduceFlicker",mine("ReduceFlicker")~=true) end)
captionButton.Activated:Connect(function() setSetting("Captions",mine("Captions")~=true) end)
guideButton.Activated:Connect(function() setSetting("MinimalGuide",mine("MinimalGuide")~=true) end)
local function nudge(d) setSetting("Brightness",math.clamp(math.round(((tonumber(mine("Brightness")) or .5)+d)*20)/20,0,1)) end
dimmer.Activated:Connect(function() nudge(-.05) end)
brighter.Activated:Connect(function() nudge(.05) end)
local dragging=false
local function dragTo(x)
 local a,w=rail.AbsolutePosition.X,rail.AbsoluteSize.X
 if w>0 then setSetting("Brightness",math.clamp(math.round((x-a)/w*100)/100,0,1)) end
end
track.InputBegan:Connect(function(k)
 if k.UserInputType==Enum.UserInputType.MouseButton1 or k.UserInputType==Enum.UserInputType.Touch then
  dragging=true
  dragTo(k.Position.X)
 end
end)
Input.InputChanged:Connect(function(k)
 if dragging and (k.UserInputType==Enum.UserInputType.MouseMovement or k.UserInputType==Enum.UserInputType.Touch) then dragTo(k.Position.X) end
end)
Input.InputEnded:Connect(function(k)
 if dragging and (k.UserInputType==Enum.UserInputType.MouseButton1 or k.UserInputType==Enum.UserInputType.Touch) then
  dragging=false
  if pendingBright then sentAt=0 setSetting("Brightness",pendingBright) end
 end
end)
end
local function openSettings(on)
 settings.Visible=on
 if on and Input.PreferredInput==Enum.PreferredInput.Gamepad then GuiService.SelectedObject=lowButton
 elseif not on and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(settings) then GuiService.SelectedObject=nil end
end
gear.Activated:Connect(function() openSettings(not settings.Visible) end)
closeSettings.Activated:Connect(function() openSettings(false) end)
local K=Enum.KeyCode
local paperNote={} -- the "how to win" paper (see "How-to-win paper" below): open(on), isOpen()
Input.InputBegan:Connect(function(k,processed)
 local code=k.KeyCode
 if mine("SecurityFeed") or mine("Venting") or mine("ConcourseOpen") then return end
 if paperNote.open and not processed and (code==K.N or code==K.DPadDown) and get("Phase")=="Night" then paperNote.open(not paperNote.isOpen()) return end
 if paperNote.isOpen and paperNote.isOpen() and (code==K.ButtonB or code==K.Return or code==K.Escape) then paperNote.open(false) return end
 if hiding and (code==K.E or code==K.ButtonB) then leave() return end
 if processed then return end
 if k.UserInputType==Enum.UserInputType.MouseButton1 and isKeeper() and mine("Status")=="Playing" and not map.Visible then strike() return end
 if freeCam and watching() and (code==K.Q or code==K.E or code==K.ButtonL1 or code==K.ButtonR1) then return end
 if code==K.F or code==K.ButtonY then action("lamp")
 elseif code==K.C or code==K.ButtonX or code==K.V then
  if watching() then if code~=K.C and G.bus.riding() then action("seat") end elseif code~=K.V and isKeeper() then action("call") end
 elseif code==K.M or code==K.ButtonB then action("map")
 elseif code==K.G or code==K.DPadUp then action("ping")
 elseif code==K.ButtonR2 then action("strike")
 elseif code==K.Q or code==K.ButtonL2 then if watching() then action("prev") else action("blackout") end
 elseif code==K.Left or code==K.ButtonL1 or code==K.DPadLeft then action("prev")
 elseif code==K.Right or code==K.ButtonR1 or code==K.DPadRight or code==K.E then if watching() then action("next") end
 elseif code==K.ButtonL3 or code==K.LeftShift then action("run")
 elseif code==K.ButtonSelect or code==K.O then openSettings(not settings.Visible) end
end)
Input.InputEnded:Connect(function(k)
 if k.KeyCode==K.LeftShift then sprint(false) end
end)
-- Look-around while hidden (mouse delta, right stick, touch drag); ghost-camera sticks, triggers and touch drags.
local stick=Vector2.zero
Input.InputChanged:Connect(function(k)
 if freeCam and watching() then
  if k.KeyCode==K.Thumbstick1 then flyStick=Vector2.new(k.Position.X,k.Position.Y)
  elseif k.KeyCode==K.Thumbstick2 then flyLook=Vector2.new(k.Position.X,k.Position.Y)
  elseif k.KeyCode==K.ButtonR2 then flyRise=k.Position.Z
  elseif k.KeyCode==K.ButtonL2 then flyRise=-k.Position.Z
  elseif k.UserInputType==Enum.UserInputType.Touch then
   if touchMove and k==touchMove.input then
    local off=Vector2.new(k.Position.X,k.Position.Y)-touchMove.start
    flyStick=Vector2.new(math.clamp(off.X/70,-1,1),math.clamp(-off.Y/70,-1,1))
   elseif touchLook and k==touchLook then
    flyYaw-=math.rad(k.Delta.X*.3) flyPitch-=math.rad(k.Delta.Y*.3)
   end
  end
  return
 end
 if not hiding then return end
 if k.KeyCode==K.Thumbstick2 then stick=Vector2.new(k.Position.X,k.Position.Y)
 elseif k.UserInputType==Enum.UserInputType.Touch then
  hideYaw-=k.Delta.X*.25 hidePitch-=k.Delta.Y*.25
 end
end)
Input.InputBegan:Connect(function(k,processed)
 if processed or not (freeCam and watching()) or k.UserInputType~=Enum.UserInputType.Touch then return end
 local cam=workspace.CurrentCamera
 local half=cam and cam.ViewportSize.X/2 or 400
 if k.Position.X<half then touchMove={input=k,start=Vector2.new(k.Position.X,k.Position.Y)} else touchLook=k end
end)
Input.InputEnded:Connect(function(k)
 if touchMove and k==touchMove.input then touchMove=nil flyStick=Vector2.zero end
 if k==touchLook then touchLook=nil end
end)
Input.WindowFocusReleased:Connect(function() sprint(false) end)
-- "He is unleashed" warning: a red title card high on the screen, faded in and out (no flashing, so it is safe with
-- Reduce flicker on). The goal line keeps a reminder for the rest of the night.
local showUnleashed
do
local unleashCard=new("Frame",fx,{Name="Unleashed",AnchorPoint=Vector2.new(.5,.5),Position=U(.5,0,.27,0),
 Size=U(.86,0,0,124),BackgroundTransparency=1,Visible=false})
new("UISizeConstraint",unleashCard,{MaxSize=Vector2.new(680,124)})
local unleashTitle=new("TextLabel",unleashCard,{Name="Title",Text="HE IS UNLEASHED",Font=bold,TextScaled=true,
 TextColor3=color("ff3b30"),TextStrokeColor3=color("000000"),TextStrokeTransparency=.35,BackgroundTransparency=1,
 Size=U(1,0,0,64),TextTransparency=1})
new("UITextSizeConstraint",unleashTitle,{MaxTextSize=54})
local unleashNote=new("TextLabel",unleashCard,{Name="Note",Text="He no longer waits for noise. He is hunting now.",
 Font=plain,TextScaled=true,TextColor3=color(paper),TextStrokeColor3=color("000000"),TextStrokeTransparency=.45,
 BackgroundTransparency=1,Position=U(0,0,0,70),Size=U(1,0,0,30),TextTransparency=1})
new("UITextSizeConstraint",unleashNote,{MaxTextSize=22})
function showUnleashed()
 local tweens=game:GetService("TweenService")
 local shown=os.clock()
 unleashCard:SetAttribute("Shown",shown)
 unleashCard.Visible=true
 for _,o in {unleashTitle,unleashNote} do
  o.TextTransparency=1 o.TextStrokeTransparency=1
  tweens:Create(o,TweenInfo.new(.7),{TextTransparency=0,TextStrokeTransparency=.4}):Play()
 end
 if not reduced() then jolt=math.max(jolt,.22) end
 task.delay(6.5,function()
  if unleashCard:GetAttribute("Shown")~=shown then return end
  for _,o in {unleashTitle,unleashNote} do tweens:Create(o,TweenInfo.new(1.6),{TextTransparency=1,TextStrokeTransparency=1}):Play() end
  task.delay(1.7,function() if unleashCard:GetAttribute("Shown")==shown then unleashCard.Visible=false end end)
 end)
end
end
-- Guidance state and functions (filled in further down, see "Guidance").
local guide,updateMarker,tip,minimal,holdWord,pressWord
local function capturedNear(p,pos)
 local cam=workspace.CurrentCamera
 if p==me or not cam or typeof(pos)~="Vector3" then return end
 local d=(cam.CFrame.Position-pos).Magnitude
 local who=typeof(p)=="Instance" and p:IsA("Player") and p.DisplayName or "Someone"
 if d<=120 then
  Score.captured(pos,d)
  toast(who.." was taken nearby.",3.5)
 elseif typeof(p)=="Instance" and p:IsA("Player") then
  toast(who.." was taken.",3)
 end
end
signal.OnClientEvent:Connect(function(kind,a,b,c)
 if me:GetAttribute("InDepot") then return end
 if kind=="News" then toast(a)
 elseif kind=="Door" then if a then Score.door(a,b) end
 elseif kind=="Glass" and a then
  Score.glass(a)
  local cam=workspace.CurrentCamera
  if cam and (cam.CFrame.Position-a.Position).Magnitude<47 then
   flashScreen(.24)
   if not reduced() then jolt=.38 end
   toast("Something is at the window…",2.5)
  end
 elseif kind=="Breach" and typeof(a)=="CFrame" then
  -- He came through a window or a door (the pieces and the noise are Breach.client's).
  local cam=workspace.CurrentCamera
  if cam and (cam.CFrame.Position-a.Position).Magnitude<34 then
   if not reduced() then jolt=math.max(jolt,.42) end
   if not isKeeper() then toast(b=="Glass" and "He's through the window. RUN!" or "He broke the door down. RUN!",3) end
  end
 elseif kind=="Brush" then
  -- His opening charge reached you. No harm done, this time.
  flashScreen(.3)
  if not reduced() then jolt=math.max(jolt,.6) end
  toast("He let you go. He won't next time.",4)
 elseif kind=="Power" or kind=="Click" then if a then Score.switch(a,kind=="Power") end
 elseif kind=="Trip" then if a then Score.switch(a,false) end
 elseif kind=="Unleashed" then
  if type(Score.unleash)=="function" then Score.unleash() end
  if not isKeeper() then showUnleashed() end
  gui:SetAttribute("LastUnleashed",os.clock())
 elseif kind=="Search" then toast("Footsteps outside… he is checking the hiding places.",4)
 elseif kind=="Caught" then
  map.Visible=false sprint(false)
  local whispered=type(Score.whisper)=="function"
  if a==true then
   -- The final catch: no blackout yet. A whisper at your ear, then the camera pulls out of your head and you watch
   -- yourself being dragged into the fog (see takenView); the screen goes black as the mist closes.
   if whispered then Score.whisper() else Score.caught() end
   gui:SetAttribute("LastCaught",os.clock())
   return
  end
  -- Darkness and a whisper: the flashlight dies, the screen goes black, a voice right at your ear, then you're down.
  fadeAt=os.clock()
  if whispered then Score.whisper() else Score.caught() end
  local at=fadeAt
  task.delay(1.6,function()
   if fadeAt~=at then return end
   flashScreen(.5)
   if whispered then Score.caught() end
  end)
  gui:SetAttribute("LastCaught",os.clock())
 elseif kind=="Locked" and type(a)=="string" then
  -- You tried a locked door: the guide points at its key for a while.
  G.lockHint={id=a,where=b,holder=c,untilClock=os.clock()+45}
  if tip then tip("locked","Locked doors need their key. Follow the marker to it.") end
 elseif kind=="Captured" then capturedNear(a,b)
 elseif kind=="Ping" then showPing(a,b)
 elseif kind=="Sensed" then
  -- Hunter mode: the Night Caller player just felt where you are (every 10 s, for 2 s).
  if type(Score.sensed)=="function" then Score.sensed() end
  toast("He senses you…",2)
  gui:SetAttribute("SensedAt",os.clock())
 elseif kind=="Sense" then
  -- You (the Night Caller player) feel every survivor in the open for a moment: a hot pulse at the screen edge.
  if type(Score.sense)=="function" then Score.sense() end
  local pulse=fx:FindFirstChild("SensePulse") or new("Frame",fx,{Name="SensePulse",Size=U(1,0,1,0),BorderSizePixel=0,
   BackgroundColor3=Color3.fromRGB(255,110,60),BackgroundTransparency=1,ZIndex=2})
  pulse.BackgroundTransparency=.82
  game:GetService("TweenService"):Create(pulse,TweenInfo.new(.7,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1}):Play()
  gui:SetAttribute("SensePulses",(gui:GetAttribute("SensePulses") or 0)+1)
 elseif kind=="Hide" then startHiding(a)
 elseif kind=="Unhide" then stopHiding()
 elseif kind=="Blackout" and typeof(a)=="Vector3" then
  if type(Score.blackout)=="function" then Score.blackout(a) end
  if not isKeeper() then
   blackoutAt=os.clock()
   toast("The lights die around you…",3)
  end
 end
end)
me:GetAttributeChangedSignal("Hiding"):Connect(function() if not mine("Hiding") then stopHiding() end end)
me:GetAttributeChangedSignal("IntroSkipped"):Connect(function() if mine("IntroSkipped")==true then signal:FireServer("IntroSkipped") end end)
local captionLines,captionOrder={},0
do
-- Captions (Score.onCue from the sound mix): one line per cue, newest at the bottom, gone after 4 s.
local cueText={Door="A door creaks",Glass="Tapping on glass",Footsteps="Footsteps",Growl="A low growl",Breath="Heavy breathing",
 Whisper="A rasp at your ear",Mimic="A voice calls out",Crows="Crows burst into the air",Phone="A phone rings",Alarm="A car alarm wails",
 Help='Someone calls “Help me!”',Scratch="Claws scrape the glass",Retreat="Footsteps fade away",Stare="Two clicks and a rising growl",
 Dog="A dog barks",Howl="A distant howl",Lamp="A streetlight pops",Blackout="The lights die",Siren="A siren wails",Horn="The bus horn sounds",
 Captured="Someone cries out",Ping="Ping",Walkie="Walkie static",Heartbeat="Your heartbeat pounds",Switch="A switch clunks",Power="Power hums back on",
 Splash="Splashing through water",Unleashed="A deep groan rolls across the whole town",
 Lunge="Something lunges",Grab="Claws seize someone",Drag="Something is dragged across the ground",Collapse="A body hits the ground",
 Crawl="Someone crawls",Groan="A long groan echoes through the valley",Shriek="A piercing shriek",
 Click="A jaw clicks twice",Rattle="Something rattles a hiding place",Taken="A far, long cry fades into the mist",
 Rattling="A locked door rattles",Locked="A locked door rattles",Fuse="A fuse snaps into place",Relay="A relay lever clanks",Jump="Feet land hard",
 Wade="Wading through water",Battery="Your flashlight flickers low",Key="Keys jingle",Scream="A scream in the distance",Thud="A heavy thud",
 Scrape="Something scrapes the ground",Creak="Floorboards creak",Knock="Knocking",
 Plea="A voice pleads, then breaks into a roar",Bawl="A roaring scream echoes",Spark="Sparks crack from a fuse box",
 Bolt="A bolt slides",Gate="An iron gate grinds open",Patrol="Heavy footsteps on stone"}
local function direction(pos)
 local cam=workspace.CurrentCamera
 if typeof(pos)~="Vector3" or not cam then return nil end
 local rel=cam.CFrame:PointToObjectSpace(pos)
 local flat=Vector2.new(rel.X,rel.Z)
 if flat.Magnitude<7 then return "right beside you" end
 local deg=math.deg(math.atan2(rel.X,-rel.Z))
 return if math.abs(deg)<40 then "ahead" elseif math.abs(deg)>135 then "behind you" elseif deg<0 then "to your left" else "to your right"
end
local function caption(kind,pos)
 if mine("Captions")~=true or typeof(kind)~="string" then return end
 local text=cueText[kind] or kind
 local dir=direction(pos)
 local line="["..text..(dir and " — "..dir or "").."]"
 for _,l in captionLines do
  if l.text==line then l.expires=os.clock()+4 return end
 end
 captionOrder+=1
 local box=new("TextLabel",captions,{Text=line,Font=plain,TextSize=15,TextColor3=color(paper),BackgroundColor3=color(ink),BackgroundTransparency=.25,
  Size=U(0,0,0,22),AutomaticSize=Enum.AutomaticSize.X,LayoutOrder=captionOrder,BorderSizePixel=0})
 new("UIPadding",box,{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)})
 bevel(box,5)
 table.insert(captionLines,{text=line,label=box,expires=os.clock()+4})
 while #captionLines>3 do table.remove(captionLines,1).label:Destroy() end
 gui:SetAttribute("Caption",line)
end
if type(Score.onCue)=="function" then pcall(Score.onCue,caption) end
new("BindableEvent",gui,{Name="Caption"}).Event:Connect(caption)
end
me:GetAttributeChangedSignal("LightOn"):Connect(function()
 if mine("LightOn")==false and flash then flash=false lightSent=false end
end)
local heldKeys=""
me:GetAttributeChangedSignal("Keys"):Connect(function()
 local k=mine("Keys") or ""
 if #k>#heldKeys then Score.keys() toast("Picked up a key.",2.5) end
 heldKeys=k
end)
-- The Night Caller player's view of survivors. Survivors are INVISIBLE to him (local transparency) unless they are
-- within Reveal.See studs of him, Revealed (sprinting, wading or loud, or a Blackout) or Sensed (the 10 s pulse).
-- Close ones get a soft warm glow (Occluded depth), brighter when their flashlight is on; Revealed / Sensed ones show
-- through walls (AlwaysOnTop, named "Revealed"). At most 24 Highlights (engine limit 31).
local marks={cloaked={}}
local function updateReveals()
 local keeper=isKeeper() and mine("Status")=="Playing"
 local mr=root(me)
 local cam=workspace.CurrentCamera
 local eye=(mr and mr.Position) or (cam and cam.CFrame.Position)
 local see=(Config.Reveal or {}).See or 25
 local cloaked=marks.cloaked
 local function cloak(c,on)
  local v=on and 1 or 0
  for _,o in c:GetDescendants() do
   if (o:IsA("BasePart") or o:IsA("Decal")) and o.LocalTransparencyModifier~=v then o.LocalTransparencyModifier=v end
  end
 end
 local list={}
 local unseen=0
 for _,p in Players:GetPlayers() do
  local c=p.Character
  local r=c and c:FindFirstChild("HumanoidRootPart")
  local st=p:GetAttribute("Status")
  local revealed=p:GetAttribute("Revealed")==true or p:GetAttribute("Sensed")==true
  local hideIt=false
  if keeper and p~=me and r and eye and p:GetAttribute("Role")~="Keeper" and (st=="Playing" or st=="Down") then
   local d=(r.Position-eye).Magnitude
   if revealed or d<=see then
    if p:GetAttribute("Hiding")~=true then table.insert(list,{p=p,c=c,d=d,revealed=revealed}) end
   else
    hideIt=true
   end
  end
  if hideIt then
   if cloaked[p] and cloaked[p]~=c and cloaked[p].Parent then cloak(cloaked[p],false) end
   cloaked[p]=c
   cloak(c,true)
   unseen+=1
  elseif cloaked[p] then
   if cloaked[p].Parent then cloak(cloaked[p],false) end
   cloaked[p]=nil
  end
 end
 for p in cloaked do if not p.Parent then cloaked[p]=nil end end
 gui:SetAttribute("Unseen",unseen)
 table.sort(list,function(a,b) return a.d<b.d end)
 local want={}
 for i,v in list do if i<=24 then want[v.p]=v end end
 for p,h in marks do
  if p~="cloaked" and (not want[p] or h.Parent~=want[p].c) then h:Destroy() marks[p]=nil end
 end
 for p,v in want do
  local h=marks[p]
  if not h then
   h=new("Highlight",v.c,{Name="Warm",FillColor=Color3.fromRGB(255,164,92),OutlineColor=Color3.fromRGB(255,214,160)})
   marks[p]=h
  end
  local lit=p:GetAttribute("LightOn")==true
  h.Name=v.revealed and "Revealed" or "Warm"
  h.DepthMode=v.revealed and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
  h.FillColor=v.revealed and Color3.fromRGB(255,120,84) or Color3.fromRGB(255,164,92)
  h.FillTransparency=if v.revealed then .45 elseif lit then .62 else .8
  h.OutlineTransparency=if v.revealed then 0 elseif lit then .35 else .6
 end
 gui:SetAttribute("WarmMarks",#list)
end
-- Guidance: the NEXT thing to do and where it is. A downed teammate comes first, then the bus once every district is
-- lit, then a ready relay, then the nearest ready fuse box (or the key for the locked house it is in). Trying a locked
-- door points you to its key for a while. Never points at the Night Caller.
do
local ui={}
ui.anchor=new("Part",workspace,{Name="GuideMarker",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
 Transparency=1,Size=V(.2,.2,.2),Locked=true})
ui.waypoint=new("BillboardGui",ui.anchor,{Name="Waypoint",AlwaysOnTop=true,Size=U(0,150,0,74),LightInfluence=0,
 MaxDistance=1e5,Enabled=false,ClipsDescendants=false})
ui.ring=new("Frame",ui.waypoint,{Name="Ring",AnchorPoint=Vector2.new(.5,.5),Position=U(.5,0,0,20),Size=U(0,22,0,22),
 Rotation=45,BackgroundColor3=color(gold),BackgroundTransparency=.1,BorderSizePixel=0})
new("UIStroke",ui.ring,{Color=color(ink),Thickness=2})
ui.label=new("TextLabel",ui.waypoint,{Name="Label",Text="",Font=bold,TextSize=15,TextColor3=color(paper),TextStrokeTransparency=.25,
 BackgroundTransparency=1,Size=U(1,0,0,20),Position=U(0,0,0,38)})
ui.dist=new("TextLabel",ui.waypoint,{Name="Distance",Text="",Font=mono,TextSize=14,TextColor3=color(gold),TextStrokeTransparency=.25,
 BackgroundTransparency=1,Size=U(1,0,0,16),Position=U(0,0,0,56)})
ui.arrow=new("Frame",fx,{Name="GuideArrow",AnchorPoint=Vector2.new(.5,.5),Size=U(0,70,0,70),BackgroundTransparency=1,Visible=false,ZIndex=3})
ui.head=new("TextLabel",ui.arrow,{Name="Head",Text="➤",Font=bold,TextSize=38,TextColor3=color(gold),TextStrokeTransparency=.2,
 BackgroundTransparency=1,AnchorPoint=Vector2.new(.5,.5),Position=U(.5,0,.5,-6),Size=U(0,44,0,44),ZIndex=3})
ui.arrowDist=new("TextLabel",ui.arrow,{Name="Distance",Text="",Font=mono,TextSize=14,TextColor3=color(paper),TextStrokeTransparency=.2,
 BackgroundTransparency=1,Position=U(0,-15,1,-16),Size=U(1,30,0,16),ZIndex=3})
function minimal() return mine("MinimalGuide")==true end
local function metres(studs) return math.floor(studs*.28+.5).." m" end
local function hasKey(id)
 local k=mine("Keys")
 return typeof(k)=="string" and (","..k..","):find(","..id..",",1,true)~=nil
end
-- Where the key for a lock is: a teammate carrying it, else the key itself (Persistent Keys model).
local function keyTarget(id)
 for _,p in Players:GetPlayers() do
  local k=p:GetAttribute("Keys")
  if p~=me and typeof(k)=="string" and (","..k..","):find(","..id..",",1,true) and root(p) then return root(p),"with "..p.DisplayName end
 end
 local folder=town:FindFirstChild("Keys")
 for _,part in folder and folder:GetChildren() or {} do
  if part:IsA("BasePart") and part:GetAttribute("KeyId")==id and not part:GetAttribute("Taken") then
   local where=part:GetAttribute("Where")
   return part,typeof(where)=="string" and where or "somewhere in town"
  end
 end
 return nil,"somewhere in town"
end
-- The box by the spawn that is always live (Night attr FirstFuse): the first job of the night while it still needs fixing,
-- unless they have already gone somewhere else.
function G.firstFuse(r)
 local name=get("FirstFuse")
 local at=get("OpeningAt")
 if typeof(name)~="string" or name=="" or (get("Power") or 0)>0 or (typeof(at)=="number" and now()-at>90) then return nil end
 local part=cabinets:FindFirstChild(name)
 if not part or part:GetAttribute("Mode")~="Ready" or not r or (part.Position-r.Position).Magnitude>130 then return nil end
 return part
end
-- Picks the goal: {part, step, title, note (extra), label (for the marker)} or nil.
local function pickGoal(r)
 local best,bd=nil,math.huge
 local function consider(part,score,info)
  local d=(part.Position-r.Position).Magnitude+score
  if d<bd then best,bd=info,d info.part=part end
 end
 local climax=get("Climax")==true
 if not climax then
  for _,p in Players:GetPlayers() do
   local pr=root(p)
   if p~=me and pr and p:GetAttribute("Status")=="Down" then
    local left=math.max(0,(p:GetAttribute("Deadline") or now())-now())
    consider(pr,-5000,{step="!",title="Help "..p.DisplayName.." up",note=string.format("%ds LEFT",math.ceil(left)),label="Help up"})
   end
  end
  if best then return best end
 end
 -- A locked door you just tried: its key (unless you have it now or it was opened).
 local lockHint=G.lockHint
 if lockHint and os.clock()<lockHint.untilClock and not hasKey(lockHint.id) then
  local part,where=keyTarget(lockHint.id)
  if part then
   return {part=part,step="1",title="Get the "..lockHint.id.." key",note="KEY "..string.upper(where),label=lockHint.id.." key"}
  end
 end
 local stop=busPart()
 -- The castle nights: after the third relay the bus key comes first, then the bus.
 if (get("Power") or 0)>=3 and get("CastleOn")==true and get("BusUnlocked")~=true then
  local left=climax and "BUS LEAVES IN "..clock((get("ClimaxEnd") or now())-now()) or "THE GATE IS OPEN"
  if mine("BusKey")==true and stop then
   return {part=stop,step="3",title="Bring the bus key to the bus!",note=left.."  •  "..(get("Bus") and "UNLOCK IT" or "BUS STOP"),label="Bus"}
  end
  local holder=get("KeyHolder")
  if typeof(holder)=="string" and holder~="" and stop then
   return {part=stop,step="3",title="Get to the bus: "..holder.." has the key",note=left,label="Bus stop"}
  end
  local model=town:FindFirstChild("Bus Key")
  local key=model and model:FindFirstChild("Bus key")
  local marks=town:FindFirstChild("Marks")
  local gate=marks and marks:FindFirstChild("CastleGate")
  if key then
   G.night=G.night or {}
   local round=get("Round") or 0
   if gate and (gate.Position-r.Position).Magnitude<16 then G.night[round]=true end
   if key:GetAttribute("Dropped")==true then
    return {part=key,step="3",title="Pick up the dropped bus key",note=left,label="Bus key"}
   end
   if gate and not G.night[round] then
    return {part=gate,step="3",title="Go to the castle: the bus key is inside",note=left.."  •  TOP FLOOR",label="Castle gate"}
   end
   return {part=key,step="3",title="Find the bus key: castle, top floor",note=left.."  •  BOLT A ROOM TO HIDE",label="Bus key"}
  end
 end
 if (get("Power") or 0)>=3 and stop then
  local title=climax and "THE BUS LEAVES IN "..clock((get("ClimaxEnd") or now())-now()):gsub("^0","") or (get("Bus") and "Board the bus!" or "Get to the bus stop")
  return {part=stop,step="3",title=title,note=get("Bus") and "BOARD NOW" or "BUS IN "..clock((get("Arrival") or 0)-now()),label=get("Bus") and "Board" or "Bus stop"}
 end
 local need=get("Need") or 0
 local first=G.firstFuse(r)
 if first then
  return {part=first,step="1",title="Get the nearest fuse box running",note="BEFORE HE COMES BACK",label="Fuse box"}
 end
 for p in markers do
  if not p.Parent or p:GetAttribute("Mode")~="Ready" then continue end
  if p.Parent==relays then
   consider(p,-30,{step="2",title="Switch on the "..p.Name.." relay",note=string.format("%d OF 3 DISTRICTS LIT",get("Power") or 0),label=p.Name.." relay"})
  else
   local name=names[p:GetAttribute("Circuit") or 0] or "town"
   local info={step="1",title=string.format("Fix the amber fuse boxes in %s (%d of %d)",name,get(name) or 0,need),label="Fuse box"}
   local lock=p:GetAttribute("Behind")
   if typeof(lock)=="string" and not hasKey(lock) then
    -- Inside a locked house: the key first.
    local part,where=keyTarget(lock)
    if part then
     consider(part,15,{step="1",title="Get the "..lock.." key",note="A FUSE BOX IS LOCKED IN "..string.upper(lock).."  •  KEY "..string.upper(where),label=lock.." key"})
     continue
    end
   end
   consider(p,0,info)
  end
 end
 return best
end
local tipsShown={}
function tip(id,text)
 if tipsShown[id] or minimal() or (tonumber(mine("TotalEscapes")) or 0)>0 then return end
 tipsShown[id]=true
 table.insert(G.queue,text)
end
function pressWord()
 local k=Input.PreferredInput
 return k==Enum.PreferredInput.Touch and "Tap" or k==Enum.PreferredInput.Gamepad and "Press X" or "Press E"
end
function holdWord()
 local k=Input.PreferredInput
 return k==Enum.PreferredInput.Touch and "Tap and hold" or k==Enum.PreferredInput.Gamepad and "Hold X" or "Hold E"
end
local function pointArrow(cam,pos,dist)
 local vp=cam.ViewportSize
 local v,on=cam:WorldToViewportPoint(pos)
 local margin=60
 if on and v.X>margin and v.X<vp.X-margin and v.Y>margin and v.Y<vp.Y-margin then ui.arrow.Visible=false return false end
 local rel=cam.CFrame:PointToObjectSpace(pos)
 local d=Vector2.new(rel.X,-rel.Y)
 if rel.Z>0 and d.Magnitude<.1 then d=Vector2.new(0,1) end
 if d.Magnitude<1e-3 then d=Vector2.new(1,0) end
 local c=vp/2
 local s=math.min((c.X-margin)/math.max(math.abs(d.X),1e-3),(c.Y-margin)/math.max(math.abs(d.Y),1e-3))
 local p=c+d*s
 ui.arrow.Position=U(0,p.X,0,p.Y)
 ui.head.Rotation=math.deg(math.atan2(d.Y,d.X))
 ui.arrowDist.Text=metres(dist)
 ui.arrow.Visible=true
 return true
end
function guide(camera,r)
 local g=pickGoal(r)
 G.current=g
 if not g then
  card.step("1")
  goalTitle.Text="Search the houses for amber fuse boxes"
  goalNote.Text=(Input.PreferredInput==Enum.PreferredInput.Gamepad and "D-PAD UP" or Input.PreferredInput==Enum.PreferredInput.Touch and "TAP PING" or "G").."   •   PING WHAT YOU FIND"
  return
 end
 local point=g.part.Position
 local delta=point-r.Position
 local rel=camera.CFrame:VectorToObjectSpace(delta)
 local deg=math.deg(math.atan2(rel.X,-rel.Z))
 local dir=if math.abs(deg)<17 then "AHEAD" elseif math.abs(deg)>150 then "BEHIND" elseif deg<0 then "<  LEFT" else "RIGHT  >"
 card.step(g.step)
 goalTitle.Text=g.title
 local extra=g.note and g.note~="" and "   •   "..g.note or ""
 if get("UnleashedAt") and not get("Climax") then extra=extra.."   •   HE IS UNLEASHED" end
 goalNote.Text=string.format("%s   •   %s%s",dir,metres(delta.Magnitude),extra)
end
-- The marker and edge arrow follow the current goal (full guide only; never while hiding, down or on the map).
function updateMarker(cam,on)
 local g=G.current
 local part=g and g.part
 if not on or not part or not part.Parent or minimal() then
  ui.waypoint.Enabled=false ui.arrow.Visible=false
  gui:SetAttribute("Waypoint","")
  return
 end
 local r=root(me)
 local dist=r and (part.Position-r.Position).Magnitude or 0
 local top=part.Position+V(0,(part:IsA("BasePart") and part.Size.Y/2 or 0)+2.2,0)
 ui.anchor.CFrame=CFrame.new(top)
 local near=dist<7
 ui.waypoint.Enabled=not near
 local beat=.5+.5*math.sin(os.clock()*(reduced() and 2 or 5))
 ui.ring.Size=U(0,20+beat*8,0,20+beat*8)
 ui.ring.BackgroundTransparency=.05+beat*.25
 ui.label.Text=g.label or ""
 ui.dist.Text=metres(dist)
 if near then ui.arrow.Visible=false else pointArrow(cam,top,dist) end
 gui:SetAttribute("Waypoint",(g.label or "").."@"..math.floor(dist))
end
end
-- Teammate name tags: soft, in-world (walls hide them), within 45 studs (30 in thick fog), fading toward the edge.
-- Never on someone hiding, never on the Night Caller player, and only while you are out there yourself.
do
 local tags={}
 local nextTags=0
 local function tagFor(p)
  local t=tags[p]
  if t then return t end
  -- Straight in PlayerGui with ResetOnSpawn off (a Folder there is cleared when your character spawns).
  local b=new("BillboardGui",me.PlayerGui,{Name="Tag_"..p.Name,Size=U(0,150,0,40),StudsOffset=V(0,3.3,0),AlwaysOnTop=false,LightInfluence=0,
   MaxDistance=60,ResetOnSpawn=false,Enabled=false})
  local name=label(b,p.DisplayName,0,0,150,22,15,paper,bold,center)
  name.Name="Name" name.TextStrokeTransparency=.55 name.TextStrokeColor3=color(ink)
  local dist=label(b,"",0,21,150,16,12,muted,mono,center)
  dist.Name="Distance" dist.TextStrokeTransparency=.7 dist.TextStrokeColor3=color(ink)
  t={gui=b,name=name,dist=dist}
  tags[p]=t
  return t
 end
 Players.PlayerRemoving:Connect(function(p)
  if tags[p] then tags[p].gui:Destroy() tags[p]=nil end
 end)
 function G.updateTags(on)
  if os.clock()<nextTags then return end
  nextTags=os.clock()+.2
  local mineRoot=root(me)
  local reach=get("Modifier")=="ThickFog" and 30 or 45
  local list={}
  for _,p in Players:GetPlayers() do
   if p==me then continue end
   local r=root(p)
   local st=p:GetAttribute("Status")
   local d=r and mineRoot and (r.Position-mineRoot.Position).Magnitude or math.huge
   local show=on and r~=nil and (st=="Playing" or st=="Down") and p:GetAttribute("Role")~="Keeper" and p:GetAttribute("Hiding")~=true and d<=reach
   if not show then
    if tags[p] then tags[p].gui.Enabled=false end
    continue
   end
   local t=tagFor(p)
   t.gui.Adornee=r
   t.gui.Enabled=true
   local fade=1-math.clamp((d-(reach-14))/14,0,1)
   local down=st=="Down"
   t.name.Text=p.DisplayName..(down and "  •  DOWN" or "")
   t.name.TextColor3=color(down and alert or paper)
   t.name.TextTransparency=1-fade*.88
   t.dist.Text=string.format("%d m",math.floor(d*.28+.5))
   t.dist.TextTransparency=1-fade*.75
   table.insert(list,p.Name)
  end
  table.sort(list)
  gui:SetAttribute("Tags",table.concat(list,","))
 end
end
local function cinematic(cam)
 local a=os.clock()*.056
 cam.CameraType=Enum.CameraType.Scriptable
 -- A slow drift above the bus stop, looking up the valley (marks, not fixed coordinates; old spot as a fallback).
 local marks=town:FindFirstChild("Marks")
 local stop=marks and (marks:FindFirstChild("BusStop") or marks:FindFirstChild("PlayerSpawn"))
 if stop and stop:IsA("BasePart") then
  local c=stop.Position
  -- Face the middle of the three relays (the town), else the mark's own facing.
  local sum,n=V(),0
  for _,r in relays:GetChildren() do if r:IsA("BasePart") then sum+=r.Position n+=1 end end
  local flat=(n>0 and (sum/n-c) or stop.CFrame.LookVector)*V(1,0,1)
  local look=flat.Magnitude>.1 and flat.Unit or V(0,0,-1)
  local side=V(-look.Z,0,look.X)
  cam.CFrame=CFrame.lookAt(c-look*30+side*math.sin(a)*36+V(0,16+math.sin(a)*4,0),c+look*90+V(0,6,0))
  return
 end
 cam.CFrame=CFrame.lookAt(V(-15+math.sin(a)*42,14+math.sin(a)*4,-60),V(-78,7,-142))
end
local specCF=nil
-- Free-flying ghost camera inside the town bounds. Watch only: it never touches the world.
local function fly(cam,dt)
 if not flyCF then
  flyCF=cam.CFrame
  local x,y=flyCF:ToOrientation()
  flyPitch,flyYaw=x,y
 end
 local mouseLook=Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) and not settings.Visible
 Input.MouseBehavior=mouseLook and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
 if mouseLook then
  local m=Input:GetMouseDelta()
  flyYaw-=math.rad(m.X*.25) flyPitch-=math.rad(m.Y*.25)
 end
 if flyLook.Magnitude>.15 then flyYaw-=flyLook.X*dt*2.2 flyPitch+=flyLook.Y*dt*1.6 end
 flyPitch=math.clamp(flyPitch,-1.45,1.45)
 local rot=CFrame.fromOrientation(flyPitch,flyYaw,0)
 local move=Vector3.zero
 local typing=Input:GetFocusedTextBox()~=nil
 if not typing and not settings.Visible then
  if Input:IsKeyDown(K.W) then move+=V(0,0,-1) end
  if Input:IsKeyDown(K.S) then move+=V(0,0,1) end
  if Input:IsKeyDown(K.A) then move+=V(-1,0,0) end
  if Input:IsKeyDown(K.D) then move+=V(1,0,0) end
 end
 if flyStick.Magnitude>.15 then move+=V(flyStick.X,0,-flyStick.Y) end
 local rise=(not typing and Input:IsKeyDown(K.E) and 1 or 0)-(not typing and Input:IsKeyDown(K.Q) and 1 or 0)+(math.abs(flyRise)>.1 and flyRise or 0)
 local speed=(Input:IsKeyDown(K.LeftShift) and 54 or 26)
 local step=(rot:VectorToWorldSpace(move.Magnitude>1 and move.Unit or move)+V(0,rise,0))*speed*dt
 local p=flyCF.Position+step
 p=V(math.clamp(p.X,lo.X-40,hi.X+40),math.clamp(p.Y,-1,190),math.clamp(p.Z,lo.Z-40,hi.Z+40))
 flyCF=CFrame.new(p)*rot
 cam.CameraType=Enum.CameraType.Scriptable
 cam.CFrame=flyCF
 return "Ghost camera   /   Watch only"
end
local function follow(cam,dt)
 local targets={}
 for _,p in Players:GetPlayers() do
  if p~=me and (p:GetAttribute("Status")=="Playing" or p:GetAttribute("Status")=="Down") and root(p) and p:GetAttribute("Role")~="Keeper" then table.insert(targets,p) end
 end
 if #targets==0 then specCF=nil cinematic(cam) return "Waiting for the next bus" end
 local target=targets[(specIndex-1)%#targets+1]
 local r=root(target)
 gui:SetAttribute("Watching",target.UserId) -- Afterlife.client aims its hints at them
 local eye=r.Position+V(0,2.4,0)
 local offset=r.CFrame.LookVector*-8+V(0,2,0)
 local filter=RaycastParams.new()
 filter.FilterType=Enum.RaycastFilterType.Include
 filter.FilterDescendantsInstances={town,workspace.Terrain}
 filter.IgnoreWater=true
 local hit=workspace:Raycast(eye,offset,filter)
 local want=CFrame.lookAt(hit and hit.Position-offset.Unit*.45 or eye+offset,eye+r.CFrame.LookVector*3)
 if not specCF or (specCF.Position-want.Position).Magnitude>60 then specCF=want end
 specCF=specCF:Lerp(want,1-math.exp(-dt*6))
 cam.CameraType=Enum.CameraType.Scriptable
 cam.CFrame=specCF
 return "Watching   /   "..target.DisplayName
end
-- Your final catch, seen from outside: the camera pulls out of your head over 1.3 s and watches your body being
-- dragged off (the server moves the root along TakenStart -> TakenStart + (TakenTo - TakenFrom)); the screen goes
-- black over the last second, then you wake up as a ghost. Down: the view drops to the ground (Humanoid.CameraOffset).
local takenView,victimVeil
do
 local from,settled=nil,nil
 local filter=RaycastParams.new()
 filter.FilterType=Enum.RaycastFilterType.Include
 filter.FilterDescendantsInstances={town,workspace.Terrain}
 filter.IgnoreWater=true
 function takenView(cam,dt,r)
  local el=now()-(tonumber(mine("TakenAt")) or now())
  local a,b,start=mine("TakenFrom"),mine("TakenTo"),mine("TakenStart")
  local D=(typeof(a)=="Vector3" and typeof(b)=="Vector3") and (b-a)*V(1,0,1) or V()
  local dir=D.Magnitude>.5 and D.Unit or (r.CFrame.LookVector*V(1,0,-1))
  if dir.Magnitude<.1 then dir=V(0,0,-1) end
  dir=dir.Unit
  local side=V(-dir.Z,0,dir.X)
  local origin=typeof(start)=="Vector3" and start or r.Position
  from=from or cam.CFrame
  -- Behind the spot you were taken from (opposite the pull), to one side and above; it drifts a little after you.
  local spot=origin-dir*7+side*4.5+V(0,5.5,0)+(r.Position-origin)*.3
  local look=r.Position-V(0,1.2,0)
  local hit=workspace:Raycast(look,spot-look,filter)
  if hit then spot=hit.Position+(look-spot).Unit*.6 end
  local want=CFrame.lookAt(spot,look)
  settled=settled and settled:Lerp(want,1-math.exp(-dt*5)) or want
  local f=math.clamp(el/1.3,0,1)
  f=f*f*(3-2*f)
  cam.CameraType=Enum.CameraType.Scriptable
  cam.CFrame=from:Lerp(settled,f)
  -- First person hid your own body; show it (Bodies.client fades it into the mist over the last second).
  local dur=(Config.Taken or {}).Duration or 4.2
  if el<dur-1.2 and r.Parent then
   for _,o in r.Parent:GetDescendants() do
    if o:IsA("BasePart") and o.LocalTransparencyModifier>0 then o.LocalTransparencyModifier=0 end
   end
  end
 end
 -- How visible the world is for the victim (1 = clear): black over the drag's last second, back in as a ghost.
 function victimVeil(status)
  local at=tonumber(mine("TakenAt"))
  if status~="Taken" then from,settled=nil,nil end
  if not at then return 1 end
  local dur=(Config.Taken or {}).Duration or 4.2
  local el=now()-at
  if status=="Taken" then return 1-math.clamp((el-(dur-1.1))/1,0,1) end
  if status=="Out" and el<dur+2 then return math.clamp((el-dur-.4)/1.2,0,1) end
  return 1
 end
end
local lastPhase,lastStatus,update="", "",0
local function inputKind()
 if gui:GetAttribute("ForceTouch") then return "touch" end
 local p=Input.PreferredInput
 return p==Enum.PreferredInput.Touch and "touch" or p==Enum.PreferredInput.Gamepad and "pad" or "keys"
end
-- How-to-win paper: a handwritten note that explains, step by step, how to win and how to stay alive. It never comes up
-- by itself: open it with N, D-pad down or the Note button; close with Got it. Survivors and the Night Caller player get
-- different pages.
paperNote.button=panel(bevel(new("TextButton",screen,{BackgroundColor3=color(ink),BackgroundTransparency=.15,Size=U(0,40,0,40),
 Text="📜",Font=bold,TextSize=20,TextColor3=color(paper),BorderSizePixel=0,AutoButtonColor=true,Visible=false})),"NoteButton")
paperNote.scale=scaler(paperNote.button)
-- Built inside its own function: Nightfall is near Luau's 200-locals limit at the top level.
;(function()
 local inkC,red,amber="2b2620","9b1d12","a3520c"
 local hand,marker,scrawl=Enum.Font.PatrickHand,Enum.Font.PermanentMarker,Enum.Font.IndieFlower
 local dim=new("Frame",fx,{Name="HowToWin",BackgroundColor3=color("000000"),BackgroundTransparency=.4,BorderSizePixel=0,
  Size=U(1,0,1,0),Visible=false,Active=true,ZIndex=60})
 local W0,H0=980,540
 local sheet=new("Frame",dim,{Name="Paper",AnchorPoint=Vector2.new(.5,.5),Position=U(.5,0,.5,0),Size=U(0,W0,0,H0),
  BackgroundColor3=color("f2e8cf"),BorderSizePixel=0,ZIndex=61})
 local sheetScale=scaler(sheet)
 new("UIGradient",sheet,{Rotation=70,Color=ColorSequence.new({ColorSequenceKeypoint.new(0,color("fbf4e2")),
  ColorSequenceKeypoint.new(.6,color("efe2c3")),ColorSequenceKeypoint.new(1,color("dccb9f"))})})
 new("UIStroke",sheet,{Color=color("b5a272"),Thickness=1.5})
 local function z(o,n) o.ZIndex=n or 62 return o end
 -- Ruled lines and a margin, like a page torn from a notebook; two strips of tape hold it up.
 for y=96,H0-30,26 do z(box(sheet,14,y,W0-28,1,"9fb5c9",.62)) end
 z(box(sheet,W0/2,92,2,H0-150,"c98d86",.45))
 for _,t in {{-34,-12,-14},{W0-92,-10,12}} do
  z(new("Frame",sheet,{BackgroundColor3=color("f7f1dc"),BackgroundTransparency=.25,BorderSizePixel=0,Size=U(0,126,0,30),
   Position=U(0,t[1],0,t[2]),Rotation=t[3]}),64)
 end
 local function text(parent,str,x,y,w,h,size,tint,font,align)
  local l=z(label(parent,str,x,y,w,h,size,tint,font,align))
  l.RichText=true l.TextWrapped=true l.TextYAlignment=Enum.TextYAlignment.Top
  return l
 end
 local title=text(sheet,"",24,14,W0-48,40,34,red,marker,center)
 local sub=text(sheet,"",40,56,W0-80,28,19,inkC,scrawl,center)
 local columns={}
 for i,x in {34,W0/2+24} do
  local col=z(new("ScrollingFrame",sheet,{Name="Column"..i,BackgroundTransparency=1,BorderSizePixel=0,Position=U(0,x,0,92),
   Size=U(0,W0/2-58,0,H0-150),CanvasSize=U(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,
   ScrollBarImageColor3=color("8c7a52"),ScrollingDirection=Enum.ScrollingDirection.Y}))
  new("UIListLayout",col,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
  columns[i]=col
 end
 local order=0
 local function clearColumns()
  for _,col in columns do for _,o in col:GetChildren() do if not o:IsA("UIListLayout") then o:Destroy() end end end
 end
 local function heading(col,str)
  order+=1
  local l=text(col,str,0,0,380,26,22,red,marker)
  l.LayoutOrder=order
 end
 local function row(col,mark,str)
  order+=1
  local f=z(new("Frame",col,{BackgroundTransparency=1,Size=U(1,-8,0,0),AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=order}))
  text(f,mark,0,0,26,22,mark=="•" and 20 or 19,mark=="•" and inkC or red,mark=="•" and hand or marker)
  local body=text(f,str,28,0,0,0,17,inkC,hand)
  body.Size=U(1,-28,0,0) body.AutomaticSize=Enum.AutomaticSize.Y
 end
 local foot=text(sheet,"",34,H0-44,560,26,17,inkC,scrawl)
 local gotIt=z(bevel(new("TextButton",sheet,{Name="GotIt",Text="GOT IT",Font=marker,TextSize=22,TextColor3=color(red),
  BackgroundColor3=color("f6eed8"),BorderSizePixel=0,Size=U(0,150,0,42),Position=U(0,W0-184,0,H0-56),Rotation=2,AutoButtonColor=true,Modal=true}),6),63)
 new("UIStroke",gotIt,{Color=color(red),Thickness=2.5,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
 local function hi(s) return '<font color="#'..amber..'">'..s..'</font>' end
 local function fill()
  clearColumns()
  order=0
  local kind=inputKind()
  local use=kind=="touch" and "tap and hold" or kind=="pad" and "hold X" or "hold E"
  local light=kind=="touch" and "the Light button" or kind=="pad" and "Y" or "F"
  local climaxText=string.format("%d seconds",Config.Climax or 90)
  local rescue=(Config.Rescue and Config.Rescue.Window) or 50
  if isKeeper() then
   title.Text="YOU ARE THE NIGHT CALLER"
   sub.Text="They want the lights back on and a seat on the last bus. Don't let them have either."
   heading(columns[1],"HOW YOU WIN")
   row(columns[1],"1","Take "..hi("every survivor").." before the last bus leaves with them.")
   row(columns[1],"2","Find them. You only see survivors "..hi("right next to you")..". Anyone who "..hi("runs").." glows through the walls, and so does anyone wading or loud near you. Every "..((Config.Sense or {}).Every or 10).." seconds you "..hi("sense").." everyone in the open.")
   row(columns[1],"3",hi("Strike").." ("..(kind=="touch" and "the Strike button" or kind=="pad" and "RT" or "click")..") when you're close. The first hit knocks them down. Hit them again, or leave them down too long, and the mist takes them.")
   row(columns[1],"4","They must fix the fuse boxes and switch on "..hi("three relays")..". When the third relay comes on, "..(get("CastleOn")==true and "the castle opens and whoever takes the "..hi("bus key").." starts the "..climaxText.." run. Catch them and they drop it." or "the bus leaves in "..climaxText..". Guard the relays and the bus stop."))
   heading(columns[2],"YOUR POWERS")
   row(columns[2],"•",hi("Blackout").." ("..(kind=="touch" and "button" or kind=="pad" and "LT" or "Q").."): the lamps near survivors die and you see where they are.")
   row(columns[2],"•",hi("Call").." ("..(kind=="touch" and "button" or kind=="pad" and "X" or "C").."): throw a voice into the fog to lure them to you.")
   row(columns[2],"•","Downed survivors crawl to their team, and a teammate can help them up. Come back for them.")
   row(columns[2],"•","They hide in closets and under beds. Check the houses near where they vanished.")
   row(columns[2],"•","The "..hi("map").." ("..(kind=="touch" and "Map button" or kind=="pad" and "B" or "M")..") shows the relays and the bus stop.")
  else
   title.Text="HOW TO SURVIVE THE NIGHT"
   sub.Text="The last bus is the only way out of Briar Glen. This is how you get on it."
   heading(columns[1],"HOW TO WIN")
   row(columns[1],"1","Search the houses for the "..hi("amber fuse boxes")..". Walk up, "..(kind=="touch" and "tap" or kind=="pad" and "press X" or "press E").." and win a "..hi("quick repair game").." (skill check, wires, lights or a steady hand). A failed one sparks loudly. The panel at the top right counts what each district still needs.")
   row(columns[1],"2","A door is "..hi("locked").."? Its key is in town: follow the gold marker and pick it up. A "..hi("lockpick")..", if you find one, opens ordinary locks too.")
   row(columns[1],"3","When every fuse box in a district is fixed, find that district's "..hi("relay").." outside and switch it on. Its streetlights come back on.")
   row(columns[1],"4","Do it in "..hi("all three districts")..": Market, Juniper and Willow.")
   if get("CastleOn")==true then
    row(columns[1],"5","The third relay opens the "..hi("castle")..". Climb to the top floor and take the "..hi("bus key")..". Then you have "..climaxText.." to unlock the bus and get on. Caught? You drop the key.")
   else
    row(columns[1],"5","When the third relay comes on, the "..hi("last bus").." comes. You have "..climaxText.." to reach the stop and get on. Everyone on the bus wins.")
   end
   heading(columns[2],"STAYING ALIVE")
   row(columns[2],"•","Lost? Follow the "..hi("gold marker")..". The card at the top always says what to do next. The map ("..(kind=="touch" and "Map button" or kind=="pad" and "B" or "M")..") shows it too.")
   if get("Mode")=="Hunter" then
    row(columns[2],"•","He can't see you from far off unless you "..hi("run")..". Every "..((Config.Sense or {}).Every or 10).." seconds he "..hi("senses").." everyone in the open. Hiding keeps you off it.")
   else
    row(columns[2],"•","Noise brings him. He appears and "..hi("stares")..". Freeze, kill your light or break his sight and he may leave. Run, and he attacks.")
   end
   row(columns[2],"•","He's close? "..hi("Hide").." in a closet or under a bed ("..use.."), or "..hi("bolt").." a castle room. Chased? Jump by a low fence or broken window to "..hi("vault")..". Sprinting? Hold "..(kind=="touch" and "the "..hi("Look back").." button." or (kind=="pad" and "R3" or "C").." to "..hi("look back").."."))
   row(columns[2],"•","Caught once, you "..hi("fall and crawl")..". A teammate must "..use.." on you within "..rescue.." seconds to get you up. Caught twice, he takes you.")
   row(columns[2],"•","Voices calling from the fog are "..hi("him")..". Don't follow them.")
   row(columns[2],"•","Your "..hi("flashlight").." ("..light..") drains. Pick up batteries. A "..hi("walkie-talkie").." lets your team hear you anywhere. Your inventory shows what you carry.")
   if get("Mode")~="Hunter" then
    row(columns[2],"•","Within "..math.ceil((Config.Unleash or 540)/60).." minutes he hunts you freely. Each "..hi("relay").." brings that forward.")
   end
  end
  foot.Text=kind=="touch" and "Tap 📜 to read this again." or kind=="pad" and "Press D-pad down to read this again." or "Press N to read this again."
  local vp=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280,720)
  sheetScale.Scale=math.clamp(math.min(vp.X*.95/W0,vp.Y*.9/H0),.4,1.3)
 end
 local open=false
 local function setOpen(on)
  on=on==true and get("Phase")=="Night"
  if on then fill() end
  open=on
  dim.Visible=on
  gui:SetAttribute("PaperOpen",on)
  gui:SetAttribute("PaperText",on and (title.Text.." | "..sub.Text) or "")
  -- For tests: how far the longest column runs past the page (<= 0 means everything fits without scrolling).
  if on then
   task.delay(.5,function()
    local over=-math.huge
    for _,col in columns do over=math.max(over,col.AbsoluteCanvasSize.Y-col.AbsoluteWindowSize.Y) end
    gui:SetAttribute("PaperOverflow",math.floor(over/math.max(sheetScale.Scale,.01)))
   end)
  end
  if inputKind()=="pad" then
   if on then GuiService.SelectedObject=gotIt
   elseif GuiService.SelectedObject==gotIt then GuiService.SelectedObject=nil end
  end
  if on then
   local target=sheetScale.Scale
   sheetScale.Scale=target*.9
   game:GetService("TweenService"):Create(sheetScale,TweenInfo.new(.3,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Scale=target}):Play()
  end
 end
 gotIt.Activated:Connect(function() setOpen(false) end)
 paperNote.button.Activated:Connect(function() setOpen(not open) end)
 paperNote.open=setOpen
 paperNote.isOpen=function() return open end
 new("BindableEvent",gui,{Name="Paper"}).Event:Connect(function(on) setOpen(on) end)
end)()
local shown={}
-- The Roblox chat window sits top-left on desktop (collapsed by default on touch); centered cards avoid it.
local TextChat=game:GetService("TextChatService")
local function chatZone(w,h,touch)
 local cfg=TextChat:FindFirstChildOfClass("ChatWindowConfiguration")
 if touch or (cfg and not cfg.Enabled) then return 0,0 end
 local cw,ch=420,270
 if cfg and cfg.AbsoluteSize.X>0 and gui:GetAttribute("TestViewport")==nil then
  cw=math.max(cw,cfg.AbsolutePosition.X+cfg.AbsoluteSize.X+12) ch=math.max(ch,cfg.AbsolutePosition.Y+cfg.AbsoluteSize.Y+12)
 end
 return math.min(cw,w*.5),math.min(ch,h*.6)
end
-- Center a w0 x h0 card at up to cap scale; if that would cover the chat zone, fit it beside or below the chat.
local function place(o,sc,w0,h0,cap,w,h,cw,ch)
 local s=math.min((w-30)/w0,(h-30)/h0,cap)
 local x,y=w/2-w0*s/2,h/2-h0*s/2
 if x<cw and y<ch then
  local sa=math.min((w-cw-24)/w0,(h-24)/h0,cap)
  local sb=math.min((w-24)/w0,(h-ch-24)/h0,cap)
  if sa>=sb then s,x,y=sa,cw+(w-cw)/2-w0*sa/2,h/2-h0*sa/2
  else s,x,y=sb,w/2-w0*sb/2,ch+(h-ch)/2-h0*sb/2 end
 end
 sc.Scale=s
 o.Position=U(0,x,0,y)
end
-- Positions every HUD frame for a w×h gui area (inside the top-bar inset). Exposed for the layout test.
local function layout(w,h)
 local touch=inputKind()=="touch"
 local s=math.clamp(math.min(w/790,h/480),.62,1.14)
 local compact=h<500
 hs.Scale=s ss.Scale=s ps.Scale=s gs2.Scale=s
 hud.Position=U(0,w-16-248*s,0,12)
 status.Position=U(0,w-16-144*s,0,12+132*s)
 if compact then
  pack.Position=U(0,w-16-248*s-8-144*s,0,12)
  gear.Position=U(0,w-16-144*s-8-40*s,0,12+132*s)
 else
  pack.Position=U(0,w-16-144*s,0,12+(132+48)*s)
  gear.Position=U(0,w-16-144*s-8-40*s,0,12+132*s)
 end
 -- The note (how-to-win paper) button sits under the settings gear.
 paperNote.scale.Scale=s
 -- Compact (phone landscape): beside the gear instead, clear of the touch buttons.
 paperNote.button.Position=if compact then U(0,w-16-144*s-8-40*s-8*s-40*s,0,12+132*s) else U(0,w-16-144*s-8-40*s,0,12+(132+48)*s)
 if get("Phase")~="Night" then gear.Position=U(0,w-16-40*s,0,12) end
 local cw,ch=chatZone(w,h,touch)
 -- Objective card: top band between the chat window and the district panel when it fits at a readable size,
 -- else bottom centre (where the toast and captions stack above it).
 local cardH=goal.Size.Y.Offset
 local left=(cw>0 and cw+12 or 16)
 local right=w-16-248*s-12-(compact and 152*s or 0) -- compact: the pack sits left of the district panel
 local gTop=math.min(s*1.05,(right-left)/card.w,(h*.2)/cardH)
 card.top=gTop>=.72
 -- Bottom: centred, but kept left of the action buttons (bottom right).
 local edge=w-16-(((compact and #shown>4) and 312 or 206)*s)-12
 local g=card.top and gTop or math.min(s,(edge-16)/card.w)
 gs.Scale=g
 if card.top then goal.Position=U(0,left+(right-left)/2-card.w*g/2,0,12)
 else goal.Position=U(0,math.max(16,math.min(w/2-card.w*g/2,edge-card.w*g)),0,h-20-cardH*g) end
 local bottomUsed=card.top and 0 or cardH*g+8
 local n=math.min(s,(w-24)/460)
 ns.Scale=n
 note.Position=U(0,w/2-230*n,0,h-20-bottomUsed-36*n)
 stamina.Position=U(0,w/2-92,0,h-11)
 place(map,ms,510,520,1.32,w,h,cw,ch)
 place(title,ts,528,title.Size.Y.Offset,1.22,w,h,cw,ch)
 place(settings,sps,300,326,s*1.1,w,h,cw,ch)
 cs.Scale=n
 captions.Position=U(0,w/2-230*n,0,h-20-bottomUsed-36*n-6-72*n)
 gui:SetAttribute("ChatZone",Vector2.new(cw,ch))
 -- Buttons: 2 columns, bottom-up; keep clear of the touch jump button and the goal panel.
 -- 2 columns; on short screens 5+ buttons (the Night Caller's) go in 3 columns so they stay below the status panels.
 local count=#shown
 local cols=(compact and count>4) and 3 or 2
 local rows=math.ceil(count/cols)
 local bw=s
 bs.Scale=bw
 for i,b in shown do
  local col=(i-1)%cols
  local row=math.floor((i-1)/cols)
  local inRow=math.min(cols,count-row*cols)
  b.Position=U(0,(cols-inRow+col)*106,0,(rows-1-row)*54)
 end
 local frameW=cols*106-6
 local width,height=frameW*bw,math.max(rows*54-8,0)*bw
 buttons.Size=U(0,frameW,0,math.max(rows*54-8,0))
 local bottom=if touch then (math.min(w,h+58)<=500 and 100 or 222) else 24
 buttons.Position=U(0,w-16-width,0,h-bottom-height)
 -- The inventory under the status panel shrinks if it would reach the action buttons (tablets in landscape).
 if not compact and #shown>0 then
  local room=(h-bottom-height)-8-(12+180*s)
  ps.Scale=math.clamp(room/116,.55,s)
 end
end
gui:SetAttribute("Layout",true)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false) end)
-- Low quality: no flashlight shadows, shorter beam, far decorative lights off, thinner particles.
local lamps,emitters,writing={}, {},false
local function track(o)
 if o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("SurfaceLight") then
  if o==spot then return end
  local e={light=o,want=o.Enabled,culled=false}
  lamps[o]=e
  o:GetPropertyChangedSignal("Enabled"):Connect(function()
   if writing then return end
   e.want=o.Enabled
   if e.culled and o.Enabled then writing=true o.Enabled=false writing=false end
  end)
 elseif o:IsA("ParticleEmitter") then
  emitters[o]=o.Rate
 end
end
for _,o in town:GetDescendants() do track(o) end
town.DescendantAdded:Connect(track)
town.DescendantRemoving:Connect(function(o) lamps[o]=nil emitters[o]=nil end)
local cullClock=0
local function cull(cam)
 local eye=cam.CFrame.Position
 writing=true
 for o,e in lamps do
  local p=o.Parent
  local far=low and p and p:IsA("BasePart") and (p.Position-eye).Magnitude>80
  if far and not e.culled then e.culled=true o.Enabled=false
  elseif not far and e.culled then e.culled=false o.Enabled=e.want end
 end
 writing=false
 for o,rate in emitters do
  if o.Parent then o.Rate=low and rate*.35 or rate end
 end
end
gui:GetAttributeChangedSignal("TestViewport"):Connect(function() update=1 end)
-- Wading: characters walk on the riverbed (no swimming; the river is kept shallow), and moving through water splashes
-- for everyone nearby: players from their server-set Wading attribute, the Night Caller from his token's.
local function noSwim(c)
 local h=c:WaitForChild("Humanoid",10)
 if h and h:IsA("Humanoid") then h:SetStateEnabled(Enum.HumanoidStateType.Swimming,false) end
end
if me.Character then task.spawn(noSwim,me.Character) end
me.CharacterAdded:Connect(noSwim)
local splashAt={}
Run.Heartbeat:Connect(function()
 if type(Score.splash)~="function" or get("Phase")~="Night" then return end
 local cam=workspace.CurrentCamera
 if not cam then return end
 local t=os.clock()
 local eye=cam.CFrame.Position
 local function splash(key,pos,speed)
  if speed<3 or (pos-eye).Magnitude>90 or t<(splashAt[key] or 0) then return end
  splashAt[key]=t+math.clamp(5/speed,.3,.7)
  gui:SetAttribute("LastSplash",now())
  pcall(Score.splash,pos)
 end
 for _,p in Players:GetPlayers() do
  local r=root(p)
  if r and p:GetAttribute("Wading")==true and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper" then
   splash(p,r.Position-V(0,2.6,0),(r.AssemblyLinearVelocity*V(1,0,1)).Magnitude)
  end
 end
 local tok=presence()
 if tok and tok:GetAttribute("Wading")==true and tok:GetAttribute("Walk")==true and tok:GetAttribute("Mode")~="Quiet" then
  splash(tok,tok.Position-V(0,2.6,0),10)
 end
end)
Players.PlayerRemoving:Connect(function(p) splashAt[p]=nil end)
Run:BindToRenderStep("BriarGlen",Enum.RenderPriority.Camera.Value+1,function(dt)
 local cam=workspace.CurrentCamera
 if not cam then return end
 local phase,status=get("Phase"),mine("Status")
 local live=phase=="Night"
 local playing=live and status=="Playing"
 local down=live and status=="Down"
 local taken=live and status=="Taken"
 local spectate=watching()
 local keeper=playing and isKeeper()
 local r=root(me)
 local inIntro=phase=="Intro"
 token=presence() or blank
 if hiding and not (live and (playing or down)) then stopHiding() end
 if phase~=lastPhase or status~=lastStatus then
  local nightStart=phase=="Night" and lastPhase~="Night"
  lastPhase,lastStatus=phase,status
  map.Visible=false
  sprint(false)
  if not spectate and freeCam then freeCam=false flyCF=nil G.bus.free=false Input.MouseBehavior=Enum.MouseBehavior.Default end
  if playing then
   if r and nightStart then cam.CFrame=CFrame.lookAt(r.Position,r.Position+V(0,0,-1)) end
   local goalText=isKeeper() and "You are the Night Caller. Take them before the last bus."
    or G.firstFuse(r) and "Power's out. The nearest fuse box is right ahead: get it running!" or "Find amber fuse boxes indoors. Switch on each relay."
   local twist=modifierText[get("Modifier") or ""]
   local hard=get("Difficulty")=="Nightmare" and "NIGHTMARE  •  " or ""
   if nightStart and (twist or hard~="") then
    toast(hard..(twist or "No mercy tonight"),6)
    task.delay(6,function() if get("Phase")=="Night" then toast(goalText,5) end end)
   else
    toast(goalText,6)
   end
   setLight(not isKeeper())
  elseif lightSent then setLight(false) flash=true end
  -- The how-to-win paper closes if you go down or are taken.
  if paperNote.isOpen and not playing and paperNote.isOpen() then paperNote.open(false) end
  if down and tip then tip("down","You're down. Crawl toward your team: they can help you up.") end
 end
 -- Keepers can't use prompts and hidden players leave with the Exit control, so hide prompts locally for both.
 -- A shot of the bus takes the screen before anything else does.
 local shot=G.bus.step(cam,dt)
 local away=mine("SecurityFeed") or mine("Venting") or mine("ConcourseOpen")
 game:GetService("ProximityPromptService").Enabled=not (hiding or keeper or shot or mine("FuseOpen") or away)
 if shot then
  specCF=nil
  G.depotRoot=nil
 elseif hiding then
  local view=hiding:FindFirstChild("View")
  local base=view and view:IsA("Attachment") and view.WorldCFrame or hiding.CFrame
  if not Input.TouchEnabled or Input.MouseEnabled then
   Input.MouseBehavior=Enum.MouseBehavior.LockCenter
   local m=Input:GetMouseDelta()
   hideYaw-=m.X*.18 hidePitch-=m.Y*.18
  end
  if stick.Magnitude>.15 then hideYaw-=stick.X*dt*90 hidePitch+=stick.Y*dt*60 end
  hideYaw=math.clamp(hideYaw,-35,35) hidePitch=math.clamp(hidePitch,-20,20)
  cam.CameraType=Enum.CameraType.Scriptable
  cam.CFrame=base*CFrame.Angles(0,math.rad(hideYaw),0)*CFrame.Angles(math.rad(hidePitch),0,0)
 elseif taken and r then
  takenView(cam,dt,r)
 elseif ((playing or down) and away) or (spectate and mine("SecurityFeed")) then
  -- Survival owns the view during vent travel and CCTV.
  specCF=nil
 elseif (playing or down) and r then
  if cam.CameraType~=Enum.CameraType.Custom or cam.CameraSubject~=r.Parent:FindFirstChildOfClass("Humanoid") then
   cam.CameraSubject=r.Parent:FindFirstChildOfClass("Humanoid")
   cam.CameraType=Enum.CameraType.Custom
  end
 elseif phase=="Lobby" and r and r.Parent:FindFirstChildOfClass("Humanoid") then
  -- Waiting room: walk around in first person instead of the cinematic flyover.
  local h=r.Parent:FindFirstChildOfClass("Humanoid")
  if cam.CameraType~=Enum.CameraType.Custom or cam.CameraSubject~=h then
   cam.CameraSubject=h
   cam.CameraType=Enum.CameraType.Custom
  end
  if G.depotRoot~=r then
   G.depotRoot=r
   cam.CFrame=CFrame.lookAt(r.Position,r.Position+V(0,-.35,-1))
  end
 elseif spectate then
  if freeCam then
   goalTitle.Text=fly(cam,dt)
   goalNote.Text=inputKind()=="pad" and "STICKS  •  LT / RT  UP-DOWN  •  Y  FOLLOW" or inputKind()=="touch" and "DRAG LEFT TO MOVE  •  RIGHT TO LOOK"
    or "WASD  •  Q / E  •  RIGHT MOUSE LOOK  •  F  FOLLOW"
  else
   local seat,line=nil,nil
   if status=="Escaped" then seat,line=G.bus.ride(cam,dt,specIndex) end
   goalTitle.Text=seat or follow(cam,dt)
   goalNote.Text=(line or status=="Escaped" and "ON THE BUS" or "SPECTATING").."   •   "..(inputKind()=="pad" and "LB / RB" or inputKind()=="touch" and "PREV / NEXT" or "Q / E").."  SWITCH"
   if status=="Waiting" then
    goalTitle.Text="Night in progress"
    goalNote.Text="ENTERING THE DEPOT…"
   end
  end
 elseif inIntro then
  -- The opening shot (Intro.client) owns the camera and controls until the night starts.
  specCF=nil
 else specCF=nil cinematic(cam) end
 if jolt>0 then
  jolt=math.max(0,jolt-dt)
  local a=jolt*1.6
  cam.CFrame=cam.CFrame*C((math.random()-.5)*a*.6,(math.random()-.5)*a*.6,0)*CFrame.Angles(0,0,(math.random()-.5)*a*.12)
 end
 -- Capture: black over 0.6 s, held to 1.6 s (the whisper), then you come to on the ground over 1.2 s.
 local since=os.clock()-fadeAt
 local veil=if since<.6 then 1-since/.6 elseif since<1.6 then 0 else math.min(1,(since-1.6)/1.2)
 fade.BackgroundTransparency=math.min(veil,victimVeil(status))
 -- The guide marker and edge arrow (every frame so they track smoothly).
 updateMarker(cam,((playing and not keeper and not hiding) or (down and get("Roster")~=1)) and not map.Visible and not settings.Visible and r~=nil)
 G.updateTags(live and (playing or down) and not keeper and not taken)
 -- Down: your eyes drop to the ground while you crawl (first person stays; the body is posed prone by Bodies.client).
 local myHum=r and r.Parent and r.Parent:FindFirstChildOfClass("Humanoid")
 if myHum then
  local low=if down then V(0,-2.4,0) else V()
  if (myHum.CameraOffset-low).Magnitude>.01 then myHum.CameraOffset=myHum.CameraOffset:Lerp(low,1-math.exp(-dt*(down and 5 or 4))) end
 end
 -- The Night Caller player sees his own body in third person (his character stays cloaked on the server).
 -- During the opening shot Stagecraft may be posing the same body itself.
 if not mine("OpeningCaller") then drawKeeper(token,dt) end
 local mode=token:GetAttribute("Mode")
 local distance=if live and not keeper and mode and mode~="Quiet" then (cam.CFrame.Position-token.Position).Magnitude else 1e5
 Score.setWeather(get("Weather"))
 Score.update(dt,distance,mode=="Hunt" and not keeper,get("Scared"),token,live)
 flashlight.CFrame=cam.CFrame*C(0,-.15,-.36)
 -- Beam colour: an owned flashlight skin's beam, else the saved TorchColors tint.
 local skinHex=mine("SkinBeam")
 local torchHex=typeof(skinHex)=="string" and skinHex~="" and skinHex or mine("Torch")
 local okHex,tint=pcall(Color3.fromHex,typeof(torchHex)=="string" and torchHex or "ffeac4")
 spot.Color=okHex and tint or color("ffeac4")
 local b=battery()
 local sinceBlackout=os.clock()-blackoutAt
 local gentle=reduced()
 local lit=flash and not away and (playing or down) and not keeper and not hiding and (b==nil or b>0) and mine("LightOn")~=false
  and since>=1.6 and (gentle or sinceBlackout>=1.4)
 spot.Enabled=lit
 local full=tonumber(mine("SkinBrightness")) or 0
 if full<=0 then full=2.4 end
 local flicker=(distance<40) or (b~=nil and b<.15) or sinceBlackout<4
 if gentle then
  -- Reduce flicker: a slow, shallow sine (0.3 Hz) instead of strobing; a Blackout fades the beam out and back.
  local dip=sinceBlackout<1.6 and math.sin(math.pi*math.clamp(sinceBlackout/1.6,0,1))*.9 or 0
  spot.Brightness=full*(flicker and .8+.08*math.sin(os.clock()*math.pi*.6) or 1)*(1-dip)
 else
  spot.Brightness=flicker and (math.random()<.12 and .2 or full*(.6+math.random()*.4)) or full
 end
 spot.Shadows=not low
 spot.Range=low and 40 or 57
 -- Dread vignette: closes in under 45 studs while he is out (not for a far glimpse), throbbing faster as he nears.
 local near=if mode~="Glimpse" and (playing or hiding) then math.clamp((45-distance)/35,0,1) else 0
 dreadLevel+=(near-dreadLevel)*(1-math.exp(-dt*(near>dreadLevel and 4 or 1.5)))
 dreadBeat+=dt*(1.1+dreadLevel*1.5)*math.pi*2
 local throb=if gentle then dreadLevel*.82 else dreadLevel*(.78+.22*math.max(0,math.sin(dreadBeat))^6)
 for _,edge in dreadEdges do edge.BackgroundTransparency=1-throb*.92 end
 dread.Visible=throb>.01
 -- Breath fog: slower when calm, quick ragged puffs when running or when he is close.
 if playing and not hiding and not keeper and not low and os.clock()>=nextBreath then
  nextBreath=os.clock()+(running and 1.3 or dreadLevel>.3 and 1.6 or 3.6)*(.8+math.random()*.4)
  breath:Emit(running and 3 or 2)
 end
 if pulseGoal>0 then
  pulse=math.min(pulseGoal,pulse+dt*.9)
  if pulse>=pulseGoal-.001 then pulseGoal=0 end
 else
  pulse=math.max(0,pulse-dt*.38)
 end
 shade.Brightness=-pulse
 shade.Saturation=down and -.8 or -pulse
 local filming=inIntro and mine("IntroDone")==false
 if not down and not hiding and not filming and not G.bus.lens then cam.FieldOfView+=((running and 76 or 71)-cam.FieldOfView)*(1-math.exp(-dt*5)) end
 update+=dt
 if update<.1 then return end
 update=0
 cullClock+=1
 if cullClock%5==0 then cull(cam) end
 updateReveals()
 local test=gui:GetAttribute("TestViewport")
 local area=typeof(test)=="Vector2" and test or screen.AbsoluteSize
 screen.Size=typeof(test)=="Vector2" and U(0,test.X,0,test.Y) or U(1,0,1,0)
 local remaining=clock((get("Ends") or now())-now())
 local energy=mine("Energy") or 100
 if energy<=1 then sprint(false) end
 local lobbyGui=me.PlayerGui:FindFirstChild("LastBusLobby")
 title.Visible=not live and not inIntro and shot~="film" and not mine("FuseOpen") and not (phase=="Lobby" and lobbyGui and lobbyGui.Enabled)
 if phase~="Results" then res.frame.Visible=false end
 do
  local tall=res.frame.Visible
  title.Size=U(0,528,0,tall and 446 or 268)
  foot.Position=U(0,28,0,tall and 397 or 219)
 end
 local clear=not away and not map.Visible and not settings.Visible and not inIntro and shot~="film"
 for i=#captionLines,1,-1 do
  local l=captionLines[i]
  if os.clock()>=l.expires or mine("Captions")~=true then l.label:Destroy() table.remove(captionLines,i) end
 end
 captions.Visible=not inIntro
 -- Being taken: a clean cutaway, no HUD.
 if taken then clear=false end
 hud.Visible=live and clear
 tally.Parent.Visible=live and clear
 pack.Visible=(playing or down) and clear and not keeper
 gear.Visible=not away and not map.Visible and not inIntro and shot~="film" and not (lobbyGui and lobbyGui.Enabled and lobbyGui:GetAttribute("CardOpen"))
 paperNote.button.Visible=playing and clear and not hiding
 goal.Visible=live and clear
 note.Visible=live and clear and os.clock()<newsEnd
 reticle.Visible=playing and clear and not hiding and not keeper
 stamina.Visible=playing and clear and not hiding
 bar.Size=U(energy/100,0,1,0)
 bar.BackgroundColor3=color(energy<28 and alert or teal)
 local kind=inputKind()
 local touch,pad=kind=="touch",kind=="pad"
 local function hint(k,p,t) return touch and "" or pad and p.."  " or k.."  " end
 table.clear(shown)
 local function show(b,text,on)
  b.Text=text
  b.TextColor3=color(on and gold or paper)
  table.insert(shown,b)
 end
 if clear then
  if hiding then show(allButtons.Leave,hint("E","B").."Leave",false)
  elseif keeper then
   local wait=math.max(0,(mine("BlackoutAt") or 0)-now())
   show(allButtons.Map,hint("M","B")..(map.Visible and "Close" or "Map"))
   show(allButtons.Run,hint("Shift","L3")..(running and "Run •" or "Run"),running)
   show(allButtons.Strike,hint("Click","RT").."Strike",true)
   show(allButtons.Blackout,hint("Q","LT")..(wait>0 and string.format("Dark %d",math.ceil(wait)) or "Blackout"),wait<=0)
   local callWait=math.max(0,(mine("CallAt") or 0)-now())
   show(allButtons.Call,hint("C","X")..(callWait>0 and string.format("Call %d",math.ceil(callWait)) or "Call"),callWait<=0)
  elseif playing then
   show(allButtons.Map,hint("M","B")..(map.Visible and "Close" or "Map"))
   show(allButtons.Light,hint("F","Y").."Light",flash)
   show(allButtons.Ping,hint("G","↑").."Ping")
   show(allButtons.Run,hint("Shift","L3")..(running and "Run •" or "Run"),running)
  elseif spectate then
   if not freeCam then
    show(allButtons.Prev,hint("Q","LB").."Prev")
    show(allButtons.Next,hint("E","RB").."Next")
   end
   show(allButtons.Fly,hint("F","Y")..(freeCam and "Follow" or "Fly"),freeCam)
   if status=="Escaped" and G.bus.riding() then
    local seated=G.bus.seated and not freeCam
    show(allButtons.Seat,hint("V","X")..(seated and "Follow" or "Seat"),seated)
   end
  end
 end
 for _,btn in allButtons do btn.Visible=table.find(shown,btn)~=nil end
 buttons.Visible=#shown>0
 allButtons.Light.TextColor3=color(flash and gold or muted)
 allButtons.Run.TextColor3=color(running and teal or paper)
 layout(area.X,area.Y)
 -- Inventory contents.
 charge.Size=U(b or 1,0,1,0)
 charge.BackgroundColor3=color((b or 1)<.15 and alert or gold)
 inv.pct.Text=math.floor((b or 1)*100+.5).."%"..(flash and " ON" or "")
 inv.pct.TextColor3=color((b or 1)<.15 and alert or gold)
 local loud=math.clamp(tonumber(mine("Noise")) or 0,0,1)
 noise.Size=U(loud,0,1,0)
 noise.BackgroundColor3=color(loud>.6 and alert or teal)
 local keys=mine("Keys")
 local keyList=(typeof(keys)=="string" and keys~="") and keys:split(",") or {}
 if mine("BusKey")==true then table.insert(keyList,1,"BUS") end
 held.Text=#keyList>0 and table.concat(keyList,", ")..(#keyList==1 and " key" or " keys") or "No keys"
 held.TextColor3=color(#keyList==0 and muted or gold)
 local hasWalkie=mine("Walkie")==true
 radio.Text=hasWalkie and "Walkie-talkie" or "No walkie"
 radio.TextColor3=color(hasWalkie and teal or muted)
 inv.radioIcon.TextTransparency=hasWalkie and 0 or .6
 -- Flash the inventory when something is added (keys, walkie, a battery pickup; not the refill at night start).
 if playing then
  local gained=(inv.seen.keys>=0 and #keyList>inv.seen.keys) or (hasWalkie and not inv.seen.walkie)
  local cur=tonumber(mine("Battery"))
  if inv.seen.battery and cur and cur-inv.seen.battery>=10 then
   gained=true
   toast(string.format("Battery added  •  Flashlight %d%%",math.floor(cur+.5)),3)
  end
  if gained then
   inv.flash.Transparency=0
   game:GetService("TweenService"):Create(inv.flash,TweenInfo.new(1.6),{Transparency=1}):Play()
  end
  inv.seen.keys,inv.seen.walkie,inv.seen.battery=#keyList,hasWalkie,cur
 else
  inv.seen.keys,inv.seen.walkie,inv.seen.battery=-1,false,nil
 end
 timer.Text=remaining
 if live then
  for i,n in names do
   local relay=relays:FindFirstChild(n)
   local modeRelay=relay and relay:GetAttribute("Mode")
   district[i].Text=if modeRelay=="Done" then "ON" elseif modeRelay=="Ready" then "RELAY" else (get(n) or 0).." / "..(get("Need") or 0)
   district[i].TextColor3=color(modeRelay=="Done" and teal or gold)
  end
  tally.Text=string.format("%02d UP  %02d SAFE",get("Alive") or 0,get("Escaped") or 0)
  if spectate then card.step(nil) end
  if down and r then
   local prompt=r:FindFirstChild("Rescue")
   if prompt then prompt.Enabled=false end
   card.step("!")
   goalTitle.Text=get("Roster")==1 and "Catching your breath" or "You're down  •  Crawl to your team"
   goalNote.Text=(get("Roster")==1 and "BACK ON YOUR FEET IN " or "A TEAMMATE CAN HELP YOU UP   /   ")..clock((mine("Deadline") or now())-now())
   -- The marker points at the nearest teammate still standing, so "crawl to your team" has a direction.
   local best,bd=nil,math.huge
   for _,p in Players:GetPlayers() do
    local pr=p~=me and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper" and root(p)
    if pr and (pr.Position-r.Position).Magnitude<bd then best,bd=p,(pr.Position-r.Position).Magnitude end
   end
   G.current=best and get("Roster")~=1 and {part=root(best),label=best.DisplayName,step="!"} or nil
  elseif hiding then
   card.step(nil)
   goalTitle.Text="Hiding   /   Hold still"
   goalNote.Text=distance<45 and "HE IS CLOSE" or "LISTEN FOR HIS STEPS"
  elseif keeper then
   card.step(nil)
   goalTitle.Text="The Night Caller   /   Hunt them"
   local wait=math.max(0,(mine("BlackoutAt") or 0)-now())
   goalNote.Text=wait>0 and "BLACKOUT IN "..math.ceil(wait).."s" or "BLACKOUT READY   •   KILLS THEIR LIGHTS"
  elseif playing and r then
   if map.Visible then updateMap(r.Position,known)
   elseif mine("FieldRoom")=="Underground" then
    G.current=nil
    card.step(nil)
    goalTitle.Text="Lower Line   /   "..math.max(0,math.ceil((mine("FieldLeave") or now())-now())).."s of air"
    goalNote.Text="FIND TAPES   •   OPEN THE MAP FOR EXITS"
   else guide(cam,r) end
  end
  -- First-night tips: short, one at a time, under the objective.
  if playing and not keeper and r then
   tip("marker","Follow the gold marker: it always shows your next job.")
   local g=G.current
   if g and g.step=="1" and g.label=="Fuse box" and g.part and (g.part.Position-r.Position).Magnitude<16 then tip("fuse",pressWord().." at the amber fuse box, then win the quick repair game. A spark is loud!") end
   if g and (g.label=="Bus key" or g.label=="Castle gate") then tip("castle","He patrols the castle. Bolt a room's door from inside to hide.") end
   if g and g.step=="2" then tip("relay","A district's boxes are fixed: switch on its relay to light it up.") end
   if g and g.step=="!" then tip("rescue",holdWord().." on a downed teammate to help them up.") end
   if g and g.step=="3" then tip("bus","Every district is lit. Get to the bus stop and board!") end
   if running then tip("noise","Running is loud and he comes to noise. Walk when he is near.") end
   if (b or 1)<.3 then tip("battery","Your light is fading. Batteries glow on shelves and tables.") end
   if dreadLevel>.35 then tip("hide","He's close. Hide in a wardrobe or shed, or break his line of sight.") end
  end
  if os.clock()>=G.tipUntil then
   G.tip=table.remove(G.queue,1)
   G.tipUntil=G.tip and os.clock()+7 or 0
  end
 else
  if phase=="Results" then
   local m=get("Mode")
   heading.Text=if m=="Hunter" and role()=="Keeper" then ((get("Escaped") or 0)==0 and "NONE GOT AWAY" or "THEY GOT AWAY") elseif status=="Escaped" then (get("Escaped") or 0)>1 and (get("Escaped") or 0)>=(get("Roster") or 0)-(m=="Hunter" and 1 or 0) and "ALL ABOARD" or "YOU MADE IT"
    elseif (get("ClimaxEnd") or 0)>0 then "THE BUS LEFT" else "LAST CALL"
   local you=if m=="Hunter" and role()=="Keeper" then "" elseif status=="Escaped" then "  You made the bus."
    elseif mine("TakenAt") then "  The mist took you." else "  You missed the bus."
   intro.Text=string.format("%d of %d boarded Route 07.  %d of 3 districts got their lights back.",get("Escaped") or 0,get("Roster") or 0,get("Power") or 0)..you
   local raw=mine("NightSummary")
   if raw~=res.raw then
    res.raw=raw
    local ok,d=pcall(function() return game:GetService("HttpService"):JSONDecode(raw) end)
    res.data=ok and type(d)=="table" and d or nil
   end
   local d=res.data
   res.frame.Visible=d~=nil
   if d then
    local keeperNight=d.role=="Keeper"
    for k,l in res.stats do l.Text=tostring(d[k] or 0) l.Parent.Visible=not keeperNight end
    local survived=string.format("%d:%02d",(d.survived or 0)//60,(d.survived or 0)%60)
    res.line.Text=keeperNight and string.format("You took %d tonight.",d.takes or 0)
     or string.format("%s   •   Caught %d %s   •   Out there %s",d.outcome=="Escaped" and "Escaped" or d.outcome=="Taken" and "Taken by the mist" or "Missed the bus",
      d.caught or 0,d.caught==1 and "time" or "times",survived)
    local power=get("Power") or 0
    for i,pip in res.pips do pip.BackgroundColor3=color(i<=power and gold or "26363d") end
    res.team.Text=string.format("%d / %d ON THE BUS",get("Escaped") or 0,get("Roster") or 0)
    res.tip.Text="NEXT TIME   "..tostring(d.tip or "")
    gui:SetAttribute("ResultTip",tostring(d.tip or ""))
   end
   foot.Text="BACK TO THE DEPOT   /   "..remaining
  else
   heading.Text="LAST BUS"
   intro.Text="Fix the fuse boxes in three dark districts, switch the relays back on and catch the last bus. If a voice calls from the fog, don't answer."
   foot.Text=phase=="Lobby" and "WALK INTO A CIRCLE TO JOIN" or phase=="Boarding" and "WAITING FOR YOUR GROUP…" or "TUNING THE RADIO…"
  end
 end
 gui:SetAttribute("Hiding",hiding~=nil)
 gui:SetAttribute("Dread",math.floor(dreadLevel*100+.5)/100)
 gui:SetAttribute("LightEnabled",spot.Enabled)
 gui:SetAttribute("LightColor",spot.Color:ToHex())
 gui:SetAttribute("Muffled",Score.hiding)
 gui:SetAttribute("KeeperVision",keeper) -- predator sight itself lives in Graphics.client (Astra)
 gui:SetAttribute("Toast",note.Visible and news.Text or "")
 local tipText=live and (playing or down) and not keeper and not minimal() and G.tip or nil
 card.tipLine.Text=tipText and "TIP   "..tipText or ""
 card.tipLine.Visible=tipText~=nil
 goal.Size=U(0,card.w,0,tipText and 100 or 74)
 gui:SetAttribute("Tip",tipText or "")
 gui:SetAttribute("GoalTop",card.top)
 gui:SetAttribute("Goal",goalTitle.Text)
 gui:SetAttribute("GoalNote",goalNote.Text)
 gui:SetAttribute("FreeCam",freeCam and spectate)
 gui:SetAttribute("HudVisible",hud.Visible)
 gui:SetAttribute("Brightness",spot.Brightness)
 gui:SetAttribute("Held",held.Text)
 gui:SetAttribute("Radio",radio.Text)
 gui:SetAttribute("Noise",noise.Size.X.Scale)
 gui:SetAttribute("Charge",charge.Size.X.Scale)
 local listed={}
 for _,x in shown do table.insert(listed,x.Name) end
 gui:SetAttribute("Buttons",table.concat(listed,","))
 table.clear(listed)
 for p in markers do if known(p) then table.insert(listed,p.Name) end end
 gui:SetAttribute("Known",","..table.concat(listed,",")..",")
 gui:SetAttribute("Rendered",true)
end)
