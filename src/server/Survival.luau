-- Round-owned tools. No client chooses another player, an impact point, or a passage destination.
local Storage=game:GetService("ReplicatedStorage")
local Config=require(Storage.Config)
local V=Vector3.new
local now=function() return workspace:GetServerTimeNow() end
local function news(c,p,msg) c.signal:FireClient(p,"News",msg) end
local Kit={}
Kit.__index=Kit
local caps={Bottle=2,Camera=1,Trap=1}
local function room(p) return (p:GetAttribute("FieldRoom") or "")~="" end
local function hands(c,p,monitor)
 local e=c.crew[p]
 return c.live and c.root(p) and e.role~="Keeper" and not e.carry and not e.hiding and not e.fuse and not e.monitor
  and not e.vent and (not room(p) or (monitor and p:GetAttribute("FieldRoom")=="Underground"))
  and (p:GetAttribute("FieldUse") or "")=="" and now()>=(p:GetAttribute("VaultReadyAt") or 0)
end

function Kit.new(c)
 setmetatable(c,Kit)
 c.devices,c.feeds,c.gates,c.bars,c.traps,c.blocks={},{},{},{},{},{}
 local remote=Instance.new("RemoteEvent")
 remote.Name="Survival"
 remote.Parent=c.night
 c.remote=remote
 local expansion=c.town:FindFirstChild("Expansion")
 local tools=expansion and expansion:FindFirstChild("Tools")
 if not tools then c.enabled=false return c end
 local function register(part,model)
  local use=part and part:FindFirstChild("Use")
  if not use then return end
  use.Enabled=false
  c.devices[part]=use
  c.listen(use,function(p) return c:interact(p,part,model) end)
 end
 for _,o in tools:GetDescendants() do
  if o:IsA("Model") and o.Name=="Barricade" then
   local ref=o:FindFirstChild("Door")
   for _,door in c.doors do
    if ref and ref.Value==door.panel and typeof(o:GetAttribute("Blocked"))=="CFrame" and o.PrimaryPart then
     c.bars[o]={door=door,home=o:GetPivot()}
     register(o.PrimaryPart,o)
     break
    end
   end
  elseif o:IsA("BasePart") then
   if o.Name=="CCTV" then
    table.insert(c.feeds,{view=o.CFrame,name=o:GetAttribute("Label") or o:GetAttribute("Area")})
   elseif o.Name=="Vent" and o:GetAttribute("Pair") then
    local id=o:GetAttribute("Pair")
    local link=c.gates[id] or {}
    table.insert(link,o)
    c.gates[id]=link
    register(o)
   elseif o.Name=="Supplies" or o.Name=="Monitor" then register(o) end
  end
 end
 table.sort(c.feeds,function(a,b) return a.view.Position.X<b.view.Position.X end)
 if c.enabled then
  c.ai.blockedStep=function(from,to)
   for d in c.blocks do
    local x,y=d.closed:PointToObjectSpace(from),d.closed:PointToObjectSpace(to)
    if x.Z*y.Z<=0 and math.abs(x.X)<4 and math.abs(x.Y)<5.5 then c:push(d) return true end
   end
   return false
  end
  remote.OnServerEvent:Connect(function(p,kind,look)
   local e=c.crew[p]
   if not c.live or not e or now()<(e.toolNext or 0) then return end
   e.toolNext=now()+.16
   if kind=="Exit" then c:close(p)
   elseif kind=="Drop" then c:drop(e.carriedBy or p)
   elseif kind=="Breath" then c:breath(p)
   elseif caps[kind] then c:use(p,kind,look) end
  end)
 end
 return c
end

function Kit:restock(p)
 if not self.live or not self.root(p) or self.crew[p].role=="Keeper" then return false end
 local changed=false
 for kind,n in caps do
  if (p:GetAttribute("Tool"..kind) or 0)<n then p:SetAttribute("Tool"..kind,n) changed=true end
 end
 return changed
end

function Kit:unblock(model,spent)
 local b=self.bars[model]
 local door=b.door
 if door.barricade==model then
  self.blocks[door]=nil
  door.barricade=nil
  door.panel:SetAttribute("Barricaded",nil)
  door.panel.Use.Enabled=not door.broken
 end
 b.since,b.last=nil,nil
 model:PivotTo(b.home)
 model.PrimaryPart.Use.ActionText="Barricade"
 model.PrimaryPart.Use.Enabled=self.live and not spent
end

