-- Roblox friend invites. The Roblox prompt opens on the client (Invite.client); this script only helps a friend who
-- arrives through one find the party that sent for them.
-- Each player gets a random code for this server. It travels in the invite's launch data, so a friend who lands here
-- brings back a code only this server knows. Anything else in launch data is ignored: anyone can write their own.
if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("InviteInTests") then return end
local Players=game:GetService("Players")
local Http=game:GetService("HttpService")
local night=game:GetService("ReplicatedStorage"):WaitForChild("Night")
local Parties=require(script.Parent:WaitForChild("DepotParties"))
local kind=if game.PrivateServerId=="" then "Public" elseif game.PrivateServerOwnerId~=0 then "Private" else "Reserved"
local WAIT=90 -- s a new arrival's offer waits for the host to have a party
local codes,owners={},{}
local remote=Instance.new("RemoteEvent")
remote.Name="RobloxInvite" -- server -> client only: code, server kind, player limit
remote.Parent=night

local function notice(p,text)
 local concourse=night:FindFirstChild("Concourse")
 if concourse and p.Parent==Players then concourse:FireClient(p,"Notice",text) end
end
local function inDepot(p) return p:GetAttribute("InDepot")==true and not p:GetAttribute("Departing") end
local function friends(a,b)
 for _=1,2 do
  local ok,yes=pcall(function() return a:IsFriendsWithAsync(b.UserId) end)
  if ok then return yes==true end
  task.wait(2)
 end
 return false
end
-- Launch data can take a few seconds to appear. A player who came by bus (a teleport from this place) has none.
local function launchData(p)
 for _=1,10 do
  if p.Parent~=Players then return nil end
  local ok,join=pcall(function() return p:GetJoinData() end)
  if ok and type(join)=="table" then
   if join.SourcePlaceId then return nil end
   if type(join.LaunchData)=="string" and join.LaunchData~="" then return join.LaunchData end
  end
  task.wait(1)
 end
 return nil
end
local function sender(data)
 if type(data)~="string" or #data~=38 then return nil end
 return owners[data:match("^party:(%x+)$") or ""]
end
local function arrive(guest,data,areFriends)
 local host=sender(data)
 if not host or host==guest or host.Parent~=Players or not areFriends(guest,host) then return "ignored" end
 local told=false
 local deadline=os.clock()+WAIT
 while guest.Parent==Players and host.Parent==Players and os.clock()<deadline do
  if guest:GetAttribute("PartyHostId") then return "elsewhere" end
  if Parties.offer(host,guest) then
   notice(host,"@"..guest.Name.." arrived. Your party invite is waiting for them.")
   return "offered"
  end
  if not told and inDepot(host) and inDepot(guest) and not host:GetAttribute("PartyHostId") then
   told=true
   notice(host,"@"..guest.Name.." arrived. Create a party to ride together.")
  end
  task.wait(.5)
 end
 return "expired"
end

local function add(p)
 if codes[p] then return end
 local code=Http:GenerateGUID(false):gsub("%-",""):lower()
 codes[p]=code
 owners[code]=p
 remote:FireClient(p,code,kind,Players.MaxPlayers)
 if kind=="Reserved" then return end
 local data=launchData(p)
 if data then arrive(p,data,friends) end
end
Players.PlayerAdded:Connect(add)
Players.PlayerRemoving:Connect(function(p)
 if codes[p] then owners[codes[p]]=nil end
 codes[p]=nil
end)
for _,p in Players:GetPlayers() do task.spawn(add,p) end

if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("LastBusTest") then
 require(script.Parent.Hook).invites={arrive=arrive,sender=sender,code=function(p) return codes[p] end}
end
