local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=false end
end
local art=game.ReplicatedStorage.ValleyArt
local ids=require(game.ReplicatedStorage.AssetIds)
local materialCount=0
for _,surface in art:GetChildren() do
 if surface:IsA("SurfaceAppearance") then
  assert(surface.ColorMap==ids[surface.Name.."Color"],"colour "..surface.Name)
  assert(surface.MetalnessMap==ids.Dielectric,"dielectric")
  local v=game:GetService("MaterialService"):FindFirstChild("Glen "..surface.Name)
  assert(v and v.NormalMap==surface.NormalMap and v.RoughnessMap==surface.RoughnessMap,"PBR mismatch")
  materialCount+=1
 end
end
print("FINISH",materialCount,"surfaces")
local runner=Instance.new("Script")
runner.Source=[=[
local Land=require(game.ReplicatedStorage.Land)
local town=workspace["Briar Glen"]
local test=game:GetService("StudioTestService")
local V=Vector3.new
local result={}
local function check()
 local start=os.clock()
 repeat task.wait(.1) until workspace:GetAttribute("TerrainReady") or os.clock()-start>15
 assert(workspace:GetAttribute("TerrainReady"),"terrain timeout")
 table.insert(result,("%.3fs %d voxels"):format(workspace:GetAttribute("TerrainSeconds"),workspace:GetAttribute("TerrainVoxels")))
 local art=game.ReplicatedStorage.ValleyArt
 repeat task.wait(.15) until #art:GetChildren()>=13 or os.clock()-start>7
 local resolved={}
 for _,part in game.ReplicatedStorage.ValleyArt:GetChildren() do
  if part:IsA("MeshPart") then table.insert(resolved,part.Name) end
 end
 table.insert(result,"mesh imports "..#resolved.." "..table.concat(resolved,", "))
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={workspace.Terrain}
 local function sample(p,water)
  rays.IgnoreWater=not water
  local hit=workspace:Raycast(p+V(0,50,0),V(0,-100,0),rays)
  return hit.Position.Y,hit.Material
 end
 local hip=town.Lots["15 Juniper"]
 local centre=hip.Floor.Position
 for _,panel in hip:GetChildren() do
  if panel:IsA("CornerWedgePart") then panel.CanQuery=true end
 end
 rays.FilterDescendantsInstances={hip}
 local peak=sample(centre+V(.5,0,.5))
 assert(peak>centre.Y+19,"hip orientation "..tostring(peak-centre.Y))
 rays.FilterDescendantsInstances={workspace.Terrain}
 local max,min=-100,100
 for z=-218,226,4 do
  local at=V(Land.channel(z),0,z)
  local y=sample(at)
  local level,m=sample(at,true)
  assert(m==Enum.Material.Water,"dry "..z)
  max=math.max(max,level-y)
  min=math.min(min,level-y)
 end
 table.insert(result,("river %.2f..%.2f"):format(min,max))
 local damp=0
 for _,point in Land.creek.points do
  local _,m=sample(point,true)
  if m==Enum.Material.Water then damp+=1 end
 end
 table.insert(result,"creek "..damp.."/"..#Land.creek.points)
 assert(damp>#Land.creek.points*.65,"insufficient creek water")
 local high,low,ford,deck=0,100,0,0
 local bad={}
 rays.FilterDescendantsInstances={town,workspace.Terrain}
 rays.RespectCanCollide=true
 for _,p in town.Nav:GetChildren() do
  local pos=p.Position
  rays.IgnoreWater=true
  local hit=workspace:Raycast(pos+V(0,2,0),V(0,-18,0),rays)
  if not hit or math.abs(pos.Y-3.1-hit.Position.Y)>1.35 then
   table.insert(bad,("%d,%d %s %.2f"):format(pos.X,pos.Z,hit and hit.Instance.Name or "air",hit and hit.Position.Y-pos.Y+3.1 or -99))
  end
  if p:GetAttribute("Ford") and Land.inWater(pos)>1 then ford+=1 end
  if p:GetAttribute("Bridge") and Land.inWater(pos)==0 then deck+=1 end
  high=math.max(high,pos.Y) low=math.min(low,pos.Y)
 end
 table.insert(result,("nav %.1f..%.1f fords %d deck %d"):format(low,high,ford,deck))
 assert(#bad==0,"off grade "..#bad.." "..table.concat(bad," / "))
 assert(min>1.3 and max<=3.5 and ford>=2 and deck>=8 and high-low>17,"valley profile")
end
local ok,err=pcall(check)
test:EndTest(table.concat(result," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
runner.Parent=game.ServerScriptService
print("VALLEY",test:ExecuteMultiplayerTestAsync(1,"valley"))
