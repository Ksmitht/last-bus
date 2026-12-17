-- The leash: for the first Config.Unleash seconds he never hunts on his own (only stalks, scares and comes to noise);
-- a player who stays loud as he closes in is still chased. Then the leash comes off: Night.Unleashed, a groan for
-- everyone (Signal "Unleashed") and the red warning card, after which he hunts freely again.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("LeashInTests",true) cfg:SetAttribute("Unleash",50)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local reports={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,v) table.insert(reports,v) end)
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
 local crew,ai,now,playRoot,night=H.crew,H.ai,H.now,H.playRoot,H.night
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 local r=playRoot(p)
 -- Stand on a central street point.
 local nav=H.nav()
 assert(#nav>10,"no Nav")
 local mid=Vector3.zero
 for _,q in nav do mid+=q.Position/#nav end
 table.sort(nav,function(a,b) return (a.Position-mid).Magnitude<(b.Position-mid).Magnitude end)
 local spot=H.ground(nav[1].Position) or nav[1].Position
 r.Anchored=true
 r.CFrame=CFrame.new(spot+Vector3.new(0,3,0))
 crew[p].safe=0
 assert(night:GetAttribute("Unleashed")==false,"should start leashed")
 local left=(night:GetAttribute("UnleashAt") or 0)-now()
 assert(left>20 and left<=50.5,"unleash time "..left)
 table.insert(checks,string.format("leashed, unleash in %.0f s",left))
 -- 1. Leashed and quiet: even with every reason to hunt (late night, many sightings) he never does.
 ai:rest(now(),0)
 ai.startTime=now()-300
 ai.sightings=6
 ai.lastWindow=now()
 local hunted,modes=false,{}
 local t=now()+7
 repeat
  H.noise(p,0)
  modes[ai.state]=true
  if ai.state=="Hunt" then hunted=true end
  task.wait(.1)
 until now()>t
 assert(not hunted,"hunted while leashed and quiet")
 local seen={} for m in modes do table.insert(seen,m) end table.sort(seen)
 table.insert(checks,"quiet: no hunt ("..table.concat(seen,"/")..")")
 -- 2. Leashed but loud: the noise draws him in, and if they are still loud when he is close and sees them, he chases.
 ai:rest(now(),60)
 ai.noiseAt=0
 local drew,chased=false,false
 t=now()+22
 repeat
  H.noise(p,.95)
  if ai.state=="Watch" and ai.investigating then drew=true end
  if ai.state=="Hunt" then chased=true end
  task.wait(.1)
 until chased or now()>t
 assert(drew,"noise did not draw him")
 assert(chased,"loud player close by was not chased")
 local d=(ai.token.Position-r.Position).Magnitude
 table.insert(checks,string.format("loud: drawn in, chase from %.0f studs",d))
 H.noise(p,0)
 ai:rest(now(),999)
 -- 3. The leash comes off on time: attribute, groan + warning card on the client.
 table.clear(reports)
 t=(night:GetAttribute("UnleashAt") or now())+3
 repeat task.wait(.1) until night:GetAttribute("Unleashed")==true or now()>t
 assert(night:GetAttribute("Unleashed")==true and night:GetAttribute("UnleashedAt"),"not unleashed on time")
 t=now()+6
 repeat task.wait(.1) until #reports>0 or now()>t
 assert(#reports>0,"client never showed the warning")
 assert(reports[1]:match("^card HE IS UNLEASHED"),"warning: "..reports[1])
 table.insert(checks,"unleashed on time | "..reports[1])
 -- 4. Unleashed: he hunts on his own again.
 ai:rest(now(),0)
 ai.startTime=now()-300
 ai.sightings=6
 ai.lastWindow=now()
 hunted=false
 t=now()+10
 repeat
  H.noise(p,0)
  if ai.state=="Hunt" then hunted=true end
  task.wait(.1)
 until hunted or now()>t
 assert(hunted,"no hunt after unleash")
 ai:rest(now(),999)
 table.insert(checks,"hunts freely after")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local fx=game.Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("LastBusFX")
local card=fx:WaitForChild("Unleashed",30)
local gui=game.Players.LocalPlayer.PlayerGui:WaitForChild("LastBus")
card:GetPropertyChangedSignal("Visible"):Connect(function()
 if not card.Visible then return end
 task.wait(1.2)
 local title=card:FindFirstChild("Title")
 remote:FireServer(string.format("card %s alpha %.2f groan %s",title and title.Text or "?",title and title.TextTransparency or -1,
  tostring(gui:GetAttribute("LastUnleashed")~=nil)))
end)
]]
print("A_LEASH",test:ExecuteMultiplayerTestAsync(1,"a_leash"))
