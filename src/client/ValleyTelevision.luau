-- Television sets (used by ValleyLife): the Front face of every Television in town.Details. They wake with the district's
-- current and show static. Every so often all of them show the same few seconds of something else: the schedule comes
-- from the server clock, so everyone who is watching sees the same thing at the same moment.
-- Only the closest sets have a picture. Fine static and slow cuts, no full-screen flashes; Reduce flicker holds it still.
-- The snow is an engine texture. While that isn't loaded, static drawn from plain UI (Static in the tube) stands in.
local Storage=game:GetService("ReplicatedStorage")
local Score=require(Storage:WaitForChild("Score"))
local Power=require(script.Parent:WaitForChild("ValleyPower"))
local U=UDim2.fromScale
local rgb=Color3.fromRGB
local SLOT=27 -- seconds; at most one transmission in each
local Television={}

local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
-- A rectangle by its centre, in fractions of the picture.
local function box(parent,x,y,w,h,color,props)
 local f=new("Frame",parent,{AnchorPoint=Vector2.new(.5,.5),Position=U(x,y),Size=U(w,h),BackgroundColor3=color,BorderSizePixel=0})
 for k,v in props or {} do f[k]=v end
 return f
end
local function words(parent,x,y,w,h,text)
 return new("TextLabel",parent,{AnchorPoint=Vector2.new(.5,.5),Position=U(x,y),Size=U(w,h),BackgroundTransparency=1,
  Font=Enum.Font.Code,TextScaled=true,TextColor3=rgb(190,214,198),Text=text})
