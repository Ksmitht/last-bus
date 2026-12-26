-- All lamp power (including outages) belongs to the server. Only shade the fixture here.
local Lighting=game:GetService("Lighting")
local Tags=game:GetService("CollectionService")
local Run=game:GetService("RunService")
local me=game:GetService("Players").LocalPlayer
local night=game:GetService("ReplicatedStorage"):WaitForChild("Night")
local rng=Random.new()
local focus=Lighting:WaitForChild("Night focus")
local bloom=Lighting:WaitForChild("Lamp halos")
local atmosphere=Lighting:WaitForChild("Valley mist")
local film=Instance.new("ScreenGui")
film.Name="Film"
film.DisplayOrder=-5
film.IgnoreGuiInset=true
film.ResetOnSpawn=false
film.Parent=me:WaitForChild("PlayerGui")
local function overlay(name,texture,transparency)
 local image=Instance.new("ImageLabel")
 image.Name=name
 image.Image="rbxasset://textures/"..texture
 image.ImageTransparency=transparency
 image.BackgroundTransparency=1
 image.Size=UDim2.fromScale(1,1)
 image.Parent=film
 return image
end
local grain=overlay("Grain","noise.dds",.968)
grain.ScaleType=Enum.ScaleType.Tile
grain.TileSize=UDim2.fromOffset(62,62)
grain.Size=UDim2.new(1,64,1,64)
local vignette=overlay("Falloff","loading/loadingvignette.png",.76)

-- Imports are local cosmetics. Wait for the mesh to be resident before
-- concealing the native silhouette. Far trees use the inexpensive crown.
local storage=game:GetService("ReplicatedStorage")
local prototypes=storage:WaitForChild("ValleyArt")
local ids=require(storage:WaitForChild("AssetIds"))
local ready: {[string]:any}={}
local models={}
local function prepare(mesh)
 if not mesh:IsA("MeshPart") and mesh.Name~="Fieldstone" then return end
 if prototypes:GetAttribute("Size"..mesh.Name) then return end
 if mesh.Name=="Fieldstone" then
  for _,suffix in {"Color","Normal","Roughness"} do
   if not rawget(ids,"Fieldstone"..suffix) then return end
  end
 elseif mesh.Name:sub(1,5)=="Stone" and not rawget(ids,mesh.Name) then return end
 local ok,resident=pcall(function()
  local good=true
  game:GetService("ContentProvider"):PreloadAsync({mesh},function(_,status)
   if status~=Enum.AssetFetchStatus.Success then good=false end
  end)
  return good
 end)
 if ok and resident then ready[mesh.Name]=mesh end
end
prototypes.ChildAdded:Connect(prepare)
for _,prototype in prototypes:GetChildren() do task.spawn(prepare,prototype) end
local finishes=prototypes:WaitForChild("Finishes")
finishes.ChildAdded:Connect(prepare)
for _,finish in finishes:GetChildren() do task.spawn(prepare,finish) end
local function watch(model)
 local fit=model:GetAttribute("Fit")
 if not fit then return end
 models[model]={fit=fit,pine=string.sub(model.Name,1,6)=="Spruce"}
end
Tags:GetInstanceAddedSignal("ValleyMesh"):Connect(watch)
Tags:GetInstanceRemovedSignal("ValleyMesh"):Connect(function(model)
 local item=models[model]
 if item and item.mesh then item.mesh:Destroy() end
 models[model]=nil
end)
for _,model in Tags:GetTagged("ValleyMesh") do watch(model) end
-- Replace shutters only after every required module and the atlas arrive.
-- The original walls, opening trims and glass stay intact behind the relief.
local lots={}
local function watchStone(kit)
 lots[kit]={origin=kit:GetAttribute("Origin"),trim={}}
end
local function clearStone(item)
 if item.layer then
  item.layer:Destroy()
  item.layer=nil
 end
 for p,offset in item.trim do
  if p.Parent then
   if typeof(offset)=="CFrame" then p.CFrame=offset else p.LocalTransparencyModifier=offset end
  end
 end
 table.clear(item.trim)
