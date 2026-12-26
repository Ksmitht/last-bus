-- Lune: whole nights with and without the director against the same model of the Night Caller, plus its rules.
-- Studio: the hooks, silence, targets, relief, off switch and cleanup, with one live client.
if not game then
 local D=require("../src/server/Director")
 local seed=0
 local function rng()
  seed+=1
  local s=(seed*7919+13)%2147483647
  local function nxt() s=s*48271%2147483647 return (s-1)/2147483646 end
  for _=1,5 do nxt() end
  return {NextNumber=function(_,a,b) local u=nxt() return a and a+(b-a)*u or u end,
   NextInteger=function(_,a,b) return math.min(b,a+math.floor(nxt()*(b-a+1))) end}
 end
 local fits={Runner=.35,Waiting=.35,Stranger=.2,Footsteps=.8,Door=.5,Surge=.25,Static=.3}
 local allKinds={"Runner","Stranger","Waiting","Footsteps","Door","Surge","Static"}
 local pool={"Phone","Alarm","Dog","Lamp","Howl","Mimic","Mimic","Crows","Dog","Lamp"}
 -- One night. The model follows Keeper.step: he hears lures only while resting and out of the opening, castle and final
 -- run; outings, stares, hunts and rests have their real lengths.
 local function night(sc,directed)
  local r,m=rng(),rng()
  local d=directed and D.new(r,0) or nil
  local out={events=0,sights=0,lures=0,heard=0,kinds={},aloneSights=0,quietScares=0,hushes=0,empty=0,gaps={},door=0,early=0,chases=0}
  local mode,untilT,nextT="Quiet",0,70
  local drift=nil
  local lure,lureSeen=nil,-1
  local power,relayAt=0,sc.pace
  local climaxAt,leash=nil,240
  local lastScare,quietUntil=-99,0
  local people={}
  for i=1,sc.n do people[i]={id=i,down=0} end
  local recent,turns={}, {}
  local eventAt,sightAt,lastEvent=r:NextNumber(40,70),r:NextNumber(70,90),0
  local first,firstSight=eventAt,sightAt
  local now=0
  local function where(p)
   if sc.shape=="bunched" then return p.id*6,0,sc.n>1 and 6 or nil end
   if sc.shape=="straggler" and p.id==1 and now%200>70 then return 150,0,130 end
   if sc.shape=="spread" then return p.id*70,(now//40)%2*30,70 end
   return p.id*8,0,sc.n>1 and 8 or nil
  end
  local function scare(kind,id)
   if not climaxAt and (mode=="Hunt" or now<quietUntil) then out.quietScares+=1 end
   table.insert(out.gaps,now-lastScare)
   lastScare=now
   if now<360 then out.early+=1 end
  end
  local function call() out.lures+=1 lure=now end
  local function event(kind,ask)
   out.events+=1
   out.kinds[kind]=(out.kinds[kind] or 0)+1
   if D.Lures[kind] then
    out.lureKinds=(out.lureKinds or 0)+1
    if not (ask and ask.quiet) then call() end
   end
   scare(kind)
   return kind,ask and ask.who,r:NextNumber(-60,60),r:NextNumber(-60,60)
  end
  local function sight(ask)
   local all={}
   for _,p in people do if p.down<=now then table.insert(all,{p={UserId=p.id},look={X=1,Z=0}}) end end
   if #all==0 then return nil end
   for i=#all,2,-1 do local j=r:NextInteger(1,i) all[i],all[j]=all[j],all[i] end
   table.sort(all,function(a,b) return (turns[a.p.UserId] or 0)<(turns[b.p.UserId] or 0) end)
   if ask then ask.recent=recent all=ask.people(all) end
   for i,s in all do
    local order=table.clone(allKinds)
    for a=#order,2,-1 do local b=r:NextInteger(1,a) order[a],order[b]=order[b],order[a] end
    local old={}
    for a=#order,1,-1 do if table.find(recent,order[a]) then table.insert(old,table.remove(order,a)) end end
    for _,k in old do table.insert(order,k) end
    if ask then order=ask.kinds(order,i) end
    for _,k in order do
     if r:NextNumber()<fits[k] then
      table.insert(recent,1,k) recent[4]=nil
      turns[s.p.UserId]=now
      out.sights+=1
      if k=="Door" then out.door+=1 if not (ask and ask.quiet) then call() end end
      scare(k)
      if s.p.UserId==1 then out.aloneSights+=1 end
      return k,s.p.UserId,10,10
     end
    end
   end
   return nil
  end
  for t=.25,720,.25 do
   now=t
   -- the group
   if power<3 and t>=relayAt then
    power+=1
    leash-=45
    relayAt=t+sc.pace*m:NextNumber(.8,1.2)
    if d then d:note(t,"Relay") end
   end
   if power==3 and not climaxAt then climaxAt=t+80 end
   local castle=climaxAt~=nil and t<climaxAt
   local climax=climaxAt~=nil and t>=climaxAt
   if climax and t>climaxAt+90 then out.length=t break end
   if d then
    local seen={}
    for _,p in people do
     if p.down<=t then local x,z,near=where(p) seen[p.id]={x=x,z=z,near=near,noise=.2} end
    end
    d:observe(t,{listening=mode=="Quiet" and t>60 and not castle and not climax,hunting=mode=="Hunt",staring=mode=="Stare",
     shown=mode~="Quiet",region="",castle=castle,climax=climax,progress=math.min(1,power/3),elapsed=t/720,people=seen})
    if t%1==0 then d:tick(t,{first=first,firstSight=firstSight,pool=function() return pool end,gap=function() return r:NextNumber(40,70) end,
     sightGap=function() return r:NextNumber(50,85) end,hunted=function() return mode=="Hunt" or t>30 and t<60 end,event=event,sight=sight}) end
    assert(d.hushUntil<=t+5 and #d.events<8 and #d.sights<8,"queue")
   elseif t%1==0 then
    if t>=eventAt then eventAt=t+r:NextNumber(40,70) lastEvent=t event(pool[r:NextInteger(1,#pool)]) end
    if t>=sightAt then
     sightAt=t+7
     if not (climax or mode=="Hunt" or t>30 and t<60 or t-lastEvent<6) and sight() then sightAt=t+r:NextNumber(50,85) end
    end
   end
   out.length=t
   -- him
   if climax then mode=(t%14<11) and "Hunt" or "Quiet"
   elseif castle then mode="Patrol"
   elseif t<60 then mode=(t>30 and t<56) and "Watch" or "Quiet"
   elseif mode=="Quiet" then
    if drift then
     if t>=drift then drift=nil mode,untilT="Watch",t+14 end
    elseif lure and lure>lureSeen and t-lure<=8 and t<nextT then
     lureSeen=lure out.heard+=1 drift=t+3
    elseif t>=nextT then
     local x=m:NextNumber()
     if x<.45 then mode,untilT="Stare",t+m:NextNumber(3,5.5) if d then d:note(t,"Stare",1) end
     else mode,untilT="Watch",t+6 end
    end
   elseif t>=untilT then
    if mode=="Stare" and t>leash and m:NextNumber()<sc.attack then
     mode,untilT="Hunt",t+m:NextNumber(9,31)
     out.chases+=1
     if d then d:note(t,"Chase",1) end
    else
     if mode=="Hunt" then
      quietUntil=t+12
      if m:NextNumber()<sc.catch then
       local p=people[m:NextInteger(1,sc.n)]
       p.down=t+20
       if d then d:note(t,"Catch",p.id) end
      end
     end
     mode,nextT="Quiet",t+m:NextNumber(8,16)
    end
   end
  end
  if d then out.credit,out.left=d.count.heard,#d.events+#d.sights out.hushes,out.empty=d.count.hushes,d.count.empty end
  return out
 end
 local N=600
 local function average(sc,directed)
  local sum={kinds={}}
  for _=1,N do
   for k,v in night(sc,directed) do
    if type(v)=="number" then sum[k]=(sum[k] or 0)+v/N
    elseif k=="kinds" then for a,b in v do sum.kinds[a]=(sum.kinds[a] or 0)+b/N end end
   end
  end
  return sum
 end
 local bad={}
 -- Rules, one at a time.
 do
  local function world(over)
   local s={listening=true,hunting=false,staring=false,shown=false,region="",climax=false,progress=0,elapsed=0,
    people={[1]={x=0,z=0,near=5,noise=0},[2]={x=5,z=0,near=5,noise=0}}}
   for k,v in over or {} do s[k]=v end
   return s
  end
  local staged={}
  local api={pool=function() return pool end,gap=function() return 50 end,sightGap=function() return 60 end,hunted=function() return false end,
   first=1e9,firstSight=1e9,event=function(k,ask) table.insert(staged,{k=k,ask=ask}) return k,ask.who,40,0 end,sight=function() return nil end}
  local d=D.new(rng(),0,{Silence=0})
  d:observe(1,world())
  -- a chase holds everything; relief follows it; then the waiting one goes out
  table.insert(d.events,{at=0,heard=true})
  for t=30,50 do d:observe(t,world({hunting=true})) d:tick(t,api) end
  assert(#staged==0 and d.wave=="Peak" and d.quiet>60,"no hold during a chase")
  d:observe(51,world()) d:tick(51,api)
  assert(d.wave=="Relief" and #staged==0,"no relief")
  -- he is busy, so the lure waits for him
  d:observe(100,world({listening=false})) d:tick(100,api)
  assert(#staged==0,"a lure nobody hears")
  d:observe(101,world()) d:tick(101,api)
  assert(#staged==1 and not staged[1].ask.quiet and d.lastWay.x>.99,"not staged")
  -- together: the next one comes from elsewhere. One he would have missed anyway doesn't draw him.
  table.insert(d.events,{at=60})
  d:observe(140,world({listening=false})) d:tick(140,api)
  assert(#staged==2 and staged[2].ask.quiet and staged[2].ask.away.x>.99,"direction, or a lure out of nothing")
  -- a scare staged by another feature leaves room around it
  table.insert(d.events,{at=100})
  d:observe(170,world({scareAt=165})) d:tick(170,api)
  assert(#staged==2,"no room") d:observe(178,world()) d:tick(178,api) assert(#staged==3,"room too long")
  -- the final run is never held
  table.insert(d.events,{at=190})
  d.quiet=1e9
  d:observe(190,world({climax=true,hunting=true})) d:tick(190,api)
  assert(#staged==4 and d.quiet==0 and not staged[4].ask.quiet,"climax")
  -- catches: relief, and longer waits while it goes badly
  local easy=D.new(rng(),0) easy:observe(1,world({progress=.6}))
  local bad=D.new(rng(),0) bad:observe(1,world()) bad:note(1,"Catch",1) bad:note(1,"Catch",2) bad:observe(2,world({elapsed=.4}))
  assert(easy.ease>.5 and bad.ease<-.5 and easy:hold()<bad:hold()-5 and easy:want(50)>bad:want(50) and bad.quiet>20,"pace")
  -- on their own
  local far=world({people={[1]={x=0,z=0,near=90,noise=0},[2]={x=90,z=0,near=90,noise=0},[3]={x=95,z=0,near=5,noise=0}}})
  local a=D.new(rng(),0)
  for t=1,40 do a:observe(t,far) if t==20 then far.people[2].near=5 end end
  assert(a:lonely()==1 and not a:turned(),"lonely")
  for _=1,200 do
   local ask=a:sightAsk(41,{})
   ask.recent={}
   local all={{p={UserId=2},look={X=1,Z=0}},{p={UserId=1},look={X=1,Z=0}}}
   local list=ask.people(all)
   assert(#all==2 and #list==3 and list[1].p.UserId==1 and list[2].p.UserId==2)
   local order=table.clone(allKinds)
   for x=#order,2,-1 do local y=math.random(x) order[x],order[y]=order[y],order[x] end
   local one,two=ask.kinds(order,1),ask.kinds(order,2)
   assert(not table.find(one,"Door") and two[1]=="Door" and #one+#two==7 and #one==table.find(order,"Door")-1,"the door moved")
  end
  a:happened(42,1,10,0)
  assert(not a:lonely(),"the same one twice")
  -- doubles
  local w=D.new(rng(),0)
  for t=1,149 do w:observe(t,far) assert(not w:double(t)) end
  far.people[1].near=90 far.progress=.4
  for t=150,151 do w:observe(t,far) end
  assert(w:double(151)==1 and not w:double(152),"double")
  -- silence: ends early for him or a region event, and nothing is staged inside it
  local h=D.new(rng(),0,{Silence=1})
  h:observe(1,world()) table.insert(h.events,{at=1})
  staged={}
  h:observe(90,world()) h:tick(90,api)
  assert(h.hushUntil>92 and h.hushUntil<=95 and #staged==0,"no silence")
  h.after.empty=false
  h:observe(91,world()) h:tick(91,api) assert(#staged==0)
  h:observe(96,world()) h:tick(96,api) assert(#staged==1,"nothing followed")
  for _,over in {{shown=true},{region="Blackout"},{hunting=true},{climax=true}} do
   h.hushUntil=105 h:observe(100,world(over)) assert(h.hushUntil==0,"silence on top of him")
  end
  -- Haunts' coin stays fair
  local doors=0
  for _=1,4000 do if h:haunt(true)=="Doorway" then doors+=1 end h.ease=math.random()*2-1 end
  assert(math.abs(doors/4000-.5)<.04,"unfair coin "..doors)
 end
 for _,sc in {
  {name="solo",n=1,shape="",pace=170,attack=.4,catch=.2},
  {name="bunched, easy",n=4,shape="bunched",pace=110,attack=.3,catch=.05},
  {name="spread",n=4,shape="spread",pace=160,attack=.4,catch=.25},
  {name="straggler",n=4,shape="straggler",pace=170,attack=.4,catch=.2},
  {name="struggling",n=4,shape="spread",pace=330,attack=.75,catch=.5},
  {name="chased all night",n=2,shape="spread",pace=400,attack=1,catch=.4},
 } do
  local a,b=average(sc,false),average(sc,true)
  local line=("%-17s"):format(sc.name)
  for _,k in {"events","sights","lureKinds","heard"} do
   local ratio=b[k]/a[k]
   line..=("%s %.2f>%.2f (%+.0f%%)  "):format(k,a[k],b[k],(ratio-1)*100)
   if math.abs(ratio-1)>.1 then table.insert(bad,sc.name.." "..k) end
  end
  local mix=0
  for k,v in b.kinds do mix=math.max(mix,math.abs(v/b.events-(a.kinds[k] or 0)/a.events)) end
  if mix>.03 then table.insert(bad,sc.name.." mix") end
  print(line..("doors %.2f>%.2f mimics %.2f>%.2f mix %.3f in a chase or its wake %.2f>%.2f  silences %.1f (%.1f empty)  to #1 %.2f>%.2f chases %.1f>%.1f credit %.2f left %.2f"):format(
   a.door,b.door,a.kinds.Mimic,b.kinds.Mimic,mix,a.quietScares,b.quietScares,b.hushes,b.empty,a.aloneSights,b.aloneSights,a.chases,b.chases,b.credit,b.left))
 end
 assert(#bad==0,"outside 10%: "..table.concat(bad,", "))
 print("X_DIRECTOR offline >> OK")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("DirectorInTests",true)
local cfg=game.ReplicatedStorage.Config
for k,v in {Intro=0,Modifier="None",Difficulty="Normal",Glimpses=0,Round=600,Results=3,EventGapMin=6,EventGapMax=7,EncounterFirst=900,
 Director_Lead=0,Director_Silence=0} do cfg:SetAttribute(k,v) end
local report=Instance.new("RemoteEvent")
report.Name="DirectorTest"
report.Parent=game.ReplicatedStorage
local client=Instance.new("LocalScript")
client.Name="DirectorReporter"
client.Source=[=[
local rs=game.ReplicatedStorage
local town=game.SoundService:WaitForChild("World"):WaitForChild("Town")
local heard=0
rs.Night:WaitForChild("TownEvent").OnClientEvent:Connect(function() heard+=1 end)
while task.wait(.1) do rs.DirectorTest:FireServer(town.Volume,heard,(rs.Night:GetAttribute("Hush") or 0)-workspace:GetServerTimeNow()) end
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Director=require(game.ServerScriptService:WaitForChild("Director"))
local Config=require(game.ReplicatedStorage.Config)
local service=game:GetService("StudioTestService")
local checks,done={},false
local volume,heard,left=1,0,0
game.ReplicatedStorage.DirectorTest.OnServerEvent:Connect(function(_,v,n,l) volume,heard,left=v,n,l end)
local errors={}
game:GetService("LogService").MessageOut:Connect(function(text)
 if text:find("Last Bus director",1,true) or text:find("Last Bus town event",1,true) or text:find("Last Bus encounter",1,true) then table.insert(errors,text) end
end)
local function finish(s)
 if done then return end
 done=true
 service:EndTest(table.concat(checks," | ").." >> "..s)
end
task.delay(205,function() finish("FAIL timeout") end)
local function waitFor(what,f,seconds)
 local stop=os.clock()+(seconds or 5)
 while not f() do
  if os.clock()>stop then error(("no %s (volume %.2f, client hush %.1f)"):format(what,volume,left),2) end
  task.wait(.05)
 end
end
local ok,problem=pcall(function()
 waitFor("server",function() return H.ready end,35)
 assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"no terrain")
 local night,now=H.night,H.now
 local token=H.town.Marks.Presence
 assert(Director.live==nil and (night:GetAttribute("Quiet") or 0)==0,"active in the lobby")
 H.startRound(1)
 waitFor("round",H.active,35)
 local p=game.Players:GetPlayers()[1]
 waitFor("body",function() return H.playRoot(p) end,20)
 H.playRoot(p).Anchored=true
 H.crew[p].safe=now()+999
 H.ai:rest(now(),999)
 H.ai.noiseAt=now()+999
 waitFor("director",function() return Director.live and Director.live.snap end)
 local d=Director.live
 local first=night:GetAttribute("HauntFirst")
 assert(first=="Doorway" or first=="Ceiling","no haunt choice")
 -- 1. By itself
 waitFor("town event of its own",function() return d.count.events>0 end,45)
 waitFor("client event",function() return heard>0 end)
 assert(now()-night:GetAttribute("ScareAt")<4 and d.scareAt>0,"ScareAt")
 table.insert(checks,"timer: "..night:GetAttribute("LastEvent"))
 -- From here on only what the test puts in the queue.
 local function idle() d.eventAt,d.sightAt=math.huge,math.huge table.clear(d.events) table.clear(d.sights) d.after=nil d.hushUntil=0 end
 idle()
 H.ai:rest(now(),999)
 local function stage(kind,ticket)
  waitFor("rest",function() return token:GetAttribute("Mode")=="Quiet" and not H.ai.drifting end,40)
  H.ai:rest(now(),999)
  d.quiet=0 d.scareAt=-math.huge d.lastEvent=-math.huge
  night:SetAttribute("ScareAt",0)
  d.hand={{kind=kind,turns=9}}
  ticket.at=now()-60
  local n=d.count.events
  table.insert(d.events,ticket)
  return function() return d.count.events>n end
 end
 -- 2. A lure he was too busy for keeps its sound and leaves him alone; the other kind draws him.
 local before=night:GetAttribute("LureTime")
 waitFor("deaf event",stage("Dog",{}),6)
 assert(night:GetAttribute("LastEvent")=="Dog" and night:GetAttribute("LureTime")==before,"it drew him")
 waitFor("lure",stage("Dog",{heard=true}),6)
 assert(night:GetAttribute("LureTime")~=before and now()-night:GetAttribute("LureTime")<3,"it didn't draw him")
 waitFor("him to hear it",function() return H.ai.lureSeen==night:GetAttribute("LureTime") end,4)
 table.insert(checks,"lures")
 -- 3. Encounters through the same hook
 waitFor("rest",function() return token:GetAttribute("Mode")=="Quiet" and not H.ai.drifting end,40)
 H.ai:rest(now(),999)
 p:SetAttribute("Walkie",true) -- Static always fits
 d.scareAt=-math.huge night:SetAttribute("ScareAt",0)
 local lure=night:GetAttribute("LureTime")
 table.insert(d.sights,{at=now()-60})
 waitFor("encounter",function() return d.count.sights>0 end,12)
 assert(night:GetAttribute("LastEncounterAt") and night:GetAttribute("LureTime")==lure and #d.sights==0,"encounter lured him")
 table.insert(checks,"encounter: "..night:GetAttribute("LastEncounter"))
 -- 4. Silence, then the scare
 d.silence=1 d.nextHush=0
 local followed=stage("Crows",{})
 waitFor("silence",function() return (night:GetAttribute("Hush") or 0)>now() end,6)
 d.after.empty=false
 waitFor("mute",function() return volume<.01 end,3)
 assert(not followed(),"staged during the silence")
 waitFor("sound back",function() return volume>.99 end,7)
 waitFor("the scare after it",followed,5)
 assert(night:GetAttribute("Hush")==0,"Hush left set")
 -- and one with nothing after it
 d.nextHush=0
 followed=stage("Crows",{})
 waitFor("second silence",function() return (night:GetAttribute("Hush") or 0)>now() end,6)
 d.after.empty=true
 waitFor("mute",function() return volume<.01 end,3)
 -- Silent Night begins inside it: ours ends, the town stays silent until the event is over
 night:SetAttribute("RegionEvent","Silent Night")
 waitFor("hand-over",function() return night:GetAttribute("Hush")==0 end,2)
 task.wait(6)
 assert(volume<.01,"we ended Silent Night")
 night:SetAttribute("RegionEvent","")
 waitFor("sound after Silent Night",function() return volume>.99 end,2)
 assert(not followed(),"something followed")
 idle() d.silence=0
 -- he shows himself during one
 night:SetAttribute("Hush",now()+4)
 d.hushUntil=now()+4
 waitFor("mute",function() return volume<.01 end,3)
 token:SetAttribute("Mode","Hunt")
 waitFor("sound back for him",function() return volume>.99 end,1.5)
 table.insert(checks,"silence and restore")
 -- 5. Chase, relief, catch
 waitFor("Quiet",function() return (night:GetAttribute("Quiet") or 0)>now()+10 end,2)
 local n=d.count.events
 table.insert(d.events,{at=now()-60})
 task.wait(3)
 assert(token:GetAttribute("Mode")=="Hunt" and d.wave=="Peak" and d.count.events==n,"an event in a chase")
 H.ai:rest(now(),999)
 task.wait(3)
 assert(d.wave=="Relief" and d.count.events==n and night:GetAttribute("Quiet")>now(),"no relief")
 idle()
 d.quiet=0
 waitFor("hold to end",function() return night:GetAttribute("Quiet")==0 end,2)
 H.crew[p].safe=0
 H.catch(p)
 waitFor("relief after a catch",function() return night:GetAttribute("Quiet")>now() and d.struggle>.4 end,3)
 waitFor("back up",function() return p:GetAttribute("Status")=="Playing" end,12)
 H.crew[p].safe=now()+999
 table.insert(checks,"chase, relief, catch")
 -- 6. Off: the plain timers, and nothing left behind
 Config.Director.Enabled=false
 p:SetAttribute("DoubleWanted",now())
 waitFor("off switch",function() return Director.live==nil and night:GetAttribute("Quiet")==0 and night:GetAttribute("Hush")==0
  and night:GetAttribute("HauntFirst")==nil and p:GetAttribute("DoubleWanted")==nil end,2)
 n=heard
 waitFor("plain event",function() return heard>n end,12)
 table.insert(checks,"off")
 -- 7. Never in Hunter mode, and gone after the night
 Config.Director.Enabled=true
 night:SetAttribute("Ends",now())
 waitFor("lobby",function() return night:GetAttribute("Phase")=="Lobby" end,25)
 task.wait(.5)
 assert(Director.live==nil and volume>.99 and night:GetAttribute("Quiet")==0,"left over in the lobby")
 table.insert(checks,"cleanup")
 assert(#errors==0,table.concat(errors,"; "))
end)
finish(ok and "OK" or "FAIL "..tostring(problem).." "..table.concat(errors,"; "))
]=]
runner.Parent=game.ServerScriptService
print("X_DIRECTOR",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_director"))
