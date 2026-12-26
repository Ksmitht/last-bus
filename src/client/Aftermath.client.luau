-- The first minute after the opening shot, in seconds from the Night attribute OpeningAt. All of it is local dressing:
--    2  the street lamps around you surge and burst, one after another, coming closer
--   11  somebody runs across the road ahead of you
--   17  a house alarm goes off near by
--   60  the radio tells you where the power has to come back
-- Between 30 and 60 the server walks the real Night Caller on, so nothing that looks like him may be on stage by then.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Score=require(Storage:WaitForChild("Score"))
local Land=require(Storage:WaitForChild("Land"))
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local town=workspace:WaitForChild("Briar Glen")
local V=Vector3.new
local FLAT=V(1,0,1)
local WARM,RED=Color3.fromRGB(255,226,170),Color3.fromRGB(255,48,30)
local LATE=3 -- a beat this many seconds overdue (someone joined, or a long hitch) is dropped
local running

local function outside()
 local status=me:GetAttribute("Status")
 return night:GetAttribute("Phase")=="Night" and not me:GetAttribute("InDepot") and (status=="Playing" or status=="Down")
  and me:GetAttribute("Role")~="Keeper"
end
local function callerAbout()
 local marks=town:FindFirstChild("Marks")
 local token=(marks and marks:FindFirstChild("Presence")) or workspace:FindFirstChild("Presence")
 local mode=token and token:GetAttribute("Mode")
 return mode~=nil and mode~="Quiet"
end

-- Street lamps -----------------------------------------------------------------------------------------------
local function powered(lamp)
 for _,o in lamp:GetDescendants() do
  if o:IsA("Light") and o.Enabled then return true end
 end
 return false
