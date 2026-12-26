-- Exploration: supply vans (a random few each night), the attic and the cellar, five notes, three field items and the
-- team's optional distress signal. Rules and tuning are in FieldBook; the geometry is town.Field:
--   Van1..Van3 (Models, each with a Cache), AtticIn/AtticOut/CellarIn/CellarOut (each with a Landing attachment: where a
--   root stands when it arrives there), Attic/Cellar (Models, each with a Cache; the attic's is also the radio), Note1..5.
--   Every one of those parts has a ProximityPrompt "Use", off until the night starts.
-- The distress signal: an antenna coil in one of tonight's vans, a crystal in the cellar, then tuning the attic radio.
-- Sent = every survivor of the night gets FieldBonus tickets and the team a charge (Rounds.FieldAction "Reward").
-- Rounds owns the Night Caller, doors and charge: ServerScriptService.Rounds.FieldAction:Invoke(player,"Flash"|"Pick"|
-- "Reward",target) does the rest and returns true if it worked.
-- Player attributes: FieldFlash, FieldPick, FieldGlow (counts), FieldRoom ("Attic"|"Cellar"|""), FieldLeave (server time
-- he must be out), FieldUse/FieldUntil (picking a lock), FieldBonus (tickets; stays until the next night is prepared).
-- Night attributes: FieldCoil, FieldCrystal, FieldNotes, FieldTune (0-1), FieldTuning, FieldSent.
-- Remote Night.Field: client ("Flash"|"Glow",look) and ("Pick"); server messages are listed in Field.client.
-- Tuning: Config.Field={Enabled,InTests} or Config attributes Field_Enabled / Field_InTests. Studio tests that set
-- workspace.LastBusTest play without any of this unless InTests is true.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Book=require(script.Parent:WaitForChild("FieldBook"))
local town=workspace:WaitForChild("Briar Glen")
local remote=night:FindFirstChild("Field") or Instance.new("RemoteEvent")
remote.Name="Field" remote.Parent=night
local hooked=Run:IsStudio() and workspace:GetAttribute("LastBusTest")
local function option(name)
 local t=Config.Field
 if type(t)=="table" and t[name]~=nil then return t[name] end
 return Config["Field_"..name]
end
local now=function() return workspace:GetServerTimeNow() end
local V=Vector3.new
local rng=Random.new()
local field=town:FindFirstChild("Field")
-- Geometry ---------------------------------------------------------------------------------------------------
local function piece(name,class,parent)
 local o=(parent or field) and (parent or field):FindFirstChild(name)
 if o and o:IsA(class) then return o end
 warn("Last Bus field: "..name.." is missing from "..(parent and parent.Name or "Field"))
 return nil
end
local spots={} -- every prompt we run: {part, use, action (built text)}
local function spot(part,pressed)
 local use=part and part:FindFirstChild("Use")
 if not use or not use:IsA("ProximityPrompt") then
  if part then warn("Last Bus field: no Use prompt on "..part:GetFullName()) end
  return nil
 end
 use.Enabled=false
 local s={part=part,use=use,action=use.ActionText}
 use.Triggered:Connect(function(p) pressed(p,s) end)
 table.insert(spots,s)
 return s
end
local shown={} -- model -> the looks we took away from it
local function show(model,on)
 model:SetAttribute("Active",on)
 if on then
  for o,props in shown[model] or {} do
   for k,v in props do o[k]=v end
  end
  shown[model]=nil
 elseif not shown[model] then
  local old={}
  for _,o in model:GetDescendants() do
   if o:IsA("BasePart") then
    old[o]={Transparency=o.Transparency,CanCollide=o.CanCollide,CanQuery=o.CanQuery,CastShadow=o.CastShadow}
    o.Transparency=1 o.CanCollide=false o.CanQuery=false o.CastShadow=false
   elseif o:IsA("Decal") then
    old[o]={Transparency=o.Transparency}
    o.Transparency=1
   elseif o:IsA("Light") or o:IsA("SurfaceGui") or o:IsA("BillboardGui") or o:IsA("ParticleEmitter") or o:IsA("Beam") then
    old[o]={Enabled=o.Enabled}
    o.Enabled=false
   end
  end
  shown[model]=old
 end
end
if option("Enabled")==false or (hooked and option("InTests")~=true) or not field then
 -- Nothing to run: no half-working vans in the street either.
 if not field and not hooked and option("Enabled")~=false then warn("Last Bus field: this place has no town.Field") end
 for i=1,3 do
  local van=field and field:FindFirstChild("Van"..i)
  if van and van:IsA("Model") then show(van,false) end
 end
 return
end
-- Where something is, in words (like the key clues): the house it belongs to, else the nearest relay.
local function placeName(pos)
 local best,bd
 local lots,relays=town:FindFirstChild("Lots"),town:FindFirstChild("Relays")
 for _,lot in lots and lots:GetChildren() or {} do
  if lot:IsA("Model") then
   local d=((lot:GetPivot().Position-pos)*V(1,0,1)).Magnitude
   if d<46 and (not bd or d<bd) then best,bd=lot.Name,d end
  end
 end
 if best then return (bd<24 and "at " or "by ")..best end
 for _,r in relays and relays:GetChildren() or {} do
  if r:IsA("BasePart") then
   local d=(r.Position-pos).Magnitude
   if not bd or d<bd then best,bd=r.Name,d end
  end
 end
 return best and "near the "..best.." relay" or "somewhere in town"
end
-- State ------------------------------------------------------------------------------------------------------
local pockets={} -- player -> tonight's entry. A new table every night, so late replies can't touch the next one.
-- What someone already did tonight, by user id: leaving and coming back resets nothing.
local history={} -- user id -> {taken={cache->true}, visits=0, readyAt=0}
local live,round=false,nil
local signal={}
local caches,rooms,vans,notes={}, {}, {}, {}
local radio=nil
local loose=Instance.new("Folder")
loose.Name="FieldLoose" loose.Parent=workspace
local sticks={} -- lit glow sticks, oldest first: {model, owner, ends}
local function tell(p,...) if p.Parent then remote:FireClient(p,...) end end
local function survivor(p)
 local s=p:GetAttribute("Status")
 return p:GetAttribute("Role")~="Keeper" and not p:GetAttribute("InDepot") and (s=="Playing" or s=="Down")
end
local function tellAll(...) for _,p in Players:GetPlayers() do if survivor(p) then remote:FireClient(p,...) end end end
local function playing(p) return live and survivor(p) and p:GetAttribute("Status")=="Playing" end
-- On their feet with free hands: not hiding, not at a fuse box, not at a lock.
local function free(p)
 return playing(p) and not p:GetAttribute("Hiding") and not p:GetAttribute("Carrying")
  and not p:GetAttribute("SecurityFeed") and not p:GetAttribute("Venting") and (p:GetAttribute("Fixing") or "")==""
end
local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function publish(p)
 if not p.Parent then return end
 local e=pockets[p]
 for _,k in Book.Kinds do p:SetAttribute("Field"..k,e and e[k] or 0) end
end
local function setRoom(p,room,ends)
 if p:GetAttribute("FieldRoom")=="Underground" then return end
 p:SetAttribute("FieldRoom",room and room.name or "")
 p:SetAttribute("FieldLeave",ends or 0)
end
local function drop(p)
 pockets[p]=nil
 if not p.Parent then return end
 publish(p)
 setRoom(p,nil)
 p:SetAttribute("FieldUse","")
end
local function past(p)
 local h=history[p.UserId]
 if not h then
  h={taken={},visits=0,readyAt=0}
  history[p.UserId]=h
 end
 return h
end
-- Rounds.FieldAction. Returns whether it worked, and whether it could be asked at all.
local warned=false
local function act(p,what,target)
 local rounds=script.Parent:FindFirstChild("Rounds")
 local f=rounds and rounds:FindFirstChild("FieldAction")
 if not f or not f:IsA("BindableFunction") then
  if not warned then warned=true warn("Last Bus field: Rounds.FieldAction is missing") end
  return false,false
 end
 local ok,done=pcall(function() return f:Invoke(p,what,target) end)
 if not ok then warn("Last Bus field: "..tostring(done)) end
 return ok and done==true,ok
end
-- Reach and danger -------------------------------------------------------------------------------------------
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town}
walls.RespectCanCollide=true
local ground=RaycastParams.new()
ground.FilterType=Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances={town,workspace.Terrain}
ground.RespectCanCollide=true
ground.IgnoreWater=true
-- Close enough to press the prompt on `part`, with no wall in between. Parts of `owner` don't count as a wall.
local function reach(p,part,owner)
 local r=rootOf(p)
 local use=part:FindFirstChild("Use")
 if not r or not use then return false end
 local q,h=part.CFrame:PointToObjectSpace(r.Position),part.Size/2
 local at=part.CFrame:PointToWorldSpace(V(math.clamp(q.X,-h.X,h.X),math.clamp(q.Y,-h.Y,h.Y),math.clamp(q.Z,-h.Z,h.Z)))
 if (r.Position-at).Magnitude>use.MaxActivationDistance+2.5 then return false end
 local hit=workspace:Raycast(r.Position,at-r.Position,walls)
 return not hit or hit.Instance==part or (owner and hit.Instance:IsDescendantOf(owner)) or (hit.Position-at).Magnitude<1.8
