-- Studio test hook. Rounds fills it only when RunService:IsStudio() and workspace.LastBusTest is set; in live servers
-- nothing requires it.
local Hook={}

-- Gameplay tests join one circle and send the same host request as the lobby panel.
function Hook.startRound(count,difficulty)
 local deadline=os.clock()+75
 local pad
 repeat
  task.wait(.1)
  assert(os.clock()<deadline,"test group did not board")
  if not Hook.ready or Hook.night:GetAttribute("Phase")~="Lobby" then continue end
  pad=Hook.town.Lobby.Bays["1"]
  for _,p in Hook.waiting do
   if p:GetAttribute("InDepot") and not p:GetAttribute("Bay") then
    local r=p.Character.HumanoidRootPart
    r.Anchored=true
    r.CFrame=CFrame.new(pad.Position+Vector3.new(0,3,0))
   end
  end
 until pad and pad:GetAttribute("Count")==count
 for _,p in Hook.waiting do
  if difficulty then Hook.remote(p,"Difficulty",difficulty) end
  if p.UserId==pad:GetAttribute("HostId") then Hook.remote(p,"StartRound",pad.Name) end
 end
end

-- Wait for the runtime terrain generator (workspace attr TerrainReady). Returns ready, seconds waited.
-- Places without a generator never set the attribute: after `grace` seconds with no Terrain script we stop waiting.
function Hook.waitTerrain(limit,grace)
 local t0=os.clock()
 local sss=game:GetService("ServerScriptService")
 while not workspace:GetAttribute("TerrainReady") and os.clock()-t0<(limit or 60) do
  if os.clock()-t0>(grace or 3) and not sss:FindFirstChild("Terrain") and workspace:GetAttribute("TerrainReady")==nil then break end
  task.wait(.1)
 end
 return workspace:GetAttribute("TerrainReady")==true,os.clock()-t0
end

-- Ray filter for the walkable world: the town model plus Terrain, ignoring water (riverbeds are the floor).
function Hook.rays(town)
 local r=RaycastParams.new()
 r.FilterType=Enum.RaycastFilterType.Include
 r.FilterDescendantsInstances={town or Hook.town or workspace:FindFirstChild("Briar Glen"),workspace.Terrain}
 r.IgnoreWater=true
 r.RespectCanCollide=true
 return r
end

-- Ground (or deck) surface below a point, searching from `up` studs above it down to `down` below.
function Hook.ground(pos,up,down)
 local from=pos+Vector3.new(0,up or 8,0)
 local hit=workspace:Raycast(from,Vector3.new(0,-((up or 8)+(down or 40)),0),Hook.rays())
 return hit and hit.Position,hit and hit.Instance
end

-- Nav points (positions), optionally only those with attribute `attr` truthy.
function Hook.nav(attr)
 local town=Hook.town or workspace:FindFirstChild("Briar Glen")
 local list={}
 local nav=town and town:FindFirstChild("Nav")
 if not nav then return list end
 for _,p in nav:GetChildren() do
  if p:IsA("BasePart") and (not attr or p:GetAttribute(attr)) then table.insert(list,p) end
 end
 return list
end

return Hook
