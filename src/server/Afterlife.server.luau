-- Afterlife: what an eliminated player can still do in a Classic night. Everyone who is out shares one small pool of
-- energy that refills slowly, and each of them has a cooldown per power, so the living get a hint now and then.
--  Flicker: a lit lamp near a teammate dips three times. Drawn by the clients (Afterlife.client). Light.Enabled is never
--   touched here, so power, snapped lamps, Blackout and what the Night Caller treats as lit all stay as they were.
--  Whisper: a cold breath and a frost hand print on a surface near a living player.
--  Reveal: outlines one unsearched container or battery for the living players close to it. Nobody is given anything.
--  Cameras: the town's CCTV through the same view the living get at a monitor (Survival.client draws it). Free.
-- None of it makes noise, lures or moves the Night Caller, or shows where he is.
-- Remote Night.Afterlife. Client: "Flicker",player  "Whisper",origin,direction  "Reveal",player  "Cameras".
-- Server: "Flicker",lamp  "Whisper",position,normal,direction  "Reveal",part or model,until  "No",reason.
-- The remote's attributes hold Energy, Max and each power's cost; players have After<Power> (server time it is ready).
-- Off under workspace.LastBusTest unless workspace.AfterlifeInTests is set.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Tags=game:GetService("CollectionService")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local town=workspace:WaitForChild("Briar Glen")
local now=function() return workspace:GetServerTimeNow() end
local remote=Instance.new("RemoteEvent")
remote.Name="Afterlife"
local testing=Run:IsStudio() and workspace:GetAttribute("LastBusTest")
if testing and not workspace:GetAttribute("AfterlifeInTests") then remote:SetAttribute("Off",true) remote.Parent=night return end

local POOL={Max=100,Start=35,Refill=.4} -- per second, whatever the number of ghosts
local POWERS={
 Flicker={cost=30,wait=30},
 Whisper={cost=25,wait=25},
 Reveal={cost=50,wait=90},
 Cameras={cost=0,wait=1},
}
local LAMP,SIGN,FIND,SEE=42,45,38,50 -- studs from the living player: lamp, sign, find, and who is shown the find
local SHOW=6 -- seconds a find stays outlined
local GAP=.35 -- seconds between requests from one player
for kind,power in POWERS do remote:SetAttribute(kind,power.cost) end
remote:SetAttribute("Max",POOL.Max)

local energy,round=POOL.Start,nil
local states={} -- player -> {next=request time, ready={power=time}}
local lampBusy,shown={}, {} -- lamp -> time it is free; find -> true once revealed tonight
local function publish() remote:SetAttribute("Energy",math.floor(energy)) end
publish()

local function classic() return night:GetAttribute("Phase")=="Night" and night:GetAttribute("Mode")=="Classic" end
local function ghost(p)
 return classic() and p.Parent==Players and p:GetAttribute("Status")=="Out" and p:GetAttribute("Role")~="Keeper"
  and not p:GetAttribute("InDepot")
end
local function living(p)
 if typeof(p)~="Instance" or not p:IsA("Player") or p.Parent~=Players or p:GetAttribute("Role")=="Keeper" then return nil end
 local status=p:GetAttribute("Status")
 if status~="Playing" and status~="Down" then return nil end
 return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end
local function closest(pos)
 local best=math.huge
 for _,p in Players:GetPlayers() do
  local r=living(p)
  if r then best=math.min(best,(r.Position-pos).Magnitude) end
 end
 return best
end
local function vector(v) return typeof(v)=="Vector3" and v==v and v.Magnitude<5000 end

local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.IgnoreWater=true
walls.RespectCanCollide=true

-- The nearest lamp that is really lit. Fixtures of the bus, the depot and the relay masts carry meaning of their own.
local function litLamp(pos)
 if night:GetAttribute("RegionEvent")=="Blackout" then return nil end
 local t=now()
 local best,bd=nil,LAMP
 for _,lamp in Tags:GetTagged("Lamp") do
  if not lamp:IsA("BasePart") or not lamp:IsDescendantOf(town) or lamp.Name=="Mast beacon" or lamp:GetAttribute("Snapped") then continue end
  local d=(lamp.Position-pos).Magnitude
  if d>=bd or t<(lampBusy[lamp] or 0) or lamp:FindFirstAncestor("Lobby") or lamp:FindFirstAncestor("Last Bus") then continue end
  local light=lamp:FindFirstChildWhichIsA("Light")
  if light and light.Enabled then best,bd=lamp,d end
 end
 return best
end
-- The nearest thing still worth walking to, on about the same floor. Each is pointed out once a night.
local function find(pos)
 local best,bd=nil,FIND
 local function consider(item,at,use)
  if shown[item] or not use or not use.Enabled or math.abs(at.Y-pos.Y)>9 then return end
  local d=(at-pos).Magnitude
  if d<bd then best,bd=item,d end
 end
 local boxes=town:FindFirstChild("Searchables")
 for _,m in boxes and boxes:GetChildren() or {} do
  local front=m:IsA("Model") and m:FindFirstChild("Front")
  local handle=front and front:FindFirstChild("Handle",true)
  if handle and not m:GetAttribute("Open") then consider(m,handle.Position,handle:FindFirstChild("Use")) end
 end
 local cells=town:FindFirstChild("Batteries")
 for _,part in cells and cells:GetChildren() or {} do
  if not part:GetAttribute("Taken") then consider(part,part.Position,part:FindFirstChild("Use")) end
 end
 return best
