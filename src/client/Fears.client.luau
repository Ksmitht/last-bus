-- Local illusions only. The real Night Caller keeps his own token and AI.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local town=workspace:WaitForChild("Briar Glen")
local props=town:WaitForChild("Expansion"):WaitForChild("Fears")
local marks=town:WaitForChild("Marks")
local hides=town:WaitForChild("Hides")
local Effigy=require(Storage:WaitForChild("Effigy"))
local Score=require(Storage:WaitForChild("Score"))
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local flat=V(1,0,1)
local rng=Random.new()
local set=Instance.new("Folder")
set.Name="Apparitions"
set.Parent=workspace
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.RespectCanCollide=true
local function clear(a,b)
 local d=b-a
 return d.Magnitude<.35 or not workspace:Raycast(a,d.Unit*(d.Magnitude-.35),walls)
end
local function faces(pos,target)
 local delta=(target-pos)*flat
 return delta.Magnitude>.01 and CFrame.lookAt(pos,pos+delta) or C(pos)
end
local function visible(cam,p,far,aim)
 local frame=cam.CFrame
 local d=p-frame.Position
 if d.Magnitude>far or d.Magnitude<.1 or d.Unit:Dot(frame.LookVector)<aim then return false end
 local _,ok=cam:WorldToViewportPoint(p)
 return ok and clear(frame.Position,p)
end
local function new(kind,parent,values)
 local o=Instance.new(kind)
 for k,v in values do o[k]=v end
 o.Parent=parent
 return o
end
-- Freeze only the visible outfit. No player scripts, sounds, nameplates,
-- tools, attachments, moving joints or interaction prompts come along.
local function snapshot(player)
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not root then return end
 local model=Instance.new("Model")
 model.Name="Double"
 local floor=root.Position.Y
 local parts=0
 for _,o in char:GetDescendants() do
  if o:IsA("BasePart") and (o.Parent==char or o.Parent:IsA("Accessory")) and o~=root and o.Transparency<1 then
   local copy=o:Clone()
   if not copy then continue end
   for _,obj in copy:GetChildren() do
    if not (obj:IsA("DataModelMesh") or obj:IsA("SurfaceAppearance") or obj:IsA("Decal") or obj:IsA("Bone")) then obj:Destroy() end
   end
   copy.Anchored=true
   copy.CanTouch=false
   copy.CanQuery=false
   copy.CanCollide=false
   copy.CastShadow=false
   copy.LocalTransparencyModifier=0
   if o.Parent==char then floor=math.min(floor,o.Position.Y-o.Size.Y/2) end
   copy.Parent=model
   parts+=1
  elseif o.Parent==char and (o:IsA("Clothing") or o:IsA("ShirtGraphic") or o:IsA("BodyColors") or o:IsA("CharacterMesh")) then
   local copy=o:Clone()
   if copy then copy.Parent=model end
  end
 end
 if parts==0 then model:Destroy() return end
 local hum=char:FindFirstChildOfClass("Humanoid")
 if hum then
  local dummy=new("Humanoid",nil,{DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None,RequiresNeck=false,
   BreakJointsOnDeath=false,EvaluateStateMachine=false,RigType=hum.RigType})
  dummy.Parent=model
 end
 model.WorldPivot=C(V(root.Position.X,floor,root.Position.Z))*root.CFrame.Rotation
 return model
end
local function teammate()
 local candidates={}
 for _,p in Players:GetPlayers() do
  if p==me or p:GetAttribute("Role")=="Keeper" or p:GetAttribute("InDepot") or p:GetAttribute("Status")~="Playing"
   or p:GetAttribute("Hiding") or p:GetAttribute("Venting") or (p:GetAttribute("FieldRoom") or "")~="" then continue end
  local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if r and (r.Position-workspace.CurrentCamera.CFrame.Position).Magnitude>36 then table.insert(candidates,p) end
 end
 if #candidates>0 then return snapshot(candidates[rng:NextInteger(1,#candidates)]) end
end