end
-- The Night Caller (AI token or player) within `range` of pos: near, and whether he is after someone.
local function danger(pos,range)
 local marks=town:FindFirstChild("Marks")
 local token=marks and marks:FindFirstChild("Presence")
 if token and token:IsA("BasePart") and (token.Position-pos).Magnitude<range then
  local mode=token:GetAttribute("Mode")
  if mode=="Hunt" then return true,true end
  if mode and mode~="Quiet" then return true,false end
 end
 for _,p in Players:GetPlayers() do
  local r=p:GetAttribute("Role")=="Keeper" and p:GetAttribute("Status")=="Playing" and rootOf(p)
  if r and (r.Position-pos).Magnitude<range then return true,true end
 end
 return false,false
end
-- Attic and cellar -------------------------------------------------------------------------------------------
local function landing(part) return part.Landing.WorldPosition end
local function move(p,pos)
 local c,r=p.Character,rootOf(p)
 if not c or not r then return false end
 task.spawn(function() pcall(function() p:RequestStreamAroundAsync(pos,3) end) end)
 r.AssemblyLinearVelocity=Vector3.zero
 r.AssemblyAngularVelocity=Vector3.zero
 -- Same way round as before, so the camera doesn't jump.
 c:PivotTo((CFrame.new(pos)*r.CFrame.Rotation)*r.CFrame:ToObjectSpace(c:GetPivot()))
 return true
