-- Client-only motion. The server owns the doors, prompts, grid, and character physics.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local Land=require(Storage:WaitForChild("Land"))
local Config=require(Storage:WaitForChild("Config"))
local V,C,rot=Vector3.new,CFrame.new,CFrame.Angles
local effects=Instance.new("Folder")
effects.Name="Local motion"
effects.Parent=workspace
local function near(pos,limit)
 local cam=workspace.CurrentCamera
 return cam and (cam.CFrame.Position-pos).Magnitude<limit
end
local function prop(name,size,color,cf,material)
 local p=Instance.new("Part")
 p.Name=name
 p.Size=size
 p.Color=color
 p.Material=material or Enum.Material.Metal
 p.CFrame=cf
 p.Anchored=true
 p.CanTouch=false
 p.CanQuery=false
 p.CanCollide=false
 p.CastShadow=false
 p.Parent=effects
 return p
end
local function burst(pos,kind,color,n)
 local dust=kind=="Dust"
 local spark=kind=="Sparks"
 local point=Instance.new("Attachment")
 point.Name=kind
 point.Parent=workspace.Terrain
 point.WorldPosition=pos
 local e=Instance.new("ParticleEmitter")
 e.Rate=0
 e.Texture="rbxasset://textures/particles/"..(dust and "smoke_main.dds" or "sparkles_main.dds")
 e.Color=ColorSequence.new(color)
 e.LightEmission=spark and .9 or .16
 e.LightInfluence=spark and 0 or .42
 e.Speed=dust and NumberRange.new(1,4) or NumberRange.new(4,11)
 e.Acceleration=V(0,dust and 1 or -32,0)
 e.SpreadAngle=Vector2.new(62,62)
 e.Lifetime=NumberRange.new(.27,dust and .73 or .52)
 e.Size=NumberSequence.new(dust and .55 or .105,dust and 1.56 or .034)
 e.Transparency=NumberSequence.new(dust and .69 or .16,1)
 if not dust then
  e.Squash=NumberSequence.new(-1.4)
  e.Orientation=Enum.ParticleOrientation.VelocityParallel
 end
 e.Parent=point
 e:Emit(me:GetAttribute("LowQuality") and math.ceil(n*.4) or n)
 Debris:AddItem(point,.86)
end
local function ease(t)
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
local active={}
local function cancel(part)
 if active[part] then
  local finish=active[part]
  active[part]=nil
  finish()
 end
end
local function animate(part,seconds,frame,restore)
 local start=os.clock()
 local connection
 active[part]=function()
  connection:Disconnect()
  restore()
 end
 connection=Run.RenderStepped:Connect(function()
  local t=os.clock()-start
  if t>=seconds or not part:IsDescendantOf(workspace) then cancel(part) else frame(t) end
 end)
 frame(0)
end
local dustColor=Color3.fromRGB(181,155,123)
local function swing(panel,open,locked)
 if not panel.Parent or not near(panel.Position,76) then return end
 cancel(panel)
 if locked then Score.rattle(panel) end
 -- Render the push and rebound relative to the live replicated hinge, never writing to its CFrame.
 local pieces={}
 for _,p in panel.Parent:GetChildren() do
  if not p:IsA("BasePart") then continue end
  local copy=prop("Door "..p.Name,p.Size,p.Color,p.CFrame,p.Material)
  copy.Shape=p.Shape
  copy.Transparency=p.Transparency
  pieces[p]={copy=copy,offset=panel.CFrame:ToObjectSpace(p.CFrame),alpha=p.LocalTransparencyModifier}
  p.LocalTransparencyModifier=1
 end
 local kicked=false
 animate(panel,locked and .42 or .84,function(t)
  local angle
  if locked then
   angle=.037*math.sin(t*52)*(1-t/.42)
  else
   local push=.023*math.sin(math.pi*math.min(t/.16,1))
   local u=math.clamp((t-.47)/.37,0,1)
   angle=(open and -1 or 1)*(push+.073*math.sin(u*math.pi*2)*(1-u))
   if not kicked and t>.53 then
    kicked=true
    burst(panel.CFrame*V(2.5,-4.26,0),"Dust",dustColor,6)
   end
  end
  local pivot=panel.CFrame*C(-3,0,0)*rot(0,angle,0)*C(3,0,0)
  for p,data in pieces do
   local dip=p.Name=="Handle" and -.14*math.sin(math.pi*math.min(t/.31,1)) or 0
   data.copy.CFrame=pivot*data.offset*C(0,dip,0)
  end
 end,function()
  for p,data in pieces do
   data.copy:Destroy()
   p.LocalTransparencyModifier=data.alpha
  end
 end)
