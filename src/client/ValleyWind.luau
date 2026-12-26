-- What the wind and the cold do (used by ValleyLife): curtains stir behind their windows, sheets of the Glen Post blow
-- down the street, and breath hangs in front of your teammates. (Your own breath is drawn by Nightfall.)
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Score=require(Storage:WaitForChild("Score"))
local Land=require(Storage:WaitForChild("Land"))
local V,C,rot=Vector3.new,CFrame.new,CFrame.Angles
local FLAT=V(1,0,1)
local Wind={}
local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
-- 0-1: the same gust passes over neighbouring places a moment apart.
local function gust(now,pos) return math.clamp(.5+math.noise(now*.21-pos.X*.013,pos.Z*.017,4.2),0,1) end

function Wind.start(env)
 local act={rate=1/30,stats={Curtains=0,Papers=0,Breaths=0}}
 -- Curtains ---------------------------------------------------------------------------------------------------
 local curtains={}
 local tug={next=os.clock()+30}
 task.spawn(function()
  local details=env.town:WaitForChild("Details",60)
  if not details then return end
  local function watch(p)
   if p.Name=="Curtain" and p:IsA("BasePart") and not curtains[p] then
    curtains[p]={part=p,home=p.CFrame,pos=p.Position,half=p.Size.Y/2,seed=p.Position.X*.7+p.Position.Z}
   end
  end
  details.ChildAdded:Connect(watch)
  details.ChildRemoved:Connect(function(p) curtains[p]=nil end)
  for _,p in details:GetChildren() do watch(p) end
 end)
 -- The window it hangs in: which way is into the room, and is the glass still there?
 local function frame(c)
  c.pane,c.side=nil,1
  local glass=env.town:FindFirstChild("Windows")
  local best=7
  for _,pane in glass and glass:GetChildren() or {} do
   if not pane:IsA("BasePart") then continue end
   local d=(pane.Position-c.pos).Magnitude
   if d<best then c.pane,best=pane,d end
  end
  -- Built with the room on the -Z side. Hanging from its rail, a positive angle swings the hem that way.
  if c.pane and (c.pane.Position-c.pos):Dot(c.home.LookVector)>0 then c.side=-1 end
 end
 local function drape(now)
  local near={}
  local reach=env.low and 36 or 62
  for _,c in curtains do
   local d=(c.pos-env.eye).Magnitude
   if d<reach then table.insert(near,{c,d}) end
   c.wanted=false
  end
  table.sort(near,function(a,b) return a[2]<b[2] end)
  local count=math.min(#near,env.low and 4 or 10)
  for i=1,count do near[i][1].wanted=true end
  -- Rarely, somebody pulls one aside to look out. Only from far enough away that you can't be sure.
  if tug.curtain and (now-tug.at>2.6 or not tug.curtain.wanted) then tug.curtain=nil end
  if not tug.curtain and not env.gentle and now>=tug.next then
   tug.next=now+6
   for i=1,count do
    local c,d=near[i][1],near[i][2]
    if d>17 and d<46 and (c.pos-env.eye).Unit:Dot(env.look)>.86 then
     tug.curtain,tug.at,tug.next=c,now,now+env.rng:NextNumber(45,100)
     break
    end
   end
  end
  local parts,frames={}, {}
  for _,c in curtains do
   if c.wanted then
    if not c.moving then
     c.moving=true
     frame(c)
    end
    local broken=c.pane and c.pane:GetAttribute("Broken")
    local most=(env.gentle and .035 or .085)*(broken and 2.4 or 1)
    local speed=env.gentle and .6 or 1.35
    local swing=most*(.25+.75*gust(now,c.pos))*(.62+.38*math.sin(now*speed+c.seed))
    local aside=0
    if tug.curtain==c then
     local t=now-tug.at
     aside=ease(t/.7)*(1-ease((t-1.9)/.35))
    end
    table.insert(parts,c.part)
    table.insert(frames,c.home*C(-.62*aside,c.half,0)
     *rot(swing*c.side,.5*swing*math.sin(now*speed*1.7+c.seed),.09*aside)*C(0,-c.half,0))
   elseif c.moving then
    c.moving=false
    table.insert(parts,c.part)
    table.insert(frames,c.home)
   end
  end
  if #parts>0 then workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged) end
  act.stats.Curtains=count
 end

 -- Newspapers -------------------------------------------------------------------------------------------------
 local papers={}
 local source
 local nextPaper,nextRustle=0,0
 task.spawn(function()
  local art=Storage:WaitForChild("PolishArt",60)
  local model=art and art:WaitForChild("Paper",20)
  if model and model:IsA("Model") then source=model end
 end)
 local function solid(paper,seen)
  if paper.seen and math.abs(paper.seen-seen)<.02 then return end
  paper.seen=seen
  for _,o in paper.model:GetDescendants() do
   if o:IsA("BasePart") then o.LocalTransparencyModifier=1-seen
   elseif o:IsA("SurfaceGui") then o.Enabled=seen>.6 end
  end
 end
 local function leave(i)
  papers[i].model:Destroy()
  table.remove(papers,i)
 end
 local function blow(now)
  local wind=workspace.GlobalWind*FLAT
  local dir=wind.Magnitude>.5 and wind.Unit or V(1,0,0)
  local across=V(-dir.Z,0,dir.X)
  -- Upwind of you or beside you, on open ground.
  local start=env.eye-dir*env.rng:NextNumber(6,32)+across*env.rng:NextNumber(-20,20)
  local hit=env.ground(start.X,start.Z,env.eye.Y-4)
  if not hit or hit.Normal.Y<.75 or not env.open(hit.Position+V(0,.5,0)) or Land.inWater(hit.Position+V(0,3,0))>0 then return end
  local model=source:Clone()
  model.Name="Newspaper"
  for _,o in model:GetDescendants() do
   if o:IsA("BasePart") then
    o.Anchored=true
    o.CanCollide=false
    o.CanTouch=false
    o.CanQuery=false
    o.CastShadow=false
   end
  end
  local paper={model=model,pos=hit.Position,floor=hit.Position.Y,height=0,lift=0,speed=0,dir=dir,yaw=env.rng:NextNumber(0,math.pi*2),
   seed=env.rng:NextNumber(0,90),age=0,life=env.rng:NextNumber(9,16),probe=0}
  solid(paper,0)
  model:PivotTo(C(paper.pos+V(0,.06,0)))
  model.Parent=env.folder
  table.insert(papers,paper)
 end
 -- False when it is gone.
 local function drift(paper,now,dt)
  paper.age+=dt
  local strength=gust(now,paper.pos)
  if paper.caught then paper.speed=0
  else paper.speed+=((env.gentle and 1.6 or 2.5+strength*9)-paper.speed)*(1-math.exp(-dt*1.6)) end
  local step=(paper.dir+V(-paper.dir.Z,0,paper.dir.X)*math.noise(now*.35,paper.seed)*.7)*paper.speed*dt
  paper.pos+=step
  if paper.height<=0 and not env.gentle and not paper.caught and strength>.52 and env.rng:NextNumber()<dt*1.4 then
   paper.lift=env.rng:NextNumber(3.5,6.5)
   if now>=nextRustle and (paper.pos-env.eye).Magnitude<16 then
    nextRustle=now+4
    local s=Score.play("Rustle",Score.at(paper.pos,2),.3,1.55)
    if s then s.RollOffMaxDistance=24 end
   end
  end
  paper.lift-=dt*(paper.lift>0 and 6 or 3.4) -- falls slower than it rises
  paper.height=math.max(0,paper.height+paper.lift*dt)
  if paper.height==0 then paper.lift=0 end
  if now>=paper.probe then
   paper.probe=now+.18
   local hit=env.ground(paper.pos.X,paper.pos.Z,paper.pos.Y-6)
   if not hit or math.abs(hit.Position.Y-paper.floor)>2.2 then paper.age=math.max(paper.age,paper.life-.6)
   else paper.floor=hit.Position.Y end
   if Land.inWater(V(paper.pos.X,3,paper.pos.Z))>0 then paper.age=math.max(paper.age,paper.life-.6) end
   if not paper.caught and workspace:Raycast(paper.pos+V(0,.7,0),paper.dir*(1.4+paper.speed*.2),env.rays) then
    paper.caught=true
    paper.life=math.min(paper.life,paper.age+3.5)
   end
  end
  local y=paper.pos.Y+(paper.floor+paper.height-paper.pos.Y)*(1-math.exp(-dt*14))
  paper.pos=V(paper.pos.X,y,paper.pos.Z)
  local loose=ease(paper.height/1.6)
  local flutter=paper.caught and 0 or .05+.95*loose
  paper.yaw+=dt*loose*1.3
  paper.model:PivotTo(C(paper.pos+V(0,.06+.4*flutter*(1-loose)*math.abs(math.sin(now*3+paper.seed)),0))*rot(0,paper.yaw,0)
   *rot(1.05*flutter*math.sin(now*4.1+paper.seed),0,1.25*flutter*math.sin(now*3.3+paper.seed*2)))
  solid(paper,math.min(ease(paper.age/.7),ease((paper.life-paper.age)/.6)))
  return paper.age<paper.life and (paper.pos-env.eye).Magnitude<70
 end
 local function litter(now,dt)
  local most=(env.low or env.gentle) and 2 or 5
  if env.wet then most=1 end -- soaked paper stays where it is
  if source and env.outside and now>=nextPaper and #papers<most then
   nextPaper=now+env.rng:NextNumber(.8,3.2)
   blow(now)
  end
  for i=#papers,1,-1 do
   if not drift(papers[i],now,dt) then leave(i) end
  end
  act.stats.Papers=#papers
 end

 -- Breath -----------------------------------------------------------------------------------------------------
 local lungs={}
 local function stopBreathing(p)
  if lungs[p] then lungs[p].point:Destroy() end
  lungs[p]=nil
 end
 Players.PlayerRemoving:Connect(stopBreathing)
 local function breathe(now)
  local count=0
  -- The Night Caller only sees survivors close by. Breath must not give the others away.
  local watching=not env.low and env.me:GetAttribute("Role")~="Keeper"
  for _,p in Players:GetPlayers() do
   local head=p~=env.me and p.Character and p.Character:FindFirstChild("Head")
   local root=head and p.Character:FindFirstChild("HumanoidRootPart")
   local status=p:GetAttribute("Status")
   if not watching or not root or count>=5 or (status~="Playing" and status~="Down") or p:GetAttribute("Role")=="Keeper"
    or p:GetAttribute("Hiding") or p:GetAttribute("InDepot") or (head.Position-env.eye).Magnitude>44 then
    stopBreathing(p)
    continue
   end
   count+=1
   local lung=lungs[p]
   if not lung then
    local point=Instance.new("Attachment")
    point.Name="Cold breath"
    point.Parent=workspace.Terrain
    local mist=Instance.new("ParticleEmitter")
    mist.Texture="rbxasset://textures/particles/smoke_main.dds"
    mist.Color=ColorSequence.new(Color3.fromRGB(205,216,230))
    mist.LightEmission=.05
    mist.LightInfluence=.75
    mist.Rate=0
    mist.EmissionDirection=Enum.NormalId.Front
    mist.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.2,.72),NumberSequenceKeypoint.new(1,1)})
    mist.Size=NumberSequence.new(.22,1.5)
    mist.Lifetime=NumberRange.new(1.1,1.7)
    mist.Speed=NumberRange.new(1.3,2.1)
    mist.Drag=1.9
    mist.SpreadAngle=Vector2.new(11,11)
    mist.Acceleration=V(.5,.35,.1)
    mist.RotSpeed=NumberRange.new(-24,24)
    mist.Parent=point
    lung={point=point,mist=mist,next=now+env.rng:NextNumber(0,2)}
    lungs[p]=lung
   end
   if now>=lung.next then
    local running=root.AssemblyLinearVelocity.Magnitude>17
    lung.next=now+env.rng:NextNumber(.85,1.15)*(running and 1.2 or 3.3)
    lung.point.WorldCFrame=head.CFrame*C(0,-.28,-.72)
    lung.mist:Emit(running and 4 or 3)
   end
  end
  act.stats.Breaths=count
 end

 local nextBreath=0
 function act.update(dt)
  local now=os.clock()
  drape(now)
  litter(now,dt)
  if now>=nextBreath then
   nextBreath=now+.1
   breathe(now)
  end
 end
 function act.rest()
  for _,c in curtains do
   if c.moving then c.part.CFrame=c.home end
   c.moving,c.wanted=false,false
  end
  tug.curtain=nil
  for i=#papers,1,-1 do leave(i) end
  for p in lungs do stopBreathing(p) end
  act.stats.Curtains,act.stats.Papers,act.stats.Breaths=0,0,0
 end
 return act
end
return Wind
