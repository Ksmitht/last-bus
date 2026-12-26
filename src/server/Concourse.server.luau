local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage.Night
local maps=require(Storage.DepotMaps)
local Parties=require(script.Parent.DepotParties)
local Vaulting=require(Storage.Vaulting)
local annex=workspace["Briar Glen"].Lobby.Annex
local remote=Instance.new("RemoteEvent")
remote.Name="Concourse"
local hidden,readyAt,requests={},{},{}

local function standing(p)
 if not p:GetAttribute("InDepot") or p:GetAttribute("Departing") or p:GetAttribute("Status")~="Waiting" then return end
 local c=p.Character
 local r=c and c:FindFirstChild("HumanoidRootPart")
 local h=c and c:FindFirstChildOfClass("Humanoid")
 if r and h and h.Health>0 and c.Parent then return r,h end
end

local function message(p,text)
 remote:FireClient(p,"Notice",text)
end

local function emerge(p)
 local state=hidden[p]
 if not state then return end
 hidden[p]=nil
 annex.TrainHide.Use.Enabled=true
 for o,t in state.cloak do if o.Parent then o.Transparency=t end end
 if state.root.Parent then
  state.root.CFrame=state.entry
  state.root.Anchored=false
 end
 p:SetAttribute("Training",nil)
 if p.Parent==Players then remote:FireClient(p,"Emerge") end
end

local function hide(p,r,spot)
 local state={root=r,entry=r.CFrame,cloak={}}
 hidden[p]=state
 spot.Use.Enabled=false
 p:SetAttribute("Training","Hide")
 r.Anchored=true
 for _,o in p.Character:GetDescendants() do
  if o:IsA("BasePart") or o:IsA("Decal") then
   state.cloak[o]=o.Transparency
   o.Transparency=1
  end
 end
 r.CFrame=spot.CFrame
 remote:FireClient(p,"TrainHide",state.entry.Position)
 task.delay(25,function() if hidden[p]==state then emerge(p) end end)
end

-- Use the same arc, timing and joint animation as vaulting in town. Only the
-- designated landing marker can be a destination, even with a forged request.
local function vault(p,r,h,rail)
 local t=workspace:GetServerTimeNow()
 if t<(readyAt[p] or 0) then return end
 local offset=annex.TrainLand.Position-rail.Position
 local forward=(offset*Vector3.new(1,0,1)).Unit
 if (r.Position-rail.Position):Dot(forward)>=0 then
  message(p,"Go around to the starting side of the rail.")
  return
 end
 local stand=Vaulting.stand(r,h)
 local plan={kind="Fence",part=rail,dir=forward,start=r.Position,gate=rail.Position,
  land=annex.TrainLand.Position+Vector3.yAxis*stand,peak=rail.Position.Y+rail.Size.Y/2+stand+.3,
  at=t,time=Vaulting.Time}
 readyAt[p]=t+plan.time+Vaulting.Cooldown
 p:SetAttribute("Training","Vault")
 r.Anchored=true
 r.AssemblyLinearVelocity=Vector3.zero
 night.Vault:FireAllClients("Go",p,plan)
 repeat
  Run.Heartbeat:Wait()
  if standing(p)~=r then break end
  local progress=math.min(1,(workspace:GetServerTimeNow()-t)/plan.time)
  local pos=Vaulting.path(plan,progress)
  r.CFrame=CFrame.lookAt(pos,pos+forward)
 until progress>=1
 if r.Parent then r.Anchored=false end
 p:SetAttribute("Training",nil)
 if p.Parent then message(p,("Vault complete. In town, jump near a low rail. Cost: %d stamina."):format(Vaulting.Cost)) end
end

local function use(p,part)
 local r,h=standing(p)
 if not r or r.Anchored or p:GetAttribute("Bay") or p:GetAttribute("Training") or not part.Use.Enabled
  or (r.Position-part.Position).Magnitude>part.Use.MaxActivationDistance+1 then return end
 local name=part.Name
 if name=="TrainHide" then hide(p,r,part)
 elseif name=="TrainVault" then vault(p,r,h,part)
 elseif name=="Vending" then
  if p:GetAttribute("DepotDrink") then message(p,"Your drink is already packed.") return end
  p:SetAttribute("DepotDrink",true)
  message(p,"Cola packed. One automatic stamina refill below 25% this trip.")
 else
  remote:FireClient(p,name)
 end
end

for _,name in {"Arcade","Vending","Ballot","Party","TrainHide","TrainVault","TrainGear"} do
 local station=annex[name]
 station.Use.Triggered:Connect(function(p) use(p,station) end)
end

local function action(p,kind,target)
 if kind=="Exit" then emerge(p) return end
 if not standing(p) or p:GetAttribute("Training") then return end
 if kind=="Map" then
  if type(target)=="string" and table.find(maps,target) then p:SetAttribute("MapVote",target) end
 elseif kind=="Jump" then
  use(p,annex.TrainVault)
 else
  local note=Parties.action(p,kind,target)
  if note then message(p,note) end
 end
end

remote.OnServerEvent:Connect(function(p,kind,target)
 if type(kind)~="string" or os.clock()<(requests[p] or 0) then return end
 requests[p]=os.clock()+.12
 action(p,kind,target)
end)
remote.Parent=night

local function watch(p)
 local function replenish()
  if not p:GetAttribute("DepotDrink") or (p:GetAttribute("Energy") or 100)>=25
   or p:GetAttribute("Status")~="Playing" or night:GetAttribute("Phase")~="Night" then return end
  local grant=script.Parent.Rounds:FindFirstChild("GrantSupply")
  if grant and grant:Invoke(p,"Stamina") then
   p:SetAttribute("DepotDrink",nil)
   message(p,"Cola used  •  Stamina restored")
  end
 end
 p:GetAttributeChangedSignal("Energy"):Connect(replenish)
 p:GetAttributeChangedSignal("InDepot"):Connect(function()
  if not p:GetAttribute("InDepot") then emerge(p)
  elseif p:GetAttribute("BoardingMap") and not p:GetAttribute("Departing") then
   p:SetAttribute("BoardingMap",nil)
   p:SetAttribute("DepotDrink",nil)
  end
 end)
 p:GetAttributeChangedSignal("TravelError"):Connect(function()
  if p:GetAttribute("TravelError") then p:SetAttribute("BoardingMap",nil) end
 end)
end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end
Players.PlayerRemoving:Connect(function(p)
 emerge(p)
 requests[p],readyAt[p]=nil,nil
end)

local function sighting()
 local visitor=Storage.ExpansionArt.Visitor:Clone()
 visitor.Name="Night Caller"
 for _,part in visitor:GetDescendants() do
  if part:IsA("BasePart") then
   part.Anchored=true
   part.CanCollide,part.CanQuery,part.CanTouch=false,false,false
  end
 end
 visitor:PivotTo(annex.WindowWatch.CFrame)
 visitor.Parent=annex
 game:GetService("Debris"):AddItem(visitor,4)
 return visitor
end

if Run:IsStudio() and workspace:GetAttribute("LastBusTest") then
 require(script.Parent.Hook).concourse={use=use,action=action,sighting=sighting}
end
while true do
 task.wait(math.random(48,108))
 for _,p in Players:GetPlayers() do
  if standing(p) then sighting() break end
 end
end
