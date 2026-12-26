-- What can be vaulted, and where you land. Vault.server decides with it; Motion.client uses the same rules for the hint
-- and plays the same path.
--   Window  a smashed ground-floor pane in town.Windows (attr Broken). Whole panes and upstairs ones never count.
--   Fence   upright parts named Fence, Railing or Stone wall in town.Streets and town.Lots. Hedges are too deep.
-- Tuning: Config.Vault={...} or Config attributes Vault_Cost, Vault_Cooldown...
local Config=require(script.Parent:WaitForChild("Config"))
local V=Vector3.new
local FLAT=V(1,0,1)
local LOW={Fence=true,Railing=true,["Stone wall"]=true}
local HEAD=1.9 -- from the root to the top of the head
local Vaulting={
 Cost=12, -- stamina
 Cooldown=1.1, -- seconds after landing
 Time=.62, -- seconds from one side to the other
 Reach=4.2, -- studs from the root to the near face
 Climb=4.7, -- highest obstacle above your feet
 Drop=7.5, -- deepest landing below its top
}
for _,k in {"Cost","Cooldown","Time","Reach","Climb","Drop"} do
 local v=type(Config.Vault)=="table" and Config.Vault[k] or Config["Vault_"..k]
 if type(v)=="number" then Vaulting[k]=v end
end

-- Only things that stop a body count: open doors and smashed panes don't, invisible walls do.
local rays,boxes,owner
local function filters(town)
 if owner==town then return end
 owner=town
 rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={town,workspace.Terrain}
 rays.RespectCanCollide=true
 rays.IgnoreWater=true
 boxes=OverlapParams.new()
 boxes.FilterType=Enum.RaycastFilterType.Include
 boxes.FilterDescendantsInstances={town}
 boxes.RespectCanCollide=true
end
local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
-- Root height above the floor for this avatar.
function Vaulting.stand(root,hum)
 return hum.HipHeight+root.Size.Y/2+(hum.RigType==Enum.HumanoidRigType.R6 and 2 or 0)
end
function Vaulting.kind(town,part)
 if not part:IsA("BasePart") then return nil end
 local panes=town:FindFirstChild("Windows")
 if panes and part.Parent==panes then
  return part:GetAttribute("Broken")==true and not part:GetAttribute("Upper") and "Window" or nil
 end
 if not LOW[part.Name] or not part.CanCollide or part.Size.Y>4.2 or part.Size.Z>1.6 or part.Size.X<=part.Size.Z then return nil end
 if part.CFrame.UpVector.Y<.96 then return nil end
 local streets,lots=town:FindFirstChild("Streets"),town:FindFirstChild("Lots")
 return (streets and part:IsDescendantOf(streets) or lots and part:IsDescendantOf(lots)) and "Fence" or nil
end
local function locked(town,site)
 local doors=town:FindFirstChild("Doors")
 for _,m in doors and doors:GetChildren() or {} do
  local panel=m.Name==site and m:FindFirstChild("Panel")
  if panel and panel:GetAttribute("Locked")==true then return true end
 end
 return false
end
-- Is something solid inside an upright body-sized box between two heights?
local function filled(cf,pos,bottom,top,depth)
 local at=cf.Rotation+V(pos.X,(bottom+top)/2,pos.Z)
 return #workspace:GetPartBoundsInBox(at,V(1.9,top-bottom,depth),boxes)>0
end
-- Room to stand here (checked again on landing). The first .6 is left free for slopes and steps.
function Vaulting.free(town,cf,land,stand)
 filters(town)
 return not filled(cf,land,land.Y-stand+.6,land.Y+HEAD,1.5)
end
local function open(cf,a,b,stand)
 if workspace:Raycast(a,b-a,rays) then return false end
 local steps=math.max(1,math.ceil((b-a).Magnitude/.7))
 for i=0,steps do
  local p=a:Lerp(b,i/steps)
  if filled(cf,p,p.Y-stand,p.Y+HEAD,.9) then return false end
 end
 return true
