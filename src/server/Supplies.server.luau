-- Survivor supplies. Every playing survivor starts the night with one useful item, and the drawers, fridges and cabinets
-- in town.Searchables each hold one find per night (first come, first served). Rules and odds are in SupplyBook.
-- Rounds owns charge, stamina, walkies and immunity: everything goes through its BindableFunction GrantSupply(p, kind).
-- Player attributes for the HUD: SupplyCell, SupplyThermos, SupplyFlare (counts), StartItem, FlareUntil (server time).
-- Container attribute Open (Supplies.client swings the front). Remote Night.Supply: client "Flare"; server
-- ("Start"|"Found"|"Used"|"Full"|"Fail", kind), ("Clue", keyId, where), ("None").
-- Tuning: Config.Supplies={Enabled,InTests} or Config attributes Supplies_Enabled / Supplies_InTests. Studio tests that
-- set workspace.LastBusTest play without supplies unless InTests is true.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Book=require(script.Parent:WaitForChild("SupplyBook"))
local town=workspace:WaitForChild("Briar Glen")
local remote=night:FindFirstChild("Supply") or Instance.new("RemoteEvent")
remote.Name="Supply" remote.Parent=night
local hooked=Run:IsStudio() and workspace:GetAttribute("LastBusTest")
local function option(field)
 local t=Config.Supplies
 if type(t)=="table" and t[field]~=nil then return t[field] end
 return Config["Supplies_"..field]
end
if option("Enabled")==false or (hooked and option("InTests")~=true) then return end
local now=function() return workspace:GetServerTimeNow() end
local rng=Random.new()
local pockets={} -- player -> tonight's pocket. A new table every night, so late replies can't touch the next one.
local started={} -- user ids that already had their starting item tonight (coming back gives an empty pocket)
local live,round,nextStart=false,nil,nil
local function publish(p)
 local e=pockets[p]
 if not p.Parent then return end
 for kind in Book.Max do p:SetAttribute("Supply"..kind,e and e[kind] or 0) end
end
local function drop(p)
 pockets[p]=nil
 publish(p)
 if p.Parent then p:SetAttribute("FlareUntil",0) end
end
local function playing(p)
 return live and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper" and not p:GetAttribute("InDepot")
end
local warned=false
local function grant(p,kind)
 local rounds=script.Parent:FindFirstChild("Rounds")
 local f=rounds and rounds:FindFirstChild("GrantSupply")
 if not f or not f:IsA("BindableFunction") then
  if not warned then warned=true warn("Last Bus supplies: Rounds.GrantSupply is missing") end
  return false
 end
 local ok,given=pcall(function() return f:Invoke(p,kind) end)
 if not ok then warn("Last Bus supplies: "..tostring(given)) end
 return ok and given==true
end
-- Use one item from the pocket. It leaves the pocket first and comes back if Rounds refuses it.
local function spend(p,kind)
 local e=pockets[p]
 if not e or e.busy or e[kind]<=0 then return false end
 e.busy=true
 e[kind]-=1
 local ok=grant(p,Book.Grant[kind])
 if pockets[p]~=e then return false end
 e.busy=false
 if not ok then
  e[kind]+=1
  e.retryAt=now()+1
 end
 publish(p)
 return ok
end
local function flare(p)
 local e=pockets[p]
 if not e or not playing(p) or p:GetAttribute("Hiding") or now()<e.flareUntil then return false end
 if e.Flare<=0 or now()<e.flareTry then return false end
 e.flareTry=now()+.5
 if not spend(p,"Flare") then
  remote:FireClient(p,"Fail","Flare")
  return false
 end
 e.flareUntil=now()+Book.FlareTime
 p:SetAttribute("FlareUntil",e.flareUntil)
 return true
end
local function starter(p,e)
 local kind=nextStart()
 if kind=="Walkie" and (p:GetAttribute("Walkie")==true or not grant(p,"Walkie")) then kind="Cell" end
 if pockets[p]~=e then return end
 if kind~="Walkie" then e[kind]+=1 end
 publish(p)
 p:SetAttribute("StartItem",kind)
 remote:FireClient(p,"Start",kind)
end
-- A key that is still lying in town and this player hasn't read about yet: id, place in words.
local function clue(e)
 local list={}
 local keys=town:FindFirstChild("Keys")
 for _,part in keys and keys:GetChildren() or {} do
  local id,where=part:GetAttribute("KeyId"),part:GetAttribute("Where")
  if id and where and not part:GetAttribute("Taken") and not e.read[id] then table.insert(list,{id,where}) end
 end
 local pick=#list>0 and list[rng:NextInteger(1,#list)]
 if not pick then return nil end
 e.read[pick[1]]=true
 return pick[1],pick[2]
end
-- Hand a find over. Returns whether it was taken and what it turned out to be (a useless find becomes a Cell).
local function collect(p,e,kind)
 if kind=="None" then
  -- Never two empty ones in a row for the same person.
  if not e.unlucky then
   e.unlucky=true
   remote:FireClient(p,"None")
   return true,kind
  end
  kind="Cell"
 end
 e.unlucky=false
 if kind=="Clue" then
  local id,where=clue(e)
  if id then
   remote:FireClient(p,"Clue",id,where)
   return true,kind
  end
  kind="Cell"
 end
 if kind=="Walkie" then
  if p:GetAttribute("Walkie")~=true and grant(p,"Walkie") then
   remote:FireClient(p,"Found",kind)
   return true,kind
  end
  kind="Cell"
 end
 if pockets[p]~=e then return false,kind end
 if e[kind]<Book.Max[kind] then
  e[kind]+=1
  publish(p)
  remote:FireClient(p,"Found",kind)
  return true,kind
 end
 -- The pocket is full: use it on the spot if that would do some good, otherwise it stays where it was.
 local max=Config.Battery.Max
 local worth=kind=="Cell" and (p:GetAttribute("Battery") or max)<=max*.7 or kind=="Thermos" and (p:GetAttribute("Energy") or 100)<=60
 if worth and grant(p,Book.Grant[kind]) then
  remote:FireClient(p,"Used",kind)
  return true,kind
 end
 remote:FireClient(p,"Full",kind)
 return false,kind
