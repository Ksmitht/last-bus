-- Captions: short lines for the sounds that matter, for players who can't hear them. Only with the Captions setting on.
-- Score reports each cue it is asked for and each sound it makes. A line appears only when a real sound at that place
-- (or one whose recording is missing on this device) would reach this player's ears: its own position, roll-off and volume, through every sound group. So Silent Night, a
-- hush, distance and hiding quieten captions exactly as they quieten sound. The device's own volume plays no part.
-- What may be said, and which lines win, is in CaptionRules.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")
local Input=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local me=Players.LocalPlayer
local pg=me:WaitForChild("PlayerGui")
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local Rules=require(Storage:WaitForChild("CaptionRules"))
local list=require(Storage:WaitForChild("Sounds"))
local U=UDim2.new
local REACH=8 -- studs between a cue and the sound that proves it
local BEFORE,AFTER=.4,1.6 -- seconds that sound may come before or after its cue
local ink,paper=Color3.fromHex("101e26"),Color3.fromHex("fff2d9")

local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function hud() return pg:FindFirstChild("LastBus") end
local function gentle() return me:GetAttribute("ReduceFlicker")==true or GuiService.ReducedMotionEnabled end

-- Hearing -----------------------------------------------------------------------------------------------------
-- Where a sound is, or nil when it plays all around the listener.
local function origin(parent)
 if not parent then return nil end
 if parent:IsA("Attachment") then return parent.WorldPosition end
 if parent:IsA("BasePart") then return parent.Position end
 return nil
end
-- What is left of a volume after its sound groups.
local function mixed(level,group)
 while group and group:IsA("SoundGroup") do
  level*=group.Volume
  -- The world is muffled from inside a hiding place.
  if Score.hiding and group.Name=="World" then level*=.5 end
  group=group.Parent
 end
 return level
end
local function loudness(s,cam)
 if not s.Parent or not s.Playing then return 0 end
 local level=mixed(s.Volume,s.SoundGroup)
 local pos=level>0 and origin(s.Parent)
 if pos then level*=Rules.rolloff(s.RollOffMode.Name,(pos-cam.Position).Magnitude,s.RollOffMinDistance,s.RollOffMaxDistance) end
 return level
end

-- Drawing -----------------------------------------------------------------------------------------------------
local board=Rules.board()
local gui,frame
local labels={}
local function build()
 gui=new("ScreenGui",pg,{Name="LastBusCaptions",ResetOnSpawn=false,DisplayOrder=9,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
 frame=new("Frame",gui,{Name="Lines",BackgroundTransparency=1,Size=U(0,360,0,74)})
 new("UIListLayout",frame,{VerticalAlignment=Enum.VerticalAlignment.Bottom,HorizontalAlignment=Enum.HorizontalAlignment.Center,
  SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,2)})
 for i=1,Rules.limit do
  local l=new("TextLabel",frame,{Name="Line"..i,Visible=false,Font=Enum.Font.GothamMedium,TextColor3=paper,BackgroundColor3=ink,
   BackgroundTransparency=.12,BorderSizePixel=0,AutomaticSize=Enum.AutomaticSize.X,Size=U(0,0,0,24)})
  new("UIPadding",l,{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)})
  new("UICorner",l,{CornerRadius=UDim.new(0,5)})
  labels[i]=l
 end