function Kit:push(d)
 local model=d.barricade
 local b=self.bars[model]
 if not b then return end
 local t=now()
 -- Hunter swings have a 1.5 second cooldown. Repeated hits must be able to break through too.
 if not b.last or t-b.last>(self.keeper() and 2.6 or 1) then b.since=t end
 b.last=t
 if t-(d.rattleNext or 0)>=0 then
  d.rattleNext=t+.75
  d.panel:SetAttribute("RattleAt",t)
 end
 if t-b.since>3.2 then
  self:unblock(model,true)
  self.remote:FireAllClients("Break",d.panel.Position)
 end
end

local function landing(c,gate)
 local pos=gate:GetAttribute("Landing")
 if typeof(pos)=="CFrame" then return pos end
 local dir=gate.CFrame.LookVector*V(1,0,1)
 if dir.Magnitude<.1 then return end
 local at=gate.Position+dir.Unit*4
 local hit=workspace:Raycast(at+V(0,2,0),V(0,-11,0),c.blockers)
 if not hit or hit.Normal.Y<.75 then return end
 local root=hit.Position+V(0,3,0)
 return CFrame.lookAt(root,root+dir.Unit)
end

function Kit:interact(p,part,model)
 local use=self.devices[part]
 if not use or not use.Enabled or not hands(self,p,part.Name=="Monitor") then return false end
 local e,t=self.crew[p],now()
 local pos=e.root.Position
 if (pos-part.Position).Magnitude>use.MaxActivationDistance+1 or t<(e.touchNext or 0)
  or not self.clear(pos,part.Position,model or part) then return false end
 e.touchNext=t+.35
 if model then
  local b=self.bars[model]
  local d=b.door
  if d.barricade==model then self:unblock(model,false) return true end
  if d.barricade or d.broken or d.open or d.panel:GetAttribute("Locked") or d.room or t<d.lock then
   news(self,p,"Close and unlock the door first")
   return false
  end
  d.barricade=model
  d.smashAt=nil
  self.blocks[d]=true
  d.panel:SetAttribute("Barricaded",true)
  d.panel.Use.Enabled=false
  model:PivotTo(model:GetAttribute("Blocked"))
  use.ActionText="Move aside"
  self.noise(p,.5)
 elseif part.Name=="Supplies" then
  if t<(e.supplyAt or 0) then news(self,p,"Restock in "..math.ceil(e.supplyAt-t).."s") return false end
  if not self:restock(p) then news(self,p,"Your kit is full") return false end
  e.supplyAt=t+75
  news(self,p,"Restocked bottles, camera and tripwire")
 elseif part.Name=="Monitor" then
  if #self.feeds==0 then return false end
  e.monitor={from=pos,untilTime=t+25,room=p:GetAttribute("FieldRoom") or ""}
  p:SetAttribute("SecurityFeed",true)
  self.remote:FireClient(p,"Feeds",self.feeds)
 elseif part.Name=="Vent" then
  local pair=self.gates[part:GetAttribute("Pair")]
  if #pair~=2 or t<(e.ventAt or 0) or p:GetAttribute("BusKey") then
   news(self,p,"Duct unavailable")
   return false
  end
  local goal=landing(self,pair[1]==part and pair[2] or pair[1])
  if not goal then return false end
  e.vent={goal=goal,finish=t+1.45,lit=p:GetAttribute("LightOn")}
  e.ventAt=t+12
  e.root.Anchored=true
  self.cloak(e,true)
  self.noise(p,.45)
  p:SetAttribute("Venting",true)
  p:SetAttribute("LightOn",false)
  self.remote:FireClient(p,"Duct",part.CFrame,goal.Position,e.vent.finish)
 else return false end
 return true
end

function Kit:close(p)
 local e=self.crew[p]
 if e and e.monitor then e.monitor=nil p:SetAttribute("SecurityFeed",nil) end
end

function Kit:exitVent(p,arrive)
 local e=self.crew[p]
 if not e or not e.vent then return end
 if e.root.Parent then
  if arrive then e.root.CFrame=e.vent.goal end
  e.root.Anchored=false
  e.root.AssemblyLinearVelocity=Vector3.zero
 end
 self.cloak(e,false)
 if arrive and e.vent.lit and e.battery>0 then p:SetAttribute("LightOn",true) end
 e.vent=nil
 p:SetAttribute("Venting",nil)
end

function Kit:endBreath(p)
 local e=self.crew[p]
 if not e or not e.breath then return end
 e.breath=nil
 e.breatheAt=now()+10
 p:SetAttribute("HoldingBreath",nil)
 p:SetAttribute("BreathUntil",nil)
 p:SetAttribute("BreathReady",e.breatheAt)
end