-- One live surface at a time. The camera looks back into a copy of the
-- room's occupants, never into the real world through walls.
local function display(part)
 local tv=part.Name=="TV"
 local subject=not tv and snapshot(me)
 if not tv and not subject then return end
 local width=math.clamp(math.round(320*part.Size.X/part.Size.Y),120,650)
 local screen=new("SurfaceGui",part,{Name="Afterimage",Adornee=part,Face=Enum.NormalId.Front,
  SizingMode=Enum.SurfaceGuiSizingMode.FixedSize,CanvasSize=Vector2.new(width,320),LightInfluence=tv and 0 or .35,
  MaxDistance=35})
 local lens=new("Camera",screen,{FieldOfView=tv and 43 or 36})
 local view=new("ViewportFrame",screen,{CurrentCamera=lens,Size=UDim2.fromScale(1,1),
  Ambient=Color3.fromRGB(126,150,155),LightColor=Color3.fromRGB(194,219,203),LightDirection=V(-1,-1,.5),
  BackgroundColor3=Color3.fromRGB(13,30,36),BorderSizePixel=0})
 local world=new("WorldModel",view,{})
 local ghost=Effigy.newEcho()
 ghost.Parent=world
 if subject then
  subject.Parent=world
 else
  new("TextLabel",screen,{Text="● REC   /   CAM  07",Size=UDim2.fromScale(.5,.087),TextScaled=true,
   Font=Enum.Font.Code,TextColor3=Color3.fromRGB(255,172,135),BackgroundTransparency=1,ZIndex=3})
  for i=1,15 do
   new("Frame",screen,{Position=UDim2.fromScale(0,i/16),Size=UDim2.new(1,0,0,2),
    BackgroundColor3=Color3.fromRGB(74,113,94),BackgroundTransparency=.62,BorderSizePixel=0,ZIndex=2})
  end
 end
 return {object=screen,part=part,update=function(t,cam)
  if tv then
   lens.CFrame=CFrame.lookAt(V(-6,10,-14),V(0,5,0))
   local u=math.clamp((t-.4)*.55,0,1)
   ghost:PivotTo(C(4-u*6,0,3-u*10)*A(0,u*.62,0))
  else
   local side=math.clamp(part.CFrame:PointToObjectSpace(cam.CFrame.Position).X,-2,2)
   local yaw=math.asin(math.clamp(part.CFrame.RightVector:Dot(cam.CFrame.LookVector),-.8,.8))
   lens.CFrame=CFrame.lookAt(V(-side,4.6,-10),V(0,3.9,0))
   -- After the reflection stops following you, a second face leans over it.
   if t<1.65 then subject:PivotTo(C(side*.28,0,0)*A(0,yaw,0)) end
   local u=math.clamp((t-1.7)/1.2,0,1)
   ghost:PivotTo(C(-1.5,-16+u*14.34,3.1)*A(0,-.31,-.17))
  end
 end}
end

local prints,statues,screens={},{},{}
local function register(obj)
 if obj:IsA("BasePart") then
  if obj.Name=="Print" then prints[obj]={again=0}
  elseif obj.Name=="TV" or obj.Name=="Mirror" then screens[obj]=0 end
 elseif obj:IsA("Model") and obj.Name=="Mannequin" then statues[obj]={} end
end
props.ChildAdded:Connect(register)
for _,p in props:GetChildren() do register(p) end
local function removePrint(info)
 if info.model then info.model:Destroy() info.model=nil end
end
props.ChildRemoved:Connect(function(o)
 if prints[o] then removePrint(prints[o]) end
 prints[o],statues[o],screens[o]=nil,nil,nil
end)
local function oil(cam,now,beam)
 for p,row in prints do
  if row.again>now then continue end
  local lit=beam and visible(cam,p.Position,beam.Range,.91)
  if not lit then
   if row.model then removePrint(row) row.again=now+15 end
  elseif not row.model then
   row.model=Effigy.glowPrint(p.CFrame)
   if row.model then
    row.model.Parent=set
    row.start=now
   else row.again=now+1 end
  elseif now-row.start>2.2 then
   removePrint(row)
   row.again=now+43
  else
   for _,v in row.model:GetChildren() do v.Transparency=.18+.82*((now-row.start)/2.2)^3 end
  end
 end
end
local function turn(cam,now)
 for model,s in statues do
  local frame=model:GetPivot()
  local delta=cam.CFrame.Position-frame.Position
  if delta.Magnitude>37 then continue end
  if visible(cam,frame.Position+V(0,4,0),37,.32) then
   if not s.again or now>s.again then s.seen=now end
  elseif s.seen and now-s.seen>.38 and (delta*flat):Dot(cam.CFrame.LookVector)>0 then
   -- Once fully behind the player, turn to look where they went.
   s.home=s.home or frame
   model:PivotTo(faces(frame.Position,cam.CFrame.Position)*A(-.09,0,.06))
   s.seen=nil
   s.again=now+24
  end
 end
