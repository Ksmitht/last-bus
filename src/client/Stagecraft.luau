-- Shared stage hands for the opening shots (Intro), the first minute (Aftermath) and break-ins (Breach).
-- Everything made here is local to this player, cannot be touched, and lives in one folder: stage:destroy() removes the
-- props, the lights, the sounds and any motion still running.
local Storage=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local Score=require(Storage:WaitForChild("Score"))
local me=Players.LocalPlayer
local V,C,Angles=Vector3.new,CFrame.new,CFrame.Angles
local GRAVITY=V(0,-58,0)
local LIMBS={"RightArm","LeftArm","RightLeg","LeftLeg"}
local Stagecraft={}

-- Math and settings ------------------------------------------------------------------------------------------
function Stagecraft.unit(x) return math.clamp(x,0,1) end
function Stagecraft.ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
-- 0 before a, 1 after b, eased between.
function Stagecraft.span(t,a,b) return Stagecraft.ease((t-a)/(b-a)) end
function Stagecraft.gentle()
 return me:GetAttribute("ReduceFlicker")==true or game:GetService("GuiService").ReducedMotionEnabled
end
function Stagecraft.simple() return me:GetAttribute("LowQuality")==true end

-- The HUD shows captions only to players who turned them on.
function Stagecraft.caption(kind,pos)
 local gui=me:FindFirstChild("PlayerGui") and me.PlayerGui:FindFirstChild("LastBus")
 local event=gui and gui:FindFirstChild("Caption")
 if event then event:Fire(kind,pos) end
end
function Stagecraft.toast(text,seconds)
 local gui=me:FindFirstChild("PlayerGui") and me.PlayerGui:FindFirstChild("LastBus")
 local event=gui and gui:FindFirstChild("Toast")
 if event then event:Fire(text,seconds) end
end

-- Height of the ground at x, z. Characters and stage props never count.
function Stagecraft.ground(x,z,near)
 local ignore={}
 for _,p in Players:GetPlayers() do
  if p.Character then table.insert(ignore,p.Character) end
 end
 local town=workspace:FindFirstChild("Briar Glen")
 local bus=town and town:FindFirstChild("Last Bus")
 if bus then table.insert(ignore,bus) end
 local rules=RaycastParams.new()
 rules.FilterType=Enum.RaycastFilterType.Exclude
 rules.FilterDescendantsInstances=ignore
 rules.IgnoreWater=true
 local survey=Storage:FindFirstChild("Land")
 local guess=near or (survey and require(survey).height(x,z)) or 4
 -- Start below lamp and tree height so roofs and boughs are not mistaken for the ground.
 local hit=workspace:Raycast(V(x,guess+6,z),V(0,-16,0),rules)
 return hit and hit.Position.Y or guess
end

function Stagecraft.template(name)
 local art=Storage:FindFirstChild("OpeningArt") or Storage:WaitForChild("OpeningArt",2)
 local source=art and (art:FindFirstChild(name) or art:WaitForChild(name,1))
 return source and source:IsA("Model") and source or nil
end

-- Local copies must not carry prompts, tags the lighting code looks for, or collision.
local function prepare(object)
 local plain=Stagecraft.simple()
 local all=object:GetDescendants()
 table.insert(all,object)
 for _,o in all do
  if o:IsA("ProximityPrompt") then o:Destroy()
  elseif o:IsA("BasePart") then
   o:RemoveTag("Lamp")
   o.Anchored=true
   o.CanCollide=false
   o.CanTouch=false
   o.CanQuery=false
   if plain then o.CastShadow=false end
  end
 end
 return object
end

-- Stage ------------------------------------------------------------------------------------------------------
local Stage={}
Stage.__index=Stage

function Stagecraft.new(name)
 local folder=Instance.new("Folder")
 folder.Name=name
 folder.Parent=workspace
 return setmetatable({folder=folder,moving={},hidden={},dead=false},Stage)
end

function Stage:destroy()
 if self.dead then return end
 self.dead=true
 table.clear(self.moving)
 for part,old in self.hidden do
  if part:IsA("BasePart") or part:IsA("Decal") then part.LocalTransparencyModifier=old else part.Enabled=old end
 end
 table.clear(self.hidden)
 if self.caller then self.caller:destroy() end
 self.folder:Destroy()
end

-- Advances everything that moves by itself. Call it once per frame.
function Stage:step(dt)
 for motion in self.moving do
  if not motion(dt) then self.moving[motion]=nil end
 end
 if self.caller then self.caller:step(dt) end