function Kit:breath(p)
 local e=self.crew[p]
 if not self.live or not self.root(p) or not e.hiding or e.role=="Keeper" then return false end
 if e.breath then self:endBreath(p) return true end
 if now()<(e.breatheAt or 0) or e.energy<12 then return false end
 e.breath=now()+math.min(6,e.energy/10)
 p:SetAttribute("HoldingBreath",true)
 p:SetAttribute("BreathUntil",e.breath)
 return true
end

function Kit:down(p)
 if not self.live then return end
 local e=self.crew[p]
 local prompt=Instance.new("ProximityPrompt")
 prompt.Name="Carry"
 prompt.ActionText="Carry"
 prompt.ObjectText=p.DisplayName
 prompt.HoldDuration=.65
 prompt.MaxActivationDistance=7
 prompt.RequiresLineOfSight=false
 prompt.KeyboardKeyCode=Enum.KeyCode.H
 prompt.GamepadKeyCode=Enum.KeyCode.ButtonR2
 prompt.UIOffset=Vector2.new(0,72)
 prompt.Triggered:Connect(function(other) self:carry(other,p) end)
 prompt.Parent=e.root
 e.lift=prompt
end

function Kit:carry(p,other)
 local e,target=self.crew[p],self.crew[other]
 if not hands(self,p) or not target or target.status~="Down" or target.carriedBy or not target.lift
  or not target.root.Parent or (e.root.Position-target.root.Position).Magnitude>8
  or not self.clear(e.root.Position,target.root.Position) then return false end
 e.carry=other
 target.carriedBy=p
 target.root.Anchored=true
 target.lift.Enabled=false
 target.rescue.Enabled=false
 p:SetAttribute("Carrying",other.UserId)
 other:SetAttribute("CarriedBy",p.UserId)
 return true
end

function Kit:drop(p)
 local e=self.crew[p]
 if not e or not e.carry then return end
 local other=e.carry
 local target=self.crew[other]
 e.carry=nil
 p:SetAttribute("Carrying",nil)
 other:SetAttribute("CarriedBy",nil)
 if not target then return end
 target.carriedBy=nil
 if target.root.Parent then
  if e.root.Parent then target.root.CFrame=e.root.CFrame end
  target.root.Anchored=false
  target.root.AssemblyLinearVelocity=Vector3.zero
 end
 if target.lift then target.lift.Enabled=true end
 if target.rescue then target.rescue.Enabled=true end
end

local function monster(c)
 local keeper=c.keeper()
 if keeper then return c.root(keeper),keeper end
 if c.ai.state~="Quiet" and c.ai.state~="Take" then return c.ai.token end
 return nil
end

function Kit:camera(p,eye,look)
 self.remote:FireAllClients("Photo",eye,p)
 self.noise(p,.45)
 local target,hunter=monster(self)
 if not target then return end
 local delta=target.Position-eye
 if delta.Magnitude>30 or delta.Magnitude>.5 and delta.Unit:Dot(look)<.77 or not self.clear(eye,target.Position) then return end
 local t=now()
 if hunter then
  if t<(hunter:GetAttribute("BlindedUntil") or 0)+((Config.Flash or {}).Rest or 6) then return end
  hunter:SetAttribute("BlindedUntil",t+1.8)
  self.ai:act("Flinch",eye,1.8)
 elseif not self.ai:blind(t,1.8,eye) then return end
 news(self,p,"Dazed • Run!")
end

