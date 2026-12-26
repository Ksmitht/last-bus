-- The working hardware in the waiting room: the split-flap departure board over the window and the MODE / LEVEL
-- consoles at each boarding circle. The consoles cast the same votes as the lobby panel.
-- Lobby.client calls step() every frame. Everything drawn here is local; the parts belong to the server.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Config=require(Storage:WaitForChild("Config"))
local town=workspace:WaitForChild("Briar Glen")
local color=Color3.fromHex
local FLAP,PAPER,AMBER,MINT,DIM,RED="10191e","f6ead0","ffbd60","8af2cf","6f8289","ff947e"
local TINT={["1"]=MINT,["2"]=AMBER}
local Terminals={}
local Score=nil
pcall(function() Score=require(Storage:WaitForChild("Score",10)) end)

local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function text(parent,str,x,y,w,h,size,tint,font,align)
 return new("TextLabel",parent,{Text=str,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextSize=size,TextColor3=color(tint),
  Font=font or Enum.Font.GothamBold,TextXAlignment=align or Enum.TextXAlignment.Center,BackgroundTransparency=1,BorderSizePixel=0})
end
-- A screen on the room side of a part, in place of the painted label. Kept in PlayerGui: the map may stream again.
local function face(part,name,width,reach)
 return new("SurfaceGui",me:WaitForChild("PlayerGui"),{Name=name,Adornee=part,Face=Enum.NormalId.Back,ResetOnSpawn=false,
  CanvasSize=Vector2.new(width,math.floor(width*part.Size.Y/part.Size.X)),LightInfluence=.1,Brightness=1.15,MaxDistance=reach,
  ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
end
local function unpaint(part)
 local old=part:FindFirstChild("Lettering")
 if old and old:IsA("SurfaceGui") and old.Enabled then old.Enabled=false end
end

-- Who is where. A group leaves its circle the moment the host starts, so remember where everyone last stood.
local lastBay,departing,runs={}, {}, {}
local function headcount()
 local t=workspace:GetServerTimeNow()
 for _,p in Players:GetPlayers() do
  local bay=p:GetAttribute("Bay")
  local at=p:GetAttribute("BoardedAt")
  if bay then lastBay[p]=bay
  elseif lastBay[p] and type(at)=="number" and t-at<8 then
   local id=lastBay[p]
   if departing[id]~=at then
    departing[id]=at
    runs[id]=(runs[id] or 0)+1
   end
  end
 end
 for id,at in departing do if t-at>7 then departing[id]=nil end end
end
Players.PlayerRemoving:Connect(function(p) lastBay[p]=nil end)

-- Departure board ----------------------------------------------------------------------------------------------
local GLYPHS={}
local ORDER={}
for g in (" ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:/-."):gmatch(".") do
 table.insert(GLYPHS,g)
 ORDER[g]=#GLYPHS
end
local COLUMNS={{"DUE",5},{"BAY",2},{"MODE",7},{"LEVEL",9},{"RIDERS",5},{"STATUS",17}}
local CELL,GAP,LEFT=22,24,22
local TICKER={
 "WALK INTO A CIRCLE TO JOIN A BUS",
 "THE FIRST ONE IN IS THE HOST  -  THE HOST STARTS THE ROUND",
 "FIX THE FUSE BOXES, SWITCH ON THE RELAYS, CATCH THE LAST BUS",
 "NEVER FIXED A FUSE BOX?  TRY THE TRAINING BOX BEHIND YOU",
 "IF A VOICE IN THE FOG CALLS YOU BY NAME, KEEP WALKING",
}
local board
-- Uppercase, exactly `width` characters. Names may hold any script, so count characters, not bytes.
local function characters(str,width)
 local out={}
 if utf8.len(str) then
  for _,code in utf8.codes(str) do
   if #out==width then break end
   local ch=utf8.char(code)
   table.insert(out,#ch==1 and ch:upper() or ch)
  end
 end
 while #out<width do table.insert(out," ") end
 return out
end
local function buildBoard(part)
 unpaint(part)
 local gui=face(part,"DepartureBoard",1240,130)
 local root=new("Frame",gui,{Name="Board",BackgroundColor3=color("0a1013"),BorderSizePixel=0,Size=UDim2.fromScale(1,1)})
 text(root,"ROUTE 07   /   DEPARTURES",LEFT,6,620,34,27,AMBER,nil,Enum.TextXAlignment.Left)
 local info=text(root,"",620,6,1240-620-LEFT,34,22,PAPER,Enum.Font.Code,Enum.TextXAlignment.Right)
 local b={gui=gui,part=part,info=info,rows={},text="",tick=0,slot=0}
 for i=1,2 do
  local row={cells={},want={},spin=0}
  local x,y=LEFT,72+(i-1)*62
  for _,c in COLUMNS do
   if i==1 then text(root,c[1],x,44,c[2]*CELL,22,16,DIM,Enum.Font.Code,Enum.TextXAlignment.Left) end
   for _=1,c[2] do
    local cell=text(root," ",x,y,CELL-2,52,31,PAPER,Enum.Font.Code)
    cell.BackgroundColor3=color(FLAP)
    cell.BackgroundTransparency=0
    table.insert(row.cells,{label=cell,now=" ",glyph=1})
    x+=CELL
   end
   x+=GAP
  end
  -- The split across the middle of every flap.
  new("Frame",root,{Name="Split",BackgroundColor3=color("05090b"),BorderSizePixel=0,Position=UDim2.fromOffset(LEFT,y+25),
   Size=UDim2.fromOffset(x-GAP-LEFT,2),ZIndex=3})
  b.rows[tostring(i)]=row
 end
 new("Frame",root,{BackgroundColor3=color(AMBER),BorderSizePixel=0,Position=UDim2.fromOffset(LEFT,204),Size=UDim2.fromOffset(1240-LEFT*2,2)})
 b.ticker=text(root,TICKER[1],LEFT,212,1240-LEFT*2,56,28,AMBER,Enum.Font.Code)
 b.ticker.TextScaled=true
 new("UITextSizeConstraint",b.ticker,{MaxTextSize=28})
 return b
end
-- Sets what a row should read. Flaps that are off by a lot only turn the last few leaves.
local function setRow(b,id,fields)
 local row=b.rows[id]
 local plain={}
 local i=0
 for n,c in COLUMNS do
  local chars=characters(fields[n].text,c[2])
  table.insert(plain,(fields[n].text))
  for _,ch in chars do
   i+=1
   local cell=row.cells[i]
   cell.label.TextColor3=color(fields[n].tint or PAPER)
   if cell.want~=ch then
    cell.want=ch
    local target=ORDER[ch]
    if target and me:GetAttribute("ReduceFlicker")~=true then
     local steps=(target-cell.glyph)%#GLYPHS
     if steps>7 then cell.glyph=(target-3-(i*5)%5-1)%#GLYPHS+1 end
    else
     cell.now=ch
     cell.glyph=target or 1
     cell.label.Text=ch
    end
   end
  end
 end
 b.gui:SetAttribute("Row"..id,table.concat(plain,"|"))
end
local function turnFlaps(b)
 local moving=0
 for _,row in b.rows do
  for _,cell in row.cells do
   if cell.want and cell.now~=cell.want then
    cell.glyph=cell.glyph%#GLYPHS+1
    cell.now=GLYPHS[cell.glyph]
    cell.label.Text=cell.now
    moving+=1
   end
  end
 end
 if moving>0 then
  b.tick+=1
  if b.tick%3==1 and Score then
   local s=Score.play("Click",b.part,math.min(.16,.05+moving*.006),1.9+math.random()*.3)
   if s then s.RollOffMaxDistance=34 end
  end
 end
end
local function paintBoard(b,bays)
 local busy=night:GetAttribute("Phase")~="Lobby"
 local t=workspace:GetServerTimeNow()
 for _,id in {"1","2"} do
  local pad=bays:FindFirstChild(id)
  if not pad then continue end
  local count=pad:GetAttribute("Count") or 0
  local host=pad:GetAttribute("HostName")
  local mode,level=pad:GetAttribute("Mode") or "Classic",pad:GetAttribute("Difficulty") or "Normal"
  local due=23*60+(id=="1" and 7 or 37)+(runs[id] or 0)*60
  local status,tint="WALK IN",MINT
  if departing[id] then
   status,tint="DEPARTING",math.floor(t*2)%2==0 and me:GetAttribute("ReduceFlicker")~=true and PAPER or AMBER
  elseif count>=Config.Cap then status,tint="FULL",RED
  elseif busy then status,tint="BUS IS OUT",DIM
  elseif host and count>0 then status,tint="HOST "..host,AMBER end
  setRow(b,id,{
   {text=("%02d:%02d"):format(due//60%24,due%60)},{text="0"..id,tint=TINT[id]},
   {text=mode,tint=mode=="Hunter" and RED or PAPER},{text=level,tint=level=="Nightmare" and RED or PAPER},
   {text=("%02d/%02d"):format(count,Config.Cap)},{text=status,tint=tint},
  })
 end
 local waiting=0
 for _,p in Players:GetPlayers() do if p:GetAttribute("InDepot") then waiting+=1 end end
 b.info.Text=waiting==1 and "1 WAITING" or waiting.." WAITING"
 local slot=math.floor(t/7)%#TICKER+1
 local line=me:GetAttribute("TravelError") and "BOARDING FAILED  -  PLEASE TRY AGAIN" or TICKER[slot]
 if b.ticker.Text~=line then b.ticker.Text=line end
end

-- Vote consoles ------------------------------------------------------------------------------------------------
local KINDS={
 Mode={attr="Vote",event="Vote",title="MODE",options={"Classic","Hunter"}},
 Difficulty={attr="DiffVote",event="Difficulty",title="LEVEL",options={"Normal","Nightmare"}},
}
local consoles={}
local function hunterOpen(pad) return (pad:GetAttribute("Count") or 0)>=(Config.HunterMinPlayers or 3) end
-- What a press votes for: the other option than yours (or than the one in the lead, if you have not voted).
local function choice(pad,kind)
 local mine=me:GetAttribute(kind.attr)
 if mine~=kind.options[1] and mine~=kind.options[2] then mine=pad:GetAttribute(kind==KINDS.Mode and "Mode" or "Difficulty") or kind.options[1] end
 local pick=mine==kind.options[1] and kind.options[2] or kind.options[1]
 if pick=="Hunter" and not hunterOpen(pad) then pick="Classic" end
 return pick
end
local function buildConsole(pad,part,prompt,kind)
 unpaint(part)
 local gui=face(part,"Console_"..pad.Name.."_"..part.Name,640,46)
 local tint=TINT[pad.Name] or AMBER
 local root=new("Frame",gui,{BackgroundColor3=color("0b1519"),BorderSizePixel=0,Size=UDim2.fromScale(1,1)})
 text(root,kind.title,16,6,200,32,25,tint,nil,Enum.TextXAlignment.Left)
 local c={pad=pad,part=part,prompt=prompt,kind=kind,gui=gui,tint=tint,tiles={}}
 c.state=text(root,"",220,6,404,32,20,PAPER,Enum.Font.Code,Enum.TextXAlignment.Right)
 for i,name in kind.options do
  local tile=new("Frame",root,{Name=name,BackgroundColor3=color("1d2b32"),BorderSizePixel=0,Position=UDim2.fromOffset(16+(i-1)*308,46),Size=UDim2.fromOffset(300,106)})
  new("UICorner",tile,{CornerRadius=UDim.new(0,10)})
  local edge=new("UIStroke",tile,{Color=color(tint),Thickness=5,Enabled=false})
  local label=text(tile,name:upper(),0,12,300,48,36,PAPER)
  local votes=text(tile,"",0,62,300,32,23,DIM,Enum.Font.Code)
  c.tiles[name]={frame=tile,edge=edge,label=label,votes=votes}
 end
 c.foot=text(root,"",16,160,608,40,23,DIM,Enum.Font.Code)
 prompt.Triggered:Connect(function(p)
  if (p~=nil and p~=me) or not Terminals.usable(pad) then return end
  local pick=choice(pad,kind)
  signal:FireServer(kind.event,pick)
  c.flash=os.clock()
  if Score then Score.play("Click",part,.5,pick==kind.options[2] and 1.25 or 1) end
 end)
 table.insert(consoles,c)
 return c
end
-- Votes count only for people standing in that circle, before their bus leaves.
function Terminals.usable(pad)
 return me:GetAttribute("Bay")==pad.Name and me:GetAttribute("InDepot")==true and not me:GetAttribute("Departing")
  and not me:GetAttribute("BusFilm") and not me:GetAttribute("FuseOpen")
end
local function paintConsole(c)
 local pad,kind=c.pad,c.kind
 local usable=Terminals.usable(pad)
 if c.prompt.Enabled~=usable then c.prompt.Enabled=usable end
 local lead=pad:GetAttribute(kind==KINDS.Mode and "Mode" or "Difficulty") or kind.options[1]
 local mine=me:GetAttribute("Bay")==pad.Name and me:GetAttribute(kind.attr) or ""
 local tally={}
 for _,p in Players:GetPlayers() do
  if p:GetAttribute("Bay")==pad.Name then
   local v=p:GetAttribute(kind.attr)
   if type(v)=="string" and v~="" then tally[v]=(tally[v] or 0)+1 end
  end
 end
 for name,tile in c.tiles do
  local locked=name=="Hunter" and not hunterOpen(pad)
  local on=lead==name and not locked
  tile.frame.BackgroundColor3=color(on and c.tint or "1d2b32")
  tile.label.TextColor3=color(on and "0b1519" or locked and "56666c" or PAPER)
  tile.votes.TextColor3=color(on and "24383a" or DIM)
  local n=tally[name] or 0
  tile.votes.Text=locked and ("NEEDS %d PEOPLE"):format(Config.HunterMinPlayers or 3) or n==0 and "NO VOTES" or n==1 and "1 VOTE" or n.." VOTES"
  tile.edge.Enabled=mine==name
  tile.edge.Color=color(on and PAPER or c.tint)
 end
 local pick=choice(pad,kind)
 c.state.Text=mine~="" and "YOU: "..mine:upper() or ""
 c.foot.Text=departing[pad.Name] and "DEPARTING" or usable and "VOTE "..pick:upper()
  or "STEP INTO BAY 0"..pad.Name.." TO VOTE"
 c.foot.TextColor3=color(usable and (os.clock()-(c.flash or -9)<.35 and PAPER or c.tint) or DIM)
 local action="Vote "..pick
 if c.prompt.ActionText~=action then c.prompt.ActionText=action end
 c.gui:SetAttribute("Lead",lead)
 c.gui:SetAttribute("Offer",pick)
end

-- Parts are Persistent but can arrive late, so keep looking until everything is wired.
local missing=true
local function connect(lobby)
 local bays=lobby:FindFirstChild("Bays")
 local found=0
 if not board then
  local part=lobby:FindFirstChild("Timetable")
  if part and part:IsA("BasePart") and part:FindFirstChild("Lettering") then board=buildBoard(part) end
 end
 for _,id in bays and {"1","2"} or {} do
  local pad=bays:FindFirstChild(id)
  for name,kind in KINDS do
   local part=pad and pad:FindFirstChild(name)
   local prompt=part and part:IsA("BasePart") and part:FindFirstChildWhichIsA("ProximityPrompt")
   if not prompt then continue end
   local known=false
   for _,c in consoles do if c.part==part then known=true end end
   if not known then buildConsole(pad,part,prompt,kind) end
   found+=1
  end
 end
 missing=not board or found<4
end
local slow,flap,search=1,0,1
local shown=true
function Terminals.step(dt,open)
 slow+=dt flap+=dt search+=dt
 local lobby=town:FindFirstChild("Lobby")
 if not lobby then return end
 if missing and search>=1 then search=0 connect(lobby) end
 if shown~=open then
  shown=open
  if board then board.gui.Enabled=open end
  for _,c in consoles do
   c.gui.Enabled=open
   if not open then c.prompt.Enabled=false end
  end
 end
 if not open then return end
 if slow>=.15 then
  slow=0
  headcount()
  local bays=lobby:FindFirstChild("Bays")
  if board and bays then paintBoard(board,bays) end
  for _,c in consoles do paintConsole(c) end
 end
 if flap>=.045 then
  flap=0
  if board then turnFlaps(board) end
 end
end
return Terminals
