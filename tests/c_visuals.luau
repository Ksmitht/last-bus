-- A real networked client, with a fixed camera and a controlled Presence.
local test=game:GetService("StudioTestService")
local storage=game.ReplicatedStorage
local map=workspace["Briar Glen"]
assert(workspace.StreamingEnabled and workspace.StreamingMinRadius==96 and workspace.StreamingTargetRadius==320,"streaming radii")
assert(workspace.StreamingIntegrityMode==Enum.StreamingIntegrityMode.PauseOutsideLoadedArea,"streaming integrity")
local voice=game:GetService("VoiceChatService")
assert(voice.UseAudioApi==Enum.AudioApiRollout.Enabled and not voice.EnableDefaultVoice,"voice build")
for _,group in {map.Lots,map.Doors} do
 for _,m in group:GetChildren() do assert(m.ModelStreamingMode==Enum.ModelStreamingMode.Atomic,m.Name) end
end
-- Inspect the authoritative map before the client streams in its subset.
local counts={0,0,0}
local budget,lights=0,0
local deep,deepLights=0,0 -- Expansion (the Lower Line and depot annex) streams on its own and has its own budget
local expansion=map:FindFirstChild("Expansion")
for _,o in map:GetDescendants() do
 if expansion and o:IsDescendantOf(expansion) then
  if o:IsA("BasePart") then deep+=1 elseif o:IsA("Light") then deepLights+=1 assert(not o.Shadows,"shadow light "..o.Parent.Name) end
  continue
 end
 if o:IsA("BasePart") then budget+=1 end
 if o:IsA("Light") then
  lights+=1
  if o.Parent.Name=="Bus key" then
   assert(o.Name=="Glint" and not o.Shadows)
   continue
  end
  if o.Parent.Name=="Beacon" then continue end
  -- The depot is always lit: no circuit, Blackout or snapping, so its newer fixtures carry no tag.
  assert(o.Parent:HasTag("Lamp") or o:FindFirstAncestor("Lobby"),o.Parent.Name)
  local circuit=o.Parent:GetAttribute("Circuit")
  if circuit then counts[circuit]+=1 assert(not o.Enabled,o.Parent.Name) end
 end