end
function Stage:busy() return next(self.moving)~=nil end

-- Hides something that belongs to the real map, on this client, until the stage is struck.
function Stage:hide(model)
 for _,o in model:GetDescendants() do
  if self.hidden[o]~=nil then continue end
  if o:IsA("BasePart") or o:IsA("Decal") then
   self.hidden[o]=o.LocalTransparencyModifier
   o.LocalTransparencyModifier=1
  elseif o:IsA("Light") or o:IsA("SurfaceGui") then
   self.hidden[o]=o.Enabled
   o.Enabled=false
  end
 end
end
function Stage:unhide(model)
 for _,o in model:GetDescendants() do
  local old=self.hidden[o]
  if old==nil then continue end
  self.hidden[o]=nil
  if o:IsA("BasePart") or o:IsA("Decal") then o.LocalTransparencyModifier=old else o.Enabled=old end
 end
end

-- Sound ------------------------------------------------------------------------------------------------------
function Stage:point(pos)
 local p=Instance.new("Part")
 p.Name="Sound point"
 p.Size=V(.1,.1,.1)
 p.Transparency=1
 p.CFrame=C(pos)
 prepare(p)
 p.Parent=self.folder
 return p
end
-- where: a Vector3 or a part for sound in the world, nil for sound all around the listener.
function Stage:sound(name,where,gain,speed,range)
 local parent=if typeof(where)=="Vector3" then self:point(where) else where or self.folder
 local s=Score.play(name,parent,gain,speed,where==nil)
 if s and range then
  s.RollOffMinDistance=range*.22
  s.RollOffMaxDistance=range
 end
 return s
end
-- Fades a sound out over the given seconds, then removes it.
function Stage:hush(sound,seconds)
 if not sound then return end
 local from,left=sound.Volume,seconds
 self.moving[function(dt)
  left-=dt
  if left<=0 or not sound.Parent then
   sound:Destroy()
   return false
  end
  sound.Volume=from*left/seconds
  return true
 end]=true
end

-- Light ------------------------------------------------------------------------------------------------------
function Stage:light(pos,color,range,brightness)
 local p=self:point(pos)
 p.Name="Stage light"
 local bulb=Instance.new("PointLight")
 bulb.Color=color
 bulb.Range=range
 bulb.Brightness=brightness
 bulb.Shadows=false
 bulb.Parent=p
 return bulb,p
end
-- A lit copy laid over a dark fixture or window. The server owns the real one, so that is never written to.
function Stage:overlay(source,color,range,brightness)
 local p=Instance.new("Part")
 p.Name="Lit "..source.Name
 p.Size=source.Size+V(.06,.06,.06)
 p.CFrame=source.CFrame
 p.Color=color
 p.Material=Enum.Material.Neon
 p.CastShadow=false
 prepare(p)
 local bulb=Instance.new("PointLight")
 bulb.Color=color
 bulb.Range=range
 bulb.Shadows=false
 bulb.Parent=p
 p.Parent=self.folder
 local lamp={part=p,position=p.Position,level=0}
 function lamp.set(level)
  lamp.level=level
  p.Transparency=1-level
  bulb.Brightness=brightness*level
 end
 lamp.set(1)
 return lamp
end
-- Takes a lamp from its current level to dark. Players who reduce flicker get a plain fade.
function Stage:kill(lamp,seconds)
 local from,age=lamp.level,0
 local gentle=Stagecraft.gentle()
 local stutter=math.random()*6
 self.moving[function(dt)
  age+=dt
  local left=1-age/seconds
  if left<=0 then
   lamp.set(0)
   return false
  end
  lamp.set(gentle and from*left or from*(math.sin(age*47+stutter)>-.2 and left^.4 or .12))
  return true
 end]=true
end
function Stage:sparks(pos,count,color)
 local p=self:point(pos)
 local e=Instance.new("ParticleEmitter")
 e.Name="Sparks"
 e.Enabled=false
 e.Texture="rbxasset://textures/particles/sparkles_main.dds"
 e.Color=ColorSequence.new(color or Color3.fromRGB(255,198,104))
 e.LightEmission=1
 e.LightInfluence=0
 e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.34),NumberSequenceKeypoint.new(1,.04)})
 e.Lifetime=NumberRange.new(.35,1.05)
 e.Speed=NumberRange.new(7,21)
 e.SpreadAngle=Vector2.new(180,180)
 e.Acceleration=V(0,-42,0)
 e.Drag=1.1
 e.Parent=p
 e:Emit(Stagecraft.simple() and math.ceil(count*.4) or count)
 local left=2
 self.moving[function(dt)
  left-=dt
  if left<=0 then p:Destroy() end
  return left>0
 end]=true
 return p
