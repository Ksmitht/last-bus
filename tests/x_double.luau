-- Two clients: the server's choice of teammate and spot, both ways to break the double, the copying one, the limits,
-- the fallback body and cleanup. Works without render frames (the double moves on PreSimulation).
local runner=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Players=game:GetService("Players")
local test=game:GetService("StudioTestService")
local V,C=Vector3.new,CFrame.new
local flat=V(1,0,1)
local seen,notes,errors,done={},{},{},false
local stage="start"
local function finish(text)
 if done then return end
 done=true
 for _,e in errors do text..=" | "..e end
 if #errors>0 and not text:find("FAIL") then text="FAIL client errors "..text end
 test:EndTest(table.concat(notes," | ").." >> "..text)
end
task.delay(215,function() finish("FAIL timeout in "..stage) end)
game.ReplicatedStorage.DoubleReport.OnServerEvent:Connect(function(p,info)
 if info.error then if #errors<5 then table.insert(errors,info.error) end return end
 seen[p]=info
end)
local function waitFor(what,f,seconds)
 local limit=os.clock()+(seconds or 6)
 repeat if f() then return end task.wait(.05) until os.clock()>limit
 error(what,2)
end
local ok,err=pcall(function()
 waitFor("hook",function() return H.ready end,50)
 assert(H.waitTerrain(60),"terrain")
 waitFor("clients",function()
  local list=Players:GetPlayers()
  return #list==2 and seen[list[1]]~=nil and seen[list[2]]~=nil
 end,40)
 H.startRound(2)
 waitFor("night",function() return H.active() end,45)
 local night,now=H.night,H.now
 local a,b=unpack(Players:GetPlayers())
 waitFor("bodies",function() return H.playRoot(a) and H.playRoot(b) end,15)
 H.ai:rest(now(),1e6)
 for _,p in {a,b} do H.crew[p].safe=now()+1e6 H.playRoot(p).Anchored=true end
 local fn=game.ServerScriptService:WaitForChild("Double"):WaitForChild("Test")
 local function call(...) return fn:Invoke(...) end
 local function idle() waitFor("copy left behind",function() return seen[a].count==0 and seen[a].tags==0 end,4) end

 stage="limits"
 waitFor("rows",function() return call("row",a)~=nil end,5)
 assert(call("refused",a)=="opening","opening: "..tostring(call("refused",a)))
 night:SetAttribute("OpeningAt",now()-300)
 call("fresh",a)
 assert(call("refused",a)==nil,"should be free: "..tostring(call("refused",a)))
 for key,value in {Hiding=true,Fixing="Relay",Venting=true,SecurityFeed=true,FieldRoom="Underground",Status="Down",Role="Keeper"} do
  local was=a:GetAttribute(key)
  a:SetAttribute(key,value)
  local why=call("refused",a)
  a:SetAttribute(key,was)
  assert(why=="busy",key.." -> "..tostring(why))
 end
 for key,value in {Climax=true,Mode="Hunter",Quiet=now()+99,ScareAt=now(),Stare="noise",StalkPhase="Walk"} do
  local was=night:GetAttribute(key)
  night:SetAttribute(key,value)
  local why=call("refused",a)
  night:SetAttribute(key,was)
  assert(why~=nil,"allowed during "..key)
  task.wait(.25)
  call("fresh",a)
 end
 local slot=H.town.Castle.Slots:FindFirstChild("Inside")
 local home=H.playRoot(a).CFrame
 H.playRoot(a).CFrame=slot.CFrame
 assert(call("refused",a)=="busy","allowed in the castle")
 H.playRoot(a).CFrame=home
 table.insert(notes,"13 refusals")

 -- Stand A somewhere and B across town until the server finds a place.
 local nav={}
 for _,q in H.nav() do if not q:GetAttribute("Ford") then table.insert(nav,q.Position) end end
 local rng=Random.new(11)
 rng:Shuffle(nav)
 local function stand(p,pos,yaw)
  local g=H.ground(pos,3) or pos-V(0,3,0)
  H.playRoot(p).CFrame=C(g+V(0,3,0))*CFrame.Angles(0,yaw or 0,0)
 end
 local function look(at)
  local r=H.playRoot(a)
  r.CFrame=CFrame.lookAt(r.Position,V(at.X,r.Position.Y,at.Z))
 end
 local function away(pos)
  local best,bd
  for _,q in nav do local d=(q-pos).Magnitude if not bd or d>bd then best,bd=q,d end end
  stand(b,best)
 end
 local function put(variant,own)
  idle()
  a:SetAttribute("LightOn",false)
  local why
  for i=1,math.min(#nav,45) do
   stand(a,nav[i])
   away(nav[i])
   for turn=0,3 do
    stand(a,nav[i],turn*math.pi/2)
    call("fresh",a)
    local data
    data,why=call("stage",a,own or false,"Street",variant)
    if data then
     waitFor("not drawn "..variant,function() return seen[a].count==1 and seen[a].scene=="Show" and seen[a].name=="Double" and seen[a].pos~=nil end,5)
     return data
    end
   end
   task.wait()
  end
  error("no street spot: "..tostring(why))
 end

 stage="choice"
 stand(a,nav[1])
 stand(b,nav[1]+V(6,0,0))
 call("fresh",a)
 local none,why=call("stage",a,false,"Street","Still")
 assert(none==nil and why=="mate","copied someone right there: "..tostring(why))
 local data=put("Still")
 local r,q=H.playRoot(a),H.playRoot(b)
 local d=((data.pos-r.Position)*flat)
 assert(data.who==b and (q.Position-r.Position).Magnitude>70,"wrong teammate")
 assert(d.Magnitude>=22 and d.Magnitude<=47 and r.CFrame.LookVector:Dot(d.Unit)>.49,"bad spot "..d.Magnitude)
 local floor=H.ground(data.pos,3)
 assert(floor and (floor-data.pos).Magnitude<.6,"not on the ground")
 assert(call("refused",a)=="active")
 local s=seen[a]
 assert(s.name=="Double" and s.solid==0 and s.scripts==0 and s.extras==0,("unsafe copy solid=%d scripts=%d extras=%d %s"):format(s.solid,s.scripts,s.extras,s.what))
 assert(s.tag==b.DisplayName,"tag "..tostring(s.tag))
 assert(s.rigged,"copy has no joints")
 assert(math.abs(s.pos.Y-H.playRoot(b).Position.Y+(H.ground(H.playRoot(b).Position).Y-data.pos.Y))<1.2,"height "..tostring(s.pos))
 assert(seen[b].count==0,"the other player sees it too")
 table.insert(notes,("%s copied at %d studs, one viewer"):format("teammate",d.Magnitude//1))

 stage="light"
 look(data.pos)
 task.wait(3)
 assert(call("active",a),"broke without a torch: "..tostring(call("row",a).ended))
 a:SetAttribute("LightOn",true)
 waitFor("torch does nothing",function() return not call("active",a) end,3)
 assert(call("row",a).ended=="Lit",call("row",a).ended)
 waitFor("no break",function() return seen[a].scene=="Break" end,3)
 waitFor("limbs never stretched: "..tostring(seen[a].stretch),function() return seen[a].stretch>1.5 end,3)
 idle()
 assert(a:GetAttribute("Status")=="Playing" and H.ai.state=="Quiet","it had consequences")
 table.insert(notes,"torch breaks it")

 stage="near"
 data=put("Wave")
 a:SetAttribute("ReduceFlicker",true)
 stand(a,data.pos+((H.playRoot(a).Position-data.pos)*flat).Unit*10+V(0,3,0))
 waitFor("walked up to it",function() return call("row",a).ended=="Near" end,3)
 waitFor("no break",function() return seen[a].scene=="Break" end,3)
 idle()
 assert(seen[a].stretch<1.01,"stretched with reduced motion")
 a:SetAttribute("ReduceFlicker",false)
 table.insert(notes,"closeness breaks it, calm version")

 stage="copying"
 data=put("Mirror")
 task.wait(1.2)
 local from,mine=seen[a].pos,H.playRoot(a).CFrame
 local line=((mine.Position-data.pos)*flat).Unit
 local side=line:Cross(V(0,1,0))
 -- Whichever way there is room.
 local moved
 for _,sign in {1,-1} do
  H.playRoot(a).CFrame=mine+side*3*sign
  local limit=os.clock()+2.5
  repeat
   task.wait(.05)
   local m=((seen[a].pos-from)*flat):Dot(side)*sign
   if m>2.5 then moved=m end
  until moved or os.clock()>limit
  if moved then break end
  H.playRoot(a).CFrame=mine
  task.wait(1)
 end
 assert(moved and moved<3.5,"did not step along: "..tostring(moved).." "..tostring(seen[a].pos-from))
 assert(seen[a].lag and seen[a].lag>.3 and seen[a].lag<1,"delay "..tostring(seen[a].lag))
 table.insert(notes,("copies a step %.2f s late"):format(seen[a].lag))

 stage="mate returns"
 b:SetAttribute("Hiding",true)
 waitFor("stayed after they hid",function() return call("row",a).ended=="Cut" end,2)
 b:SetAttribute("Hiding",false)
 idle()
 table.insert(notes,"gone when the teammate is")

 stage="fallback"
 workspace:SetAttribute("DoubleNoClone",true)
 data=put("Still")
 s=seen[a]
 assert(s.solid==0 and s.scripts==0 and s.extras==0 and s.tag==b.DisplayName,"unsafe fallback "..s.what)
 look(data.pos)
 task.wait(1.7)
 a:SetAttribute("LightOn",true)
 waitFor("fallback break",function() return call("row",a).ended=="Lit" end,3)
 idle()
 workspace:SetAttribute("DoubleNoClone",nil)
 table.insert(notes,"fallback "..(s.rigged and "avatar" or "figure"))

 stage="own"
 data=put("Still",true)
 assert(data.who==a and seen[a].tag==nil and seen[a].solid==0,"own copy")
 night:SetAttribute("Climax",true)
 idle()
 night:SetAttribute("Climax",false)
 table.insert(notes,"own copy, final run clears it")

 stage="director"
 call("fresh",a)
 local pos=H.playRoot(a).Position
 a:SetAttribute("DoubleWanted",now()-30)
 task.wait(2.3)
 assert(not call("active",a),"acted on a stale request")
 a:SetAttribute("DoubleWanted",now())
 waitFor("ignored the Director",function() return call("active",a) end,5)
 assert(a:GetAttribute("DoubleWanted")==nil and now()-night:GetAttribute("ScareAt")<3,"request not cleared")
 assert(call("row",a).count==1)
 table.insert(notes,"Director")

 stage="indoors"
 local tried,found={Window=0,Hall=0},{Window=0,Hall=0}
 -- A room is wherever there is a floor and a roof on the inner side of a pane.
 for _,pane in H.town.Windows:GetChildren() do
  if not pane:IsA("BasePart") or found.Window>0 and found.Hall>0 then continue end
  local inward=pane.CFrame.LookVector
  local g=H.ground(pane.Position+inward*8,0,8)
  if not g or pane.Position.Y-g.Y>7 or not workspace:Raycast(g+V(0,3,0),V(0,14,0),H.rays()) then continue end
  away(g)
  for _,kind in {"Window","Hall"} do
   if found[kind]>0 or tried[kind]>160 then continue end
   for turn=0,3 do
    H.playRoot(a).CFrame=CFrame.lookAt(g+V(0,3,0),g+V(0,3,0)-inward)*CFrame.Angles(0,turn*math.pi/2,0)
    call("fresh",a)
    tried[kind]+=1
    local got=call("stage",a,false,kind,"Still")
    if got then
     found[kind]+=1
     local roof=workspace:Raycast(got.pos+V(0,3,0),V(0,14,0),H.rays())~=nil
     assert(roof==(kind=="Hall"),kind.." is on the wrong side")
     break
    end
   end
  end
  task.wait()
 end
 call("fresh",a)
 idle()
 assert(found.Window>0 and found.Hall>0,("no indoor spots: window %d/%d hall %d/%d"):format(found.Window,tried.Window,found.Hall,tried.Hall))
 table.insert(notes,"window and hallway")

 stage="cap"
 put("Still")
 b:SetAttribute("Hiding",true)
 idle()
 b:SetAttribute("Hiding",false)
 assert(call("refused",a)=="gap","gap: "..tostring(call("refused",a)))
 call("cap",a)
 assert(call("refused",a)=="limit","limit: "..tostring(call("refused",a)))
 table.insert(notes,"cap")

 stage="round end"
 put("Still")
 night:SetAttribute("Phase","Results")
 idle()
 assert(call("row",a)==nil,"count kept")
 table.insert(notes,"cleanup")
end)
finish(ok and "OK" or "FAIL "..stage.." "..tostring(err))
]=]
local reporter=[=[
local me=game.Players.LocalPlayer
local report=game.ReplicatedStorage:WaitForChild("DoubleReport")
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("Double") or message:find("Double") then report:FireServer({error=message}) end
end)
game:GetService("LogService").MessageOut:Connect(function(message)
 if message:find("Last Bus double") then report:FireServer({error=message}) end
end)
local folder=workspace:WaitForChild("Doubles")
local gui=me:WaitForChild("PlayerGui")
local id,model,body,sizes,stretch,mine0,his0,mineAt,lag=0
local function root() return me.Character and me.Character:FindFirstChild("HumanoidRootPart") end
local function sample()
 local m=folder:FindFirstChild("Double")
 if m~=model then
  model=m
  if m then
   id+=1
   sizes,stretch,mineAt,lag={},1,nil,nil
   mine0,his0=root() and root().Position,nil
   for _,o in m:GetDescendants() do if o:IsA("BasePart") and (o.Name:find("Arm") or o.Name:find("Leg")) then sizes[o]=o.Size.Y end end
   body=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Centre")
  end
 end
 if not m or not body then return end
 for o,y in sizes do stretch=math.max(stretch,o.Size.Y/y) end
 his0=his0 or body.Position
 local r=root()
 if r and mine0 then
  if not mineAt and (r.Position-mine0).Magnitude>1 then mineAt=os.clock() end
  if mineAt and not lag and (body.Position-his0).Magnitude>1 then lag=os.clock()-mineAt end
 end
end
game:GetService("RunService").Heartbeat:Connect(sample)
while true do
 task.wait(.08)
 local info={count=#folder:GetChildren(),tags=0,scene=folder:GetAttribute("Scene"),solid=0,scripts=0,extras=0,what="",stretch=stretch or 1,lag=lag,id=id,rigged=false}
 for _,o in gui:GetChildren() do
  if o.Name=="DoubleTag" then info.tags+=1 info.tag=o:FindFirstChild("Name") and o:FindFirstChild("Name").Text end
 end
 if model and model.Parent then
  info.name=model.Name
  info.pos=body and body.Position
  for _,o in model:GetDescendants() do
   if o:IsA("BasePart") and (o.CanCollide or o.CanTouch or o.CanQuery) then info.solid+=1 info.what..=o.Name.." "
   elseif o:IsA("LuaSourceContainer") then info.scripts+=1
   elseif o:IsA("ProximityPrompt") or o:IsA("Sound") or o:IsA("Light") or o:IsA("BillboardGui") or o:IsA("Animator") then info.extras+=1 info.what..=o.Name.." "
   elseif o.Name=="Neck" and (o:IsA("Motor6D") or o:IsA("AnimationConstraint")) then info.rigged=true end
  end
 end
 report:FireServer(info)
end
]=]
if not game then
 local luau=require("@lune/luau")
 assert(luau.compile(runner) and luau.compile(reporter))
 print("X_DOUBLE server and client scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("DoubleInTests",true)
local cfg=game.ReplicatedStorage.Config
for key,value in {Intro=0,Modifier="None",Difficulty="Normal",TownEvents=false,Glimpses=0,Round=700} do cfg:SetAttribute(key,value) end
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="DoubleReport"
local s=Instance.new("Script")
s.Name="DoubleRunner"
s.Source=runner
s.Parent=game.ServerScriptService
local c=Instance.new("LocalScript")
c.Name="DoubleObserver"
c.Source=reporter
c.Parent=game.StarterPlayer.StarterPlayerScripts
print("X_DOUBLE",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2,"x_double"))