end
Tags:GetInstanceAddedSignal("Masonry"):Connect(watchStone)
Tags:GetInstanceRemovedSignal("Masonry"):Connect(function(kit)
 if lots[kit] then
  clearStone(lots[kit])
  lots[kit]=nil
 end
end)
for _,kit in Tags:GetTagged("Masonry") do watchStone(kit) end
local function dress(kit,item)
 local stamps=kit:GetChildren()
 for _,stamp in stamps do if not ready[stamp.Name] then return end end
 local layer=Instance.new("Folder")
 layer.Name="Stonework"
 for _,stamp in stamps do
  local p=ready[stamp.Name]:Clone()
  p.Size=stamp:GetAttribute("Size")
  p.CFrame=stamp:GetAttribute("At")
  local finish=ready.Fieldstone:Clone()
  finish.Color=kit:GetAttribute("Tone")
  finish.Parent=p
  p.CastShadow=true
  p.Parent=layer
 end
 for _,p in kit.Parent:GetChildren() do
  if p.Name=="Shutter" or p.Name=="Drip cap" or p.Name=="Corner board" or p.Name=="Quoin" then
   item.trim[p]=p.LocalTransparencyModifier
   p.LocalTransparencyModifier=1
  elseif p.Name=="Fuse guide" or p.Name=="Mount" or p.Name=="Back number" then
   item.trim[p]=p.CFrame
   local side=math.sign(item.origin:PointToObjectSpace(p.Position).Z)
   p.CFrame-=item.origin.LookVector*(side*.57)
  end
 end
 item.layer=layer
 layer.Parent=kit.Parent
end
local nextVisit=0
local function detail(eye,low,t)
 if t<nextVisit then return end
 nextVisit=t+.45
 if ready.Fieldstone then
  for kit,item in lots do
   local range=low and 82 or 148
   local distance=(item.origin.Position-eye).Magnitude
   if kit.Parent and distance<range and not item.layer then dress(kit,item)
   elseif item.layer and distance>range+24 then clearStone(item) end
  end
 end
 for model,item in models do
  local asset=ready[model.Name]
  if not asset or not model.Parent then continue end
  local distance=(item.fit.Position-eye).Magnitude
  local range=(item.pine and 134 or 195)*(low and .57 or 1)
  local show=distance<range+(item.mesh and 25 or 0)
  if show and not item.mesh then
   local instance=asset:Clone()
   instance.Name="Exterior"
   instance.CFrame=item.fit
   instance.Size=model:GetAttribute("Bounds")
   instance.Color=model:GetAttribute("Finish")
   instance.Material=item.pine and Enum.Material.LeafyGrass or Enum.Material.Metal
   instance.CastShadow=true
   instance.Parent=model
   item.mesh=instance
   for _,p in model:GetChildren() do
    if p:IsA("BasePart") and p~=instance then p.LocalTransparencyModifier=1 end
   end
  elseif not show and item.mesh then
   item.mesh:Destroy()
   item.mesh=nil
   for _,p in model:GetChildren() do if p:IsA("BasePart") then p.LocalTransparencyModifier=0 end end
  end
 end
end

-- Separate from the server weather grade so a weather roll preserves the slider.
local grade=Instance.new("ColorCorrectionEffect")
grade.Name="Night exposure"
grade.Parent=Lighting
local white=Color3.new(1,1,1)
local warning=Color3.fromRGB(255,193,172)
-- Preserve the current weather roll, including a new roll replicated during
-- a role change. Only restore properties still carrying our local override.
local cold=Color3.fromRGB(203,229,255)
local overrides={
 Ambient=Color3.fromRGB(78,91,110),
 OutdoorAmbient=Color3.fromRGB(98,116,140),
 FogColor=Color3.fromRGB(76,97,119),
}
local saved={}
local function moonlight(on)
 for key,value in overrides do
  local current=Lighting[key]
  if on then
   if not saved[key] or current~=value then saved[key]=current end
   if current~=value then Lighting[key]=value end
  elseif saved[key] then
   if current==value then Lighting[key]=saved[key] end
   saved[key]=nil
  end
 end