end
local function watchDoor(panel)
 if panel.Name~="Panel" or not panel:IsA("BasePart") then return end
 panel:GetAttributeChangedSignal("RattleAt"):Connect(function()
  local t=panel:GetAttribute("RattleAt")
  if t and workspace:GetServerTimeNow()-t<1 then swing(panel,false,true) end
 end)
end
night:WaitForChild("Signal").OnClientEvent:Connect(function(kind,p,open)
 if kind=="Door" and p then swing(p,open,false) end
end)

local amber=Color3.fromRGB(243,164,64)
local steel=Color3.fromRGB(66,83,94)
local function watchGrid(p,relay)
 if not p:IsA("BasePart") then return end
 local front=p.CFrame*C(0,.28,1.03)
 local previous=p:GetAttribute("Mode")
 local cover,handle,rod
 if relay then
  rod=prop("Switch arm",V(.18,.89,.18),steel,front)
  handle=prop("Relay lever",V(1.55,.25,.31),amber,front)
 else
  cover=prop("Access door",V(2.82,2.34,.11),steel,front,Enum.Material.DiamondPlate)
  handle=prop("Latch",V(.18,.7,.19),amber,front)
 end
 local function pose(f)
  if relay then
   local axis=front*rot(1.01+f*1.76,0,0)
   rod.CFrame=axis*C(0,.445,0)
   handle.CFrame=axis*C(0,.89,0)
  else
   cover.CFrame=front*C(-1.41,0,0)*rot(0,-1.86*f,0)*C(1.41,0,0)
   handle.CFrame=cover.CFrame*C(1.12,0,.14)
  end
 end
 local function rest(mode)
  pose(relay and mode=="Done" and 1 or 0)
  if cover then
   cover.Transparency=mode=="Ready" and 0 or 1
   handle.Transparency=cover.Transparency
  end
 end
 rest(previous)
 p:GetAttributeChangedSignal("Mode"):Connect(function()
  cancel(p)
  local mode=p:GetAttribute("Mode")
  local old=previous
  previous=mode
  local trip=relay and old=="Done" and mode=="Ready"
  if relay and old=="Off" and mode=="Ready" then Score.ready() end
  if not near(p.Position,92) or not (trip or (old=="Ready" and mode=="Done")) then
   rest(mode)
   return
  end
  local lamp=p:FindFirstChild("Beacon")
  local alpha=lamp and lamp.LocalTransparencyModifier
  local proxy,fuse,original
  if not relay then
   for _,v in p:GetChildren() do
    if v.Name=="Fuse" and math.abs(p.CFrame:PointToObjectSpace(v.Position).X)<.25 then
     fuse=v
     original=v.LocalTransparencyModifier
     proxy=prop("Cartridge",v.Size,v.Color,v.CFrame,v.Material)
     v.LocalTransparencyModifier=1
     break
    end
   end
  end
  local fired=false
  local contact=relay and .18 or .43
  local reduce=me:GetAttribute("ReduceFlicker")
  animate(p,relay and .73 or 1.06,function(t)
   if relay then
    local f=ease(t/.21)+.07*math.sin(math.clamp((t-.21)/.17,0,1)*math.pi)
    pose(trip and 1-f or f)
   else
    pose(ease(t/.24)-ease((t-.72)/.33))
    if proxy then
     local remaining=1-ease((t-.21)/.24)
     proxy.CFrame=fuse.CFrame*C(0,.15*remaining,1.49*remaining)*rot(0,0,.31*remaining)
     proxy.Transparency=1-ease((t-.13)/.09)
    end
    cover.Transparency=ease((t-.91)/.15)
    handle.Transparency=cover.Transparency
   end
   if t>=contact and not fired then
    fired=true
    burst(front.Position,"Sparks",amber,reduce and 3 or 13)
   end
   if lamp and not reduce then
    lamp.LocalTransparencyModifier=.86*math.sin(math.clamp((t-contact)/.37,0,1)*math.pi*2)^2
   end
  end,function()
   if proxy then
    proxy:Destroy()
    fuse.LocalTransparencyModifier=original
   end
   if lamp then lamp.LocalTransparencyModifier=alpha end
   rest(mode)
  end)
 end)
 p.Destroying:Once(function()
  cancel(p)
  handle:Destroy()
  if cover then cover:Destroy() else rod:Destroy() end
 end)
