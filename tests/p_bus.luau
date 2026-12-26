-- The bus on film and the working lobby hardware, two real clients. No test branches in the place.
--  Lobby: the departure board follows the circles, the MODE / LEVEL consoles vote only for people in that circle, the
--  training box opens a repair game, changes puzzle and closes without the server hearing about it.
--  Depot film: the coach pulls out past the window, the shot ends with the opening, nothing is left behind.
--  Seat: one boards and watches the other through the window (real bus hidden, windows clear), Seat / Follow toggle.
--  Climax: horns before the deadline. End: the drive into the fog on both screens, results behind it, then a clean depot.
-- Two players, about a minute and a half.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",3) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Climax",24) cfg:SetAttribute("Results",9) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
for _,name in {"BusState","BusOrder"} do
 local remote=Instance.new("RemoteEvent")
 remote.Name=name
 remote.Parent=game.ReplicatedStorage
end
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local order=game.ReplicatedStorage.BusOrder
local states={}
game.ReplicatedStorage.BusState.OnServerEvent:Connect(function(p,s) states[p]=s end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(210,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,now,town,ai=H.crew,H.night,H.now,H.town,H.ai
 local function note(s) table.insert(checks,s) end
 local function waitFor(p,what,f,secs)
  local t=os.clock()+(secs or 8)
  while os.clock()<t do
   if states[p] and f(states[p]) then return states[p] end
   task.wait(.1)
  end
  local dump={}
  for k,v in states[p] or {} do table.insert(dump,k.."="..tostring(v)) end
  table.sort(dump)
  error(what.."  ["..table.concat(dump," ").."]")
 end
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" and #Players:GetPlayers()>=2
 local a,b=unpack(Players:GetPlayers())
 repeat task.wait(.1) until a:GetAttribute("InDepot") and b:GetAttribute("InDepot") and a.Character and b.Character
 local bay=town.Lobby.Bays["1"]
 local function stand(p,pos)
  local r=p.Character.HumanoidRootPart
  r.Anchored=true
  r.CFrame=CFrame.new(pos)
 end
 -- One press on the client, from where stand() put them. It has to reach the prompt; what it does is for the caller to check.
 local presses=0
 local function press(p,prompt)
  presses+=1
  local id=presses
  order:FireClient(p,"press",prompt,id,p.Character.HumanoidRootPart.Position)
  local s=waitFor(p,"no answer to the press on "..prompt.Parent.Name,function(s) return s.pressed==id end,15)
  assert(s.pressError=="",prompt.Parent.Name..": "..s.pressError)
 end
 -- 1. Board and consoles.
 -- Both screens. The console prompts are on in the place until each client has taken them over, hence the second there.
 for _,p in {a,b} do
  waitFor(p,"board and consoles built",function(s) return s.missing=="" and s.consoles==4 and s.row1:find("WALK IN",1,true) and s.row2:find("WALK IN",1,true) end,40)
  waitFor(p,"a console works outside the circle",function(s) return s.votesOn==0 end,1)
 end
 stand(a,bay.Position+Vector3.new(.8,3,-1.5))
 waitFor(a,"consoles open in the circle",function(s) return s.votesOn==2 and s.row1:find("HOST",1,true) and s.row1:find("01/",1,true) end)
 waitFor(b,"other screen follows",function(s) return s.votesOn==0 and s.row1:find("HOST",1,true) end)
 waitFor(a,"flaps settle",function(s) return s.flaps:find("NORMAL",1,true) and s.flaps:find("HOST",1,true) end,5)
 press(a,bay.Difficulty.Use)
 waitFor(b,"nightmare vote on both screens",function(s) return a:GetAttribute("DiffVote")=="Nightmare" and s.row1:find("Nightmare",1,true) end)
 -- The next press votes against what a's own client knows as their vote.
 waitFor(a,"nightmare vote on the voter's screen",function(s) return s.diffVote=="Nightmare" and s.row1:find("Nightmare",1,true) end)
 press(a,bay.Difficulty.Use)
 waitFor(a,"voted back",function(s) return a:GetAttribute("DiffVote")=="Normal" and s.row1:find("Normal",1,true) end)
 press(a,bay.Mode.Use)
 waitFor(a,"mode vote, Hunter locked under three",function(s) return a:GetAttribute("Vote")=="Classic" and bay:GetAttribute("Mode")=="Classic" end)
 note("board + consoles: "..states[a].row1)
 -- 2. Training box.
 local box=town.Lobby.Practice
 stand(b,(box.CFrame*CFrame.new(0,-1.2,5)).Position)
 press(b,box.Use)
 local first=waitFor(b,"training opens",function(s) return s.fuse~="" and s.fuseGui and s.nextBox end).fuse
 -- The lobby looks ten times a second.
 waitFor(b,"lobby panel or title over the training box",function(s) return s.fuse~="" and not s.lobbyGui and not s.title end,.6)
 order:FireClient(b,"next")
 waitFor(b,"next puzzle",function(s) return s.fuse~="" and s.fuse~=first end)
 assert(night:GetAttribute("Phase")=="Lobby" and b:GetAttribute("Status")=="Waiting","training reached the server")
 stand(b,bay.Position+Vector3.new(-1.5,3,-1))
 waitFor(b,"walking off closes it",function(s) return s.fuse=="" and not s.fuseGui and s.lobbyGui end)
 note("training box: "..first.." then the next one, closed by walking off")
 -- 3. The bus leaves the depot.
 repeat task.wait(.1) until bay:GetAttribute("Count")==2
 for _,p in {a,b} do if p.UserId==bay:GetAttribute("HostId") then H.remote(p,"StartRound","1") end end
 for _,p in {a,b} do
  waitFor(p,"depot film",function(s) return s.film=="Depot" and s.coach and s.scriptable and s.moved>5 end,10)
  assert(not states[p].lobbyGui and not states[p].title,"panels over the depot film")
 end
 note("depot film on both screens")
 repeat task.wait(.05) until H.active()
 for _,p in {a,b} do crew[p].safe=now()+999 end
 ai:rest(now(),999)
 for _,p in {a,b} do
  waitFor(p,"depot film struck",function(s) return s.film=="" and s.stages=="" and not s.scriptable and not s.filmGui end)
 end
 -- 4. The seat.
 H.climax()
 local board=H.board
 repeat task.wait(.1) until board.Use.Enabled
 local function move(p,pos)
  local r=crew[p].root
  r.Anchored=true
  r.CFrame=CFrame.new(pos)
 end
 move(b,board.Position+board.CFrame.LookVector*30)
 move(a,board.Position+board.CFrame.LookVector*5)
 night:SetAttribute("BusUnlocked",true)
 H.trigger(board.Use,a)
 assert(crew[a].status=="Escaped" and night:GetAttribute("RiderCount")==1,"boarding "..crew[a].status)
 waitFor(a,"window seat",function(s)
  return s.stages=="Bus seat" and s.coach and s.busHidden and s.clear and s.buttons=="Prev,Next,Fly,Seat" and s.goal:find(b.DisplayName,1,true)~=nil and s.eye<30
 end)
 -- The seat camera eases towards them.
 waitFor(a,"camera is not on the runner",function(s) return s.stages=="Bus seat" and s.toRunner>.9 end,2)
 order:FireClient(a,"action","seat")
 waitFor(a,"follow view",function(s) return s.goal:find("Watching",1,true) and not s.clear end)
 order:FireClient(a,"action","seat")
 waitFor(a,"back in the seat",function(s) return s.clear and not s.goal:find("Watching",1,true) end)
 note("seat: "..states[a].goal.." / "..states[a].goalNote)
 -- 5. Horns, then the drive.
 waitFor(b,"last call",function(s) return s.toast:find("bus leaves in",1,true) or s.toast:find("doors are closing",1,true) end,25)
 local limit=now()+35
 repeat task.wait(.05) until night:GetAttribute("Phase")=="Results" or now()>limit
 assert(night:GetAttribute("Phase")=="Results","no results")
 for _,p in {a,b} do
  waitFor(p,"outro",function(s) return s.film=="Outro" and s.outcome=="Some" and s.coach and s.scriptable end,3)
  assert(not states[p].title,"results card over the film")
 end
 for _,p in {a,b} do waitFor(p,"results over the drive",function(s) return s.film=="Card" and s.title and s.moved>25 end,6) end
 assert(states[a].heading=="YOU MADE IT" and states[b].heading=="THE BUS LEFT","headings "..states[a].heading.." / "..states[b].heading)
 note("outro on both screens: "..states[a].heading.." / "..states[b].heading)
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" and a:GetAttribute("InDepot") and b:GetAttribute("InDepot")
 for _,p in {a,b} do
  waitFor(p,"clean depot",function(s)
   return s.film=="" and s.stages=="" and not s.filmGui and not s.busHidden and not s.caller and s.lobbyGui and not s.scriptable and math.abs(s.fov-71)<3
  end,12)
  assert(states[p].errors=="","client error: "..states[p].errors)
 end
 note("clean reset")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local me=game.Players.LocalPlayer
-- A prompt only works while it is on your screen. When each one came up; connected before anything here can wait.
local showing={}
local prompts=game:GetService("ProximityPromptService")
prompts.PromptShown:Connect(function(prompt) showing[prompt]=os.clock() end)
prompts.PromptHidden:Connect(function(prompt) showing[prompt]=nil end)
local storage=game.ReplicatedStorage
local town=workspace:WaitForChild("Briar Glen")
local gui=me:WaitForChild("PlayerGui")
local errors=""
game:GetService("LogService").MessageOut:Connect(function(m,kind)
 if (kind==Enum.MessageType.MessageWarning and m:find("Last Bus",1,true)) or (kind==Enum.MessageType.MessageError and (m:find("BusRide",1,true) or m:find("Terminals",1,true) or m:find("Nightfall",1,true) or m:find("Lobby",1,true) or m:find("Fuse",1,true))) then
  errors=m:sub(1,200)
 end
end)
-- Hold a prompt's key like a player. The server says where it put us: wait for the body to arrive there and for the prompt
-- to stay up for .3 s, then hold once, until it triggers. Returns what went wrong ("" = triggered).
local function hold(use,stood)
 local fired=false
 local listen=use.Triggered:Connect(function() fired=true end)
 local function aim()
  local cam=workspace.CurrentCamera
  cam.CFrame=CFrame.lookAt(cam.CFrame.Position,use.Parent.Position)
  game:GetService("RunService").RenderStepped:Wait()
 end
 local function body() return me.Character and me.Character:FindFirstChild("HumanoidRootPart") end
 local t,arrived,steady=os.clock(),nil,false
 repeat
  aim()
  local r=body()
  if r and (r.Position-stood).Magnitude<1 then arrived=arrived or os.clock() else arrived=nil end
  steady=arrived~=nil and showing[use]~=nil and os.clock()-math.max(arrived,showing[use])>=.3
 until steady or os.clock()-t>8
 if steady then
  use:InputHoldBegin()
  t=os.clock()
  repeat aim() until fired or os.clock()-t>use.HoldDuration+2
  use:InputHoldEnd()
 end
 listen:Disconnect()
 if fired then return "" end
 local r=body()
 local names={}
 for o in showing do table.insert(names,o.Parent and o.Parent.Name or "?") end
 return string.format("%s (enabled %s, all prompts %s, %.1f studs away, %.1f from where the server put us, showing: %s)",
  steady and "held, but it never triggered" or "no steady prompt on the screen",tostring(use.Enabled),tostring(prompts.Enabled),
  r and (r.Position-use.Parent.Position).Magnitude or -1,r and (r.Position-stood).Magnitude or -1,table.concat(names,","))
end
-- Which game scripts can't answer yet ("" = all can). Prompts are in the place from the start, but a press before the script
-- behind it has connected is lost. The fuse box script makes FuseGame.Next just before it connects the training box, so it
-- counts once both were there on an earlier look as well.
local fuseWired=false
local function missing()
 local out={}
 for _,name in {"LastBus","LastBusLobby"} do
  local o=me.PlayerGui:FindFirstChild(name)
  if not o or not o:GetAttribute("Rendered") then table.insert(out,name) end
 end
 local fuse=me.PlayerGui:FindFirstChild("FuseGame")
 local hall=town:FindFirstChild("Lobby")
 local box=hall and hall:FindFirstChild("Practice")
 local wired=fuse~=nil and fuse:FindFirstChild("Next")~=nil and box~=nil and box:FindFirstChild("Use")~=nil
 if not (wired and fuseWired) then table.insert(out,"training box") end
 fuseWired=wired
 if me:GetAttribute("InDepot")~=true or not me.Character or not me.Character:FindFirstChild("HumanoidRootPart") then table.insert(out,"character") end
 return table.concat(out,",")
end
local pressed,pressError=0,""
storage:WaitForChild("BusOrder").OnClientEvent:Connect(function(what,value,id,stood)
 if what=="press" then
  pressError=value and hold(value,stood) or "the prompt is not on this client"
  pressed=id
 elseif what=="next" then gui.FuseGame.Next:Fire()
 elseif what=="action" then gui.LastBus.Action:Fire(value) end
end)
local from,film=nil,nil
while task.wait(.1) do
 local s={film=me:GetAttribute("BusFilm") or "",outcome=me:GetAttribute("BusOutcome") or "",row1="",row2="",consoles=0,votesOn=0,flaps="",
  stages="",coach=false,moved=0,clear=false,busHidden=false,goal="",goalNote="",buttons="",toast="",heading="",title=false,fuse=me:GetAttribute("FuseOpen") or "",
  caller=me:GetAttribute("OpeningCaller")==true,errors=errors,eye=1e5,toRunner=-1,
  missing=missing(),pressed=pressed,pressError=pressError,diffVote=me:GetAttribute("DiffVote") or ""}
 local cam=workspace.CurrentCamera
 s.scriptable=cam.CameraType==Enum.CameraType.Scriptable
 s.fov=cam.FieldOfView
 local stages={}
 for _,o in workspace:GetChildren() do
  if o:IsA("Folder") and o.Name:sub(1,4)=="Bus " then
   table.insert(stages,o.Name)
   local coach=o:FindFirstChild("Route 07")
   if coach then
    s.coach=true
    local at=coach.Chassis.Position
    if film~=o then film,from=o,at end
    s.moved=(at-from).Magnitude
    s.eye=(cam.CFrame.Position-at).Magnitude
    s.clear=coach["Side route"].Transparency>.95
   end
  end
 end
 s.stages=table.concat(stages,",")
 local bus=town:FindFirstChild("Last Bus")
 local shell=bus and bus:FindFirstChild("Roof") or bus and bus:FindFirstChildWhichIsA("BasePart")
 s.busHidden=shell~=nil and shell.LocalTransparencyModifier>=1
 for _,p in game.Players:GetPlayers() do
  local r=p~=me and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if r then s.toRunner=cam.CFrame.LookVector:Dot((r.Position-cam.CFrame.Position).Unit) end
 end
 local board=gui:FindFirstChild("DepartureBoard")
 if board then
  s.row1,s.row2=board:GetAttribute("Row1") or "",board:GetAttribute("Row2") or ""
  local cells={}
  for _,o in board.Board:GetChildren() do if o:IsA("TextLabel") and #o.Text==1 then table.insert(cells,o.Text) end end
  s.flaps=table.concat(cells)
 end
 for _,o in gui:GetChildren() do if o.Name:sub(1,8)=="Console_" then s.consoles+=1 end end
 local bays=town:FindFirstChild("Lobby") and town.Lobby:FindFirstChild("Bays")
 for _,pad in bays and bays:GetChildren() or {} do
  for _,name in {"Mode","Difficulty"} do
   local use=pad:FindFirstChild(name) and pad[name]:FindFirstChild("Use")
   if use and use.Enabled then s.votesOn+=1 end
  end
 end
 local fuse=gui:FindFirstChild("FuseGame")
 s.fuseGui=fuse~=nil and fuse.Enabled
 s.nextBox=fuse~=nil and fuse.Panel.NextBox.Visible
 local lobby=gui:FindFirstChild("LastBusLobby")
 s.lobbyGui=lobby~=nil and lobby.Enabled
 local shot=gui:FindFirstChild("BusFilm")
 s.filmGui=shot~=nil and shot.Enabled
 local hud=gui:FindFirstChild("LastBus")
 if hud and hud:FindFirstChild("Root") then
  s.goal,s.goalNote=hud:GetAttribute("Goal") or "",hud:GetAttribute("GoalNote") or ""
  s.buttons,s.toast=hud:GetAttribute("Buttons") or "",hud:GetAttribute("Toast") or ""
  local title=hud.Root:FindFirstChild("Title")
  s.title=title~=nil and title.Visible
  for _,o in title and title:GetChildren() or {} do if o:IsA("TextLabel") and o.TextSize==60 then s.heading=o.Text end end
 end
 storage.BusState:FireServer(s)
end
]=]
print("P_BUS",test:ExecuteMultiplayerTestAsync(2,"p_bus"))
