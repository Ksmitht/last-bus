-- Rewards on the server: pays each participant when the night's summary is published, sells and equips gear in the depot,
-- and puts backpacks and outfits on characters. The rules are in the shared Rewards module, saving is in Progress.
-- Night.RewardsCall (RemoteFunction): "State" | "Buy",id | "Equip",slot,id -> ok, message.
-- Night.RewardsNews (RemoteEvent): "State",state | "Payout",report.
-- Player attributes: Tickets, SurvivorLevel, Title, TorchStyle, PackStyle, CoatStyle (0 = the default, set by Progress).
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Rewards=require(Storage:WaitForChild("Rewards"))
local Progress=require(script.Parent:WaitForChild("Progress"))
local hook=Run:IsStudio() and workspace:GetAttribute("LastBusTest") and require(script.Parent:WaitForChild("Hook")) or nil
local night=Storage:WaitForChild("Night")
local call=Instance.new("RemoteFunction")
call.Name="RewardsCall"
local news=Instance.new("RemoteEvent")
news.Name="RewardsNews"
local clock=os.time -- UTC

-- State for the panels ----------------------------------------------------------------------------------------
local function state(p)
 local d=Progress.data[p]
 if not d then return nil end
 local r=d.Rewards
 local day=Rewards.day(clock())
 return {ready=Progress.ready(p),keeps=Progress.store~=nil,tickets=r.Tickets,earned=r.Earned,xp=r.XP,owned=r.Owned,equip=r.Equip,
  archive=r.Archive,prestige=r.Prestige,weekly=r.Weekly,completed=r.Completed,
  ach=r.Ach,stats=r.Stats,day=day,daily=Rewards.today(r,day),last=r.Last,escapes=d.TotalEscapes,rescues=d.TotalRescues}
end
-- Several changes in one frame go out as one message.
local queued={}
local function push(p)
 if queued[p] then return end
 queued[p]=true
 task.defer(function()
  queued[p]=nil
  local s=p.Parent and state(p)
  if s then news:FireClient(p,"State",s) end
 end)
end
table.insert(Progress.changed,push)

-- Pay ----------------------------------------------------------------------------------------------------------
-- What the round looked like when it started: Rounds clears some of it in the same step that ends the night.
local round={}
local function begun()
 if night:GetAttribute("Phase")~="Night" then return end
 round={id=night:GetAttribute("Round"),modifier=night:GetAttribute("Modifier"),start=night:GetAttribute("OpeningAt"),week=Rewards.week(Rewards.day(clock()))}
end
night:GetAttributeChangedSignal("Phase"):Connect(begun)
begun()
local paid=setmetatable({},{__mode="k"}) -- player -> the last round they were paid for
-- Only this round's crew ever gets a NightSummary; people waiting in the depot don't.
local function pay(p)
 local text=p:GetAttribute("NightSummary")
 local id=night:GetAttribute("Round")
 if type(text)~="string" or id==nil or paid[p]==id then return end
 local ok,summary=pcall(function() return Http:JSONDecode(text) end)
 if not ok or type(summary)~="table" then return end
 paid[p]=id
 local known=round.id==id and round or {}
 local bus=night:GetAttribute("ClimaxEnd") or 0
 local survived=tonumber(summary.survived)
 local now=clock()
 local report=Progress.night(p,Rewards.describe(summary,{
  day=Rewards.day(now),time=now,mode=night:GetAttribute("Mode"),difficulty=night:GetAttribute("Difficulty"),
  week=known.week,ending=p:GetAttribute("ArchiveEnding"),sprinted=p:GetAttribute("WeeklySprint"),
  modifier=known.modifier,roster=night:GetAttribute("Roster"),escaped=night:GetAttribute("Escaped"),field=p:GetAttribute("FieldBonus"),
  left=bus>0 and known.start and survived and bus-(known.start+survived) or nil,
 }))
 if report then
  report.outcome=summary.outcome
  report.saved=Progress.ready(p)
  news:FireClient(p,"Payout",report)
 end
 return report
end

-- Gear ---------------------------------------------------------------------------------------------------------
-- PolishArt.PackN: pivot on the back of the torso, reaching out along +Z. PolishArt.CoatN: pivot at the torso's centre.
-- Both are authored for a torso 2 studs wide and 1 deep, facing -Z.
local function strip(char,name)
 for _,o in char:GetChildren() do if o.Name==name then o:Destroy() end end