end
local function burstLamps(show,eye)
 local grid=town:FindFirstChild("Grid")
 local near={}
 for _,p in grid and grid:GetChildren() or {} do
  -- A lamp that is really lit belongs to a district with power. Leave it alone.
  if p:IsA("BasePart") and p.Name=="Street lamp" and not powered(p) then
   local far=(p.Position-eye).Magnitude
   if far<135 then table.insert(near,{part=p,far=far}) end
  end
 end
 table.sort(near,function(a,b) return a.far<b.far end)
 local count=math.min(#near,Stagecraft.simple() and 3 or 5)
 for i=count,1,-1 do
  local part=near[i].part
  local when=2+(count-i)*(6/math.max(1,count-1))
  local lamp
  show.at(when,function()
   lamp=show.stage:overlay(part,WARM,30,0)
   lamp.set(0)
   Score.event("Lamp",part.Position)
  end)
  show.at(when+.5,function()
   if not lamp then return end
   lamp.set(0)
   show.stage:sparks(part.Position-V(0,.6,0),44)
   local flash=show.stage:light(part.Position-V(0,2,0),WARM,38,Stagecraft.gentle() and 1.2 or 4)
   show.fades[flash]=.45
  end)
  show.during(when,when+.5,function(u)
   if lamp then lamp.set(u*u*.9) end
  end)
 end
end

-- The runner -------------------------------------------------------------------------------------------------
-- A straight dash of open, dry, level ground across the player's view.
local function crossing(root)
 local cam=workspace.CurrentCamera
 local look=cam.CFrame.LookVector*FLAT
 if look.Magnitude<.1 then return nil end
 look=look.Unit
 local rules=RaycastParams.new()
 local ignore={}
 for _,p in Players:GetPlayers() do if p.Character then table.insert(ignore,p.Character) end end
 rules.FilterType=Enum.RaycastFilterType.Exclude
 rules.FilterDescendantsInstances=ignore
 local function clear(a,b) return workspace:Raycast(a,b-a,rules)==nil end
 for _,far in {44,36,52,29} do
  for _,turn in {0,12,-12,24,-24} do
   local ahead=CFrame.Angles(0,math.rad(turn),0):VectorToWorldSpace(look)
   local side=V(-ahead.Z,0,ahead.X)
   local middle=root.Position+ahead*far
   local points={}
   for i=-3,3 do
    local p=middle+side*i*4.6
    local y=Stagecraft.ground(p.X,p.Z,root.Position.Y-3)
    if Land.distance(p.X,p.Z)<4 or math.abs(y-root.Position.Y+3)>6 then break end
    if #points>0 and math.abs(points[#points].Y-y)>2 then break end
    table.insert(points,V(p.X,y,p.Z))
   end
   if #points<7 then continue end
   local up=V(0,2.6,0)
   if clear(points[1]+up,points[4]+up) and clear(points[4]+up,points[7]+up) and clear(cam.CFrame.Position,points[4]+up) then
    if math.random()<.5 then
     local back={}
     for i=7,1,-1 do table.insert(back,points[i]) end
     points=back
    end
    return points
   end
  end
 end
 return nil
end
local function sendRunner(show)
 local source=Stagecraft.template("Shadow")
 if not source then return end
 local nextTry,points,figure,began=0,nil,nil,0
 local PACE=25
 show.during(11,21,function(_,t)
  if points==false then return end
  if callerAbout() then
   if figure then figure.show(false) end
   points=false
   return
  end
  if not points then
   local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
   if t<nextTry or t>18.5 or not root or me:GetAttribute("Hiding") then return end
   nextTry=t+.5
   points=crossing(root)
   if not points then return end
   began=t
   figure=show.stage:figure(source)
   Stagecraft.caption("Someone runs",points[1])
   for i=0,4 do show.at(t+i*.21,function() show.stage:sound(i%2==0 and "Step" or "Step2",points[math.min(7,1+i)],1,1.35,95) end) end
  end
  local gone=(t-began)*PACE
  local length=(points[7]-points[1]).Magnitude
  if gone>=length then
   figure.show(false)
   show.stage:sound("Rustle",points[7],.9,1.1,80)
   points=false
   return
  end
  local at=1+gone/length*6
  local i=math.min(6,math.floor(at))
  local pos=points[i]:Lerp(points[i+1],at-i)
  figure.stride(CFrame.lookAt(pos,pos+(points[7]-points[1])*FLAT),gone,1.05,.3)
  -- He comes out of the fog and goes back into it.
  figure.fade(math.min(1,gone/4,(length-gone)/4))
 end)
end

-- The house alarm --------------------------------------------------------------------------------------------
local function nearestTo(folder,pos,least,most)
 local best,bd=nil,most
 for _,o in folder and folder:GetChildren() or {} do
  if not o:IsA("PVInstance") then continue end
  local p=o:GetPivot().Position
  local d=(p-pos).Magnitude
  if d>=least and d<bd then best,bd=p,d end
 end
 return best
end
local function soundAlarm(show)
 local bulb,pane
 show.at(17,function()
  local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
  local door=root and nearestTo(town:FindFirstChild("Doors"),root.Position,22,150)
  if not door then return end
  local windows=town:FindFirstChild("Windows")
  for _,p in windows and windows:GetChildren() or {} do
   if p:IsA("BasePart") and not p:GetAttribute("Broken") and (p.Position-door).Magnitude<19 then
    pane=show.stage:overlay(p,RED,20,1.8)
    break
   end
  end
  bulb=show.stage:light(door+V(0,5,0),RED,30,0)
  local s=show.stage:sound("Alarm",door+V(0,4,0),1.1,.84,260)
  if s then show.at(25.6,function() show.stage:hush(s,.4) end) end
  Stagecraft.caption("A house alarm goes off",door)
 end)
 show.during(17,26,function(_,t)
  if not bulb then return end
  -- Reduced flicker: a slow swell instead of a blink.
  local on=if t>25.7 then 0 elseif Stagecraft.gentle() then .6+.2*math.sin(t*1.6) else .5+.5*math.sin(t*7)
  bulb.Brightness=3.4*on
  if pane then pane.set(.15+.75*on) end
 end)
 show.at(26,function()
  if bulb then bulb.Brightness=0 end
  if pane then pane.set(0) end
 end)
end

-- The radio --------------------------------------------------------------------------------------------------
local WINDS={"north","north-east","east","south-east","south","south-west","west","north-west"}
local function heading(from,to)
 local d=to-from
 return WINDS[math.round(math.atan2(d.X,-d.Z)/(math.pi/4))%8+1]
end
local function callRadio()
 local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
 local relays=town:FindFirstChild("Relays")
 local best,bd
 for _,relay in relays and relays:GetChildren() or {} do
  if relay:IsA("BasePart") and relay:GetAttribute("Mode")~="Done" and root then
   local d=(relay.Position-root.Position).Magnitude
   if not bd or d<bd then best,bd=relay,d end
  end
 end
 if not best then return end
 Score.walkie()
 Stagecraft.toast(string.format("RADIO   “%s first. Fix its fuse boxes, then throw the relay. Head %s.”",best.Name,heading(root.Position,best.Position)),7)
end

-- Runs the list of beats against the server clock.
local function begin(openingAt)
 local show={stage=Stagecraft.new("First minute"),beats={},spans={},fades={}}
 function show.at(time,action) show.beats[{time=time,action=action}]=true end
 function show.during(from,to,action) show.spans[{from=from,to=to,action=action}]=true end
 local mine={}
 running=mine
 local step
 local function finish()
  step:Disconnect()
  if running==mine then running=nil end
  show.stage:destroy()
 end
 local function update(dt)
  local t=workspace:GetServerTimeNow()-openingAt
  if not outside() or t>75 or running~=mine then
   finish()
   return
  end
  local due={}
  for beat in show.beats do if t>=beat.time then table.insert(due,beat) end end
  table.sort(due,function(a,b) return a.time<b.time end)
  for _,beat in due do
   show.beats[beat]=nil
   if t-beat.time<LATE then beat.action() end
  end
  for span in show.spans do
   if t>=span.to then show.spans[span]=nil
   elseif t>=span.from then span.action((t-span.from)/(span.to-span.from),t) end
  end
  for bulb,seconds in show.fades do
   bulb.Brightness*=math.exp(-dt*3/seconds)
   if bulb.Brightness<.02 then
    show.fades[bulb]=nil
    bulb.Parent:Destroy()
   end
  end
  show.stage:step(dt)
 end
 step=Run.PreRender:Connect(function(dt)
  local ok,err=pcall(update,dt)
  if not ok then
   warn("First minute stopped",err)
   finish()
  end
 end)
 show.at(1.6,function()
  local root=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
  if root then burstLamps(show,root.Position) end
 end)
 sendRunner(show)
 soundAlarm(show)
 show.at(60,callRadio)
end

-- OpeningAt is set just before Phase and Status change, so look at all of them.
local played
local function consider()
 local at=night:GetAttribute("OpeningAt")
 if type(at)~="number" or at==played or running or not outside() then return end
 -- Like the server's part of the first minute, this stays out of the automated tests unless they ask for it.
 if workspace:GetAttribute("LastBusTest") and Config.Stalk.InTests~=true then return end
 if workspace:GetServerTimeNow()-at>62 then return end
 played=at
 begin(at)
end
for _,name in {"OpeningAt","Phase"} do night:GetAttributeChangedSignal(name):Connect(consider) end
for _,name in {"Status","InDepot"} do me:GetAttributeChangedSignal(name):Connect(consider) end
consider()
