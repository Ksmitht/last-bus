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
token:SetAttribute("FarCry","Knock")
token:SetAttribute("FarCryPos",token.Position+Vector3.xAxis*137)
token:SetAttribute("FarCryAt",workspace:GetServerTimeNow()-30)
local testDoor=Instance.new("Model")
testDoor.Name="Test latch"
testDoor.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
local panel=token:Clone()
panel.Name="Panel"
panel:SetAttribute("Bolted",true)
panel:SetAttribute("Room","Test")
panel.Parent=testDoor
testDoor.Parent=workspace["Briar Glen"].Doors
storage.ScoreCheck.OnServerEvent:Connect(function(_,s)
 if s=="latch" then
  panel:SetAttribute("RattleAt",workspace:GetServerTimeNow())
 elseif s=="cry" then
  token:SetAttribute("CryAt",workspace:GetServerTimeNow())
 elseif s=="far" then
  token:SetAttribute("FarCryAt",workspace:GetServerTimeNow())
  token:SetAttribute("Cry","Stare")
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
 assert(not workspace.Terrain:FindFirstChild("Far cry Knock"),"stale distant cry")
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
  if kind=="Shriek" and require(storage.Sounds).CallerRun and not score.failed.CallerRun then
   assert(one.Name=="CallerRun" and not a:FindFirstChild("ValleyChoke"),"charge must play once, without a second scream")
  elseif kind=="Shriek" then
   assert(a:FindFirstChild("ValleyBawl") or a:FindFirstChild("ValleyPlea"),"no scream")
   assert(a:FindFirstChild("ValleyChoke"),"no rasp")
  end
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
 report:FireServer("far")
 local knock=assert(workspace.Terrain:WaitForChild("Far cry Knock",4),"replicated far cry")
 local stare=assert(workspace.Terrain:WaitForChild("Cry Stare",3),"replicated stare")
 assert(knock.WorldPosition==pos+Vector3.xAxis*137 and stare.WorldPosition==pos,"origins")
 local hits,clicks,wet=0,0,0
 local function hear(s)
  if s.Name=="ValleyKnock" then hits+=1 end
  if s.Name=="Click" then clicks+=1 end
  if s.Name=="Drip" then wet+=1 end
 end
 for _,a in {knock,stare} do
  for _,s in a:GetChildren() do hear(s) end
  a.ChildAdded:Connect(hear)
 end
 local recorded=require(storage.Sounds).CallerEyes and not score.failed.CallerEyes
 if recorded then
  assert(stare:WaitForChild("CallerEyes",1),"missing stare recording")
 else
  assert(stare:WaitForChild("Breath",1),"stare breathing")
  assert(stare:WaitForChild("ValleyChoke",1),"wet cry")
 end
 task.wait(1.76)
 assert(hits>=2,"wood rhythm")
 if recorded then assert(clicks==0 and wet==0,"doubled the jaw clicks")
 else assert(clicks>=1 and wet>=1,"wet clicks") end
 assert(cues.Stare,"stare cue")
 score.silenceCries()
 assert(not knock.Parent and not stare.Parent,"distant cleanup")
 for kind,sample in {Plea="ValleyPlea",Bawl="ValleyBawl",Groan="Growl",Howl="Howl",Wail="ValleyWail",Whisper="Whisper",
  Knock="ValleyKnock",Snap="ValleySnap",Chitter="Click",Scream="ValleyScream"} do
  local origin=pos+Vector3.xAxis*170
  local stamp=workspace:GetServerTimeNow()-.6
  local a=assert(score.farCry(kind,origin,stamp),kind)
  local b=assert(score.farCry(kind,origin,stamp-.559),kind)
  local one=assert(a:WaitForChild(sample,1),kind.." primary")
  local two=assert(b:WaitForChild(sample,1),kind.." variant")
  assert(one.Playing and one.PlaybackSpeed~=two.PlaybackSpeed and one.SoundGroup.Name=="World",kind.." pitch")
  assert(one.RollOffMaxDistance>=600 and a.WorldPosition==origin,kind.." range")
  assert(one:FindFirstChildOfClass("ReverbSoundEffect") and one:FindFirstChildOfClass("EchoSoundEffect"),kind.." dry")
  score.silenceCries()
 end
 table.insert(out,"Stare + synced knocks, 10 distant kinds x 2 pitches")
 local panel=workspace["Briar Glen"].Doors:WaitForChild("Test latch",5).Panel
 report:FireServer("latch")
 assert(panel:WaitForChild("ValleyHeel",3),"latch thump")
 assert(panel:WaitForChild("ValleyBolt",1),"latch shake")
 score.rattle(panel)
 local hits=0
 for _,s in panel:GetChildren() do if s.Name=="ValleyHeel" then hits+=1 end end
 assert(hits==1,"duplicate shake")
 local patrol=Instance.new("Part")
 patrol.Anchored=true patrol.Transparency=1 patrol.Position=pos patrol.Parent=workspace
 patrol:SetAttribute("Mode","Patrol")
 patrol:SetAttribute("Walk",true)
 for i=1,22 do score.update(.05,6,false,false,patrol,true) end
 local breathing=patrol:FindFirstChild("CallerDoor") or patrol:FindFirstChild("Breath")
 assert(breathing,"adaptive patrol breath missing")
 for _,s in {patrol.ValleyHeel,breathing,score.bolt(panel,true),score.bolt(panel,false)} do
  assert(s.Playing and s.SoundGroup.Name=="World" and s:FindFirstChildOfClass("ReverbSoundEffect") and s:FindFirstChildOfClass("EchoSoundEffect"),s.Name.." stone reflections")
 end
 local spark=score.spark(panel)
 assert(spark.Parent==panel and spark.SoundGroup.Name=="World" and spark.RollOffMaxDistance>=90)
 for _,s in {score.miniGood(),score.miniFail(),score.miniTick("Lamp4"),score.miniTick("Wire")} do
  assert(s.Playing and s.SoundGroup.Name=="Self" and s.Parent==game.SoundService,"private switches")
 end
 patrol:Destroy()
 table.insert(out,"bolt + single rattle, stone footsteps and breath, arc, private switches")
 local thump,air=score.sensed()
 local pulse=score.sense()
 for _,s in {thump,air,pulse} do
  assert(s.Playing and s.SoundGroup.Name=="Self" and s.Parent==game.SoundService,"private pulse")
 end
 assert(pulse.Name=="ValleyPulse" and pulse:FindFirstChildOfClass("EchoSoundEffect"),"sonar")
 assert(thump.Name=="Boom" and air.Name=="Whisper" and air.Volume==0,"warning")
 task.wait(.45)
 assert(air.Volume>.05 and air.Volume<.16,"swell")
 task.wait(.95)
 assert(not thump.Parent and not air.Parent and not pulse.Parent,"pulse cleanup")
 table.insert(out,"both private sense pulses")
 assert(#errors==0,"client errors "..#errors..": "..tostring(errors[1]))
end)
report:FireServer(table.concat(out," | ").." >> "..(ok and "OK" or tostring(err)))
]=]
print("F_SCORE",test:ExecuteMultiplayerTestAsync(1,"f_score"))