end
local function wear(char,torso,slot,style,frame,scale)
 local art=Storage:FindFirstChild("PolishArt")
 local source=art and art:FindFirstChild(slot..style)
 if not source or not source:IsA("Model") then return end
 local model=source:Clone()
 model.Name="Gear"..slot
 model:ScaleTo(model:GetScale()*scale)
 local pivot=model:GetPivot()
 local parts={}
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then table.insert(parts,o)
  elseif o:IsA("LuaSourceContainer") or o:IsA("JointInstance") or o:IsA("WeldConstraint") then o:Destroy() end
 end
 for _,o in parts do
  local place=frame*pivot:ToObjectSpace(o.CFrame)
  o.Anchored=false o.Massless=true
  o.CanCollide=false o.CanTouch=false o.CanQuery=false
  o.CFrame=torso.CFrame*place
  local weld=Instance.new("Weld")
  weld.Name="Worn"
  weld.Part0=torso
  weld.Part1=o
  weld.C0=place
  weld.Parent=o
 end
 model.Parent=char
end
local function dress(p)
 local char=p.Character
 if not char or not char.Parent then return end
 strip(char,"GearPack")
 strip(char,"GearCoat")
 -- The Night Caller player wears his own body.
 if p:GetAttribute("Role")=="Keeper" and not p:GetAttribute("InDepot") then return end
 local torso=char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
 if not torso or not torso:IsA("BasePart") then return end
 local pack,coat=p:GetAttribute("PackStyle") or 0,p:GetAttribute("CoatStyle") or 0
 -- R15 splits the torso in two: aim for the middle of both.
 local lower=torso.Name=="UpperTorso" and char:FindFirstChild("LowerTorso")
 local middle=lower and -lower.Size.Y/2 or 0
 local scale=math.clamp(torso.Size.X/2,.7,1.5)
 if coat>0 then wear(char,torso,"Coat",coat,CFrame.new(0,middle,0),scale) end
 if pack>0 then
  local back=torso.Size.Z/2
  if coat>0 then back=math.max(back,.55*scale) end
  wear(char,torso,"Pack",pack,CFrame.new(0,middle,back),scale)
 end
end
-- Several triggers in one frame (both styles, a new body) dress once.
local dressing={}
local function redress(p)
 if dressing[p] then return end
 dressing[p]=true
 task.defer(function()
  dressing[p]=nil
  if p.Parent then dress(p) end
 end)
end
local function body(p,char)
 -- Scaling and body packages may swap the torso part after spawning.
 char.ChildAdded:Connect(function(o)
  if o.Name=="UpperTorso" or o.Name=="LowerTorso" or o.Name=="Torso" then redress(p) end
 end)
 redress(p)
end

-- Requests -----------------------------------------------------------------------------------------------------
local last={}
local function free(p,kind,gap)
 local t=os.clock()
 local times=last[p]
 if not times then times={} last[p]=times end
 if t-(times[kind] or -math.huge)<gap then return false end
 times[kind]=t
 return true
end
local function request(p,action,a,b)
 if action=="State" then
  if not free(p,"State",.5) then return nil end
  return state(p)
 end
 if action~="Buy" and action~="Equip" and action~="Weekly" and action~="Prestige" and action~="Gesture" then return false,"" end
 if p:GetAttribute("InDepot")~=true or p:GetAttribute("Departing") then return false,"Only in the depot." end
 if not free(p,"Change",.15) then return false,"One moment…" end
 if action=="Weekly" then return Progress.weekly(p,Rewards.week(Rewards.day(clock())),a) end
 if action=="Prestige" then return Progress.prestige(p,a) end
 if action=="Gesture" then
  local d=Progress.data[p]
  if not d or not Rewards.emote(d.Rewards,a) then return false,"That emote is locked." end
  if not free(p,"Gesture",2.5) then return false,"One moment…" end
  p:SetAttribute("Gesture",a)
  p:SetAttribute("GestureAt",workspace:GetServerTimeNow())
  return true,""
 end
 if action=="Buy" then
  if type(a)~="string" then return false,"That isn't for sale." end
  return Progress.buy(p,a)
 end
 return Progress.equip(p,a,b)
end
call.OnServerInvoke=request

local function joined(p)
 p:GetAttributeChangedSignal("NightSummary"):Connect(function() pay(p) end)
 for _,k in {"PackStyle","CoatStyle","Role"} do
  p:GetAttributeChangedSignal(k):Connect(function() redress(p) end)
 end
 p.CharacterAdded:Connect(function(char) body(p,char) end)
 p.CharacterAppearanceLoaded:Connect(function() redress(p) end)
 if p.Character then body(p,p.Character) end
 pay(p)
 push(p)
end
Players.PlayerAdded:Connect(joined)
for _,p in Players:GetPlayers() do joined(p) end
Players.PlayerRemoving:Connect(function(p) last[p]=nil end)
call.Parent=night
news.Parent=night
if hook then hook.Rewards={pay=pay,state=state,request=request,dress=dress,rules=Rewards} end
-- A new day brings new challenges.
local today=Rewards.day(clock())
while true do
 task.wait(15)
 local day=Rewards.day(clock())
 if day~=today then
  today=day
  for _,p in Players:GetPlayers() do push(p) end
 end
end
