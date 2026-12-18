-- Saved progress (TotalEscapes, TotalRescues, Torch, Skin) and settings (Brightness, ReduceFlicker, Captions), plus
-- badges. Every DataStore/Badge call is pcall'd so an
-- unpublished place, Studio without API access, or an outage only means "nothing is saved this session".
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Config=require(Storage:WaitForChild("Config"))
local Progress={data={},dirty={},failures=0}
pcall(function()
 Progress.store=game:GetService("DataStoreService"):GetDataStore(Config.DataStoreName)
end)
local function key(p) return "p_"..p.UserId end
local function torchHex(id)
 for _,c in Config.TorchColors do if c.id==id then return c.hex end end
 return Config.TorchColors[1].hex
end
-- Player settings: saved per player, published as player attributes the clients read.
local settings={Brightness={kind="number",default=.5},ReduceFlicker={kind="boolean",default=false},Captions={kind="boolean",default=false},
 MinimalGuide={kind="boolean",default=false},SeenGuide={kind="boolean",default=false}}
Progress.settings=settings
local function publish(p,d)
 p:SetAttribute("TotalEscapes",d.TotalEscapes)
 p:SetAttribute("TotalRescues",d.TotalRescues)
 p:SetAttribute("Torch",torchHex(d.Torch))
 p:SetAttribute("Skin",d.Skin or "")
 for k in settings do p:SetAttribute(k,d[k]) end
 local stats=p:FindFirstChild("leaderstats")
 local escapes=stats and stats:FindFirstChild("Escapes")
 if escapes then escapes.Value=d.TotalEscapes end
end
function Progress.load(p)
 local d={TotalEscapes=0,TotalRescues=0,Torch=Config.TorchColors[1].id,Skin=""}
 for k,s in settings do d[k]=s.default end
 Progress.data[p]=d
 publish(p,d)
 local store=Progress.store
 if not store then return d end
 local ok,saved=pcall(function() return store:GetAsync(key(p)) end)
 if not ok then
  Progress.failures+=1
  warn("Last Bus progress unavailable for "..p.Name..": "..tostring(saved))
 elseif type(saved)=="table" and Progress.data[p]==d then
  d.TotalEscapes=math.max(d.TotalEscapes,tonumber(saved.TotalEscapes) or 0)
  d.TotalRescues=math.max(d.TotalRescues,tonumber(saved.TotalRescues) or 0)
  if type(saved.Torch)=="string" then d.Torch=saved.Torch end
  if type(saved.Skin)=="string" then d.Skin=saved.Skin end
  for k,s in settings do
   if type(saved[k])==s.kind then d[k]=if s.kind=="number" then math.clamp(saved[k],0,1) else saved[k] end
  end
  publish(p,d)
 end
 return d
end
function Progress.save(p)
 local d,store=Progress.data[p],Progress.store
 if not d or not store or not Progress.dirty[p] then return false end
 Progress.dirty[p]=nil
 local ok,err=pcall(function()
  store:UpdateAsync(key(p),function(old)
   old=type(old)=="table" and old or {}
   return {TotalEscapes=math.max(d.TotalEscapes,tonumber(old.TotalEscapes) or 0),
    TotalRescues=math.max(d.TotalRescues,tonumber(old.TotalRescues) or 0),Torch=d.Torch,Skin=d.Skin,
    Brightness=d.Brightness,ReduceFlicker=d.ReduceFlicker,Captions=d.Captions}
  end)
 end)
 if not ok then
  Progress.failures+=1
  Progress.dirty[p]=true
  warn("Last Bus progress not saved for "..p.Name..": "..tostring(err))
 end
 return ok
end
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
function Progress.add(p,field,n)
 local d=Progress.data[p] or Progress.load(p)
 d[field]+=n or 1
 publish(p,d)
 Progress.dirty[p]=true
 if field=="TotalEscapes" then
  if d.TotalEscapes>=1 then Progress.badge(p,"FirstEscape") end
  if d.TotalEscapes>=10 then Progress.badge(p,"Survivor10") end
 elseif field=="TotalRescues" then
  Progress.badge(p,"Rescuer")
 end
 task.spawn(Progress.save,p)
end
function Progress.torch(p,id)
 local d=Progress.data[p]
 if not d or type(id)~="string" then return false end
 for _,c in Config.TorchColors do
  if c.id==id then
   if d.TotalEscapes<c.escapes then return false end
   d.Torch=id
   Progress.dirty[p]=true
   publish(p,d)
   return true
  end
 end
 return false
end
-- A settings change from the client (Night.Signal "Setting", key, value). Saved with the next save.
function Progress.setting(p,k,v)
 local d=Progress.data[p]
 local s=settings[k]
 if not d or not s or type(v)~=s.kind then return false end
 if s.kind=="number" then
  if v~=v then return false end
  v=math.clamp(math.round(v*100)/100,0,1)
 end
 if d[k]==v then return true end
 d[k]=v
 Progress.dirty[p]=true
 p:SetAttribute(k,v)
 return true
end
-- Flashlight skin selection ("" = none). Shop checks ownership before calling this.
function Progress.skin(p,id)
 local d=Progress.data[p]
 if not d or type(id)~="string" then return false end
 d.Skin=id
 Progress.dirty[p]=true
 p:SetAttribute("Skin",id)
 return true
end
Players.PlayerRemoving:Connect(function(p)
 Progress.save(p)
 Progress.data[p]=nil
 Progress.dirty[p]=nil
end)
game:BindToClose(function()
 for p in Progress.data do task.spawn(Progress.save,p) end
 task.wait(2)
end)
return Progress
