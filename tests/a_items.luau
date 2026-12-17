-- Keys and locks, flashlight battery drain and pickups, pings (relay + rate limit), walkies, torch colors and
-- progress saving degrading gracefully when the DataStore fails. Two players, Studio test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",6) cfg:SetAttribute("Results",3) cfg:SetAttribute("Battery_DrainPerSecond",40) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local Config=require(game.ReplicatedStorage.Config)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(160,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
-- Hold the lobby open until both clients have joined.
task.spawn(function()
 while not H.active() do
  if H.night:GetAttribute("Phase")=="Lobby" and #game:GetService("Players"):GetPlayers()<2 then H.night:SetAttribute("Ends",H.now()+3) end
  task.wait(.2)
 end
end)
local ok,err=pcall(function()
 local crew,town,night,now,playRoot=H.crew,H.town,H.night,H.now,H.playRoot
 repeat task.wait(.2) until H.active() and #Players:GetPlayers()>=2
 local a,b=unpack(Players:GetPlayers())
 assert(playRoot(a) and playRoot(b),"two players did not spawn")
 H.ai:rest(now(),999)
 for _,p in {a,b} do crew[p].safe=now()+999 end
 local function move(p,pos)
  local root=playRoot(p)
  root.Anchored=true
  root.CFrame=CFrame.new(pos)
 end
 local function near(part) move(a,part.Position+Vector3.new(0,1.5,0)+(part.Position-part.Position)) end
 local function count(kind)
  local n=0
  for _,e in H.log do if e[1]==kind then n+=1 end end
  return n
 end
 -- Keys & locks
 local door
 for _,d in H.doors do if d.lockId=="Cinema" then door=d break end end
 assert(door,"no Cinema door")
 local front=door.panel.Position-door.panel.CFrame.LookVector*4
 move(a,front)
 assert(door.panel:GetAttribute("Locked")==true and door.panel.Use.ActionText=="Locked" and door.panel.Use.ObjectText=="Needs Cinema key","lock label "..door.panel.Use.ActionText.." / "..door.panel.Use.ObjectText)
 H.trigger(door.panel.Use,a)
 task.wait(.8)
 assert(not door.open,"locked door opened without key")
 local key
 for _,k in town.Keys:GetChildren() do if k:GetAttribute("KeyId")=="Cinema" then key=k end end
 move(a,key.Position+Vector3.new(2,1,0))
 H.trigger(key.Use,a)
 assert(a:GetAttribute("Keys")=="Cinema" and key:GetAttribute("Taken") and not key.Use.Enabled,"key pickup")
 move(a,front)
 H.trigger(door.panel.Use,a)
 task.wait(.8)
 assert(door.open,"key did not open door")
 for _,d in H.doors do
  if d.lockId=="Cinema" then assert(d.panel:GetAttribute("Locked")==false and d.panel.Use.ActionText~="Locked","other Cinema door still locked") end
 end
 table.insert(checks,"keys & locks")
 -- Battery drain and pickups
 assert(a:GetAttribute("LightOn")==true,"light on at spawn")
 local t=now()+6
 repeat task.wait(.2) until a:GetAttribute("Battery")<=0 or now()>t
 assert(a:GetAttribute("Battery")<=0 and a:GetAttribute("LightOn")==false,"battery drain "..tostring(a:GetAttribute("Battery")))
 H.remote(a,"Light",true)
 assert(a:GetAttribute("LightOn")==false,"light on with empty battery")
 local cell=town.Batteries:GetChildren()[1]
 move(a,cell.Position+Vector3.new(2,1,0))
 H.trigger(cell.Use,a)
 assert(a:GetAttribute("Battery")==Config.Battery.Pickup and cell:GetAttribute("Taken") and cell.Transparency==1,"battery pickup "..tostring(a:GetAttribute("Battery")))
 H.trigger(cell.Use,b)
 assert(b:GetAttribute("Battery")<=Config.Battery.Max,"double take")
 H.remote(a,"Light",true)
 assert(a:GetAttribute("LightOn")==true,"light back on")
 H.remote(a,"Light",false)
 assert(a:GetAttribute("LightOn")==false,"light off")
 table.insert(checks,"battery drain + pickup")
 -- Pings: relayed to everyone, one per 4 s, only nearby pingable parts
 local cab=town.Cabinets:GetChildren()[1]
 move(a,cab.Position-cab.CFrame.LookVector*6)
 local before=count("Ping")
 H.remote(a,"Ping",cab)
 assert(count("Ping")==before+1,"ping not relayed")
 local last=H.log[#H.log]
 assert(last[2]==cab and last[3]==a,"ping payload")
 H.remote(a,"Ping",cab)
 assert(count("Ping")==before+1,"ping not rate limited")
 move(b,cab.Position+Vector3.new(80,0,80))
 H.remote(b,"Ping",cab)
 assert(count("Ping")==before+1,"far ping accepted")
 H.remote(b,"Ping",town.Streets:FindFirstChildWhichIsA("BasePart"))
 assert(count("Ping")==before+1,"non-pingable accepted")
 task.wait(4.1)
 H.remote(a,"Ping",cab)
 assert(count("Ping")==before+2,"ping after cooldown")
 table.insert(checks,"ping relay + rate limit")
 -- Walkie
 local walkie=town.Walkies:GetChildren()[1]
 move(a,walkie.Position+Vector3.new(2,1,0))
 H.trigger(walkie.Use,a)
 assert(a:GetAttribute("Walkie")==true and walkie:GetAttribute("Taken"),"walkie")
 table.insert(checks,"walkie")
 -- Torch colors gated by saved escapes
 local default=Config.TorchColors[1].hex
 H.remote(a,"Torch","Lantern")
 assert(a:GetAttribute("Torch")==default,"locked torch accepted")
 H.remote(a,"Torch","Nope")
 assert(a:GetAttribute("Torch")==default,"bad torch accepted")
 -- Progress with a failing DataStore: defaults, no errors, play continues.
 local P=H.Progress
 assert(a:GetAttribute("TotalEscapes")==0 and a:GetAttribute("TotalRescues")==0,"progress attrs")
 local real=P.store
 P.store={GetAsync=function() error("simulated outage") end,UpdateAsync=function() error("simulated outage") end}
 local failures=P.failures
 local d=P.load(b)
 assert(d.TotalEscapes==0 and b:GetAttribute("Torch")==default,"defaults on failure")
 P.add(a,"TotalEscapes")
 task.wait(.3)
 assert(a:GetAttribute("TotalEscapes")==1 and a.leaderstats.Escapes.Value==1,"escape counted")
 assert(P.failures>=failures+2,"failures counted "..P.failures)
 H.remote(a,"Torch","Moon")
 assert(a:GetAttribute("Torch")==Config.TorchColors[2].hex,"unlocked torch")
 P.store=real
 table.insert(checks,"torch + progress survives DataStore failure ("..(real and "store present" or "no store")..")")
 -- Keys of a lost player return to the town
 local key2
 for _,k in town.Keys:GetChildren() do if k:GetAttribute("KeyId")=="Florist" then key2=k end end
 move(b,key2.Position+Vector3.new(2,1,0))
 H.trigger(key2.Use,b)
 assert(b:GetAttribute("Keys")=="Florist","florist key")
 H.status(b,"Out")
 assert(not key2:GetAttribute("Taken") and key2.Use.Enabled and b:GetAttribute("Keys")=="","key returned")
 table.insert(checks,"lost player's key returns")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("A_ITEMS",test:ExecuteMultiplayerTestAsync(2,"a_items"))