end
task.spawn(function()
 local town=workspace:WaitForChild("Briar Glen")
 local doors=town:WaitForChild("Doors")
 doors.DescendantAdded:Connect(watchDoor)
 for _,p in doors:GetDescendants() do watchDoor(p) end
 for _,name in {"Cabinets","Relays"} do
  local grid=town:WaitForChild(name)
  local function watch(p) watchGrid(p,name=="Relays") end
  grid.ChildAdded:Connect(watch)
  for _,p in grid:GetChildren() do watch(p) end
 end
end)

local waterColor=Color3.fromRGB(159,207,218)
local function ripple(pos,large)
 local p=prop(large and "Ripple" or "Wake",V(.5,.04,.5),waterColor,C(pos+V(0,.065,0)))
 p.Transparency=1
 local gui=Instance.new("SurfaceGui")
 gui.Face=Enum.NormalId.Top
 gui.CanvasSize=Vector2.new(128,128)
 gui.LightInfluence=.3
 gui.Parent=p
 local ring=Instance.new("Frame")
 ring.Size=UDim2.fromScale(.92,.92)
 ring.Position=UDim2.fromScale(.04,.04)
 ring.BackgroundTransparency=1
 ring.Parent=gui
 Instance.new("UICorner",ring).CornerRadius=UDim.new(1,0)
 local edge=Instance.new("UIStroke")
 edge.Thickness=3
 edge.Color=waterColor
 edge.Transparency=.31
 edge.Parent=ring
 local info=TweenInfo.new(large and .88 or .62,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)
 local size=large and 6.5 or 3.2
 Tween:Create(p,info,{Size=V(size,.04,size)}):Play()
 Tween:Create(edge,info,{Transparency=1}):Play()
 Debris:AddItem(p,1)
end
local landTime=-1
local function dip()
 if me:GetAttribute("ReduceFlicker") then return end
 landTime=os.clock()
 Run:BindToRenderStep("Ground recoil",Enum.RenderPriority.Camera.Value+2,function()
  local t=(os.clock()-landTime)/.28
  if t>=1 then
   Run:UnbindFromRenderStep("Ground recoil")
   return
  end
  local cam=workspace.CurrentCamera
  if cam and cam.CameraType~=Enum.CameraType.Scriptable then
   cam.CFrame-=V(0,.19*math.sin(math.pi*t)*(1-t),0)
  end
 end)
end
local function visible(p)
 if p:GetAttribute("Role")=="Keeper" or p:GetAttribute("Hiding") then return false end
 local status=p:GetAttribute("Status")
 return status=="Playing" or night:GetAttribute("Phase")=="Lobby"
end
local function muteDefault(s)
 if (s.Name=="Running" or s.Name=="Jumping" or s.Name=="Landing") and (s:IsA("Sound") or s:IsA("AudioPlayer")) then
  s.Volume=0
  s:GetPropertyChangedSignal("Volume"):Connect(function()
   if s.Volume~=0 then s.Volume=0 end
  end)
 end
