-- The fast start as one real client plays it: the depot, a manual start, the Crash opening at its real length, camera back,
-- no guide paper by itself, a starting item, then a walk from the spawn to the South Feeder and a real button press on it.
-- While still in the depot it audits every Searchable: handle uncovered, room to stand in front of it inside its building,
-- the server's line of sight, and a path from the spawn. The map is only read, never changed.
-- Problems are collected, so one run lists them all. Notes are cosmetic and don't fail it. About a minute and a half.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Opening","Crash") cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("Stalk_InTests",true) cfg:SetAttribute("Supplies_InTests",true)
for _,name in {"PlayState","PlayOrder"} do
 local remote=Instance.new("RemoteEvent")
 remote.Name=name
 remote.Parent=game.ReplicatedStorage
end
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local Paths=game:GetService("PathfindingService")
local Log=game:GetService("LogService")
local order=game.ReplicatedStorage.PlayOrder
local state={}
game.ReplicatedStorage.PlayState.OnServerEvent:Connect(function(_,s) state=s end)
local checks,issues,notes,faults,result={},{},{},{},false
local function finish(s)
 if result then return end
 result=true
 for _,f in faults do table.insert(issues,"server error: "..f) end
 for _,f in state.faults or {} do table.insert(issues,"client error: "..f) end
 if s then table.insert(issues,tostring(s)) end
 local text=table.concat(checks," | ")
 if #notes>0 then text..=" || NOTES "..table.concat(notes,"; ") end
 test:EndTest(text.." >> "..(#issues==0 and "OK" or "FAIL "..#issues..": "..table.concat(issues,"; ")))
end
task.delay(250,function() finish("timeout") end)
-- Script errors, and the warnings our own scripts print when they catch one. Engine and asset messages don't count.
local function fault(text)
 if text:find("CoreGui",1,true) or text:find("CorePackages",1,true) or text:find("[Roblox]",1,true) then return end
 if #faults<8 and not table.find(faults,text) then table.insert(faults,text) end
end
local function ours(line) return line:find("Last Bus",1,true) and not line:find("Last Bus progress",1,true) end
for _,m in Log:GetLogHistory() do
 if m.messageType==Enum.MessageType.MessageError and m.message:find(":%d+: ") then fault(m.message) end
 if m.messageType==Enum.MessageType.MessageWarning and ours(m.message) then fault(m.message) end
end
game:GetService("ScriptContext").Error:Connect(function(text) fault(text) end)
Log.MessageOut:Connect(function(line,kind)
 if kind==Enum.MessageType.MessageWarning and ours(line) then fault(line) end
end)
repeat task.wait() until H.ready
local ok,err=pcall(function()
 assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
 local crew,ai,now,playRoot,night,town=H.crew,H.ai,H.now,H.playRoot,H.night,H.town
 local V,C=Vector3.new,CFrame.new
 local flat=V(1,0,1)
 local rays=H.rays(town)
 local solid=OverlapParams.new()
 solid.FilterType=Enum.RaycastFilterType.Include
 solid.FilterDescendantsInstances={town}
 solid.RespectCanCollide=true
 local function check(good,text) if not good then table.insert(issues,text) end return good end
 local function waitFor(f,secs)
  local t=os.clock()+secs
  repeat
   if f(state) then return true end
   task.wait(.1)
  until os.clock()>t
  return false
 end
 -- What a standing body (root position) would be stuck in; anything lower than a step is fine.
 local function stuck(root)
  local hit=workspace:GetPartBoundsInBox(C(root+V(0,.1,0)),V(2.2,4.4,2.2),solid)[1]
  return hit and hit.Name
 end
 local function route(from,to)
  local path=Paths:CreatePath({AgentRadius=1.5,AgentHeight=5,AgentCanJump=false})
  local fine=pcall(function() path:ComputeAsync(from,to) end)
  return fine and path.Status==Enum.PathStatus.Success and path or nil
 end
 local low=V(0,-2.5,0) -- root position -> just above the floor

 -- 1. The depot. Nothing may start by itself while the audit runs.
 assert(waitFor(function() return night:GetAttribute("Phase")=="Lobby" and #Players:GetPlayers()==1 and Players:GetPlayers()[1]:GetAttribute("InDepot") end,60),"no player in the depot")
 local p=Players:GetPlayers()[1]
 local spawnMark=town.Marks.PlayerSpawn
 local spawnFloor=assert(H.ground(spawnMark.Position,2.5),"no ground under the spawn")
 -- Locked buildings count too: a player gets in with the key.
 local opened={}
 for _,m in town.Doors:GetChildren() do
  local panel=m:FindFirstChild("Panel")
  local mod=panel and panel:GetAttribute("Lock") and panel:FindFirstChildOfClass("PathfindingModifier")
  if mod then opened[mod]=mod.PassThrough; mod.PassThrough=true end
 end
 task.wait(1.5)

 -- 2. The South Feeder, from all twelve places a player can spawn.
 local fuse=assert(town.Cabinets:FindFirstChild(Config.FirstFuse),"no "..tostring(Config.FirstFuse).." on the map")
 local front=fuse.Position-fuse.CFrame.LookVector*4
 local ground=H.ground(front,1,14)
 local post=ground and ground+V(0,3,0)
 if check(post,"feeder: no ground in front of it") then
  local why=stuck(post)
  check(not why,"feeder: no room to stand, "..tostring(why).." is in the way")
  check(H.wading(post)<.6,"feeder: under water")
  local hit=workspace:Raycast(post,fuse.Position-post,rays)
  check(not hit or hit.Instance==fuse,"feeder: "..(hit and hit.Instance.Name or "?").." is between player and box")
  local lost={}
  for i=1,12 do
   local at=(spawnMark.CFrame*C(((i-1)%4-1.5)*5,0,math.floor((i-1)/4)*6)).Position
   local g=H.ground(at,2.5)
   local blocked=g and stuck(g+V(0,3,0))
   if not g or blocked or not route(g+V(0,.5,0),post+low) then table.insert(lost,i..(blocked and " (in "..blocked..")" or "")) end
  end
  check(#lost==0,"feeder: no way there from spawn place "..table.concat(lost,", "))
  if #lost==0 then table.insert(checks,string.format("feeder %.0f studs from the spawn, reachable from 12 places",((post-spawnMark.Position)*flat).Magnitude)) end
 end

 -- 3. Every Searchable.
 local folder=assert(town:FindFirstChild("Searchables"),"no Searchables on the map")
 local boxes=folder:GetChildren()
 check(#boxes==24,"Searchables: "..#boxes.." instead of 24")
 local visible={}
 for _,o in town:GetDescendants() do
  if o:IsA("Part") and o.Shape==Enum.PartType.Block and o.Transparency<.8 and not o:IsDescendantOf(folder) then table.insert(visible,o) end
 end
 local spots,good,filled={},0,{}
 for _,m in boxes do
  local name=m.Name
  local site=m:GetAttribute("Site")
  if site then filled[site]=true end
  local leaf=m:FindFirstChild("Front")
  local handle=leaf and leaf:FindFirstChild("Handle",true)
  local use=handle and handle:FindFirstChild("Use")
  local lot=site and town.Lots:FindFirstChild(site)
  local floor=lot and lot:FindFirstChild("Floor")
  if not check(use and use:IsA("ProximityPrompt"),name..": no handle prompt") or not check(floor,name..": no building floor for "..tostring(site)) then continue end
  local home=leaf:GetPivot()
  local out=(home.ZVector*flat).Unit
  local side=out:Cross(V(0,1,0))
  local top=floor.Position.Y+floor.Size.Y/2
  local function inside(pos,margin)
   local q=floor.CFrame:PointToObjectSpace(pos)
   return math.abs(q.X)<floor.Size.X/2-margin and math.abs(q.Z)<floor.Size.Z/2-margin
  end
  local fine=check(inside(handle.Position,0) and handle.Position.Y>top and handle.Position.Y<top+8,name..": handle is outside the ground floor of "..site)
  -- Decoration has no collision or queries, so look for it by hand: visible blocks over the handle or right before it.
  local cover
  for _,o in visible do
   if (o.Position-handle.Position).Magnitude>o.Size.Magnitude/2+2 then continue end
   for d=.3,1.8,.3 do
    local q=o.CFrame:PointToObjectSpace(handle.Position+out*d)
    if math.abs(q.X)<o.Size.X/2 and math.abs(q.Y)<o.Size.Y/2 and math.abs(q.Z)<o.Size.Z/2 then cover=string.format("%s (%.1f studs out)",o:GetFullName():gsub("^.-Briar Glen%.",""),d) break end
   end
   if cover then break end
  end
  fine=check(not cover,name..": handle covered by "..tostring(cover)) and fine
  -- Places to stand, best first: straight in front, then a little to either side.
  local stands,first={},nil
  for _,s in {0,1.2,-1.2,2.4,-2.4} do
   for _,d in {3.5,3,4.25,2.5,5} do
    local at=handle.Position+out*d+side*s
    local hit=workspace:Raycast(V(at.X,top+3.2,at.Z),V(0,-5,0),rays)
    local root=hit and hit.Position+V(0,3,0)
    local why
    if not hit or math.abs(hit.Position.Y-top)>.7 then why="no level floor ("..(hit and hit.Instance.Name or "nothing")..")"
    elseif not inside(root,1) then why="outside the building"
    elseif (root-handle.Position).Magnitude>use.MaxActivationDistance then why="too far away"
    else
     why=stuck(root)
     if not why then
      -- The same rule Supplies.server applies before it hands anything over.
      local wall=workspace:Raycast(root,handle.Position-root,rays)
      if wall and not wall.Instance:IsDescendantOf(m) and (wall.Position-handle.Position).Magnitude>=1.5 then why="behind "..wall.Instance.Name end
     end
    end
    if why then first=first or why else table.insert(stands,root) end
   end
  end
  if check(#stands>0,name..": nowhere to stand, "..tostring(first)) then
   if first and #stands<6 then table.insert(notes,name.." tight ("..#stands.."/25 places, "..first..")") end
   local way
   for i=1,math.min(5,#stands) do
    if route(spawnFloor+V(0,.5,0),stands[i]+low) then way=stands[i] break end
   end
   if check(way,name..": no path from the spawn") then
    spots[m]=way
    if fine then good+=1 end
   end
  else fine=false end
  -- Cosmetic: what the open drawer or door would go through.
  local panel
  for _,o in leaf:GetDescendants() do
   if o:IsA("BasePart") and (not panel or o.Size.Magnitude>panel.Size.Magnitude) then panel=o end
  end
  local open=home*(m:GetAttribute("Kind")=="Drawer" and C(0,0,1.15) or CFrame.Angles(0,-math.rad(95),0))*home:Inverse()*panel.CFrame
  local size=panel.Size
  for _,o in workspace:GetPartBoundsInBox(open,V(math.max(.05,size.X-.4),math.max(.05,size.Y-.4),math.max(.05,size.Z-.4)),solid) do
   if not o:IsDescendantOf(m) then table.insert(notes,name.." opens into "..o.Name) break end
  end
 end
 for mod,was in opened do mod.PassThrough=was end
 local bare={}
 for _,lot in town.Lots:GetChildren() do if lot:FindFirstChild("Floor") and not filled[lot.Name] then table.insert(bare,lot.Name) end end
 if #bare>0 then table.insert(notes,"nothing to search in "..table.concat(bare,", ")) end
 table.insert(checks,good.."/"..#boxes.." Searchables clear and reachable")
 check(night:GetAttribute("Phase")=="Lobby","the round started without the host")

 -- 4. Host presses start, Crash plays on the client.
 local intro
 night:GetAttributeChangedSignal("Phase"):Connect(function()
  if night:GetAttribute("Phase")=="Intro" then intro={opening=night:GetAttribute("Opening"),at=now()} end
 end)
 H.startRound(1)
 assert(waitFor(H.active,45),"the night did not start")
 local begun=now()
 assert(intro,"no Intro phase")
 check(intro.opening=="Crash" and night:GetAttribute("Opening")=="Crash","opening is "..tostring(intro.opening))
 check(math.abs(begun-intro.at-Config.Intro)<1,"opening lasted "..(begun-intro.at))
 waitFor(H.Opening.phase,2)
 check(ai.token:GetAttribute("Mode")=="Quiet" and H.Opening.phase()=="Wait","the first encounter isn't waiting: "..tostring(H.Opening.phase()))
 local e=crew[p]
 local r=assert(playRoot(p),"no character in the night")
 if check(waitFor(function(s) return s.back end,8),"camera not back: "..tostring(state.camera)) then
  table.insert(checks,string.format("Crash %.1f s, camera back after %.1f s",begun-intro.at,now()-begun))
 end
 check(state.film,"the opening never took the camera")
 check(state.controls~=false,"controls still off after the opening")
 check(math.abs(game.StarterPlayer.CharacterWalkSpeed-Config.Move.Walk)<.01,"StarterPlayer.CharacterWalkSpeed is "..game.StarterPlayer.CharacterWalkSpeed)
 check(math.abs(e.hum.WalkSpeed-Config.Move.Walk)<.05,"walk speed "..e.hum.WalkSpeed)

 -- 5. The starting item.
 if check(waitFor(function() return (p:GetAttribute("StartItem") or "")~="" end,5),"no starting item") then
  local item=p:GetAttribute("StartItem")
  check(p:GetAttribute("Supply"..item)==1,"starting "..item.." isn't in the pocket")
  if check(waitFor(function(s) return s.started==item and s.card end,8),"no card for the starting "..item.." (client: "..tostring(state.started)..")") then table.insert(checks,"starts with "..item) end
 end
 check(state.boxes==#boxes,"the client has "..tostring(state.boxes).." of "..#boxes.." Searchables")

 -- 6. Walk from the spawn to the feeder with the real humanoid, then the client presses its button.
 -- Aims the client's view at the prompt and holds it. Returns whether the server got the press, and what the client saw.
 local function press(prompt)
  local got=false
  local link=prompt.Triggered:Connect(function(who) if who==p then got=true end end)
  order:FireClient(p,"press",prompt)
  waitFor(function() return got end,9)
  link:Disconnect()
  task.wait(.4)
  return got,"prompt shown: "..tostring(state.shown==prompt)
 end
 if post then
  r=playRoot(p)
  local from,began=r.Position,os.clock()
  local path=route(from+low,post+low)
  if check(path,"feeder: no path from where the player spawned") then
   r:SetNetworkOwner(nil)
   for _,step in path:GetWaypoints() do
    e.hum:MoveTo(step.Position)
    if not waitFor(function() return ((r.Position-step.Position)*flat).Magnitude<1.3 end,4) then break end
   end
   local left=((r.Position-post)*flat).Magnitude
   if check(left<2.5,string.format("feeder: the walk got stuck %.1f studs short at %s",left,tostring(r.Position))) then
    table.insert(checks,string.format("walked %.0f studs to the feeder in %.1f s",((post-from)*flat).Magnitude,os.clock()-began))
   else r.CFrame=C(post) end
  else r.CFrame=C(post) end
  task.wait(.3)
  check(night:GetAttribute("FirstFuse")==fuse.Name and fuse:GetAttribute("Mode")=="Ready" and fuse.Use.Enabled,"feeder isn't live: "..tostring(fuse:GetAttribute("Mode")))
  local got,seen=press(fuse.Use)
  if not check(got,"feeder: the client's press didn't arrive ("..seen..")") then H.trigger(fuse.Use,p) task.wait(.2) end
  if check(fuse:GetAttribute("Mode")=="Done" and e.stats.boxes==1,"feeder not repaired: "..tostring(fuse:GetAttribute("Mode"))) and got then table.insert(checks,"feeder repaired by the client's press") end
 end

 -- 7. The same press on the closest container in an unlocked building.
 local locked={}
 for _,m in town.Doors:GetChildren() do if m:FindFirstChild("Panel") and m.Panel:GetAttribute("Lock") then locked[m.Name]=true end end
 local box,bd
 for m,at in spots do
  local d=(at-spawnMark.Position).Magnitude
  if not locked[m:GetAttribute("Site")] and (not bd or d<bd) then box,bd=m,d end
 end
 if check(box,"no container to try") then
  local use=box.Front:FindFirstChild("Handle",true).Use
  r=playRoot(p)
  r.CFrame=C(spots[box])
  r.AssemblyLinearVelocity=Vector3.zero
  task.wait(.6)
  check(use.Enabled,box.Name..": prompt off at night")
  local got,seen=press(use)
  if check(got and box:GetAttribute("Open")==true,box.Name..": the client's press "..(got and "was refused" or "didn't arrive").." ("..seen..")") then table.insert(checks,"searched "..box.Name) end
 end

 -- 8. The guide paper stayed away on its own, but still opens when asked for (or the check above it means nothing).
 waitFor(function() return now()-begun>7 end,8)
 local alone=state.paperAlone==false
 check(alone,"the guide paper opened by itself")
 order:FireClient(p,"paper",true)
 if check(waitFor(function(s) return s.paper end,4),"the guide paper doesn't open on request") and alone then table.insert(checks,"paper only on request") end
 order:FireClient(p,"paper",false)
 check(waitFor(function(s) return not s.paper end,4),"the guide paper doesn't close")
 check(waitFor(function(s) return s.back end,2),"camera lost later: "..tostring(state.camera))
 check(night:GetAttribute("Phase")=="Night" and e.status=="Playing","player is "..tostring(e.status).." in "..tostring(night:GetAttribute("Phase")))
 table.insert(checks,string.format("%.0f s into the night",now()-begun))
end)
finish(not ok and err or nil)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="PlayProbe"
client.Source=[=[
local me=game.Players.LocalPlayer
local Storage=game:GetService("ReplicatedStorage")
local Log=game:GetService("LogService")
local faults={}
local function fault(text)
 if text:find("CoreGui",1,true) or text:find("CorePackages",1,true) or text:find("[Roblox]",1,true) then return end
 if #faults<8 and not table.find(faults,text) then table.insert(faults,text) end
end
local function ours(line)
 return line:find("Last Bus",1,true) or line:find("Departure interrupted",1,true) or line:find("Opening interrupted",1,true)
end
for _,m in Log:GetLogHistory() do
 if m.messageType==Enum.MessageType.MessageError and m.message:find(":%d+: ") then fault(m.message) end
 if m.messageType==Enum.MessageType.MessageWarning and ours(m.message) then fault(m.message) end
end
game:GetService("ScriptContext").Error:Connect(function(text) fault(text) end)
Log.MessageOut:Connect(function(line,kind)
 if kind==Enum.MessageType.MessageWarning and ours(line) then fault(line) end
end)
local showing,shown={},nil
local prompts=game:GetService("ProximityPromptService")
prompts.PromptShown:Connect(function(prompt) showing[prompt]=true end)
prompts.PromptHidden:Connect(function(prompt) showing[prompt]=nil end)
local asked,paperAlone=false,false
Storage:WaitForChild("PlayOrder").OnClientEvent:Connect(function(what,value)
 if what=="paper" then
  asked=true
  me.PlayerGui.LastBus.Paper:Fire(value)
 elseif what=="press" and value then
  local function aim()
   local cam=workspace.CurrentCamera
   cam.CFrame=CFrame.lookAt(cam.CFrame.Position,value.Parent.Position)
   task.wait()
  end
  local t=os.clock()
  repeat aim() until showing[value] or os.clock()-t>5
  if showing[value] then shown=value end
  value:InputHoldBegin()
  t=os.clock()
  repeat aim() until os.clock()-t>value.HoldDuration+.35
  value:InputHoldEnd()
 end
end)
local night=Storage:WaitForChild("Night")
local film,card,started=false,false,nil
-- The control module is Roblox's: if it stops saying whether it is on, the check is skipped.
local function controls()
 local ok,on=pcall(function() return require(me.PlayerScripts.PlayerModule):GetControls().controlsEnabled end)
 return if ok then on else nil
end
local function report()
 local s={faults=faults,shown=shown}
 local phase=night:GetAttribute("Phase")
 local cam=workspace.CurrentCamera
 local hum=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 local head=me.Character and me.Character:FindFirstChild("Head")
 if phase=="Intro" and cam.CameraType==Enum.CameraType.Scriptable then film=true end
 local away=head and (cam.CFrame.Position-head.Position).Magnitude or 999
 s.film=film
 s.camera=string.format("%s on %s, %.1f studs from the head",cam.CameraType.Name,tostring(cam.CameraSubject),away)
 s.back=phase=="Night" and hum~=nil and cam.CameraType==Enum.CameraType.Custom and cam.CameraSubject==hum and away<5
 if s.back then s.controls=controls() end
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local fx=me.PlayerGui:FindFirstChild("LastBusFX")
 local sheet=fx and fx:FindFirstChild("HowToWin")
 s.paper=gui~=nil and gui:GetAttribute("PaperOpen")==true or sheet~=nil and sheet.Visible
 if s.paper and not asked then paperAlone=true end
 s.paperAlone=paperAlone
 local supplies=me.PlayerGui:FindFirstChild("LastBusSupplies")
 if supplies then
  started=started or (supplies:GetAttribute("LastSupply") or ""):match("^Start:(.+)$")
  local tray=supplies:FindFirstChild("Tray")
  local box=tray and tray:FindFirstChild("Card")
  if started and supplies.Enabled and box and box.Visible then card=true end
 end
 s.started,s.card=started,card
 local town=workspace:FindFirstChild("Briar Glen")
 local folder=town and town:FindFirstChild("Searchables")
 s.boxes=folder and #folder:GetChildren() or 0
 Storage.PlayState:FireServer(s)
end
while task.wait(.15) do
 local ok,err=pcall(report)
 if not ok then fault("PlayProbe: "..tostring(err)) end
end
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("G_PLAY",test:ExecuteMultiplayerTestAsync(1,"g_play"))
