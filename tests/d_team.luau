-- Pass 4 part 2 (Opus-D): teammate name tags (within 45 studs, hidden while hiding, never on the Night Caller player,
-- "DOWN" when down) and two separate circles. Only the second and third arrivals board. Classic, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal") cfg:SetAttribute("Cap",2)
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="TeamState"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local states={}
game.ReplicatedStorage.TeamState.OnServerEvent:Connect(function(p,s) states[p]=s end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(150,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,now,playRoot,town=H.crew,H.night,H.now,H.playRoot,H.town
 local V=Vector3.new
 local function waitFor(p,what,f,secs)
  local t=os.clock()+(secs or 6)
  while os.clock()<t do
   local s=states[p]
   if s and f(s) then return s end
   task.wait(.15)
  end
  local s=states[p] or {}
  error(what.." ("..p.Name..")  [tags="..tostring(s.tags).." texts="..tostring(s.tagTexts).." goal="..tostring(s.goal).." note="..tostring(s.note).." wp="..tostring(s.waypoint).."]")
 end
 repeat task.wait(.1) until #H.waiting==3 and H.waiting[1]:GetAttribute("InDepot")
 local other=H.waiting[1]
 local r=other.Character.HumanoidRootPart
 r.Anchored=true
 r.CFrame=CFrame.new(town.Lobby.Bays["2"].Position+V(0,3,0))
 repeat task.wait(.1) until other:GetAttribute("Bay")=="2"
 H.remote(other,"Difficulty","Nightmare")
 H.startRound(2)
 repeat task.wait(.2) until H.active()
 task.wait(1)
 local playing,joiner={},nil
 for _,p in Players:GetPlayers() do
  if crew[p] then table.insert(playing,p) elseif p:GetAttribute("Status")=="Waiting" then joiner=p end
 end
 assert(#playing==2 and joiner,"cap 2: "..#playing.." playing, joiner "..tostring(joiner))
 assert(joiner==other and joiner.Character.HumanoidRootPart==r and joiner:GetAttribute("Bay")=="2","other circle disturbed")
 H.remote(other,"StartRound","2")
 local a,b=playing[1],playing[2]
 -- A street point to stand on.
 local nav={}
 for _,n in town.Nav:GetChildren() do if not n:GetAttribute("Ford") then table.insert(nav,n.Position) end end
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 local base=nav[1]+V(0,3,0)
 local function put(p,pos) local r=playRoot(p) or crew[p].root r.Anchored=true r.CFrame=CFrame.new(pos) end
 put(a,base)
 put(b,base+V(20,0,0))
 -- 1. Tags: a sees b within 45 studs, with a distance.
 local s=waitFor(a,"tag on teammate",function(s) return s.tags==b.Name and s.tagTexts:find(" m",1,true)~=nil end)
 table.insert(checks,"tag: "..s.tagTexts)
 b:SetAttribute("Hiding",true)
 waitFor(a,"no tag while hiding",function(s) return s.tags=="" end)
 b:SetAttribute("Hiding",false)
 waitFor(a,"tag back",function(s) return s.tags==b.Name end)
 put(b,base+V(60,0,0))
 waitFor(a,"no tag far away",function(s) return s.tags=="" end)
 put(b,base+V(20,0,0))
 b:SetAttribute("Role","Keeper")
 waitFor(a,"never on the Night Caller",function(s) return s.tags=="" end)
 b:SetAttribute("Role","Survivor")
 crew[b].safe=0
 crew[b].root.Anchored=false
 H.catch(b)
 waitFor(a,"downed tag",function(s) return s.tags==b.Name and s.tagTexts:find("DOWN",1,true)~=nil end)
 table.insert(checks,"tags: hidden, far, Night Caller, down")
 s=waitFor(b,"down: marker points to a teammate",function(s) return s.waypoint:find(a.DisplayName.."@",1,true)==1 end)
 table.insert(checks,"down marker "..s.waypoint)
 -- 2. The other bay stays open. A request made during play must not queue an automatic start.
 waitFor(joiner,"other bay",function(s) return s.depot and s.button=="Round in progress" and s.tags=="" and not s.marker end)
 night:SetAttribute("Ends",now())
 repeat task.wait(.2) until night:GetAttribute("Phase")=="Lobby"
 waitFor(joiner,"host available",function(s) return s.depot and s.button=="Start round" end)
 assert(night:GetAttribute("Round")==1,"queued start")
 H.remote(other,"LeaveCircle","2")
 task.wait(.3)
 assert(not other:GetAttribute("Bay") and town.Lobby.Bays["2"]:GetAttribute("Count")==0,"leave button")
 table.insert(checks,"separate groups, manual restart, leave circle")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
while task.wait(.15) do
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local s={tags="",tagTexts="",goal="",note="",waypoint="",marker=false}
 local depot=me.PlayerGui:FindFirstChild("LastBusLobby")
 if depot and depot:GetAttribute("Rendered") then
  s.depot=depot.Enabled and depot.Root.Lobby.Visible
  s.button=depot.Root.Lobby.StartRound.Text
 end
 if gui then
  s.tags=gui:GetAttribute("Tags") or ""
  s.goal=gui:GetAttribute("Goal") or ""
  s.waypoint=gui:GetAttribute("Waypoint") or ""
  local note=gui:FindFirstChild("GoalNote",true)
  s.note=note and note.Text or ""
 end
 local texts={}
 for _,b in me.PlayerGui:GetChildren() do
  if b:IsA("BillboardGui") and b.Name:sub(1,4)=="Tag_" and b.Enabled then table.insert(texts,b:FindFirstChild("Name").Text.."|"..b:FindFirstChild("Distance").Text) end
 end
 s.tagTexts=table.concat(texts,",")
 local m=workspace:FindFirstChild("GuideMarker")
 local wp=m and m:FindFirstChild("Waypoint")
 s.marker=wp~=nil and wp.Enabled
 game.ReplicatedStorage.TeamState:FireServer(s)
end
]]
print("D_TEAM",test:ExecuteMultiplayerTestAsync(3,"d_team"))
