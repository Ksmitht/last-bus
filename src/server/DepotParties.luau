-- Invite-only groups of riders in this depot. Joining a party never joins a circle.
local Players=game:GetService("Players")
local Config=require(game.ReplicatedStorage.Config)
local Depot=require(script.Parent.Depot)
local Parties={}
local parties,invitations,inviteAfter={},{},{}

local function available(p)
 return p and p.Parent==Players and p:GetAttribute("InDepot") and not p:GetAttribute("Departing")
end

local function clearInvite(p)
 invitations[p]=nil
 p:SetAttribute("PartyInvite",nil)
end

local function publish(group)
 for _,p in group do
  parties[p]=group
  p:SetAttribute("PartyHostId",group[1].UserId)
  p:SetAttribute("PartySize",#group)
 end
end

local function detach(p)
 parties[p]=nil
 p:SetAttribute("PartyHostId",nil)
 p:SetAttribute("PartySize",nil)
end

local function leave(p)
 local group=parties[p]
 if not group then return end
 Depot.leave(p,true)
 if group[1]==p then
  for _,member in group do detach(member) end
  for guest,invite in invitations do
   if invite.group==group then clearInvite(guest) end
  end
 else
  table.remove(group,table.find(group,p))
  detach(p)
  publish(group)
 end
end

local function invite(group,target)
 local entry={group=group}
 invitations[target]=entry
 target:SetAttribute("PartyInvite",group[1].UserId)
 task.delay(45,function()
  if invitations[target]==entry then clearInvite(target) end
 end)
end

-- For a friend who arrived through the host's Roblox invite. Joining is still up to them.
function Parties.offer(host,guest)
 local group=parties[host]
 if host==guest or not group or group[1]~=host or #group>=Config.Cap or not available(host) or not available(guest)
  or parties[guest] or guest:GetAttribute("Bay") or invitations[guest] then return false end
 invite(group,guest)
 return true
end

function Parties.action(p,action,target)
 local group=parties[p]
 if action=="Create" then
  if group or p:GetAttribute("Bay") then return "Step outside the circle first." end
  clearInvite(p)
  publish({p})
  return "Private party created. Invite friends here."
 elseif action=="Invite" then
  if not group or group[1]~=p or #group>=Config.Cap then return "Only a host with space can invite." end
  if typeof(target)~="Instance" or not target:IsA("Player") or not available(target)
   or parties[target] or target:GetAttribute("Bay") then return "This rider is unavailable." end
  local now=os.clock()
  if invitations[target] or now<(inviteAfter[p] or 0) then return "Please wait before sending another invite." end
  inviteAfter[p]=now+2
  invite(group,target)
  return "Invitation sent to @"..target.Name
 elseif action=="Accept" or action=="Decline" then
  local invite=invitations[p]
  if not invite or invite.group[1]~=target then return "That invitation expired." end
  if action=="Decline" then clearInvite(p) return "Invitation declined." end
  if p:GetAttribute("Bay") then return "Leave your circle before joining." end
  clearInvite(p)
  local g=invite.group
  if group or not available(target) or parties[target]~=g or #g>=Config.Cap then return "This party is unavailable." end
  table.insert(g,p)
  publish(g)
  return "Joined @"..target.Name..". Walk to their circle."
 elseif action=="Leave" then
  leave(p)
  return "You left the party."
 end
end

Players.PlayerRemoving:Connect(function(p)
 clearInvite(p)
 leave(p)
 inviteAfter[p]=nil
end)
return Parties