end
local fixtures={}
local dull=Color3.fromRGB(55,54,50)
local function register(part)
 if fixtures[part] or not part:IsA("BasePart") then return end
 local source=part:FindFirstChildWhichIsA("Light") or part:WaitForChild("Glow",5)
 if not source or fixtures[part] or not part:IsDescendantOf(workspace) or not Tags:HasTag(part,"Lamp") then return end
 local item={light=source,output=source.Brightness,color=part.Color,trim={},power=source.Enabled and 1 or 0}
 for _,obj in part:GetChildren() do
  if obj.Name=="Marquee" then table.insert(item.trim,obj) end
 end
 fixtures[part]=item
end
Tags:GetInstanceAddedSignal("Lamp"):Connect(register)
Tags:GetInstanceRemovedSignal("Lamp"):Connect(function(part)
 local item=fixtures[part]
 if item and item.tail then item.tail:Destroy() end
 fixtures[part]=nil
end)
for _,part in Tags:GetTagged("Lamp") do register(part) end

local function shade(p,item,on)
 if item.on==on then return end
 item.on=on
 if p.Name=="Mast beacon" then return end
 if p.Name=="Fascia" then
  local lettering=p:FindFirstChildOfClass("SurfaceGui")
  if lettering then lettering.LightInfluence=on and .09 or .95 end
  for _,bulb in item.trim do bulb.Material=on and Enum.Material.Neon or Enum.Material.Glass end
 else
  p.Material=on and Enum.Material.Neon or Enum.Material.Glass
  p.Color=on and item.color or dull
 end
end


-- Never write Enabled on a server fixture. When power cuts, the old light
-- disappears at once, so briefly supply just its fading output locally.
local function fadePower(p,item,soft,dt,d)
 local light=item.light
 local target=light.Enabled and 1 or 0
 if soft and d<105 and item.power~=target then
  if target==0 and not item.tail and not (p.Parent.Name=="Last Bus" and night:GetAttribute("Phase")=="Intro") then
   local tail=light:Clone()
   tail.Name="Afterglow"
   tail.Enabled=true
   tail.Parent=p
   item.tail=tail
  end
  item.power+=math.clamp(target-item.power,-dt/1.05,dt/1.05)
 else
  item.power=target
 end
 if item.tail and (item.power<=0 or light.Enabled) then item.tail:Destroy(); item.tail=nil end
 return item.power
end

-- Trace the mirrored lamp direction against the local puddle tangent.
-- Only the nearest highlights need a visibility ray. Surface normals and
-- the real light's level drive each stretched reflection, including cuts.
local highlights={}
local reject=RaycastParams.new()
reject.RespectCanCollide=true
local mirrored={} -- fixtures close enough to show in a puddle, from the last pass
local function specular(eye,low)
 local used=0
 local moon=Lighting:GetMoonDirection()
 if not low then
  for _,p in Tags:GetTagged("Puddle") do
   local dir=eye-p.Position
   local range=dir.Magnitude
   if range>49 or range<1 then continue end
   local n=p.CFrame.UpVector
   local reflected=n*(2*dir.Unit:Dot(n))-dir.Unit
   local intensity=math.max(0,reflected:Dot(moon))^14*.28
   local tint=Color3.fromRGB(144,179,209)
   local target
   for lamp,item in mirrored do
    if not item.on or not lamp.Parent then continue end
    local delta=lamp.Position-p.Position
    if delta.Magnitude>43 or delta.Y<2 then continue end
    local incidence=math.max(0,reflected:Dot(delta.Unit))^17
    local strength=math.min(1,item.power*item.output*.52)*incidence
    if strength>intensity then
     intensity=strength
     tint=item.light.Color
     target=delta
    end
   end
   if intensity<.05 then continue end
   if target and workspace:Raycast(p.Position+n*.15,target*.94,reject) then continue end
   used+=1
   local line=highlights[used]
   if not line then
    line=Instance.new("Part")
    line.Name="Reflected light"
    line.Anchored=true
    line.CanCollide=false
    line.CanQuery=false
    line.CanTouch=false
    line.CastShadow=false
    line.Shape=Enum.PartType.Ball
    line.Material=Enum.Material.Neon
    highlights[used]=line
   end
   local width=p.Size.X*.19
   local length=p.Size.Z*(.32+.47*intensity)
   line.Size=Vector3.new(width,.024,length)
   local shift=math.clamp(p.CFrame.RightVector:Dot(reflected),-.75,.75)*p.Size.X*.21
   line.CFrame=p.CFrame*CFrame.new(shift,.034,0)
   line.Color=tint
   line.Transparency=1-.71*intensity*math.clamp((49-range)/14,0,1)
   line.Parent=workspace
   if used>=9 then break end
  end
 end
 for j=used+1,#highlights do highlights[j].Parent=nil end