end

-- Seek an empty patch of ground in view. The feed can look down from a
-- pole instead of eye level, so sample a longer column there.
local function stage(cam,feed)
 local eye=cam.CFrame.Position
 local axis=cam.CFrame.LookVector*flat
 if axis.Magnitude<.3 then return end
 for _,angle in {.18,-.22,.04} do
  local dir=A(0,angle,0):VectorToWorldSpace(axis.Unit)
  for _,distance in (feed and {21,14,30} or {35,28,43}) do
   local at=eye+dir*distance+V(0,2,0)
   local hit=workspace:Raycast(at,V(0,feed and -40 or -15,0),walls)
   if not hit or hit.Material==Enum.Material.Water or hit.Normal.Y<.83 then continue end
   local point=hit.Position
   if not visible(cam,point+V(0,5,0),55,.77) or not clear(eye,point+V(0,1,0)) then continue end
   if workspace:Raycast(point+V(0,.15,0),V(0,9,0),walls) then continue end
   local busy=false
   for _,p in Players:GetPlayers() do
    local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if root and (root.Position-point).Magnitude<10 then busy=true break end
   end
   if not busy then return faces(point,eye) end
  end
 end
end
local function whisper(part)
 local gui=me:FindFirstChild("PlayerGui") and me.PlayerGui:FindFirstChild("LastBus")
 local caption=gui and gui:FindFirstChild("Caption")
 if caption then caption:Fire("A knock from inside",part.Position) end
end
local function closet(cam)
 for _,p in hides:GetChildren() do
  if p:IsA("BasePart") and p.Name~="Under bed" and not p:GetAttribute("Occupant") and (p.Position-cam.CFrame.Position).Magnitude<15 then
   local face=p.CFrame*C(0,0,-p.Size.Z*.5)
   if clear(cam.CFrame.Position,face.Position) then return p end
  end
 end
end
local function passenger()
 local seat=workspace:FindFirstChild("Bus seat")
 local coach=seat and seat:FindFirstChild("Route 07",true) or town:FindFirstChild("Last Bus")
 return coach and coach:FindFirstChild("PassengerSpot")
end
local function busScare(p)
 local visitor=Storage:WaitForChild("ExpansionArt"):FindFirstChild("Visitor")
 if not visitor then return end
 local thing=visitor:Clone()
 thing.Name="Last passenger"
 thing:PivotTo(p.CFrame)
 thing.Parent=set
 return {object=thing,duration=3.6,place=p}
end
local function apparition(cam,feed)
 local pos=stage(cam,feed)
 if not pos then return end
 local other=not feed and rng:NextNumber()<.58 and teammate()
 local image=other or Effigy.newEcho()
 image:PivotTo(pos)
 image.Parent=set
 return {object=image,duration=feed and 2.4 or 3.65,point=pos.Position}
end
local active,nextScene,nextKnock,nextBeam,scene,feedAt,rideSeen
local function stop()
 if scene and scene.object then scene.object:Destroy() end
 scene=nil
 set:SetAttribute("Scene",nil)
end
local function show(kind,s,now,duration)
 if not s then return false end
 s.start=now
 s.duration=duration or s.duration
 s.kind=kind
 scene=s
 set:SetAttribute("Scene",kind)
 return true
end
local function animate(cam,now)
 local t=now-scene.start
 if t>=scene.duration then stop() return end
 if scene.part then
  if not scene.part.Parent or not visible(cam,scene.part.Position,34,.38) then stop() return end
  scene.update(t,cam)
 elseif scene.point then
  if (scene.point-cam.CFrame.Position).Magnitude<15 or not visible(cam,scene.point+V(0,4,0),70,.5) then stop() end
 elseif scene.place then
  if not scene.place:IsDescendantOf(workspace) or (scene.place.Position-cam.CFrame.Position).Magnitude>65 then stop() end
 elseif scene.closet then
  local p=scene.closet
  if not p.Parent or p:GetAttribute("Occupant") then stop() return end
  local at=({0,.42,1.64})[scene.hits+1]
  if at and t>=at then
   scene.hits+=1
   if scene.hits==1 then whisper(p) end
   Score.play("ValleyKnock",p,.55,scene.hits==3 and .74 or .92)
  end
 end