end
assert(budget<14300 and lights<190,"town budget "..budget.."/"..lights)
assert(deep<2600 and deepLights<115,"expansion budget "..deep.."/"..deepLights)
for _,n in counts do assert(n>=24,"partial district") end
do
 local town=map
 local nodes=town.Nav:GetChildren()
 local overlap=OverlapParams.new()
 overlap.FilterType=Enum.RaycastFilterType.Include
 overlap.FilterDescendantsInstances={town}
 overlap.RespectCanCollide=true
 local blocked={}
 local function clear(c)
  for _,p in workspace:GetPartBoundsInBox(c,Vector3.new(3.4,4.7,3.4),overlap) do
   -- Regions takes these away at the start and returns them for map variants and earthquakes (x_regions).
   if p:FindFirstAncestor("Blockade") or p:FindFirstAncestor("FalseBus") then continue end
   print("BLOCK",p.Name,c.Position) table.insert(blocked,p.Name.." at "..tostring(c.Position))
  end
 end
 local east,north=0,0
 for _,p in nodes do
  clear(p.CFrame)
  east=math.max(east,p.Position.X)
  north=math.min(north,p.Position.Z)
 end
 assert(east>300 and north< -300,"forest spurs")
 for j=0,11 do clear(town.Marks.PlayerSpawn.CFrame*CFrame.new((j%4-1.5)*5,-.9,math.floor(j/4)*6)) end
 clear(town.Marks.KeeperStart.CFrame)
 clear(town.Marks.BusStop.CFrame)
 assert(#blocked==0,"blocked markers "..table.concat(blocked,", "))
end
print("STREAM",budget,lights,"markers clear, voice API enabled, default routing disabled")
for _,s in game.ServerScriptService:GetChildren() do
 if s:IsA("Script") then s.Enabled=s.Name=="Terrain" end
end
for _,s in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
 if s:IsA("LocalScript") and s.Name~="Graphics" and s.Name~="Atmos" then s.Enabled=false end
end
local remote=Instance.new("RemoteEvent",storage)
remote.Name="VisualReport"
Instance.new("RemoteEvent",storage.Night).Name="TownEvent"
local stub=Instance.new("Script")
stub.Source=[=[
local test=game:GetService("StudioTestService")
task.delay(90,function() test:EndTest("timeout") end)
game.ReplicatedStorage.VisualReport.OnServerEvent:Connect(function(player,line)
 if typeof(line)=="Vector3" then game.ReplicatedStorage.Night.TownEvent:FireClient(player,"Crows",line)
 else test:EndTest(line) end
end)
local token=Instance.new("Part")
token.Anchored=true token.CanCollide=false token.CanQuery=false token.Transparency=1
token.Name="Presence" token:SetAttribute("Mode","Quiet") token.Parent=workspace["Briar Glen"].Marks
local night=game.ReplicatedStorage.Night
night:SetAttribute("Phase","Night")
night:SetAttribute("Weather","Rain")
]=]
stub.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Source=[==[
local storage=game.ReplicatedStorage
local remote=storage:WaitForChild("VisualReport")
local results={}
local function check()
 local player=game.Players.LocalPlayer
 local lighting=game.Lighting
 local tags=game:GetService("CollectionService")
 local town=workspace:WaitForChild("Briar Glen",12)
 for _,name in {"Marks","Nav","Masts","Relays","Cabinets","Last Bus","Lobby","Hides","Keys","Batteries","Walkies"} do
  local m=town:WaitForChild(name,10)
  assert(m and m.ModelStreamingMode==Enum.ModelStreamingMode.Persistent and #m:GetChildren()>0,name)
 end
 -- Six boxes a district. The South Feeder stands in for the record shop's old Market box.
 local districts={0,0,0}
 for _,panel in town.Cabinets:GetChildren() do
  local circuit=panel:GetAttribute("Circuit")
  assert(districts[circuit],"objectives: circuit of "..panel.Name)
  districts[circuit]+=1
 end
 for i,n in districts do assert(n==6,"objectives: "..n.." fuse boxes in district "..i) end
 local feeder=town.Cabinets:FindFirstChild("South Feeder")
 assert(feeder and feeder:GetAttribute("Circuit")==1 and not town.Cabinets:FindFirstChild("VINYL 45"),"objectives: South Feeder")
 assert(#town.Cabinets:GetChildren()==18 and #town.Relays:GetChildren()==3 and town.Masts:FindFirstChild("Mast beacon"),"objectives")
 table.insert(results,"persistent 11")
 local token=town.Marks:WaitForChild("Presence",10)
 local render=require(storage:WaitForChild("Effigy"))
 local cam=workspace.CurrentCamera
 local gui=player:WaitForChild("PlayerGui"):WaitForChild("Film",10)
 assert(gui,"no film")
 -- Persistent landmarks arrive before the local street. Wait for that street
 -- explicitly so a cold Studio client sees the lamp beside its spawn.
 local spawnAt=town.Marks.PlayerSpawn.Position
 player:RequestStreamAroundAsync(spawnAt,10)
 local timeout=os.clock()+10
 local function street()
  for _,p in tags:GetTagged("Lamp") do
   if p.Name=="Street lamp" and p:FindFirstChild("Glow") and (p.Position-spawnAt).Magnitude<90 then return p end
  end
 end
 repeat task.wait(.15) until street() or os.clock()>timeout
 local parts,lights,lamps,always=0,0,{0,0,0},0
 local extra=0 -- expansion and depot lights, budgeted apart from the town
 local nearest=assert(street(),"street beside spawn failed to stream")
 for _,o in town:GetDescendants() do
  if o:IsA("BasePart") then parts+=1 end
  if o:IsA("Light") then
   lights+=1
   local p=o.Parent
   if p.Name=="Bus key" then
    assert(o.Name=="Glint" and not o.Shadows)
    continue
   end
   if p.Name=="Beacon" then continue end
   -- The expansion and the depot's newer fixtures are off the town grid.
   if p:FindFirstAncestor("Expansion") or (p:FindFirstAncestor("Lobby") and not tags:HasTag(p,"Lamp")) then lights-=1 extra+=1 continue end
   assert(tags:HasTag(p,"Lamp"),"untagged "..p:GetFullName())
   local n=p:GetAttribute("Circuit")
   if n then
    assert(not o.Enabled,"district powered too early")
    lamps[n]+=1
   else always+=1 end
  end
 end
 table.insert(results,string.format("%d parts %d lights lamps %d/%d/%d +%d",parts,lights,lamps[1],lamps[2],lamps[3],always))
 assert(parts<15000 and lights<170 and extra<130 and always>=4,"budget or permanent lights "..parts.."/"..lights.."/"..extra)

 for _,name in {"PlayerSpawn","BusStop","KeeperStart"} do assert(town.Marks:FindFirstChild(name),name) end
 local nodes=town.Nav:GetChildren()
 for _,folder in {town.Marks,town.Nav} do
  for _,p in folder:GetChildren() do
   if p==token then continue end
   assert(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch and p.Transparency==1,"visible marker")
   if folder==town.Nav then assert(p.Name=="Street","nav name") end
  end
 end
 assert(#nodes>130,"short network")
 table.insert(results,#nodes.." street nodes")
 local visited={[nodes[1]]=true}
 local queue={nodes[1]}
 local idx=1
 while queue[idx] do
  for _,p in nodes do
   if not visited[p] and (p.Position-queue[idx].Position).Magnitude<=26 then
    visited[p]=true table.insert(queue,p)
   end
  end
  idx+=1
 end
 assert(#queue==#nodes,"disconnected nav "..#queue)
 table.insert(results,"all connected")
 player:SetAttribute("LowQuality",false)
 cam.CameraType=Enum.CameraType.Scriptable
 local eye=Vector3.new(nearest.Position.X,5,nearest.Position.Z)
 cam.CFrame=CFrame.new(eye)
 game:GetService("RunService"):BindToRenderStep("VisualCamera",Enum.RenderPriority.Camera.Value+1,function()
  cam.CameraType=Enum.CameraType.Scriptable
  cam.CFrame=CFrame.new(eye)
 end)
 local light=nearest.Glow
 local output=light.Brightness
 light.Enabled=true
 task.wait(1.5)
 local far=lighting.FogEnd
 assert(far>77 and far<104 and nearest.Material==Enum.Material.Neon,"far fog / power "..far)
 assert(gui.Grain.IsLoaded and gui.Falloff.IsLoaded,"overlay "..tostring(gui.Grain.IsLoaded).."/"..tostring(gui.Falloff.IsLoaded))
 local rain=workspace["Rain cloud"].Rain
 local mist=workspace["Valley vapour"].Mist
 local textures={}
 game:GetService("ContentProvider"):PreloadAsync({rain,mist},function(id,status) textures[id]=status.Name end)
 for _,o in {rain,mist} do assert(textures[o.Texture]=="Success","texture "..o.Texture.." "..tostring(textures[o.Texture])) end
 table.insert(results,"grain, vignette, rain, mist loaded")
 token.CFrame=CFrame.new(eye+Vector3.new(0,-1.9,-14))*CFrame.Angles(0,math.pi,0)
 token:SetAttribute("Mode","Watch")
 for _=1,90 do render(token,1/60) end
 local model=workspace:FindFirstChild("The Night Caller")
 assert(model and model.Overcoat.Transparency<.01,"Watch")
 local count=#model:GetChildren()
 local eyes,meshes,coats,exterior=0,0,0,0
 for _,p in model:GetChildren() do
  if p.Name=="Pinpoint" then eyes+=1 end
  if p:IsA("MeshPart") then meshes+=1 end
  if p:FindFirstChildOfClass("SurfaceAppearance") then coats+=1 end
  assert(p.Anchored and not p.CanCollide and not p.CanQuery,"physical creature")
 end
 for _,p in town:GetDescendants() do
  if p.Name=="Exterior" and p:IsA("MeshPart") then exterior+=1 end
 end
 table.insert(results,("meshes: caller %d PBR %d scenery %d"):format(meshes,coats,exterior))
 -- Eight body/head sections, ten limb segments and two sets of hands,
 -- nails and feet. Teeth, dark cavities and two nail sets are uncoated.
 assert(meshes<=24 and coats<=20,"mesh budget")
 assert(workspace:FindFirstChild("River mist") and #tags:GetTagged("Puddle")>0,"wet valley")
 assert(model:FindFirstChild("Mucus") and model:FindFirstChild("Droplet") and model:FindFirstChild("Vertebra"),"anatomy")
 assert(model.Overcoat.Reflectance>.08 and model.Cranium.Reflectance==0,"wet skin, dry bone")
 assert(count<=185 and eyes==2,"rig budget / eyes "..count)
 remote:FireServer(eye)
 local upright=model.Cranium.Position.Y
 assert(model.Hook.Position.Y<2 and model.Overcoat.Size.Y>2.4,"reach or torso size")
 task.wait(2)
 assert(workspace:FindFirstChild("Flock"),"flock did not take flight")
 local close=lighting.FogEnd
 table.insert(results,string.format("fog %.1f -> %.1f",far,close))
 assert(close>39 and close<52 and light.Brightness<output,string.format("flicker %.2f / %.2f active %s lamp distance %.1f token distance %.1f",light.Brightness,output,tostring(light.Enabled),(cam.CFrame.Position-nearest.Position).Magnitude,(cam.CFrame.Position-token.Position).Magnitude))
 token:SetAttribute("Mode","Hunt")
 for _=1,60 do render(token,1/60) end
 local chase=model.Cranium.Position.Y
 assert(chase<upright-3 and chase>1,"lope")
 local paw
 for _,p in model:GetChildren() do
  if p.Name=="Palm" and token.CFrame:PointToObjectSpace(p.Position).X>0 then paw=p end
 end
 local planted=paw.Position
 token.CFrame*=CFrame.new(0,0,-2)
 for _=1,20 do render(token,1/60) end
 assert((paw.Position-planted).Magnitude<.04,"sliding front paw")
 token.CFrame*=CFrame.new(0,0,-3.7)
 for _=1,20 do render(token,1/60) end
 assert(paw.Position.Y>planted.Y+.85,"front paw did not lift")
 table.insert(results,"stride plants + lifts")
 token:SetAttribute("Mode","Glass")
 render(token,1/60)
 local start=model.Cranium.Position.Y
 task.wait(.45)
 for _=1,30 do render(token,1/60) end
 local glass=model.Cranium.Position.Y
 assert(glass>start+3 and glass>=5 and glass<8.5,"sill "..glass)
 table.insert(results,string.format("rig %d Watch %.1f Hunt %.1f Glass %.1f",count,upright,chase,glass))
 token:SetAttribute("Mode","Quiet")
 for _=1,60 do render(token,1/60) end
 assert(not model.Parent,"glass exit")
 token:SetAttribute("Mode","Glimpse")
 for _=1,20 do render(token,1/60) end
 assert(model.Parent and model.Overcoat.Transparency>.1 and model.Overcoat.Transparency<.4,"silhouette")
 token:SetAttribute("Mode","Quiet")
 for _=1,25 do render(token,1/60) end
 task.wait(2.2)
 assert(not workspace:FindFirstChild("Flock"),"lingering flock")
 assert(not model.Parent and light.Enabled and light.Brightness==output and lighting.FogEnd>75,"restore")
 light.Enabled=false
 player:SetAttribute("LowQuality",true)
 task.wait(.4)
 assert(not lighting["Night focus"].Enabled and gui.Grain.ImageTransparency>.98 and rain.Rate<=150,"low")
 assert(not light.Enabled and nearest.Material~=Enum.Material.Neon,"client repowered lamp")
 player:SetAttribute("LowQuality",false)
 task.wait(.3)
 assert(lighting["Night focus"].Enabled,"quality restore")
 table.insert(results,"Glimpse + restore + low quality")

 local night=storage.Night
 local grade=lighting["Night exposure"]
 local base=lighting.ExposureCompensation
 player:SetAttribute("Brightness",0)
 task.wait(.3)
 assert(grade.Brightness<0 and grade.Contrast>0 and lighting.ExposureCompensation<base,"dark")
 player:SetAttribute("Brightness",1)
 task.wait(.3)
 assert(grade.Brightness>.07 and grade.Contrast<0 and lighting.ExposureCompensation>base,"bright")
 player:SetAttribute("Brightness",.5)
 player:SetAttribute("ReduceFlicker",true)
 light.Enabled=true
 token:SetAttribute("Mode","Watch")
 task.wait(1.4)
 assert(grade.Brightness==0 and lighting.ExposureCompensation==base,"neutral")
 local changes=0
 local floor=math.huge
 local last=light.Brightness
 local started=os.clock()
 repeat
  task.wait()
  if last~=light.Brightness then changes+=1 last=light.Brightness end
  floor=math.min(floor,light.Brightness)
 until os.clock()-started>=1
 assert(changes<=3 and floor>output*.7,"unsafe flicker "..changes.." "..floor)
 light.Enabled=false
 task.wait(.35)
 local tail=nearest:FindFirstChild("Afterglow")
 assert(tail and tail.Enabled and tail.Brightness>0 and tail.Brightness<floor and not light.Enabled,"power cut")
 task.wait(.95)
 assert(not nearest:FindFirstChild("Afterglow") and not light.Enabled,"fade cleanup")
 token:SetAttribute("Mode","Quiet")
 light.Enabled=true
 task.wait(.38)
 assert(light.Brightness>0 and light.Brightness<output,"fade in")
 table.insert(results,"brightness + gentle "..changes.."/s + power fades")

 eye=town.Marks.BusStop.Position+Vector3.new(0,3,-12)
 task.wait(2.5)
 local clearFog=lighting.FogEnd
 night:SetAttribute("Modifier","ThickFog")
 task.wait(1.5)
 local thick=lighting.FogEnd
 assert(math.abs(thick/clearFog-.6)<.07 and lighting.FogStart<5,"thick fog "..thick)
 night:SetAttribute("Difficulty","Nightmare")
 task.wait(.35)
 assert(lighting.ExposureCompensation<base,"nightmare")
 table.insert(results,string.format("fog %.1f / %.1f",clearFog,thick))
 night:SetAttribute("Modifier","")
 night:SetAttribute("Difficulty","Normal")
 local score=require(storage.Score)
 local heard,horns={},{}
 local sub=score.onCue(function(kind,pos)
  heard[kind]=pos
  if kind=="Horn" then table.insert(horns,os.clock()) end
 end)
 -- In the live game Nightfall advances the score on every frame.
 local mix=game:GetService("RunService").Heartbeat:Connect(function(dt)
  score.update(dt,1e5,false,false,token,true)
 end)
 night:SetAttribute("Climax",true)
 task.wait(2.6)
 local point=workspace.Terrain:FindFirstChild("Route 07")
 local origin=town.Marks.BusStop.Position
 assert(heard.Siren==origin and heard.Horn==origin,"cue location")
 assert(point and point.WorldPosition==origin and point.Siren.Playing and point.Horn.Playing,"bus routing")
 assert(point.Horn.SoundGroup.Name=="World" and point.Horn.RollOffMaxDistance>600,"horn range")
 assert(game.SoundService.Throb.Volume>0,"tension layer")
 assert(grade.TintColor.B<1 and lighting.FogEnd>103,"final run grade "..lighting.FogEnd)
 assert(town["Last Bus"].Light.Glow.Range>25,"headlights")
 local deadline=os.clock()+14
 repeat task.wait(.25) until #horns>=2 or os.clock()>deadline
 assert(#horns==2 and math.abs(horns[2]-horns[1]-12)<.6,"horn cadence")
 night:SetAttribute("Climax",false)
 task.wait(1.7)
 assert(not point.Parent and grade.TintColor==Color3.new(1,1,1),"climax cleanup")
 sub:Disconnect() mix:Disconnect()
 table.insert(results,string.format("siren + horn %.2fs + beacon",horns[2]-horns[1]))

 -- Exercise the trail at a known streamed road, independent of the camera
 -- used for the pose tests above. Step the local fade through its full life.
 local trail=workspace["Wet tracks"]
 local at=town.Marks.BusStop.CFrame
 token.CFrame=at token:SetAttribute("Mode","Hunt")
 for k=1,120 do token.CFrame=at*CFrame.new(-k*.1,0,0) render(token,.017) end
 assert(#trail:GetChildren()>=2,"no wet tracks")
 local sole=trail:GetChildren()[1].Slime
 assert(sole.Reflectance>.2 and not sole.CanQuery,"track material")
 token:SetAttribute("Mode","Quiet")
 for _=1,23 do render(token,1) end
 assert(sole.Parent and sole.Transparency>.32,"premature cleanup or no fade")
 for _=1,9 do render(token,1) end
 assert(#trail:GetChildren()==0,"old trail remained")
 table.insert(results,"wet prints fade and expire")
 local skins=require(storage:WaitForChild("Skins"))
 local max=0
 for _,skin in skins do
  assert(skins.byId[skin.Id]==skin and typeof(skin.Beam)=="Color3","skin index")
  local model=skin.build(workspace)
  assert(model.PrimaryPart==model.Grip and model.Lens.Position.Z<0,"grip")
  local pieces=0
  for _,p in model:GetDescendants() do
   assert(not p:IsA("Light"),"extra light")
   if p:IsA("BasePart") then
    pieces+=1
    assert(not p.Anchored and p.Massless and not p.CanCollide and not p.CanQuery and not p.CanTouch,"physics")
    if p~=model.PrimaryPart then
     local weld=p:FindFirstChildOfClass("WeldConstraint")
     assert(weld and weld.Part0==model.PrimaryPart and weld.Part1==p,"loose part")
    end
   end
  end
  assert(pieces<=14,"part budget")
  max=math.max(max,pieces)
  model:Destroy()
 end
 assert(#skins>=6 and #skins<=8,"selection")
 table.insert(results,#skins.." skins max "..max)
end
local ok,err=pcall(check)
remote:FireServer(table.concat(results," | ").." >> "..(ok and "OK" or tostring(err)))
]==]
client.Parent=game.StarterPlayer.StarterPlayerScripts
print("VISUALS",test:ExecuteMultiplayerTestAsync(1,"visuals"))