end

local nextGrain,accum,closing=0,0,0
local nextDip,softDip,alarm=0,1,0
local wasHunter=false
local under=false
local function frame(dt)
 local cam=workspace.CurrentCamera
 if not cam then return end
 local t=os.clock()
 local low=me:GetAttribute("LowQuality")==true
 local soft=me:GetAttribute("ReduceFlicker")==true
 if not soft and t>=nextGrain then
  nextGrain=t+(low and .15 or .053)
  grain.Position=UDim2.fromOffset(-rng:NextInteger(0,62),-rng:NextInteger(0,62))
 end
 accum+=dt
 if accum<(low and .1 or .066) then return end
 dt=accum
 accum=0
 local phase=me:GetAttribute("InDepot") and "Lobby" or night:GetAttribute("Phase")
 local hunter=phase=="Night" and night:GetAttribute("Mode")=="Hunter" and me:GetAttribute("Role")=="Keeper"
 moonlight(hunter)
 focus.Enabled=not low and not hunter
 bloom.Intensity=low and .12 or .23
 vignette.Visible=not low
 vignette.ImageTransparency=hunter and .9 or .76
 grain.ImageTransparency=(low or hunter) and .987 or .968

 local eye=cam.CFrame.Position
 local town=workspace:FindFirstChild("Briar Glen")
 local marks=town and town:FindFirstChild("Marks")
 local token=workspace:FindFirstChild("Presence") or (marks and marks:FindFirstChild("Presence"))
 local mode=token and token:GetAttribute("Mode")
 local active=mode and mode~="Quiet" and me:GetAttribute("Role")~="Keeper"
 local distance=active and (eye-token.Position).Magnitude or math.huge
 local near=math.clamp((57-distance)/32,0,1)
 closing+=(near-closing)*(1-math.exp(-dt*(near>closing and 3.4 or 1.55)))
 -- Roblox ignores FogStart/End while an Atmosphere is in Lighting. Keep atmospheric
 -- scattering for the lobby and use measured draw distances for the playable night.
 local playing=phase=="Night" or phase=="Intro"
 local climax=phase=="Night" and night:GetAttribute("Climax")==true
 local hard=playing and night:GetAttribute("Difficulty")=="Nightmare"
 local thick=playing and night:GetAttribute("Modifier")=="ThickFog"
 local stop=marks and marks:FindFirstChild("BusStop")
 local approach=stop and math.clamp((142-(stop.Position-eye).Magnitude)/68,0,1) or 0
 alarm+=math.clamp((climax and 1 or 0)-alarm,-dt*.8,dt*.8)
 local pulse=alarm*(soft and (.25+.11*math.sin(t*1.35)) or (.46+.38*math.sin(t*3.8)))
 local adjustment=math.clamp((me:GetAttribute("Brightness") or .5)*2-1,-1,1)
 local weather=night:GetAttribute("Weather")
 -- Counter part of Midnight film's desaturation so the survivor highlights
 -- retain their amber colour against the blue ambient light.
 grade.Saturation=hunter and .16 or 0
 if hunter then
  grade.Brightness=.045+adjustment*.03
  grade.Contrast=-.108
  grade.TintColor=cold
  Lighting.ExposureCompensation=.45+adjustment*.29
 else
  grade.Brightness=adjustment*(adjustment<0 and .034 or .085)+pulse*.024
  grade.Contrast=-adjustment*.056
  grade.TintColor=white:Lerp(warning,pulse)
  Lighting.ExposureCompensation=-.42+(weather=="Fog" and .1 or 0)+adjustment*.38-(hard and .08 or 0)
 end
 local parent=playing and script or Lighting
 if atmosphere.Parent~=parent then atmosphere.Parent=parent end
 local waves=4.6*math.sin(t*.27+eye.X*.024)+3.1*math.sin(t*.49+eye.Z*.033)
 local horizon=92+waves-(weather=="Fog" and 9 or weather=="Rain" and 4 or 0)
 if mode=="Glimpse" and distance<117 then
  -- A gap in the mist lets the silhouette read at the far end of its spawn range.
  horizon=math.max(horizon,distance+18)
 end
 local scale=(thick and .6 or 1)*(hard and .94 or 1)
 -- The view opens above the low mist when looking into the canopy.
 local skyline=math.clamp((cam.CFrame.LookVector.Y-.07)*3,0,1)
 horizon+=skyline*skyline*(weather=="Fog" and 110 or 325)
 local wanted=(horizon+(45+waves*.36-horizon)*closing+approach*alarm*29)*scale
 if playing and night:GetAttribute("Map")=="Floodplain" then wanted*=.91 end
 if playing and night:GetAttribute("RegionEvent")=="Heavy Fog" then wanted=math.min(wanted,math.max(36,wanted*.53),56) end
 if hunter then
  Lighting.FogStart=64
  Lighting.FogEnd=286+waves
 else
  if wasHunter then Lighting.FogEnd=wanted end
  Lighting.FogStart=(8-closing*5)*scale
  Lighting.FogEnd+=(wanted-Lighting.FogEnd)*(1-math.exp(-dt*(mode=="Glimpse" and 9 or 4)))
 end
 wasHunter=hunter

 -- From the Lower Line no street lamp, puddle or tree can be seen. Pick them all up again on the way out,
 -- without playing the fades you missed.
 if eye.Y< -100 then
  if not under then specular(eye,true) end
  under=true
  return
 end
 local back=under
 under=false
 local dip=1
 if soft then
  if t>=nextDip then
   nextDip=t+.35
   local want=distance<40 and .81+.07*math.sin(t*1.65) or 1
   softDip+=math.clamp(want-softDip,-.08,.08)
  end
  dip=softDip
 elseif distance<40 then
  dip=rng:NextNumber()<.26 and .035 or rng:NextNumber(.52,.96)
 end
 table.clear(mirrored)
 for p,item in fixtures do
  local light=item.light
  if not p.Parent or light.Parent~=p then continue end
  local d=(p.Position-eye).Magnitude
  if d<92 then mirrored[p]=item end -- 49 to the puddle and 43 on to the lamp
  local gain=fadePower(p,item,soft and not back,dt,d)
  if low then gain*=math.clamp((77-d)/18,0,1) end
  if d<46 then gain*=dip end
  if p.Parent.Name=="Last Bus" and p.Name=="Light" then
   gain*=1+alarm*1.75
   light.Range=13+alarm*19
  end
  local output=if soft or light.Enabled then gain else 1
  if output~=item.gain then
   light.Brightness=item.output*output
   item.gain=output
  end
  if item.tail then item.tail.Brightness=item.output*gain end
  shade(p,item,gain>.12)
  if p.Name~="Mast beacon" and p.Name~="Fascia" and item.on and item.colorPower~=item.power then
   item.colorPower=item.power
   p.Color=dull:Lerp(item.color,item.power)
  end
 end
 detail(eye,low,t)
 specular(eye,low)
end
Run.Heartbeat:Connect(frame)
