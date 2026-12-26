-- Supplies without Studio: the rules in SupplyBook, then Supplies.server itself against a small stand-in for the engine.
--   tools\lune.exe run tests\s_offline.luau [place.rbxl]
-- With a place it also checks every container (and the two figures) the encounters and supplies need.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local rb=require("@lune/roblox")
local V=rb.Vector3.new
local Book=luau.load(fs.readFile("src/server/SupplyBook.luau"))()
local source=fs.readFile("src/server/Supplies.server.luau")
local Random={new=function()
 return {NextInteger=function(_,a,b) return math.random(a,b) end,NextNumber=function(_,a,b) return (a or 0)+math.random()*((b or 1)-(a or 0)) end}
end}
local passed=0
local function check(ok,what) if not ok then error("FAILED: "..what,2) end passed+=1 end

-- 1. Rules
do
 local rng=Random.new()
 local kinds={}
 for i=1,30 do kinds[i]=({"Drawer","Fridge","Cabinet"})[i%3+1] end
 local good,total=0,0
 for n=1,12 do
  for _=1,150 do
   local tally={}
   local loot=Book.deal(kinds,n,rng)
   check(#loot==#kinds,"every container is dealt")
   for i,k in loot do
    check(table.find(Book.Kinds,k),"unknown loot "..tostring(k))
    check(Book.Loot[kinds[i]][k]>0,k.." in a "..kinds[i])
    tally[k]=(tally[k] or 0)+1
    total+=1
    if k~="None" then good+=1 end
   end
   check((tally.Flare or 0)<=n+2,"too many flares")
   check((tally.Walkie or 0)<=(n>1 and math.ceil(n/2) or 0),"too many walkies")
   check((tally.Clue or 0)<=4,"too many clues")
  end
 end
 check(good/total>.7,"loot is mostly worth something: "..good/total)
 check(#Book.deal({},4,rng)==0,"no containers")
 local nextOne=Book.bag(Book.Start,rng)
 for _=1,5 do
  local seen={}
  for _=1,#Book.Start do
   local k=nextOne()
   check(not seen[k],"a repeat before the bag was empty")
   seen[k]=true
  end
 end
end

-- 2. A stand-in engine
local function signal()
 local s={list={}}
 function s:Connect(f) table.insert(self.list,f) end
 function s:Fire(...) for _,f in table.clone(self.list) do task_spawn(f,...) end end
 return s
end
function task_spawn(f,...)
 local co=coroutine.create(f)
 local ok,err=coroutine.resume(co,...)
 if not ok then error(err,0) end
 return co
end
local methods={}
local meta={__index=function(self,k)
 if methods[k] then return methods[k] end
 for _,c in rawget(self,"kids") do if c.Name==k then return c end end
 return nil
end}
local function inst(class,name,parent,props)
 local o=setmetatable({ClassName=class,Name=name,kids={},attrs={},signals={}},meta)
 for k,v in props or {} do rawset(o,k,v) end
 if parent then rawset(o,"Parent",parent) table.insert(parent.kids,o) end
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
function methods:GetChildren() return table.clone(self.kids) end
function methods:FindFirstChild(name,deep)
 for _,c in self.kids do if c.Name==name then return c end end
 if deep then for _,c in self.kids do local f=c:FindFirstChild(name,true) if f then return f end end end
 return nil
end
function methods:WaitForChild(name) return self:FindFirstChild(name) or error("infinite yield on "..name) end
function methods:IsA(class) return self.ClassName==class end
function methods:GetFullName() return self.Name end
function methods:IsDescendantOf(o)
 local p=rawget(self,"Parent")
 while p do if p==o then return true end p=rawget(p,"Parent") end
 return false
end

-- One fresh server. opt: hooked, inTests, enabled, boxes
local function world(opt)
 local w={clock=100,sent={},grants={},refuse={},hold=false,wall=nil}
 local storage,sss=inst("Folder","ReplicatedStorage"),inst("Folder","ServerScriptService")
 w.night=inst("Folder","Night",storage)
 w.night:SetAttribute("Phase","Lobby")
 w.night:SetAttribute("Round",0)
 inst("ModuleScript","Config",storage,{value={Battery={Max=100},Supplies={InTests=opt.inTests,Enabled=opt.enabled}}})
 inst("ModuleScript","SupplyBook",sss,{value=Book})
 local rounds=inst("Script","Rounds",sss)
 local f=inst("BindableFunction","GrantSupply",rounds)
 function f.Invoke(_,p,kind)
  if w.hold then table.insert(w.held,coroutine.running()) coroutine.yield() end
  if w.refuse[kind] then return false end
  table.insert(w.grants,{p=p,kind=kind})
  if kind=="Battery" then p:SetAttribute("Battery",math.min(100,p:GetAttribute("Battery")+50))
  elseif kind=="Stamina" then p:SetAttribute("Energy",100)
  elseif kind=="Walkie" then p:SetAttribute("Walkie",true) end
  return true
 end
 w.held={}
 local remote=inst("RemoteEvent","Supply",w.night,{OnServerEvent=signal()})
 function remote.FireClient(_,p,...) table.insert(w.sent,{p,...}) end
 w.remote=remote
 local space=inst("Workspace","Workspace")
 space.attrs.LastBusTest=opt.hooked
 function space.GetServerTimeNow() return w.clock end
 function space.Raycast() return w.wall end
 local town=inst("Model","Briar Glen",space)
 local folder=inst("Model","Searchables",town)
 local keys=inst("Model","Keys",town)
 for _,k in {{"Cinema","behind the till"},{"Florist","in the shed"}} do
  local part=inst("Part","Key",keys)
  part.attrs={KeyId=k[1],Where=k[2]}
 end
 w.keys=keys
 w.boxes={}
 for i=1,opt.boxes or 3 do
  local kind=({"Drawer","Fridge","Cabinet"})[(i-1)%3+1]
  local m=inst("Model","Box "..i,folder)
  m.attrs={Kind=kind,Site="Test"}
  rawset(m,"PrimaryPart",inst("Part","Case",m,{Position=V(i*20,0,0)}))
  local handle=inst("Part","Handle",inst("Model","Front",m),{Position=V(i*20,0,1)})
  inst("ProximityPrompt","Use",handle,{Enabled=false,ActionText="Search",MaxActivationDistance=7,Triggered=signal()})
  w.boxes[i]=m
 end
 local players={PlayerRemoving=signal(),list={}}
 function players.GetPlayers() return table.clone(players.list) end
 function w.join(id,attrs)
  local p=inst("Player","P"..id,nil,{UserId=id,Parent=players})
  p.attrs={Status="Playing",Role="Survivor",Battery=100,Energy=100}
  for k,v in attrs or {} do p.attrs[k]=v end
  rawset(p,"Character",inst("Model","Character",nil))
  inst("Part","HumanoidRootPart",p.Character,{Position=V(0,0,0)})
  table.insert(players.list,p)
  return p
 end
 function w.leave(p)
  table.remove(players.list,table.find(players.list,p))
  rawset(p,"Parent",nil)
  players.PlayerRemoving:Fire(p)
 end
 local script=inst("Script","Supplies",sss)
 local services={Players=players,RunService={IsStudio=function() return opt.hooked==true end},ReplicatedStorage=storage}
 local function make(class) return inst(class,class) end
 local env={
  game={GetService=function(_,s) return services[s] end},workspace=space,script=script,Random=Random,Enum=rb.Enum,
  RaycastParams={new=function() return {} end},Instance={new=make},require=function(m) return m.value end,warn=function(s) error("warned: "..s,0) end,
  task={spawn=task_spawn,wait=function() coroutine.yield() end},
 }
 w.main=coroutine.create(luau.load(source,{environment=env,injectGlobals=true}))
 function w.tick(n)
  for _=1,n or 1 do
   w.clock+=.2
   local ok,err=coroutine.resume(w.main)
   if not ok then error(err,0) end
  end
 end
 function w.release()
  w.hold=false
  local held=w.held
  w.held={}
  for _,co in held do local ok,err=coroutine.resume(co) if not ok then error(err,0) end end
 end
 function w.phase(phase,round)
  if round then w.night:SetAttribute("Round",round) end
  w.night:SetAttribute("Phase",phase)
 end
 -- The test function is parented by property, so find it through the instance it made.
 local made
 env.Instance.new=function(class) local o=make(class) if class=="BindableFunction" then made=o end return o end
 function w.test(...) return made.OnInvoke(...) end
 function w.last(p) for i=#w.sent,1,-1 do if w.sent[i][1]==p then return w.sent[i] end end return {} end
 function w.count(p,what) local n=0 for _,s in w.sent do if s[1]==p and s[2]==what then n+=1 end end return n end
 function w.at(p,box) p.Character.HumanoidRootPart.Position=box.PrimaryPart.Position+V(0,0,4) end
 function w.use(box,p) box.Front.Handle.Use.Triggered:Fire(p) end
 function w.empty(p) w.test("pocket",p,{Cell=0,Thermos=0,Flare=0}) end
 return w
end
local function held(p) return (p:GetAttribute("SupplyCell") or 0)+(p:GetAttribute("SupplyThermos") or 0)+(p:GetAttribute("SupplyFlare") or 0) end

-- 3. Off in ordinary tests and when disabled
for _,opt in {{hooked=true},{hooked=true,inTests=true,enabled=false}} do
 local w=world(opt)
 w.tick()
 check(coroutine.status(w.main)=="dead","supplies ran although they were off")
end

-- 4. Starting items
do
 local w=world({hooked=true,inTests=true})
 local a,b,c,d=w.join(1),w.join(2),w.join(3),w.join(4)
 local keeper,lobby=w.join(5,{Role="Keeper"}),w.join(6,{InDepot=true,Status="Waiting"})
 w.tick()
 check(w.test("count")==3,"containers registered")
 check(not w.boxes[1].Front.Handle.Use.Enabled,"prompt on in the lobby")
 check(#w.sent==0,"items in the lobby")
 w.phase("Night",1)
 w.tick()
 local seen={}
 for _,p in {a,b,c,d} do
  local kind=p:GetAttribute("StartItem")
  check(kind and kind~="" and not seen[kind],"four players start with four different items: "..tostring(kind))
  seen[kind]=true
  check(held(p)==(kind=="Walkie" and 0 or 1),"pocket of "..kind)
  check(kind~="Walkie" or p:GetAttribute("Walkie")==true,"walkie handed over")
  check(w.count(p,"Start")==1,"one Start message")
 end
 check(held(keeper)==0 and w.count(keeper,"Start")==0,"the Night Caller got something")
 check(held(lobby)==0 and w.count(lobby,"Start")==0,"someone in the depot got something")
 w.tick(20)
 for _,p in {a,b,c,d} do check(w.count(p,"Start")==1 and held(p)<=1,"starting item repeated") end
 -- Late, then leaving and coming back
 local late=w.join(7)
 w.tick()
 check(w.count(late,"Start")==1,"late survivor got nothing")
 w.leave(late)
 local again=w.join(7)
 w.tick(3)
 check(w.count(again,"Start")==0 and held(again)==0,"rejoining gave a second item")
 w.at(again,w.boxes[1])
 w.test("loot",again,w.boxes[1],"Thermos")
 w.use(w.boxes[1],again)
 check(again:GetAttribute("SupplyThermos")==1,"someone who came back can't search")
 -- Down keeps the pocket, Out loses it
 w.test("pocket",a,{Cell=2})
 a:SetAttribute("Status","Down") w.tick()
 check(a:GetAttribute("SupplyCell")==2,"down lost the pocket")
 a:SetAttribute("Status","Out") w.tick()
 check(held(a)==0,"out kept the pocket")
 -- Next night
 w.phase("Results") w.tick()
 for _,p in {b,c,d,again} do check(held(p)==0,"pocket survived the night") end
 check(not w.boxes[1]:GetAttribute("Open") and not w.boxes[1].Front.Handle.Use.Enabled,"container not shut")
 a:SetAttribute("Status","Playing")
 w.phase("Night",2) w.tick()
 for _,p in {a,b,c,d} do check(w.count(p,"Start")==2,"no item on the second night") end
 check(w.boxes[1].Front.Handle.Use.Enabled,"container not refilled")
 -- Straight into another round without leaving Night
 w.night:SetAttribute("Round",3) w.tick()
 check(w.count(b,"Start")==3,"a new round number did not reset")
end

-- 5. Solo never starts with a walkie
for _=1,40 do
 local w=world({hooked=true,inTests=true})
 local p=w.join(1)
 w.phase("Night",1) w.tick()
 check(p:GetAttribute("StartItem")~="Walkie" and held(p)==1,"solo start")
end

-- 6. Searching
do
 local w=world({hooked=true,inTests=true})
 local a,b=w.join(1),w.join(2)
 w.phase("Night",1) w.tick()
 w.empty(a) w.empty(b)
 local box=w.boxes[1]
 w.test("loot",a,box,"Cell")
 w.use(box,a)
 check(held(a)==0 and not box:GetAttribute("Open"),"searched from across town")
 w.at(a,box) w.at(b,box)
 w.wall={Instance=w.boxes[2],Position=V(20,0,3.9)}
 w.use(box,a)
 check(held(a)==0,"searched through a wall")
 w.wall=nil
 a:SetAttribute("Status","Down")
 w.use(box,a)
 check(held(a)==0,"searched while down")
 a:SetAttribute("Status","Playing")
 w.use(box,a) w.use(box,b) w.use(box,a)
 check(a:GetAttribute("SupplyCell")==1 and held(b)==0,"one drawer, one find")
 check(box:GetAttribute("Open") and not box.Front.Handle.Use.Enabled,"drawer stays open and spent")
 -- A full pocket leaves it for a friend
 box=w.boxes[2]
 w.at(a,box) w.at(b,box) w.clock+=1
 w.test("pocket",a,{Cell=2}) w.test("loot",a,box,"Cell")
 w.use(box,a)
 check(w.last(a)[2]=="Full" and a:GetAttribute("SupplyCell")==2,"pocket overflow")
 check(box.Front.Handle.Use.Enabled and box.Front.Handle.Use.ActionText=="Take","the find was not left behind")
 w.use(box,b)
 check(b:GetAttribute("SupplyCell")==1 and not box.Front.Handle.Use.Enabled,"friend could not take it")
 -- ... unless it does some good right away
 w.clock+=1
 a:SetAttribute("Battery",40) w.test("loot",a,box,"Cell")
 w.use(box,a)
 check(w.last(a)[2]=="Used" and a:GetAttribute("Battery")==90 and a:GetAttribute("SupplyCell")==2,"used on the spot")
 -- Never two empty ones in a row
 w.empty(a)
 for i=1,3 do w.clock+=1 w.test("loot",a,box,"None") w.use(box,a) check(w.last(a)[2]==(i==2 and "Found" or "None"),"empty "..i) end
 -- Clues: each key once, never a taken one, then a cell instead
 w.keys:GetChildren()[2]:SetAttribute("Taken",true)
 w.clock+=1 w.empty(a) w.test("loot",a,box,"Clue") w.use(box,a)
 check(w.last(a)[2]=="Clue" and w.last(a)[3]=="Cinema" and w.last(a)[4]=="behind the till","clue")
 w.clock+=1 w.test("loot",a,box,"Clue") w.use(box,a)
 check(w.last(a)[2]=="Found" and w.last(a)[3]=="Cell","repeated clue")
 -- A second walkie turns into a cell
 a:SetAttribute("Walkie",true) w.empty(a) w.clock+=1 w.test("loot",a,box,"Walkie") w.use(box,a)
 check(w.last(a)[3]=="Cell" and a:GetAttribute("SupplyCell")==1,"second walkie")
end

-- 7. Items that work by themselves, refusals, slow replies
do
 local w=world({hooked=true,inTests=true})
 local a,b=w.join(1),w.join(2)
 w.phase("Night",1) w.tick()
 w.empty(a) w.empty(b)
 w.grants={}
 w.test("pocket",a,{Cell=2,Thermos=1})
 w.tick(5)
 check(#w.grants==0,"used while not needed")
 a:SetAttribute("Battery",11) w.tick(5)
 check(a:GetAttribute("Battery")==61 and a:GetAttribute("SupplyCell")==1 and #w.grants==1,"spare cell")
 a:SetAttribute("Energy",9) w.tick(5)
 check(a:GetAttribute("Energy")==100 and a:GetAttribute("SupplyThermos")==0 and #w.grants==2,"thermos")
 w.refuse.Battery=true
 a:SetAttribute("Battery",0) w.tick(12)
 check(a:GetAttribute("SupplyCell")==1 and #w.grants==2,"a refused cell was lost")
 w.refuse.Battery=nil
 w.hold=true w.tick(12)
 check(#w.held==1,"asked again while waiting for an answer: "..#w.held)
 w.release()
 check(#w.grants==3 and a:GetAttribute("SupplyCell")==0,"slow grant")
 -- The night ends while an answer is on its way
 w.test("pocket",a,{Cell=2}) a:SetAttribute("Battery",0)
 w.hold=true w.tick(6)
 w.phase("Results") w.tick()
 w.phase("Night",2) w.tick()
 w.release() w.tick()
 check(a:GetAttribute("SupplyCell")<=1,"last night's pocket came back")
end

-- 8. Flares
do
 local w=world({hooked=true,inTests=true})
 local a,b=w.join(1),w.join(2)
 w.phase("Night",1) w.tick()
 w.empty(a) w.empty(b)
 w.grants={}
 local function fire(p,...) w.remote.OnServerEvent:Fire(p,...) end
 fire(a,"Flare")
 check(#w.grants==0,"flare from an empty pocket")
 w.test("pocket",a,{Flare=2})
 fire(a,"Safe") fire(a,nil) fire(a,{})
 check(#w.grants==0,"nonsense from a client")
 fire(a,"Flare") fire(a,"Flare")
 check(#w.grants==1 and w.grants[1].kind=="Safe" and a:GetAttribute("SupplyFlare")==1,"flare")
 check(math.abs(a:GetAttribute("FlareUntil")-w.clock-Book.FlareTime)<.01,"FlareUntil")
 w.clock+=5 fire(a,"Flare")
 check(#w.grants==1,"second flare while one burns")
 w.clock+=6 w.refuse.Safe=true fire(a,"Flare")
 check(w.last(a)[2]=="Fail" and a:GetAttribute("SupplyFlare")==1,"refused flare was lost")
 w.refuse.Safe=nil w.clock+=1
 a:SetAttribute("Hiding",true) fire(a,"Flare")
 check(#w.grants==1,"flare while hiding")
 a:SetAttribute("Hiding",nil) a:SetAttribute("Status","Down") fire(a,"Flare")
 check(#w.grants==1,"flare while down")
end
print("PASS: supplies, "..passed.." checks")

-- 9. The place (optional)
local path=require("@lune/process").args[1]
if path then
 local place=rb.deserializePlace(fs.readFile(path))
 local town=place:GetService("Workspace"):FindFirstChild("Briar Glen")
 local folder=town and town:FindFirstChild("Searchables")
 assert(folder,"no Searchables in "..path)
 local tally,total={},0
 for _,m in folder:GetChildren() do
  local name=m.Name
  local kind=m:GetAttribute("Kind")
  assert(Book.Loot[kind],name..": Kind "..tostring(kind))
  assert(m:GetAttribute("Site"),name..": no Site")
  assert(m.PrimaryPart and m.PrimaryPart.Name=="Case",name..": PrimaryPart")
  local front=m:FindFirstChild("Front")
  local handle=front and front:FindFirstChild("Handle",true)
  local use=handle and handle:FindFirstChild("Use")
  assert(use and use.ClassName=="ProximityPrompt" and use.Enabled==false,name..": prompt")
  assert(front.PrimaryPart,name..": Front has no PrimaryPart to hinge on")
  tally[kind]=(tally[kind] or 0)+1
  total+=1
 end
 local art=place:GetService("ReplicatedStorage"):FindFirstChild("OpeningArt")
 for _,name in {"Shadow","Passenger"} do
  local m=art and art:FindFirstChild(name)
  assert(m,"no OpeningArt."..name)
  for _,limb in {"RightArm","LeftArm","RightLeg","LeftLeg"} do assert(m:FindFirstChild(limb,true),name.." has no "..limb) end
 end
 local text={}
 for k,n in tally do table.insert(text,k.." "..n) end
 print("PASS: "..path..", "..total.." containers ("..table.concat(text,", ")..")")
end