function Kit:bottle(eye,look)
 local points={eye}
 local h=.05
 local v=look*47+V(0,11,0)
 for i=1,26 do
  local t=i*h
  local pos=eye+v*t-V(0,32*t*t,0)
  local prev=points[#points]
  local hit=workspace:Raycast(prev,pos-prev,self.blockers)
  table.insert(points,hit and hit.Position+hit.Normal*.15 or pos)
  if hit then break end
 end
 self.remote:FireAllClients("Throw",points,h)
 local generation=self.generation
 task.delay(h*(#points-1),function()
  if not self.live or self.generation~=generation then return end
  local pos=points[#points]
  self.night:SetAttribute("LurePos",pos)
  local t=now()
  self.night:SetAttribute("BottleAt",t)
  self.night:SetAttribute("LureTime",t)
  self.remote:FireAllClients("Shatter",pos)
 end)
end

function Kit:arm(p,root)
 local art=Storage:FindFirstChild("ExpansionArt")
 local template=art and art:FindFirstChild("Trap")
 local dir=root.CFrame.LookVector*V(1,0,1)
 if not template or dir.Magnitude<.5 or self.traps[p] then return false end
 local pos=root.Position+dir.Unit*4
 local hit=workspace:Raycast(pos,V(0,-6,0),self.blockers)
 if not hit or hit.Normal.Y<.85 or math.abs(root.Position.Y-hit.Position.Y-3)>1.7 then return false end
 local cf=CFrame.lookAt(hit.Position,hit.Position+dir.Unit)
 local center=hit.Position+V(0,.55,0)
 if not self.clear(root.Position,center) then return false end
 for _,side in {-1,1} do
  local tip=center+cf.RightVector*side*3.5
  local floor=workspace:Raycast(tip+V(0,.6,0),V(0,-2,0),self.blockers)
  if not floor or math.abs(floor.Position.Y-hit.Position.Y)>.55 or not self.clear(center,tip) then return false end
 end
 local model=template:Clone()
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then o.Anchored=true o.CanCollide=false o.CanQuery=false o.CanTouch=false end
 end
 model:PivotTo(cf)
 model.Parent=workspace
 self.traps[p]={model=model,cf=cf,expires=now()+90}
 return true
end

function Kit:use(p,kind,look)
 if not hands(self,p) or not caps[kind] then return false end
 local e,t=self.crew[p],now()
 local count=p:GetAttribute("Tool"..kind) or 0
 if count<=0 or t<(e.useAt or 0) then return false end
 local root=e.root
 local eye=root.Position+V(0,1,0)
 if kind=="Trap" then
  if not self:arm(p,root) then
   news(self,p,self.traps[p] and "Tripwire already armed" or "Face a clear, flat stretch of ground")
   return false
  end
  news(self,p,"Tripwire armed • 90s")
 else
  if typeof(look)~="Vector3" or not (math.abs(look.Magnitude-1)<.02) or look:Dot(root.CFrame.LookVector)<-.15 then return false end
  if kind=="Bottle" then self:bottle(eye,look.Unit) else self:camera(p,eye,look.Unit) end
 end
 p:SetAttribute("Tool"..kind,count-1)
 e.useAt=t+.7
 return true
end

function Kit:step(t)
 if not self.live then return end
 for p,e in self.crew do
  local r=self.root(p)
  if e.breath and (not r or not e.hiding or t>=e.breath or e.energy<=0) then self:endBreath(p) end
  if e.vent and (not r or t>=e.vent.finish) then self:exitVent(p,r~=nil) end
  if e.monitor and (not r or t>=e.monitor.untilTime or (r.Position-e.monitor.from).Magnitude>3
   or (p:GetAttribute("FieldRoom") or "")~=e.monitor.room) then self:close(p) end
  if e.carry then
   local target=self.crew[e.carry]
   if not r or not target or target.status~="Down" or not target.root.Parent or room(p) then self:drop(p)
   else target.root.CFrame=r.CFrame*CFrame.new(0,1.05,.65)*CFrame.Angles(0,math.pi*.5,0) end
  end
 end
 local target=monster(self)
 for p,wire in self.traps do
  local d=target and wire.cf:PointToObjectSpace(target.Position)
  local triggered=d and math.abs(d.X)<3.9 and math.abs(d.Z)<1.7 and d.Y>=-1 and d.Y<6.5
   and self.clear(wire.cf.Position+V(0,.75,0),target.Position)
  if triggered then
   for q,e in self.crew do
    if e.role~="Keeper" and (e.status=="Playing" or e.status=="Down") then
     self.remote:FireClient(q,"Trip",wire.cf.Position)
     news(self,q,"Tripwire • Night Caller detected")
    end
   end
  end
  if triggered or t>=wire.expires then
   self.traps[p]=nil
   wire.model:Destroy()
  end
 end
end

function Kit:release(p,reset)
 local e=self.crew[p]
 if not e then return end
 self:drop(e.carriedBy or p)
 self:close(p)
 self:exitVent(p,false)
 self:endBreath(p)
 if e.lift then e.lift:Destroy() e.lift=nil end
 if reset then
  local trap=self.traps[p]
  if trap then trap.model:Destroy() self.traps[p]=nil end
  for kind in caps do p:SetAttribute("Tool"..kind,nil) end
  p:SetAttribute("BreathReady",nil)
 end
end

function Kit:start()
 if not self.enabled then return end
 self.generation=(self.generation or 0)+1
 self.live=true
 for _,use in self.devices do use.Enabled=true end
 for p,e in self.crew do
  if e.role~="Keeper" and e.status=="Playing" then
   for kind in caps do p:SetAttribute("Tool"..kind,1) end
  end
 end
end

function Kit:stop()
 if not self.live then return end
 self.live=false
 self.night:SetAttribute("BottleAt",nil)
 for p in self.crew do self:release(p,true) end
 for _,use in self.devices do use.Enabled=false end
 for model in self.bars do self:unblock(model,false) end
end
return Kit