end

-- The same cameras, in the same order, as the kit's monitors (Survival.luau).
local feeds={}
do
 local expansion=town:FindFirstChild("Expansion")
 local tools=expansion and expansion:FindFirstChild("Tools")
 for _,o in tools and tools:GetDescendants() or {} do
  if o:IsA("BasePart") and o.Name=="CCTV" then
   table.insert(feeds,{view=o.CFrame,name=o:GetAttribute("Label") or o:GetAttribute("Area")})
  end
 end
 table.sort(feeds,function(a,b) return a.view.Position.X<b.view.Position.X end)
end
local kit=night:WaitForChild("Survival",30)
local watching={}
local function leave(p)
 if not watching[p] then return end
 watching[p]=nil
 p:SetAttribute("SecurityFeed",nil)
end

-- Each returns true when it happened, or false and why not. Nothing is charged for a refusal.
local use={}
function use.Flicker(_,target)
 local r=living(target)
 if not r then return false,"Gone" end
 local lamp=litLamp(r.Position)
 if not lamp then return false,"Lamp" end
 lampBusy[lamp]=now()+5
 remote:FireAllClients("Flicker",lamp)
 return true
end
function use.Whisper(_,origin,dir)
 if not vector(origin) or not vector(dir) or math.abs(dir.Magnitude-1)>.02 then return false end
 if closest(origin)>140 then return false,"Far" end
 local hit=workspace:Raycast(origin,dir.Unit*70,walls)
 if not hit or closest(hit.Position)>SIGN then return false,"Far" end
 -- A sign may startle, so it keeps to the same spacing as every other optional scare.
 local t=now()
 if t<(night:GetAttribute("Quiet") or 0) or t-(night:GetAttribute("ScareAt") or 0)<12 then return false,"Quiet" end
 night:SetAttribute("ScareAt",t)
 remote:FireAllClients("Whisper",hit.Position,hit.Normal,dir.Unit)
 return true
end
function use.Reveal(p,target)
 local r=living(target)
 if not r then return false,"Gone" end
 local item=find(r.Position)
 if not item then return false,"Find" end
 shown[item]=true
 local at=item:GetPivot().Position
 local untilTime=now()+SHOW
 for _,q in Players:GetPlayers() do
  local root=living(q)
  if q==p or q==target or (root and (root.Position-at).Magnitude<=SEE) then remote:FireClient(q,"Reveal",item,untilTime) end
 end
 return true
end
function use.Cameras(p)
 if #feeds==0 or not kit or p:GetAttribute("SecurityFeed") then return false end
 watching[p]=true
 p:SetAttribute("SecurityFeed",true)
 kit:FireClient(p,"Feeds",feeds)
 return true
end
local function request(p,kind,a,b)
 local power=type(kind)=="string" and POWERS[kind]
 if not power or not ghost(p) then return false end
 local s=states[p]
 if not s then s={next=0,ready={}} states[p]=s end
 local t=now()
 if t<s.next then return false end
 s.next=t+GAP
 if watching[p] or t<(s.ready[kind] or 0) then return false end
 if energy<power.cost then remote:FireClient(p,"No","Energy") return false,"Energy" end
 local ok,why=use[kind](p,a,b)
 if not ok then
  if why then remote:FireClient(p,"No",why) end
  return false,why
 end
 energy-=power.cost
 publish()
 s.ready[kind]=t+power.wait
 p:SetAttribute("After"..kind,s.ready[kind])
 return true
end
remote.OnServerEvent:Connect(function(p,kind,a,b) request(p,kind,a,b) end)
if kit then kit.OnServerEvent:Connect(function(p,kind) if kind=="Exit" then leave(p) end end) end
remote.Parent=night

local function forget(p)
 leave(p)
 if not states[p] then return end
 states[p]=nil
 for kind in POWERS do p:SetAttribute("After"..kind,nil) end
end
local last=now()
local function step()
 local t=now()
 local dt=math.min(t-last,1)
 last=t
 if not classic() or round~=night:GetAttribute("Round") then
  round=night:GetAttribute("Round")
  energy=POOL.Start
  table.clear(lampBusy)
  table.clear(shown)
  for p in table.clone(states) do forget(p) end
 end
 local any=false
 for _,p in Players:GetPlayers() do
  if ghost(p) then any=true elseif states[p] then forget(p) end
 end
 -- Nothing builds up before the first player is out.
 if any then energy=math.min(POOL.Max,energy+POOL.Refill*dt) end
 publish()
end
night:GetAttributeChangedSignal("Phase"):Connect(step)
local function follow(p) p:GetAttributeChangedSignal("Status"):Connect(function() if states[p] and not ghost(p) then forget(p) end end) end
Players.PlayerAdded:Connect(follow)
for _,p in Players:GetPlayers() do follow(p) end
Players.PlayerRemoving:Connect(function(p) states[p]=nil watching[p]=nil end)
if testing then
 -- script.Test:Invoke("request",player,kind,...) and friends.
 local test=Instance.new("BindableFunction")
 test.Name="Test"
 test.OnInvoke=function(what,a,...)
  if what=="request" then return request(a,...) end
  if what=="energy" then if a then energy=a publish() end return energy end
  if what=="rest" then forget(a) return true end
  if what=="lamp" then return litLamp(a) end
  if what=="find" then return find(a) end
  if what=="feeds" then return #feeds end
  return nil
 end
 test.Parent=script
end
while true do
 step()
 task.wait(.25)
end
