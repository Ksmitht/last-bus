-- Saved progress: escapes, rescues, torch colour, skin, settings, and the Rewards record (tickets, level, gear,
-- challenges, achievements; rules in the shared Rewards module). Plus badges.
--
-- Nothing here writes absolute totals. Every change is an entry ("add 1 escape", "pay this night", "buy Pack1") that is
-- applied to whatever is stored at that moment, inside UpdateAsync. So a failed load can't overwrite a save, two servers
-- can't undo each other, and a purchase is checked against the real balance. Entries travel in batches with an id that is
-- stored next to the data: if a save went through but reported an error, the retry sees the id and changes nothing.
-- Progress.data[p] is the live view: the last known save with the waiting entries applied on top.
-- Every DataStore/Badge call is pcall'd: an unpublished place, Studio without API access or an outage only means
-- "nothing is saved this session".
local Players=game:GetService("Players")
local Http=game:GetService("HttpService")
local Storage=game:GetService("ReplicatedStorage")
local Config=require(Storage:WaitForChild("Config"))
local Rewards=require(Storage:WaitForChild("Rewards"))
-- changed: functions called with the player after any change to their view.
local Progress={data={},dirty={},failures=0,changed={},Rewards=Rewards}
pcall(function()
 Progress.store=game:GetService("DataStoreService"):GetDataStore(Config.DataStoreName)
end)
local KeepBatches=12
local SaveDelay=3 -- seconds between a small change (settings, gear) and its save
local sessions={} -- player -> {base,loaded,ops,batch,busy,stamp}
local function key(p) return "p_"..p.UserId end
local function torchHex(id)
 for _,c in Config.TorchColors do if c.id==id then return c.hex end end
 return Config.TorchColors[1].hex
end
-- Player settings: saved per player, published as player attributes the clients read.
local settings={Brightness={kind="number",default=.5},ReduceFlicker={kind="boolean",default=false},Captions={kind="boolean",default=false},
 MinimalGuide={kind="boolean",default=false},SeenGuide={kind="boolean",default=false},
 -- The guided first night (client TourBeats): finished beats as bits, and 0 automatic / 1 skipped / 2 replay.
 GuideBeats={kind="number",default=0,max=32767,whole=true},GuideMode={kind="number",default=0,max=2,whole=true}}
Progress.settings=settings

-- Records and entries -------------------------------------------------------------------------------------------
local function count(v) return type(v)=="number" and v==v and math.max(0,math.floor(v)) or 0 end
-- A clean, separate copy of a stored record. Fields this version doesn't know are kept.
local function normal(saved)
 local rec=type(saved)=="table" and table.clone(saved) or {}
 rec.TotalEscapes=count(rec.TotalEscapes)
 rec.TotalRescues=count(rec.TotalRescues)
 if type(rec.Torch)~="string" then rec.Torch=Config.TorchColors[1].id end
 if type(rec.Skin)~="string" then rec.Skin="" end
 for k,s in settings do
  if type(rec[k])~=s.kind or rec[k]~=rec[k] then rec[k]=s.default
  elseif s.kind=="number" then rec[k]=math.clamp(s.whole and math.floor(rec[k]) or rec[k],0,s.max or 1) end
 end
 rec.Rewards=Rewards.normal(rec.Rewards,rec.TotalEscapes,rec.TotalRescues)
 rec.Batches=type(rec.Batches)=="table" and table.clone(rec.Batches) or {}
 return rec
end
local entries={
 add=function(rec,op) rec[op.field]=count(rec[op.field])+op.n return true end,
 set=function(rec,op) rec[op.field]=op.value return true end,
 buy=function(rec,op) return Rewards.buy(rec.Rewards,op.id) end,
 discover=function(rec,op) rec.Rewards.Archive[op.id]=true return true end,
 prestige=function(rec,op) return Rewards.prestige(rec.Rewards,op.rank) end,
 weekly=function(rec,op)
  local r=rec.Rewards
  if r.Completed>=op.week or r.Weekly>op.week then return false end
  r.Weekly=op.active and op.week or 0
  return true
 end,
 equip=function(rec,op) return Rewards.equip(rec.Rewards,op.slot,op.id) end,
 night=function(rec,op) return Rewards.night(rec.Rewards,op.night)~=nil end,
}
local function apply(rec,op) return entries[op.kind](rec,op) end

