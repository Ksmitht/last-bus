-- Public servers are depots. Each host sends just their bay to a fresh copy of this place.
-- Studio and player-owned private servers use the local town.
local Teleports=game:GetService("TeleportService")
local studio=game:GetService("RunService"):IsStudio()
local Config=require(game.ReplicatedStorage.Config)
local Departures={
 public=not studio and game.PrivateServerId=="",
 reserved=not studio and game.PrivateServerId~="" and game.PrivateServerOwnerId==0,
}

local function failed(p)
 if p.Parent and p:GetAttribute("Departing") then
  p:SetAttribute("Departing",nil)
  p:SetAttribute("TravelError",true)
 end
end
Teleports.TeleportInitFailed:Connect(failed)

function Departures.send(group,mode,difficulty)
 if #group==0 then return end
 local options=Instance.new("TeleportOptions")
 if mode then
  local ids,drinks={},{}
  for i,p in group do
   ids[i]=p.UserId
   if p:GetAttribute("DepotDrink") then table.insert(drinks,p.UserId) end
  end
  options.ShouldReserveServer=true
  options:SetTeleportData({riders=ids,mode=mode,difficulty=difficulty,map=group[1]:GetAttribute("BoardingMap"),drinks=drinks})
 end
 for _,p in group do
  p:SetAttribute("TravelError",nil)
  p:SetAttribute("Departing",true)
 end
 task.spawn(function()
  local ok,err=pcall(function() Teleports:TeleportAsync(game.PlaceId,group,options) end)
  if not ok then
   warn("Last Bus transfer failed",err)
   for _,p in group do failed(p) end
  end
 end)
end

-- Consume the host's existing Start request only once, when the whole party has arrived.
-- An incomplete transfer must never silently start a smaller round.
function Departures.arrivals(waiting)
 local data
 local deadline=os.clock()+30
 repeat
  for _,p in waiting do
   local join=p:GetJoinData()
   local t=join.TeleportData
   if join.SourcePlaceId==game.PlaceId and type(t)=="table" and type(t.riders)=="table"
    and #t.riders>0 and #t.riders<=Config.Cap and table.find(t.riders,p.UserId) then
    data=t
    break
   end
  end
  if data then
   local group={}
   for _,id in data.riders do
    for _,p in waiting do
     if p.UserId==id and not table.find(group,p) then table.insert(group,p) break end
    end
   end
   if #group==#data.riders then
    local hunter=data.mode=="Hunter" and #group>=Config.HunterMinPlayers
    local night=game.ReplicatedStorage.Night
    if night then
     local maps=require(game.ReplicatedStorage.DepotMaps)
     local map=table.find(maps,data.map) and data.map or maps[1]
     night:SetAttribute("Map",map)
     for _,p in group do
      p:SetAttribute("BoardingMap",map)
      if type(data.drinks)=="table" and table.find(data.drinks,p.UserId) then p:SetAttribute("DepotDrink",true) end
     end
    end
    return group,hunter and "Hunter" or "Classic",data.difficulty=="Nightmare" and "Nightmare" or "Normal"
   end
  end
  task.wait(.2)
 until os.clock()>=deadline
end
return Departures