end

-- Props ------------------------------------------------------------------------------------------------------
-- A rigid prop. move(frame) places the whole model by its pivot; parts taken out of the model stay where they are.
function Stage:prop(source,frame)
 local model=prepare(source:Clone())
 local home=model:GetPivot()
 local parts,offsets,frames={}, {}, {}
 for _,p in model:GetDescendants() do
  if p:IsA("BasePart") then
   table.insert(parts,p)
   table.insert(offsets,home:ToObjectSpace(p.CFrame))
  end
 end
 local prop={model=model,frame=frame}
 function prop.move(at)
  prop.frame=at
  for i,offset in offsets do frames[i]=at*offset end
  workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
 end
 prop.move(frame)
 model.Parent=self.folder
 return prop
end
-- Throws a rigid prop: velocity in studs/s, spin in radians/s per axis. It comes to rest at height floor.
function Stage:throw(prop,velocity,spin,floor)
 local pos=prop.frame.Position
 local turn=prop.frame.Rotation
 self.moving[function(dt)
  velocity+=GRAVITY*dt
  pos+=velocity*dt
  turn=Angles(spin.X*dt,spin.Y*dt,spin.Z*dt)*turn
  local landed=pos.Y<=floor and velocity.Y<0
  if landed then
   pos=V(pos.X,floor,pos.Z)
   velocity=V(velocity.X*.45,-velocity.Y*.28,velocity.Z*.45)
   spin*=.35
  end
  prop.move(C(pos)*turn)
  return not (landed and velocity.Magnitude<4)
 end]=true
end

