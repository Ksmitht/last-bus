-- Pass 2, two players: Nightmare vote, the Intro phase (server timing independent of clients, HUD hidden), saved
-- settings + captions, half-rate battery before power, Faulty Grid trip and re-switch, hide memory (he checks the
-- busiest hiding place, the occupant is warned), shop grant + skin selection, emote animations load, the ghost camera
-- and voice routing for an out player, the climax (countdown, AI hunts, bus leaves at ClimaxEnd) and analytics.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",3) cfg:SetAttribute("Modifier","FaultyGrid") cfg:SetAttribute("Climax",14)
cfg:SetAttribute("Lobby",4) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("Battery_DrainPerSecond",2)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local states,seen={},{}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,kind,v)
 if kind=="state" then
  states[p]=v
  for k,x in v do if x==true or (type(x)=="string" and x~="") then seen[p.Name.."."..k..(type(x)=="string" and "="..x or "")]=true end end
 end
end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(230,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local night=H.night
task.spawn(function()
 while night:GetAttribute("Phase")~="Intro" and not H.active() do
  if night:GetAttribute("Phase")=="Lobby" then
   if #Players:GetPlayers()<2 then night:SetAttribute("Ends",H.now()+3) end
   for _,p in Players:GetPlayers() do H.remote(p,"Difficulty","Nightmare") end
  end
  task.wait(.2)
 end
end)
local ok,err=pcall(function()
 local crew,town,ai,now,playRoot=H.crew,H.town,H.ai,H.now,H.playRoot
 local V=Vector3.new
 local function move(p,pos,look)
  local root=playRoot(p) or crew[p].root
  root.Anchored=true
  root.CFrame=look and CFrame.lookAt(pos,look) or CFrame.new(pos)
 end
 local function near(x,y,d) return math.abs(x-y)<=d end
 local function logged(name,who)
  for _,e in H.Analytics.log do if e[3]==name and (not who or e[2]==who) then return true end end
  return false
 end
 -- 1. Lobby vote -> Nightmare; the Intro phase holds the night (and the AI) until IntroEnd.
 local t0=now()+40
 repeat task.wait(.05) until night:GetAttribute("Phase")=="Intro" or now()>t0
 assert(night:GetAttribute("Phase")=="Intro","no Intro phase: "..tostring(night:GetAttribute("Phase")))
 local introEnd=night:GetAttribute("IntroEnd")
 assert(introEnd-now()>1.5 and introEnd-now()<=3.1,"IntroEnd "..(introEnd-now()))
 assert(not H.active() and ai.crew==nil,"night started during the intro")
 assert(night:GetAttribute("Difficulty")=="Nightmare","difficulty "..tostring(night:GetAttribute("Difficulty")))
 assert(night:GetAttribute("Modifier")=="FaultyGrid","modifier")
 assert(night:GetAttribute("Batteries")==math.round(#town.Batteries:GetChildren()*.6),"nightmare batteries "..tostring(night:GetAttribute("Batteries")))
 local a,b=unpack(Players:GetPlayers())
 assert(a and b and crew[a].root and crew[b].root,"both standing at the stop during the intro")
 repeat task.wait(.05) until H.active() or now()>introEnd+5
 local started=now()
 assert(H.active() and night:GetAttribute("Phase")=="Night","night never started")
 assert(started>=introEnd-.15 and started<introEnd+1,"night started at "..(started-introEnd))
 assert(ai.crew and ai.nightmare and ai.lope>1,"AI starts at IntroEnd in Nightmare")
 task.wait(.5)
 assert(seen[a.Name..".introHidden"] and seen[b.Name..".introHidden"],"HUD visible during the intro")
 table.insert(checks,string.format("Nightmare vote, intro %.1f s, night at IntroEnd%+.2f s, HUD hidden",3,started-introEnd))
 for _,p in {a,b} do crew[p].safe=now()+999 end
 ai:rest(now(),999)
 ai.nextGlimpse=math.huge
 -- 2. Settings: saved per player, bad values ignored, attrs replicate; captions show with a direction.
 H.remote(a,"Setting","Brightness",.8)
 H.remote(a,"Setting","ReduceFlicker",true)
 H.remote(a,"Setting","Captions",true)
 H.remote(a,"Setting","Brightness","very")
 H.remote(a,"Setting","Bogus",1)
 local d=H.Progress.data[a]
 assert(d.Brightness==.8 and d.ReduceFlicker==true and d.Captions==true and d.Bogus==nil and H.Progress.dirty[a],"settings saved")
 assert(a:GetAttribute("Brightness")==.8 and a:GetAttribute("ReduceFlicker")==true and a:GetAttribute("Captions")==true,"settings attrs")
 local t1=now()+4
 repeat task.wait(.1) until (states[a] and states[a].caption~="" and states[a].caption) or now()>t1
 assert(states[a] and states[a].caption=="[A door creaks — behind you]","caption "..tostring(states[a] and states[a].caption))
 table.insert(checks,"settings saved (80%, reduce flicker, captions), caption "..states[a].caption)
 -- 3. Battery: half rate until a district has power.
 H.remote(a,"Light",true)
 local b0=crew[a].battery
 task.wait(2)
 local d1=b0-crew[a].battery
 for _,c in town.Cabinets:GetChildren() do
  if c:GetAttribute("Circuit")==1 and c:GetAttribute("Mode")=="Ready" then
   move(a,c.Position-c.CFrame.LookVector*4)
   H.trigger(c.Use,a)
  end
 end
 local relay=town.Relays.Market
 move(a,relay.Position-relay.CFrame.LookVector*4)
 H.trigger(relay.Use,a)
 assert(night:GetAttribute("Power")==1,"market power")
 local b1=crew[a].battery
 task.wait(2)
 local d2=b1-crew[a].battery
 assert(d1>.5 and d2/d1>1.6 and d2/d1<2.5,string.format("battery %.2f then %.2f",d1,d2))
 table.insert(checks,string.format("battery drain %.2f/2s dark, %.2f/2s powered",d1,d2))
 H.remote(a,"Light",false)
 -- 4. Faulty grid: the powered district trips, its lamps die, and the relay can be switched again.
 assert(H.tripAt(),"no trip scheduled")
 H.tripAt(now())
 local t2=now()+2
 repeat task.wait(.1) until night:GetAttribute("Tripped")==1 or now()>t2
 assert(night:GetAttribute("Tripped")==1 and night:GetAttribute("Power")==0 and relay:GetAttribute("Mode")=="Ready" and not H.powered[1],"trip")
 local litAfterTrip=0
 for _,lamp in H.lamps do
  if lamp:GetAttribute("Circuit")==1 and lamp.Name~="Mast beacon" then
   for _,o in lamp:GetDescendants() do if o:IsA("Light") and o.Enabled then litAfterTrip+=1 end end
  end
 end
 assert(litAfterTrip==0,"market lamps still lit after trip: "..litAfterTrip)
 H.trigger(relay.Use,a)
 assert(night:GetAttribute("Power")==1 and H.powered[1] and relay:GetAttribute("Mode")=="Done","re-switch")
 table.insert(checks,"faulty grid: Market tripped dark, switched back on")
 -- 5. Call: only the Night Caller, within range, with a cooldown.
 crew[a].role="Keeper"
 local ar=playRoot(a).Position
 assert(H.call(a,ar+V(200,0,0))==false,"far call accepted")
 assert(H.call(a,ar+V(30,0,0))==true and night:GetAttribute("LastEvent")=="Call" and a:GetAttribute("CallAt")-now()>29,"call")
 assert(H.call(a,ar+V(20,0,0))==false,"call cooldown")
 crew[a].role="Survivor"
 assert(H.call(b,playRoot(b).Position+V(10,0,0))==false,"survivor call")
 table.insert(checks,"Call: range, cooldown, Night Caller only")
 -- 6. Hide memory: a hides in the same wardrobe twice; he comes to check it, the occupant is warned, then found.
 -- Skip wardrobes inside locked buildings (lockAll closes those doors to his pathing): same test as layout.luau.
 local function locked(p)
  for _,m in town.Doors:GetChildren() do
   local panel=m:FindFirstChild("Panel")
   if panel and panel:GetAttribute("Lock") then
    local lot=town.Lots:FindFirstChild(m.Name)
    local fl=lot and lot:FindFirstChild("Floor")
    if fl then
     local f=fl.CFrame:PointToObjectSpace(p.Position)
     if math.abs(f.X)<fl.Size.X/2 and math.abs(f.Z)<fl.Size.Z/2 then return true end
    end
    if (panel.Position-p.Position).Magnitude<25 then return true end
   end
  end
  return false
 end
 local spot
 for _,s in town.Hides:GetChildren() do
  if s.Name=="Wardrobe" and s.Position.Y<8 and not s:GetAttribute("Occupant") and math.abs(s.Position.Z)<200 and not locked(s) then spot=s break end
 end
 assert(spot,"no wardrobe")
 local stand=Vector3.new(0,spot.Position.Y-.95,0)+(spot.Position+spot.CFrame.LookVector*(spot.Size.Z/2+2))*Vector3.new(1,0,1)
 move(b,town.Relays.Willow.Position-town.Relays.Willow.CFrame.LookVector*6)
 if (playRoot(b).Position-stand).Magnitude<120 then move(b,town.Relays.Market.Position-town.Relays.Market.CFrame.LookVector*6) end
 move(a,stand,spot.Position)
 H.trigger(spot.Use,a)
 H.remote(a,"Unhide")
 move(a,stand,spot.Position)
 H.trigger(spot.Use,a)
 assert(crew[a].hiding==spot and H.hideUse[spot] and H.hideUse[spot].n==2,"hide memory count")
 crew[a].safe=0
 local found=false
 for attempt=1,3 do
  ai:rest(now(),999)
  ai.lastSearched=nil
  ai:searchHide(now(),2)
  local t3=now()+4
  repeat task.wait(.1) until (ai.state=="Watch" and ai.searching==spot) or now()>t3
  if ai.searching==spot then found=true break end
 end
 assert(found,"he never set out to check the wardrobe")
 local from=(ai.token.Position-stand).Magnitude
 local t4=now()+30
 repeat task.wait(.1) until crew[a].status=="Down" or now()>t4
 assert(crew[a].status=="Down","not found in the wardrobe: "..crew[a].status.." state "..tostring(ai.state))
 assert(night:GetAttribute("HideFound") and night:GetAttribute("HideChecks")>=1,"hide check attrs")
 task.wait(.4)
 assert(seen[a.Name..".searchWarned"],"occupant was not warned")
 table.insert(checks,string.format("hide memory: n=2, checked from %.0f studs, occupant warned, found",from))
 H.stand(a)
 crew[a].used=false
 crew[a].safe=now()+999
 ai:rest(now(),999)
 -- 7. Shop: a test grant unlocks skins; selection is saved and builds the held model; b can't select one.
 local skins=H.skins()
 if #skins>0 then
  local id=skins[1].Id
  assert(H.selectSkin(b,id)==(skins[1].Free==true),"ungranted selection")
  assert(H.grant(a,"FlashlightSkins") and a:GetAttribute("OwnsFlashlightSkins")==true,"grant")
  assert(H.selectSkin(a,id) and H.Progress.data[a].Skin==id and a:GetAttribute("Skin")==id,"skin saved")
  task.wait(.3)
  assert(a:GetAttribute("SkinBeam")~="" and a.Character:FindFirstChild("HeldLight"),"held light / beam")
  table.insert(checks,"shop: grant, skin "..id.." saved, held light, beam "..a:GetAttribute("SkinBeam"))
 else
  assert(H.grant(a,"FlashlightSkins") and a:GetAttribute("OwnsFlashlightSkins")==true,"grant")
  table.insert(checks,"shop: grant (no Skins module in this build)")
 end
 assert(H.grant(a,"Emotes") and a:GetAttribute("OwnsEmotes")==true,"emotes grant")
 local t5=now()+12
 repeat task.wait(.2) until (states[a] and states[a].emotes) or now()>t5
 local loaded=states[a] and states[a].emotes or "none"
 assert(loaded==tostring(#require(game.ReplicatedStorage.Config).Emotes).."/"..tostring(#require(game.ReplicatedStorage.Config).Emotes),"emotes loaded "..loaded)
 table.insert(checks,"emote animations loaded "..loaded)
 -- 8. Ghost: b is out; his client flies the ghost camera; voice routes keep the living from hearing him.
 H.status(b,"Out")
 local t6=now()+6
 repeat task.wait(.2) until (states[b] and states[b].freeCam) or now()>t6
 assert(states[b] and states[b].freeCam and states[b].scriptable,"ghost camera "..tostring(states[b] and states[b].freeCam))
 t6=now()+4
 repeat task.wait(.2) until (states[a] and states[a].routes and states[a].routes:find(b.Name..":",1,true)) or now()>t6
 local ra=states[a] and states[a].routes or "?"
 assert(ra:find(b.Name..":,",1,true) or ra:sub(-#b.Name-1)==b.Name..":","living hears the ghost: "..ra)
 table.insert(checks,"ghost camera on, voice routes "..ra.." / "..tostring(states[b].routes))
 -- 9. Climax: power the rest; the bus leaves at ClimaxEnd; the AI hunts the nearest survivor in the open.
 for _,group in {town.Cabinets,town.Relays} do
  for _,p in group:GetChildren() do
   if p:GetAttribute("Mode")=="Ready" then
    move(a,p.Position-p.CFrame.LookVector*4)
    H.trigger(p.Use,a)
   end
  end
 end
 assert(night:GetAttribute("Power")==3 and night:GetAttribute("Climax")==true,"climax")
 local ce=night:GetAttribute("ClimaxEnd")
 assert(near(ce-now(),14,.6) and night:GetAttribute("Ends")==ce,"ClimaxEnd")
 crew[a].safe=0
 assert(ai.climaxOn,"AI not in climax")
 local t7=now()+6
 repeat task.wait(.1) until (ai.state=="Hunt" and ai.target==a) or now()>t7
 assert(ai.state=="Hunt" and ai.target==a,"no climax hunt: "..tostring(ai.state))
 crew[a].safe=now()+999
 local t8=now()+3
 repeat task.wait(.1) until (states[a] and states[a].goal and states[a].goal:find("THE BUS LEAVES IN",1,true)) or now()>t8
 assert(states[a].goal:find("THE BUS LEAVES IN",1,true),"countdown "..tostring(states[a].goal))
 table.insert(checks,"climax: "..states[a].goal..", hunting the nearest")
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Results" or now()>ce+4
 local ended=now()
 assert(night:GetAttribute("Phase")=="Results" and ended>=ce-.2 and ended<ce+1.5,"bus did not leave at ClimaxEnd "..(ended-ce))
 assert(a:GetAttribute("Status")=="Out","left behind should be lost")
 task.wait(.6)
 assert(states[a] and states[a].heading=="THE BUS LEFT","results heading "..tostring(states[a] and states[a].heading))
 table.insert(checks,string.format("bus left %.1f s after ClimaxEnd, %s",ended-ce,states[a].heading))
 -- 10. Analytics (recorded, never sent from Studio).
 assert(not H.Analytics.live,"analytics live in Studio")
 for _,name in {"Round start","First repair","First relay","District 1","Climax","Difficulty_Nightmare","Modifier_FaultyGrid","Caught","Lost"} do
  assert(logged(name),"analytics missing "..name)
 end
 table.insert(checks,"analytics funnel/progression/custom recorded ("..#H.Analytics.log.." calls, Studio no-op)")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local night=game.ReplicatedStorage:WaitForChild("Night")
local Config=require(game.ReplicatedStorage:WaitForChild("Config"))
local gui=me:WaitForChild("PlayerGui"):WaitForChild("LastBus")
local state={caption="",goal="",heading="",routes=""}
local captioned=false
local emotesDone=false
-- Emote animations: every listed id must load on a real character.
local function checkEmotes()
 emotesDone=true
 local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 local animator=h and h:WaitForChild("Animator",5)
 if not animator then state.emotes="no animator" return end
 local n=0
 for _,e in Config.Emotes do
  local anim=Instance.new("Animation")
  anim.AnimationId="rbxassetid://"..e.anim
  local ok,track=pcall(function() return animator:LoadAnimation(anim) end)
  if ok and track then
   local t=os.clock()+6
   while track.Length<=0 and os.clock()<t do task.wait(.1) end
   if track.Length>0 then n+=1 end
  end
 end
 state.emotes=n.."/"..#Config.Emotes
end
while task.wait(.2) do
 local phase=night:GetAttribute("Phase")
 if phase=="Intro" and gui:GetAttribute("HudVisible")==false and not gui.Root.District.Visible then state.introHidden=true end
 if me:GetAttribute("Captions")==true and not captioned then
  captioned=true
  local cam=workspace.CurrentCamera
  gui.Caption:Fire("Door",cam.CFrame.Position-cam.CFrame.LookVector*12)
  task.wait(.1)
 end
 state.caption=gui:GetAttribute("Caption") or ""
 local toast=gui:GetAttribute("Toast") or ""
 if toast:find("checking the hiding",1,true) then state.searchWarned=true end
 if phase=="Night" and me:GetAttribute("Status")=="Playing" and not emotesDone and me.Character then task.spawn(checkEmotes) end
 if phase=="Night" and me:GetAttribute("Status")=="Out" and not gui:GetAttribute("FreeCam") then gui.Action:Fire("fly") end
 state.freeCam=gui:GetAttribute("FreeCam")==true
 state.scriptable=workspace.CurrentCamera.CameraType==Enum.CameraType.Scriptable
 state.goal=gui:GetAttribute("Goal") or ""
 local voice=me.PlayerScripts:FindFirstChild("Voice")
 local rig=voice and voice:FindFirstChild("VoiceRig")
 state.routes=rig and rig:GetAttribute("Routes") or "no rig"
 local title=gui.Root:FindFirstChild("Title")
 local heading
 for _,o in title and title:GetChildren() or {} do if o:IsA("TextLabel") and o.TextSize==60 then heading=o end end
 state.heading=heading and heading.Text or ""
 remote:FireServer("state",state)
end
]]
print("A_PASS2",test:ExecuteMultiplayerTestAsync(2,"a_pass2"))
