-- Polish pass: the Night Caller's temperaments and habits, swinging doors, lights coming back one by one, FieldAction
-- (Flash, Pick, Reward), the bus departure at Start, and the ending's rider count.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",4) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false) cfg:SetAttribute("Round",900)
cfg:SetAttribute("Caller_InTests",true) cfg:SetAttribute("Caller_Style","Stalker") cfg:SetAttribute("Restore_InTests",true)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local swings={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(_,s) table.insert(swings,s) end)
local checks,issues,result={},{},false
local stage,began="setup",os.clock()
local function finish(s)
 if result then return end
 result=true
 if s then table.insert(issues,s) end
 test:EndTest(table.concat(checks," | ").." >> "..(#issues==0 and "OK" or "FAIL: "..table.concat(issues,"; ")))
end
-- Always reports, and where it was: the shell kills Studio at 260 s, about 10 s of which pass before this starts.
task.delay(200,function()
 local a=H.ai
 finish(string.format("timeout in %s, phase %s, he is %s, drift %s",stage,tostring(H.night and H.night:GetAttribute("Phase")),
  tostring(a and a.state),tostring(a and a.driftLog)))
end)
local function need(ok,why) if not ok then finish(stage..": "..why) error(why) end end
while not H.ready and os.clock()-began<60 do task.wait() end
need(H.ready,"Rounds never became ready (a server script error?)")
need(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local V=Vector3.new
local crew,ai,now,night,town=H.crew,H.ai,H.now,H.night,H.town
local field=game.ServerScriptService.Rounds:WaitForChild("FieldAction",5)
local p,r
-- One failure doesn't hide the rest.
local function part(name,f)
 stage=name
 local t=os.clock()
 local ok,err=pcall(f)
 print(string.format("p_caller %s %s %.1fs",name,ok and "ok" or "FAILED",os.clock()-t))
 if not ok then table.insert(issues,name..": "..tostring(err)) end
end
local function waitFor(secs,f)
 local t=now()+secs
 repeat
  if f() then return true end
  task.wait(.05)
 until now()>t
 return false
end
local function stand(pos,look)
 r.Anchored=true
 r.CFrame=look and CFrame.lookAt(pos,V(look.X,pos.Y,look.Z)) or CFrame.new(pos)
end
local function calm()
 crew[p].safe=now()+1e6
 ai:rest(now(),1e6)
 ai.traces={}
 ai.blindUntil,ai.blindNext=nil,0
 crew[p].noise=0
 task.wait(.1)
end
local nav={}
for _,q in H.nav() do if not q:GetAttribute("Ford") then table.insert(nav,q.Position) end end
local mid=Vector3.zero
for _,q in nav do mid+=q/#nav end
table.sort(nav,function(a,b) return (a-mid).Magnitude<(b-mid).Magnitude end)

part("departure",function()
 H.startRound(1)
 p=game.Players:GetPlayers()[1]
 assert(waitFor(2,function() return p:GetAttribute("BoardedAt")~=nil end),"no BoardedAt")
 local at=p:GetAttribute("BoardedAt")
 assert(p:GetAttribute("Departing")==true and night:GetAttribute("Phase")=="Lobby","left at once")
 assert(waitFor(6,function() return night:GetAttribute("Phase")~="Lobby" end),"never started")
 local took=now()-at
 assert(took>=1.55 and took<2.6,"departure took "..took)
 assert(waitFor(30,H.active),"round never became active")
 assert(p:GetAttribute("BoardedAt")==nil and not p:GetAttribute("Departing"),"stale departure state")
 table.insert(checks,string.format("departed after %.1fs",took))
end)
stage="start"
need(p and waitFor(30,H.active),"no active round")
r=H.playRoot(p)
need(r,"no root")
calm()

part("temperament",function()
 assert(night:GetAttribute("CallerStyle")=="Stalker" and ai.temper==Config.Caller.Styles.Stalker,"style "..tostring(night:GetAttribute("CallerStyle")))
 assert(night:GetAttribute("RiderCount")==0 and night:GetAttribute("Desperation")==0,"start attributes")
 Config.Caller.Style=""
 local seen,n,last={},0,"Stalker"
 for _=1,80 do
  ai:pickTemper()
  local s=night:GetAttribute("CallerStyle")
  assert(Config.Caller.Styles[s] and s~=last,"style "..s.." after "..last)
  if not seen[s] then seen[s]=true n+=1 end
  last=s
 end
 assert(n==5,"only "..n.." styles")
 Config.Caller.Style="Stalker"
 ai:pickTemper()
 assert(#ai.trunks>0,"no trees to hide behind")
 table.insert(checks,"5 temperaments, "..#ai.trunks.." trunks")
end)

part("door",function()
 local d
 for _,x in H.doors do if not x.lockId and not x.room then d=x break end end
 stand(d.closed*V(0,-1.5,4),d.closed.Position)
 task.wait(2.5) -- let the house stream in
 table.clear(swings)
 H.trigger(d.panel.Use,p)
 assert(d.open and not d.panel.CanCollide and d.panel:GetAttribute("SwingTo")<-1.5,"not passable at once")
 task.wait(1.3)
 local rel=d.closed:ToObjectSpace(d.panel.CFrame)
 local _,a=rel:ToOrientation()
 assert(math.abs(a+math.pi/2)<.02,"server leaf at "..a)
 local s=swings[1]
 assert(s,"client saw no swing")
 assert(s.steps>=6 and s.back<.02 and math.abs(s.last+math.pi/2)<.02,string.format("client swing: %d steps, back %.2f, end %.2f",s.steps,s.back,s.last))
 H.trigger(d.panel.Use,p)
 task.wait(.9)
 assert(not d.open and d.panel.CanCollide and (d.panel.Position-d.closed.Position).Magnitude<.02,"did not shut")
 -- Someone in the doorway: it opens again.
 H.setDoor(d,true)
 task.wait(.9)
 stand(d.closed*V(0,-1.5,0))
 H.setDoor(d,false)
 assert(waitFor(2,function() return d.open end) and not d.panel.CanCollide,"shut on somebody")
 table.insert(checks,string.format("door swings in %d steps",s.steps))
end)

part("lights",function()
 calm()
 for _,c in town.Cabinets:GetChildren() do
  if c:GetAttribute("Circuit")==1 and c:GetAttribute("Mode")=="Ready" then stand(c.Position-c.CFrame.LookVector*4) H.trigger(c.Use,p) end
 end
 local relay=town.Relays.Market
 stand(relay.Position-relay.CFrame.LookVector*4)
 local list={}
 for _,l in H.lamps do if l:GetAttribute("Circuit")==1 and l.Name~="Mast beacon" then table.insert(list,l) end end
 local function lit()
  local n=0
  for _,l in list do local o=l:FindFirstChildWhichIsA("Light",true) if o and o.Enabled then n+=1 end end
  return n
 end
 H.trigger(relay.Use,p)
 local at=now()
 assert(night:GetAttribute("Lit1")==true and night:GetAttribute("LitAt1"),"Lit1")
 assert(lit()==0,"lit at once: "..lit())
 -- React: he shows himself, shields his face, and goes.
 local reacted=waitFor(5,function() return ai.state=="React" end)
 local flinch=reacted and ai.token:GetAttribute("Act")
 task.wait(math.max(0,at+Config.Restore.Span*.5-now()))
 local half=lit()
 assert(half>0 and half<#list,"half way "..half.." of "..#list)
 assert(waitFor(Config.Restore.Span,function() return lit()==#list end),"only "..lit().." of "..#list)
 table.insert(checks,string.format("lights 0, %d, %d",half,#list))
 if reacted then
  assert(flinch=="Flinch" and night:GetAttribute("PowerReaction"),"no flinch "..tostring(flinch))
  assert(waitFor(11,function() return ai.state=="Quiet" end),"never left: "..ai.state)
  assert(crew[p].status=="Playing","reaction caught them")
  table.insert(checks,"he recoils from the lights")
 else table.insert(issues,"no reaction to the lights, state "..ai.state) end
end)

part("peek",function()
 local ok=false
 for i=1,math.min(#nav,60) do
  calm()
  stand(nav[i],nav[i]+V(0,0,-10))
  if ai:peek(now(),p) then ok=true break end
 end
 assert(ok,"no corner anywhere")
 local k=ai.peekInfo
 assert(ai:seen(k.hide)==false,"hides in plain view")
 stand(r.Position,r.Position+(r.Position-k.out)) -- back turned
 assert(waitFor(4,function() return ai.token:GetAttribute("Peek")==k.side end),"never leaned out")
 assert(ai.token:GetAttribute("Focus")==p.UserId,"not looking at them")
 task.wait(.7)
 r.CFrame=CFrame.lookAt(r.Position,ai.token.Position)
 local t=now()
 assert(waitFor(2.5,function() return k.seen>0 or ai.state~="Peek" end) and k.seen>0,"did not duck when seen")
 local took=now()-t
 task.wait(.5)
 assert(ai.token:GetAttribute("Peek")==nil and ai:seen(ai.token.Position)==false,"still in view after ducking")
 table.insert(checks,string.format("peeks from a %s, ducks %.1fs after being seen",k.tree and "tree" or "corner",took))
end)

part("feign",function()
 local ok=false
 for i=1,math.min(#nav-8,60) do
  calm()
  stand(nav[i])
  local from
  for _,q in nav do local d=(q-nav[i]).Magnitude if d>20 and d<34 and ai.clear(q,nav[i]) then from=q break end end
  if not from then continue end
  ai.feignNext,ai.forceFeign=0,true
  ai:hunt(now(),p,30,from)
  ai.seenPos=ai:ground(nav[i],0)
  if ai:feign(now()) then ok=true break end
 end
 ai.forceFeign=nil
 assert(ok and ai.state=="Feign","nowhere to lie in wait")
 local k=ai.feignInfo
 H.crew[p].hiding=nil
 stand(k.last+V(0,60,0)) -- out of the way
 assert(waitFor(11,function() return ai.state~="Feign" or k.phase=="Wait" end) and ai.state=="Feign","never lay in wait: "..ai.state)
 local spot
 for a=0,15 do
  local g=ai:ground(ai.token.Position+CFrame.Angles(0,a*math.pi/8,0).LookVector*18,1.5)
  if math.abs(g.Y-ai.token.Position.Y)<3 and ai.clear(ai.token.Position,g) then spot=g break end
 end
 if spot then
  crew[p].safe=0
  stand(spot)
  assert(waitFor(1.5,function() return ai.state=="Hunt" end),"no ambush: "..ai.state)
  crew[p].safe=now()+1e6
  assert(night:GetAttribute("Ambush"),"Ambush attribute")
  assert(waitFor(1,function() return ai.token:GetAttribute("Focus")==p.UserId end),"head not turned to them")
  assert(ai.token:GetAttribute("Act")~="Lunge","struck before turning his head")
  table.insert(checks,"feigned exit, then ambush")
 else table.insert(checks,"feigned exit (no open side to test the ambush)") end
end)

part("inspect",function()
 calm()
 local done,tries=false,{}
 local t0=now()
 for i=5,45,8 do
  if now()-t0>60 then break end
  calm()
  stand(nav[i]+V(0,80,0))
  ai:trace(nav[i],nav[i]+V(3,0,0))
  ai.traces[1].at=now()-10
  local at=now()
  ai:inspect(at)
  if not waitFor(4,function() return ai.lookInto~=nil end) then
   table.insert(tries,"never set out, "..ai.state.." ["..tostring(ai.driftLog).."]")
   continue
  end
  -- Stop waiting as soon as he gives up. left = how far off he was then.
  local goal,left=ai.goal,0
  waitFor(24,function()
   if ai.token:GetAttribute("Scan")==true then done=true return true end
   if ai.state~="Watch" then return true end
   left=(ai.token.Position-goal).Magnitude
   return false
  end)
  if done then break end
  table.insert(tries,string.format("%s after %.1fs, %.1f studs off [%s]",ai.state,now()-at,left,tostring(ai.driftLog)))
 end
 assert(done,"never had a look: "..table.concat(tries," / "))
 assert((ai.token.Position-(ai.goal or ai.token.Position)).Magnitude<8 and night:GetAttribute("Inspected"),"looked somewhere else")
 table.insert(checks,"inspects what was touched")
end)

part("field",function()
 calm()
 local a,b
 for _,x in nav do
  for _,y in nav do local d=(x-y).Magnitude if d>22 and d<32 and ai.clear(x,y) and ai.clear(x+V(0,1.4,0),y+V(0,1.2,0)) then a,b=x,y break end end
  if a then break end
 end
 stand(a,b)
 assert(field:Invoke(p,"Flash",b)==false,"blinded nobody")
 ai.forceAttack=false
 assert(ai:stare(now(),p,"test",b),"stare")
 assert(field:Invoke(p,"Flash",a+V(0,300,0))==false and field:Invoke(p,"Flash","x")==false,"bad target accepted")
 assert(field:Invoke(p,"Flash",b-V(0,2,0))==true,"flash failed")
 assert((ai.token:GetAttribute("BlindedUntil") or 0)>now()+2 and ai.token:GetAttribute("Act")=="Flinch","not blinded")
 assert(field:Invoke(p,"Flash",b-V(0,2,0))==false,"stun lock")
 assert(waitFor(4,function() return ai.state=="Quiet" end) and not ai.token:GetAttribute("BlindedUntil"),"did not back off: "..ai.state)
 ai.forceAttack=nil
 local lock,castle
 for _,d in H.doors do if d.lockId and not d.room then lock=lock or d elseif d.room then castle=castle or d end end
 assert(lock and lock.panel:GetAttribute("Locked"),"no locked door")
 assert(field:Invoke(p,"Pick",lock.panel)==false,"picked from afar")
 for _,z in {4,-4} do
  stand(lock.closed*V(0,-1.5,z))
  if field:Invoke(p,"Pick",lock.panel) then break end
 end
 assert(lock.panel:GetAttribute("Locked")==false and lock.modifier.PassThrough,"lock held")
 assert(field:Invoke(p,"Pick",lock.panel)==false,"picked twice")
 if castle then stand(castle.closed*V(0,-1.5,4)) assert(field:Invoke(p,"Pick",castle.panel)==false,"picked a castle door") end
 crew[p].battery=50
 assert(field:Invoke(p,"Reward")==true and crew[p].battery>=74 and crew[p].battery<=75,"reward "..crew[p].battery)
 crew[p].battery=100
 p:SetAttribute("LightOn",false)
 assert(field:Invoke(p,"Reward")==false and field:Invoke(p,"Nope")==false,"nothing to do is not a success")
 -- Vault.server's stamina charge, and the rooms he can't perceive.
 local grant,cost=game.ServerScriptService.Rounds.GrantSupply,require(game.ReplicatedStorage.Vaulting).Cost
 crew[p].energy,crew[p].tired=60,false
 assert(grant:GetAttribute("Vault")==true and grant:Invoke(p,"Vault")==true,"vault refused")
 assert(crew[p].energy<=60-cost+2,"vault was free")
 crew[p].energy=math.max(0,cost-5)
 assert(grant:Invoke(p,"Vault")==false,"vaulted without stamina")
 crew[p].energy=100
 p:SetAttribute("FieldRoom","Cellar")
 local hidden=H.sense(p)==nil
 p:SetAttribute("FieldRoom","")
 assert(hidden and H.sense(p),"FieldRoom")
 table.insert(checks,"flash, pick, reward, vault, hidden rooms")
end)

part("desperation",function()
 calm()
 stand(nav[1])
 H.climax("test")
 assert(waitFor(1,function() return night:GetAttribute("Desperation")==1 end),"stage 1")
 local pause=ai:pause(2)
 ai.climaxAt=now()-Config.Climax
 assert(waitFor(1,function() return night:GetAttribute("Desperation")==3 end),"stage "..tostring(night:GetAttribute("Desperation")))
 assert(ai:pause(2)<pause*.6,"pauses don't shorten")
 table.insert(checks,"desperation 1 to 3")
end)

part("ending",function()
 ai:rest(now(),1e6)
 night:SetAttribute("Arrival",now()-.1)
 assert(waitFor(2,function() return H.board.Use.Enabled end),"no bus")
 stand(H.board.Position+H.board.CFrame.LookVector*5)
 H.trigger(H.board.Use,p)
 assert(crew[p] and crew[p].status=="Escaped","did not board")
 assert(night:GetAttribute("RiderCount")==1 and night:GetAttribute("Escaped")==1,"riders at once")
 assert(waitFor(4,function() return night:GetAttribute("Phase")=="Results" end),"results")
 assert(night:GetAttribute("RiderCount")==1 and night:GetAttribute("Escaped")==1 and p:GetAttribute("Status")=="Escaped","riders at the end")
 table.insert(checks,"1 rider")
end)
finish()
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local Run=game:GetService("RunService")
local function watch(panel)
 if panel.Name~="Panel" or not panel:IsA("BasePart") then return end
 panel:GetAttributeChangedSignal("SwingAt"):Connect(function()
  if panel:GetAttribute("SwingAt")==0 or panel:GetAttribute("SwingTo")==0 then return end
  local shut,steps,back,last=panel:GetAttribute("Shut"),0,0,0
  local t=os.clock()
  while os.clock()-t<.95 do
   Run.Heartbeat:Wait()
   local _,a=shut:ToObjectSpace(panel.CFrame):ToOrientation()
   if math.abs(a-last)>.002 then steps+=1 back=math.max(back,a-last) end
   last=a
  end
  remote:FireServer({steps=steps,back=back,last=last})
 end)
end
local doors=workspace:WaitForChild("Briar Glen"):WaitForChild("Doors")
doors.DescendantAdded:Connect(watch)
for _,o in doors:GetDescendants() do watch(o) end
]]
-- If the test server never reports at all (it never started, or its script didn't compile), say so before the shell gives up.
local answer
task.spawn(function()
 local ok,r=pcall(function() return test:ExecuteMultiplayerTestAsync(1,"p_caller") end)
 answer=ok and tostring(r) or "FAIL: "..tostring(r)
end)
local t0=os.clock()
while not answer and os.clock()-t0<230 do task.wait(.25) end
print("P_CALLER",answer or "FAIL: no result from the test server within 230 s")
