-- The fast start: the opening roll and its Night attributes, the first fuse by the spawn, the Night Caller's first-minute
-- encounter (stalk, stare, charge, retreat, nobody caught), walk speed and stamina, and the server-only GrantSupply.
-- Real timings, so it takes about two and a half minutes.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",1.5) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("Stalk_InTests",true)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(260,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night,town=H.crew,H.ai,H.now,H.playRoot,H.night,H.town
 local V=Vector3.new
 local function flat(a,b) return ((b-a)*V(1,0,1)).Magnitude end
 -- 1. Five openings, about equally likely; the lobby has none.
 assert(Config.Stalk.InTests==true and #Config.Openings==5,"config")
 local tally={}
 for _=1,2000 do local o=H.Opening.roll() tally[o]=(tally[o] or 0)+1 end
 for _,name in Config.Openings do assert((tally[name] or 0)>300 and tally[name]<500,"uneven roll "..name.." "..tostring(tally[name])) end
 assert(night:GetAttribute("Opening")=="" and night:GetAttribute("OpeningAt")==nil,"opening set in the lobby")
 -- 2. Opening is known before Starting, OpeningAt only (and already) when Night begins.
 local at={}
 night:GetAttributeChangedSignal("Phase"):Connect(function()
  local ph=night:GetAttribute("Phase")
  if not at[ph] then at[ph]={opening=night:GetAttribute("Opening"),start=night:GetAttribute("OpeningAt"),time=now(),fuse=night:GetAttribute("FirstFuse")} end
 end)
 H.startRound(1)
 repeat task.wait(.1) until H.active()
 task.wait(.2)
 local s,i,n=at.Starting,at.Intro,at.Night
 assert(s and i and n,"phases")
 assert(table.find(Config.Openings,s.opening) and s.start==nil and i.start==nil,"opening before the night")
 assert(n.start and math.abs(n.start-n.time)<.5 and n.opening==s.opening,"OpeningAt")
 local begun=n.start
 table.insert(checks,"opening "..s.opening..", OpeningAt at Night")
 -- 3. The first fuse: live, unlocked, district 1 and (once the kiosk is built) right by the spawn.
 local fuse=town.Cabinets:FindFirstChild(s.fuse)
 assert(fuse and fuse:GetAttribute("Circuit")==1 and fuse:GetAttribute("Mode")=="Ready" and fuse.Use.Enabled and not fuse:GetAttribute("Behind"),"first fuse "..tostring(s.fuse))
 local ready=0
 for _,c in town.Cabinets:GetChildren() do if c:GetAttribute("Circuit")==1 and c:GetAttribute("Mode")=="Ready" then ready+=1 end end
 assert(ready==night:GetAttribute("Need"),"ready boxes "..ready)
 local far=flat(fuse.Position,town.Marks.PlayerSpawn.Position)
 if s.fuse==Config.FirstFuse then assert(far<45,"first fuse is "..far.." studs from the spawn") end
 table.insert(checks,string.format("first fuse %s at %.0f studs, %d ready",s.fuse,far,ready))
 -- 4. Speed, stamina and supplies.
 local p=game.Players:GetPlayers()[1]
 local r,e=playRoot(p),crew[p]
 task.wait(.3)
 assert(math.abs(e.hum.WalkSpeed-15)<.05,"walk speed "..e.hum.WalkSpeed)
 assert(100/Config.Move.Drain>=9.5,"sprint seconds")
 local grant=game.ServerScriptService.Rounds:FindFirstChild("GrantSupply")
 assert(grant and grant:IsA("BindableFunction"),"GrantSupply missing")
 e.battery=30
 assert(grant:Invoke(p,"Battery")==true and e.battery>78 and e.battery<=80,"battery "..e.battery)
 assert(grant:Invoke(p,"Battery")==true and e.battery<=Config.Battery.Max and e.battery>=Config.Battery.Max-1,"battery cap "..e.battery)
 p:SetAttribute("Walkie",false)
 assert(grant:Invoke(p,"Walkie")==true and p:GetAttribute("Walkie")==true and grant:Invoke(p,"Walkie")==false,"walkie")
 e.energy=5 e.tired=true
 assert(grant:Invoke(p,"Stamina")==true and e.energy==100 and e.tired==false and grant:Invoke(p,"Stamina")==false,"stamina")
 local grace=e.safe
 assert(grace>=begun+Config.Stalk.Grace-.1,"grace "..(grace-begun))
 assert(grant:Invoke(p,"Safe")==false,"shorter immunity given over the grace")
 e.safe=0
 assert(grant:Invoke(p,"Safe")==true and math.abs(e.safe-now()-10)<.5,"safe")
 e.safe=grace
 assert(grant:Invoke(p,"Gold")==false and grant:Invoke(nil,"Battery")==false,"bad grants")
 table.insert(checks,"walk 15, GrantSupply x4")
 -- 5. The encounter. The player stands still on a street and lets him come.
 local nav=H.nav()
 local mid=V(0,0,0)
 for _,q in nav do mid+=q.Position/#nav end
 table.sort(nav,function(a,b) return (a.Position-mid).Magnitude<(b.Position-mid).Magnitude end)
 local spot=H.ground(nav[1].Position) or nav[1].Position
 r.Anchored=true
 r.CFrame=CFrame.new(spot+V(0,3,0))
 local log,first,last={},nil,nil
 local voices={}
 ai.token:GetAttributeChangedSignal("Cry"):Connect(function()
  local kind=ai.token:GetAttribute("Cry")
  local stamp=ai.token:GetAttribute("CryAt")
  if stamp and kind and not voices[kind] then
   voices[kind]={t=stamp-begun,pos=ai.token:GetAttribute("CryPos")}
  end
 end)
 local shown=nil
 night:GetAttributeChangedSignal("StalkPhase"):Connect(function()
  local ph=night:GetAttribute("StalkPhase")
  last=ph
  if ph~="" and not log[ph] then log[ph]={t=now()-begun,d=flat(ai.token.Position,r.Position)} first=first or ph end
 end)
 repeat
  local t=now()-begun
  if t<Config.Stalk.At-.5 then assert(ai.token:GetAttribute("Mode")=="Quiet","he is out at "..t) end
  if ai.token:GetAttribute("Mode")~="Quiet" then shown=t end
  task.wait(.1)
 until now()-begun>Config.Stalk.End+4
 local story={}
 for _,ph in {"Stalk","Stare","Charge","Retreat"} do
  assert(log[ph],"no "..ph.." ("..tostring(night:GetAttribute("StalkResult"))..")")
  table.insert(story,string.format("%s %.0fs/%.0f",ph,log[ph].t,log[ph].d))
 end
 local told=table.concat(story,", ")
 assert(first=="Stalk" and last=="","order "..told)
 local call=voices.Howl
 assert(call and call.t<log.Stalk.t and typeof(call.pos)=="Vector3","signature must precede his entrance")
 assert(flat(call.pos,spot)>60 and flat(call.pos,spot)<160,"signature off the approach road")
 assert(voices.Stare and voices.Shriek and voices.Stare.t<voices.Shriek.t,"no vocal warning before charge")
 assert(not voices.Stare.pos and not voices.Shriek.pos,"opening road position leaked into chase")
 table.insert(checks,string.format("howl %.1fs, stare and charge voiced",call.t))
 assert(log.Stalk.t>=Config.Stalk.At-.5 and log.Stalk.d>=20,"entrance "..told)
 assert(log.Charge.t-log.Stare.t>=2 and log.Charge.d>=12,"no warning before the charge "..told)
 assert(log.Retreat.t<=Config.Stalk.Away+1.5,"late retreat "..told)
 assert(shown and shown<=Config.Stalk.End+1.5,"still out at "..tostring(shown))
 assert(e.status=="Playing" and not e.used,"caught in the opening")
 assert(not ai.onRest and math.abs(ai.lope-1)<.01 and ai.crew,"AI not handed back")
 table.insert(checks,told..", "..tostring(night:GetAttribute("StalkResult"))..string.format(", gone %.0fs",shown))
 -- 6. A relay brings the leash forward (the leash itself is off in tests, so set one).
 ai.unleashed=false
 ai.unleashAt=now()+200
 ai:relay(now())
 assert(math.abs(ai.unleashAt-now()-(200-Config.UnleashRelay))<1,"relay leash "..(ai.unleashAt-now()))
 ai.unleashed=true
 table.insert(checks,"relay pulls the leash in")
 -- 7. Nothing is left over after the match.
 night:SetAttribute("Ends",now())
 local t=now()+20
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" or now()>t
 assert(night:GetAttribute("Phase")=="Lobby","round did not end")
 for _,k in {"Opening","FirstFuse","StalkPhase"} do assert(night:GetAttribute(k)=="",k.." left over") end
 assert(night:GetAttribute("OpeningAt")==nil,"OpeningAt left over")
 assert(grant:Invoke(p,"Battery")==false,"granted outside a match")
 table.insert(checks,"cleared")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("G_OPENING",test:ExecuteMultiplayerTestAsync(1,"g_opening"))