end
local function within(room,pos)
 if (pos-landing(room.out.part)).Magnitude<14 then return true end
 if not room.model then return false end
 local cf,size=room.model:GetBoundingBox()
 local q=cf:PointToObjectSpace(pos)
 return math.abs(q.X)<=size.X/2+8 and math.abs(q.Y)<=size.Y/2+8 and math.abs(q.Z)<=size.Z/2+8
end
local function occupy(p,e,room)
 local t=now()
 e.room,e.movedAt,e.warned=room,t,0
 e.leaveAt=t+Book.Stay
 setRoom(p,room,e.leaveAt)
end
-- Out of a room, however it happened. The rest before the next visit starts now.
local function vacate(p,e)
 e.room,e.held=nil,nil
 past(p).readyAt=now()+Book.Rest
 setRoom(p,nil)
end
local function enter(p,room)
 if (p:GetAttribute("FieldRoom") or "")~="" then return false end
 local e=pockets[p]
 local t=now()
 if not e or e.busy or e.room or not free(p) or t<e.movedAt+.8 or not reach(p,room.into.part) then return false end
 local h=past(p)
 local at=rootOf(p).Position
 local near,hunting=danger(at,Book.Chase)
 local why=if p:GetAttribute("BusKey") then "Key" elseif near and hunting then "Chased"
  elseif h.visits>=Book.Visits then "Shut" elseif t<h.readyAt then "Rest" else nil
 if why then
  tell(p,"No",why,math.ceil(h.readyAt-t))
  return false
 end
 if not move(p,landing(room.out.part)) then return false end
 h.visits+=1
 occupy(p,e,room)
 tell(p,"Moved",room.name,"In")
 return true
