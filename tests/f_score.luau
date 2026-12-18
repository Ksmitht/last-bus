-- Studio client, fixed listener. Exercise the actual mixer and the replicated CryAt observer.
local test=game:GetService("StudioTestService")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=false end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") then s.Enabled=s.Name=="Atmos" end
end
local storage=game.ReplicatedStorage
local remote=Instance.new("RemoteEvent",storage)
remote.Name="ScoreCheck"
Instance.new("RemoteEvent",storage.Night).Name="TownEvent"
local server=Instance.new("Script",game.ServerScriptService)
server.Source=[=[
local storage=game.ReplicatedStorage
local test=game:GetService("StudioTestService")
game.Players.CharacterAutoLoads=false
storage.Night:SetAttribute("Phase","Night")
local token=Instance.new("Part")
token.Name="Presence"
token.Anchored=true
token.Transparency=1
token.Position=Vector3.new(0,15,10)
token.Parent=workspace["Briar Glen"].Marks
token:SetAttribute("Cry","Groan")
token:SetAttribute("CryAt",workspace:GetServerTimeNow()-30)
storage.ScoreCheck.OnServerEvent:Connect(function(_,s)
 if s=="cry" then
  token:SetAttribute("CryAt",workspace:GetServerTimeNow())
 else
  test:EndTest(s)
 end
end)
task.delay(75,function() test:EndTest("timeout") end)
]=]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local storage=game.ReplicatedStorage
local report=storage:WaitForChild("ScoreCheck")
local out,errors={},{}
game:GetService("LogService").MessageOut:Connect(function(s,k)
 if k==Enum.MessageType.MessageError and not s:find("ContentProvider") then table.insert(errors,s) end
end)
local ok,err=pcall(function()
 local pos=Vector3.new(0,15,10)
 local function place()
  local cam=workspace.CurrentCamera
  cam.CameraType=Enum.CameraType.Scriptable
  cam.CFrame=CFrame.new(pos+Vector3.zAxis*6)
 end
 place()
 game:GetService("RunService"):BindToRenderStep("Fixed ears",Enum.RenderPriority.Camera.Value+2,place)
 local score=require(storage:WaitForChild("Score"))
 local cues={}
 score.onCue(function(kind,origin)
  if origin==pos then cues[kind]=(cues[kind] or 0)+1 end
 end)
 local function sync(count)
  report:FireServer("cry")
  local deadline=os.clock()+4
  repeat task.wait() until cues.Groan==count or os.clock()>deadline
  assert(cues.Groan==count,"missing sync "..count)
 end
 workspace:WaitForChild("Briar Glen"):WaitForChild("Marks"):WaitForChild("Presence")
 assert(workspace:WaitForChild("Rain cloud",12),"Atmos did not start")
 task.wait(.6)
 assert(not cues.Groan,"replayed a stale cry")
 sync(1)
 local direct=assert(workspace.Terrain:FindFirstChild("Cry Groan"),"origin")
 local voice=assert(direct:FindFirstChild("Growl"),"direct sound")
 local first=voice.PlaybackSpeed
 local eq=voice:FindFirstChildOfClass("EqualizerSoundEffect")
 local room=voice:FindFirstChildOfClass("ReverbSoundEffect")
 assert(eq and room and voice:FindFirstChildOfClass("EchoSoundEffect"),"dry voice")
 local stamp=workspace:GetServerTimeNow()
 local far=score.cry("Groan",pos+Vector3.xAxis*360,stamp)
 assert(far and not far:FindFirstChild("Growl"),"no propagation delay")
 task.wait(1.92)
 local distant=assert(far:FindFirstChild("Growl"),"lost distant sound")
 assert(distant:FindFirstChildOfClass("EqualizerSoundEffect").HighGain<eq.HighGain,"distance EQ")
 assert(distant:FindFirstChildOfClass("ReverbSoundEffect").WetLevel>room.WetLevel,"distance reverb")
 local copies=0
 for _,v in direct:GetChildren() do
  if v.Name=="Valley return" then
   assert((v.WorldPosition-pos).Magnitude>145,"return origin")
   local s=v:FindFirstChildOfClass("Sound")
   assert(s and s.Volume<voice.Volume,"return level")
   copies+=1
  end
 end
 assert(copies==2,"missing reflections "..copies)
 sync(2)
 assert(voice.PlaybackSpeed==first,"unstable pitch")
 table.insert(out,"sync x2, stale skipped, delay, EQ, two wall returns")
 score.silenceCries()
 assert(not far.Parent and not direct.Parent,"round cleanup")
 local shortest
 for _,kind in {"Groan","Shriek","Click","Taken","Breath","Rattle","Howl"} do
  local a=assert(score.cry(kind,pos,workspace:GetServerTimeNow()),kind.." out of range")
  local b=assert(score.cry(kind,pos,workspace:GetServerTimeNow()-.422),kind.." out of range")
  local deadline=os.clock()+1.25
  repeat task.wait() until (a:FindFirstChildOfClass("Sound") and b:FindFirstChildOfClass("Sound")) or os.clock()>deadline
  local one=a:FindFirstChildOfClass("Sound")
  local two=b:FindFirstChildOfClass("Sound")
  assert(one and two,kind.." missing direct "..tostring(one).." / "..tostring(two))
  assert(one.PlaybackSpeed~=two.PlaybackSpeed,kind.." identical pitch "..one.PlaybackSpeed)
  assert(one.Playing and one.SoundGroup.Name=="World",kind.." play")
  b:Destroy()
  if kind=="Click" then shortest=a end
 end
 table.insert(out,"seven kinds x two pitches")
 for material,bank in {Asphalt="Road",Wood="Wood",WoodPlanks="Wood",Concrete="Concrete",Pavement="Concrete",
  Slate="Tile",Marble="Tile",Pebble="Gravel",Grass="Earth",Mud="Earth",Metal="Metal",DiamondPlate="Metal",Water="Water"} do
  local m=Enum.Material[material]
  assert(score.surface(m)==bank,material)
  local a=score.step(pos,m,13,true,true)
  local b=score.step(pos,m,21,false,true)
  assert(a.Name==bank.." contact" and b.Name==a.Name,material.." set")
  local s=a:FindFirstChildOfClass("Sound")
  assert(s.Volume<b:FindFirstChildOfClass("Sound").Volume,material.." run")
  if bank=="Road" then assert(s.Name=="Step2","road") end
  if bank=="Wood" then assert(s.Name=="DoorShut","boards") end
  task.wait(.09)
  assert(#a:GetChildren()==2,material.." layers")
 end
 table.insert(out,"13 materials, 8 sets, walk and run")
 score.lunge(pos)
 score.grab(pos)
 score.collapse(pos)
 score.crawl(pos)
 local drag=score.drag(pos,.94)
 drag.WorldPosition=pos+Vector3.xAxis*3
 assert(drag.Whisper:FindFirstChildOfClass("EqualizerSoundEffect"),"muffled drag")
 task.wait(.29)
 assert(drag:FindFirstChild("DoorCreak"),"claws")
 task.wait(.94)
 assert(not drag.Parent,"drag cleanup")
 -- The click emitter outlives the sample to leave room for both wall returns.
 local deadline=os.clock()+2
 repeat task.wait() until not shortest.Parent or os.clock()>deadline
 assert(not shortest.Parent,"cry cleanup")
 for _,kind in {"Lunge","Grab","Collapse","Drag","Crawl","Groan","Shriek","Click","Taken","Breath","Rattle","Howl"} do
  assert(cues[kind],kind.." cue")
 end
 score.silenceCries()
 table.insert(out,"capture layers and captions, automatic cleanup")
 assert(#errors==0,"client errors "..#errors)
end)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
print("F_SCORE",test:ExecuteMultiplayerTestAsync(1,"f_score"))
