-- Membership is measured from the actual floor markings. Preserve entry order for host hand-off.
local Config=require(game.ReplicatedStorage.Config)
local maps=require(game.ReplicatedStorage.DepotMaps)
local night=game.ReplicatedStorage.Night
local room=workspace["Briar Glen"].Lobby
local bays={}
for _,pad in room.Bays:GetChildren() do
 bays[pad.Name]={pad=pad,members={}}
end
local Depot={}

local function inside(p)
 if not p:GetAttribute("InDepot") or p:GetAttribute("Departing") or p:GetAttribute("Training") then return nil end
 local c=p.Character
 local root=c and c:FindFirstChild("HumanoidRootPart")
 local h=c and c:FindFirstChildOfClass("Humanoid")
 if not root or not h or h.Health<=0 or not c.Parent then return nil end
 for id,bay in bays do
  -- Cylinders run along their local X axis, which points up in the depot.
  local q=bay.pad.CFrame:PointToObjectSpace(root.Position)
  if q.X>0 and q.X<8 and q.Y*q.Y+q.Z*q.Z<=(bay.pad.Size.Y/2)^2 then return id end
 end
end

local function publish(bay)
 local pad,members=bay.pad,bay.members
 local host=members[1]
 local votes={Hunter=0,Classic=0,Normal=0,Nightmare=0}
 local counts=table.create(#maps,0)
 for _,p in members do
  local index=table.find(maps,p:GetAttribute("MapVote"))
  if index then counts[index]+=1 end
  for _,key in {"Vote","DiffVote"} do
   local v=p:GetAttribute(key)
   if votes[v] then votes[v]+=1 end
  end
 end
 -- The first rider to board among tied choices breaks a tie. Abstentions don't count.
 local winner,best=maps[1],0
 for _,p in members do
  local choice=p:GetAttribute("MapVote")
  local total=counts[table.find(maps,choice)] or 0
  if total>best then winner,best=choice,total end
 end
 for i,n in counts do pad:SetAttribute("MapVotes"..i,n) end
 pad:SetAttribute("Map",winner)
 local private=host and host:GetAttribute("PartyHostId")~=nil or false
 pad:SetAttribute("Private",private)
 pad:SetAttribute("PartyMissing",private and math.max(0,(host:GetAttribute("PartySize") or 1)-#members) or 0)
 local hunter=#members>=Config.HunterMinPlayers and votes.Hunter>votes.Classic
 pad:SetAttribute("Mode",hunter and "Hunter" or "Classic")
 pad:SetAttribute("Difficulty",votes.Nightmare>votes.Normal and "Nightmare" or "Normal")
 pad:SetAttribute("Count",#members)
 pad:SetAttribute("HostId",host and host.UserId)
 pad:SetAttribute("HostName",host and host.DisplayName)
 local label=pad.Board.Lettering.Type
 local line=private and "PRIVATE" or host and (#members>=Config.Cap and "FULL" or host.DisplayName) or "WALK IN"
 local text=("BAY 0%s    %d / %d\n%s"):format(pad.Name,#members,Config.Cap,line)
 if label.Text~=text then label.Text=text end
end

function Depot.isHost(p,id)
 return bays[id] and bays[id].members[1]==p
end

local function removeRider(p,returnToAisle)
 local bay=bays[p:GetAttribute("Bay")]
 if not bay then return end
 local i=table.find(bay.members,p)
 if i then table.remove(bay.members,i) end
 p:SetAttribute("Bay",nil)
 p:SetAttribute("Vote","")
 p:SetAttribute("DiffVote","")
 p:SetAttribute("TravelError",nil)
 if returnToAisle and p.Character then
  local floor=room.Floor
  local x=floor.CFrame:PointToObjectSpace(bay.pad.Position).X
  p.Character:PivotTo(floor.CFrame*CFrame.new(x,floor.Size.Y/2+3,3.5))
 end
end

function Depot.leave(p,returnToAisle)
 local bay=bays[p:GetAttribute("Bay")]
 if not bay then return end
 -- A private circle belongs to its organizer. Never promote a guest to public host.
 if bay.members[1]==p and p:GetAttribute("PartyHostId") then
  for i=#bay.members,2,-1 do removeRider(bay.members[i],true) end
 end
 removeRider(p,returnToAisle)
 publish(bay)
end

function Depot.update(players)
 local positions={}
 for _,p in players do
  positions[p]=inside(p)
  if positions[p]~=p:GetAttribute("Bay") then Depot.leave(p) end
  if not positions[p] then p:SetAttribute("BayBlocked",nil) end
 end
 for _,p in players do
  local id=positions[p]
  local bay=bays[id]
  if bay and not p:GetAttribute("Bay") and inside(p)==id then
   local host=bay.members[1]
   local party=p:GetAttribute("PartyHostId")
   local reason
   if host and host:GetAttribute("PartyHostId")~=party then
    reason=party and "Find an empty circle" or "Private party"
   elseif not host and party and party~=p.UserId then
    reason="Follow your party host"
   elseif #bay.members>=Config.Cap then
    reason="Circle full"
   else
    table.insert(bay.members,p)
    p:SetAttribute("Bay",id)
   end
   p:SetAttribute("BayBlocked",reason)
  end
 end
 for _,bay in bays do publish(bay) end
end

-- Called immediately after update, before yielding. A stale button press cannot start another bay.
function Depot.board(host,id)
 local bay=bays[id]
 if not Depot.isHost(host,id) then return end
 if bay.pad:GetAttribute("PartyMissing")>0 then return end
 local group=table.clone(bay.members)
 local mode,difficulty=bay.pad:GetAttribute("Mode"),bay.pad:GetAttribute("Difficulty")
 local map=bay.pad:GetAttribute("Map")
 night:SetAttribute("Map",map)
 for _,p in group do
  -- Multiple public buses can be in their departure film at once.
  p:SetAttribute("BoardingMap",map)
  removeRider(p,false)
 end
 publish(bay)
 return group,mode,difficulty
end
return Depot
