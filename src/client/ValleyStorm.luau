-- Lightning (used by ValleyLife). In the rain it strikes every 15-30 s, with thunder; on clear and foggy nights there is
-- the odd silent flash behind the hills. The times come from the server clock, so the whole group sees the same strike.
-- The flash lights up the mist, and for a moment you see who has been standing in it. Those figures are only in your eyes:
-- each player has their own, they never come close, and they stay away while he is hunting.
-- A strike is one soft flash and one weaker echo (never more than two in a second). With Reduce flicker or reduced motion
-- it is a single slow swell at less than half the strength.
local Lighting=game:GetService("Lighting")
local SoundService=game:GetService("SoundService")
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local Score=require(Storage:WaitForChild("Score"))
local Land=require(Storage:WaitForChild("Land"))
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local V=Vector3.new
local FLAT=V(1,0,1)
local ECHO=.3 -- seconds from the flash to its echo
-- One slot can hold one strike: slot length (s), chance, strength, thunder gain
local SKIES={Rain={24,.85,1,.8},Clear={75,.5,.5,0},Fog={75,.5,.55,0}}
local GLARE={FogColor=Color3.fromRGB(150,170,198),OutdoorAmbient=Color3.fromRGB(104,122,152)}
local Storm={}

function Storm.start(env)
 local act={rate=0,stats={Strikes=0,Flash=0,Figures=0}}
 local grade=Instance.new("ColorCorrectionEffect")
 grade.Name="Lightning"
 grade.Enabled=false
 grade.Parent=Lighting
 -- The weather owns these. Hold the current value under the flash and hand it back afterwards, unless the weather
 -- changed it in the meantime.
 local held={}
 local function glare(level)
  for key,goal in GLARE do
   local current=Lighting[key]
   local h=held[key]
   if level<=0 then
    if h and current==h.set then Lighting[key]=h.base end
    held[key]=nil
    continue
   end
   if not h then
    h={base=current}
    held[key]=h
   elseif current~=h.set then h.base=current end
   Lighting[key]=h.base:Lerp(goal,level)
   h.set=Lighting[key]
  end
 end

 -- Figures ----------------------------------------------------------------------------------------------------
 local stage
 local cast={}
 local function actor(i)
  if cast[i] then return cast[i] end
  local source=Stagecraft.template("Shadow")
  if not source then return nil end
  stage=stage or Stagecraft.new("Valley figures")
  local figure=stage:figure(source)
  local ink=Instance.new("Highlight") -- keeps the outline black in bright mist
  ink.FillColor=Color3.fromRGB(4,7,10)
  ink.FillTransparency=.12
  ink.OutlineTransparency=1
  ink.DepthMode=Enum.HighlightDepthMode.Occluded
  ink.Parent=figure.model
  figure.show(false)
  cast[i]=figure
  return figure
 end
 local function hide()
  for _,figure in cast do figure.show(false) end
  act.stats.Figures=0
 end
 local function hunted()
  local marks=env.town:FindFirstChild("Marks")
  local token=(marks and marks:FindFirstChild("Presence")) or workspace:FindFirstChild("Presence")
  local mode=token and token:GetAttribute("Mode")
  return mode~=nil and mode~="Quiet" and mode~="Patrol"
 end
 -- Feet position at x, z if somebody could stand there in the open and be seen from here.
 local function footing(x,z)
  local level=Land.height(x,z)
  local hit=env.ground(x,z,level)
  if not hit or hit.Normal.Y<.8 or math.abs(hit.Position.Y-level)>2.5 then return nil end
  local feet=hit.Position
  if Land.inWater(feet+V(0,3,0))>0 or not env.open(feet+V(0,1,0)) then return nil end
  for _,p in Players:GetPlayers() do
   local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
   if root and (root.Position-feet).Magnitude<24 then return nil end
  end
  local chest=feet+V(0,5,0)
  if workspace:Raycast(env.eye,chest-env.eye,env.rays) then return nil end
  return feet
 end
 local function place()
  local ahead=env.look*FLAT
  if ahead.Magnitude<.1 then return nil end
  local yaw=math.atan2(ahead.X,ahead.Z)
  local far=math.min(76,Lighting.FogEnd*.84)
  for _=1,14 do
   local a=yaw+env.rng:NextNumber(-.55,.55)
   local d=env.rng:NextNumber(math.min(44,far-8),far)
   local dir=V(math.sin(a),0,math.cos(a))
   local at=env.eye+dir*d
   local feet=footing(at.X,at.Z)
   if not feet then continue end
   local spots={feet}
   local side=V(dir.Z,0,-dir.X)
   for i=2,env.low and 1 or env.rng:NextInteger(1,3) do
    local q=feet+side*(i==2 and 1 or -1)*env.rng:NextNumber(4,7)+dir*env.rng:NextNumber(-3,3)
    table.insert(spots,footing(q.X,q.Z))
   end
   return spots,dir
  end
  return nil
 end
 local function show(spots)
  for i,feet in spots do
   local figure=actor(i)
   if not figure then break end
   local to=(env.eye-feet)*FLAT
   figure.pose(CFrame.lookAt(feet,feet+to),{RightArm=.04*i,LeftArm=-.03*i})
   figure.show(true)
   act.stats.Figures=i
  end
 end

 local function thunder(gain,delay)
  task.delay(delay,function()
   if not env.live then return end
   env.caption("Thunder",nil,5)
   for i,layer in {{1,.5,0},{.6,.36,.42}} do
    task.delay(layer[3],function()
     local s=Score.make("Boom",SoundService,gain*layer[1],layer[2]*(.93+math.random()*.14))
     if not s then return end
     local room=Instance.new("ReverbSoundEffect")
     room.DecayTime=5
     room.WetLevel=-2
     room.DryLevel=-4
     room.Parent=s
     s:Play()
     task.delay(2.6+i,function()
      if not s.Parent then return end
      Tween:Create(s,TweenInfo.new(1.4),{Volume=0}):Play()
      task.delay(1.5,function() s:Destroy() end)
     end)
    end)
   end
  end)
 end

 -- Strikes ----------------------------------------------------------------------------------------------------
 local strike
 local lastSlot
 local function hunter() return env.night:GetAttribute("Mode")=="Hunter" and env.me:GetAttribute("Role")=="Keeper" end
 local function hit(power,gain,sure)
  strike={at=os.clock(),power=power,gentle=env.gentle}
  act.stats.Strikes+=1
  if gain>0 then thunder(gain,env.rng:NextNumber(.9,3.2)) end
  if not env.outside or hunter() or (not sure and (env.rng:NextNumber()>.62 or hunted() or env.night:GetAttribute("Climax"))) then return end
  local spots,dir=place()
  if not spots then return end
  strike.spots=spots
  -- Sometimes the echo shows the first of them again, closer.
  if env.rng:NextNumber()<.4 then
   local q=spots[1]-dir*env.rng:NextNumber(9,14)
   local feet=footing(q.X,q.Z)
   strike.closer=feet and {feet} or nil
  end
 end
 env.folder:GetAttributeChangedSignal("Strike"):Connect(function()
  if env.folder:GetAttribute("Strike")~=true then return end
  env.folder:SetAttribute("Strike",nil)
  if env.live and not strike then hit(1,SKIES.Rain[4],true) end
 end)
 local function level(t,gentle)
  if gentle then
   local x,y=math.clamp(t/.45,0,1),math.clamp((t-.45)/1.2,0,1)
   return .42*x*x*(3-2*x)*(1-y*y*(3-2*y)),1.65
  end
  local first=math.min(1,t/.045)*math.exp(-math.max(0,t-.09)/.085)
  local echo=t>ECHO and .62*math.min(1,(t-ECHO)/.05)*math.exp(-math.max(0,t-ECHO-.07)/.2) or 0
  return math.max(first,echo),1.5
 end
 local function dark()
  strike=nil
  hide()
  glare(0)
  grade.Enabled=false
  act.stats.Flash=0
 end
 function act.update()
  if strike then
   local t=os.clock()-strike.at
   local x,ends=level(t,strike.gentle)
   if t>=ends then
    dark()
    return
   end
   x*=strike.power
   -- Under a roof it comes through the windows. The cellar and the attic room are built far below the town and have none.
   local sky=env.outside and 1 or env.eye.Y<-15 and 0 or .3
   -- The Night Caller player has their own sight (Graphics sets the same colours every frame).
   if not hunter() then glare(math.max(.001,x*sky*.85)) end
   grade.Enabled=true
   grade.Brightness=.12*x*sky
   grade.Contrast=.07*x*sky
   grade.TintColor=Color3.new(1,1,1):Lerp(Color3.fromRGB(214,228,255),x)
   act.stats.Flash=math.floor(x*sky*100)/100
   if strike.spots then
    local first=t<(strike.gentle and 1.15 or ECHO-.04)
    if first and strike.shown~=1 then
     strike.shown=1
     show(strike.spots)
    elseif not first and strike.shown==1 then
     strike.shown=2
     hide()
    elseif not strike.gentle and strike.closer and strike.shown==2 and t>=ECHO then
     strike.shown=3
     show(strike.closer)
    elseif strike.shown==3 and t>ECHO+.4 then
     strike.shown=4
     hide()
    end
   end
   return
  end
  local sky=SKIES[env.night:GetAttribute("Weather")]
  if not sky then return end
  local now=workspace:GetServerTimeNow()
  local slot=math.floor(now/sky[1])
  if slot==lastSlot then return end
  local r=Random.new(slot)
  r:NextNumber()
  if r:NextNumber()>sky[2] then
   lastSlot=slot
   return
  end
  local late=now-slot*sky[1]-r:NextNumber(2,sky[1]-6)
  if late<0 then return end
  lastSlot=slot
  if late<.5 then hit(sky[3]*r:NextNumber(.75,1),sky[4],false) end
 end
 function act.rest() dark() end
 return act
end
return Storm
