-- Pass 4 part 2 (Opus-D): the lobby teaches the night (How to play opens for a first-timer: 3 steps, good to know,
-- controls), votes show live counts, the ready button stands out, the intro states the objective, and the Results
-- screen shows your night (boxes, keys, times caught, outcome, time out there), the team's districts and a tip.
-- One player, Classic, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",4) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",10) cfg:SetAttribute("Results",6) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="LobbyState"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local Http=game:GetService("HttpService")
local state={}
game.ReplicatedStorage.LobbyState.OnServerEvent:Connect(function(p,s) state=s end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(170,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,now,playRoot,town=H.crew,H.night,H.now,H.playRoot,H.town
 local function waitFor(what,f,secs)
  local t=os.clock()+(secs or 8)
  while os.clock()<t do
   if f(state) then return end
   task.wait(.15)
  end
  local dump={}
  for k,v in state do table.insert(dump,k.."="..tostring(v)) end
  table.sort(dump)
  error(what.."  ["..table.concat(dump," ").."]")
 end
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" and #Players:GetPlayers()>=1
 local p=Players:GetPlayers()[1]
 -- 1. A first-timer sees How to play: three steps, good-to-know lines, a controls table.
 waitFor("how to play opens",function(s) return s.help==true and s.steps==3 and s.controls==true end)
 assert(state.stepText:find("fuse",1,true) and state.stepText:find("relay",1,true) and state.stepText:find("bus",1,true),"steps: "..state.stepText)
 table.insert(checks,"how to play: "..state.stepText)
 -- 2. Votes show counts; the ready button is gold until you're ready.
 H.remote(p,"Vote","Classic")
 H.remote(p,"Difficulty","Normal")
 waitFor("vote counts",function(s) return s.classicVotes=="1" and s.normalVotes=="1" and s.hunterVotes=="" end)
 assert(state.readyBg=="ffc273","ready button not gold: "..tostring(state.readyBg))
 H.remote(p,"Ready",true)
 waitFor("ready state",function(s) return s.readyText:find("Ready",1,true) and s.readyBg~="ffc273" end)
 H.remote(p,"Setting","SeenGuide",true)
 assert(p:GetAttribute("SeenGuide")==true,"SeenGuide not saved")
 table.insert(checks,"votes + ready")
 -- 3. The intro states the objective.
 waitFor("intro objective",function(s) return s.objective:find("bus",1,true)~=nil end,25)
 table.insert(checks,"intro: "..state.objective)
 -- 4. A night with a fuse box, a key and two catches.
 repeat task.wait(.15) until H.active()
 local r=playRoot(p)
 assert(r,"no player")
 local function move(pos) r.Anchored=true r.CFrame=CFrame.new(pos) end
 local cab
 for _,c in town.Cabinets:GetChildren() do if c:GetAttribute("Mode")=="Ready" then cab=c break end end
 move(cab.Position-cab.CFrame.LookVector*4)
 H.trigger(cab.Use,p)
 assert(cab:GetAttribute("Mode")=="Done","box")
 local key
 for _,k in town:GetDescendants() do
  if k:IsA("BasePart") and k:GetAttribute("KeyId") and k:FindFirstChild("Use") and typeof(k:GetAttribute("Where"))=="string" then key=k break end
 end
 assert(key,"no key part")
 move(key.Position+Vector3.new(0,2,0))
 H.trigger(key.Use,p)
 assert(crew[p].keys[key:GetAttribute("KeyId")],"key not taken")
 r.Anchored=false
 crew[p].safe=0
 H.catch(p)
 task.wait(6)
 assert(crew[p].status=="Playing","no solo recovery")
 crew[p].safe=0
 H.catch(p)
 local t=now()+12
 repeat task.wait(.2) until night:GetAttribute("Phase")=="Results" or now()>t
 assert(night:GetAttribute("Phase")=="Results","no results")
 local raw=p:GetAttribute("NightSummary")
 assert(typeof(raw)=="string","no NightSummary")
 local d=Http:JSONDecode(raw)
 assert(d.boxes==1 and d.keys==1 and d.caught==2 and d.outcome=="Taken" and d.survived>0 and #d.tip>10,"summary "..raw)
 table.insert(checks,"summary "..raw)
 waitFor("results card",function(s) return s.summary==true and s.statBoxes=="1" and s.statKeys=="1" and s.resultTip==d.tip and s.line:find("Taken",1,true)~=nil end)
 table.insert(checks,"results: "..state.line)
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
while task.wait(.15) do
 local s={help=false,steps=0,controls=false,stepText="",classicVotes="",hunterVotes="",normalVotes="",readyBg="",readyText="",
  objective="",summary=false,statBoxes="",statKeys="",resultTip="",line=""}
 local lobby=me.PlayerGui:FindFirstChild("LastBusLobby")
 local card=lobby and lobby:FindFirstChild("Root") and lobby.Root:FindFirstChild("Lobby")
 if card then
  local help=card:FindFirstChild("HowTo")
  s.help=lobby:GetAttribute("HelpOpen")==true and help~=nil and help.Visible
  if help then
   local texts={}
   for i=1,3 do
    local tile=help:FindFirstChild("Step"..i)
    if tile then
     s.steps+=1
     for _,o in tile:GetChildren() do if o:IsA("TextLabel") and o.Name~="Badge" and o.TextSize==15 then table.insert(texts,o.Text) end end
    end
   end
   s.stepText=table.concat(texts," / "):lower()
   for _,o in help:GetChildren() do if o:IsA("TextLabel") and o.Text=="CONTROLLER" then s.controls=true end end
  end
  for _,o in card:GetChildren() do
   if o:IsA("TextButton") then
    local v=o:FindFirstChild("Votes")
    if o.Text=="Classic" and v then s.classicVotes=v.Text end
    if o.Text=="Hunter" and v then s.hunterVotes=v.Text end
    if o.Name=="Normal" and v then s.normalVotes=v.Text end
    if o.Text:find("Ready",1,true) then s.readyBg=o.BackgroundColor3:ToHex():lower() s.readyText=o.Text end
   end
  end
 end
 local dep=me.PlayerGui:FindFirstChild("Departure")
 local obj=dep and dep:FindFirstChild("Objective")
 if obj then s.objective=obj.Text end
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local sum=gui and gui:FindFirstChild("Summary",true)
 if sum then
  s.summary=sum.Visible
  local b=sum:FindFirstChild("Stat_boxes",true) local k=sum:FindFirstChild("Stat_keys",true) local l=sum:FindFirstChild("Line")
  s.statBoxes=b and b.Text or "" s.statKeys=k and k.Text or "" s.line=l and l.Text or ""
  s.resultTip=gui:GetAttribute("ResultTip") or ""
 end
 game.ReplicatedStorage.LobbyState:FireServer(s)
end
]]
print("D_LOBBY",test:ExecuteMultiplayerTestAsync(1,"d_lobby"))
