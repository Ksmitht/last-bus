-- The guided first night. Lune: wording, order and rules (src/client/TourBeats). Studio: one new player plays through the
-- beats on the real HUD with a private store: order, out of order, danger, inputs, layout, a rejoin, skip, replay, cleanup.
if not game then
 local fs=require("@lune/fs")
 local luau=require("@lune/luau")
 local T=luau.load(fs.readFile("src/client/TourBeats.luau"),{environment={},injectGlobals=true})()
 local function state(t)
  local s={goal="",dist=0,stamina=100,charge=1,kit=false,tools={},race=90,relay=false}
  for k,v in t or {} do s[k]=v end
  return s
 end
 local function pick(t,mask,rest,at,current)
  local b=T.pick(state(t),mask or 0,rest or {},at or 0,current)
  return b and b.id
 end
 -- Bits are unique, fit the saved field and never overlap.
 local bits={}
 for _,b in T.List do assert(not bits[b.bit] and b.bit>=1 and b.bit<=15,"bit "..b.id) bits[b.bit]=true end
 assert(T.All==32767 and #T.List==15)
 assert(fs.readFile("src/server/Progress.luau"):find("max="..T.All,1,true),"the server accepts another range")
 -- Every line, every input: short, one line, the right button and never the wrong one.
 local wrong={keys={"Tap","Hold X","Press Y","Press RT","Press LT","left stick"},pad={"Tap","Hold E","Press F","Press T","Press B","Shift"},
  touch={"Hold E","Hold X","hold E","hold X","Press"}}
 local longest=0
 for _,b in T.List do
  for kind,list in wrong do
   for i=0,3 do
    local s=state({solo=i%2==1,key=i>1,tool=({"Bottle","Camera","Trap"})[i+1]})
    local text=b.text(kind,s)
    assert(type(text)=="string" and #text>10 and not text:find("\n"),b.id)
    longest=math.max(longest,#text)
    for _,w in list do assert(not text:find(w,1,true),kind.." says "..text) end
    for _,w in {"behind","left of","right of","north","south","studs"} do assert(not text:lower():find(w,1,true),"tells where: "..text) end
   end
  end
 end
 assert(longest<=60,"longest line "..longest)
 -- The usual order on a first night.
 local fuse={goal="Fuse box",dist=40}
 local mask=0
 local function done(id) mask=T.add(mask,id) end
 assert(pick(fuse,mask)=="Light") done("Light")
 assert(pick({goal="Fuse box",dist=9},mask)=="Repair") done("Repair")
 assert(pick(fuse,mask)=="Follow") done("Follow")
 assert(pick({goal="Fuse box",dist=90,container=true},mask)=="Search") done("Search")
 assert(pick({goal="Fuse box",dist=90},mask)=="Sprint") done("Sprint")
 assert(pick({goal="Fuse box",dist=90,kit=true,tools={Bottle=1,Trap=1}},mask)=="Bottle") done("Bottle")
 assert(pick({goal="Fuse box",dist=90,kit=true,tools={Trap=1}},mask)=="Trap","a tool you don't hold")
 assert(pick({goal="Fuse box",dist=90,kit=true,tools={}},mask)==nil)
 assert(pick({goal="Market relay",relay=true,dist=20},mask)=="Relay") done("Relay")
 assert(pick({goal="Castle gate",dist=200},mask)=="Castle") done("Castle")
 assert(pick({goal="Bus",bus=true,dist=20,climax=true},mask)=="Bus")
 -- Tools wait for the first repair. Doing a later step ticks off the earlier one.
 assert(pick({kit=true,tools={Bottle=1}},T.add(0,"Light"))==nil)
 assert(pick({goal="Fuse box",dist=9})=="Light","the box beside the spawn comes before the flashlight")
 assert(T.add(0,"Repair")==T.ById.Repair.mask and T.has(T.add(0,"Bus"),"Castle"))
 -- Near him nothing but what helps right now; the final race has no lessons.
 local scare={goal="Fuse box",dist=9,container=true,danger=true,kit=true,tools={Bottle=1}}
 assert(pick(scare)==nil)
 scare.close=true assert(pick(scare)=="Hide" and pick(scare,T.add(0,"Hide"))==nil)
 scare.climax=true assert(pick(scare)==nil)
 assert(pick({climax=true})==nil and pick({goal="Help up",dist=30,danger=true})==nil and pick({goal="Help up",dist=30})=="Help")
 assert(pick({down=true,danger=true,close=true})=="Crawl")
 -- A prompt nobody acts on steps aside and comes back. An equal one doesn't push the current one out.
 assert(pick(fuse,0,{Light=10},5)=="Follow" and pick(fuse,0,{Light=10},11)=="Light")
 assert(pick({goal="Fuse box",dist=9},0,{},11,"Repair")=="Repair")
 -- Who gets it.
 assert(T.on(0,0,0) and not T.on(0,nil,0) and not T.on(0,1,0) and not T.on(1,0,0) and T.on(2,7,0) and not T.on(2,7,T.All) and not T.on(0,0,T.All))
 print("X_GUIDE rules OK, longest line "..longest)
end
local runner=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local ask=game.ReplicatedStorage:WaitForChild("GuideAsk")
local C,V=CFrame.new,Vector3.new
local notes,errors,order={},{},{}
local finished=false
local stage="start"
local p
local function client(...) return ask:InvokeClient(p,...) end
local function finish(text)
 if finished then return end
 finished=true
 if text~="OK" then text="FAIL "..stage..": "..text elseif #errors>0 then text="FAIL client "..table.concat(errors," / ") end
 test:EndTest(table.concat(notes," | ").." >> "..text)
end
task.delay(200,function() finish("timeout") end)
game.ReplicatedStorage.GuideError.OnServerEvent:Connect(function(_,e) if #errors<4 then table.insert(errors,e) end end)
local last
local function look()
 last=client("state")
 if last.on and order[#order]~=last.beat then table.insert(order,last.beat) end
 return last
end
local function waitFor(what,f,seconds)
 local ends=os.clock()+(seconds or 8)
 repeat if f(look()) then return end task.wait(.1) until os.clock()>ends
 local out={}
 for k,v in last do table.insert(out,k.."="..tostring(v)) end
 table.sort(out)
 error(what.." ["..table.concat(out," ").."]",0)
end
local function beat(id,seconds) stage=id waitFor("no "..id.." prompt",function(s) return s.on and not s.done and s.beat==id end,seconds) return last.text end
local ok,err=pcall(function()
 repeat task.wait() until H.ready
 -- A private store, before the first load can use the real one.
 local data={}
 H.Progress.store={GetAsync=function(_,k) return data[k] end,UpdateAsync=function(_,k,f) data[k]=f(data[k]) or data[k] return data[k] end}
 assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"terrain")
 repeat task.wait(.2) p=game.Players:GetPlayers()[1] until p and p:GetAttribute("InDepot")
 local P,night,town,now,crew=H.Progress,H.night,H.town,H.now,H.crew
 local T=require(game.StarterPlayer.StarterPlayerScripts.TourBeats)
 local function has(id) return T.has(p:GetAttribute("GuideBeats") or 0,id) end
 local function learned(id) waitFor(id.." not saved",function() return P.data[p] and T.has(P.data[p].GuideBeats,id) end) end
 waitFor("not ready",function(s) return s.ready end,40)
 assert(p:GetAttribute("NightsPlayed")==0 and p:GetAttribute("GuideBeats")==0 and p:GetAttribute("GuideMode")==0,"a new save")
 assert(not last.on,"prompt in the depot")
 local function start()
  H.startRound(1)
  repeat task.wait(.1) until H.active()
  H.ai:rest(now(),1000) H.ai.noiseAt=now()+1000
  crew[p].safe=now()+1000
  local root=H.playRoot(p)
  root.Anchored=true
  return root
 end
 local root=start()
 local home=root.CFrame
 local function near(part)
  root.CFrame=C(part.Position-part.CFrame.LookVector*4)
  task.wait(.3)
 end
 -- 1. The usual start, in all three kinds of wording, switched while it is up.
 local text=beat("Light",15)
 assert(text:find("Press F",1,true),text)
 assert(last.tip=="" and last.owns,"two guides at once: "..last.tip)
 client("input","pad") waitFor("pad words",function(s) return s.text:find("Press Y",1,true) and s.skip:find("Guide") end,2)
 client("input","touch") waitFor("touch words",function(s) return s.text:find("Tap Light",1,true) and s.skip=="Skip" end,2)
 client("input") waitFor("key words",function(s) return s.text:find("Press F",1,true) and s.skip:find("K",1,true) end,2)
 table.insert(notes,"three inputs, live")
 client("act","lamp") learned("Light")
 local first=town.Cabinets:FindFirstChild(night:GetAttribute("FirstFuse"))
 assert(first and first:GetAttribute("Mode")=="Ready","no first fuse box")
 -- 2. The box: prompt, repair, no prompt over the repair game.
 near(first)
 text=beat("Repair")
 assert(not has("Follow"),"the box beside the spawn is not following a marker")
 stage="layout"
 local layout=client("layout")
 assert(layout.fails=="",layout.fails)
 table.insert(notes,"layout "..layout.where)
 stage="Repair"
 H.trigger(first.Use,p)
 waitFor("repair game",function(s) return p:GetAttribute("Fixing")~="" and not s.on end)
 local id=crew[p].fuse.id
 task.wait(6)
 H.remote(p,"Fuse","Done",id)
 assert(first:GetAttribute("Mode")=="Done","not repaired")
 client("closefuse")
 learned("Repair")
 -- 3. Out of order: hiding before anyone asked for it.
 stage="out of order"
 local spot=town.Hides:GetChildren()[1]
 root.Anchored=false
 root.CFrame=spot.CFrame
 H.hide(p,spot)
 learned("Hide")
 task.wait(.3) -- the guide looks ten times a second
 assert(not look().on,"prompt in a hiding place")
 H.unhide(p)
 root.Anchored=true
 table.insert(notes,"hid early")
 -- 4. A container.
 local supplies=game.ServerScriptService.Supplies:WaitForChild("Test",5)
 local found=town.Searchables:GetChildren()[1]
 local handle=found.Front:FindFirstChild("Handle",true)
 local out=(found.Front:GetPivot():VectorToWorldSpace(V(0,0,1))*V(1,0,1)).Unit
 local stand=handle.Position+out*3.2
 local floor=H.ground(stand,.5,12) or stand-V(0,3,0)
 root.CFrame=CFrame.lookAt(floor+V(0,3,0),floor+V(0,3,0)-out)
 assert(found,"no container in reach")
 beat("Search",10)
 supplies:Invoke("loot",p,found,"Thermos")
 assert(supplies:Invoke("search",p,found),"search refused")
 learned("Search")
 -- The marker: taught on the way to the next box, done on arrival.
 root.CFrame=home
 beat("Follow",25)
 for _,box in town.Cabinets:GetChildren() do
  if box:GetAttribute("Mode")=="Ready" and not has("Follow") then near(box) task.wait(.4) end
 end
 learned("Follow")
 -- 5. He is near: lessons stop. Hide is learned already, so nothing at all shows. Then the same with it unlearned.
 stage="danger"
 root.CFrame=home
 waitFor("no lesson to interrupt",function(s) return s.on end,25)
 client("scare",true)
 waitFor("lesson during a scare",function(s) return s.dread>=.35 and not s.on end)
 client("scare",false)
 waitFor("scare over",function(s) return s.dread<.1 end,12)
 task.wait(1)
 assert(not look().on,"no calm after a scare")
 table.insert(notes,"quiet when he's near")
 -- 6. Tools: only what you hold, one at a time.
 beat("Bottle",25)
 assert(last.text:find("Press T",1,true),last.text)
 local kit=H.kit
 crew[p].useAt=0
 assert(kit:use(p,"Bottle",root.CFrame.LookVector),"bottle")
 learned("Bottle")
 beat("Camera",12)
 waitFor("seen long enough",function() return has("Camera") end,12)
 table.insert(notes,"tools")
 -- 7. The guide survives a rejoin: a fresh copy of the script starts from the saved beats.
 stage="rejoin"
 P.save(p)
 local saved=data["p_"..p.UserId]
 assert(saved and T.has(saved.GuideBeats,"Repair") and saved.GuideMode==0,"not in the save")
 client("restart")
 waitFor("restart",function(s) return s.on end,20)
 assert(last.beat~="Light" and last.beat~="Repair" and last.beat~="Bottle","started over: "..last.beat)
 table.insert(notes,"saved, continued at "..last.beat)
 -- 8. Relay.
 local relay=town.Relays:GetChildren()[1]
 near(relay)
 relay:SetAttribute("Mode","Ready") relay.Use.Enabled=true
 beat("Relay",10)
 H.trigger(relay.Use,p)
 assert(relay:GetAttribute("Mode")=="Done","relay")
 learned("Relay")
 -- 9. Caught: the crawl line, then back up.
 stage="Crawl"
 root.CFrame=home
 root.Anchored=false
 task.wait(.5)
 crew[p].safe=0
 H.catch(p)
 text=beat("Crawl",6)
 assert(text:find("by yourself",1,true),text)
 learned("Crawl")
 waitFor("still down",function() return p:GetAttribute("Status")=="Playing" end,9)
 root=H.playRoot(p) root.Anchored=true
 -- 10. The castle key and the bus.
 night:SetAttribute("CastleOn",true) night:SetAttribute("BusUnlocked",false) night:SetAttribute("Power",3)
 beat("Castle",10)
 p:SetAttribute("BusKey",true) learned("Castle")
 local board=H.board
 night:SetAttribute("Bus",true)
 root.CFrame=C(board.Position+V(0,1,-12))
 text=beat("Bus",10)
 assert(text:find("unlock",1,true),text)
 table.insert(notes,"order "..table.concat(order,">"))
 -- 11. Spectating, Hunter nights and the Night Caller's side see nothing.
 stage="roles"
 night:SetAttribute("Mode","Hunter") waitFor("Hunter prompt",function(s) return not s.on and not s.owns end,3)
 night:SetAttribute("Mode","Classic") waitFor("prompt back",function(s) return s.on end,6)
 p:SetAttribute("Status","Out") waitFor("prompt for a spectator",function(s) return not s.on end,3)
 p:SetAttribute("Status","Playing") waitFor("prompt back 2",function(s) return s.on end,8)
 -- 12. Skip: gone at once, saved, and the card's own tips stay quiet too.
 stage="skip"
 client("guide","skip")
 waitFor("skip",function(s) return not s.on and s.owns and P.data[p].GuideMode==1 end,3)
 task.wait(1.5)
 assert(not look().on and last.tip=="","came back")
 assert(last.switch=="Replay the tips",last.switch)
 table.insert(notes,"skip")
 -- 13. The night ends; the guide is over for good, unless you ask for it.
 stage="next night"
 p:SetAttribute("BusKey",false)
 crew[p].safe=0
 H.status(p,"Escaped")
 waitFor("results",function() return night:GetAttribute("Phase")=="Results" end,15)
 waitFor("night not counted",function() return (p:GetAttribute("NightsPlayed") or 0)>=1 end,6)
 waitFor("depot",function() return p:GetAttribute("InDepot") and night:GetAttribute("Phase")=="Lobby" end,40)
 P.setting(p,"GuideMode",0)
 task.wait(.5)
 assert(not look().owns,"still running after a finished night")
 client("guide","replay")
 waitFor("replay",function(s) return s.owns and s.switch=="Skip the tips" and P.data[p].GuideMode==2 and P.data[p].GuideBeats==0 end,4)
 start()
 beat("Light",25)
 p:SetAttribute("MinimalGuide",true)
 task.wait(.5)
 assert(look().on,"minimal guide hid a replay you asked for")
 client("guide","skip")
 waitFor("second skip",function(s) return not s.on end,3)
 table.insert(notes,"replay, new character and round")
 stage="cleanup"
 local left=client("left")
 assert(left.guis==1 and left.switches==2,"left over: "..left.guis.." guis, "..left.switches.." buttons")
end)
finish(ok and "OK" or tostring(err))
]=]
local reporter=[=[
local me=game.Players.LocalPlayer
local ask=game.ReplicatedStorage:WaitForChild("GuideAsk")
local errors=game.ReplicatedStorage:WaitForChild("GuideError")
local pg=me:WaitForChild("PlayerGui")
local night=game.ReplicatedStorage:WaitForChild("Night")
local log=game:GetService("LogService")
local function record(message,kind)
 if kind~=Enum.MessageType.MessageError then return end
 for _,n in {"FirstNight","TourBeats","Nightfall","Supplies","Field","Survival"} do if message:find(n,1,true) then errors:FireServer(message:sub(1,240)) return end end
end
log.MessageOut:Connect(record)
for _,e in log:GetLogHistory() do record(e.message,e.messageType) end
local hud=pg:WaitForChild("LastBus")
local function guide() return pg:FindFirstChild("LastBusGuide") end
local scared=false
game:GetService("RunService").Heartbeat:Connect(function()
 if not scared then return end
 local token=workspace["Briar Glen"].Marks:FindFirstChild("Presence") or workspace:FindFirstChild("Presence")
 if token then
  token.CFrame=workspace.CurrentCamera.CFrame*CFrame.new(0,0,-9)
  token:SetAttribute("Mode","Stare")
 end
end)
local does={}
function does.state()
 local g=guide()
 local paper=pg:FindFirstChild("LastBusFX") and pg.LastBusFX:FindFirstChild("GuideSwitch",true)
 return {ready=g~=nil and hud:GetAttribute("Rendered")==true and me:GetAttribute("NightsPlayed")~=nil and paper~=nil,on=g~=nil and g.Enabled,beat=g and g:GetAttribute("Beat") or "",
  text=g and g:GetAttribute("Text") or "",done=g~=nil and g:GetAttribute("Done")==true,skip=g and g.Prompt.Skip.Text or "",tip=hud:GetAttribute("Tip") or "",
  owns=me:GetAttribute("GuideOwns")==true,dread=hud:GetAttribute("Dread") or 0,switch=paper and paper.Text or "",
  way=hud:GetAttribute("Waypoint"),toast=hud:GetAttribute("Toast")}
end
function does.input(kind) hud:SetAttribute("ForceInput",kind) end
function does.act(what) hud.Action:Fire(what) end
function does.guide(what) guide().Act:Fire(what) end
function does.closefuse() me:SetAttribute("FuseOpen",nil) end
function does.scare(on)
 scared=on
 if not on then
  local token=workspace["Briar Glen"].Marks:FindFirstChild("Presence") or workspace:FindFirstChild("Presence")
  token:SetAttribute("Mode","Quiet")
  token.Position=Vector3.new(0,-500,0)
 end
end
local function switches()
 local list={}
 for _,o in pg:GetDescendants() do if o.Name=="GuideSwitch" then table.insert(list,o) end end
 return list
end
function does.left()
 local n=0
 for _,o in pg:GetChildren() do if o.Name=="LastBusGuide" then n+=1 end end
 return {guis=n,switches=#switches()}
end
function does.restart()
 local s=me.PlayerScripts.FirstNight
 s.Enabled=false
 guide():Destroy()
 for _,o in switches() do o:Destroy() end
 task.wait(.2)
 s.Enabled=true
end
function does.layout()
 local fails,where={},{}
 local g=guide()
 me:SetAttribute("SupplyFlare",1) me:SetAttribute("SupplyCell",1) me:SetAttribute("SupplyThermos",1)
 for _,z in {{667,375,true},{844,390,true},{1024,768,true},{1280,720,true},{667,375,false},{844,390,false},{1024,768,false},{1280,720,false}} do
  local W,Ht,touch=z[1],z[2]-58,z[3]
  hud:SetAttribute("ForceTouch",touch or nil)
  hud:SetAttribute("TestViewport",Vector2.new(W,Ht))
  hud.Toast:Fire("Find amber fuse boxes indoors. Switch on each relay.",20)
  -- The HUD lays itself out again over a few frames after a size change: judge what it settles on, twice in a row.
  local function check()
  local fails={}
  local tag=z[1].."x"..z[2]..(touch and "T" or "K")
  local base=hud.Root.AbsolutePosition
  local function rect(o) local a=o.AbsolutePosition-base return {a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y} end
  local r=rect(g.Prompt)
  if not g.Enabled then return {tag.." hidden"},r end
  if r[1]<0 or r[2]<0 or r[1]+r[3]>W or r[2]+r[4]>Ht then table.insert(fails,tag.." off screen") end
  if r[2]>Ht*.5 then table.insert(fails,tag.." low "..math.floor(r[2])) end
  if g.Prompt.Line.TextBounds.X*1>g.Prompt.Line.AbsoluteSize.X+1 then table.insert(fails,tag.." cut text") end
  local function hit(b,name)
   if r[1]<b[1]+b[3]-1 and b[1]<r[1]+r[3]-1 and r[2]<b[2]+b[4]-1 and b[2]<r[2]+r[4]-1 then
    table.insert(fails,string.format("%s over %s (%d,%d,%d,%d on %d,%d,%d,%d)",tag,name,r[1],r[2],r[3],r[4],b[1],b[2],b[3],b[4]))
   end
  end
  for _,o in hud.Root:GetChildren() do if o:IsA("GuiObject") and o:GetAttribute("Panel") and o.Visible then hit(rect(o),o.Name) end end
  local chat=hud:GetAttribute("ChatZone")
  if chat.X>0 then hit({0,0,chat.X,chat.Y},"chat") end
  hit({W/2-5,Ht/2-5,10,10},"reticle")
  for _,path in {{"LastBusSupplies","Tray","Row"},{"LastBusField","Row"},{"LastBusSurvival","Kit"}} do
   local top=pg:FindFirstChild(path[1])
   if top and top.Enabled then
    local o=top
    for i=2,#path do o=o and o:FindFirstChild(path[i]) end
    -- The kit follows the real screen, not the test's.
    if o and o.Visible and path[1]~="LastBusSurvival" then hit(rect(o),path[1]) end
   end
  end
  if touch then
   local small=Ht<=500
   hit({0,Ht-(small and 130 or 240),small and 140 or 240,small and 130 or 240},"thumbstick")
   hit({W-(small and 95 or 170),Ht-(small and 90 or 210),small and 70 or 120,small and 70 or 120},"jump button")
  end
  return fails,r
  end
  task.wait(.5)
  local found,r
  local clean,ends=0,os.clock()+5
  repeat task.wait(.3) found,r=check() clean=#found==0 and clean+1 or 0 until clean>=2 or os.clock()>ends
  for _,e in found do table.insert(fails,e) end
  local tag=z[1].."x"..z[2]..(touch and "T" or "K")
  table.insert(where,string.format("%s@%d,%d,%dx%d",tag,r[1],r[2],r[3],r[4]))
 end
 hud:SetAttribute("ForceTouch",nil)
 hud:SetAttribute("TestViewport",nil)
 return {fails=table.concat(fails,"; "),where=table.concat(where," ")}
end
ask.OnClientInvoke=function(what,a) return does[what](a) end
]=]
if not game then
 local luau=require("@lune/luau")
 assert(luau.compile(runner) and luau.compile(reporter))
 print("X_GUIDE server and client scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("SurvivalTest",true)
workspace:SetAttribute("GuideInTests",true)
local cfg=game.ReplicatedStorage.Config
for key,value in {Intro=0,Modifier="None",Difficulty="Normal",TownEvents=false,Glimpses=0,Results=4,Round=900,
 Supplies_InTests=true,Fuse_InTests=true} do cfg:SetAttribute(key,value) end
local ask=Instance.new("RemoteFunction",game.ReplicatedStorage)
ask.Name="GuideAsk"
local errors=Instance.new("RemoteEvent",game.ReplicatedStorage)
errors.Name="GuideError"
local s=Instance.new("Script")
s.Name="GuideRunner"
s.Source=runner
s.Parent=game.ServerScriptService
local c=Instance.new("LocalScript")
c.Name="GuideObserver"
c.Source=reporter
c.Parent=game.StarterPlayer.StarterPlayerScripts
print("X_GUIDE",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_guide"))
