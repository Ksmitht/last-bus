-- Every id in ReplicatedStorage.Sounds (and every fallback file) must load on a real client.
local test=game:GetService("StudioTestService")
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="AudioReport"
local server=Instance.new("Script",game.ServerScriptService)
server.Source=[[
local test=game:GetService("StudioTestService")
task.delay(70,function() test:EndTest("timeout") end)
game.ReplicatedStorage.AudioReport.OnServerEvent:Connect(function(_,s) test:EndTest(s) end)
]]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local list=require(game.ReplicatedStorage:WaitForChild("Sounds"))
local cp=game:GetService("ContentProvider")
for _,name in {"RadioStatic","Engine","AirBrake","Horn","Siren"} do assert(list[name],name) end
local made,fall={}, {}
for name,e in list do
 if e.room then
  assert(e.id and e.loop and not e.file and not e.fallback,"Invalid room loop "..name)
 else
  assert(e.file or e.fallback,"Missing fallback for "..name)
 end
 local s=Instance.new("Sound") s.SoundId=e.file and "rbxasset://sounds/"..e.file or "rbxassetid://"..e.id s.Volume=0 s.Parent=game.SoundService made[name]=s
 if e.fallback and not fall[e.fallback] then
  local f=Instance.new("Sound") f.SoundId="rbxasset://sounds/"..e.fallback f.Volume=0 f.Parent=game.SoundService fall[e.fallback]=f
 end
end
local all={}
for _,s in made do table.insert(all,s) end
for _,s in fall do table.insert(all,s) end
local status={}
task.spawn(function() pcall(function() cp:PreloadAsync(all,function(id,st) status[id]=st.Name end) end) end)
local t=os.clock()
repeat task.wait(.5)
 local done=true
 for _,s in all do if not s.IsLoaded and not status[s.SoundId] then done=false end end
until done or os.clock()-t>40
task.wait(1)
local ok,bad={}, {}
local names={} for n in made do table.insert(names,n) end table.sort(names)
for _,n in names do
 local s=made[n]
 if s.IsLoaded and s.TimeLength>0 then table.insert(ok,string.format("%s=%.1f",n,s.TimeLength))
 else table.insert(bad,n.."("..tostring(status[s.SoundId])..")") end
end
-- Simulate a failed id: the running Wind loop must switch to its bundled fallback and play.
local Score=require(game.ReplicatedStorage:WaitForChild("Score"))
Score.fail("Wind")
local w=game.SoundService:FindFirstChild("Wind")
local t2=os.clock() repeat task.wait(.2) until (w and w.IsLoaded) or os.clock()-t2>8
local swap=w and w.SoundId=="rbxasset://sounds/action_falling.ogg" and w.IsLoaded and w.Playing
local oneShot=Score.make("Wind",game.SoundService)
swap=swap and oneShot and oneShot.SoundId:find("rbxasset",1,true)~=nil
local smoke,err=pcall(function()
 local pos=workspace.CurrentCamera.CFrame.Position+Vector3.new(10,0,0)
 local cues={}
 local connection=Score.onCue(function(kind,at)
  if cues[kind] then cues[kind]="repeat" else cues[kind]=at or true end
 end)
 Score.splash(pos) Score.drip(pos)
 Score.whisper() Score.caught() Score.blackout(pos)
 Score.glimpse(pos) Score.event("Mimic",pos) Score.event("Mimic",pos) Score.event("Crows",pos)
 local whisper=game.SoundService:FindFirstChild(list.CallerLast and not Score.failed.CallerLast and "CallerLast" or "Whisper")
 assert(whisper and whisper.SoundGroup.Name=="Self","whisper must bypass the world bus")
 local calls=0
 for _,v in workspace.Terrain:GetDescendants() do
  if (v.Name=="Hello" or v.Name=="Answer") and v:IsA("Sound") and v:FindFirstChildOfClass("DistortionSoundEffect") then
   assert(v.Parent:IsA("Attachment") and (v.Parent.WorldPosition-pos).Magnitude<.01,"call origin")
   calls+=1
  end
 end
 assert(calls==2,"missing positional calls")
 Score.walkie() Score.walkie() Score.ping() Score.hide(true)
 local bursts=0
 for _,v in game.SoundService:GetChildren() do if v.Name=="RadioStatic" then bursts+=1 end end
 assert(bursts==1,"overlapping radio bursts")
 local stand=Instance.new("Part")
 stand.Position=pos stand.Anchored=true stand.Transparency=1 stand.CanCollide=false stand.Parent=workspace
 Score.door(stand,true) Score.glass(stand)
 Score.switch(stand,false) Score.switch(stand,true)
 Score.update(.25,10,true,true,stand,true)
 Score.update(.25,10,true,true,stand,true)
 for _,kind in {"Phone","Dog","Lamp","Howl","Alarm"} do Score.event(kind,pos) end
 task.wait(.1)
 for _,kind in {"Splash","Door","Glass","Footsteps","Growl","Mimic","Crows","Phone","Alarm","Dog","Howl","Lamp","Blackout","Switch","Power"} do
  assert(cues[kind]==pos,kind.." cue "..tostring(cues[kind]))
 end
 for _,kind in {"Whisper","Captured","Ping","Walkie","Heartbeat","Breath"} do
  assert(cues[kind]==true,kind.." local cue "..tostring(cues[kind]))
 end
 connection:Disconnect()
 Score.hide(false)
 stand:Destroy()
end)
local fb={}
for f,s in fall do table.insert(fb,f..(s.IsLoaded and s.TimeLength>0 and "+" or "-")) end
game.ReplicatedStorage.AudioReport:FireServer("LOADED "..#ok.." | "..table.concat(ok," ").." || FAILED "..#bad.." | "..table.concat(bad," ").." || FALLBACKS "..table.concat(fb," ").." || SWAP "..tostring(swap).." || MIX "..(smoke and "OK" or tostring(err)))
]]
print("AUDIO",test:ExecuteMultiplayerTestAsync(1,"audio"))
