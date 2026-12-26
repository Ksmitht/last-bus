-- The real Cull.client on a real client, with the camera and the night's attributes driven by hand and every other
-- script off. Checks what is lit and shadowed from each kind of camera, and that it all comes back.
local server=[=[
local service=game:GetService("StudioTestService")
game.Players.CharacterAutoLoads=false
-- Nobody has a character here, so say where to stream the street from.
local focus=Instance.new("Part")
focus.Anchored=true focus.CanCollide=false focus.Transparency=1 focus.Position=Vector3.new(-144,12,-90)
focus.Parent=workspace
local function follow(p) p.ReplicationFocus=focus end
game.Players.PlayerAdded:Connect(follow)
for _,p in game.Players:GetPlayers() do follow(p) end
game.ReplicatedStorage.CullReport.OnServerEvent:Connect(function(_,message) service:EndTest(message) end)
task.delay(120,function() service:EndTest("FAIL timeout") end)
]=]
local client=[=[
local rs=game.ReplicatedStorage
local Lighting=game:GetService("Lighting")
local me=game.Players.LocalPlayer
local V=Vector3.new
local checks,errors={},{}
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("Cull") then table.insert(errors,message) end
end)
local ok,problem=pcall(function()
 repeat task.wait() until workspace.CurrentCamera
 local cam=workspace.CurrentCamera
 cam.CameraType=Enum.CameraType.Scriptable
 local town=workspace:WaitForChild("Briar Glen")
 local arch=town:WaitForChild("Expansion"):WaitForChild("Architecture")
 local lobby=town:WaitForChild("Lobby")
 local annex=lobby:WaitForChild("Annex")
 local floor=lobby:WaitForChild("Floor")
 lobby:WaitForChild("Trophy")
 local streets,since=0,os.clock()
 repeat
  task.wait(.5)
  streets=0
  for _,o in town:GetDescendants() do if o:IsA("Light") and o.Shadows then streets+=1 end end
 until streets>=20 or os.clock()-since>40
 task.wait(4)
 local below,hatch,depot,lamps,others={},{},{},{},{}
 for _,o in town:GetDescendants() do
  if not o:IsA("Light") or not o.Parent:IsA("BasePart") then continue end
  local p=o.Parent
  if o.Shadows then lamps[o]=p.Position end
  if p:HasTag("Lamp") then others[o]=o.Enabled
  elseif o:IsDescendantOf(arch) then (p.Position.Y< -100 and below or hatch)[o]=p.Position
  elseif o:IsDescendantOf(annex) or o:IsDescendantOf(lobby.Trophy) then depot[o]=p.Position
  else others[o]=o.Enabled end
 end
 local function size(t) local n=0 for _ in t do n+=1 end return n end
 local nb,nh,nd,nl=size(below),size(hatch),size(depot),size(lamps)
 assert(nb>=20 and nh>=4 and nd>=8 and nl>=10,("streamed %d %d %d %d"):format(nb,nh,nd,nl))
 local function lit(t) local n=0 for o in t do if o.Enabled then n+=1 end end return n end
 local eye
 local function expect(name,b,h,d)
  assert(lit(below)==(b and nb or 0) and lit(hatch)==(h and nh or 0) and lit(depot)==(d and nd or 0),
   ("%s: below %d/%d hatch %d/%d depot %d/%d"):format(name,lit(below),nb,lit(hatch),nh,lit(depot),nd))
  for o,on in others do assert(o.Enabled==on,name..": switched "..o:GetFullName()) end
 end
 local function shadow(name,sure,never)
  for o,pos in lamps do
   local d=(pos-eye).Magnitude
   if d<sure then assert(o.Shadows,name..": shadow missing at "..d) end
   if d>never then assert(not o.Shadows,name..": shadow at "..d) end
  end
 end
 local night=rs:WaitForChild("Night")
 local function go(pos,settle)
  eye=pos
  cam.CFrame=CFrame.new(pos)
  task.wait(settle or .1) -- a cut is put right at once, not on the next slow pass
 end
 night:SetAttribute("Phase","Night")
 me:SetAttribute("InDepot",nil)
 Lighting.FogEnd=92
 local street,ward,room=V(-144,12,-90),V(-72,-158,-34),floor.Position+V(-20,5,4)
 go(street)
 expect("before",true,true,true)
 local listener=me.PlayerScripts:WaitForChild("Cull")
 listener.Enabled=true
 task.wait(.6)
 expect("surface",false,true,false) shadow("surface",130,155)
 go(ward)
 expect("underground",true,false,false) shadow("underground",0,0)
 go(street)
 expect("back up",false,true,false) shadow("back up",130,155)
 table.insert(checks,("surface, underground: %d + %d + %d lights, %d shadows"):format(nb,nh,nd,nl))
 go(V(-72,-70,-34))
 expect("in the rock",true,true,false)
 table.insert(checks,"free camera")

 me:SetAttribute("InDepot",true) night:SetAttribute("Phase","Lobby")
 go(room)
 expect("depot",false,true,true) shadow("depot",250,280)
 me:SetAttribute("InDepot",nil) night:SetAttribute("Phase","Night")
 go(floor.Position+V(0,5,60),.4)
 expect("street outside the depot",false,true,true)
 table.insert(checks,"depot, inside and from the street")
 -- The camera decides, never the player: watching someone below, and a feed from there.
 me:SetAttribute("Status","Out") go(street) go(ward)
 expect("spectating below",true,false,false)
 go(street) expect("next teammate",false,true,false)
 me:SetAttribute("Status","Playing") me:SetAttribute("FieldRoom","Underground") me:SetAttribute("SecurityFeed",true)
 expect("CCTV street",false,true,false)
 go(V(72,-157,34)) expect("CCTV below",true,false,false)
 me:SetAttribute("FieldRoom",nil) me:SetAttribute("SecurityFeed",nil)
 table.insert(checks,"spectator, CCTV")
 go(street)
 Lighting.FogEnd=300
 task.wait(.5) shadow("clear view",250,280)
 Lighting.FogEnd=92
 task.wait(.5) shadow("fog again",130,155)
 table.insert(checks,"fog")

 -- Low quality keeps its 80 studs.
 me:SetAttribute("LowQuality",true)
 go(ward,.5)
 for o,pos in below do
  local d=(pos-eye).Magnitude
  assert(o.Enabled==(d<=80),"low quality at "..d)
 end
 me:SetAttribute("LowQuality",nil)
 task.wait(.5) expect("quality back",true,false,false)
 table.insert(checks,"low quality")

 -- If a light does change on the server after all, that is what comes back.
 local one=next(below)
 one.Enabled=false
 go(street) go(ward)
 assert(not one.Enabled,"server's off was lost")
 one.Enabled=true
 go(street)
 assert(not one.Enabled,"not switched off again")
 one.Enabled=false task.wait(.1) one.Enabled=true task.wait(.1)
 assert(not one.Enabled,"a change showed through")
 go(ward) expect("server change",true,false,false)
 -- Streaming.
 go(street)
 local fresh=one.Parent:Clone()
 fresh:FindFirstChildWhichIsA("Light").Enabled=true
 fresh:FindFirstChildWhichIsA("Light"):SetAttribute("Zone",nil)
 fresh.Parent=arch
 task.wait(.1)
 local light=fresh:FindFirstChildWhichIsA("Light")
 assert(not light.Enabled,"streamed in lit")
 fresh.Parent=nil
 task.wait(.1)
 assert(light.Enabled and light:GetAttribute("Zone")==nil,"streamed out dark")
 fresh:Destroy()
 table.insert(checks,"server changes, streaming")
 night:SetAttribute("Phase","Results") task.wait(.4) expect("results",false,true,true)
 night:SetAttribute("Phase","Night") task.wait(.4)
 listener:Destroy()
 task.wait(.2)
 expect("cleanup",true,true,true) shadow("cleanup",1e6,1e6)
 for _,t in {below,hatch,depot} do for o in t do assert(o:GetAttribute("Zone")==nil,"mark left") end end
 table.insert(checks,"phases, cleanup")
end)
rs:WaitForChild("CullReport"):FireServer(table.concat(checks," | ").." >> "..(not ok and "FAIL "..tostring(problem) or errors[1] and "FAIL "..errors[1] or "OK"))
]=]
if not game then
 local compile=require("@lune/luau").compile
 assert(compile(server) and compile(client))
 print("X_CULL scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("CullInTests",true)
local scripts=game.StarterPlayer.StarterPlayerScripts
for _,root in {game.ServerScriptService,scripts} do
 for _,s in root:GetDescendants() do
  if s:IsA("Script") or s:IsA("LocalScript") then s.Enabled=false end
 end
end
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="CullReport"
local runner=Instance.new("Script")
runner.Name="CullRunner"
runner.Source=server
runner.Parent=game.ServerScriptService
local observer=Instance.new("LocalScript")
observer.Name="CullObserver"
observer.Source=client
observer.Parent=scripts
print("X_CULL",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1,"x_cull"))
