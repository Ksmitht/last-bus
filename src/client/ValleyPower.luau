-- What the current brings back, one building at a time (used by ValleyLife). town.Details holds ShopLight (the tube above
-- a storefront), VendGlow (the front of a vending machine) and Secret (writing nobody can see in the dark), each with
-- its Circuit. The fridges of town.Searchables hum as well. The server only knows districts and lamps; here every fixture
-- follows the lamps closest to it, so it joins in when their turn comes and dies with them in a blackout.
local Tags=game:GetService("CollectionService")
local Power={}

-- item: pos, circuit. True while the current is on there.
function Power.fed(item,env,now)
 if env.night:GetAttribute("RegionEvent")=="Blackout" then return false end
 if not item.feed or now>=item.refeed then
  item.refeed=now+3+env.rng:NextNumber()
  local near={}
  if (item.pos-env.eye).Magnitude<130 then
   for _,lamp in Tags:GetTagged("Lamp") do
    if lamp:GetAttribute("Circuit")~=item.circuit or lamp.Name=="Mast beacon" or not lamp:IsDescendantOf(workspace) then continue end
    local d=(lamp.Position-item.pos).Magnitude
    if d<55 then table.insert(near,{lamp=lamp,d=d}) end
   end
   table.sort(near,function(a,b) return a.d<b.d end)
  end
  item.feed={}
  for i=1,math.min(3,#near) do item.feed[i]=near[i].lamp end
 end
 local known=false
 for _,lamp in item.feed do
  local light=lamp.Parent and lamp:FindFirstChild("Glow")
  -- Low quality switches far lamps off on this client. Those say nothing about the current.
  if not light or (env.low and (lamp.Position-env.eye).Magnitude>74) then continue end
  if light.Enabled then return true end
  known=true
 end
 return not known and env.night:GetAttribute("Lit"..item.circuit)==true
end

local DULL=Color3.fromRGB(38,42,44)
local GLOW={ShopLight={range=20,brightness=1.3,offset=Vector3.new(0,-.7,1.3)},VendGlow={range=11,brightness=1.1,offset=Vector3.zero}}
local HUM={ -- gain, speed, reach, caption
 Fridge={.34,.6,20,"A refrigerator hums"},
 VendGlow={.5,.82,24,"A vending machine hums"},
 ShopLight={.2,1.35,30,"A sign buzzes"},
}
local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
-- A cold tube catches, drops out once and then holds.
local function tube(x)
 if x<.2 then return x*3 end
 if x<.4 then return .1 end
 return .1+.9*ease((x-.4)/.6)
end

function Power.start(env)
 local act={rate=1/20,stats={Signs=0,Secrets=0,Hums=0,SignLights=0}}
 local items={}
 local function neon(item,glow)
  local on=glow>.05
  if on~=item.on then
   item.on=on
   item.part.Material=on and Enum.Material.Neon or Enum.Material.Glass
   for _,o in item.part:GetChildren() do
    if not o:IsA("SurfaceGui") then continue end
    item.built[o]=item.built[o] or o.LightInfluence
    o.LightInfluence=on and .08 or item.built[o]
   end
  end
  item.part.Color=DULL:Lerp(item.color,glow)
 end
 -- Fades a hidden thing in, whatever it is made of. built remembers how solid every piece was.
 local function veil(item,o,property,glow)
  local built=item.built[o] or {}
  item.built[o]=built
  if built[property]==nil then built[property]=o[property] end
  o[property]=1-(1-built[property])*glow
 end
 local function unveil(item,glow)
  item.part.LocalTransparencyModifier=1-glow
  for _,o in item.part:GetDescendants() do
   if o:IsA("SurfaceGui") then o.Enabled=glow>.01
   elseif o:IsA("GuiObject") then
    veil(item,o,"BackgroundTransparency",glow)
    if o:IsA("TextLabel") then
     veil(item,o,"TextTransparency",glow)
     veil(item,o,"TextStrokeTransparency",glow)
    elseif o:IsA("ImageLabel") then veil(item,o,"ImageTransparency",glow) end
   elseif o:IsA("UIStroke") or o:IsA("Decal") then veil(item,o,"Transparency",glow)
   elseif o:IsA("BasePart") then o.LocalTransparencyModifier=1-glow end
  end
 end
 local paint={ShopLight=neon,VendGlow=neon,Secret=unveil}
 local function add(kind,part,circuit)
  local p=part.Position
  local item={kind=kind,part=part,pos=p,circuit=circuit,color=part.Color,built={},level=0,glow=0,
   seed=math.floor(math.abs(p.X)*7+math.abs(p.Z)*13+p.Y)}
  items[part]=item
  if not paint[kind] then return end
  paint[kind](item,0)
  -- The lettering can arrive after its part.
  part.DescendantAdded:Connect(function() item.glow=nil end)
 end
 local function drop(part)
  local item=items[part]
  if not item then return end
  if item.lamp then item.lamp:Destroy() end
  if item.hum then item.hum.stop() end
  items[part]=nil
 end
 task.spawn(function()
  local details=env.town:WaitForChild("Details",60)
  if not details then return end
  local function watch(p)
   local circuit=p:GetAttribute("Circuit")
   if paint[p.Name] and p:IsA("BasePart") and circuit and not items[p] then add(p.Name,p,circuit) end
  end
  details.ChildAdded:Connect(watch)
  details.ChildRemoved:Connect(drop)
  for _,p in details:GetChildren() do watch(p) end
 end)
 task.spawn(function()
  local cases=env.town:WaitForChild("Searchables",60)
  if not cases then return end
  local function watch(m)
   if m:GetAttribute("Kind")~="Fridge" then return end
   local case=m:WaitForChild("Case",10)
   local site=tostring(m:GetAttribute("Site"))
   if case then add("Fridge",case,site:find("Willow") and 3 or site:find("Juniper") and 2 or 1) end
  end
  cases.ChildAdded:Connect(watch)
  for _,m in cases:GetChildren() do task.spawn(watch,m) end
 end)

 local function unlight(item)
  if item.lamp then item.lamp:Destroy() end
  item.lamp=nil
 end
 local nextRank=0
 -- Only the closest few get a real light and a sound.
 local function rank()
  local bright,loud={}, {}
  for _,item in items do
   local d=(item.pos-env.eye).Magnitude
   item.lit,item.heard=false,false
   if GLOW[item.kind] and item.level>0 and d<95 then table.insert(bright,{item,d}) end
   local hum=HUM[item.kind]
   if hum and item.level>.5 and d<hum[3] then table.insert(loud,{item,d}) end
  end
  local function nearer(a,b) return a[2]<b[2] end
  table.sort(bright,nearer)
  table.sort(loud,nearer)
  for i=1,math.min(#bright,env.low and 2 or 4) do bright[i][1].lit=true end
  for i=1,math.min(#loud,env.low and 1 or 3) do loud[i][1].heard=true end
  act.stats.SignLights=math.min(#bright,env.low and 2 or 4)
 end
 local function illuminate(item)
  local spec=GLOW[item.kind]
  if not item.lit or not spec then
   unlight(item)
   return
  end
  if not item.lamp then
   item.lamp=env.point("Sign light",item.part.CFrame*CFrame.new(spec.offset))
   local bulb=Instance.new("PointLight")
   bulb.Color=item.color
   bulb.Range=spec.range
   bulb.Shadows=false
   bulb.Parent=item.lamp
  end
  item.lamp.PointLight.Brightness=spec.brightness*(item.glow or 0)
 end
 function act.update(dt)
  -- Nothing of this can be seen or heard from the Lower Line. It carries on where it was when you come up.
  if env.eye.Y< -100 then return end
  local now=os.clock()
  if now>=nextRank then
   nextRank=now+.4
   rank()
  end
  local signs,secrets,hums=0,0,0
  for _,item in items do
   local secret=item.kind=="Secret"
   if Power.fed(item,env,now) then
    item.after=item.after or now+env.rng:NextNumber(.1,.6)+(secret and .7 or 0)
    if now>=item.after then item.level=math.min(1,item.level+dt/(secret and 2.4 or 1.1)) end
   else
    item.after=nil
    item.level=math.max(0,item.level-dt/(env.gentle and .8 or .14))
   end
   local glow=(secret or env.gentle) and ease(item.level) or tube(item.level)
   -- One sign in five has a tired transformer.
   if item.kind=="ShopLight" and item.seed%5==0 and not env.gentle then glow*=1-.45*math.max(0,math.noise(now*1.3,item.seed)) end
   if paint[item.kind] and (not item.glow or math.abs(glow-item.glow)>.004) then
    item.glow=glow
    paint[item.kind](item,glow)
   end
   illuminate(item)
   local spec=HUM[item.kind]
   -- A fridge's motor rests now and then. The silence is worse.
   local running=item.heard and (item.kind~="Fridge" or (now+item.seed)%54<41)
   if running and not item.hum then
    item.hum=env.loop("Hum",item.pos,spec[1],spec[2],spec[3])
    if item.hum then env.caption(spec[4],item.pos,120) end
   end
   if item.hum and not item.hum.fade(running and item.level or 0,dt) then
    item.hum.stop()
    item.hum=nil
   end
   if item.hum then hums+=1 end
   if item.level>.5 then
    if secret then secrets+=1 elseif paint[item.kind] then signs+=1 end
   end
  end
  act.stats.Signs,act.stats.Secrets,act.stats.Hums=signs,secrets,hums
 end
 function act.rest()
  for _,item in items do
   unlight(item)
   if item.hum then item.hum.stop() end
   item.hum,item.after,item.feed=nil,nil,nil
   item.level,item.glow,item.lit,item.heard=0,0,false,false
   if paint[item.kind] then paint[item.kind](item,0) end
  end
  for name in act.stats do act.stats[name]=0 end
 end
 return act
end
return Power
