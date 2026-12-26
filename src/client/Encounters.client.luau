-- Draws the encounters Events.server sends on Night.Encounter (kinds and rules are described there). Everything is local:
-- figures are clones of ReplicatedStorage.OpeningArt (Shadow, Passenger) that nobody can touch, and each viewer's
-- copy fades when that viewer comes close. Respects Reduce flicker, Low quality and Captions.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local Storage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Score=require(Storage:WaitForChild("Score"))
local stage=night:WaitForChild("Encounter",60)
if not stage then return end
local V,C,rot=Vector3.new,CFrame.new,CFrame.Angles
local flat=V(1,0,1)
local folder=Instance.new("Folder")
folder.Name="Encounters"
folder.Parent=workspace
local function eye()
 local cam=workspace.CurrentCamera
 return cam and cam.CFrame.Position or Vector3.zero
end
local function clip(parent,name,gain,speed,life,range,own)
 local s=Score.play(name,parent,gain,speed,own)
 if not s then return end
 if range then s.RollOffMaxDistance=range end
 task.delay(life,function()
  if not s.Parent then return end
  Tween:Create(s,TweenInfo.new(.2),{Volume=0}):Play()
  task.delay(.25,function() s:Destroy() end)
 end)
end
-- The HUD shows it only with Captions on.
local function caption(text,pos)
 local gui=me:FindFirstChild("PlayerGui") and me.PlayerGui:FindFirstChild("LastBus")
 local event=gui and gui:FindFirstChild("Caption")
 if event then event:Fire(text,pos) end
end
local function ease(t)
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
-- Figures ----------------------------------------------------------------------------------------------------
-- Pivot at the feet, facing -Z. Limbs turn about their upper end; a positive angle lifts them forward.
local function figure(name)
 local art=Storage:FindFirstChild("OpeningArt")
 local source=art and art:FindFirstChild(name)
 if not source or not source:IsA("Model") then return nil end
 local model=source:Clone()
 model.Name=name
 local home=model:GetPivot()
 local solid,limbs={}, {}
 local low=me:GetAttribute("LowQuality")
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then
   o.Anchored=true
   o.CanCollide=false
   o.CanTouch=false
   o.CanQuery=false
   if low then o.CastShadow=false end
  end
  if o:IsA("BasePart") or o:IsA("Decal") then solid[o]=o.Transparency end
 end
 for _,limb in {"RightArm","LeftArm","RightLeg","LeftLeg"} do
  local p=model:FindFirstChild(limb,true)
  if not p or not p:IsA("PVInstance") then continue end
  local frame,size
  if p:IsA("Model") then frame,size=p:GetBoundingBox() else frame,size=p.CFrame,p.Size end
  frame=home:ToObjectSpace(frame)
  local half=(math.abs(frame.XVector.Y)*size.X+math.abs(frame.YVector.Y)*size.Y+math.abs(frame.ZVector.Y)*size.Z)/2
  limbs[limb]={part=p,rest=home:ToObjectSpace(p:GetPivot()),hinge=C(frame.Position+V(0,half,0))}
 end
 local f={model=model}
 function f.pose(root,angles,seen)
  model:PivotTo(root)
  for limb,l in limbs do
   l.part:PivotTo(root*l.hinge*rot(angles[limb] or 0,0,0)*l.hinge:Inverse()*l.rest)
  end
  if seen~=f.seen then
   f.seen=seen
   for o,t in solid do o.Transparency=1-(1-t)*seen end
  end
  if not model.Parent then model.Parent=folder end
 end
 return f
end
-- One update for everything on stage. A scene returns false when it is over.
local scenes={}
local function finish(s)
 scenes[s]=nil
 for _,o in s.props do o:Destroy() end
