-- Pathfinding reachability (Night Caller agent size, no jumping) from the player spawn to every cabinet, relay, hide spot,
-- battery, walkie, key and key spot. Pass 1: locked doors closed (keys, batteries, walkies and all unlocked targets must
-- be reachable). Pass 2: all doors passable (everything, including targets behind locks and upstairs).
local t=workspace["Briar Glen"]
print("LAYOUT",#t:GetDescendants(),#t.Hides:GetChildren(),"hides",#t.Batteries:GetChildren(),"batteries",#t.Keys:GetChildren(),"keys",#t.Walkies:GetChildren(),"walkies")
local s=Instance.new("Script")
s.Source=[[
task.wait(3)
local ready,waited=require(game.ServerScriptService:WaitForChild("Hook")).waitTerrain(60)
local t=workspace["Briar Glen"]
local Paths=game:GetService("PathfindingService")
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances={t,workspace.Terrain}
rays.IgnoreWater=true
local marks=t:FindFirstChild("Marks")
local spawnMark=marks and marks:FindFirstChild("PlayerSpawn")
local start=spawnMark and spawnMark.Position-Vector3.new(0,1,0) or Vector3.new(0,3,177)
local function floor(p)
 local hit=workspace:Raycast(p+Vector3.new(0,4,0),Vector3.new(0,-16,0),rays)
 return hit and hit.Position+Vector3.new(0,.5,0)
end
local function reach(goal)
 if not goal then return false end
 local path=Paths:CreatePath({AgentRadius=1.7,AgentHeight=5,AgentCanJump=false})
 local ok=pcall(function() path:ComputeAsync(start,goal) end)
 return ok and path.Status==Enum.PathStatus.Success
end
-- Where a player stands to use each kind of target.
local function stands(p,kind)
 if kind=="cabinet" then return {p.Position-p.CFrame.LookVector*4} end
 if kind=="hide" then return {p.Position+p.CFrame.LookVector*(p.Size.Z/2+2.5)} end
 local list={}
 for k=0,7 do
  local a=k*math.pi/4
  table.insert(list,p.Position+Vector3.new(math.cos(a),0,math.sin(a))*3.2)
 end
 return list
end
local function locked(p)
 for _,m in t.Doors:GetChildren() do
  if m.Panel:GetAttribute("Lock") then
   local lot=t.Lots:FindFirstChild(m.Name)
   local fl=lot and lot:FindFirstChild("Floor")
   if fl then
    -- inside the locked building (not its yard)
    local f=fl.CFrame:PointToObjectSpace(p.Position)
    if math.abs(f.X)<fl.Size.X/2 and math.abs(f.Z)<fl.Size.Z/2 then return true end
   end
  end
 end
 return false
end
local groups={{t.Cabinets,"cabinet"},{t.Relays,"cabinet"},{t.Hides,"hide"},{t.Batteries,"item"},{t.Walkies,"item"},{t.Keys,"item"},{t.KeySpots,"item"}}
local function pass(lockedClosed)
 for _,m in t.Doors:GetChildren() do
  local mod=m.Panel:FindFirstChildOfClass("PathfindingModifier")
  if mod then mod.PassThrough=not (lockedClosed and m.Panel:GetAttribute("Lock")) end
 end
 task.wait(1)
 local blocked,n={},0
 for _,g in groups do
  for _,p in g[1]:GetChildren() do
   if lockedClosed and locked(p) then continue end
   n+=1
   local ok=false
   for _,stand in stands(p,g[2]) do
    if reach(floor(stand)) then ok=true break end
   end
   if not ok then table.insert(blocked,g[2]..":"..p.Name.."@"..tostring(Vector3.new(math.floor(p.Position.X),math.floor(p.Position.Y),math.floor(p.Position.Z)))) end
  end
 end
 return n,blocked
end
local n1,b1=pass(true)
local n2,b2=pass(false)
game:GetService("StudioTestService"):EndTest(string.format("Terrain %s %.1fs || Locked: %d targets, unreachable %d %s || Unlocked: %d targets, unreachable %d %s",tostring(ready),waited,n1,#b1,table.concat(b1,", "),n2,#b2,table.concat(b2,", ")))
]]
s.Parent=game.ServerScriptService
print("NAV",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"layout"))