end
local function reset()
 stop()
 for _,s in prints do removePrint(s) s.again=0 end
 for model,s in statues do
  if s.home then model:PivotTo(s.home) end
  table.clear(s)
 end
 for p in screens do screens[p]=0 end
 active,feedAt,rideSeen=nil,nil,nil
end
local function update()
 local cam=workspace.CurrentCamera
 local status=me:GetAttribute("Status")
 local riding=status=="Escaped"
 local testing=workspace:GetAttribute("LastBusTest")
 local feed=me:GetAttribute("SecurityFeed")
 if not cam or (testing and not workspace:GetAttribute("FearInTests")) or night:GetAttribute("Phase")~="Night"
  or me:GetAttribute("InDepot") or me:GetAttribute("Role")=="Keeper" or (not riding and status~="Playing")
  or me:GetAttribute("BusFilm") then
  if active then reset() end
  return
 end
 local now=os.clock()
 if not active then
  active=now
  nextScene=now+rng:NextNumber(71,96)
  nextKnock=now+40
  nextBeam=0
 end
 local token=marks:FindFirstChild("Presence")
 local mode=token and token:GetAttribute("Mode")
 local free=not riding and not feed and not me:GetAttribute("Hiding") and not me:GetAttribute("Venting")
 local torch=free and workspace:FindFirstChild("Torch")
 local beam=torch and torch:FindFirstChildWhichIsA("SpotLight")
 if not (beam and beam.Enabled and me:GetAttribute("LightOn")) then beam=nil end
 -- Supply pitch only near a visible target. Server checks the light,
 -- alignment with the player's body, range and an unobstructed ray.
 if beam and (mode=="Watch" or mode=="Sprawl" or mode=="Doorway") and now>=nextBeam
  and (cam.CFrame.Position-token.Position).Magnitude<60 then
  local remote=night:FindFirstChild("TorchSight")
  if remote then remote:FireServer(cam.CFrame.LookVector) nextBeam=now+.15 end
 end
 oil(cam,now,beam)
 if not feed then feedAt=nil end
 if (not free and not riding and not feed) or (not riding and (mode=="Hunt" or night:GetAttribute("Climax"))) then stop() return end
 if scene then
  if (scene.kind=="CCTV")~=(feed==true) or (riding and scene.kind~="Passenger")
   or (not riding and mode~="Quiet" and not feed) then stop() else animate(cam,now) end
  return
 end
 if riding then
  local spot=passenger()
  if spot and not rideSeen and visible(cam,spot.Position+V(0,5.1,0),46,.66) then
   rideSeen=show("Passenger",busScare(spot),now)
  end
  return
 end
 if night:GetAttribute("Mode")=="Hunter" then return end
 if feed then
  feedAt=feedAt or now+2
  if now>=feedAt then
   feedAt=show("CCTV",apparition(cam,true),now) and math.huge or now+1
  end
  return
 end
 if mode~="Quiet" or (me:GetAttribute("FieldRoom") or "")~="" then return end
 turn(cam,now)
 if workspace:GetServerTimeNow()<(night:GetAttribute("Quiet") or 0) then return end -- relief after a chase
 for p,ready in screens do
  if now<ready or (cam.CFrame.Position-p.Position):Dot(p.CFrame.LookVector)<0 or not visible(cam,p.Position,27,.76) then continue end
  screens[p]=now+37
  if show(p.Name,display(p),now,p.Name=="TV" and 3.5 or 5) then return end
 end
 if now>=nextKnock then
  local door=closet(cam)
  if door then
   show("Knock",{closet=door,hits=0},now,2.3)
   nextKnock=now+rng:NextNumber(60,105)
   return
  end
 end
 if now>=nextScene then
  local s=apparition(cam,false)
  if s then show(s.object.Name,s,now) end
  nextScene=now+(s and rng:NextNumber(75,130) or 6)
 end
end
local elapsed=0
game:GetService("RunService").Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<(me:GetAttribute("LowQuality") and .12 or .085) then return end
 elapsed=0
 update()
end)