end
local function leave(p,room,how)
 local e=pockets[p]
 if not e or not move(p,landing(room.into.part)) then return false end
 vacate(p,e)
 e.movedAt=now()
 tell(p,"Moved",room.name,how)
 return true
end
-- The way out always works, also for someone who got in without the hatch.
local function exit(p,room)
 local e=pockets[p]
 local t=now()
 if not e or e.busy or not free(p) or t<e.movedAt+.8 or not reach(p,room.out.part) then return false end
 -- He is right outside: say so once, then let them decide.
 if danger(landing(room.into.part),Book.Camped) and t>(e.peekUntil or 0) then
  e.peekUntil=t+8
  tell(p,"Outside",room.name)
  return false
 end
 return leave(p,room,"Out")
end
-- Every step: nobody stays longer than Stay s, and nobody is thrown straight into his arms.
local function watchRooms(p,e,t)
 local r=rootOf(p)
 if not r then return end
 local room=e.room
 if not room then
  -- In there without having used the hatch (or the move was undone on the way): the clock runs all the same.
  if t<e.movedAt+1.5 then return end
  for _,x in rooms do
   if (r.Position-landing(x.out.part)).Magnitude<5 then occupy(p,e,x) end
  end
  return
 end
 if t>e.movedAt+1.5 and not within(room,r.Position) then vacate(p,e) return end
 -- Down in there: back to where the others can help.
 if p:GetAttribute("Status")=="Down" then leave(p,room,"Forced") return end
 local left=e.leaveAt-t
 for i,s in Book.Warn do
  if left<=s and e.warned<i then
   e.warned=i
   tell(p,"Warn",room.name,math.max(1,math.ceil(left)))
  end
 end
 if left>0 then return end
 local camped=danger(landing(room.into.part),Book.Camped)
 if camped and t<e.leaveAt+Book.Hold then
  if not e.held then e.held=true tell(p,"Outside",room.name) end
  return
 end
 if not leave(p,room,"Forced") or not camped then return end
 local rounds=script.Parent:FindFirstChild("Rounds")
 local grant=rounds and rounds:FindFirstChild("GrantSupply")
 if grant then task.spawn(function() pcall(function() grant:Invoke(p,"Safe") end) end) end
end
-- The distress signal ----------------------------------------------------------------------------------------
local function prompts()
 local ready=signal.Coil and signal.Crystal and not signal.sent
 for _,c in caches do
  c.spot.use.Enabled=live and c.on and (c.stock>0 or c.holds~=nil or (c==radio and not signal.sent))
  c.spot.use.ActionText=if c==radio and ready then "Tune the radio" else c.spot.action
 end
end
local function find(p,kind)
 signal[kind]=true
 night:SetAttribute("Field"..kind,true)
 tellAll("Signal",kind,p.DisplayName)
end
local function sent(p)
 signal.sent=true
 night:SetAttribute("FieldTune",1)
 night:SetAttribute("FieldTuning",false)
 night:SetAttribute("FieldSent",true)
 table.clear(signal.tuners)
 prompts()
 -- Everyone who set out tonight and is still in the server, whatever became of them.
 for _,o in Players:GetPlayers() do
  local s=o:GetAttribute("Status")
  if history[o.UserId] and o:GetAttribute("Role")~="Keeper" and (survivor(o) or s=="Escaped" or s=="Taken" or s=="Out") then
   o:SetAttribute("FieldBonus",Book.Tickets)
  end
 end
 local tonight=round
 task.spawn(function()
  local charged=act(p,"Reward",nil)
  if live and round==tonight then tellAll("Signal","Sent",p.DisplayName,Book.Tickets,charged) end
 end)