end
Run.PreRender:Connect(function(dt)
 for s in scenes do
  s.t+=dt
  s.held+=dt
  if me:GetAttribute("LowQuality") and s.held<1/30 then continue end
  local ok,more=pcall(s.update,s.t,s.held)
  s.held=0
  if not ok then warn("Last Bus encounter: "..tostring(more)) end
  if not ok or not more then finish(s) end
 end
end)
local function play(props,update) scenes[{t=0,held=0,props=props,update=update}]=true end
night:GetAttributeChangedSignal("Phase"):Connect(function()
 if night:GetAttribute("Phase")~="Night" then for s in scenes do finish(s) end end
end)
-- A polyline of ground points as a function of distance.
local function track(points)
 local at={0}
 for i=2,#points do at[i]=at[i-1]+(points[i]-points[i-1]).Magnitude end
 return at[#at],function(s)
  local i=2
  while i<#points and at[i]<s do i+=1 end
  local a,b=points[i-1],points[i]
  return a:Lerp(b,math.clamp((s-at[i-1])/math.max(.01,at[i]-at[i-1]),0,1)),(b-a)*flat
 end
end
local function toward(from,to)
 local d=(to-from)*flat
 return if d.Magnitude>.05 then math.atan2(-d.X,-d.Z) else 0
end
local function turn(from,to,most)
 local d=(to-from+math.pi)%(math.pi*2)-math.pi
 return from+math.clamp(d,-most,most)
end
local show={}
function show.Runner(data)
 local f=figure("Shadow")
 if not f then return end
 local length,where=track(data.points)
 local start=data.points[1]
 local yaw=toward(start,data.look)
 local run,feet,side=0,0,false
 task.delay(.55,function() caption("Someone runs",start) end)
 clip(Score.at(start+V(0,5,0),3),"Exhale",.8,.72,1.1,60)
 play({f.model},function(t,dt)
  -- It looks at you for a moment, then it goes.
  local going=t-1.05
  run=if going>0 then run+data.speed*dt*math.min(1,.35+going*1.4) else 0
  local pos,dir=where(math.min(run,length))
  if going>0 then yaw=turn(yaw,toward(V(0,0,0),dir),dt*11) end
  local swing=going>0 and math.sin(run*.62)*.95 or 0
  feet+=going>0 and run-(f.last or 0) or 0
  f.last=run
  if feet>5 then
   feet=0
   side=not side
   Score.step(pos,Enum.Material.Asphalt,24,side,false)
  end
  local seen=ease(t/.35)*math.clamp((length-run)/16,0,1)
  local lean=going>0 and -.2 or 0
  f.pose(C(pos+V(0,going>0 and math.abs(math.cos(run*.62))*.32 or 0,0))*rot(0,yaw,0)*rot(lean,0,0),
   {RightArm=-swing,LeftArm=swing,RightLeg=swing,LeftLeg=-swing},seen)
  return run<length
 end)
end
-- Someone who only stands there. near = how close you get before they are gone.
local function stand(f,data,near,extra,update)
 local gone=nil
 local pos=data.pos
 play(extra,function(t,dt)
  local close=((eye()-pos)*flat).Magnitude<near
  if not gone and (close or t>data.time) then
   gone=t
   clip(Score.at(pos+V(0,5,0),2),"Whisper",.42,.8,.9,45)
  end
  local seen=ease(t/.8)*(gone and 1-ease((t-gone)/.45) or 1)
  update(t,dt,seen,gone)
  return not gone or t-gone<.45
 end)
end
function show.Waiting(data)
 local f=figure("Passenger")
 if not f then return end
 local yaw=toward(data.pos,data.look)
 local breathed=false
 stand(f,data,17,{f.model},function(t,dt,seen,gone)
  if t>2.4 and not breathed and not gone then
   breathed=true
   caption("Slow, dragging breath",data.pos)
   clip(Score.at(data.pos+V(0,5,0),4),"Breath",.8,.66,2.2,58)
  end
  if t>2.6 then yaw=turn(yaw,toward(data.pos,eye()),dt*.95) end
  local sway=.022*math.sin(t*1.15)
  f.pose(C(data.pos)*rot(0,yaw,0)*rot(0,0,sway),{RightArm=.05+sway,LeftArm=.05-sway},seen)
 end)
end
function show.Stranger(data)
 local f=figure("Passenger")
 if not f then return end
 local out=toward(data.pos,data.look)
 local yaw=out
 -- A weak light in the room behind them makes the outline.
 local room=Instance.new("Part")
 room.Name="Room light"
 room.Size=V(.2,.2,.2)
 room.Transparency=1
 room.Anchored=true
 room.CanCollide=false
 room.CanTouch=false
 room.CanQuery=false
 room.CFrame=C(data.pos-(data.look-data.pos).Unit*3+V(0,6.4,0))
 local lamp=Instance.new("PointLight")
 lamp.Color=Color3.fromRGB(255,190,120)
 lamp.Range=13
 lamp.Brightness=0
 lamp.Parent=room
 room.Parent=folder
 local tapped=0
 stand(f,data,12,{f.model,room},function(t,dt,seen,gone)
  -- Follows you with the whole body, as far as the window frame lets them.
  local wish=turn(out,toward(data.pos,eye()),.7)
  yaw=turn(yaw,wish,dt*.8)
  local reach=ease((t-2.4)/1.9)
  if not gone and tapped<3 and t>4.4+tapped*.62 then
   if tapped==0 then caption("Tapping on glass",data.pane) end
   tapped+=1
   clip(Score.at(data.pane,2),tapped%2==0 and "GlassTap2" or "GlassTap",.5,.86,.4,62)
  end
  local dip=if me:GetAttribute("ReduceFlicker") then 1 else 1-.3*math.max(0,math.noise(t*3.1))
  lamp.Brightness=1.5*seen*dip
  f.pose(C(data.pos)*rot(0,yaw,0),{RightArm=1.72*reach+(tapped>0 and tapped<3 and .06*math.sin(t*20) or 0)},seen)
 end)
end
function show.Footsteps(data)
 local length,where=track(data.points)
 local walked,feet,side=0,0,false
 play({},function(_,dt)
  local d=data.speed*dt
  walked+=d
  feet+=d
  local pos=where(math.min(walked,length))
  if feet>4.4 then
   feet=0
   side=not side
   Score.step(pos,Enum.Material.Concrete,15,side,false)
  end
  if walked<length then return true end
  clip(Score.at(pos+V(0,5,0),3),"Breath",.62,.74,1.5,34)
  return false
 end)
end
function show.Door(data)
 caption("Someone knocks",data.pos)
 local point=Score.at(data.pos,5)
 for i,t in {0,.36,.72,2.1,2.4} do
  task.delay(t,clip,point,"ValleyKnock",i>3 and .95 or .7,.93+i*.02,.4,72)
 end
end
function show.Surge(data)
 for i,pos in data.spots do
  task.delay((i-1)*data.every,function()
   if i==1 then caption("The lights buzz and go out",pos) end
   if (eye()-pos).Magnitude>90 then return end
   local point=Score.at(pos,2)
   clip(point,"Buzz",.7,1.05,.3)
   task.delay(data.every-.04,clip,point,"Breaker",.55,1.15,.4)
  end)
 end
end
function show.Static()
 Score.walkie()
 task.delay(.7,clip,SoundService,"Whisper",.42,.68,1.7,nil,true)
 task.delay(2.5,clip,SoundService,"RadioStatic",.5,.85,.4,nil,true)
end
stage.OnClientEvent:Connect(function(kind,data)
 if type(data)~="table" or not show[kind] or night:GetAttribute("Phase")~="Night" or me:GetAttribute("InDepot") then return end
 -- Too late (the client was still loading) or on the other side of town.
 local pos=data.pos or data.points and data.points[1]
 if workspace:GetServerTimeNow()-(data.at or 0)>4 or (pos and (pos-eye()).Magnitude>170) then return end
 folder:SetAttribute("Last",kind)
 show[kind](data)
end)