end
-- plan or nil,reason: "target" "reach" "height" "locked" "blocked". slack forgives network delay (server only).
function Vaulting.plan(town,part,pos,stand,slack)
 local kind=Vaulting.kind(town,part)
 if not kind then return nil,"target" end
 filters(town)
 slack=slack or 0
 local cf,size=part.CFrame,part.Size
 local rel=cf:PointToObjectSpace(pos)
 local side=rel.Z>=0 and 1 or -1
 local half=size.X/2
 if math.abs(rel.Z)-size.Z/2>Vaulting.Reach+slack or math.abs(rel.X)>half+.6+slack then return nil,"reach" end
 local top=cf.Y+(kind=="Window" and -size.Y/2 or size.Y/2)
 local climb=top-(pos.Y-stand)
 if climb<.8 or climb>Vaulting.Climb+slack*.5 then return nil,"height" end
 -- A pane's +Z faces out of the building. Smashed glass is no way round a locked door, but it always lets you out.
 if kind=="Window" and side>0 and locked(town,part.Name) then return nil,"locked" end
 local limit=math.max(0,half-(kind=="Window" and 1.2 or .3))
 local x=math.clamp(rel.X,-limit,limit)
 local peak=top+.15+stand
 local over=V(pos.X,peak,pos.Z)
 for _,shift in {0,1.3,-1.3,2.6,-2.6} do
  if math.abs(x+shift)>limit then continue end
  local g=cf*V(x+shift,0,rel.Z)
  local gate=V(g.X,peak,g.Z)
  if not open(cf,over,gate,stand) then continue end
  for _,far in {2.3,3.1,1.7,3.9} do
   local goal=cf*V(x+shift,0,-side*(size.Z/2+far))
   local hit=workspace:Raycast(V(goal.X,top+1.2,goal.Z),V(0,-1.2-Vaulting.Drop,0),rays)
   -- A floor, not furniture: well below the top, and not too steep to stand on.
   if not hit or hit.Normal.Y<.75 or top-hit.Position.Y<.8 then continue end
   local land=V(goal.X,hit.Position.Y+stand,goal.Z)
   local above=V(goal.X,peak,goal.Z)
   if not Vaulting.free(town,cf,land,stand) or not open(cf,gate,above,stand) then continue end
   if filled(cf,land,land.Y-stand+.6,peak+HEAD,.9) then continue end
   return {kind=kind,part=part,start=pos,gate=gate,land=land,peak=peak,frame=cf.Rotation,
    dir=(cf:VectorToWorldSpace(V(0,0,-side))*FLAT).Unit}
  end
 end
 return nil,"blocked"
end
-- The nearest obstacle in front of someone looking along `look` (flat, unit), planned.
function Vaulting.find(town,pos,look,stand)
 filters(town)
 local best,near=nil,Vaulting.Reach
 local function consider(part)
  if not Vaulting.kind(town,part) then return end
  local rel=part.CFrame:PointToObjectSpace(pos)
  local d=math.abs(rel.Z)-part.Size.Z/2
  if d>near or math.abs(rel.X)>part.Size.X/2+.6 then return end
  if look:Dot(part.CFrame:VectorToWorldSpace(V(0,0,rel.Z>=0 and -1 or 1)))>.5 then best,near=part,d end
 end
 local panes=town:FindFirstChild("Windows")
 for _,w in panes and panes:GetChildren() or {} do
  if w:IsA("BasePart") and (w.Position-pos).Magnitude<10 then consider(w) end
 end
 for _,part in workspace:GetPartBoundsInRadius(pos,Vaulting.Reach+1.5,boxes) do consider(part) end
 if not best then return nil,"target" end
 return Vaulting.plan(town,best,pos,stand)
end
-- Root position at p = 0..1. `from` replaces the start: a client begins wherever it already is.
function Vaulting.path(plan,p,from)
 from=from or plan.start
 local rise,cross=ease(p/.42),ease((p-.25)/.6)
 local fall=math.clamp((p-.62)/.38,0,1)
 local at=from:Lerp(plan.gate,rise):Lerp(plan.land,cross)
 local y=from.Y+(plan.peak-from.Y)*rise
 return V(at.X,y+(plan.land.Y-y)*fall*fall,at.Z)
end
return Vaulting
