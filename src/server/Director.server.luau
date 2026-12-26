-- Feeds tonight's director (Director.luau) what the server already knows, and publishes what it decides:
--   Night.Quiet       optional scares hold off until then (0 = no hold)
--   Night.Hush        the town's ambience is out until then (Score mutes it and brings it back by itself)
--   Night.HauntFirst  which close scene Haunts should try first ("Doorway" or "Ceiling")
--   DoubleWanted      on a player: a good moment for a double (server time)
-- Events.server spends its tickets. Classic nights only; Config.Director.Enabled=false leaves everything as it was.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Director=require(script.Parent:WaitForChild("Director"))
local town=workspace:WaitForChild("Briar Glen")
local now=function() return workspace:GetServerTimeNow() end
local circuits={"Market","Juniper","Willow"}
local scenes={Ceiling=true,Doorway=true,Sprawl=true}
local rng=Random.new()
local director,started
local statuses={}

local function set(name,value)
 if night:GetAttribute(name)~=value then night:SetAttribute(name,value) end
end
local function presence()
 local marks=town:FindFirstChild("Marks")
 return marks and marks:FindFirstChild("Presence")
end
local function clear()
 director=nil
 Director.live=nil
 table.clear(statuses)
 set("Quiet",0)
 set("Hush",0)
 set("ScareAt",0)
 set("HauntFirst",nil)
 for _,p in Players:GetPlayers() do if p:GetAttribute("DoubleWanted")~=nil then p:SetAttribute("DoubleWanted",nil) end end
end
local function allowed()
 local C=Config.Director or {}
 return C.Enabled==true and Config.TownEvents~=false and night:GetAttribute("Phase")=="Night" and night:GetAttribute("Mode")~="Hunter"
  and (not workspace:GetAttribute("LastBusTest") or workspace:GetAttribute("DirectorInTests")==true)
end
local function begin()
 clear()
 if not allowed() then return end
 started=now()
 director=Director.new(rng,started,Config.Director)
 Director.live=director
 set("HauntFirst",director:haunt())
end
local function progress()
 local power=night:GetAttribute("Power") or 0
 local need=math.max(1,night:GetAttribute("Need") or 1)
 local best=0
 for i,name in circuits do
  if not night:GetAttribute("Lit"..i) then best=math.max(best,math.min(1,(night:GetAttribute(name) or 0)/need)) end
 end
 return math.clamp((power+best*.9)/3,0,1)
end
local function snapshot(t)
 local token=presence()
 local mode=token and token:GetAttribute("Mode") or "Quiet"
 local climax=night:GetAttribute("Climax")==true
 local castle=night:GetAttribute("CastleOpen")==true and not climax
 local stalk=night:GetAttribute("StalkPhase") or ""
 local S=Config.Stalk or {}
 local opening=S.Enabled~=false and (not workspace:GetAttribute("LastBusTest") or S.InTests==true)
 local standing={}
 for _,p in Players:GetPlayers() do
  local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if r and p:GetAttribute("Status")=="Playing" and p:GetAttribute("Role")~="Keeper" and p:GetAttribute("FieldRoom")~="Underground" then
   table.insert(standing,{id=p.UserId,pos=r.Position,noise=tonumber(p:GetAttribute("Noise")) or 0})
  end
 end
 local people={}
 for _,a in standing do
  local near
  for _,b in standing do
   if a~=b then near=math.min(near or math.huge,(a.pos-b.pos).Magnitude) end
  end
  people[a.id]={x=a.pos.X,z=a.pos.Z,near=near,noise=a.noise}
 end
 return {listening=mode=="Quiet" and stalk=="" and not castle and not climax and t-started>=(opening and 60 or 20),
  hunting=mode=="Hunt",staring=(night:GetAttribute("Stare") or "")~="" or stalk=="Stare",shown=mode~="Quiet",castle=castle,climax=climax,
  region=night:GetAttribute("RegionEvent") or "",progress=progress(),elapsed=(t-started)/math.max(60,Config.Round or 720),
  scareAt=night:GetAttribute("ScareAt"),people=people}
end
local lastMode
local function moved()
 local token=presence()
 local mode=token and token:GetAttribute("Mode")
 if mode==lastMode then return end
 lastMode=mode
 if not director then return end
 local t=now()
 if mode=="Hunt" then director:note(t,"Chase",token:GetAttribute("Focus"))
 elseif scenes[mode] then
  -- One of Haunts' close scenes: it counts, and it used up the choice.
  director:note(t,"Scare",token:GetAttribute("Focus"))
  set("ScareAt",t)
  set("HauntFirst",director:haunt(mode~="Sprawl"))
 end
end
local function caught(p)
 local s=p:GetAttribute("Status")
 local before=statuses[p]
 statuses[p]=s
 if director and before=="Playing" and (s=="Down" or s=="Taken") then director:note(now(),"Catch",p.UserId) end
end
night:GetAttributeChangedSignal("Phase"):Connect(begin)
night:GetAttributeChangedSignal("Stare"):Connect(function()
 local token=presence()
 if director and token and (night:GetAttribute("Stare") or "")~="" then director:note(now(),"Stare",token:GetAttribute("Focus")) end
end)
night:GetAttributeChangedSignal("Power"):Connect(function()
 if director and (night:GetAttribute("Power") or 0)>0 then director:note(now(),"Relay") end
end)
Players.PlayerRemoving:Connect(function(p) statuses[p]=nil end)
begin()
while true do
 task.wait(.25)
 if director and (not allowed() or Director.live~=director) then clear() end
 moved()
 if not director then continue end
 local ok,err=pcall(function()
  for _,p in Players:GetPlayers() do caught(p) end
  local t=now()
  director:observe(t,snapshot(t))
  set("Quiet",director.quiet>t and director.quiet or 0)
  set("Hush",director.hushUntil>t and director.hushUntil or 0)
  local id=director:double(t)
  local p=id and Players:GetPlayerByUserId(id)
  if p then p:SetAttribute("DoubleWanted",t) end
 end)
 if not ok then
  -- Never leave the night muted or on hold: the plain timers take over.
  warn("Last Bus director: "..tostring(err))
  clear()
 end
end
