-- Runs the real opening director (Intro.client + OpeningScenes + Stagecraft) with a real PlayerModule: all five scenes
-- to the end, then skip by key, pad and touch, a crash, a phase change and being sent back to the depot.
-- Only input and one exception are injected, in the Studio copy: no test branches in the place.
local test=game:GetService("StudioTestService")
local storage=game.ReplicatedStorage
local scripts=game.StarterPlayer.StarterPlayerScripts
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in scripts:GetChildren() do
 if s:IsA("LocalScript") and s.Name~="Intro" and s.Name~="Graphics" then s.Enabled=false end
end
local remote=Instance.new("RemoteEvent",storage)
remote.Name="IntroReport"
local stub=Instance.new("Script")
stub.Source=[[
local test=game:GetService("StudioTestService")
task.delay(110,function() test:EndTest("timeout") end)
game.ReplicatedStorage.IntroReport.OnServerEvent:Connect(function(_,s) test:EndTest(s) end)
]]
stub.Parent=game.ServerScriptService
local source,count=scripts.Intro.Source:gsub("run%.PreRender:Wait%(%)",[[
  local action=night:GetAttribute("TestAction")
  if action=="error" then error("controlled failure") end
  if action=="skip" or action=="tap" then begin({KeyCode=Enum.KeyCode.Space,UserInputType=Enum.UserInputType.Keyboard}) end
  if action=="release" then release({KeyCode=Enum.KeyCode.Space,UserInputType=Enum.UserInputType.Keyboard}) end
  if action=="pad" then begin({KeyCode=Enum.KeyCode.ButtonA,UserInputType=Enum.UserInputType.Gamepad1}) end
  if action=="touch" then
   begin({UserInputType=Enum.UserInputType.Touch})
   release({UserInputType=Enum.UserInputType.Touch}) -- lifting a second finger
  end
  run.PreRender:Wait()
]])
assert(count==1)
scripts.Intro.Source=source
local client=Instance.new("LocalScript")
client.Source=[=[
local me=game.Players.LocalPlayer
local storage=game.ReplicatedStorage
local night=storage:WaitForChild("Night")
local results={}
local function waitFor(predicate,limit,msg)
 local untilTime=os.clock()+limit
 repeat task.wait() until predicate() or os.clock()>=untilTime
 assert(predicate(),msg)
end
local function stageOf(name) return workspace:FindFirstChild("Opening "..name) end
local function count(folder,name,visible)
 local n=0
 for _,o in folder:GetChildren() do
  if o.Name:find(name,1,true) and (not visible or (o:IsA("BasePart") and o.Transparency<.9)) then n+=1 end
 end
 return n
end
local function pivot(o) return o:GetPivot().Position end
-- Per scene: {seconds into the scene, what must be true then}, in order.
local checks={
 Crash={
  {.8,function(s,k)
   local w=assert(s:FindFirstChild("Wreck"),"no wreck")
   assert(w:FindFirstChild("Driver"),"no driver at the start")
   k.x=pivot(w).X
   k.wing=assert(s:FindFirstChild("Left"),"no road closure")
   k.wingAt=pivot(k.wing)
  end},
  {1.45,function(s,k) assert(pivot(s.Wreck).X>k.x+15,"bus did not drive") end},
  {2.4,function(s,k)
   assert((pivot(k.wing)-k.wingAt).Magnitude>6,"closure still standing")
   assert(s:FindFirstChild("GlassBurst") and s:FindFirstChild("WoodBurst"),"no debris")
  end},
  {4.2,function(s) assert(not s.Wreck:FindFirstChild("Driver"),"driver still there") end},
 },
 Blackout={
  {.8,function(s) assert(count(s,"Lit ",true)>0,"town is not lit") end},
  {3.2,function() assert(workspace:FindFirstChild("The Night Caller"),"nobody under the lamp") end},
  {4.5,function(s) assert(count(s,"Lit ",true)==0,"lights still on") assert(not workspace:FindFirstChild("The Night Caller"),"still there") end},
 },
 Passenger={
  {.8,function(s,k) k.at=pivot(assert(s:FindFirstChild("Passenger"),"no passenger")) end},
  {2.9,function() assert(workspace:FindFirstChild("The Night Caller"),"nobody takes them") end},
  {3.9,function(s,k)
   assert((pivot(s.Passenger)-k.at).Magnitude>8,"not dragged")
   assert(s:FindFirstChild("Dropped"),"no rucksack")
  end},
  {4.7,function(s) assert(not s:FindFirstChild("Passenger") and not workspace:FindFirstChild("The Night Caller"),"still in the trees") end},
 },
 Broadcast={
  {1.7,function(s,k,gui) assert(s:FindFirstChild("Siren"),"no siren") assert(gui.Subtitle.Text:find("INDOORS"),"no broadcast text") end},
  {2.9,function(s) assert(count(s,"Passenger")>=2,"nobody runs") end},
  {4.6,function(s) assert(count(s,"Passenger")==0,"still outside when the door shut") end},
 },
 Watching={
  {.8,function(s) assert(count(s,"Passenger")>=2,"nobody arrives") end},
  {3.1,function() assert(workspace:FindFirstChild("The Night Caller"),"nobody behind the bus") end},
  {4.9,function() assert(not workspace:FindFirstChild("The Night Caller"),"still behind the bus") end},
 },
}
local ok,err=pcall(function()
 local cam=workspace.CurrentCamera
 local gui=me:WaitForChild("PlayerGui")
 local town=workspace:WaitForChild("Briar Glen",10)
 local bus=town:WaitForChild("Last Bus",10)
 bus:WaitForChild("Coach",10)
 assert(storage:WaitForChild("OpeningArt",10),"no OpeningArt")
 local controls=require(me.PlayerScripts:WaitForChild("PlayerModule",10)):GetControls()
 waitFor(function() return me.Character and me.Character:FindFirstChild("Humanoid") end,12,"no humanoid")
 task.wait(1)
 me:SetAttribute("Captions",true)
 local fov=cam.FieldOfView
 local function open(name,seconds)
  night:SetAttribute("TestAction","")
  night:SetAttribute("Opening",name)
  local start=workspace:GetServerTimeNow()
  night:SetAttribute("IntroEnd",start+seconds)
  night:SetAttribute("Phase","Intro")
  waitFor(function() return gui:FindFirstChild("Departure") and stageOf(name) end,3,"no shot "..name)
  assert(cam.CameraType==Enum.CameraType.Scriptable and controls.controlsEnabled==false,name..": camera/controls")
  assert(me:GetAttribute("IntroDone")==false,name..": done too soon")
  assert(gui.Departure.Objective.Text:find("bus",1,true),name..": objective")
  return start
 end
 local function closed(what,held)
  waitFor(function() return me:GetAttribute("IntroDone") end,4,"cleanup "..what)
  assert(me:GetAttribute("IntroSkipped")==held,what..": skip state")
  assert(controls.controlsEnabled==true and cam.CameraType==Enum.CameraType.Custom,what..": controls still off")
  assert(cam.CameraSubject==me.Character.Humanoid and math.abs(cam.FieldOfView-fov)<.01,what..": camera restore")
  assert(bus.Coach.LocalTransparencyModifier==0,what..": bus still hidden")
  assert(not gui:FindFirstChild("Departure") and me:GetAttribute("OpeningCaller")==nil,what..": lingering state")
  assert(not workspace:FindFirstChild("The Night Caller"),what..": lingering caller")
  for _,o in workspace:GetChildren() do assert(not o.Name:find("^Opening "),what..": lingering "..o.Name) end
 end
 local function reset() night:SetAttribute("Phase","Lobby") task.wait(.3) end

 for _,name in {"Crash","Blackout","Passenger","Broadcast","Watching"} do
  local start=open(name,5.5)
  local kept={}
  assert((bus.Coach.LocalTransparencyModifier==1)==(name=="Crash"),name..": the parked bus")
  for _,check in checks[name] do
   waitFor(function() return workspace:GetServerTimeNow()-start>=check[1] end,4,name..": clock")
   check[2](assert(stageOf(name),name..": ended early"),kept,gui.Departure)
  end
  closed(name,false)
  local elapsed=workspace:GetServerTimeNow()-start
  assert(elapsed>=5.2 and elapsed<6.3,string.format("%s: ended at %.2f",name,elapsed))
  table.insert(results,string.format("%s %.2fs",name,elapsed))
  reset()
 end
 -- An unknown name still opens on one of the five.
 night:SetAttribute("Opening","Nonsense") night:SetAttribute("Round",1)
 night:SetAttribute("IntroEnd",workspace:GetServerTimeNow()+4) night:SetAttribute("Phase","Intro")
 waitFor(function() return stageOf("Blackout") end,3,"no fallback")
 reset()
 closed("fallback",false)
 for _,action in {"skip","pad","touch","error","phase","depot"} do
  local start=open("Passenger",5.5)
  if action=="phase" then
   night:SetAttribute("TestAction","tap")
   task.wait(.2)
   night:SetAttribute("TestAction","release")
   task.wait(.7)
   assert(not me:GetAttribute("IntroDone"),"short tap skipped")
   night:SetAttribute("Phase","Night")
  elseif action=="depot" then
   task.wait(.4)
   me:SetAttribute("InDepot",true)
  else night:SetAttribute("TestAction",action) end
  local held=action=="skip" or action=="pad" or action=="touch"
  closed(action,held)
  local elapsed=workspace:GetServerTimeNow()-start
  if held then assert(elapsed>=.5 and elapsed<2.5,"hold time") end
  if action=="error" then assert(elapsed<1.5,"delayed recovery") end
  table.insert(results,string.format("%s %.2fs",action,elapsed))
  reset()
 end
 -- Still in the depot: the next group's opening must not play here.
 night:SetAttribute("Phase","Intro")
 task.wait(.6)
 assert(not gui:FindFirstChild("Departure") and cam.CameraType==Enum.CameraType.Custom,"opening played in the depot")
 table.insert(results,"depot quiet")
end)
storage.IntroReport:FireServer(table.concat(results," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
client.Parent=scripts
print("INTRO",test:ExecuteMultiplayerTestAsync(1,"intro"))
