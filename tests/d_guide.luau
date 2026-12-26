-- Pass 4 (Opus-D): the guide. The objective card names the next job, the gold waypoint + edge arrow point at it, a
-- locked door rattles (panel RattleAt) and sends you to its key (key part attr Where), first-night tips show one at a
-- time, Minimal guide hides tips, a downed player gets clear text and a low view. One player, Classic, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="GuideState"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local state={}
game.ReplicatedStorage.GuideState.OnServerEvent:Connect(function(p,s) state=s end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(140,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,now,playRoot,town=H.crew,H.night,H.now,H.playRoot,H.town
 local function waitFor(what,f,secs)
  local t=os.clock()+(secs or 8)
  while os.clock()<t do
   if f(state) then return end
   task.wait(.2)
  end
  error(what.."  [goal="..tostring(state.goal).." note="..tostring(state.note).." wp="..tostring(state.waypoint).." tip="..tostring(state.tip).."]")
 end
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 local p=Players:GetPlayers()[1]
 assert(playRoot(p),"no player")
 -- 1. Night start: the card names the next job and the waypoint points at it; a first tip shows.
 waitFor("objective + waypoint",function(s)
  return (s.goal:find("Fix the amber fuse boxes",1,true) or s.goal:find("Get the ",1,true)) and s.waypoint~="" and s.marker
 end,12)
 table.insert(checks,"objective: "..state.goal.." / waypoint "..state.waypoint)
 waitFor("first-night tip",function(s) return s.tip:find("gold marker",1,true)~=nil end)
 table.insert(checks,"tip")
 -- The guide never points at the Night Caller.
 assert(not state.goal:find("Night Caller",1,true) and not state.waypoint:find("Night Caller",1,true),"guide shows him")
 -- The box by the spawn comes first while it is live and close. Fixing it hands over to the ordinary list.
 local first=town.Cabinets:FindFirstChild(night:GetAttribute("FirstFuse") or "")
 if first and first:GetAttribute("Mode")=="Ready" and (first.Position-playRoot(p).Position).Magnitude<120 then
  waitFor("nearest box first",function(s) return s.goal=="Get the nearest fuse box running" and s.waypoint~="" end)
  local was=night:GetAttribute("FirstFuse")
  night:SetAttribute("FirstFuse","")
  waitFor("ordinary list",function(s) return s.goal:find("Fix the amber fuse boxes",1,true) or s.goal:find("key",1,true) end)
  night:SetAttribute("FirstFuse",was)
  table.insert(checks,"first box: "..first.Name)
 end
 -- 2. Keys carry where they lie; a locked door rattles and sends you to its key.
 local where=0
 for _,k in town:GetDescendants() do
  if k:IsA("BasePart") and typeof(k:GetAttribute("Where"))=="string" then where+=1 end
 end
 assert(where>0,"no key has a Where attribute")
 local door
 for _,m in town.Doors:GetChildren() do if m.Panel:GetAttribute("Lock") then door=m.Panel break end end
 assert(door,"no locked door")
 local id=door:GetAttribute("Lock")
 local r=playRoot(p)
 r.Anchored=true
 r.CFrame=CFrame.new(door.Position-door.CFrame.LookVector*4)
 task.wait(.3)
 local before=now()
 H.trigger(door.Use,p)
 assert(door:GetAttribute("RattleAt") and door:GetAttribute("RattleAt")>=before-.05,"RattleAt not set")
 waitFor("key hint",function(s) return s.goal:find("Get the "..id.." key",1,true)~=nil and s.waypoint:find("key",1,true)~=nil end)
 table.insert(checks,"locked door -> "..state.goal.." ("..state.note..")")
 -- 3. Minimal guide: the card only (no tips, no waypoint or arrow).
 H.remote(p,"Setting","MinimalGuide",true)
 assert(p:GetAttribute("MinimalGuide")==true,"setting not saved")
 waitFor("minimal: card only",function(s) return s.tip=="" and s.waypoint=="" and not s.marker and s.goal~="" end)
 H.remote(p,"Setting","MinimalGuide",false)
 waitFor("guide back",function(s) return s.waypoint~="" end)
 table.insert(checks,"minimal")
 -- 4. Down: clear text, a low view, no waypoint.
 r.Anchored=false
 crew[p].safe=0
 H.catch(p)
 waitFor("down card",function(s) return s.goal:find("breath",1,true)~=nil and s.offset<-1.5 and s.waypoint=="" end)
 table.insert(checks,string.format("down: %s, view %.1f",state.goal,state.offset))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
while task.wait(.2) do
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local s={goal="",note="",waypoint="",tip="",marker=false,offset=0}
 if gui then
  s.goal=gui:GetAttribute("Goal") or ""
  s.waypoint=gui:GetAttribute("Waypoint") or ""
  s.tip=gui:GetAttribute("Tip") or ""
  local note=gui:FindFirstChild("GoalNote",true)
  s.note=note and note.Text or ""
 end
 local m=workspace:FindFirstChild("GuideMarker")
 local wp=m and m:FindFirstChild("Waypoint")
 s.marker=wp~=nil and wp.Enabled
 local hum=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 s.offset=hum and hum.CameraOffset.Y or 0
 game.ReplicatedStorage.GuideState:FireServer(s)
end
]]
print("D_GUIDE",test:ExecuteMultiplayerTestAsync(1,"d_guide"))