end
-- Searchable furniture ---------------------------------------------------------------------------------------
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town}
walls.RespectCanCollide=true
local boxes={}
local function reach(p,box)
 local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 if not r or p:GetAttribute("Hiding") or (p:GetAttribute("Fixing") or "")~="" then return false end
 local at=box.handle.Position
 -- An open front carries its prompt with it on the clients; the server's copy never moves.
 local d=math.min((r.Position-at).Magnitude,(r.Position-box.case.Position).Magnitude)
 if d>box.use.MaxActivationDistance+2.5 then return false end
 local hit=workspace:Raycast(r.Position,at-r.Position,walls)
 return not hit or hit.Instance:IsDescendantOf(box.model) or (hit.Position-at).Magnitude<1.5
end
local function search(p,box)
 local e=pockets[p]
 if not e or not box.loot or not playing(p) or now()<e.searchAt or not reach(p,box) then return false end
 e.searchAt=now()+.35
 -- Claim it before anything can yield: two people on one drawer get one find between them.
 local kind=box.loot
 box.loot=nil
 box.use.Enabled=false
 box.model:SetAttribute("Open",true)
 local taken,left=collect(p,e,kind)
 if not taken and live and pockets[p]==e then
  box.loot=left
  box.use.ActionText="Take"
  box.use.Enabled=true
 end
 return taken,left
end
local function register(model)
 local case,front=model.PrimaryPart or model:FindFirstChild("Case"),model:FindFirstChild("Front")
 local handle=front and front:FindFirstChild("Handle",true)
 local use=handle and handle:FindFirstChild("Use")
 if not case or not use or not use:IsA("ProximityPrompt") then
  warn("Last Bus supplies: incomplete container "..model:GetFullName())
  return
 end
 local box={model=model,case=case,handle=handle,use=use,kind=model:GetAttribute("Kind") or "Cabinet",action=use.ActionText}
 use.Enabled=false
 model:SetAttribute("Open",false)
 use.Triggered:Connect(function(p) search(p,box) end)
 table.insert(boxes,box)
 return box
end
do
 local folder=town:FindFirstChild("Searchables")
 for _,m in folder and folder:GetChildren() or {} do if m:IsA("Model") then register(m) end end
end
-- The night --------------------------------------------------------------------------------------------------
local function close()
 live=false
 for p in pockets do drop(p) end
 for _,box in boxes do
  box.loot=nil
  box.use.Enabled=false
  box.use.ActionText=box.action
  box.model:SetAttribute("Open",false)
 end
end
local function open()
 round=night:GetAttribute("Round")
 table.clear(started)
 live=true
 local n=0
 for _,p in Players:GetPlayers() do
  p:SetAttribute("StartItem","")
  if playing(p) then n+=1 end
 end
 nextStart=Book.bag(n>1 and Book.Start or Book.StartSolo,rng)
 local kinds={}
 for i,box in boxes do kinds[i]=box.kind end
 local loot=Book.deal(kinds,math.max(n,1),rng)
 for i,box in boxes do
  box.loot=loot[i]
  box.use.Enabled=true
 end
end
local function step()
 local on=night:GetAttribute("Phase")=="Night"
 if live and (not on or round~=night:GetAttribute("Round")) then close() end
 if not on then return end
 if not live then open() end
 for _,p in Players:GetPlayers() do
  local e=pockets[p]
  if not playing(p) then
   -- Down keeps the pocket; anyone out of the night loses it.
   if e and p:GetAttribute("Status")~="Down" then drop(p) end
   continue
  end
  if not e then
   e={Cell=0,Thermos=0,Flare=0,flareUntil=0,flareTry=0,searchAt=0,retryAt=0,unlucky=false,read={}}
   pockets[p]=e
   if not started[p.UserId] then
    started[p.UserId]=true
    task.spawn(starter,p,e)
   end
  end
  if e.busy or now()<e.retryAt then continue end
  local kind
  if e.Cell>0 and (p:GetAttribute("Battery") or math.huge)<=Config.Battery.Max*Book.LowCharge then kind="Cell"
  elseif e.Thermos>0 and (p:GetAttribute("Energy") or 100)<=Book.LowEnergy then kind="Thermos" end
  if kind then
   task.spawn(function() if spend(p,kind) then remote:FireClient(p,"Used",kind) end end)
  end
 end
end
remote.OnServerEvent:Connect(function(p,what) if what=="Flare" then flare(p) end end)
Players.PlayerRemoving:Connect(function(p) pockets[p]=nil end)
night:GetAttributeChangedSignal("Phase"):Connect(step)
if hooked then
 -- Tests: script.Test:Invoke("search",p,container) and friends.
 local test=Instance.new("BindableFunction")
 test.Name="Test"
 test.OnInvoke=function(what,p,a,b)
  if what=="count" then return #boxes end
  if what=="flare" then return flare(p) end
  if what=="pocket" then
   for k in Book.Max do if a[k] then pockets[p][k]=a[k] end end
   publish(p)
   return true
  end
  for _,box in boxes do
   if box.model==a then
    if what=="loot" then box.loot=b return true end
    if what=="search" then return search(p,box) end
   end
  end
  return nil
 end
 test.Parent=script
end
while true do
 step()
 task.wait(.2)
end