end
-- Static without a picture: ROWS torn lines, each a long strip of random greys that slides sideways, under two sheets of
-- specks. Everything is made once and then only moved. 2*ROWS+3 instances.
local ROWS=12
local function grain(rng,lines)
 local marks={" "," "," ",".",":","'",",","-","="}
 local text=table.create(lines)
 for i=1,lines do
  local line=table.create(80)
  for j=1,80 do line[j]=marks[rng:NextInteger(1,#marks)] end
  text[i]=table.concat(line)
 end
 return table.concat(text,"\n")
end
local function drawn(tube,rng,height)
 local frame=new("Frame",tube,{Name="Static",ZIndex=2,BackgroundTransparency=1,Size=U(1,1),Visible=false})
 local rows,sheets={},{}
 for i=1,ROWS do
  rows[i]=box(frame,.5,(i-.5)/ROWS,2,1/ROWS,rgb(150,162,166),{Name="Row",ZIndex=1})
  local greys={}
  for j=0,17 do
   local g=rng:NextInteger(50,235)
   greys[j+1]=ColorSequenceKeypoint.new(j/17,rgb(g,g,g))
  end
  new("UIGradient",rows[i],{Color=ColorSequence.new(greys)})
 end
 local lines=math.ceil((height+128)/12)
 for i=1,2 do
  sheets[i]=new("TextLabel",frame,{Name="Grain",ZIndex=1+i,BackgroundTransparency=1,Size=UDim2.new(1,128,1,128),Font=Enum.Font.Code,
   TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Text=grain(rng,lines),
   TextColor3=i==1 and rgb(212,224,228) or rgb(14,18,21)})
 end
 local age,seed=0,rng:NextNumber(0,90)
 return function(shown,clear,gentle,dt)
  frame.Visible=shown
  if not shown then return end
  age+=dt
  for i,row in rows do
   -- The lines dim and recover slowly, so something dark seems to drift behind the snow. Only the grain is fast.
   local tint=math.clamp(.66+.6*math.noise(i*.31,age*(gentle and .1 or .35),seed),.34,.95)
   row.BackgroundColor3=rgb(176*tint,192*tint,196*tint)
   row.BackgroundTransparency=clear
   row.Position=U(gentle and .5+.4*math.sin(age*.05+i*2.4) or rng:NextNumber(0,1),(i-.5)/ROWS)
  end
  for i,sheet in sheets do
   sheet.TextTransparency=clear+.1
   sheet.Position=gentle and UDim2.fromOffset(-64,-64+50*math.sin(age*.1+i*2.6))
    or UDim2.fromOffset(-rng:NextInteger(0,127),-rng:NextInteger(0,95))
  end
 end
end
-- The figure, filmed. aim(distance, turn, height) puts the camera that far in front of it, turned that much around it.
local function cast(parent)
 local art=Storage:FindFirstChild("OpeningArt")
 local source=art and art:FindFirstChild("Shadow")
 local view=new("ViewportFrame",parent,{Size=U(1,1),BackgroundTransparency=1,Ambient=rgb(46,54,50),LightColor=rgb(92,104,98),
  LightDirection=Vector3.new(.4,-1,.6)})
 local camera=new("Camera",view,{FieldOfView=44})
 view.CurrentCamera=camera
 if source then
  local model=source:Clone()
  model:PivotTo(CFrame.identity)
  model.Parent=view
 end
 return function(distance,turn,height)
  local from=CFrame.Angles(0,turn,0)*Vector3.new(0,height+.5,-distance)
  camera.CFrame=CFrame.lookAt(from,Vector3.new(0,height,0))
 end
end

-- Transmissions: length, and build(film) -> step(t, gentle), which returns how torn the picture is (0-1).
local SCENES={}
SCENES.Hall={time=5.4,build=function(film)
 for i,s in {1,.74,.53,.37,.25} do
  local g=14+i*13
  box(film,.5,.5-(1-s)*.04,s,s,rgb(g*.86,g,g*.92))
 end
 box(film,.5,.5,.13,.17,rgb(128,142,133))
 words(film,.2,.1,.3,.09,"CAM 2")
 local aim=cast(film)
 local cuts={{0,34},{1.6,20},{3,11.5},{4.2,5.4}}
 return function(t)
  local cut=cuts[1]
  for _,c in cuts do if t>=c[1] then cut=c end end
  aim(cut[2],0,cut[2]<8 and 5.1 or 3.6)
  return cut[1]>0 and 1-math.min(1,(t-cut[1])/.2) or 0
 end
end}
SCENES.Stop={time=6.4,build=function(film)
 box(film,.5,.31,1,.62,rgb(34,42,42))
 box(film,.5,.81,1,.38,rgb(22,26,25))
 box(film,.5,.86,.05,.28,rgb(74,78,66))
 box(film,.77,.43,.022,.62,rgb(12,15,15))
 local sign=box(film,.77,.2,.23,.2,rgb(58,78,74))
 words(sign,.5,.5,.8,.8,"07")
 words(film,.23,.1,.36,.09,"02:42 AM")
 local aim=cast(film)
 return function(t,gentle)
  -- It has its back to us. Then it hasn't.
  local x=math.clamp((t-2.2)/(gentle and 3.4 or 2.3),0,1)
  aim(13-1.6*x,math.pi*(1-x*x*(3-2*x)),3.7)
  return 0
 end
end}
SCENES.House={time=6.6,build=function(film)
 box(film,.5,.5,1,1,rgb(24,30,31))
 box(film,.5,.33,.41,.41,rgb(13,16,17),{Rotation=45})
 box(film,.5,.62,.62,.6,rgb(13,16,17))
 local panes={}
 for row=0,1 do
  for column=-1,1 do table.insert(panes,box(film,.5+column*.19,.47+row*.24,.11,.15,rgb(20,24,25))) end
 end
 local who=box(panes[5],.5,.68,.5,.64,rgb(6,8,8),{Visible=false})
 local head=box(panes[5],.5,.27,.3,.3,rgb(6,8,8),{Visible=false})
 new("UICorner",head,{CornerRadius=UDim.new(1,0)})
 local line=words(film,.5,.93,.8,.09,"WHICH ONE IS YOURS")
 line.Visible=false
 local order={1,6,3,4,2,5}
 return function(t,gentle)
  local step=math.min(#order,1+math.floor(t/(gentle and 1.3 or .8)))
  local last=step==#order
  for i,p in panes do p.BackgroundColor3=order[step]==i and rgb(142,138,104) or rgb(20,24,25) end
  who.Visible=last
  head.Visible=last
  line.Visible=last
  return 0
 end
end}
local NAMES={"Hall","Stop","House"}

function Television.start(env)
 local act={rate=1/12,stats={Screens=0,Broadcast=""}}
 local sets={}
 local forced,forcedAt
 env.folder:GetAttributeChangedSignal("Footage"):Connect(function()
  local name=env.folder:GetAttribute("Footage")
  if not SCENES[name] then return end
  env.folder:SetAttribute("Footage",nil)
  forced,forcedAt=name,os.clock()
 end)
 -- What is on the air now: scene name and seconds into it.
 local function programme()
  if forced then
   local t=os.clock()-forcedAt
   if t<SCENES[forced].time then return forced,t end
   forced=nil
  end
  local now=workspace:GetServerTimeNow()
  local slot=math.floor(now/SLOT)
  local r=Random.new(slot)
  r:NextNumber()
  if r:NextNumber()>.72 then return nil end
  local name=NAMES[r:NextInteger(1,#NAMES)]
  local t=now-slot*SLOT-r:NextNumber(3,SLOT-9)
  if t<0 or t>=SCENES[name].time then return nil end
  return name,t
 end

 local function open(set)
  local p=set.part
  local height=math.clamp(320*p.Size.Y/p.Size.X,60,640)
  local gui=new("SurfaceGui",p,{Name="Broadcast",Face=Enum.NormalId.Front,LightInfluence=0,MaxDistance=80,ClipsDescendants=true,
   ZIndexBehavior=Enum.ZIndexBehavior.Sibling,CanvasSize=Vector2.new(320,height)})
  -- The picture opens from a line and collapses back into one.
  local tube=box(gui,.5,.5,1,0,rgb(52,60,64),{Name="Tube",ClipsDescendants=true})
  local film=box(tube,.5,.5,1,1,rgb(20,25,25),{Name="Film",ZIndex=1,ClipsDescendants=true,Visible=false})
  local snow={}
  for i=1,2 do
   snow[i]=new("ImageLabel",tube,{Name="Snow",ZIndex=2,BackgroundTransparency=1,Image="rbxasset://textures/noise.dds",
    ScaleType=Enum.ScaleType.Tile,TileSize=UDim2.fromOffset(64*i,48*i),Size=UDim2.new(1,128,1,128),
    ImageColor3=i==1 and rgb(196,208,214) or rgb(24,30,34)})
  end
  local band=box(tube,.5,.2,1,.16,rgb(206,220,226),{Name="Band",ZIndex=3,BackgroundTransparency=.93})
  new("ImageLabel",tube,{Name="Glass",ZIndex=4,BackgroundTransparency=1,Size=U(1,1),Image="rbxasset://textures/loading/loadingvignette.png",
   ImageTransparency=.35})
  local lamp=env.point("Television light",p.CFrame*CFrame.new(0,0,-p.Size.Z/2-.7))
  local bulb=new("PointLight",lamp,{Color=rgb(168,196,220),Range=14,Brightness=0,Shadows=false})
  set.screen={gui=gui,tube=tube,film=film,snow=snow,static=drawn(tube,env.rng,height),band=band,lamp=lamp,bulb=bulb,level=0,scroll=0}
  set.screen.noise=env.loop("RadioStatic",p.Position,.55,.92,30)
 end
 local function close(set)
  local s=set.screen
  if not s then return end
  if s.noise then s.noise.stop() end
  s.lamp:Destroy()
  s.gui:Destroy()
  set.screen=nil
 end
 local function draw(set,want,name,t,dt)
  local s=set.screen
  s.level=math.clamp(s.level+(want and dt/.55 or -dt/.3),0,1)
  if s.level<=0 and not want then
   close(set)
   return
  end
  s.tube.Size=U(math.min(1,.2+s.level*1.6),math.max(.02,s.level)^2)
  if name~=s.name then
   s.name=name
   s.film:ClearAllChildren()
   s.step=name and SCENES[name].build(s.film) or nil
   s.film.Visible=name~=nil
   if name then
    if s.noise then Score.play("Whisper",s.lamp,.3,.62) end
    env.caption("Something else on the television",set.pos,20)
   end
  end
  local torn=s.step and s.step(t,env.gentle) or 0
  if env.gentle then torn=0 end
  local clear=name and .66-.4*torn or .22
  s.snow[1].ImageTransparency=clear
  s.snow[2].ImageTransparency=clear+.12
  if env.gentle then
   s.scroll=(s.scroll+dt*5)%48
   for i,snow in s.snow do snow.Position=UDim2.fromOffset(-64,s.scroll*(i==1 and 1 or -.6)-64) end
  else
   for _,snow in s.snow do snow.Position=UDim2.fromOffset(-env.rng:NextInteger(0,127),-env.rng:NextInteger(0,95)) end
  end
  s.static(not (s.snow[1].IsLoaded and s.snow[2].IsLoaded),clear,env.gentle,dt)
  s.band.Visible=not env.gentle
  s.band.Position=U(.5,(os.clock()*.17+set.pos.X)%1.3-.15)
  s.bulb.Brightness=s.level*(name and .45 or .8)*(env.gentle and 1 or 1+.16*math.noise(os.clock()*3.1,set.pos.Z))
  if s.noise then s.noise.fade(want and (name and .3 or 1) or 0,dt) end
  if want and (set.pos-env.eye).Magnitude<24 then env.caption("Television static",set.pos,90) end
 end

 task.spawn(function()
  local details=env.town:WaitForChild("Details",60)
  if not details then return end
  local function watch(p)
   if p.Name=="Television" and p:IsA("BasePart") and p:GetAttribute("Circuit") and not sets[p] then
    sets[p]={part=p,pos=p.Position,circuit=p:GetAttribute("Circuit")}
   end
  end
  details.ChildAdded:Connect(watch)
  details.ChildRemoved:Connect(function(p)
   if sets[p] then close(sets[p]) end
   sets[p]=nil
  end)
  for _,p in details:GetChildren() do watch(p) end
 end)
 function act.update(dt)
  local now=os.clock()
  local near={}
  for _,set in sets do
   local away=env.eye-set.pos
   local d=away.Magnitude
   -- In range, in front of the glass, and under power. A set that is on gets a little slack.
   local slack=set.screen and 8 or 0
   local seen=d<56+slack and away:Dot(set.part.CFrame.LookVector)>-slack*.3
   set.want=false
   if seen and Power.fed(set,env,now) then table.insert(near,{set,d-slack}) end
  end
  table.sort(near,function(a,b) return a[2]<b[2] end)
  for i=1,math.min(#near,env.low and 1 or 2) do near[i][1].want=true end
  local name,t=programme()
  local screens=0
  for _,set in sets do
   if set.want and not set.screen then open(set) end
   if set.screen then draw(set,set.want,name,t,dt) end
   if set.screen then screens+=1 end
  end
  act.stats.Screens=screens
  act.stats.Broadcast=screens>0 and name or ""
 end
 function act.rest()
  for _,set in sets do
   close(set)
   set.feed=nil
  end
  act.stats.Screens,act.stats.Broadcast=0,""
 end
 return act
end
return Television
