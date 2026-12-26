-- The leash: for the first Config.Unleash seconds he never hunts on his own (only stalks, scares and comes to noise);
-- a player who stays loud as he closes in is still chased. Then the leash comes off: Night.Unleashed, a groan for
-- everyone (Signal "Unleashed") and the red warning card, after which he hunts freely again.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("LeashInTests",true) cfg:SetAttribute("Unleash",75)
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
 H.startRound(1)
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
 assert(left>45 and left<=75.5,"unleash time "..left)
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
 -- 2. Leashed but loud: the noise brings him. He appears and stares (never attacking within Stare.Min s); someone
 -- who stays loud is very likely chased. If he leaves instead, the next noise brings him back.
 ai:rest(now(),60)
 ai.noiseAt=0
 local drew,chased,stares,stareAt,stareFor=false,false,0,nil,0
 local logs={}
 t=now()+28
 repeat
  H.noise(p,.95)
  if ai.state=="Stare" and ai.stareInfo then
   if stareAt~=ai.stareInfo.start then stareAt=ai.stareInfo.start stares+=1 end
   drew=true
  elseif ai.state=="Hunt" then
   chased=true
   stareFor=stareAt and now()-stareAt or 0
  elseif stareAt then
   table.insert(logs,tostring(ai.stareLog))
   stareAt=nil
   ai.noiseAt=0
  end
  task.wait(.1)
 until chased or now()>t
 assert(drew,"noise did not bring him")
 assert(chased,"loud player was never chased: "..table.concat(logs," ; "))
 assert(stareFor>=2.9,"attacked before 3 s of staring: "..stareFor)
 local d=(ai.token.Position-r.Position).Magnitude
 table.insert(checks,string.format("loud: stared %.1fs (%d stare%s), chase from %.0f studs [%s]",stareFor,stares,stares==1 and "" or "s",d,tostring(ai.stareLog)))
 H.noise(p,0)
 ai:rest(now(),999)
 -- 2b. Calm: someone who freezes with the light off when he appears is unlikely to be attacked.
 p:SetAttribute("LightOn",false)
 task.wait(.3)
 ai:rest(now(),60)
 ai.noiseAt=0
 H.noise(p,.95)
 local t2=now()+4
 repeat task.wait(.05) until ai.state=="Stare" or now()>t2
 assert(ai.state=="Stare","calm: he did not come")
 crew[p].noise=0 p:SetAttribute("Noise",0)
 H.noise(p,0)
 t2=now()+8
 repeat task.wait(.1) until ai.state~="Stare" or now()>t2
 local calm=night:GetAttribute("StareChance") or 1
 assert(calm<=.12,"calm attack chance "..calm.." :: "..tostring(ai.stareLog))
 table.insert(checks,string.format("calm: chance %.2f -> %s",calm,tostring(night:GetAttribute("StareDecision"))))
 ai:rest(now(),999)
 H.noise(p,0)
 p:SetAttribute("LightOn",true)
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
 -- 4. Unleashed: he comes for them on his own again (appears and stares, then decides).
 ai:rest(now(),0)
 ai.startTime=now()-300
 ai.sightings=6
 ai.lastWindow=now()
 hunted=false
 t=now()+10
 repeat
  H.noise(p,0)
  if ai.state=="Hunt" or ai.state=="Stare" then hunted=true end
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
