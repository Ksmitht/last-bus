-- Compare built geometry against a reference place without starting Studio.
-- tools/lune.exe run assets/worldCompare LastBus_X6.rbxl LastBus_Astra.rbxl
local rb=require("@lune/roblox")
local fs=require("@lune/fs")
local args=require("@lune/process").args
local rooms={"Hospital","Sewers","Police","School","Bunker","Cemetery"}
-- Gate components, emergency fixtures and props live in different folders.
-- Attribute each to its room footprint and count the connecting tubes separately.
local function area(p)
 local path=p:GetFullName()
 local key=path:match("^Workspace%.Briar Glen%.([^.]+)")
 if key=="Lots" then return "Lots" end
 if key=="Woodland" or key=="Castle" or key=="Streets" then return key end
 if key=="Lobby" then
  return (p:FindFirstAncestor("Annex") or p:FindFirstAncestor("Trophy")) and "Annex" or "Depot"
 end
 if key=="Expansion" then
  local at=p.CFrame.Position
  if at.Y > -100 then return "Surface expansion" end
  for i,name in rooms do
   if math.abs(at.X-((i-1)%3-1)*72)<=24.5 and math.abs(at.Z-(i<=3 and -34 or 34))<=21.5 then return name end
  end
  return "Passages"
 end
 if key=="Field" or key=="Details" or key=="Remains" or key=="Searchables" then return "Props" end
 return "Town"
end
-- Keeper samples lot centres and Regions uses the decoy's occupied volume.
-- These models have world-aligned axes. Include the corners of rotated parts.
local function bounds(model)
 local V=rb.Vector3.new
 local lo,hi=V(1e6,1e6,1e6),V(-1e6,-1e6,-1e6)
 for _,p in model:GetDescendants() do
  if not p:IsA("BasePart") then continue end
  local cf,s=p.CFrame,p.Size*.5
  local ext=cf.RightVector:Abs()*s.X+cf.UpVector:Abs()*s.Y+cf.LookVector:Abs()*s.Z
  lo=lo:Min(cf.Position-ext)
  hi=hi:Max(cf.Position+ext)
 end
 return lo,hi
end
local function snapshot(path)
 local game=rb.deserializePlace(fs.readFile(path))
 local records,stats,counts,extents={},{},{},{}
 local function record(o,kind,...)
  local values={o:GetFullName(),o.ClassName,kind}
  -- Identically named fixtures and markers can have different wiring.
  if o:IsA("BasePart") then table.insert(values,tostring(o.CFrame))
  elseif o:IsA("ProximityPrompt") then table.insert(values,tostring(o.Parent.CFrame))
  elseif o:GetAttribute("Fit") then table.insert(values,tostring(o:GetAttribute("Fit"))) end
  for i=1,select("#",...) do table.insert(values,tostring((select(i,...)))) end
  table.insert(records,table.concat(values,"|"))
  counts[kind]=(counts[kind] or 0)+1
 end
 local function count(key,part)
  local group=stats[key] or {0,0,0,0}
  stats[key]=group
  local idx=part:IsA("BasePart") and 1 or 2
  group[idx]+=1
  if idx==2 and part.Shadows then group[3]+=1 end
  if idx==1 and part.CastShadow then group[4]+=1 end
 end
 for _,root in {game:GetService("Workspace"),game:GetService("ReplicatedStorage")} do
  for _,o in root:GetDescendants() do
   if root.ClassName=="Workspace" and (o:IsA("BasePart") or o:IsA("Light")) then
    count(area(o:IsA("Light") and o.Parent or o),o)
    count("Total",o)
   end
   for k,v in o:GetAttributes() do record(o,"attribute",k,typeof(v),v) end
   for _,tag in o:GetTags() do record(o,"tag",tag) end
   if o:IsA("Model") then
    record(o,"primary",o.PrimaryPart and o.PrimaryPart:GetFullName(),o.PrimaryPart and o.PrimaryPart.CFrame)
    if o.Parent.Name=="Lots" or o.Name=="FalseBus" then extents[o:GetFullName()]={bounds(o)} end
   end
   if o:IsA("ProximityPrompt") then
    record(o,"prompt",o.ObjectText,o.ActionText,o.MaxActivationDistance,o.HoldDuration,o.RequiresLineOfSight,
     o.Enabled,o.KeyboardKeyCode,o.GamepadKeyCode,o.UIOffset,o.Exclusivity,o.ClickablePrompt,o.Style)
   elseif o:IsA("BasePart") then
    if o.CanCollide or o.CanTouch or o.CanQuery or o.Transparency==1 or next(o:GetAttributes()) or #o:GetTags()>0
     or o.Name=="SchoolTube" or o.Name=="Emergency" or o.Name=="Danger" or o.Name=="Vending" or o.Name=="Floor"
     or o.Name=="Exit inlay" or o.Name=="Guide" or o.Name=="Station" or o.Name=="Waylight" or o.Name=="Banner"
     or o:FindFirstAncestor("Doors") or o:FindFirstAncestor("Windows") or o:FindFirstAncestor("Cabinets") then
     record(o,"part",o.CFrame,o.Size,o.CanCollide,o.CanTouch,o.CanQuery,o.Anchored,o.Transparency,o.Material,o.Color,
      o:IsA("Part") and o.Shape)
    end
   elseif o:IsA("Light") and (o.Parent:HasTag("Lamp") or o.Parent.Name=="Beacon" or o.Parent.Name=="Emergency"
    or o.Parent.Name=="Danger" or o.Parent.Name=="SchoolTube" or o.Parent.Name=="Record") then
    record(o,"fixture",o.Parent.CFrame,o.Enabled,o.Range,o.Brightness,o.Color,o.Shadows)
   end
  end
 end
 table.sort(records)
 print(path,#records,"records",counts)
 return records,stats,extents
end
local old,a,original=snapshot(assert(args[1],"reference place required"))
local new,b,current=snapshot(assert(args[2],"candidate place required"))
print("Area | parts / lights / shadow lights / casters (before -> after)")
for _,key in {"Town","Streets","Woodland","Lots","Props","Castle","Depot","Annex","Surface expansion","Passages",unpack(rooms)} do
 print(key,table.concat(a[key],"/"),"->",table.concat(b[key],"/"))
end
print("Total",table.concat(a.Total,"/"),"->",table.concat(b.Total,"/"))
assert(#old==#new,"record count changed")
for i,line in old do assert(line==new[i],line.." changed to "..new[i]) end
local size,delta=0,0
for name,ends in original do
 size+=1
 for i,point in ends do delta=math.max(delta,(point-current[name][i]).Magnitude) end
end
assert(delta<.0001,"model bounds changed by "..delta.." studs")
print("Protected records match",size,"model bounds, largest difference",delta,"studs")
