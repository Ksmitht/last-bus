-- Phones: lights nobody can see are switched off on this client, and street lamps too far into the fog stop casting
-- shadows. Everything follows the camera, so spectating, CCTV, films and the free camera need nothing extra.
-- Only lights the server never touches are switched. Lamps on the grid keep Enabled as the server set it: Graphics, the
-- fuse and relay displays read it as "the power is on". Cabinet beacons, emergency lamps and pickups are left alone too.
if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("CullInTests") then return end
local Lighting=game:GetService("Lighting")
local me=game:GetService("Players").LocalPlayer
local night=game:GetService("ReplicatedStorage"):WaitForChild("Night")
local Run=game:GetService("RunService")
local town=workspace:WaitForChild("Briar Glen")
local UNDER=-100 -- the Lower Line lies below this
local ROCK=-40 -- and can't be seen from above this
local SLACK=14 -- studs between switching off and on again
local lights,shadows={}, {}
local shown={Below=true,Hatch=true,Depot=true}
local low=false
local eye=Vector3.zero

-- The zone of a light, or nil to leave it alone.
local function zoneOf(o,part)
 if part:HasTag("Lamp") then return nil end
 local folder=o:FindFirstAncestor("Architecture")
 if folder and folder.Parent and folder.Parent.Name=="Expansion" then return part.Position.Y<UNDER and "Below" or "Hatch" end
 folder=o:FindFirstAncestor("Annex") or o:FindFirstAncestor("Trophy")
 if folder and folder.Parent and folder.Parent.Name=="Lobby" then return "Depot" end
 return nil
end
local function apply(o,e)
 local on=e.want and shown[e.zone] and not (low and (e.pos-eye).Magnitude>80)
 if o.Enabled~=on then
  e.set=on
  o.Enabled=on
 end
end
local function forget(o)
 local e=lights[o]
 if e then
  lights[o]=nil
  e.changed:Disconnect()
  o.Enabled=e.want
  o:SetAttribute("Zone",nil)
 end
 if shadows[o] then
  shadows[o]=nil
  o.Shadows=true
 end
end
local function track(o)
 if not o:IsA("Light") or lights[o] or shadows[o] then return end
 local part=o.Parent
 if not part or not part:IsA("BasePart") then return end
 if o.Shadows then shadows[o]={pos=part.Position,on=true} end
 local zone=zoneOf(o,part)
 if not zone then return end
 -- All of these are built lit. In low quality the HUD may have switched one off before we got here.
 local e={zone=zone,pos=part.Position,want=o.Enabled or me:GetAttribute("LowQuality")==true}
 lights[o]=e
 o:SetAttribute("Zone",zone)
 e.changed=o:GetPropertyChangedSignal("Enabled"):Connect(function()
  -- Ours, or the server's after all: then that is what to go back to.
  if o.Enabled==e.set then return end
  e.want,e.set=o.Enabled,nil
  apply(o,e)
 end)
 apply(o,e)
end

local function playing()
 local phase=night:GetAttribute("Phase")
 return (phase=="Night" or phase=="Intro") and not me:GetAttribute("InDepot")
end
-- How far anything can be made out. The waiting room has mist instead of fog, and the town in its windows.
local function sight() return playing() and math.max(92,Lighting.FogEnd) or math.huge end
local function toBox(pos,box)
 local q=box.cf:PointToObjectSpace(pos)
 local s=box.size/2
 return Vector3.new(math.max(0,math.abs(q.X)-s.X),math.max(0,math.abs(q.Y)-s.Y),math.max(0,math.abs(q.Z)-s.Z)).Magnitude
end
local depot
local function zones(view)
 local changed=false
 local function set(name,on)
  if shown[name]~=on then shown[name]=on changed=true end
 end
 local under=eye.Y<UNDER
 set("Below",eye.Y<ROCK)
 set("Hatch",not under)
 local floor=not depot and town:FindFirstChild("Lobby") and town.Lobby:FindFirstChild("Floor")
 if floor then depot={cf=floor.CFrame,size=Vector3.new(110,40,60)} end
 set("Depot",not under and (not depot or toBox(eye,depot)<view+(shown.Depot and SLACK or 0)))
 return changed
end
local function shade(view)
 for o,e in shadows do
  -- A lamp lights 43 studs around it.
  local on=eye.Y>=UNDER and (e.pos-eye).Magnitude<math.min(view+43,260)+(e.on and SLACK or 0)
  if on~=e.on then e.on=on o.Shadows=on end
 end
end
local last,nextLook=Vector3.new(1e6,0,0),0
local function step()
 local cam=workspace.CurrentCamera
 if not cam then return end
 eye=cam.CFrame.Position
 local cut=(eye-last).Magnitude>12 -- another camera, a passage, a new spawn: put it right in this frame
 last=eye
 local t=os.clock()
 if not cut and t<nextLook then return end
 nextLook=t+.2
 local view=sight()
 local quality=me:GetAttribute("LowQuality")==true
 local changed=zones(view) or quality~=low or quality
 low=quality
 if changed then for o,e in lights do apply(o,e) end end
 shade(view)
end
town.DescendantAdded:Connect(track)
town.DescendantRemoving:Connect(forget)
for _,o in town:GetDescendants() do track(o) end
-- After everything that moves the camera.
Run:BindToRenderStep("Unseen lights",Enum.RenderPriority.Camera.Value+9,step)
script.Destroying:Connect(function()
 Run:UnbindFromRenderStep("Unseen lights")
 for o in table.clone(lights) do forget(o) end
 for o in table.clone(shadows) do forget(o) end
end)