end
-- Bottom centre. Steps up or aside for the HUD, the touch controls, the item rows and the Afterlife bar.
local function place()
 local h=hud()
 local screen=h and h:FindFirstChild("Root")
 if not screen then return end
 local size,from=screen.AbsoluteSize,screen.AbsolutePosition
 local small=math.min(size.X,size.Y)<=500
 local text=small and 15 or size.Y<800 and 17 or 19
 local width,height=text*(small and 22 or 24),(text+8)*Rules.limit+4
 for _,l in labels do l.TextSize=text l.Size=U(0,0,0,text+8) end
 local blocks={}
 local function block(x,y,w,b) table.insert(blocks,{x-5,y-5,x+w+5,y+b+5}) end
 local function panel(o)
  if not o or not o:IsA("GuiObject") or o.AbsoluteSize.X<=0 then return end
  local a=o.AbsolutePosition-from
  block(a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
 end
 for _,o in screen:GetChildren() do
  -- The message line keeps its place, so captions don't jump when one appears.
  if o:GetAttribute("Panel") and (o.Visible or o.Name=="Toast") then panel(o) end
 end
 for name,child in {LastBusSupplies="Tray",LastBusSurvival="Kit"} do
  local other=pg:FindFirstChild(name)
  local o=other and other.Enabled and other:FindFirstChild(child)
  if o and o.Visible then panel(o) end
 end
 local field=pg:FindFirstChild("LastBusField")
 local row=field and field.Enabled and field:FindFirstChild("Row")
 if row then for _,o in row:GetChildren() do if o:IsA("GuiObject") and o.Visible then panel(o) end end end
 local after=pg:FindFirstChild("LastBusAfterlife")
 if after and after.Enabled then for _,o in after:GetChildren() do if o:IsA("GuiObject") and o.Visible then panel(o) end end end
 local chat=h:GetAttribute("ChatZone")
 if typeof(chat)=="Vector2" and chat.Y>0 then block(0,0,chat.X,chat.Y) end
 -- The middle stays clear for aiming. Someone who is only watching has nothing to aim.
 if me:GetAttribute("Status")=="Playing" then block(size.X/2-55,size.Y/2-42,110,84) end
 if Input.PreferredInput==Enum.PreferredInput.Touch or h:GetAttribute("ForceTouch")==true then
  block(0,size.Y-(small and 140 or 260),small and 150 or 250,small and 140 or 260)
  block(size.X-(small and 95 or 170),size.Y-(small and 90 or 210),small and 95 or 170,small and 90 or 210)
 end
 local best,bx,by=math.huge,size.X/2-width/2,size.Y-height-14
 local xs,ys={bx},{by}
 for _,b in blocks do
  table.insert(xs,b[1]-width) table.insert(xs,b[3])
  table.insert(ys,b[2]-height)
 end
 for _,x in xs do
  if x<8 or x+width>size.X-8 then continue end
  for _,y in ys do
   if y<size.Y*.4 or y+height>size.Y-8 then continue end
   local cost=math.abs(x+width/2-size.X/2)+(size.Y-y-height)*.6
   for _,b in blocks do
    cost+=math.max(0,math.min(x+width,b[3])-math.max(x,b[1]))*math.max(0,math.min(y+height,b[4])-math.max(y,b[2]))*10
   end
   if cost<best then best,bx,by=cost,x,y end
  end
 end
 frame.Size=U(0,width,0,height)
 frame.Position=U(0,from.X-gui.AbsolutePosition.X+bx,0,from.Y-gui.AbsolutePosition.Y+by)
end
local function draw(t)
 local still=gentle()
 for i,l in labels do
  local line=board.lines[i]
  l.Visible=line~=nil
  if not line then continue end
  local text=Rules.compose(line.text,line.direction)
  if l.Text~=text then l.Text=text end
  l.LayoutOrder=line.order
  local gone=still and 0 or 1-math.clamp((line.expires-t)/Rules.fade,0,1)
  l.TextTransparency=gone
  l.BackgroundTransparency=.12+.88*gone
 end
end

-- From sound to line --------------------------------------------------------------------------------------------
local fresh,heard,waiting={}, {}, {}
local lastHeavy,gap,running=0,1,false
local beatAt=0
local function show(spec,t,cam,pos,sound)
 local empty=#board.lines==0
 local direction=pos and Rules.direction(pos-cam.Position,cam.RightVector)
 local line=board:add(t,spec,direction,pos)
 if not line then return end
 if sound and Rules.lasting[sound.Name] then line.sound=sound end
 local h=hud()
 if h then h:SetAttribute("Caption",Rules.compose(line.text,line.direction)) end
 if empty then place() end
end
-- Your own feet, or those of the teammate you are watching.
local function ownFeet(pos,cam)
 local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
 for _,eye in {cam.Position,root and root.Position or cam.Position} do
  local d=pos-eye
  if d.Y<1 and d.Y>-9 and d.X*d.X+d.Z*d.Z<6.25 then return true end
 end
 return false
end
-- His weight: far heavier than any survivor's, and a quicker beat when he runs.
local function gait(t)
 local since=t-lastHeavy
 lastHeavy=t
 if since>1 then gap,running=1,false
 else
  gap+=(math.min(since,.6)-gap)*.45
  if gap<.18 then running=true elseif gap>.21 then running=false end
 end
 return running and Rules.running or Rules.heavy
end
-- The sound behind a cue: the nearest one at its place, else one from all around if this cue can be that.
local function evidence(cue)
 local best,far=nil,REACH
 local around
 for _,h in heard do
  if h.t<cue.t-BEFORE then continue end
  if h.pos and cue.pos then
   local d=(h.pos-cue.pos).Magnitude
   if d<far then best,far=h,d end
  elseif not h.pos then around=h end
 end
 if best then return best end
 return (not cue.pos or cue.spec[4]) and around or nil
end
local function raise(kind,pos,written)
 local spec=Rules.find(kind,written)
 if not spec or #waiting>=48 then return end
 -- Your own breath, your own capture.
 if not pos and (kind=="Breath" or kind=="Captured") then return end
 table.insert(waiting,{kind=kind,spec=spec,pos=typeof(pos)=="Vector3" and pos or nil,t=os.clock()})
end
local function heartbeat()
 local t=os.clock()
 if t<beatAt then return end
 beatAt=t+1
 local s=SoundService:FindFirstChild("Heartbeat")
 local e=list.Heartbeat
 local cam=workspace.CurrentCamera
 -- It quickens as he comes closer. That is the part worth knowing.
 if s and e and cam and s.Volume>.05 and s.PlaybackSpeed/(Score.failed.Heartbeat and e.fpitch or e.pitch or 1)>=1.1 then
  show(Rules.cues.Heartbeat,t,cam.CFrame)
 end
end
local ears={
 cue=function(kind,pos) if kind=="Heartbeat" then heartbeat() else raise(kind,pos) end end,
 sound=function(s) if #fresh<96 then table.insert(fresh,s) end end,
 -- A recording that never loaded on this device: judge it by how it would have carried from there.
 missing=function(name,parent,volume,near,far,private)
  local cam=workspace.CurrentCamera
  if not cam then return end
  local pos=origin(parent)
  local level=mixed(volume,SoundService:FindFirstChild(private and "Self" or "World"))
  if pos then level*=Rules.rolloff("InverseTapered",(pos-cam.CFrame.Position).Magnitude,near,far) end
  if level>=Rules.floor and #heard<96 then table.insert(heard,{name=name,volume=volume,pos=pos,t=os.clock()}) end
 end,
}
local clock,drawn=0,0
local function step(dt)
 local camera=workspace.CurrentCamera
 if not camera then return end
 local cam,t=camera.CFrame,os.clock()
 if #fresh>0 then
  -- Read one frame after they were made: their makers set volume and range right after.
  for _,s in fresh do
   if loudness(s,cam)<Rules.floor then continue end
   local pos=origin(s.Parent)
   table.insert(heard,{sound=s,name=s.Name,volume=s.Volume,pos=pos,t=t})
   local kind=Rules.recordings[s.Name] or s.Name=="RadioStatic" and s.Parent.Name=="Cache" and "Radio"
   if kind then raise(kind,pos) end
  end
  table.clear(fresh)
 end
 for i=#waiting,1,-1 do
  local cue=waiting[i]
  if t-cue.t>AFTER then table.remove(waiting,i) continue end
 end
 local n=1
 while n<=#waiting do
  local cue=waiting[n]
  local h=evidence(cue)
  if not h then n+=1 continue end
  table.remove(waiting,n)
  local spec=cue.spec
  local heavy=cue.kind=="Footsteps" and h.volume>=.24 and (h.name=="Step" or h.name=="Step2" or h.name=="ValleyHeel")
  if heavy then spec=gait(t)
  elseif h.pos and Rules.steps[cue.kind] and ownFeet(cue.pos,cam) then continue end
  show(spec,t,cam,h.pos,h.sound)
 end
 while heard[1] and t-heard[1].t>BEFORE do table.remove(heard,1) end
 if #board.lines==0 then return end
 clock+=dt
 if clock>=.25 then
  clock=0
  for _,line in board.lines do
   -- Long sounds stay captioned for as long as they can be heard.
   if line.sound and loudness(line.sound,cam)>=Rules.floor then line.expires=math.max(line.expires,t+1) end
  end
  place()
 end
 board:step(t)
 if t-drawn>=.05 or #board.lines==0 then
  drawn=t
  draw(t)
 end
end

-- On and off --------------------------------------------------------------------------------------------------
local link,listening
-- Two tools make their sounds without a Score cue. The same messages that play them name them.
local function listen()
 if listening then return end
 listening=true
 task.spawn(function()
  -- After the scripts that own these messages, so none is taken from them.
  repeat task.wait(1) until pg:FindFirstChild("LastBusSurvival") and pg:FindFirstChild("LastBusField")
  task.wait(1)
  local kit,field=night:WaitForChild("Survival",30),night:WaitForChild("Field",30)
  local names={Trip="Tripwire",Shatter="Shatter",Break="Barricade",Burst="Bang"}
  for _,remote in {kit,field} do
   remote.OnClientEvent:Connect(function(what,pos)
    if link and names[what] and typeof(pos)=="Vector3" then raise(names[what],pos) end
   end)
  end
 end)
end
local function refresh()
 local on=me:GetAttribute("Captions")==true and night:GetAttribute("Phase")=="Night" and not me:GetAttribute("InDepot")
  and me:GetAttribute("BusFilm")==nil
 if on==(link~=nil) then return end
 if on then
  if not gui then build() end
  gui.Enabled=true
  Score.captions=ears
  link=Run.Heartbeat:Connect(step)
  listen()
 else
  -- Off costs nothing: Score has nobody to tell and nothing runs here.
  Score.captions=nil
  link:Disconnect()
  link=nil
  board:clear()
  table.clear(fresh) table.clear(heard) table.clear(waiting)
  draw(os.clock())
  gui.Enabled=false
 end
end
for _,key in {"Captions","InDepot","BusFilm"} do me:GetAttributeChangedSignal(key):Connect(refresh) end
night:GetAttributeChangedSignal("Phase"):Connect(refresh)
refresh()
-- Lines other scripts write: LastBus.Caption:Fire(words or cue, position). They need a real sound too.
task.spawn(function()
 pg:WaitForChild("LastBus"):WaitForChild("Caption").Event:Connect(function(kind,pos)
  if link and typeof(kind)=="string" then raise(kind,pos,true) end
 end)
end)