end
local walkers={}
local function track(p,char)
 local root=char:WaitForChild("HumanoidRootPart",10)
 local hum=char:WaitForChild("Humanoid",10)
 if not root or not hum or p.Character~=char or not p.Parent then return end
 local w={root=root,hum=hum,distance=0,nextWake=0}
 walkers[p]=w
 root.DescendantAdded:Connect(muteDefault)
 for _,s in root:GetDescendants() do muteDefault(s) end
 hum.StateChanged:Connect(function(_,state)
  if walkers[p]~=w or not visible(p) or not near(root.Position,60) then return end
  local landed=state==Enum.HumanoidStateType.Landed
  if state==Enum.HumanoidStateType.Jumping then
   w.jumped=true
  elseif landed and w.jumped then
   w.jumped=false
   w.distance=0
   if p==me then dip() end
  else
   return
  end
  if w.wet then return end
  local material=hum.FloorMaterial~=Enum.Material.Air and hum.FloorMaterial or w.floor
  local feet=root.Position-V(0,hum.HipHeight+root.Size.Y*.5-.12,0)
  Score.jump(feet,material,landed)
  local bank=Score.surface(material)
  local hard=bank=="Metal" or bank=="Tile"
  local color=bank=="Earth" and Color3.fromRGB(114,111,72) or hard and Color3.fromRGB(159,164,172) or dustColor
  burst(feet,"Dust",color,landed and (hard and 3 or 9) or 3)
 end)
end
local function addPlayer(p)
 p.CharacterAdded:Connect(function(c) track(p,c) end)
 p.CharacterRemoving:Connect(function(c)
  if walkers[p] and walkers[p].root.Parent==c then walkers[p]=nil end
 end)
 if p.Character then task.spawn(track,p,p.Character) end
end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(p) walkers[p]=nil end)
for _,p in Players:GetPlayers() do addPlayer(p) end

-- One distance accumulator per character. No raycasts per frame, and no emitter per foot.
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.05 then return end
 local delta=math.min(.12,elapsed)
 elapsed=0
 local now=os.clock()
 for p,w in walkers do
  local root,hum=w.root,w.hum
  local pos=root.Position
  if not root:IsDescendantOf(workspace) or not visible(p) or not near(pos,76) then
   w.distance=0
   w.wet=false
   w.jumped=false
   continue
  end
  local floor=hum.FloorMaterial
  if floor~=Enum.Material.Air then w.floor=floor end
  local velocity=root.AssemblyLinearVelocity*V(1,0,1)
  local speed=velocity.Magnitude
  local wet=p:GetAttribute("Wading") or Land.inWater(pos)>Config.Wade.Depth
  if wet then
   local surface=V(pos.X,0,pos.Z)
   if not w.wet then
    Score.wade(surface)
    burst(surface,"Spray",waterColor,16)
    ripple(surface,true)
    w.nextWake=now+.2
   elseif speed>1 and now>=w.nextWake then
    ripple(surface-velocity.Unit*.65,false)
    w.nextWake=now+(me:GetAttribute("LowQuality") and .53 or .31)
   end
   w.distance=0
   w.wet=true
   -- Nightfall schedules the moving splash for survivors and the Presence.
   continue
  elseif w.wet then
   w.wet=false
   w.untilDry=now+1.8
   w.nextDrop=now
  end
  if w.untilDry and now<w.untilDry and now>=w.nextDrop then
   w.nextDrop=now+.49
   burst(pos-V(0,1.9,0),"Drops",waterColor,3)
   Score.drip(pos-V(0,2.65,0))
  end
  if speed<1 or floor==Enum.Material.Air or hum.Sit or root.Anchored then
   w.distance=0
   continue
  end
  local stride=math.clamp(3.5+speed*.102,3.6,5.9)
  w.distance+=math.min(speed,25)*delta
  if w.distance>=stride then
   w.distance-=stride
   w.side=not w.side
   local feet=pos-V(0,hum.HipHeight+root.Size.Y*.5,0)
   Score.step(feet,floor,speed,w.side,p==me)
  end
 end
end)
