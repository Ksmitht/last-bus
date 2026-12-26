-- One Studio listener. Exercise the real voice files and effects without a live match
-- contributing stray footsteps, clicks or a second camera controller.
local test=game:GetService("StudioTestService")
for _,root in {game.ServerScriptService,game.StarterPlayer.StarterPlayerScripts} do
 for _,s in root:GetDescendants() do
  if s:IsA("Script") or s:IsA("LocalScript") then s.Enabled=false end
 end
end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="VoiceReport"
local server=Instance.new("Script",game.ServerScriptService)
server.Source=[=[
local test=game:GetService("StudioTestService")
game.Players.CharacterAutoLoads=false
game.ReplicatedStorage.VoiceReport.OnServerEvent:Connect(function(_,s) test:EndTest(s) end)
task.delay(80,function() test:EndTest("FAIL no client report") end)
]=]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local rs=game.ReplicatedStorage
local report=rs:WaitForChild("VoiceReport")
local out,errors={},{}
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("CoreGui",1,true) or trace:find("CorePackages",1,true) then return end
 table.insert(errors,message)
end)
local function await(seconds,fn)
 local stop=os.clock()+seconds
 repeat
  local result=fn()
  if result then return result end
  task.wait()
 until os.clock()>stop
end
local ok,err=pcall(function()
 local cam=assert(await(5,function() return workspace.CurrentCamera end),"no listener")
 cam.CameraType=Enum.CameraType.Scriptable
 local eye=Vector3.new(0,25,0)
 local pos=eye+Vector3.new(8,0,-5)
 cam.CFrame=CFrame.new(eye)
 local ids=require(rs:WaitForChild("AssetIds"))
 local list=require(rs:WaitForChild("Sounds"))
 local probes,seen={},{}
 for _,name in {"CallerHollow","CallerJaw","CallerDoor","CallerEyes","CallerRun","CallerLast","CallerHelp","CallerScratch"} do
  local uri=assert(ids[name],name.." missing approved id")
  assert(not seen[uri] and list[name] and "rbxassetid://"..tostring(list[name].id)==uri,name.." not wired to a unique id")
  seen[uri]=true
  local s=Instance.new("Sound")
  s.Name=name s.SoundId=uri s.Volume=0 s.Parent=game.SoundService
  table.insert(probes,s)
 end
 local statuses={}
 task.spawn(function()
  game:GetService("ContentProvider"):PreloadAsync(probes,function(id,status) statuses[id]=status.Name end)
 end)
 local function missing()
  local bad={}
  for _,s in probes do
   if not s.IsLoaded or s.TimeLength<=0 then table.insert(bad,s.Name.." "..(statuses[s.SoundId] or "waiting")) end
  end
  return table.concat(bad,", ")
 end
 assert(await(35,function() return missing()=="" end),"unloaded: "..missing())
 for _,s in probes do s:Destroy() end
 table.insert(out,"8 approved clips loaded")
 local score=require(rs:WaitForChild("Score"))
 local sounds={}
 local function record(s)
  if s:IsA("Sound") then table.insert(sounds,s) end
 end
 workspace.Terrain.DescendantAdded:Connect(record)
 game.SoundService.DescendantAdded:Connect(record)
 local function playing(s)
  return s.Parent and s.IsLoaded and s.Playing and s.Volume>0 and s.SoundGroup and s.SoundGroup.Volume>0
 end
 local function hear(name,seconds,private)
  local sound=await(seconds,function()
   for _,s in sounds do
    if s.Name==name and playing(s) then return s end
   end
  end)
  assert(sound,name.." not playing")
  if ids[name] then assert(sound.SoundId==ids[name],name.." played a stand-in") end
  if private then
   assert(sound.Parent==game.SoundService and sound.SoundGroup.Name=="Self",name.." must stay private")
  else
   assert(sound.SoundGroup.Name=="World" and sound.Parent:IsA("Attachment"),name.." not spatial")
   assert((sound.Parent.WorldPosition-pos).Magnitude<.1 and sound.RollOffMaxDistance>(pos-eye).Magnitude,name.." wrong origin or range")
  end
  return sound
 end
 local function clear()
  score.silenceCries()
  task.wait()
  table.clear(sounds)
 end
 for _,case in {{"Howl","CallerHollow"},{"Click","CallerJaw"},{"Breath","CallerDoor"},{"Stare","CallerEyes"},{"Shriek","CallerRun"}} do
  local kind,name=table.unpack(case)
  local point=assert(score.cry(kind,pos,workspace:GetServerTimeNow()),kind.." missing emitter")
  local s=hear(name,1.5)
  assert(s.Parent==point and not s.Looped,kind.." must play directly once")
  clear()
  assert(not point.Parent,kind.." survived cleanup")
 end
 assert(not score.cry("Click",eye+Vector3.xAxis*1000,workspace:GetServerTimeNow()),"inaudible click emitted")
 table.insert(out,"5 directional cries and range")
 score.whisper()
 hear("CallerLast",1.5,true)
 clear()
 for kind,name in {Help="CallerHelp",Scratch="CallerScratch"} do
  score.event(kind,pos)
  hear(name,2)
  clear()
 end
 table.insert(out,"private capture, plea and scrape")
 score.event("Scatter",pos)
 assert(await(2,function()
  for _,s in sounds do
   if (s.Name=="Caw" or s.Name=="Caw2") and playing(s) and s.Parent:IsA("Attachment")
     and s.SoundGroup.Name=="Town" and (s.Parent.WorldPosition-pos).Magnitude<45 then return true end
  end
 end),"no nearby flying birds")
 clear()
 local function retreat()
  local start=os.clock()
  score.event("Retreat",pos)
  assert(await(1.5,function()
   for _,s in sounds do
    if (s.Name=="Step" or s.Name=="Step2") and playing(s) and s.Parent:IsA("Attachment") then return true end
   end
  end),"no retreat steps")
  return start
 end
 local start=retreat()
 hear("CallerJaw",4)
 assert(os.clock()-start>1.8,"jaw fired without the pause")
 clear()
 retreat()
 clear()
 task.wait(3.3)
 for _,s in sounds do assert(s.Name~="CallerJaw","delayed jaw leaked into next round") end
 table.insert(out,"birds, retreat, pause and cancellation")
 -- A real token has a moving mouth. Advance the mix clock independently
 -- of Studio frame rate while checking the Sound instances it drives.
 local token=Instance.new("Part")
 token.Name="VoiceProbe" token.Anchored=true token.CanCollide=false
 token.Transparency=1 token.Position=pos token.Parent=workspace
 local night=rs.Night
 night:SetAttribute("Mode","Classic")
 token:SetAttribute("Mode","Watch")
 local function advance(seconds)
  for _=1,math.round(seconds*30) do score.update(1/30,10,false,true,token,true) end
 end
 local function breath(style,power)
  clear()
  night:SetAttribute("CallerStyle",style)
  night:SetAttribute("Power",power)
  advance(1.2)
  local voice=assert(token:FindFirstChild("CallerDoor"),style.." missing breath")
  assert(await(1.5,function() return playing(voice) and voice.SoundId==ids.CallerDoor end),
   ("adaptive voice failed to play (%s loaded=%s playing=%s gain=%.3f)"):format(
    voice.SoundId,tostring(voice.IsLoaded),tostring(voice.Playing),voice.Volume))
  return voice.Volume,voice.PlaybackSpeed
 end
 local base,slow=breath("Stalker",0)
 local loud,fast=breath("Brute",3)
 assert(loud>base and fast>slow,"no change with power and temperament")
 local bed=game.SoundService.World.Suspense
 score.cry("Stare",pos,workspace:GetServerTimeNow())
 hear("CallerEyes",1.5)
 advance(2)
 assert(bed.Volume==0 and game.SoundService.World.Volume>0,"suspense break masked the world")
 score.update(.1,10,true,true,token,true)
 assert(bed.Volume>0,"attack did not release music")
 clear()
 night:SetAttribute("Mode","Hunter")
 advance(4)
 assert(not token:FindFirstChild("CallerDoor") and bed.Volume==1,"passive cues disclosed Hunter")
 token:Destroy()
 table.insert(out,"adaptive breath, music break and Hunter exclusion")
 score.fail("CallerJaw")
 score.cry("Click",pos,workspace:GetServerTimeNow())
 hear("Click",1.5)
 clear()
 table.insert(out,"legacy click fallback")
end)
local result=if not ok then "FAIL "..tostring(err) elseif #errors>0 then "FAIL "..errors[1] else "OK"
report:FireServer(table.concat(out," | ").." >> "..result)
]=]
print("N_VOICE",test:ExecuteMultiplayerTestAsync(1,"voice"))
