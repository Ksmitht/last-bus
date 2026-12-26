-- Vaulting smashed windows and low fences. The client only names a part; the server decides if and where from its own
-- copy of the world, then moves the body itself, so a client can't pick a landing or skip the cost.
-- Remote Night.Vault: client (part); server ("Go", player, plan), ("Stop", player), ("No", reason).
-- Player attribute VaultReadyAt (server time) is the cooldown.
-- Stamina belongs to Rounds. If Rounds.GrantSupply has the attribute Vault=true, GrantSupply(p,"Vault") charges it.
-- Otherwise this script keeps its own debt, which recovers at the walking rate, and refuses a vault it can't cover.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Vaulting=require(Storage:WaitForChild("Vaulting"))
local town=workspace:WaitForChild("Briar Glen")
local remote=night:FindFirstChild("Vault") or Instance.new("RemoteEvent")
remote.Name="Vault" remote.Parent=night
local now=function() return workspace:GetServerTimeNow() end
local SLACK=1.2 -- studs a running player covers before the request arrives
local states={}
local function state(p)
 local s=states[p]
 if not s then
  s={ready=0,tryAt=0,debt=0,debtAt=0,tired=false,busy=false}
  states[p]=s
 end
 return s
end
local function watch(p)
 local s=state(p)
 p:GetAttributeChangedSignal("Energy"):Connect(function()
  local e=p:GetAttribute("Energy") or 100
  if e<=0 then s.tired=true elseif e>=Config.Move.Recover then s.tired=false end
 end)
end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end
Players.PlayerRemoving:Connect(function(p) states[p]=nil end)

local function pay(p,s,t)
 local rounds=script.Parent:FindFirstChild("Rounds")
 local grant=rounds and rounds:FindFirstChild("GrantSupply")
 if grant and grant:GetAttribute("Vault")==true then
  local ok,paid=pcall(function() return grant:Invoke(p,"Vault") end)
  return ok and paid==true
 end
 s.debt=math.max(0,s.debt-(t-s.debtAt)*Config.Move.Regen)
 s.debtAt=t
 if (p:GetAttribute("Energy") or 100)-s.debt<Vaulting.Cost then return false end
 s.debt+=Vaulting.Cost
 return true
end
local function standing(p)
 return night:GetAttribute("Phase")=="Night" and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper"
  and not p:GetAttribute("InDepot") and p:GetAttribute("Hiding")~=true and (p:GetAttribute("Fixing") or "")==""
end
local function finish(p,s)
 s.busy=false
 s.ready=now()+Vaulting.Cooldown
 if p.Parent then p:SetAttribute("VaultReadyAt",s.ready) end
end
local function carry(p,s,char,root,hum,plan,stand)
 local at=now()
 plan.at,plan.time=at,Vaulting.Time
 root.Anchored=true
 root.AssemblyLinearVelocity=Vector3.zero
 remote:FireAllClients("Go",p,plan)
 local put=root.Position
 while true do
  Run.Heartbeat:Wait()
  local t=(now()-at)/plan.time
  if not p.Parent or p.Character~=char or not root:IsDescendantOf(workspace) then break end
  local status=p:GetAttribute("Status")
  -- Rounds holds the body while it is hidden or being dragged off: hands off, and leave it anchored.
  if status=="Taken" or p:GetAttribute("Hiding")==true then
   remote:FireAllClients("Stop",p)
   break
  end
  -- Something else moved the body (a hatch, the bus, the end of the round): it belongs there now.
  if (root.Position-put).Magnitude>3 then
   root.Anchored=false
   remote:FireAllClients("Stop",p)
   break
  end
  local cut=status~="Playing" or hum.Health<=0
  if cut or t>=1 then
   -- Caught halfway: down on whichever side is nearer. Never into something that closed in the meantime.
   local over=t>=.5 and Vaulting.free(town,plan.frame,plan.land,stand)
   local pos=over and plan.land or plan.start
   root.CFrame=CFrame.lookAt(pos,pos+plan.dir)
   root.AssemblyLinearVelocity=Vector3.zero
   root.Anchored=false
   if cut or not over then remote:FireAllClients("Stop",p) end
   break
  end
  put=Vaulting.path(plan,t)
  root.CFrame=CFrame.lookAt(put,put+plan.dir)
 end
 finish(p,s)
end
-- true, or false and why: "state" "cooldown" "winded" or a reason from Vaulting.plan.
local function vault(p,part)
 local s=state(p)
 local t=now()
 if typeof(part)~="Instance" or not part:IsDescendantOf(town) then return false,"target" end
 local char=p.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 if s.busy or not standing(p) or not root or not hum or root.Anchored or hum.Health<=0 or hum.Sit then return false,"state" end
 if t<s.ready then return false,"cooldown" end
 if s.tired then return false,"winded" end
 local stand=Vaulting.stand(root,hum)
 local plan,why=Vaulting.plan(town,part,root.Position,stand,SLACK)
 if not plan then return false,why end
 s.busy=true
 if not pay(p,s,t) then
  s.busy=false
  return false,"winded"
 end
 task.spawn(carry,p,s,char,root,hum,plan,stand)
 return true
end
remote.OnServerEvent:Connect(function(p,part)
 local s=state(p)
 if now()<s.tryAt then return end
 s.tryAt=now()+.15
 local ok,why=vault(p,part)
 if not ok then remote:FireClient(p,"No",why) end
end)
if Run:IsStudio() and workspace:GetAttribute("LastBusTest") then
 local test=Instance.new("BindableFunction")
 test.Name="Test"
 test.OnInvoke=function(what,p,a)
  if what=="vault" then return vault(p,a) end
  if what=="rest" then
   local s=state(p)
   s.ready,s.debt,s.tired=0,0,false
   p:SetAttribute("VaultReadyAt",0)
  end
  return state(p).debt
 end
 test.Parent=script
end