end
local function tune(p)
 if signal.sent then return end
 if not signal.Coil or not signal.Crystal then
  tell(p,"Radio",signal.Coil==true,signal.Crystal==true)
  return
 end
 if signal.tuners[p] then return end
 signal.tuners[p]=true
 tell(p,"Tuning",math.ceil((1-signal.progress)*Book.tuneTime(signal.notes)))
end
local function tuneStep(dt)
 local n,who=0,nil
 for p in signal.tuners do
  local e,r=pockets[p],rootOf(p)
  if e and r and free(p) and e.room==radio.room and (r.Position-radio.part.Position).Magnitude<=Book.Tune.Reach then
   n+=1
   who=who or p
  else
   signal.tuners[p]=nil
   if e and playing(p) then tell(p,"Lost") end
  end
 end
 if night:GetAttribute("FieldTuning")~=(n>0) then night:SetAttribute("FieldTuning",n>0) end
 if n==0 then return end
 -- Two pairs of hands are faster, a crowd is not.
 signal.progress+=dt/Book.tuneTime(signal.notes)*(n>1 and 1.5 or 1)
 night:SetAttribute("FieldTune",math.min(1,math.floor(signal.progress*20)/20))
 if signal.progress>=1 then sent(who) end
end
-- Caches and notes -------------------------------------------------------------------------------------------
local function search(p,c)
 local e=pockets[p]
 local t=now()
 if not e or not c.on or e.busy or t<e.searchAt or not free(p) then return false end
 if e.room~=c.room or not reach(p,c.part,c.model) then return false end
 e.searchAt=t+.5
 local found=false
 if c.holds then
  local kind=c.holds
  c.holds=nil
  find(p,kind)
  found=true
 end
 local mine=past(p).taken
 if c.stock>0 and not mine[c] then
  local got=Book.roll(c.rare and Book.Loot.Rare or Book.Loot.Van,e,c.rare and 2 or 1,rng)
  if #got>0 then
   c.stock-=1
   mine[c]=true
   for _,k in got do e[k]=math.min(Book.Max[k],e[k]+Book.Give[k]) end
   publish(p)
   tell(p,"Found",got)
   found=true
  else tell(p,"Full") end
 elseif not found and (c~=radio or signal.sent) then
  tell(p,mine[c] and "Mine" or "Empty")
 end
 if c==radio then tune(p) end
 prompts()
 return found
end
local function read(p,n)
 local e=pockets[p]
 local t=now()
 if not e or t<e.searchAt or not free(p) or not reach(p,n.part) then return false end
 e.searchAt=t+.5
 local fresh=not signal.read[n.id]
 if fresh then
  signal.read[n.id]=true
  signal.notes+=1
  night:SetAttribute("FieldNotes",signal.notes)
 end
 tell(p,"Note",n.id,Book.note(n.id,signal.places),signal.notes)
 if fresh then
  for _,o in Players:GetPlayers() do
   if o~=p and survivor(o) then tell(o,"Signal","Note",p.DisplayName,signal.notes) end
  end
 end
 return true
end
-- Throwing ---------------------------------------------------------------------------------------------------
local function lay(p,pos)
 local own=0
 for _,s in sticks do if s.owner==p.UserId then own+=1 end end
 for i,s in sticks do
  if #sticks<Book.GlowAll and own<Book.GlowEach then break end
  if #sticks>=Book.GlowAll or s.owner==p.UserId then
   s.model:Destroy()
   table.remove(sticks,i)
   break
  end
 end
 local art=Storage:FindFirstChild("PolishArt")
 local source=art and art:FindFirstChild("GlowStick")
 local model=source and source:Clone() or Instance.new("Model")
 local body=model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart",true)
 if not body then
  body=Instance.new("Part")
  body.Size=V(.22,.22,1.1)
  body.Material=Enum.Material.Neon
  body.Color=Color3.fromRGB(125,230,198)
  body.Parent=model
  model.PrimaryPart=body
 end
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then
   o.Anchored=true o.CanCollide=false o.CanTouch=false o.CanQuery=false o.CastShadow=false
  end
 end
 local light=model:FindFirstChildWhichIsA("PointLight",true)
 if not light then
  light=Instance.new("PointLight")
  light.Color=Color3.fromRGB(125,230,198)
  light.Parent=body
 end
 light.Range=18 light.Brightness=1.7 light.Shadows=false light.Enabled=true
 model.Name="Glow stick"
 model:PivotTo(CFrame.new(pos)*CFrame.Angles(0,rng:NextNumber(0,6.28),0))
 model.Parent=loose
 table.insert(sticks,{model=model,owner=p.UserId,ends=now()+Book.GlowTime,light=light})
