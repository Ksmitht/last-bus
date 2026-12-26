-- Run in Lune for rules and animation, in Studio for one live client.
if not game then
 local fs=require("@lune/fs")
 local luau=require("@lune/luau")
 local rb=require("@lune/roblox")
 local V,C=rb.Vector3.new,rb.CFrame.new
 local function obj(t)
  t=t or {}
  function t:GetAttribute(k) return self[k] end
  function t:SetAttribute(k,v) self[k]=v end
  return t
 end
 local time=100
 local env={Vector3=rb.Vector3,CFrame=rb.CFrame,Random={new=function() return {NextNumber=function(_,a) return a or .75 end} end},
  workspace=obj({GetServerTimeNow=function() return time end}),Instance={}}
 local function load(path)
  return luau.load(fs.readFile(path),{environment=env,injectGlobals=true})()
 end
 local onBeam
 env.Instance.new=function() return {OnServerEvent={Connect=function(_,f) onBeam=f end}} end
 local K={}
 load("src/server/Haunts.luau")(K)
 local p,q=obj({LightOn=true}),obj({})
 local root={Position=V(0,3,0),CFrame=C(0,3,0)}
 local ceiling={Position=V(0,12,-9),Size=V(7,.1,19),CFrame=C(),Name="Ceiling",Parent=true,IsA=function() return true end}
 local door={Position=V(0,0,-19),Name="DoorWatch",Parent=true,IsA=function() return true end}
 local parts={GetDescendants=function() return {ceiling,door} end}
 local scene={FindFirstChild=function() return parts end}
 local occupied,blocked=false,false
 local ai=setmetatable({town={FindFirstChild=function() return scene end},night=obj({Phase="Night"}),state="Quiet",startTime=0,
  crew={[p]={safe=0},[q]={safe=0}},token={},root=function(who) return who==p and root end,
  clear=function() return not blocked end,nav={V(0,3,-32)},sightings=0,lastSearch=0,searches=0,
  crowded=function() return occupied end,focus=function() end,cry=function() end,trait=function(_,_,v) return v end,
  mode=function(self,kind) self.state=kind self.haunt=nil end,rest=function(self) self:mode("Quiet") end,
  standable=function() return true end,ground=function(_,v) return v end,act=function(self,k) self.actKind=k end,
  stare=function(self,_,player,why) self:mode("Stare") self.why=why self.target=player return true end,
  searchHide=function(_,_,need) return need==2 end},{__index=K})
 ai:resetHaunts()
 assert(#ai.fear.doors==1 and #ai.fear.ceilings==1 and onBeam)
 local bed,other,ward={Name="Under bed"},{Name="Under bed"},{Name="Wardrobe"}
 ai.crew[p].hiding=bed ai.crew[q].hiding=other ai:rememberHides() ai:rememberHides()
 assert(not ai:habit(bed) and not ai:habit(other),"mixed players or ticks")
 ai.crew[p].hiding=nil ai:rememberHides()
 ai.crew[p].hiding=other ai:rememberHides()
 assert(ai:habit(other) and ai:followHabit(time))
 ai.lastSearch=time-5 assert(not ai:followHabit(time))
 ai.crew[p].hiding=ward ai:rememberHides()
 assert(not ai:habit(ward))
 p.HoldingBreath=true ai.crew[p].breath=time+3
 assert(ai:heldStill(p,time) and not ai:heldStill(p,time+4))
 ai.crew[p].drag=time+1 assert(not ai:heldStill(p,time))
 ai.despairStage=3 assert(not ai:heldStill(p,time+2))
 ai.crew[p].hiding=nil
 ai.climaxOn=true assert(not ai:stageHaunt(time,p,"Ceiling"))
 ai.climaxOn=false
 assert(not ai:stageHaunt(50,p,"Ceiling"),"too soon")
 blocked=true assert(not ai:stageHaunt(time,p,"Doorway"))
 blocked=false occupied=true assert(not ai:stageHaunt(time,p,"Sprawl"))
 occupied=false
 for _,kind in {"Ceiling","Doorway","Sprawl"} do
  assert(ai:stageHaunt(time,p,kind),kind)
  local scene=ai.haunt
  ai.token.Position=ai.token.CFrame.Position
  assert(ai:hauntStep(time+scene.duration/2,.1))
  if kind=="Ceiling" then assert((ai.token.CFrame.Position-(ceiling.Position-V(0,3.1,0))).Magnitude<.01) end
  ai:hauntStep(time+scene.duration,.1)
  assert(ai.state=="Quiet")
  time+=100
 end
 assert(ai:stageHaunt(time,p,"Doorway"))
 ai.token.Position=ai.token.CFrame.Position
 local dir=(ai.token.Position+V(0,2.1,0)-root.Position-V(0,1.4,0)).Unit
 onBeam(p,"not a vector") onBeam(p,V(2,0,0)) onBeam(p,V(0/0,0,0))
 assert(not ai.fear.beams[p])
 onBeam(p,dir)
 assert(ai:litFace(p,time) and not ai:litFace(p,time+.5))
 p.LightOn=false assert(not ai:litFace(p,time)) p.LightOn=true
 p.SecurityFeed=true assert(not ai:litFace(p,time)) p.SecurityFeed=nil
 blocked=true assert(not ai:litFace(p,time)) blocked=false
 for i=1,4 do
  ai:hauntStep(time,.2)
  assert(ai.state=="Doorway")
  time+=.2 onBeam(p,dir)
 end
 ai:hauntStep(time,.2)
 assert(ai.state=="Stare" and ai.why=="beam" and ai.actKind=="Flinch")
 local n=ai.night
 ai.lureSeen=0 ai.chaseStart=time-1 n.BottleAt=time n.LureTime=time
 n.LurePos=V(0,-165,-8) assert(not ai:divertToBottle(time))
 n.LurePos=V(0,0,-120) assert(not ai:divertToBottle(time))
 n.LurePos=V(0,0,-37) ai.climaxOn=true assert(not ai:divertToBottle(time))
 ai.climaxOn=false ai.onRest=true assert(not ai:divertToBottle(time))
 ai.onRest=nil assert(not ai:divertToBottle(time+6.1))
 assert(ai:divertToBottle(time) and ai.goal==n.LurePos and not ai:divertToBottle(time))
 ai:resetHaunts()
 assert(not ai:habit(other) and not ai.night.BeamProvoked)
 print("Haunts OK - memory, breath, scene selection, motion, torch, diversions, reset")
 -- Pose the actual fallback body with a stand-in renderer. Inspect each bone.
 local world=rb.Instance.new("Folder")
 env.workspace=world
 env.Enum,env.Instance,env.Color3=rb.Enum,rb.Instance,rb.Color3
 local storage={WaitForChild=function(_,name) return name=="ValleyArt" and world or name end}
 env.game={GetService=function() return storage end}
 env.require=function() return {} end
 env.task={spawn=function() end}
 env.RaycastParams={new=function() return {} end}
 local source=fs.readFile("src/Effigy.luau")
 local count=0
 local top,bottom
 env.bulk=function(_,objs,poses)
  assert(#objs==#poses and #poses>45)
  top,bottom=-math.huge,math.huge
  for _,f in poses do
   for _,v in {f:GetComponents()} do assert(math.abs(v)<100,"invalid transform") end
   top,bottom=math.max(top,f.Y),math.min(bottom,f.Y)
  end
  count+=1
 end
 source=source:gsub("workspace:BulkMoveTo%(","bulk(workspace,")
 source=source:gsub("workspace%.CurrentCamera","nil")
 local draw=luau.load(source,{environment=env,injectGlobals=true})()
 local token=obj({Position=V(0,3.1,0)})
 for _,kind in {"Sprawl","Watch","Ceiling","Doorway"} do
  token.Mode=kind
  token.Position=V(0,kind=="Ceiling" and 8.9 or 3.1,0)
  token.CFrame=C(token.Position)
  for i=1,55 do
   draw(token,1/30)
   if i==25 then
    local echo=draw.newEcho()
    assert(#echo:GetChildren()>40)
    for _,part in echo:GetChildren() do assert(part.Anchored and not part.CanCollide and not part.CanQuery) end
    echo:Destroy()
   end
  end
  print(kind,math.round(bottom*10)/10,math.round(top*10)/10)
  if kind=="Sprawl" then assert(top<3 and bottom> -1.1) end
  if kind=="Ceiling" then assert(top<13 and bottom>5) end
  if kind=="Watch" then assert(top>8) end
 end
 assert(count==220)
 print("X_FEAR offline >> OK")
 return
end

local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("FearInTests",true)
local cfg=game.ReplicatedStorage.Config
for k,v in {Intro=0,Modifier="None",Glimpses=0,TownEvents=false,Round=600} do cfg:SetAttribute(k,v) end
local remote=Instance.new("RemoteEvent")
remote.Name="FearTest"
remote.Parent=game.ReplicatedStorage
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService.Hook)
local RS=game.ReplicatedStorage
local test=game:GetService("StudioTestService")
local state={}
local checks,issues={},{}
local done=false
local stage="start"
local function finish(problem)
 if done then return end
 done=true
 if problem then table.insert(issues,tostring(problem).." "..tostring(state.diag)) end
 for _,v in state.errors or {} do table.insert(issues,tostring(v)) end
 test:EndTest(table.concat(checks," | ").." >> "..(#issues==0 and "OK" or "FAIL "..stage.." "..table.concat(issues,"; ")))
end
task.delay(150,function() finish("timeout") end)
RS.FearTest.OnServerEvent:Connect(function(_,s) state=s end)
local function waitFor(seconds,what,f)
 local start=os.clock()
 repeat
  if f() then return end
  task.wait(.06)
 until os.clock()-start>seconds
 error(what,2)
end
local ok,err=pcall(function()
 waitFor(35,"server not ready",function() return H.ready end)
 assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"no terrain")
 H.startRound(1)
 waitFor(28,"start",function() return H.active() and H.ai.fear end)
 local p=game.Players:GetPlayers()[1]
 local ai,town,night,now=H.ai,H.town,H.night,H.now
 local root=H.playRoot(p)
 root.Anchored=true
 H.crew[p].safe=now()+500
 ai:rest(now(),1000)
 ai.noiseAt=now()+500
 ai.forceAttack=false
 local V=Vector3.new
 local props=town.Expansion.Fears
 local function aim(from,to)
  root.CFrame=CFrame.lookAt(from,V(to.X,from.Y,to.Z))
  RS.FearTest:FireClient(p,from+V(0,1.4,0),to)
 end
 stage="art"
 waitFor(20,"client script",function() return state.ready end)
 assert(town["Last Bus"]:FindFirstChild("PassengerSpot") and RS.PolishArt.Coach:FindFirstChild("PassengerSpot"),"seat")
 assert(#ai.fear.ceilings>0 and #ai.fear.doors>0 and props:FindFirstChild("Mannequin"),"missing markers")
 -- The streamed mesh rig combines the fallback's individual bones and teeth.
 assert(state.complete and state.solid==0,("echo pieces=%d unsafe=%d"):format(state.echo,state.solid))
 table.insert(checks,"echo "..state.echo.." pieces")
 stage="doorway"
 waitFor(12,"torch didn't enable",function() return state.beam and p:GetAttribute("LightOn") end)
 -- Look back toward a shop entrance from inside its central aisle.
 local started=false
 for _,door in ai.fear.doors do
  local point=door.Position+V(0,3.1,0)
  aim(point-door.CFrame.LookVector*14,point+V(0,2.1,0))
  ai.fear.nextScene=0
  if ai:stageHaunt(now(),p,"Doorway") then started=true break end
 end
 assert(started,"no reachable door")
 local deadline=now()+5
 repeat task.wait(.05) until night:GetAttribute("BeamProvoked") or now()>deadline
 local beam=ai.fear.beams[p]
 assert(night:GetAttribute("BeamProvoked"),("client never lit the face; server=%s dir=%s aim=%s since=%s clear=%s"):format(
  ai.state,tostring(root.CFrame.LookVector),tostring(beam and beam.dir),tostring(beam and beam.since),tostring(ai:litFace(p,now()))))
 assert(ai.state=="Stare" and night:GetAttribute("Stare")=="beam" and ai.stareInfo.decide-ai.stareInfo.start>=3,"no stare grace")
 table.insert(checks,"doorway, real torch and stare")
 ai:unstare(now(),"test")
 ai:rest(now(),1000)
 stage="ceiling"
 started=false
 for _,roof in ai.fear.ceilings do
  local point=roof.Position-V(0,3.1,0)
  aim(point-V(0,5.5,0)+roof.CFrame.LookVector*6,point)
  ai.fear.nextScene=0
  if ai:stageHaunt(now(),p,"Ceiling") then started=true break end
 end
 assert(started,"no usable ceiling")
 local start=ai.token.Position
 waitFor(2,"stuck overhead",function() return (ai.token.Position-start).Magnitude>1 and ai.state=="Ceiling" end)
 waitFor(6,"no rest",function() return ai.state=="Quiet" end)
 ai:rest(now(),1000)
 table.insert(checks,"ceiling traversal")
 for _,name in {"Mirror","TV"} do
  stage=name
  local part=assert(props:FindFirstChild(name),name)
  aim(part.Position+part.CFrame.LookVector*5-V(0,1.4,0),part.Position)
  waitFor(8,name.." not on camera",function() return state.scene==name and state.view end)
  waitFor(8,name.." stayed on",function() return state.scene~=name end)
  table.insert(checks,name.." and cleanup")
 end
 stage="footprints"
 local mark=props.Print.Position
 aim(mark+V(0,3,5),mark)
 waitFor(6,"no print",function() return state.tracks>0 end)
 p:SetAttribute("LightOn",false)
 waitFor(2,"visible in the dark",function() return state.tracks==0 end)
 table.insert(checks,"torch-only prints")
end)
if ok then finish() else finish(err) end
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="TestViewer"
client.Source=[=[
local errors={}
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if #errors<5 and (trace:find("Fears") or trace:find("Effigy") or trace:find("Nightfall")) then table.insert(errors,message) end
end)
local remote=game.ReplicatedStorage:WaitForChild("FearTest")
local run=game:GetService("RunService")
local at
local frames=0
remote.OnClientEvent:Connect(function(from,to)
 at=CFrame.lookAt(from,to)
 -- The hidden Studio client can run with no render jobs. Set the test
 -- observer's camera now so Heartbeat can still sample its real look vector.
 workspace.CurrentCamera.CFrame=at
end)
run:BindToRenderStep("TestAim",Enum.RenderPriority.Last.Value+2,function()
 frames+=1
 if at then workspace.CurrentCamera.CFrame=at end
end)
local set=workspace:WaitForChild("Apparitions")
local props=workspace:WaitForChild("Briar Glen"):WaitForChild("Expansion"):WaitForChild("Fears")
local echo=require(game.ReplicatedStorage:WaitForChild("Effigy")).newEcho()
local n,bad=0,0
local counts={}
for _,p in echo:GetChildren() do
 n+=1
 counts[p.Name]=(counts[p.Name] or 0)+1
 if p.CanQuery or p.CanTouch or p.CanCollide or not p.Anchored then bad+=1 end
end
local complete=counts.Cranium==1 and counts.Palm==2 and counts.Pinpoint==2 and counts.Overcoat==1
 and ((counts.Teeth==1 and n==36) or (counts.Molar and n>40))
echo:Destroy()
while task.wait(.15) do
 local tracks=0
 for _,o in set:GetChildren() do if o.Name=="Spoor" then tracks+=1 end end
 local torch=workspace:FindFirstChild("Torch")
 local spot=torch and torch:FindFirstChildWhichIsA("SpotLight")
 local token=workspace["Briar Glen"].Marks:FindFirstChild("Presence")
 local cam=workspace.CurrentCamera.CFrame
 local me=game.Players.LocalPlayer
 local info=("light=%s enabled=%s token=%s cam=%s dist=%s film=%s"):format(tostring(me:GetAttribute("LightOn")), tostring(spot and spot.Enabled),
   tostring(token and token:GetAttribute("Mode")),tostring(cam.LookVector),tostring(token and (token.Position-cam.Position).Magnitude),tostring(me:GetAttribute("BusFilm")))
 info..=" frames="..frames.." HUD="..tostring(me.PlayerGui:FindFirstChild("LastBus") and me.PlayerGui.LastBus:GetAttribute("Layout"))
 remote:FireServer({ready=true,errors=errors,scene=set:GetAttribute("Scene"),echo=n,complete=complete,solid=bad,tracks=tracks,
  diag=info,beam=spot and spot.Enabled,
  view=props:FindFirstChildWhichIsA("ViewportFrame",true)~=nil})
end
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
local result
task.spawn(function()
 local ok,s=pcall(function() return test:ExecuteMultiplayerTestAsync(1,"x_fear") end)
 result=ok and tostring(s) or "FAIL "..tostring(s)
end)
local start=os.clock()
repeat task.wait(.2) until result or os.clock()-start>175
print("X_FEAR",result or "FAIL no result")