-- A person: Passenger or Shadow. pose(frame, limbs, lean) stands them with their feet at frame, facing its -Z.
-- limbs: angle in radians per limb, positive swings it forward. lean tips the trunk forward from the feet.
function Stage:figure(source)
 local model=prepare(source:Clone())
 local home=model:GetPivot()
 local parts,offsets,joints,hinges={}, {}, {}, {}
 for _,limb in LIMBS do
  local p=model:FindFirstChild(limb)
  if p and p:IsA("BasePart") then
   local rest=home:ToObjectSpace(p.CFrame)
   hinges[limb]=C((rest*C(0,p.Size.Y/2,0)).Position)
  end
 end
 for _,p in model:GetDescendants() do
  if p:IsA("BasePart") then
   table.insert(parts,p)
   table.insert(offsets,home:ToObjectSpace(p.CFrame))
   joints[#parts]=hinges[p.Name] and p.Name or false
  end
 end
 local figure={model=model,frames=table.create(#parts)}
 function figure.pose(frame,limbs,lean)
  figure.frame=frame
  local body=frame*Angles(-(lean or 0),0,0)
  for i,offset in offsets do
   local limb=joints[i]
   if limb and limbs and limbs[limb] then
    local hinge=hinges[limb]
    figure.frames[i]=body*hinge*Angles(limbs[limb],0,0)*hinge:Inverse()*offset
   else
    figure.frames[i]=body*offset
   end
  end
  workspace:BulkMoveTo(parts,figure.frames,Enum.BulkMoveMode.FireCFrameChanged)
 end
 -- Swinging limbs for someone who has covered this many studs.
 function figure.stride(frame,travelled,reach,lean)
  local swing=math.sin(travelled*1.15)*reach
  figure.pose(frame,{RightArm=-swing,LeftArm=swing,RightLeg=swing,LeftLeg=-swing},lean)
 end
 -- Lets go of the named parts. Returns them as a prop, still where they were, or nil.
 function figure.drop(names)
  local loose=Instance.new("Model")
  loose.Name="Dropped"
  for i=#parts,1,-1 do
   if table.find(names,parts[i].Name) then
    parts[i].Parent=loose
    loose.PrimaryPart=parts[i]
    table.remove(parts,i)
    table.remove(offsets,i)
    table.remove(joints,i)
   end
  end
  table.clear(figure.frames)
  local prop=loose.PrimaryPart and self:prop(loose,loose:GetPivot()) or nil
  loose:Destroy()
  return prop
 end
 -- 0 = invisible, 1 = as built.
 local built={}
 for _,p in parts do built[p]=p.Transparency end
 function figure.fade(level)
  for _,p in parts do p.Transparency=1-(1-built[p])*level end
 end
 function figure.show(on) model.Parent=on and self.folder or nil end
 figure.pose(home)
 model.Parent=self.folder
 return figure
end

-- Broken panes and doors: every loose piece of the template flies along frame's -Z, bounces once and lies still.
-- options: speed, floor (height of the ground), life (seconds before the pieces fade), scale
function Stage:shatter(source,frame,options)
 local model=prepare(source:Clone())
 if options.scale then model:ScaleTo(options.scale) end
 local home=model:GetPivot()
 local speed,floor,life=options.speed,options.floor,options.life or 4
 local pieces,parts,frames={}, {}, {}
 local keep=Stagecraft.simple() and 2 or 1
 for i,p in model:GetDescendants() do
  if not p:IsA("BasePart") or p.Transparency>=1 then continue end
  if i%keep~=0 then
   p:Destroy()
   continue
  end
  local at=frame*home:ToObjectSpace(p.CFrame)
  local out=frame:PointToObjectSpace(at.Position)
  -- Pieces near the middle take the hit and fly furthest.
  local force=speed*(.55+math.random()*.55)/(1+out.Magnitude*.12)
  table.insert(pieces,{
   pos=at.Position,turn=at.Rotation,clear=p.Transparency,resting=false,
   velocity=frame:VectorToWorldSpace(V(out.X*2.2+(math.random()-.5)*5,3+math.random()*8,-force)),
   axis=V(math.random()-.5,math.random()-.5,math.random()-.5).Unit,spin=5+math.random()*13,
  })
  table.insert(parts,p)
  frames[#parts]=at
 end
 workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
 model.Parent=self.folder
 local age=0
 self.moving[function(dt)
  age+=dt
  local flying=false
  for i,q in pieces do
   if q.resting then continue end
   flying=true
   q.velocity+=GRAVITY*dt
   q.pos+=q.velocity*dt
   q.turn=CFrame.fromAxisAngle(q.axis,q.spin*dt)*q.turn
   if q.pos.Y<=floor+.08 and q.velocity.Y<0 then
    q.pos=V(q.pos.X,floor+.08,q.pos.Z)
    q.resting=math.abs(q.velocity.Y)<9
    q.velocity=V(q.velocity.X*.4,-q.velocity.Y*.25,q.velocity.Z*.4)
    q.spin*=.4
   end
   frames[i]=C(q.pos)*q.turn
  end
  if flying then workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged) end
  if age>life then
   local gone=math.min(1,age-life)
   for i,p in parts do p.Transparency=pieces[i].clear+(1-pieces[i].clear)*gone end
  end
  if age>=life+1 then
   model:Destroy()
   return false
  end
  return true
 end]=true
 return model
end

-- The Night Caller's own body, driven by a local stand-in for his token. While the OpeningCaller attribute is set,
-- Nightfall leaves the body alone. feet(frame) takes ground height; -Z is forward.
local Caller={}
Caller.__index=Caller
function Stage:nightCaller()
 local token=Instance.new("Part")
 token.Anchored=true
 token:SetAttribute("Mode","Quiet")
 me:SetAttribute("OpeningCaller",true)
 self.caller=setmetatable({token=token,draw=require(Storage:WaitForChild("Effigy"))},Caller)
 return self.caller
end
function Caller:feet(frame) self.token.CFrame=frame*C(0,3.1,0) end
function Caller:show(mode,crawling)
 self.token:SetAttribute("Mode",mode)
 self.token:SetAttribute("Walk",crawling==true)
 -- Two seconds of fade-in at once: he is simply there.
 self.draw(self.token,2)
end
function Caller:act(name,target)
 self.token:SetAttribute("ActTarget",target)
 self.token:SetAttribute("ActAt",name and workspace:GetServerTimeNow() or nil)
 self.token:SetAttribute("Act",name)
end
function Caller:vanish()
 self:act(nil)
 self.token:SetAttribute("Mode","Quiet")
 self.draw(self.token,10)
end
function Caller:step(dt) self.draw(self.token,dt) end
function Caller:destroy()
 pcall(self.vanish,self)
 self.token:Destroy()
 me:SetAttribute("OpeningCaller",nil)
end
return Stagecraft