local function publish(p,d)
 local r=d.Rewards
 p:SetAttribute("TotalEscapes",d.TotalEscapes)
 p:SetAttribute("TotalRescues",d.TotalRescues)
 p:SetAttribute("Torch",torchHex(d.Torch))
 p:SetAttribute("Skin",d.Skin or "")
 for k in settings do p:SetAttribute(k,d[k]) end
 -- Nights played to the end; nil until the real save is known (the first-night guide waits for it).
 p:SetAttribute("NightsPlayed",sessions[p] and sessions[p].loaded and math.max(r.Stats.Nights,d.TotalEscapes) or nil)
 p:SetAttribute("Tickets",r.Tickets)
 p:SetAttribute("SurvivorLevel",(Rewards.level(r.XP)))
 p:SetAttribute("Prestige",r.Prestige)
 p:SetAttribute("TapeCount",Rewards.tapes(r.Archive))
 p:SetAttribute("Title",Rewards.title(r))
 for _,slot in Rewards.Slots do p:SetAttribute(slot.Id.."Style",Rewards.style(r,slot.Id)) end
 local stats=p:FindFirstChild("leaderstats")
 local escapes=stats and stats:FindFirstChild("Escapes")
 if escapes then escapes.Value=d.TotalEscapes end
end
-- Rebuild Progress.data[p] (the same table for the whole visit) and tell everyone who listens.
local function refresh(p)
 local s,d=sessions[p],Progress.data[p]
 if not s or not d then return end
 local rec=normal(s.base)
 -- A batch whose save reported an error may be in the loaded record already.
 if s.batch and not table.find(rec.Batches,s.batch.id) then
  for _,op in s.batch.ops do apply(rec,op) end
 end
 for _,op in s.ops do apply(rec,op) end
 table.clear(d)
 for k,v in rec do d[k]=v end
 Progress.dirty[p]=(s.batch~=nil or #s.ops>0) or nil
 publish(p,d)
 for _,f in Progress.changed do task.spawn(f,p) end
end

-- Saving --------------------------------------------------------------------------------------------------------
local function commit(rec,batch,results)
 for i,op in batch.ops do
  local ok,message=apply(rec,op)
  results[i]={ok,message}
 end
end
-- Save everything that waits. True when nothing is left to save. One save per player at a time.
local function flush(p)
 local s=sessions[p]
 if not s then return false end
 while s.busy do task.wait(.05) end
 while s.batch or #s.ops>0 do
  if not s.batch then
   s.batch={id=Http:GenerateGUID(false),ops=s.ops}
   s.ops={}
  end
  local batch=s.batch
  local store=Progress.store
  local results,rec={},nil
  local ok,err=true,nil
  if store then
   s.busy=true
   ok,err=pcall(function()
    -- May run more than once, and must not yield.
    store:UpdateAsync(key(p),function(old)
     rec=normal(old)
     table.clear(results)
     if table.find(rec.Batches,batch.id) then return nil end
     commit(rec,batch,results)
     table.insert(rec.Batches,batch.id)
     while #rec.Batches>KeepBatches do table.remove(rec.Batches,1) end
     return rec
    end)
   end)
   s.busy=false
   ok=ok and rec~=nil
  else
   -- No DataStore at all: the session's own copy is the only one.
   rec=normal(s.base)
   commit(rec,batch,results)
  end
  if not ok then
   Progress.failures+=1
   warn("Last Bus progress not saved for "..p.Name..": "..tostring(err))
   refresh(p)
   return false
  end
  for i,op in batch.ops do
   op.done=true
   if results[i] then op.ok,op.message=results[i][1],results[i][2] else op.ok=true end
  end
  s.base,s.batch,s.loaded=rec,nil,true
  s.stamp+=1
  refresh(p)
 end
 return true
end
function Progress.save(p)
 if not Progress.dirty[p] then return false end
 return flush(p)
end
local function later(p)
 local s=sessions[p]
 if not s or s.timer then return end
 s.timer=true
 task.delay(SaveDelay,function()
  s.timer=nil
  if sessions[p]==s then flush(p) end
 end)
end
local function push(p,op)
 table.insert(sessions[p].ops,op)
 refresh(p)
 return op
end
-- The newest value of a setting replaces one that is still waiting.
local function set(p,field,value)
 local ops=sessions[p].ops
 for i=#ops,1,-1 do
  if ops[i].kind=="set" and ops[i].field==field then table.remove(ops,i) end
 end
 push(p,{kind="set",field=field,value=value})
 later(p)
end

-- Loading -------------------------------------------------------------------------------------------------------
function Progress.load(p)
 local s=sessions[p]
 if not s then
  s={ops={},stamp=0,tries=0}
  sessions[p]=s
  Progress.data[p]={}
 end
 local d=Progress.data[p]
 local store=Progress.store
 if not store then
  s.base=s.base or normal(nil)
  s.loaded=true
  refresh(p)
  return d
 end
 refresh(p)
 local stamp=s.stamp
 local ok,saved=pcall(function() return store:GetAsync(key(p)) end)
 if sessions[p]~=s then return d end
 if ok then
  -- A save that finished in the meantime is newer than what was read.
  if s.stamp==stamp then s.base=normal(saved) end
  s.loaded=true
 else
  Progress.failures+=1
  warn("Last Bus progress unavailable for "..p.Name..": "..tostring(saved))
  if not s.loaded and not s.retry then
   s.tries+=1
   s.retry=true
   task.delay(math.min(60,5*2^(s.tries-1)),function()
    s.retry=nil
    if sessions[p]==s and not s.loaded then Progress.load(p) end
   end)
  end
 end
 refresh(p)
 return d
end
-- True once the real save is known (or there is no DataStore in this session).
function Progress.ready(p) return sessions[p]~=nil and sessions[p].loaded==true end

function Progress.badge(p,name)
 local id=Config.Badges[name]
 if not id or id==0 then return end
 task.spawn(function()
  pcall(function()
   local badges=game:GetService("BadgeService")
   if not badges:UserHasBadgeAsync(p.UserId,id) then badges:AwardBadge(p.UserId,id) end
  end)
 end)
end
-- Changes -------------------------------------------------------------------------------------------------------
function Progress.add(p,field,n)
 if not sessions[p] then Progress.load(p) end
 push(p,{kind="add",field=field,n=n or 1})
 local d=Progress.data[p]
 if field=="TotalEscapes" then
  if d.TotalEscapes>=1 then Progress.badge(p,"FirstEscape") end
  if d.TotalEscapes>=10 then Progress.badge(p,"Survivor10") end
 elseif field=="TotalRescues" then
  Progress.badge(p,"Rescuer")
 end
 task.spawn(flush,p)
end
function Progress.torch(p,id)
 local d=Progress.data[p]
 if not d or type(id)~="string" then return false end
 for _,c in Config.TorchColors do
  if c.id==id then
   if d.TotalEscapes<c.escapes then return false end
   set(p,"Torch",id)
   return true
  end
 end
 return false
end
-- A settings change from the client (Night.Signal "Setting", key, value).
function Progress.setting(p,k,v)
 local d=Progress.data[p]
 local s=settings[k]
 if not d or not s or type(v)~=s.kind then return false end
 if s.kind=="number" then
  if v~=v then return false end
  v=math.clamp(s.whole and math.floor(v) or math.round(v*100)/100,0,s.max or 1)
 end
 if d[k]==v then return true end
 set(p,k,v)
 return true
end
-- Flashlight skin selection ("" = none). Shop checks ownership before calling this.
function Progress.skin(p,id)
 local d=Progress.data[p]
 if not d or type(id)~="string" then return false end
 set(p,"Skin",id)
 return true
end
-- Pay a finished night (Rewards.describe). Returns the report for the results screen, or nil if it paid nothing.
function Progress.night(p,night)
 local d=Progress.data[p]
 if not d then return nil end
 local report=Rewards.night(Rewards.normal(d.Rewards),night)
 if not report then return nil end
 push(p,{kind="night",night=night})
 task.spawn(flush,p)
 return report
end
-- Yields until the purchase is saved. The balance is checked twice: here, and against the stored record.
function Progress.discover(p,id)
 local d=Progress.data[p]
 if not d or not Rewards.Discoveries[id] or d.Rewards.Archive[id] then return false end
 push(p,{kind="discover",id=id})
 later(p)
 return true
end
function Progress.weekly(p,week,active)
 if not Progress.ready(p) or type(active)~="boolean" then return false,"Progress is loading." end
 local r=Progress.data[p].Rewards
 if r.Completed>=week then return false,"Already completed this week." end
 if (r.Weekly==week)~=active then
  push(p,{kind="weekly",week=week,active=active})
  later(p)
 end
 return true,active and "Weekly run active until you win or opt out." or "Weekly run off."
end
function Progress.prestige(p,rank)
 local s,d=sessions[p],Progress.data[p]
 if not Progress.ready(p) or s.buying then return false,"One moment…" end
 local ok,why=Rewards.prestige(Rewards.normal(d.Rewards),rank)
 if not ok then return false,why end
 s.buying=true
 local op=push(p,{kind="prestige",rank=rank})
 flush(p)
 s.buying=nil
 if op.done then return op.ok,op.message end
 return true,why.." Saving is slow right now."
end
function Progress.buy(p,id)
 local s,d=sessions[p],Progress.data[p]
 if not s or not s.loaded then return false,"Your saved progress is still loading. Try again in a moment." end
 if s.buying then return false,"One moment…" end
 local ok,message=Rewards.canBuy(d.Rewards,id)
 if not ok then return false,message end
 s.buying=true
 local op=push(p,{kind="buy",id=id})
 flush(p)
 s.buying=nil
 if op.done then return op.ok,op.message end
 -- The entry stays in line: tickets and item are saved together, or not at all.
 return true,message.." Saving is slow right now."
end
function Progress.equip(p,slot,id)
 local s,d=sessions[p],Progress.data[p]
 if not s or not s.loaded then return false,"Your saved progress is still loading. Try again in a moment." end
 local ok,message=Rewards.equip(Rewards.normal(d.Rewards),slot,id)
 if not ok then return false,message end
 if d.Rewards.Equip[slot]==id then return true,"" end
 local ops=s.ops
 for i=#ops,1,-1 do
  if ops[i].kind=="equip" and ops[i].slot==slot then table.remove(ops,i) end
 end
 push(p,{kind="equip",slot=slot,id=id})
 later(p)
 return true,""
end

-- Leaving -------------------------------------------------------------------------------------------------------
local function finish(p)
 local s=sessions[p]
 if not s or s.leaving then return end
 s.leaving=true
 for i=1,4 do
  if flush(p) then break end
  task.wait(i)
 end
 sessions[p]=nil
 Progress.data[p]=nil
 Progress.dirty[p]=nil
end
Players.PlayerRemoving:Connect(finish)
game:BindToClose(function()
 for p in table.clone(sessions) do task.spawn(finish,p) end
 local t=os.clock()
 while next(sessions) and os.clock()-t<25 do task.wait(.1) end
end)
-- Leaving for a reserved server: save now, that server loads the same record in a few seconds.
local function watch(p)
 p:GetAttributeChangedSignal("Departing"):Connect(function()
  if p:GetAttribute("Departing") and Progress.dirty[p] then flush(p) end
 end)
end
Players.PlayerAdded:Connect(watch)
for _,p in Players:GetPlayers() do watch(p) end
-- Saves that failed are tried again every minute.
task.spawn(function()
 while true do
  task.wait(60)
  for p in table.clone(sessions) do if Progress.dirty[p] then task.spawn(flush,p) end end
 end
end)
return Progress
