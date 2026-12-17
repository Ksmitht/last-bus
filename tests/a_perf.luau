-- Performance budget (pass 3): instance / part / MeshPart / light counts, shadowed lights, terrain extent, server and
-- client memory (Stats), client frame time and streamed instance count during a live night. Prints every number.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="PerfReport"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Stats=game:GetService("Stats")
-- Budgets (pass 2 shipped 8647 instances / 7995 parts / 138 lights in the town).
local B={instances=60000,parts=14000,meshParts=5000,lights=260,shadowLights=40,surfaceGuis=200,extent=2200,serverMb=3000,clientMb=3000,frameMs=40}
local out,fails={}, {}
local function num(label,v,limit)
 table.insert(out,("%s %s"):format(label,type(v)=="number" and (v%1==0 and tostring(v) or ("%.1f"):format(v)) or tostring(v)))
 if limit and type(v)=="number" and v>limit then table.insert(fails,label.." "..v.." > "..limit) end
end
local done=false
local function finish(s) if done then return end done=true test:EndTest(table.concat(out," | ").." >> "..s) end
task.delay(200,function() finish("timeout") end)
local report
game.ReplicatedStorage.PerfReport.OnServerEvent:Connect(function(_,r) report=r end)
local ok,err=pcall(function()
 local ready,waited=H.waitTerrain(60)
 num("terrain s",waited)
 repeat task.wait() until H.ready
 local all=workspace:GetDescendants()
 local parts,mesh,lights,shadow,guis,unions=0,0,0,0,0,0
 local tagged={}
 for _,o in all do
  if o:IsA("BasePart") then
   parts+=1
   if o:IsA("MeshPart") then mesh+=1 elseif o:IsA("UnionOperation") then unions+=1 end
  elseif o:IsA("Light") then
   lights+=1
   if o.Shadows and o.Enabled then shadow+=1 end
  elseif o:IsA("SurfaceGui") or o:IsA("BillboardGui") then guis+=1 end
 end
 num("instances",#all,B.instances) num("parts",parts,B.parts) num("meshparts",mesh,B.meshParts) num("unions",unions)
 num("lights",lights,B.lights) num("shadow lights",shadow,B.shadowLights) num("guis",guis,B.surfaceGuis)
 -- Occupied terrain extent: farthest terrain hit straight down along the four axes (MaxExtents is the engine cap).
 local tr=RaycastParams.new() tr.FilterType=Enum.RaycastFilterType.Include tr.FilterDescendantsInstances={workspace.Terrain}
 local reach,top,bottom={},-1e9,1e9
 for _,dir in {Vector3.xAxis,-Vector3.xAxis,Vector3.zAxis,-Vector3.zAxis} do
  local far=0
  for dd=0,3000,32 do
   local hit=workspace:Raycast(dir*dd+Vector3.new(0,900,0),Vector3.new(0,-1800,0),tr)
   if hit then far=dd top=math.max(top,hit.Position.Y) bottom=math.min(bottom,hit.Position.Y) end
  end
  table.insert(reach,far)
 end
 num("terrain w",reach[1]+reach[2],B.extent) num("terrain d",reach[3]+reach[4],B.extent)
 num("terrain relief",top>bottom and math.floor(top-bottom) or 0)
 local okc,cells=pcall(function() return workspace.Terrain:CountCells() end)
 if okc then num("terrain cells",cells) end
 local okm,mb=pcall(function() return Stats:GetTotalMemoryUsageMb() end)
 num("server MB",okm and math.floor(mb) or "n/a",B.serverMb)
 for _,tag in {"PhysicsParts","Terrain","Navigation","Script"} do
  local okt,v=pcall(function() return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag[tag]) end)
  if okt then num("server "..tag.." MB",math.floor(v)) end
 end
 repeat task.wait(.2) until H.active()
 local t=os.clock()
 repeat task.wait(.25) until report or os.clock()-t>60
 assert(report,"client never reported")
 for _,k in {"clientMb","graphicsMb","frameMs","p95Ms","streamed","streamedParts","rendered"} do
  num("client "..k,report[k],({clientMb=B.clientMb})[k]) -- frame time is report-only: hidden Studio windows are throttled
 end
end)
if not ok then finish(tostring(err)) elseif #fails>0 then finish("OVER BUDGET: "..table.concat(fails,"; ")) else finish("OK") end
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local me=game.Players.LocalPlayer
local Run=game:GetService("RunService")
local Stats=game:GetService("Stats")
local night=game.ReplicatedStorage:WaitForChild("Night")
repeat task.wait(.25) until night:GetAttribute("Phase")=="Night" and me:GetAttribute("Status")=="Playing" and me.Character
task.wait(8) -- let streaming and the first frames settle
local times={}
local con=Run.RenderStepped:Connect(function(dt) table.insert(times,dt*1000) end)
task.wait(6)
con:Disconnect()
table.sort(times)
local sum=0 for _,v in times do sum+=v end
local town=workspace:FindFirstChild("Briar Glen")
local parts=0
for _,o in workspace:GetDescendants() do if o:IsA("BasePart") then parts+=1 end end
local r={
 frameMs=#times>0 and sum/#times or -1,
 p95Ms=#times>0 and times[math.max(1,math.floor(#times*.95))] or -1,
 streamed=#workspace:GetDescendants(),
 streamedParts=parts,
 rendered=tostring(me.PlayerGui:FindFirstChild("LastBus") and me.PlayerGui.LastBus:GetAttribute("Rendered")),
}
pcall(function() r.clientMb=math.floor(Stats:GetTotalMemoryUsageMb()) end)
pcall(function() r.graphicsMb=math.floor(Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)+Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts)+Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTerrain)) end)
game.ReplicatedStorage:WaitForChild("PerfReport"):FireServer(r)
]=]
print("A_PERF",test:ExecuteMultiplayerTestAsync(1,"a_perf"))