end
local function burst(p,e,pos)
 local hit,asked=act(p,"Flash",pos)
 if not asked and pockets[p]==e then
  -- Rounds can't take it: the flashbang goes back in the pocket.
  e.Flash+=1
  publish(p)
  tell(p,"Dud")
  return
 end
 remote:FireAllClients("Burst",pos,hit)
 if pockets[p]==e then tell(p,hit and "Hit" or "Miss") end
end
local function throw(p,kind,look)
 local e=pockets[p]
 local t=now()
 if not e or e.busy or t<e.throwAt or e[kind]<=0 or not free(p) then return false end
 if typeof(look)~="Vector3" or not (look.Magnitude>.5 and look.Magnitude<1.5) then return false end
 local r=rootOf(p)
 if not r then return false end
 look=look.Unit
 e.throwAt=t+.9
 e[kind]-=1
 publish(p)
 local head=r.Position+V(0,1.3,0)
 local from=head+look*1.6
 -- Never from behind the wall they are standing against.
 if workspace:Raycast(r.Position,from-r.Position,ground) then from=r.Position+V(0,.5,0) end
 local points,rest=Book.trace(from,(look+V(0,.18,0))*Book.Speed[kind],Book.Flight[kind],function(a,b)
  return workspace:Raycast(a,b-a,ground)
 end)
 local last=points[#points]
 if kind=="Glow" and not rest then
  local hit=workspace:Raycast(last,V(0,-60,0),ground)
  if hit then last=hit.Position+V(0,.15,0) table.insert(points,last) end
 end
 remote:FireAllClients("Throw",kind,points,Book.Dt,p)
 local thrown=round
 task.delay(#points*Book.Dt,function()
  if not live or round~=thrown or not p.Parent then return end
  if kind=="Flash" then burst(p,e,last+V(0,.4,0)) else lay(p,last) end
 end)
 return true
end
-- Lockpicks --------------------------------------------------------------------------------------------------
-- The nearest ordinary locked door in reach (never a castle room's: those are bolted, not locked).
local function lockedDoor(p)
 local r=rootOf(p)
 local best,bd
 local doors=town:FindFirstChild("Doors")
 for _,m in r and doors and doors:GetChildren() or {} do
  local panel=m:FindFirstChild("Panel")
  if not panel or panel:GetAttribute("Locked")~=true or panel:GetAttribute("Room") then continue end
  local d=(panel.Position-r.Position).Magnitude
  if d<10 and (not bd or d<bd) and reach(p,panel,m) then best,bd=panel,d end
 end
 return best
end
local function pick(p)
 local e=pockets[p]
 if not e or e.busy or e.Pick<=0 or not free(p) then return false end
 local panel=lockedDoor(p)
 if not panel then tell(p,"NoLock") return false end
 e.busy=true
 local ends=now()+Book.PickTime
 p:SetAttribute("FieldUntil",ends)
 p:SetAttribute("FieldUse","Pick")
 tell(p,"Picking")
 task.spawn(function()
  local held=true
  while held and now()<ends do
   task.wait(.1)
   held=pockets[p]==e and free(p) and panel:GetAttribute("Locked")==true and reach(p,panel,panel.Parent)
  end
  if pockets[p]~=e then return end
  local open=false
  if held then
   e.Pick-=1
   open=act(p,"Pick",panel)
   if pockets[p]~=e then return end
   if not open then e.Pick+=1 end
  end
  e.busy=false
  p:SetAttribute("FieldUse","")
  publish(p)
  tell(p,open and "Picked" or held and "PickFail" or "PickStop",panel:GetAttribute("Lock"))
 end)
 return true
end
-- Setting it all up ------------------------------------------------------------------------------------------
local function cache(name,model,rare)
 local part=model and piece("Cache","BasePart",model)
 local c={name=name,model=model,part=part,rare=rare,stock=0,on=false}
 c.spot=spot(part,function(p) search(p,c) end)
 if not c.spot then return nil end
 table.insert(caches,c)
 return c
end
for i=1,3 do
 local model=piece("Van"..i,"Model")
 local c=cache("Van"..i,model,false)
 if model then table.insert(vans,{model=model,cache=c}) end
end
for _,name in {"Attic","Cellar"} do
 local model=piece(name,"Model")
 local into,out=piece(name.."In","BasePart"),piece(name.."Out","BasePart")
 local room=nil
 if into and out and into:FindFirstChild("Landing") and out:FindFirstChild("Landing") then
  room={name=name,model=model}
  room.into=spot(into,function(p) enter(p,room) end)
  room.out=spot(out,function(p) exit(p,room) end)
  if room.into and room.out then rooms[name]=room else room=nil end
 end
 -- Without its hatch pair a room stays shut: its cache could never be reached.
 local c=room and cache(name,model,true)
 if c then c.room=room end
 if name=="Attic" then radio=c end
end
for i=1,5 do
 local part=piece("Note"..i,"BasePart")
 local n={id=i,part=part}
 n.spot=spot(part,function(p) read(p,n) end)
 if n.spot then table.insert(notes,n) end
end
local function close()
 live=false
 for p in pockets do drop(p) end
 for _,c in caches do c.on,c.stock,c.holds=false,0,nil end
 for _,s in spots do s.use.Enabled=false s.use.ActionText=s.action end
 loose:ClearAllChildren()
 table.clear(sticks)
 if signal.tuners then table.clear(signal.tuners) end
 night:SetAttribute("FieldTuning",false)
end
-- Before anyone spawns: tonight's vans are parked, last night's bonus and signal are gone.
local function prepare(number)
 round=number
 table.clear(history)
 signal={read={},notes=0,progress=0,sent=false,tuners={},places={}}
 for k,v in {FieldCoil=false,FieldCrystal=false,FieldNotes=0,FieldTune=0,FieldTuning=false,FieldSent=false} do night:SetAttribute(k,v) end
 for _,p in Players:GetPlayers() do p:SetAttribute("FieldBonus",0) end
 local names={}
 for i in vans do names[i]=i end
 local tonight=Book.vans(names,night:GetAttribute("Roster") or 1,rng)
 for i,van in vans do show(van.model,table.find(tonight,i)~=nil) end
end
local function open()
 live=true
 local n=0
 for _,p in Players:GetPlayers() do if playing(p) then n+=1 end end
 n=math.max(n,1)
 local parked={}
 for _,van in vans do
  local c=van.cache
  if c and van.model:GetAttribute("Active") then
   c.on,c.stock=true,Book.stock(false,n)
   table.insert(parked,c)
  end
 end
 for _,room in rooms do
  for _,c in caches do if c.room==room then c.on,c.stock=true,Book.stock(true,n) end end
 end
 -- The signal's two parts. If a hiding place isn't built, that part is already in the radio.
 local coil=#parked>0 and parked[rng:NextInteger(1,#parked)] or nil
 local cellar=nil
 for _,c in caches do if c.name=="Cellar" then cellar=c end end
 if coil then coil.holds="Coil" else signal.Coil=true night:SetAttribute("FieldCoil",true) end
 if cellar then cellar.holds="Crystal" else signal.Crystal=true night:SetAttribute("FieldCrystal",true) end
 signal.places={van=coil and placeName(coil.part.Position),
  attic=rooms.Attic and placeName(rooms.Attic.into.part.Position),
  cellar=rooms.Cellar and placeName(rooms.Cellar.into.part.Position)}
 for _,note in notes do note.spot.use.Enabled=true end
 for _,room in rooms do room.into.use.Enabled=true room.out.use.Enabled=true end
 prompts()
end
local last=now()
local function step()
 local phase,number=night:GetAttribute("Phase"),night:GetAttribute("Round")
 local t=now()
 local dt=math.clamp(t-last,0,.5)
 last=t
 local on=phase=="Night"
 if live and (not on or number~=round) then close() end
 if (on or phase=="Starting" or phase=="Intro") and number~=round then prepare(number) end
 if not on then return end
 if not live then open() end
 for _,p in Players:GetPlayers() do
  local e=pockets[p]
  if not survivor(p) then
   -- Down keeps the pocket; anyone out of the night loses it.
   if e then drop(p) end
   continue
  end
  if not e then
   if p:GetAttribute("Status")~="Playing" then continue end
   e={Flash=0,Pick=0,Glow=0,busy=false,searchAt=0,throwAt=0,movedAt=0,warned=0}
   pockets[p]=e
   past(p)
   setRoom(p,nil)
   p:SetAttribute("FieldUse","")
   publish(p)
  end
  watchRooms(p,e,t)
 end
 if radio and not signal.sent then tuneStep(dt) end
 for i=#sticks,1,-1 do
  local s=sticks[i]
  if t>=s.ends then
   s.model:Destroy()
   table.remove(sticks,i)
  elseif t>=s.ends-6 and not s.fading then
   s.fading=true
   Tween:Create(s.light,TweenInfo.new(6),{Brightness=0}):Play()
  end
 end
end
local asked={}
remote.OnServerEvent:Connect(function(p,what,look)
 local t=now()
 if t<(asked[p] or 0) then return end
 asked[p]=t+.1
 if what=="Flash" or what=="Glow" then throw(p,what,look) elseif what=="Pick" then pick(p) end
end)
Players.PlayerRemoving:Connect(function(p)
 pockets[p]=nil
 asked[p]=nil
 if signal.tuners then signal.tuners[p]=nil end
end)
for _,van in vans do show(van.model,false) end
night:GetAttributeChangedSignal("Phase"):Connect(step)
if hooked then
 -- Tests: script.Test:Invoke("search",p,"Van1") and friends.
 local test=Instance.new("BindableFunction")
 test.Name="Test"
 test.OnInvoke=function(what,p,a,b)
  local function named(name) for _,c in caches do if c.name==name then return c end end end
  if what=="search" then return search(p,named(a))
  elseif what=="enter" then return enter(p,rooms[a])
  elseif what=="exit" then return exit(p,rooms[a])
  elseif what=="read" then for _,n in notes do if n.id==a then return read(p,n) end end
  elseif what=="throw" then return throw(p,a,b)
  elseif what=="pick" then return pick(p)
  elseif what=="reach" then return reach(p,a,b)
  elseif what=="pocket" then
   for _,k in Book.Kinds do if a[k] then pockets[p][k]=a[k] end end
   publish(p)
   return true
  elseif what=="rested" then past(p).readyAt,past(p).visits=0,0 return true
  elseif what=="hurry" then pockets[p].leaveAt=now()+(a or 0) return true
  elseif what=="book" then Book[p]=a return true
  elseif what=="state" then
   local s={vans={},rooms=0,notes=#notes,caches=#caches,sent=signal.sent,progress=signal.progress,sticks=#sticks,radio=radio~=nil}
   for _,van in vans do if van.model:GetAttribute("Active") then table.insert(s.vans,van.model.Name) end end
   for _ in rooms do s.rooms+=1 end
   for _,c in caches do if c.holds=="Coil" then s.coil=c.name end end
   return s
  end
  return nil
 end
 test.Parent=script
end
while true do
 step()
 task.wait(.2)
end
