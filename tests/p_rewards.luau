-- Tickets, levels, challenges, gear and saving. One file, two ways to run it:
--   tools\lune.exe run tests\p_rewards.luau     the rules, Progress and Rewards.server against a stand-in engine and store
--   in Studio, like the other tests             kiosks, panel, gear on bodies and the payout card with two real clients
-- The Studio half needs a place with Lobby.Wardrobe / Lobby.Records and ReplicatedStorage.PolishArt. It never touches
-- the real DataStore after its first step: it swaps in a store that lives in memory.
if not game then
 local fs=require("@lune/fs")
 local luau=require("@lune/luau")
 local serde=require("@lune/serde")
 local R=luau.load(fs.readFile("src/shared/Rewards.luau"))()
 local progressSource=fs.readFile("src/server/Progress.luau")
 local serverSource=fs.readFile("src/server/Rewards.server.luau")
 local passed=0
 local function check(ok,what) if not ok then error("FAILED: "..tostring(what),2) end passed+=1 end
 local function same(a,b)
  if type(a)~="table" or type(b)~="table" then return a==b end
  for k,v in a do if not same(v,b[k]) then return false end end
  for k in b do if a[k]==nil then return false end end
  return true
 end
 -- A copy like the DataStore makes, which refuses what a DataStore refuses.
 local function stored(v,path)
  path=path or "record"
  if type(v)=="table" then
   local out,array=({}::any),#v
   for k,x in v do
    assert(type(k)=="string" or (type(k)=="number" and k>=1 and k<=array and k%1==0),path..": mixed or sparse table")
    assert(type(k)=="string" or next(v)==1,path..": mixed table")
    out[k]=stored(x,path.."."..k)
   end
   return out
  end
  assert(v==nil or type(v)=="string" or type(v)=="boolean" or (type(v)=="number" and v==v and math.abs(v)<math.huge),path..": can't be saved")
  return v
 end

 -- 1. Rules
 do
  local last=0
  for xp=0,60000,37 do
   local n,into,need=R.level(xp)
   check(n>=last and n<=R.MaxLevel and (need==0 and n==R.MaxLevel or into<need),"level at "..xp)
   last=n
  end
  check(last==R.MaxLevel,"the top level can't be reached")
  local ids={}
  for _,o in R.Items do
   check(not ids[o.Id] and o.Style>=1 and (o.Style<=3 and o.Cost>0 or o.Style==4 and o.Weekly and o.Cost==0),"item "..o.Id)
   ids[o.Id]=true
  end
  check(#R.Items==12,"twelve items")
  for day=0,420 do
   local seen={}
   for _,c in R.challenges(day) do
    check(not seen[c.Id] and c.Goal>0 and c.Tickets>0 and table.find(R.Stats,c.Stat),"challenge "..c.Id)
    seen[c.Id]=true
   end
  end
  -- Cleaning is stable and survives rubbish.
  for _,bad in {false,{},{Tickets=-5,XP=0/0,Owned="x",Equip={Torch=4},Daily=7,Stats={Nights="9"},Ach={Solo="yes"},Last={Lines={5,{Name=3,Value="x"}}}},
   {Tickets=math.huge,Owned={Pack1=true,[1]=true},Equip={Pack="Pack1",Torch="Torch3"}}} do
   local r=R.normal(bad or nil,3,1)
   check(same(r,R.normal(r,99,99)),"normal is not stable")
   stored(r)
   for _,s in R.Slots do check(R.style(r,s.Id)>=0,"style") end
   check(R.style(r,"Torch")==0,"a torch that isn't owned is worn")
  end
  check(R.normal(nil,5,2).XP==680 and R.normal({},5,2).XP==0,"starting level of an old player")
  -- Pay
  local function night(s,c)
   local summary={role="Survivor",outcome="Missed",boxes=0,relays=0,rescues=0,keys=0,caught=0,takes=0,survived=300}
   for k,v in s or {} do summary[k]=v end
   local round={day=20000,time=20000*86400,mode="Classic",difficulty="Normal",roster=2,escaped=1}
   for k,v in c or {} do round[k]=v end
   return R.describe(summary,round)
  end
  local function total(s,c) local _,t=R.pay(night(s,c)) return t end
  check(total({survived=30})==0,"standing around for 30 s pays")
  check(total({survived=30,boxes=1})==14,"a short night with one box: "..total({survived=30,boxes=1}))
  check(total({survived=30},{field=25})==33,"exploration pays its tickets")
  check(total({boxes=1e9,relays=1e9,rescues=1e9,keys=1e9,survived=1e9},{field=1e9})==8+30+30+48+20+40+12,"caps")
  check(total({outcome="Escaped"})==8+35+10+5,"clean escape")
  check(total({outcome="Escaped"},{difficulty="Nightmare"})==58+29,"nightmare")
  check(total({role="Keeper",takes=2,boxes=5},{escaped=0})==8+16+25+5,"the Night Caller")
  check(total({role="Keeper",takes=0},{escaped=0})==13,"an idle Night Caller")
  R.night(R.normal(nil),R.describe(nil,nil))
  R.night(R.normal(nil),R.describe({outcome={},survived="x",boxes=-4,caught=0/0},{left=0/0,roster="a",field=-9,day={}}))
  -- Each achievement by its own night, only by escaping, and only once
  local nights={Untouched=night({outcome="Escaped"},{difficulty="Nightmare"}),Solo=night({outcome="Escaped",caught=2},{difficulty="Nightmare",roster=1}),
   LastSeat=night({outcome="Escaped",caught=1,survived=900},{roster=4}),LastSecond=night({outcome="Escaped",caught=1,survived=900},{left=9.5}),
   Express=night({outcome="Escaped",caught=1,survived=420}),Hunted=night({outcome="Escaped",survived=900},{mode="Hunter",roster=5}),
   Everyone=night({outcome="Escaped",caught=1,survived=900},{difficulty="Nightmare",roster=3,escaped=3}),
   Fumes=night({outcome="Escaped",caught=1,survived=900},{difficulty="Nightmare",modifier="DeadBatteries"}),
   Medic=night({outcome="Escaped",caught=1,rescues=3,survived=900})}
  for id,n in nights do
   local r=R.normal(nil)
   local report=R.night(r,n)
   check(table.find(report.ach,id),"no "..id)
   check(R.titleOpen(r,id),"no title for "..id)
   check(not table.find(R.night(r,n).ach,id),id.." twice")
   local lost=table.clone(n)
   lost.outcome="Taken"
   check(#R.night(R.normal(nil),lost).ach==0,id.." without escaping")
  end
  local r=R.normal(nil)
  local plain=night({outcome="Escaped",caught=1,survived=900})
  for i=1,5 do
   local got=table.find(R.night(r,plain).ach,"Streak")~=nil
   check(got==(i==5),"streak after "..i)
   R.night(r,night({role="Keeper",takes=1}))
  end
  R.night(r,night())
  check(r.Stats.Streak==0 and r.Stats.BestStreak==5,"streak ends")
  -- The report adds up, and the balance with it
  r=R.normal(nil)
  for i=1,60 do
   local before,xp=r.Tickets,r.XP
   local report=R.night(r,night({outcome=i%3==0 and "Taken" or "Escaped",boxes=i%4,relays=i%2,keys=i%3},{day=20000+i//4}))
   local sum=0
   for _,l in report.lines do sum+=l.Value end
   check(sum==report.total and r.Tickets==before+sum and report.balance==r.Tickets,"lines don't add up")
   check(report.before==xp and report.after==r.XP and r.XP==xp+report.xp and report.to==R.level(r.XP),"experience doesn't add up")
   stored(r)
  end
  -- Challenges: paid once, empty the next day, a late night from yesterday changes nothing
  r=R.normal(nil)
  local paidFor={}
  for _=1,12 do
   for _,id in R.night(r,night({outcome="Escaped",boxes=5,relays=3,keys=4,survived=900},{difficulty="Nightmare"})).daily do
    check(not paidFor[id],id.." paid twice")
    paidFor[id]=true
   end
  end
  for _,c in R.today(r,20000) do check(c.Done and paidFor[c.Id],c.Id.." can't be finished") end
  for _,c in R.today(r,20001) do check(not c.Done and c.Have==0,"yesterday's progress") end
  R.night(r,night({boxes=1},{day=20001}))
  local day=r.Daily.Day
  R.night(r,night({boxes=1},{day=20000}))
  check(day==20001 and r.Daily.Day==20001,"the day went back")
  -- Shop
  r=R.normal({Tickets=300,XP=0})
  check(not R.buy(r,"Torch2") and not R.buy(r,"Nope") and not R.buy(r,nil) and not R.buy(r,{}) and r.Tickets==300,"bad purchase")
  check(R.buy(r,"Pack1") and r.Tickets==160 and R.style(r,"Pack")==1,"purchase")
  check(not R.buy(r,"Pack1") and not R.buy(r,"Coat1") and r.Tickets==160,"twice, or too expensive")
  check(not R.equip(r,"Torch","Pack1") and not R.equip(r,"Coat","Coat1") and not R.equip(r,"Owned","") and not R.equip(r,"Title","Legend"),"bad equip")
  check(R.equip(r,"Pack","") and R.style(r,"Pack")==0 and R.equip(r,"Title","Arrival") and R.title(r)=="New Arrival","equip")
 end

 -- 2. A stand-in engine: one clock for all servers
 local Epoch=20000*86400+3600
 local clock,queue,serial=0,{},0
 local function start(f,...)
  local co=type(f)=="thread" and f or coroutine.create(f)
  local ok,err=coroutine.resume(co,...)
  if not ok then error(tostring(err).."\n"..debug.traceback(co),0) end
  return co
 end
 local function at(seconds,f,...)
  serial+=1
  table.insert(queue,{t=clock+(seconds or 0),n=serial,f=f,args={...}})
 end
 local fakeTask={spawn=start,defer=function(f,...) at(0,f,...) end,delay=function(s,f,...) at(s,f,...) end,
  wait=function(s) at(math.max(s or 0,.01),coroutine.running()) coroutine.yield() return s end}
 local function run(seconds)
  local stop=clock+seconds
  while true do
   local first=nil
   for i,e in queue do
    if e.t<=stop and (not first or e.t<queue[first].t or (e.t==queue[first].t and e.n<queue[first].n)) then first=i end
   end
   if not first then break end
   local e=table.remove(queue,first)
   clock=math.max(clock,e.t)
   start(e.f,unpack(e.args))
  end
  clock=stop
 end
 -- Call something that yields and wait for the answer.
 local function ask(f,...)
  local args,out={...},nil
  start(function() out={f(unpack(args))} end)
  for _=1,400 do if out then return unpack(out) end run(.1) end
  error("no answer",2)
 end
 local function signal()
  local s={list={}}
  function s:Connect(f) table.insert(self.list,f) end
  function s:Fire(...) for _,f in table.clone(self.list) do start(f,...) end end
  return s
 end
 local methods={}
 local meta={__index=function(self,k)
  if methods[k] then return methods[k] end
  for _,c in rawget(self,"kids") do if c.Name==k then return c end end
  return nil
 end,__newindex=function(self,k,v)
  rawset(self,k,v)
  if k=="Parent" and v and v.kids then table.insert(v.kids,self) end
 end}
 local function inst(name,parent,props)
  local o=setmetatable({Name=name,kids={},attrs={},signals={}},meta)
  for k,v in props or {} do rawset(o,k,v) end
  if parent then (o::any).Parent=parent end
  return o
 end
 function methods:GetAttribute(k) return self.attrs[k] end
 function methods:SetAttribute(k,v)
  if self.attrs[k]==v then return end
  self.attrs[k]=v
  if self.signals[k] then self.signals[k]:Fire() end
 end
 function methods:GetAttributeChangedSignal(k)
  self.signals[k]=self.signals[k] or signal()
  return self.signals[k]
 end
 function methods:FindFirstChild(name)
  for _,c in self.kids do if c.Name==name then return c end end
  return nil
 end
 function methods:WaitForChild(name) return self:FindFirstChild(name) or error("infinite yield on "..name) end

 local function newStore()
  local s={data={},gets=0,updates=0,lag=.2}
  function s.GetAsync(_,key)
   s.gets+=1
   if s.lag>0 then fakeTask.wait(s.lag) end
   if s.failGet then error("503") end
   return stored(s.data[key])
  end
  function s.UpdateAsync(_,key,f)
   s.updates+=1
   if s.lag>0 then fakeTask.wait(s.lag) end
   if s.failUpdate then error("503") end
   if s.twice then f(stored(s.data[key])) end -- the real one repeats the function when someone else saved first
   local new=f(stored(s.data[key]))
   if new~=nil then s.data[key]=stored(new) end
   if s.lostAck then s.lostAck=false error("502 but it was saved") end
   return new
  end
  return s
 end
 -- One server. store nil = no DataStore in this session.
 local function server(store)
  local w={warned=0,sent={}}
  local storage,sss=inst("ReplicatedStorage"),inst("ServerScriptService")
  w.night=inst("Night",storage)
  w.night.attrs={Phase="Lobby",Round=0,Mode="Classic",Difficulty="Normal",Roster=2,Escaped=0,ClimaxEnd=0}
  inst("Config",storage,{value={DataStoreName="test",Badges={},TorchColors={{id="Warm",hex="ffffff",escapes=0},{id="Moon",hex="cfe3ff",escapes=1}}}})
  inst("Rewards",storage,{value=R})
  local hook={}
  inst("Hook",sss,{value=hook})
  local players=inst("Players",nil,{PlayerAdded=signal(),PlayerRemoving=signal(),list={}})
  function players.GetPlayers() return table.clone(players.list) end
  local guid=0
  local services={Players=players,ReplicatedStorage=storage,RunService={IsStudio=function() return true end},
   HttpService={GenerateGUID=function() guid+=1 return tostring(w).."-"..guid end,JSONDecode=function(_,t) return serde.decode("json",t) end},
   DataStoreService={GetDataStore=function() return store or error("not published") end}}
  local space=inst("Workspace")
  rawset(space,"GetServerTimeNow",function() return clock end)
  space.attrs.LastBusTest=true
  local env={game={GetService=function(_,s) return services[s] or error("service "..s) end,BindToClose=function(_,f) w.close=f end},
   workspace=space,task=fakeTask,os={time=function() return Epoch+clock//1 end,clock=function() return clock end},
   require=function(m) return m.value end,warn=function() w.warned+=1 end,script=inst("Script",sss),
   Instance={new=function(class)
    local o=inst(class)
    if class=="RemoteEvent" then rawset(o,"FireClient",function(_,p,kind,data) table.insert(w.sent,{p=p,kind=kind,data=stored(data)}) end) end
    return o
   end}}
  local P=luau.load(progressSource,{environment=env,injectGlobals=true})()
  inst("Progress",sss,{value=P})
  w.P=P
  start(luau.load(serverSource,{environment=env,injectGlobals=true}))
  w.api=hook.Rewards
  function w.call(p,...) return ask(w.night.RewardsCall.OnServerInvoke,p,...) end
  function w.join(id)
   local p=inst("P"..id,nil,{UserId=id,CharacterAdded=signal(),CharacterAppearanceLoaded=signal()})
   p.Parent=players
   p.attrs.InDepot=true
   table.insert(players.list,p)
   players.PlayerAdded:Fire(p)
   start(P.load,p)
   return p
  end
  function w.leave(p)
   table.remove(players.list,table.find(players.list,p))
   rawset(p,"Parent",nil)
   players.PlayerRemoving:Fire(p)
  end
  function w.count(p,kind) local n,last=0,nil for _,s in w.sent do if s.p==p and s.kind==kind then n+=1 last=s.data end end return n,last end
  -- Play a night: group = {[player]=summary fields}. `field` is FieldBonus.
  function w.play(group,attrs)
   local id=w.night:GetAttribute("Round")+1
   w.night:SetAttribute("Round",id)
   for k,v in attrs or {} do w.night:SetAttribute(k,v) end
   for p in group do p:SetAttribute("InDepot",nil) p:SetAttribute("NightSummary",nil) end
   w.night:SetAttribute("OpeningAt",clock)
   w.night:SetAttribute("Phase","Night")
   run(1)
   for p,s in group do
    local d={role="Survivor",outcome="Missed",boxes=0,relays=0,rescues=0,keys=0,caught=1,takes=0,survived=600,tip="t"}
    for k,v in s do d[k]=v end
    p:SetAttribute("FieldBonus",s.field or 0)
    p:SetAttribute("NightSummary",(serde.encode("json",d)))
   end
   w.night:SetAttribute("Modifier",nil)
   w.night:SetAttribute("OpeningAt",nil)
   w.night:SetAttribute("Phase","Results")
   run(2)
   for p in group do p:SetAttribute("InDepot",true) end
   w.night:SetAttribute("Phase","Lobby")
  end
  return w
 end
 local function rec(store,id) return store.data["p_"..id] end

 -- 3. An ordinary visit, twice
 do
  local store=newStore()
  store.twice=true
  local w=server(store)
  local p,watcher=w.join(1),w.join(2)
  run(1)
  check(w.P.ready(p) and p:GetAttribute("Tickets")==0 and p:GetAttribute("SurvivorLevel")==1 and p:GetAttribute("TorchStyle")==0,"new player")
  check(rec(store,1)==nil,"looking around saved something")
  w.P.add(p,"TotalEscapes")
  w.play({[p]={outcome="Escaped",boxes=2,field=25}})
  local n,report=w.count(p,"Payout")
  check(n==1 and report.saved and report.outcome=="Escaped","one payout")
  check(p:GetAttribute("Tickets")==report.total and rec(store,1).Rewards.Tickets==report.total and rec(store,1).TotalEscapes==1,"paid and saved")
  check(w.count(watcher,"Payout")==0 and watcher:GetAttribute("Tickets")==0,"someone in the depot was paid")
  -- The same summary again, in the same round
  local text=p:GetAttribute("NightSummary")
  p:SetAttribute("NightSummary",nil) p:SetAttribute("NightSummary",text)
  run(1)
  check(w.count(p,"Payout")==1 and p:GetAttribute("Tickets")==report.total,"paid twice for one round")
  p:SetAttribute("NightSummary","not json") run(1)
  w.play({[p]={outcome="Escaped"}})
  check(w.count(p,"Payout")==2 and rec(store,1).Rewards.Stats.Nights==2,"second night")
  -- Settings are saved on leaving
  w.P.setting(p,"Brightness",.8) w.P.setting(p,"SeenGuide",true)
  check(w.P.dirty[p] and p:GetAttribute("Brightness")==.8,"setting")
  local before=stored(rec(store,1).Rewards)
  w.leave(p)
  run(2)
  check(rec(store,1).Brightness==.8 and rec(store,1).SeenGuide==true and same(before,rec(store,1).Rewards),"settings on leaving")
  check(w.P.data[p]==nil and w.P.dirty[p]==nil,"left something behind")
  local again=server(store)
  local q=again.join(1)
  run(1)
  check(q:GetAttribute("Tickets")==before.Tickets and q:GetAttribute("Brightness")==.8,"the next visit")
 end

 -- 4. Saves that go wrong
 do
  local old={TotalEscapes=7,TotalRescues=1,Torch="Moon",Skin="Neon",Future={a=1},Rewards=R.normal({Tickets=500,XP=900,Owned={Coat1=true},Equip={Coat="Coat1"}})}
  -- A failed load must not overwrite, and must not sell.
  local store=newStore()
  store.data.p_1=stored(old)
  store.failGet,store.failUpdate=true,true
  local w=server(store)
  local p=w.join(1)
  run(1)
  check(not w.P.ready(p) and p:GetAttribute("Tickets")==0,"ready after a failed load")
  local ok,why=w.call(p,"Buy","Torch1")
  check(ok==false and #why>0,"sold without a save")
  w.play({[p]={boxes=2}})
  w.P.setting(p,"Captions",true)
  run(20)
  check(same(rec(store,1),old),"a failed load overwrote the save")
  store.failUpdate=false -- saving comes back first
  run(70)
  local r=rec(store,1)
  local earned=r.Rewards.Tickets-500
  check(earned>0 and r.TotalEscapes==7 and r.Future.a==1 and r.Skin=="Neon" and r.Captions==true,"merged into the real save")
  check(w.P.ready(p) and p:GetAttribute("Tickets")==500+earned and p:GetAttribute("CoatStyle")==1,"the real save shows up")
  check(r.Rewards.Stats.Nights==1,"night counted once")
  -- Loading comes back by itself
  store=newStore()
  store.data.p_1=stored(old)
  store.failGet=true
  w=server(store)
  p=w.join(1)
  run(3)
  store.failGet=false
  run(30)
  check(w.P.ready(p) and p:GetAttribute("Tickets")==500 and store.updates==0,"load is retried")
  -- Saved, but the answer got lost
  store.lostAck=true
  w.play({[p]={boxes=2}})
  local once=rec(store,1).Rewards.Tickets
  check(once>500 and w.P.failures>0,"lost answer")
  run(70)
  check(rec(store,1).Rewards.Tickets==once and p:GetAttribute("Tickets")==once and not w.P.dirty[p],"counted twice after a lost answer")
  -- The same with a purchase
  store.lostAck=true
  ok=w.call(p,"Buy","Torch1")
  run(70)
  check(ok and rec(store,1).Rewards.Tickets==once-90 and p:GetAttribute("Tickets")==once-90 and p:GetAttribute("TorchStyle")==1,"purchase after a lost answer")
  -- An outage right up to the end of the visit, over before the server gives up
  store.failUpdate=true
  w.play({[p]={boxes=1}})
  local shown=p:GetAttribute("Tickets")
  w.leave(p)
  run(2)
  store.failUpdate=false
  run(15)
  check(rec(store,1).Rewards.Tickets==shown,"lost on leaving")
  -- Shutdown
  p=w.join(1)
  run(1)
  w.P.setting(p,"Brightness",.1)
  start(w.close)
  run(5)
  check(rec(store,1).Brightness==.1,"lost on shutdown")
 end

 -- 5. Purchases against the real balance
 do
  local store=newStore()
  store.data.p_1=stored({Rewards=R.normal({Tickets=150,XP=0})})
  local a,b=server(store),server(store)
  local p,q=a.join(1),b.join(1)
  run(1)
  check(a.call(p,"Buy","Pack1")==true and p:GetAttribute("Tickets")==10 and p:GetAttribute("PackStyle")==1,"purchase")
  local _,s=a.count(p,"State")
  run(.1)
  _,s=a.count(p,"State")
  check(s.tickets==10 and s.owned.Pack1 and s.equip.Pack=="Pack1","the panel was not told")
  check(q:GetAttribute("Tickets")==150,"stale view expected")
  local ok=b.call(q,"Buy","Torch1")
  check(ok==false and rec(store,1).Rewards.Tickets==10 and not rec(store,1).Rewards.Owned.Torch1 and q:GetAttribute("Tickets")==10,"bought with spent tickets")
  -- Twice at once
  store.data.p_3=stored({Rewards=R.normal({Tickets=1000,XP=0})})
  local t=a.join(3)
  run(1)
  local answers={}
  for _=1,2 do start(function() table.insert(answers,(a.P.buy(t,"Pack1"))) end) end
  run(3)
  check(#answers==2 and answers[1]~=answers[2] and rec(store,3).Rewards.Tickets==860,"a double press")
  check(a.call(t,"Equip","Pack","")==true and t:GetAttribute("PackStyle")==0,"take it off")
  run(1)
  check(a.call(t,"Equip","Pack","Pack1")==true,"put it on")
  run(5)
  check(rec(store,3).Rewards.Equip.Pack=="Pack1" and rec(store,3).Rewards.Tickets==860,"gear choice saved")
  -- A slow store: tickets earned while a purchase is on its way
  store.lag=2
  start(function() a.P.buy(t,"Torch1") end)
  run(.5)
  a.play({[t]={boxes=1}})
  run(10)
  local r=rec(store,3).Rewards
  check(r.Owned.Torch1 and r.Tickets==860-90+r.Earned and t:GetAttribute("Tickets")==r.Tickets,"earned during a purchase")
 end

 -- 6. What clients may ask
 do
  local store=newStore()
  store.data.p_1=stored({Rewards=R.normal({Tickets=5000,XP=5000})})
  local w=server(store)
  local p=w.join(1)
  run(1)
  for _,bad in {{},{"Buy"},{"Buy",{}},{"Buy",0/0},{"Buy","Pack9"},{"Equip"},{"Equip","Pack",5},{"Equip",{},""},{"Equip","Tickets",""},{"Equip","Pack","Pack2"},
   {"Equip","Title","Legend"},{"Pay",999},{5,5}} do
   run(1)
   local ok=w.call(p,bad[1],bad[2],bad[3])
   check(ok==false,"accepted "..tostring(bad[1]).." "..tostring(bad[2]))
  end
  check(p:GetAttribute("Tickets")==5000 and store.updates==0,"a bad request changed something")
  run(1)
  p:SetAttribute("InDepot",nil)
  check(w.call(p,"Buy","Pack1")==false,"bought during a night")
  p:SetAttribute("InDepot",true) p:SetAttribute("Departing",true)
  check(w.call(p,"Buy","Pack1")==false,"bought while leaving")
  p:SetAttribute("Departing",nil)
  store.lag=0
  check(w.call(p,"Buy","Pack1")==true and w.call(p,"Buy","Pack2")==false,"requests in a burst")
  local s=w.call(p,"State")
  check(type(s)=="table" and s.tickets==4860 and #s.daily==3 and s.ready,"state")
  check(w.call(p,"State")==nil,"state in a burst")
 end

 -- 7. Old players, no DataStore, midnight, the last seconds
 do
  local store=newStore()
  store.data.p_1={TotalEscapes=5,TotalRescues=2,Torch="Moon",Skin="",Brightness=.3,ReduceFlicker=true,Captions=true}
  local w=server(store)
  local p=w.join(1)
  run(1)
  check(p:GetAttribute("SurvivorLevel")==R.level(680) and p:GetAttribute("Torch")=="cfe3ff" and p:GetAttribute("ReduceFlicker")==true,"old save")
  w.P.add(p,"TotalEscapes") run(1)
  w.P.add(p,"TotalEscapes") run(1)
  check(rec(store,1).Rewards.XP==680 and rec(store,1).TotalEscapes==7,"starting level given again")
  -- Boarding 5 s before the bus left (survived counts from the start of the night)
  w.play({[p]={outcome="Escaped",survived=895}},{ClimaxEnd=clock+900,Roster=1})
  check(rec(store,1).Rewards.Ach.LastSecond,"last seconds")
  -- Midnight
  w.play({[p]={boxes=1}})
  local pushes=w.count(p,"State")
  run(86400-(Epoch+clock)%86400+20)
  local more,s=w.count(p,"State")
  check(more==pushes+1 and s.day==20001,"midnight")
  for _,c in s.daily do check(c.Have==0 and not c.Done,"new challenges") end
  -- Without a DataStore the session still works
  local off=server(nil)
  local q=off.join(1)
  run(1)
  off.play({[q]={outcome="Escaped",boxes=5,relays=3,keys=4,survived=900}})
  off.play({[q]={outcome="Escaped",boxes=5,relays=3,keys=4,survived=900}})
  check(off.P.ready(q) and q:GetAttribute("Tickets")>140 and off.call(q,"Buy","Pack1")==true and q:GetAttribute("PackStyle")==1,"offline session")
  check(select(2,off.count(q,"State")).keeps==false,"should say it isn't saved")
 end
 -- Journal discoveries merge with a second server's work. Replaying the same
 -- operation cannot reset a second level or pay another weekly bonus.
 do
  local store=newStore()
  store.data.p_901={Rewards={XP=60000,Tickets=310,Owned={Pack1=true},Equip={Pack="Pack1",Title="Legend"}}}
  local a,b=server(store),server(store)
  local p,q=a.join(901),b.join(901)
  run(1)
  check(not a.call(p,"Gesture","Shiver"),"locked shiver")
  check(a.P.discover(p,"Tape1") and not a.P.discover(p,"Tape1") and not a.P.discover(p,"Release"),"validated discovery")
  check(b.P.discover(q,"Peek"),"observed")
  run(.4)
  check(a.call(p,"Gesture","Shiver") and p:GetAttribute("Gesture")=="Shiver","unlocked shiver")
  run(.4)
  check(a.call(p,"Prestige",0),"prestige 1")
  check(not b.call(q,"Prestige",0),"prestige twice on a stale balance")
  check(q:GetAttribute("Prestige")==1 and q:GetAttribute("SurvivorLevel")==1 and q:GetAttribute("TapeCount")==1,"new rank")
  check(q:GetAttribute("PackStyle")==1 and q:GetAttribute("Tickets")==310 and q:GetAttribute("Title")=="The One Who Waited","previous gear and title")
  run(3)
  check(a.call(p,"Gesture","Salute"),"earned salute")
  run(.4)
  check(a.call(p,"Weekly",true),"weekly on")
  local week=a.P.data[p].Rewards.Weekly
  local item=R.contract(week).Item
  run(.4)
  check(not a.call(p,"Buy",item),"weekly gear can't be purchased")
  p:SetAttribute("ArchiveEnding","Truth")
  a.play({[p]={outcome="Escaped",survived=350,caught=0}})
  local r=rec(store,901).Rewards
  check(r.Archive.Tape1 and r.Archive.Peek and r.Archive.Truth and R.titleOpen(r,"Witness"),"merged journal")
  check(r.Completed==week and r.Owned[item],"weekly paid")
  check(not a.call(p,"Weekly",true),"completed contract declined")
  a.play({[p]={outcome="Escaped",survived=350,caught=0}})
  check(not select(2,a.count(p,"Payout")).weekly,"weekly paid twice")
  a.leave(p)
  run(1)
  local c=server(store)
  local again=c.join(901)
  run(1)
  local state=c.call(again,"State")
  check(state.archive.Truth and state.archive.Peek and state.completed==week and state.prestige==1,"later visit")
 end
 print("PASS: rewards, "..passed.." checks")
 return
end

-- Studio ---------------------------------------------------------------------------------------------------------
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",9) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent")
remote.Name="RewardsReport"
remote.Parent=game.ReplicatedStorage
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local remote=game.ReplicatedStorage.RewardsReport
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(210,function() finish("timeout") end)
local seen,replies={},{}
remote.OnServerEvent:Connect(function(p,kind,s) if kind=="Reply" then replies[p]=s else seen[p]=s end end)
local function dump(t)
 local out={}
 for k,v in t or {} do table.insert(out,k.."="..tostring(v)) end
 table.sort(out)
 return table.concat(out," ")
end
local function until_(what,f,limit,p)
 local t=os.clock()+(limit or 6)
 repeat if f() then return end task.wait(.1) until os.clock()>t
 error(what..(p and "  ["..dump(seen[p]).."]" or ""),0)
end
local function tell(p,...)
 replies[p]=nil
 remote:FireClient(p,...)
 until_("client did not answer "..tostring((...)),function() return replies[p]~=nil end,15)
 return replies[p]
end
-- Buy or Equip from the client. Rewards.server takes one change per player every .15 s, so leave a gap after the last
-- answer. "One moment" is never the answer a check is after: a refusal has to be about the request itself.
local changed={}
local function change(p,...)
 while os.clock()-(changed[p] or -1)<.25 do task.wait() end
 local r=tell(p,"Call",...)
 changed[p]=os.clock()
 assert(not tostring(r.text):find("One moment",1,true),"asked too fast: "..table.concat({...}," "))
 return r
end
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local night,town,now,P=H.night,H.town,H.now,H.Progress
 local lobby=town.Lobby
 assert(lobby:FindFirstChild("Wardrobe") and lobby:FindFirstChild("Records"),"kiosks are missing")
 local art=game.ReplicatedStorage:FindFirstChild("PolishArt")
 for _,name in {"Torch0","Torch1","Torch2","Torch3","Pack1","Pack2","Pack3","Coat1","Coat2","Coat3"} do
  assert(art and art:FindFirstChild(name) and art[name]:IsA("Model"),"PolishArt."..name)
 end
 until_("players in the depot",function()
  local list=Players:GetPlayers()
  return #list>=2 and list[1]:GetAttribute("InDepot") and list[2]:GetAttribute("InDepot")
 end,40)
 local a,b=unpack(Players:GetPlayers())
 -- From here on everything is saved in this table.
 local data={}
 for _,p in {a,b} do data["p_"..p.UserId]={Rewards={Tickets=1000,XP=2000}} end
 P.store={GetAsync=function(_,k) return data[k] end,UpdateAsync=function(_,k,f) local v=f(data[k]) if v then data[k]=v end return v end}
 for _,p in {a,b} do
  P.setting(p,"Brightness",(P.data[p].Brightness or .5)>.4 and .3 or .6)
  assert(P.save(p) and p:GetAttribute("Tickets")==1000,"memory store: "..tostring(p:GetAttribute("Tickets")))
 end
 for _,p in {a,b} do until_("client scripts not ready",function() return seen[p] and seen[p].missing=="" end,40,p) end
 until_("chip",function() return seen[a] and seen[a].chip and seen[a].prompts==2 end,20,a)
 assert(seen[a].chipOverlap=="","the chip covers "..seen[a].chipOverlap)
 table.insert(checks,"depot chip, prompts on")
 -- 1. Kiosks
 local function stand(p,part)
  local r=p.Character.HumanoidRootPart
  r.Anchored=true
  local pos=part.Position+part.CFrame.LookVector*-4
  local floor=H.ground(pos,.5,20)
  pos=Vector3.new(pos.X,(floor and floor.Y or pos.Y-4)+3,pos.Z)
  r.CFrame=CFrame.lookAt(pos,Vector3.new(part.Position.X,pos.Y,part.Position.Z))
 end
 -- Step up to it, look at it and hold the key, like a player.
 local function press(p,name)
  local r=tell(p,"Hold",name,p.Character.HumanoidRootPart.Position)
  assert(r.text=="",name..": "..tostring(r.text))
 end
 -- The training box has the screen to itself.
 stand(a,lobby.Practice)
 press(a,"Practice")
 until_("chip or kiosks over the training box",function() return seen[a].fuse~="" and not seen[a].chip and seen[a].prompts==0 end,6,a)
 table.insert(checks,"training box clear")
 -- Each kiosk twice: closed with the button once, otherwise by walking to the other one. Ends with Gear open.
 for i,step in {{"Records","Records"},{"Wardrobe","Gear"},{"Records","Records"},{"Wardrobe","Gear"}} do
  local name,page=step[1],step[2]
  stand(a,lobby[name])
  until_("walking off to "..name.." did not close the last one",function()
   return seen[a].open=="" and seen[a].fuse=="" and seen[a].prompts==2 and seen[a].chip
  end,6,a)
  press(a,name)
  until_(name.." did not open "..page,function() return seen[a].open==page end,6,a)
  until_("prompts or chip stay on behind the panel",function() return seen[a].prompts==0 and not seen[a].chip end,2,a)
  if i==1 then
   tell(a,"Show",nil)
   until_("close",function() return seen[a].open=="" and seen[a].prompts==2 end,6,a)
  end
 end
 table.insert(checks,"both kiosks, twice")
 -- 2. Buying from the client, and what it shows
 for _,id in {"Pack2","Coat1"} do
  local r=change(a,"Buy",id)
  assert(r.ok==true,"buy "..id..": "..tostring(r.text))
 end
 local r=change(a,"Buy","Coat3")
 assert(r.ok==false,"bought without the tickets")
 assert(a:GetAttribute("Tickets")==500 and data["p_"..a.UserId].Rewards.Tickets==500,"balance "..a:GetAttribute("Tickets"))
 assert(a:GetAttribute("PackStyle")==2 and a:GetAttribute("CoatStyle")==1 and a:GetAttribute("TorchStyle")==0,"styles")
 until_("the page did not update",function() return seen[a].tickets==500 and seen[a].Pack2:find("Wearing") and seen[a].Coat1:find("Wearing") and seen[a].Coat3:find("850") end,6,a)
 assert(seen[a].views==13,"models in the cards: "..seen[a].views)
 table.insert(checks,"purchase")
 -- 3. On the body
 local function worn(p,label)
  local char=p.Character
  local torso=char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
  local count=0
  for _,name in {"GearPack","GearCoat"} do
   local m=char:FindFirstChild(name)
   assert(m,label..": no "..name)
   for _,o in m:GetDescendants() do
    if o:IsA("BasePart") then
     count+=1
     assert(not o.Anchored and o.Massless and not o.CanCollide and not o.CanQuery and not o.CanTouch,label..": "..o:GetFullName())
     assert(o.AssemblyRootPart==torso.AssemblyRootPart,label..": loose "..o.Name)
     assert((o.Position-torso.Position).Magnitude<5,label..": far away "..o.Name)
    end
   end
  end
  local box=char.GearPack:GetBoundingBox()
  assert(torso.CFrame:PointToObjectSpace(box.Position).Z>torso.Size.Z*.4,label..": the pack is not on the back")
  local coat=torso.CFrame:PointToObjectSpace(char.GearCoat:GetBoundingBox().Position)
  assert(math.abs(coat.X)<.5 and math.abs(coat.Z)<.6,label..": the coat is off centre "..tostring(coat))
  return count
 end
 until_("gear",function() return a.Character:FindFirstChild("GearPack") and a.Character:FindFirstChild("GearCoat") end)
 table.insert(checks,"gear "..worn(a,"depot").." parts")
 until_("the other player doesn't see it",function() return seen[b] and seen[b].others>0 and seen[b].plate:find("Level",1,true) end,8,b)
 until_("own gear differs from own head",function() return seen[a].gearLike end,6,a)
 r=change(a,"Equip","Title","Runner")
 assert(r.ok and a:GetAttribute("Title")=="Fuse Runner","title "..tostring(r.text))
 until_("title over the head",function() return seen[b].plate:find("Fuse Runner",1,true) end,6,b)
 table.insert(checks,"seen by others, title")
 -- 4. Every page on every screen
 for _,size in {Vector2.new(1920,1000),Vector2.new(1280,662),Vector2.new(1024,700),Vector2.new(812,317),Vector2.new(667,317),Vector2.new(390,740)} do
  local bad=tell(a,"Layout",size)
  assert(bad.text=="",("%dx%d: %s"):format(size.X,size.Y,bad.text))
 end
 table.insert(checks,"layout x6")
 -- 5. The lobby card wins
 tell(a,"Show","Gear")
 until_("open again",function() return seen[a].open=="Gear" end,6,a)
 H.startRound(2)
 until_("still open in the circle",function() return seen[a].open=="" end,8,a)
 until_("chip, kiosks or panel over the depot film",function()
  return seen[a].film=="Depot" and not seen[a].chip and seen[a].prompts==0 and seen[a].open==""
 end,12,a)
 until_("round did not start",H.active,40)
 for _,p in {a,b} do H.crew[p].safe=now()+999 end
 H.ai:rest(now(),999)
 -- 6. The night: no shop, own gear out of view
 assert(change(a,"Buy","Torch1").ok==false,"bought during the night")
 until_("no gear in the night",function() return a.Character and a.Character:FindFirstChild("GearPack") and a.Character:FindFirstChild("GearCoat") end)
 worn(a,"night")
 until_("own gear in first person",function() return seen[a].gear==1 and seen[a].gearLike end,8,a)
 until_("prompts, chip or panel in the night",function() return seen[a].prompts==0 and not seen[a].chip and seen[a].open=="" end,6,a)
 table.insert(checks,"first person clear")
 -- 7. Pay: a explored, b did nothing for less than a minute
 a:SetAttribute("FieldBonus",25)
 b:SetAttribute("FieldBonus",0)
 local started=night:GetAttribute("OpeningAt") or now()
 local balance=a:GetAttribute("Tickets")
 local idle=now()-started<55
 night:SetAttribute("Ends",now())
 until_("no results",function() return night:GetAttribute("Phase")=="Results" end,15)
 -- The drive into the fog first, then the pay together with the results card, while there is still time to read it.
 until_("no drive before the pay",function() return seen[a].outro end,3,a)
 until_("no payout card",function() return seen[a].pay and seen[a].paid end,7,a)
 assert(seen[a].payEarly=="","payout shown "..seen[a].payEarly)
 local paid=seen[a].paid
 assert(paid>=33 and a:GetAttribute("Tickets")==balance+paid,"paid "..paid.." -> "..a:GetAttribute("Tickets"))
 if idle then assert(b:GetAttribute("Tickets")==1000 and not seen[b].pay,"paid for standing around") end
 until_("payout not counted up",function() return seen[a].pay and seen[a].payTotal=="+"..paid end,4,a)
 assert(seen[a].payOverlap=="","the payout covers "..seen[a].payOverlap)
 table.insert(checks,"payout +"..paid)
 until_("back in the depot",function() return night:GetAttribute("Phase")=="Lobby" and a:GetAttribute("InDepot") end,30)
 until_("gear after respawning",function() return a.Character:FindFirstChild("GearPack") and a.Character:FindFirstChild("GearCoat") end)
 worn(a,"back")
 assert(a:GetAttribute("Tickets")==balance+paid and data["p_"..a.UserId].Rewards.Tickets==balance+paid,"paid more than once")
 until_("payout card left over",function() return not seen[a].pay end,6,a)
 assert(seen[a].payShows==1 and seen[a].payEarly=="","payout flashed: shown "..seen[a].payShows.." times "..seen[a].payEarly)
 table.insert(checks,"saved once")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="RewardsReporter"
client.Source=[=[
local me=game.Players.LocalPlayer
-- A prompt only works while it is on your screen. When each one came up; connected before anything here can wait.
local showing={}
local prompts=game:GetService("ProximityPromptService")
prompts.PromptShown:Connect(function(prompt) showing[prompt]=os.clock() end)
prompts.PromptHidden:Connect(function(prompt) showing[prompt]=nil end)
local remote=game.ReplicatedStorage:WaitForChild("RewardsReport")
local night=game.ReplicatedStorage:WaitForChild("Night")
local gui=me:WaitForChild("PlayerGui"):WaitForChild("LastBusRewards",60)
repeat task.wait() until gui:GetAttribute("Rendered") -- all of it is built and its kiosks are looked for
local town=workspace:WaitForChild("Briar Glen")
local lobby=town:WaitForChild("Lobby")
-- Every time the payout card appears, however briefly: was it in its place?
local payShows,payEarly,outro=0,"",false
local function payWrong()
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local card=hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Title")
 if not outro then return "before the film" end
 if me:GetAttribute("BusFilm")=="Outro" then return "over the film" end
 if night:GetAttribute("Phase")~="Results" then return "outside Results" end
 if not card or not card.Visible then return "without the results card" end
 return nil
end
gui.Root.Payout:GetPropertyChangedSignal("Visible"):Connect(function()
 if not gui.Root.Payout.Visible then return end
 payShows+=1
 payEarly=payWrong() or payEarly
end)
me:GetAttributeChangedSignal("BusFilm"):Connect(function() if me:GetAttribute("BusFilm")=="Outro" then outro=true end end)
-- Hold a prompt's key like a player. The server says where it put us: wait for the body to arrive there and for the prompt
-- to stay up for .3 s, then hold once, until it triggers. Returns what went wrong ("" = triggered).
local function hold(use,stood)
 local fired=false
 local listen=use.Triggered:Connect(function() fired=true end)
 local function aim()
  local cam=workspace.CurrentCamera
  cam.CFrame=CFrame.lookAt(cam.CFrame.Position,use.Parent.Position)
  task.wait()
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
 for _,name in {"LastBus","LastBusLobby","LastBusRewards"} do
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
local function meets(a,b)
 local p,q,s,t=a.AbsolutePosition,b.AbsolutePosition,a.AbsoluteSize,b.AbsoluteSize
 return p.X<q.X+t.X-1 and q.X<p.X+s.X-1 and p.Y<q.Y+t.Y-1 and q.Y<p.Y+s.Y-1
end
local function shown(o)
 while o and o:IsA("GuiObject") do if not o.Visible then return false end o=o.Parent end
 return o==nil or not o:IsA("ScreenGui") or o.Enabled
end
local function covers(frame,screen,names)
 local other=me.PlayerGui:FindFirstChild(screen)
 for _,name in names do
  local o=other and other:FindFirstChild("Root") and other.Root:FindFirstChild(name)
  if o and shown(o) and meets(frame,o) then return name end
 end
 return ""
end
-- What is wrong with the open panel at this size ("" = nothing).
local function layout(size)
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local book=gui.Root.Book
 local bad={}
 gui:SetAttribute("TestViewport",size)
 if hud then hud:SetAttribute("TestViewport",size) end
 for _,page in {"Gear","Challenges","Records","Titles","Journal"} do
  gui.Show:Fire(page)
  task.wait(.45)
  local origin=gui.Root.AbsolutePosition
  local p,s=book.AbsolutePosition-origin,book.AbsoluteSize
  if not book.Visible then table.insert(bad,page.." closed") break end
  if p.X<-1 or p.Y<-1 or p.X+s.X>size.X+1 or p.Y+s.Y>size.Y+1 then table.insert(bad,page.." off screen") end
  local zone=hud and hud:GetAttribute("ChatZone")
  if typeof(zone)=="Vector2" and p.X<zone.X-1 and p.Y<zone.Y-1 then table.insert(bad,"under the chat") end
  local body=book[page.."Page"]
  if body.AbsoluteSize.Y<110 then table.insert(bad,page.." body "..math.floor(body.AbsoluteSize.Y)) end
  for _,o in book:GetDescendants() do
   if o:IsA("TextButton") and shown(o) and (o.AbsoluteSize.Y<31 or o.AbsoluteSize.X<34) then table.insert(bad,"small button "..o.Name) end
   if o:IsA("TextLabel") and o:IsDescendantOf(body) and o.Text~="" and (o.Name=="Name" or o.Name=="Action" or o.Name=="Pay" or o.Name=="Value" or o.Name=="Have") and not o.TextFits then
    table.insert(bad,page.." cut: "..o.Text)
   end
   if o:IsA("GuiObject") and o.Parent==body and o.AbsolutePosition.X+o.AbsoluteSize.X>body.AbsolutePosition.X+body.AbsoluteSize.X+1 then table.insert(bad,page.." wide: "..o.Name) end
  end
 end
 gui:SetAttribute("TestViewport",nil)
 if hud then hud:SetAttribute("TestViewport",nil) end
 return table.concat(bad,", ")
end
remote.OnClientEvent:Connect(function(kind,a,b,c)
 local reply={}
 if kind=="Hold" then reply={text=hold(lobby[a].Use,b)}
 elseif kind=="Show" then gui.Show:Fire(a)
 elseif kind=="Call" then
  local ok,text=night.RewardsCall:InvokeServer(a,b,c)
  reply={ok=ok,text=text}
 elseif kind=="Layout" then reply={text=layout(a)} end
 remote:FireServer("Reply",reply)
end)
while task.wait(.15) do
 local root=gui.Root
 local s={open=gui:GetAttribute("Open"),tickets=gui:GetAttribute("Tickets"),chip=root.Chip.Visible,prompts=0,chipOverlap="",others=0,plate="",
  pay=root.Payout.Visible,paid=gui:GetAttribute("Payout"),payOverlap="",payTotal=root.Payout.Foot.Total.Text,gear=-1,gearLike=false,views=0,
  fuse=me:GetAttribute("FuseOpen") or "",film=me:GetAttribute("BusFilm") or "",outro=outro,payShows=payShows,payEarly=payEarly,missing=missing()}
 for _,name in {"Wardrobe","Records"} do
  local part=lobby:FindFirstChild(name)
  if part and part:FindFirstChild("Use") and part.Use.Enabled then s.prompts+=1 end
 end
 if s.chip then
  s.chipOverlap=covers(root.Chip,"LastBusLobby",{"LobbyBar","EmoteButton","Lobby"})..covers(root.Chip,"LastBus",{"Settings","Title","Goal"})
 end
 if s.pay then
  s.payOverlap=covers(root.Payout,"LastBus",{"Title","Settings"})
  local p,z,v=root.Payout.AbsolutePosition-root.AbsolutePosition,root.Payout.AbsoluteSize,root.AbsoluteSize
  if p.X<0 or p.Y<0 or p.X+z.X>v.X+1 or p.Y+z.Y>v.Y+1 then s.payOverlap..=" the edge" end
 end
 for _,o in root.Book.GearPage:GetChildren() do
  if o:IsA("TextButton") then
   s[o.Name:gsub("^Item_","")]=o.Action.Text
   if o.View:FindFirstChildOfClass("Model") then s.views+=1 end
  end
 end
 for _,o in gui:GetChildren() do if o:IsA("BillboardGui") and o.Enabled then s.plate=o.Title.Text end end
 for _,p in game.Players:GetPlayers() do
  local m=p.Character and p.Character:FindFirstChild("GearPack")
  local part=m and m:FindFirstChildWhichIsA("BasePart")
  local head=p.Character and p.Character:FindFirstChild("Head")
  if part and p~=me then s.others+=1 end
  if part and head and p==me then
   s.gear=part.LocalTransparencyModifier
   s.gearLike=math.abs(part.LocalTransparencyModifier-head.LocalTransparencyModifier)<.01
  end
 end
 remote:FireServer("State",s)
end
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("P_REWARDS",test:ExecuteMultiplayerTestAsync(2,"p_rewards"))
