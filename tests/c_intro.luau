-- Run the actual local director with a real PlayerModule. Inject only input
-- and an exception in the Studio copy, never test branches in the place.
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
task.delay(65,function() test:EndTest("timeout") end)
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
local ok,err=pcall(function()
 local cam=workspace.CurrentCamera
 local gui=me:WaitForChild("PlayerGui")
 local town=workspace:WaitForChild("Briar Glen",10)
 local bus=town:WaitForChild("Last Bus",10)
 local controls=require(me.PlayerScripts:WaitForChild("PlayerModule",10)):GetControls()
 waitFor(function() return me.Character and me.Character:FindFirstChild("Humanoid") end,12,"no humanoid")
 task.wait(1)
 local fov=cam.FieldOfView
 for _,action in {"finish","skip","pad","touch","error","phase"} do
  night:SetAttribute("TestAction","")
  local start=workspace:GetServerTimeNow()
  local duration=action=="finish" and 10 or 8
  night:SetAttribute("IntroEnd",start+duration)
  night:SetAttribute("Phase","Intro")
  waitFor(function() return gui:FindFirstChild("Departure") end,3,"no shot "..action)
  local copy=workspace:FindFirstChild("Departure")
  assert(copy and copy.Coach:FindFirstChild("Engine") and bus.Coach.LocalTransparencyModifier==1,"coach")
  assert(cam.CameraType==Enum.CameraType.Scriptable and controls.controlsEnabled==false,"camera/controls "..tostring(controls.controlsEnabled))
  assert(me:GetAttribute("IntroDone")==false,"done too soon")
  if action=="finish" then
   task.wait(3)
   assert(copy.Coach.Position.X<bus.Coach.Position.X-4,"did not depart")
   waitFor(function() return gui:FindFirstChild("Departure") and gui.Departure.Town.TextTransparency<.2 end,6,"title")
  elseif action=="phase" then
   night:SetAttribute("TestAction","tap")
   task.wait(.4)
   night:SetAttribute("TestAction","release")
   task.wait(.85)
   assert(not me:GetAttribute("IntroDone"),"short tap skipped")
   night:SetAttribute("Phase","Night")
  else night:SetAttribute("TestAction",action) end
  waitFor(function() return me:GetAttribute("IntroDone") end,4,"cleanup "..action)
  local elapsed=workspace:GetServerTimeNow()-start
  local held=action=="skip" or action=="pad" or action=="touch"
  assert(me:GetAttribute("IntroSkipped")==held,"skip state")
  if held then assert(elapsed>=1 and elapsed<4,"hold time") end
  if action=="finish" then assert(elapsed>=9.95 and elapsed<11,"end time") end
  if action=="error" then assert(elapsed<1.5,"delayed recovery") end
  assert(controls.controlsEnabled==true and cam.CameraType==Enum.CameraType.Custom,"controls still off")
  assert(cam.CameraSubject==me.Character.Humanoid and math.abs(cam.FieldOfView-fov)<.01,"camera restore")
  assert(bus.Coach.LocalTransparencyModifier==0 and not workspace:FindFirstChild("Departure") and not gui:FindFirstChild("Departure"),"lingering props")
  table.insert(results,string.format("%s %.2fs",action,elapsed))
  night:SetAttribute("Phase","Lobby")
  task.wait(.3)
 end
end)
storage.IntroReport:FireServer(table.concat(results," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
client.Parent=scripts
print("INTRO",test:ExecuteMultiplayerTestAsync(1,"intro"))
