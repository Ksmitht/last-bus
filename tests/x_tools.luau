-- Two clients. Drive registered server prompts and inspect both clients; no simulated Studio key presses.
local runner=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Players=game:GetService("Players")
local report=game.ReplicatedStorage.ToolReport
local test=game:GetService("StudioTestService")
local V,C=Vector3.new,CFrame.new
local seen,notes,done={},{},false
local diagnostics={}
local function finish(text)
 if done then return end
 done=true
 test:EndTest(table.concat(notes," | ").." >> "..text)
end
task.delay(180,function() finish("FAIL timeout") end)
local function waitFor(msg,f,seconds)
 local limit=os.clock()+(seconds or 7)
 repeat if f() then return end task.wait(.06) until os.clock()>limit
 local detail={msg}
 for _,p in Players:GetPlayers() do table.insert(detail,p.Name.." "..(diagnostics[p] or "(no client report)")) end
 error(table.concat(detail," | "),2)
end
report.OnServerEvent:Connect(function(p,what,info)
 if what=="state" then diagnostics[p]=info return end
 seen[p]=seen[p] or {}
 seen[p][what]=true
end)
local ok,err=pcall(function()
 waitFor("hook",function() return H.ready end,50)
 assert(H.waitTerrain(60),"terrain")
 -- Let both observers see their depot character and the two HUDs before the
 -- launch replaces the character. An uninitialized client can't be a kit test.
 waitFor("depot clients not ready",function()
  local riders=Players:GetPlayers()
  if #riders~=2 then return false end
  for _,p in riders do if not (seen[p] and seen[p].ready) then return false end end
  return true
 end,40)
 H.startRound(2)
 waitFor("night",function() return H.active() end,45)
 local k,crew,ai,now=H.survival,H.crew,H.ai,H.now
 assert(k and k.live and k.enabled,"SurvivalTest not enabled")
 local a,b=unpack(Players:GetPlayers())
 local ra,rb=H.playRoot(a),H.playRoot(b)
 local start=ra.CFrame
 ai:rest(now(),1e6)
 for _,p in {a,b} do
  crew[p].safe=now()+1e6
  for _,id in {"Bottle","Trap","Camera"} do assert(p:GetAttribute("Tool"..id)==1,"starter "..id) end
 end
 waitFor("kit never visible",function() return seen[a] and seen[a].ui and seen[b] and seen[b].ui end,12)
 local function put(p,cf)
  local r=crew[p].root
  r.Anchored=true
  r.CFrame=cf
  r.AssemblyLinearVelocity=V()
 end
 table.insert(notes,"starter gear and HUD")
 local e=crew[a]
 local monitor,supply,doorModel,vent
 local devices=0
 -- Verify range and the same collision ray as the live interaction, including every underground station.
 local function stepTo(part,owner)
  for _,distance in {3,4.5,2,5.5} do
   for i=0,15 do
    local v=Vector3.new(math.sin(i*math.pi/8),0,math.cos(i*math.pi/8))
    local floor=H.ground(part.Position+v*distance,.3,10)
    local pos=floor and floor+V(0,3,0)
    if pos and (pos-part.Position).Magnitude<part.Use.MaxActivationDistance and k.clear(pos,part.Position,owner or part) then
     put(a,CFrame.lookAt(pos,part.Position))
     e.touchNext=0
     return
    end
   end
  end
  error("no approach to "..part:GetFullName().." at "..tostring(part.Position))
 end
 for part,use in k.devices do
  assert(use.Enabled,"device off")
  devices+=1
  if part.Name=="Vent" then vent=part
  elseif part.Name=="Monitor" and part.Position.Y> -100 then monitor=part
  elseif part.Name=="Supplies" then supply=part end
  stepTo(part,if k.bars[part.Parent] then part.Parent else nil)
 end
 for _,pair in k.gates do
  assert(#pair==2,"unpaired vent")
  for _,entry in pair do
   local cf=entry:GetAttribute("Landing")
   assert(cf and H.ground(cf.Position,0,5),"unsupported vent landing")
  end
 end
 for m,bar in k.bars do
  assert(m.Door.Value==bar.door.panel,"wrong door")
  if not bar.door.panel:GetAttribute("Locked") then doorModel=m end
 end
 assert(doorModel and vent and supply and monitor and #k.feeds>1,"missing kit stations")
 table.insert(notes,devices.." devices")
 local d=k.bars[doorModel].door
 waitFor("door reset",function() return now()>=d.lock end)
 stepTo(doorModel.PrimaryPart,doorModel)
 assert(H.trigger(doorModel.PrimaryPart.Use,a) and not d.panel.Use.Enabled and d.barricade,"barricade")
 H.setDoor(d,true)
 assert(not d.open and not H.Breach.can(d),"forced through a barricade")
 k:push(d)
 k.bars[doorModel].since-=3.4
 k:push(d)
 assert(not d.barricade and d.panel.Use.Enabled and not doorModel.PrimaryPart.Use.Enabled,"break")
 table.insert(notes,"barricade")
 stepTo(monitor)
 assert(H.trigger(monitor.Use,a),"monitor refused")
 waitFor("no live camera",function() return seen[a].feed end)
 report:FireClient(a,"exit")
 waitFor("no return to first person",function() return not e.monitor and seen[a].returned end)
 table.insert(notes,"CCTV")
 stepTo(vent)
 local link=k.gates[vent:GetAttribute("Pair")]
 local out=link[1]==vent and link[2] or link[1]
 assert(H.trigger(vent.Use,a) and e.vent and not H.sense(a),"vent entry")
 local safe=e.safe
 e.safe=0
 assert(not k:use(a,"Bottle",ra.CFrame.LookVector) and not H.catch(a),"vent immunity and free hands")
 e.safe=safe
 waitFor("vent still anchored",function() return not ra.Anchored and not e.vent end)
 assert((ra.Position-out:GetAttribute("Landing").Position).Magnitude<3,"vent exit")
 waitFor("duct effect not seen",function() return seen[a].vent end)
 table.insert(notes,"vent")
 local spot=H.town.Hides:GetChildren()[1]
 put(a,spot.CFrame)
 H.hide(a,spot)
 assert(k:breath(a) and a:GetAttribute("HoldingBreath"),"breath")
 local hp=e.energy
 waitFor("no cost",function() return e.energy<hp end)
 H.unhide(a)
 assert(not a:GetAttribute("HoldingBreath") and a:GetAttribute("BreathReady")>now(),"breath reset")
 table.insert(notes,"hiding")
 put(a,start)
 put(b,start*C(2,0,0))
 crew[b].safe=0
 H.catch(b)
 assert(crew[b].lift and k:carry(a,b),"failed lift")
 waitFor("did not lift",function() return rb.Position.Y>ra.Position.Y+.7 and crew[a].hum.WalkSpeed<=10 end)
 assert(not crew[b].rescue.Enabled and not k:use(a,"Bottle",ra.CFrame.LookVector),"hands still available")
 report:FireClient(b,"drop")
 waitFor("stuck carrying",function() return not e.carry and not rb.Anchored and crew[b].rescue.Enabled end)
 H.stand(b)
 assert(not b:GetAttribute("CarriedBy") and not crew[b].lift,"carry reset")
 table.insert(notes,"carry, passenger drop")
 put(a,start)
 assert(not k:use(a,"Bottle",V(0,0,9)) and not k:use(a,"Bottle",-ra.CFrame.LookVector),"bad aim")
 assert(k:use(a,"Bottle",ra.CFrame.LookVector),"bottle")
 assert(not k:use(a,"Bottle",ra.CFrame.LookVector),"free duplicate")
 waitFor("no lure",function() return H.night:GetAttribute("BottleAt")~=nil and seen[b].glass end)
 stepTo(supply)
 assert(H.trigger(supply.Use,a) and a:GetAttribute("ToolBottle")==2,"resupply")
 table.insert(notes,"bottle and restock")
 local armed=false
 e.useAt=0
 for i=1,12 do
  put(a,start*CFrame.Angles(0,i*math.pi/6,0))
  if k:use(a,"Trap") then armed=true break end
 end
 assert(armed,"no tripwire at spawn")
 local wire=k.traps[a]
 ai:mode("Hunt")
 ai.token.CFrame=wire.cf*C(0,3,0)
 k:step(now())
 assert(not k.traps[a] and not wire.model.Parent,"wire not tripped")
 e.useAt=0
 assert(k:use(a,"Camera",ra.CFrame.LookVector) and (ai.token:GetAttribute("BlindedUntil") or 0)>now(),"flash stun")
 ai:rest(now(),1e6)
 waitFor("client missed alarm or photo",function() return seen[b].trip and seen[b].photo end)
 table.insert(notes,"wire warning and photo")
 k:stop()
 assert(a:GetAttribute("ToolTrap")==nil and not monitor.Use.Enabled,"kit did not reset")
end)
finish(ok and "OK" or "FAIL "..tostring(err))
]=]
local reporter=[=[
local me=game.Players.LocalPlayer
local report=game.ReplicatedStorage:WaitForChild("ToolReport")
local gui=me:WaitForChild("PlayerGui")
local lastError
local function record(message,kind)
 if kind==Enum.MessageType.MessageError and (message:find("Survival") or message:find("Nightfall") or message:find("ToolsObserver")) then
  lastError=message:sub(1,250)
 end
end
local log=game:GetService("LogService")
log.MessageOut:Connect(record)
for _,entry in log:GetLogHistory() do record(entry.message,entry.messageType) end
task.spawn(function()
 while true do
  local s={}
  for _,name in {"LastBus","LastBusSurvival","LastBusPassage"} do
   if not gui:FindFirstChild(name) then table.insert(s,"missing "..name) end
  end
  for _,key in {"InDepot","Status","Role","ToolBottle","FieldUse","FieldRoom","FuseOpen","Venting","SecurityFeed"} do
   local value=me:GetAttribute(key)
   if value~=nil and value~="" then table.insert(s,key.."="..tostring(value)) end
  end
  local hud,ui=gui:FindFirstChild("LastBus"),gui:FindFirstChild("LastBusSurvival")
  local screen=hud and hud:FindFirstChild("Root")
  local map=screen and screen:FindFirstChild("Map")
  local kit=ui and ui:FindFirstChild("Kit")
  local swap=kit and kit:FindFirstChild("Swap")
  local night=game.ReplicatedStorage:FindFirstChild("Night")
  table.insert(s,("phase=%s paper=%s root=%s map=%s kit=%s swap=%s"):format(tostring(night and night:GetAttribute("Phase")),tostring(hud and hud:GetAttribute("PaperOpen")),tostring(screen),tostring(map and map.Visible),tostring(kit and kit.Visible),tostring(swap and swap.Text)))
  if lastError then table.insert(s,lastError) end
  report:FireServer("state",table.concat(s," "))
  task.wait(.5)
 end
end)
local tools=game.ReplicatedStorage:WaitForChild("Night"):WaitForChild("Survival")
local seen={}
local function saw(what)
 if not seen[what] then seen[what]=true report:FireServer(what) end
end
tools.OnClientEvent:Connect(function(kind)
 if kind=="Trip" then saw("trip") elseif kind=="Shatter" then saw("glass") elseif kind=="Photo" then saw("photo") end
end)
report.OnClientEvent:Connect(function(kind) tools:FireServer(kind=="exit" and "Exit" or "Drop") end)
local ui=gui:WaitForChild("LastBusSurvival")
local dark=gui:WaitForChild("LastBusPassage"):WaitForChild("Duct")
gui:WaitForChild("LastBus"):WaitForChild("Root")
game:GetService("RunService").Heartbeat:Connect(function()
 if me.Character and me:GetAttribute("InDepot") then saw("ready") end
 local scriptable=workspace.CurrentCamera.CameraType==Enum.CameraType.Scriptable
 if ui.Kit.Visible then saw("ui") end
 if ui.CCTV.Visible and scriptable then saw("feed") end
 if seen.feed and not ui.CCTV.Visible and not scriptable then saw("returned") end
 if dark.Visible and scriptable then saw("vent") end
end)
]=]
if not game then
 local luau=require("@lune/luau")
 assert(luau.compile(runner) and luau.compile(reporter))
 print("X_TOOLS server and client scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("SurvivalTest",true)
local cfg=game.ReplicatedStorage.Config
for key,value in {Intro=0,Modifier="None",Difficulty="Normal",TownEvents=false,Glimpses=0} do cfg:SetAttribute(key,value) end
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="ToolReport"
local s=Instance.new("Script")
s.Name="ToolsRunner"
s.Source=runner
s.Parent=game.ServerScriptService
local c=Instance.new("LocalScript")
c.Name="ToolsObserver"
c.Source=reporter
c.Parent=game.StarterPlayer.StarterPlayerScripts
print("X_TOOLS",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2,"x_tools"))
