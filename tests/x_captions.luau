-- Captions. In Lune: the wording, hearing, direction, grouping and priority rules. In Studio: one live client in a real
-- round, with real Score sounds, the saved setting, silences, four screen sizes and cleanup.
local server=[=[
local H=require(game.ServerScriptService.Hook)
local RS=game.ReplicatedStorage
local service=game:GetService("StudioTestService")
local done=false
local function finish(s) if not done then done=true service:EndTest(s) end end
task.delay(170,function() finish("FAIL timeout") end)
local function waitFor(seconds,what,f)
 local start=os.clock()
 repeat
  if f() then return end
  task.wait(.06)
 until os.clock()-start>seconds
 error(what,2)
end
local ready=false
RS.CaptionTest.OnServerEvent:Connect(function(p,what,a,b)
 if what=="ready" then ready=true
 elseif what=="done" then finish(a)
 elseif what=="saved" then
  local d=H.Progress.data[p]
  RS.CaptionTest:FireClient(p,"saved",d and d.Captions,H.Progress.dirty[p]~=nil)
 elseif what=="kit" then H.night.Survival:FireAllClients(a,b)
 elseif what=="field" then H.night.Field:FireAllClients(a,b) end
end)
local ok,err=pcall(function()
 waitFor(35,"server not ready",function() return H.ready end)
 assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"no terrain")
 H.startRound(1)
 waitFor(28,"no round",function() return H.active() end)
 local p=game.Players:GetPlayers()[1]
 H.crew[p].safe=H.now()+900
 H.ai:rest(H.now(),900)
 H.ai.nextGlimpse=math.huge
 waitFor(20,"no client",function() return ready end)
 RS.CaptionTest:FireClient(p,"go")
end)
if not ok then finish("FAIL "..tostring(err)) end
]=]
local client=[=[
local RS=game.ReplicatedStorage
local remote=RS:WaitForChild("CaptionTest")
local me=game.Players.LocalPlayer
local night=RS:WaitForChild("Night")
local pg=me:WaitForChild("PlayerGui")
local checks,errors={},{}
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("Captions") or trace:find("Score") or trace:find("Nightfall") then table.insert(errors,message) end
end)
local go,saved,dirty=false,nil,nil
remote.OnClientEvent:Connect(function(what,a,b) if what=="go" then go=true else saved,dirty=a,b end end)
local score=require(RS:WaitForChild("Score"))
local Rules=require(RS:WaitForChild("CaptionRules"))
local V=Vector3.new
local eye=V(0,3000,0) -- out of earshot of the live town
local view=CFrame.new(eye)
local hold=false
game:GetService("RunService").Heartbeat:Connect(function()
 if not hold then return end
 local cam=workspace.CurrentCamera
 cam.CameraType=Enum.CameraType.Scriptable
 cam.CFrame=view
end)
local function lines()
 local gui=pg:FindFirstChild("LastBusCaptions")
 local out={}
 if not gui or not gui.Enabled then return out end
 for _,l in gui.Lines:GetChildren() do if l:IsA("TextLabel") and l.Visible then table.insert(out,l) end end
 table.sort(out,function(a,b) return a.LayoutOrder<b.LayoutOrder end)
 return out
end
local function text()
 local t={}
 for _,l in lines() do table.insert(t,l.Text) end
 return table.concat(t," / ")
end
local function has(s) for _,l in lines() do if l.Text==s then return true end end return false end
local function await(what,f,seconds)
 local stop=os.clock()+(seconds or 2)
 repeat
  local v=f()
  if v then return v end
  task.wait()
 until os.clock()>stop
 error(what.." | lines: "..text(),2)
end
local function reset()
 me:SetAttribute("Captions",false)
 task.wait(.1)
 assert(#lines()==0,"lines left after switching off")
 me:SetAttribute("Captions",true)
 task.wait(.1)
end
local stands={}
local function stand(offset)
 local p=Instance.new("Part")
 p.Name="Caption stand" p.Anchored=true p.CanCollide=false p.Transparency=1 p.Size=V(1,1,1)
 p.Position=eye+offset
 p.Parent=workspace
 table.insert(stands,p)
 return p
end
local function never(what,seconds)
 local stop=os.clock()+(seconds or .8)
 repeat
  assert(#lines()==0,what.." | lines: "..text())
  task.wait()
 until os.clock()>stop
end
local stage="start"
local function run()
 local hud=pg:WaitForChild("LastBus",30)
 repeat task.wait(.1) until hud:GetAttribute("Rendered") or hud:GetAttribute("Layout")
 remote:FireServer("ready")
 await("no go",function() return go end,40)
 await("not night",function() return night:GetAttribute("Phase")=="Night" end,20)
 hold=true
 task.wait(1)
 stage="off"
 assert(me:GetAttribute("Captions")==false,"captions are not off by default")
 assert(score.captions==nil,"listening while off")
 score.door(stand(V(9,0,0)),true)
 never("caption while off")
 local settings=hud.Root.SettingsPanel
 assert(settings:FindFirstChild("Captions") and settings.CaptionHint.Text~="","no setting")
 -- Exactly what the settings button sends.
 night.Signal:FireServer("Setting","Captions",true)
 await("setting did not come back",function() return me:GetAttribute("Captions")==true end,4)
 remote:FireServer("saved")
 await("not saved",function() return saved==true and dirty==true end,4)
 assert(score.captions~=nil,"not listening while on")
 table.insert(checks,"off by default and idle, saved when on")
 stage="direction"
 for _,case in {{V(12,0,0),"right"},{V(-12,0,0),"left"},{V(0,0,-12),"ahead"},{V(0,0,12),"behind you"},{V(0,13,-2),"above"},{V(0,-13,2),"below"}} do
  reset()
  score.door(stand(case[1]),true)
  await("door "..case[2],function() return has("A door creaks, "..case[2]) end)
 end
 -- Relative to the camera, not the map; also while looking at the floor.
 view=CFrame.new(eye)*CFrame.Angles(0,-math.pi/2,0)*CFrame.Angles(-1.3,0,0)
 task.wait(.15)
 reset()
 score.door(stand(V(12,0,0)),true)
 await("turned",function() return has("A door creaks, ahead") end)
 view=CFrame.new(eye)
 task.wait(.15)
 table.insert(checks,"6 directions, camera relative")
 stage="range"
 reset()
 score.door(stand(V(56,0,0)),true)
 score.event("Phone",eye+V(139,0,0))
 score.event("Mimic",eye+V(400,0,0))
 hud.Caption:Fire("Bones crack",eye+V(4,0,0))
 hud.Caption:Fire("A refrigerator hums",eye+V(4,0,0))
 never("captioned something nobody could hear",1.9)
 score.step(eye-V(0,5,0),Enum.Material.Concrete,13,true,true)
 score.step(eye-V(0,5,0),Enum.Material.Concrete,13,true,false)
 never("captioned own feet")
 -- A recording this device couldn't load keeps its caption, within its own range.
 local broken={Splash=score.failed.Splash,Wade=score.failed.Wade}
 score.failed.Splash,score.failed.Wade=true,true
 score.splash(eye+V(66,-3,0))
 never("splash beyond earshot",.5)
 score.splash(eye+V(20,-3,0))
 await("splash without a recording",function() return has("Splashing through water, right") end)
 score.failed.Splash,score.failed.Wade=broken.Splash,broken.Wade
 table.insert(checks,"range, silence and own steps stay blank, missing recordings still captioned")
 stage="grouping"
 reset()
 local left=stand(V(-14,0,0))
 for _=1,6 do score.door(left,true) task.wait(.12) end
 await("repeats",function() return has("A door creaks, left") end)
 assert(#lines()==1,"repeats not grouped: "..text())
 score.door(stand(V(14,0,0)),true)
 await("second door",function() return has("A door creaks, left") and has("A door creaks, right") end)
 assert(#lines()==2,text())
 await("old lines stay",function() return #lines()==0 end,6)
 table.insert(checks,"repeats grouped, two places kept apart, faded")
 stage="steps"
 reset()
 score.step(eye+V(8,-5,0),Enum.Material.Concrete,13,true,false)
 await("teammate steps",function() return has("Footsteps, right") end)
 local token=stand(V(-10,-2,0))
 token:SetAttribute("Mode","Hunt")
 for _=1,30 do score.update(1/30,10,true,true,token,true) task.wait(.035) end
 assert(text():find("Heavy running footsteps, left",1,true),"his steps: "..text())
 token:Destroy()
 table.insert(checks,"his steps told apart by weight and pace")
 stage="priority"
 reset()
 score.door(stand(V(-14,0,0)),true)
 score.event("Dog",eye+V(0,0,-20))
 score.event("Lamp",eye+V(20,0,0))
 await("three lines",function() return #lines()==3 end)
 task.wait(.3)
 score.cry("Click",eye+V(0,0,15),workspace:GetServerTimeNow())
 await("danger",function() return has("A jaw clicks twice, behind you") end)
 assert(#lines()==3,"more than three lines")
 table.insert(checks,"three lines, danger first")
 stage="mimic"
 reset()
 score.event("Mimic",eye+V(-20,0,0))
 score.event("Help",eye+V(20,0,0))
 -- While the plea's recording is missing, Score calls out instead, and the caption says that.
 local plea=(require(RS.Sounds).CallerHelp and not score.failed.CallerHelp) and "A voice cries “Help me!”, right" or "A voice calls out, right"
 await("mimic",function() return has("A voice calls out, left") and has(plea) end)
 table.insert(checks,"false voices worded as voices")
 stage="silence"
 score.silenceCries()
 for _,key in {"RegionEvent","Hush"} do
  night:SetAttribute(key,key=="Hush" and workspace:GetServerTimeNow()+6 or "Silent Night")
  task.wait(.6)
  reset()
  score.event("Phone",eye+V(10,0,0))
  score.play("Phone",score.at(eye+V(10,0,0)))
  score.play("Dog",score.at(eye+V(10,0,0)))
  never(key.." captioned the quiet town",.6)
  score.cry("Click",eye+V(10,0,0),workspace:GetServerTimeNow())
  score.door(stand(V(-10,0,0)),true)
  await(key.." hid what is still heard",function() return has("A jaw clicks twice, right") and has("A door creaks, left") end)
  score.silenceCries()
  night:SetAttribute(key,key=="Hush" and 0 or nil)
  task.wait(.2)
 end
 local town=game.SoundService.World
 reset()
 town.Volume=0
 score.door(stand(V(10,0,0)),true)
 never("captioned a muted group",.7)
 town.Volume=1
 table.insert(checks,"Silent Night, hush and muted groups")
 stage="tools"
 reset()
 task.wait(3)
 local at=eye+V(10,0,0)
 remote:FireServer("kit","Trip",at)
 await("tripwire",function() return has("A tripwire snaps, right") end,4)
 remote:FireServer("kit","Break",at)
 await("barricade",function() return has("A barricade falls, right") end,4)
 reset()
 remote:FireServer("kit","Shatter",at)
 remote:FireServer("field","Burst",at)
 await("glass and bang",function() return has("Glass breaks, right") and has("A loud bang, right") end,4)
 reset()
 task.wait(1.6)
 score.event("Phone",eye+V(0,0,-15))
 await("phone",function() return has("A phone rings, ahead") end)
 task.wait(6)
 assert(has("A phone rings, ahead"),"phone line lost while it still rings: "..text())
 table.insert(checks,"tripwire, barricade, glass, bang, ringing phone")
 stage="layout"
 hud.Paper:Fire(false)
 local hits,shown={}, {}
 local function rect(o,root) local p=o.AbsolutePosition-root.AbsolutePosition return {p.X,p.Y,p.X+o.AbsoluteSize.X,p.Y+o.AbsoluteSize.Y} end
 local function cross(a,b) return a[1]<b[3]-1 and b[1]<a[3]-1 and a[2]<b[4]-1 and b[2]<a[4]-1 end
 for _,size in {{667,375,true},{844,390,true},{1024,768,true},{1280,720,true},{1024,768,false},{1280,720,false}} do
  for _,status in {"Playing","Out"} do
   me:SetAttribute("Status",status)
   local W,H=size[1],size[2]-58
   hud:SetAttribute("ForceTouch",size[3])
   hud:SetAttribute("TestViewport",Vector2.new(W,H))
   task.wait(.35)
   reset()
   hud.Toast:Fire("Find amber fuse boxes indoors. Switch on each relay.",4)
   -- Spectating has its own camera: play these wherever it is.
   hold=false
   local spot=score.at((workspace.CurrentCamera.CFrame*CFrame.new(0,0,16)).Position,6)
   for _,words in {"A door splinters","Slow, dragging breath","The lights buzz and go out"} do
    score.play("GlassTap",spot)
    hud.Caption:Fire(words,spot.WorldPosition)
   end
   task.wait(.7)
   local tag=W.."x"..size[2]..(size[3] and "T" or "K")..status
   assert(#lines()==3,tag.." has "..#lines().." lines: "..text())
   local root=hud.Root
   local after=pg:FindFirstChild("LastBusAfterlife")
   if status=="Out" then assert(after and after.Enabled,("%s no Afterlife bar: hud %s paper %s mode %s status %s"):format(tag,tostring(hud:GetAttribute("HudVisible")),tostring(hud:GetAttribute("PaperOpen")),tostring(night:GetAttribute("Mode")),tostring(me:GetAttribute("Status")))) end
   local others={}
   for _,o in root:GetChildren() do if o:GetAttribute("Panel") and o.Visible then table.insert(others,o) end end
   for name,child in {LastBusSupplies="Tray",LastBusSurvival="Kit",LastBusAfterlife="Tray"} do
    local g=pg:FindFirstChild(name)
    local o=g and g.Enabled and g:FindFirstChild(child)
    if o and o.Visible then table.insert(others,o) end
   end
   local top,low=math.huge,0
   for _,l in lines() do
    local r=rect(l,root)
    top,low=math.min(top,r[2]),math.max(low,r[4])
    if r[1]<0 or r[2]<H*.4 or r[3]>W or r[4]>H then table.insert(hits,tag.." off screen") end
    if l.TextSize<15 or not l.TextFits then table.insert(hits,tag.." unreadable") end
    for _,o in others do if cross(r,rect(o,root)) then table.insert(hits,tag.." over "..o.Name) end end
    if size[3] then
     local small=math.min(W,H)<=500
     if cross(r,{0,H-(small and 140 or 260),small and 150 or 250,H}) then table.insert(hits,tag.." over thumbstick") end
     if cross(r,{W-(small and 95 or 170),H-(small and 90 or 210),W,H}) then table.insert(hits,tag.." over jump") end
    end
   end
   table.insert(shown,("%s %d-%d of %d"):format(tag,top,low,H))
  end
 end
 for _,size in {{667,375},{1280,720}} do
  hud:SetAttribute("ForceTouch",true)
  hud:SetAttribute("TestViewport",Vector2.new(size[1],size[2]-58))
  settings.Visible=true
  task.wait(.4)
  local r=rect(settings,hud.Root)
  local hint=settings.CaptionHint
  if r[1]<0 or r[2]<0 or r[3]>size[1] or r[4]>size[2]-58 or not hint.TextFits then table.insert(hits,size[1].." settings don't fit") end
  table.insert(shown,("%d settings hint %.1f px"):format(size[1],hint.TextSize*hint.AbsoluteSize.Y/hint.Size.Y.Offset))
 end
 settings.Visible=false
 assert(#hits==0,table.concat(hits,"; ").." || "..table.concat(shown,", "))
 hold=true
 me:SetAttribute("Status","Playing")
 hud:SetAttribute("TestViewport",nil)
 hud:SetAttribute("ForceTouch",nil)
 table.insert(checks,"12 layouts clear ("..table.concat(shown,", ")..")")
 stage="cost"
 local function cost()
  local start=os.clock()
  for i=1,200 do score.step(eye+V(9,-5,i%5),Enum.Material.Concrete,13,true,false) end
  return (os.clock()-start)/200*1e6
 end
 me:SetAttribute("Captions",false)
 task.wait(.3)
 local off=cost()
 task.wait(1)
 me:SetAttribute("Captions",true)
 task.wait(.3)
 local on=cost()
 table.insert(checks,("a step costs %.0f us off, %.0f us on"):format(off,on))
 task.wait(1)
 stage="cleanup"
 reset()
 score.event("Alarm",eye+V(10,0,0))
 await("alarm",function() return has("An alarm wails, right") end)
 night:SetAttribute("Phase","Results")
 await("round end",function() return #lines()==0 and score.captions==nil end,1)
 night:SetAttribute("Phase","Night")
 await("next round",function() return score.captions~=nil end,1)
 assert(#lines()==0,"old line came back")
 me:SetAttribute("InDepot",true)
 await("depot",function() return score.captions==nil end,1)
 me:SetAttribute("InDepot",nil)
 for _,p in stands do p:Destroy() end
 table.insert(checks,"round end, depot and switch off leave nothing")
end
local ok,err=pcall(run)
local result=not ok and "FAIL "..stage..": "..tostring(err) or #errors>0 and "FAIL "..errors[1] or "OK"
remote:FireServer("done",table.concat(checks," | ").." >> "..result)
]=]

if not game then
 local fs=require("@lune/fs")
 local luau=require("@lune/luau")
 local V=require("@lune/roblox").Vector3.new
 luau.compile(server) luau.compile(client)
 for _,path in {"src/client/Captions.client.luau","src/Score.luau","src/Nightfall.luau"} do luau.compile(fs.readFile(path)) end
 local R=luau.load(fs.readFile("src/shared/CaptionRules.luau"),{injectGlobals=true})()
 -- Every line: plain, short, no distance, and nothing that gives a false voice away.
 local count=0
 local function wording(spec)
  count+=1
  local text=spec[1]
  assert(#text<=38 and text:sub(1,1):match("%u") and not text:find("%d"),text)
  for _,bad in {"mimic","fake","false","caller","stud","metre","meter"," near","far ","distan","pretend"} do
   assert(not text:lower():find(bad,1,true),text)
  end
  assert(spec[2]>=1 and spec[2]<=3)
 end
 for _,s in R.cues do wording(s) end
 for _,s in R.lines do if s then wording(s) end end
 wording(R.heavy) wording(R.running)
 assert(R.cues.Scream[1]==R.cues.Captured[1] and not R.find("Nonsense") and R.find("Nonsense",true)[1]=="Nonsense" and R.find("Thunder",true)==nil)
 for _,skip in {"Wind","Rain","Crickets","Owl","Thunder","Breathless","Key","Scrape"} do assert(not R.find(skip),skip) end
 for _,name in R.recordings do assert(R.cues[name],name) end
 -- Every Score cue is either captioned or left out on purpose.
 local out={Key=true,Scrape=true,Thud=true,Ready=true}
 for kind in fs.readFile("src/Score.luau"):gmatch('[^%w]cue%("(%a+)"') do assert(R.cues[kind] or out[kind],"uncaptioned cue "..kind) end
 -- Hearing
 assert(R.rolloff("InverseTapered",5,8,58)==1 and R.rolloff("InverseTapered",58,8,58)==0 and R.rolloff("LinearSquare",33,8,58)==.25)
 assert(R.rolloff("InverseTapered",16,8,58)==.5 and R.rolloff("Inverse",80,8,58)==.1 and R.rolloff("Linear",33,8,58)==.5)
 -- Direction, with the camera turned to every quarter
 for turn=0,3 do
  local a=turn*math.pi/2
  local right=V(math.cos(a),0,-math.sin(a))
  local look=V(-math.sin(a),0,-math.cos(a))
  local function is(offset,want) local got=R.direction(offset,right) assert(got==want,("%s not %s at turn %d"):format(tostring(got),want,turn)) end
  is(right*20,"right") is(right*-20,"left") is(look*20,"ahead") is(look*-20,"behind you")
  is(look*20+right*12,"ahead") is(look*-20+right*12,"behind you") is(right*20+V(0,9,0),"right")
  is(V(0,14,0)+look*4,"above") is(V(0,-14,0)+right*4,"below") is(V(0,-5,0)+right*4,"right")
 end
 assert(R.direction(V(0,-4,0),V(1,0,0))==nil and R.compose("Knocking",nil)=="Knocking" and R.compose("Footsteps","left")=="Footsteps, left")
 -- The board
 local c=R.cues
 local b=R.board()
 b:add(0,c.Door,"left",V(-10,0,0)) b:add(1,c.Door,"left",V(-10,0,0))
 assert(#b.lines==1 and b.lines[1].expires==1+R.life)
 b:add(1.2,c.Door,"right",V(40,0,0)) assert(#b.lines==2,"two doors")
 b:add(1.3,c.Dog,"ahead",V(0,0,-90)) assert(#b.lines==3)
 assert(b:add(1.4,c.Phone,"left",V(-60,0,0)) and #b.lines==3,"more important line refused")
 b:add(1.5,c.Click,"left",V(-9,0,0)) b:add(1.6,c.Stare,"left",V(-9,0,0))
 assert(#b.lines==3 and not b:add(1.7,c.Lamp,"left",V(-9,0,0)),"low line pushed danger out")
 local danger=0
 for _,l in b.lines do if l.level==3 then danger+=1 end end
 assert(danger==2)
 assert(b:step(20) and #b.lines==0)
 -- One source moving round you keeps one line. One event with several cues keeps the most telling.
 b:add(30,R.heavy,"left",V(-9,0,3)) b:add(30.6,R.running,"behind you",V(-3,0,9))
 assert(#b.lines==1 and b.lines[1].text=="Heavy running footsteps" and b.lines[1].direction=="behind you")
 b:clear()
 b:add(40,c.Power,"left",V(-9,0,0)) b:add(40.4,c.Relay)
 assert(#b.lines==1 and b.lines[1].text=="Power hums back on" and b.lines[1].direction=="left")
 print("X_CAPTIONS offline >> OK "..count.." lines")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("CaptionsInTests",true)
workspace:SetAttribute("AfterlifeInTests",true) -- its bar shares the bottom of the screen
local cfg=game.ReplicatedStorage.Config
for k,v in {Intro=0,Modifier="None",Glimpses=0,TownEvents=false,Round=600} do cfg:SetAttribute(k,v) end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="CaptionTest"
local runner=Instance.new("Script")
runner.Name="CaptionRunner"
runner.Source=server
runner.Parent=game.ServerScriptService
local observer=Instance.new("LocalScript")
observer.Name="CaptionObserver"
observer.Source=client
observer.Parent=game.StarterPlayer.StarterPlayerScripts
print("X_CAPTIONS",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_captions"))
