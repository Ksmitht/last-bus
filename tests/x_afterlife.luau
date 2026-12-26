-- Two clients: one is out, one is still playing. Requests go over the real remote from the bar on the ghost's screen;
-- both clients report what they actually drew.
local runner=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Players=game:GetService("Players")
local test=game:GetService("StudioTestService")
local Tags=game:GetService("CollectionService")
local ask=game.ReplicatedStorage.AfterAsk
local errors=game.ReplicatedStorage.AfterError
local V=Vector3.new
local notes,done={},false
local function finish(text)
 if done then return end
 done=true
 test:EndTest(table.concat(notes," | ").." >> "..text)
end
task.delay(200,function() finish("FAIL timeout") end)
errors.OnServerEvent:Connect(function(p,msg) finish("FAIL client "..p.Name..": "..tostring(msg)) end)
local function waitFor(msg,f,seconds)
 local limit=os.clock()+(seconds or 6)
 repeat local v=f() if v then return v end task.wait(.08) until os.clock()>limit
 error(msg,2)
end
local ok,err=pcall(function()
 waitFor("hook",function() return H.ready end,50)
 assert(H.waitTerrain(60),"terrain")
 H.startRound(2)
 waitFor("night",function() return H.active() end,45)
 local night,town,ai,crew,now=H.night,H.town,H.ai,H.crew,H.now
 local remote=night:WaitForChild("Afterlife",10)
 local api=game.ServerScriptService:WaitForChild("Afterlife"):WaitForChild("Test",10)
 local function request(p,...) return api:Invoke("request",p,...) end
 local function state(p) return ask:InvokeClient(p,"state") end
 local function rest(p) api:Invoke("rest",p) end
 local a,b=unpack(Players:GetPlayers())
 ai:rest(now(),1e6)
 for _,p in {a,b} do crew[p].safe=now()+1e6 end
 local rb=H.playRoot(b)
 rb.Anchored=true
 local function put(pos) rb.CFrame=CFrame.new(pos) end

 -- Roles: the living, and anyone not out, are refused and see no bar.
 assert(not request(a,"Flicker",b) and not request(b,"Whisper",rb.Position,V(0,-1,0)),"a living player used a power")
 assert(not state(a).bar,"bar while playing")
 H.status(b,"Down") assert(not request(b,"Cameras"),"downed player used a power") H.status(b,"Playing")
 H.status(a,"Escaped") assert(not request(a,"Cameras"),"escaped player used a power")
 H.status(a,"Out")
 waitFor("no bar",function() return state(a).bar end)
 assert(not state(b).bar,"living player has the bar")
 night:SetAttribute("Mode","Hunter") assert(not request(a,"Cameras"),"power in Hunter mode") night:SetAttribute("Mode","Classic")
 table.insert(notes,"roles")

 -- Flicker: nothing without power; then a real dip that ends on the same brightness, with the server's light untouched.
 local lamp
 for _,l in Tags:GetTagged("Lamp") do
  if l.Name=="Street lamp" and l:GetAttribute("Circuit")==1 and l:IsDescendantOf(town) then
   local floor=H.ground(l.Position+V(3,0,3),0,60)
   if floor and not api:Invoke("lamp",floor+V(0,3,0)) then lamp=l break end
  end
 end
 assert(lamp,"no dark street lamp")
 local light=lamp:FindFirstChildWhichIsA("Light")
 local ground=H.ground(lamp.Position+V(3,0,3),0,60)
 put(ground+V(0,3,0))
 api:Invoke("energy",100)
 local good,why=request(a,"Flicker",b)
 assert(not good and why=="Lamp" and api:Invoke("energy")>=100,"unpowered lamp: "..tostring(good).." "..tostring(why))
 H.powered[1]=true
 night:SetAttribute("RegionEvent","Refresh")
 night:SetAttribute("RegionEvent","")
 assert(light.Enabled,"test lamp has no power")
 lamp:SetAttribute("Snapped",true) assert(api:Invoke("lamp",lamp.Position)~=lamp,"snapped lamp chosen") lamp:SetAttribute("Snapped",nil)
 night:SetAttribute("RegionEvent","Blackout") assert(not api:Invoke("lamp",lamp.Position),"lamp in a Blackout") night:SetAttribute("RegionEvent","")
 assert(api:Invoke("lamp",lamp.Position)==lamp,"nearest lamp")
 task.wait(1.6) -- the client's own fade-in
 put(lamp.Position-V(0,6,0))
 local before=light.Brightness
 local changes=0
 local watch=light.Changed:Connect(function() changes+=1 end)
 local seen
 task.spawn(function() seen=ask:InvokeClient(b,"dip",lamp) end)
 task.wait(.3)
 rest(a)
 ask:InvokeClient(a,"use","Flicker")
 waitFor("dip report",function() return seen end,12)
 watch:Disconnect()
 assert(seen.dips==3 and seen.low<seen.from*.3,"flicker not seen: "..seen.dips.." dips, "..seen.low.." of "..seen.from)
 assert(math.abs(seen.last-seen.from)<.002 and seen.color,"lamp not restored: "..seen.last.." of "..seen.from)
 assert(changes==0 and light.Enabled and light.Brightness==before,"server lamp changed")
 assert(api:Invoke("energy")<75,"flicker was free")
 table.insert(notes,"flicker x3, restored")

 -- Power cut halfway through: it stays off and comes back at full strength.
 rest(a) api:Invoke("energy",100)
 task.wait(3)
 assert(request(a,"Flicker",b),"second flicker")
 task.wait(.5)
 lamp:SetAttribute("Snapped",true) light.Enabled=false
 task.wait(1.6)
 lamp:SetAttribute("Snapped",nil) light.Enabled=true
 task.wait(1.6)
 local after=ask:InvokeClient(b,"level",lamp)
 assert(after.on and math.abs(after.brightness-seen.from)<.002,"lamp lost brightness after a cut: "..after.brightness)
 table.insert(notes,"cut mid-flicker")

 -- Cooldown, energy and rate.
 api:Invoke("energy",100)
 task.wait(.4)
 assert(not request(a,"Flicker",b),"no cooldown")
 rest(a) api:Invoke("energy",10)
 good,why=request(a,"Reveal",b)
 assert(not good and why=="Energy","reveal without energy")
 local e0=api:Invoke("energy")
 task.wait(2.5)
 local gain=api:Invoke("energy")-e0
 assert(gain>.5 and gain<1.6,"refill "..gain)
 rest(a) api:Invoke("energy",100)
 assert(request(a,"Cameras") and not request(a,"Flicker",b),"rate or camera lock")
 table.insert(notes,"energy, cooldown, rate")

 -- Cameras: in through the bar, out through the kit's own Exit.
 waitFor("no feed",function() local s=state(a) return s.feed and not s.bar end)
 local first=state(a).eye
 ask:InvokeClient(a,"exit")
 waitFor("feed stayed",function() local s=state(a) return not s.feed and s.bar and not a:GetAttribute("SecurityFeed") end)
 waitFor("camera did not go back to the teammate",function() return (state(a).eye-rb.Position).Magnitude<25 end)
 assert((first-rb.Position).Magnitude>1,"feed eye")
 rest(a)
 ask:InvokeClient(a,"use","Cameras")
 waitFor("bar did not open the feed",function() return state(a).feed end)
 ask:InvokeClient(a,"exit")
 waitFor("second exit",function() return state(a).bar end)
 table.insert(notes,"CCTV in and out ("..api:Invoke("feeds").." feeds)")

 -- Whisper: range, bad input, the shared spacing for scares, then the sign on both screens and its end.
 put(ground+V(0,3,0))
 local function whisper(from,dir) rest(a) return request(a,"Whisper",from,dir) end
 api:Invoke("energy",100)
 night:SetAttribute("Quiet",0) night:SetAttribute("ScareAt",0)
 assert(not whisper("here",V(0,-1,0)) and not whisper(rb.Position,V(0,-9,0)) and not whisper(V(0/0,0,0),V(0,-1,0)),"bad input")
 good,why=whisper(rb.Position+V(100,60,0),V(0,-1,0))
 assert(not good and why=="Far","far whisper: "..tostring(why))
 night:SetAttribute("Quiet",now()+30)
 good,why=whisper(rb.Position+V(6,2,0),V(0,-1,0))
 assert(not good and why=="Quiet","whisper in a hold")
 night:SetAttribute("Quiet",0)
 assert(api:Invoke("energy")>=100,"charged for a refusal")
 local state0=ai.state
 local lure=night:GetAttribute("LureTime")
 assert(whisper(rb.Position+V(6,2,0),V(0,-1,0)),"whisper refused")
 assert(now()-night:GetAttribute("ScareAt")<1 and night:GetAttribute("LureTime")==lure and ai.state==state0,"whisper moved him")
 local far=(state(b).eye-rb.Position).Magnitude
 ask:InvokeClient(b,"look",rb.Position)
 if far>110 then
  -- No rendered frames: the default camera never followed the character, so that sign was out of view. Leave another.
  table.insert(notes,string.format("hidden camera was %d studs off",far))
  night:SetAttribute("ScareAt",0) api:Invoke("energy",100)
  waitFor("first sign ended",function() return state(a).signs==0 end,11)
  assert(whisper(rb.Position+V(6,2,0),V(0,-1,0)),"second whisper")
 end
 waitFor("no sign",function() return state(b).signs==1 and state(a).signs==1 end)
 waitFor("sign stayed",function() return state(b).signs==0 end,11)
 table.insert(notes,"whisper")

 -- Reveal: only near the find, for a few seconds, once per find.
 local cell
 for _,o in town.Batteries:GetChildren() do if not o:GetAttribute("Taken") then cell=o break end end
 put(cell.Position+V(4,2,0))
 rest(a) api:Invoke("energy",100)
 local item=api:Invoke("find",rb.Position)
 assert(item,"nothing to find")
 local carried=b:GetAttribute("Battery")
 assert(request(a,"Reveal",b),"reveal refused")
 waitFor("find not outlined",function() local s=state(b) return s.find==item and state(a).find==item end,3)
 waitFor("outline stayed",function() return not state(b).find and not state(a).find end,8)
 assert(api:Invoke("find",rb.Position)~=item and b:GetAttribute("Battery")<=carried,"find repeated or given")
 local boxes=0
 for _,m in town.Searchables:GetChildren() do
  local item2=api:Invoke("find",m.Front:FindFirstChild("Handle",true).Position)
  if item2 and item2:IsA("Model") then boxes+=1 end
 end
 assert(boxes>0,"containers never found")
 table.insert(notes,"reveal")

 -- Every screen size, keyboard and touch.
 local layout=ask:InvokeClient(a,"layout")
 assert(layout.fails=="","layout "..layout.fails)
 table.insert(notes,"layout "..layout.where)

 -- Back among the living, then the end of the night.
 rest(a)
 assert(request(a,"Cameras"),"feed before return")
 a:SetAttribute("Status","Playing")
 waitFor("powers stayed with a living player",function() return not a:GetAttribute("SecurityFeed") and not state(a).bar and a:GetAttribute("AfterCameras")==nil end)
 assert(not request(a,"Flicker",b),"power after return")
 a:SetAttribute("Status","Out")
 night:SetAttribute("ScareAt",0) api:Invoke("energy",100)
 put(ground+V(0,3,0))
 task.wait(.3)
 ask:InvokeClient(b,"look",rb.Position)
 assert(request(a,"Whisper",rb.Position+V(6,2,0),V(0,-1,0)),"last whisper")
 waitFor("last sign",function() return state(b).signs==1 end)
 task.wait(.4)
 assert(request(a,"Cameras"),"last feed")
 H.status(b,"Out")
 waitFor("results",function() return night:GetAttribute("Phase")=="Results" end,15)
 waitFor("left over after the night",function()
  local s,t=state(a),state(b)
  return not s.bar and not s.feed and s.signs==0 and t.signs==0 and not t.bar and not a:GetAttribute("SecurityFeed") and a:GetAttribute("AfterWhisper")==nil
 end)
 assert(not request(a,"Whisper",V(0,5,0),V(0,-1,0)) and api:Invoke("energy")==35,"pool did not reset")
 table.insert(notes,"cleanup")
end)
finish(ok and "OK" or "FAIL "..tostring(err))
]=]
local reporter=[=[
local me=game.Players.LocalPlayer
local ask=game.ReplicatedStorage:WaitForChild("AfterAsk")
local errors=game.ReplicatedStorage:WaitForChild("AfterError")
local pg=me:WaitForChild("PlayerGui")
local night=game.ReplicatedStorage:WaitForChild("Night")
local Run=game:GetService("RunService")
game:GetService("LogService").MessageOut:Connect(function(message,kind)
 if kind==Enum.MessageType.MessageError and (message:find("Afterlife") or message:find("Nightfall") or message:find("Survival")) then errors:FireServer(message:sub(1,250)) end
end)
local hud=pg:WaitForChild("LastBus")
local gui=pg:WaitForChild("LastBusAfterlife")
local kit=pg:WaitForChild("LastBusSurvival")
local does={}
function does.state()
 local signs=0
 for _,o in workspace:GetChildren() do if o.Name=="Frost sign" then signs+=1 end end
 local mark=pg:FindFirstChild("AfterlifeFind")
 return {bar=gui.Enabled,feed=kit.CCTV.Visible,signs=signs,find=mark and mark.Adornee,eye=workspace.CurrentCamera.CFrame.Position}
end
function does.use(kind) gui.Use:Fire(kind) end
function does.look(pos) workspace.CurrentCamera.CFrame=CFrame.new(pos) end
function does.exit() night.Survival:FireServer("Exit") end
function does.level(lamp)
 local light=lamp:FindFirstChildWhichIsA("Light")
 return {on=light.Enabled,brightness=light.Brightness}
end
function does.dip(lamp)
 local light=lamp:FindFirstChildWhichIsA("Light")
 local from,color=light.Brightness,lamp.Color
 local low,dips,under=from,0,false
 local t=os.clock()
 while os.clock()-t<7 do
  Run.Heartbeat:Wait()
  low=math.min(low,light.Brightness)
  if not under and light.Brightness<from*.4 then under=true dips+=1 elseif under and light.Brightness>from*.7 then under=false end
 end
 return {from=from,low=low,dips=dips,last=light.Brightness,color=lamp.Color==color}
end
function does.layout()
 local fails,where={},{}
 for _,z in {{667,375,true},{844,390,true},{1024,768,true},{1280,720,true},{667,375,false},{1024,768,false},{1280,720,false},{1920,1080,false}} do
  for _,free in {false,true} do
   local W,Ht,touch=z[1],z[2]-58,z[3]
   hud:SetAttribute("ForceTouch",touch)
   hud:SetAttribute("TestViewport",Vector2.new(W,Ht))
   if hud:GetAttribute("FreeCam")~=free then hud.Action:Fire("fly") end
   hud.Toast:Fire("You can still help. Flicker a lamp, leave a sign or point out supplies.",20)
   task.wait(.6)
   local tag=W.."x"..z[2]..(touch and "T" or "K")..(free and " fly" or "")
   local base=hud.Root.AbsolutePosition
   local function rect(o) local p=o.AbsolutePosition-base return {p.X,p.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y} end
   local r=rect(gui.Tray)
   if not gui.Enabled then table.insert(fails,tag.." hidden") end
   if r[1]<0 or r[2]<0 or r[1]+r[3]>W or r[2]+r[4]>Ht then table.insert(fails,tag.." off screen") end
   local function hit(b,name)
    if r[1]<b[1]+b[3]-1 and b[1]<r[1]+r[3]-1 and r[2]<b[2]+b[4]-1 and b[2]<r[2]+r[4]-1 then table.insert(fails,tag.." over "..name) end
   end
   for _,o in hud.Root:GetChildren() do if o:IsA("GuiObject") and o:GetAttribute("Panel") and o.Visible then hit(rect(o),o.Name) end end
   local chat=hud:GetAttribute("ChatZone")
   if chat.X>0 then hit({0,0,chat.X,chat.Y},"chat") end
   if touch then
    local small=Ht<=500
    hit({0,Ht-(small and 130 or 240),small and 140 or 240,small and 130 or 240},"thumbstick")
    hit({W-(small and 95 or 170),Ht-(small and 90 or 210),small and 70 or 120,small and 70 or 120},"jump button")
   end
   for _,o in gui.Tray:GetDescendants() do if o:IsA("TextLabel") and not o.TextFits then table.insert(fails,tag.." cut text "..o.Text) end end
   if not free then table.insert(where,string.format("%s@%d,%d,%dx%d",tag,r[1],r[2],r[3],r[4])) end
  end
 end
 if hud:GetAttribute("FreeCam") then hud.Action:Fire("fly") end
 hud:SetAttribute("ForceTouch",nil)
 hud:SetAttribute("TestViewport",nil)
 return {fails=table.concat(fails,"; "),where=table.concat(where," ")}
end
ask.OnClientInvoke=function(what,a) return does[what](a) end
]=]
if not game then
 local luau=require("@lune/luau")
 assert(luau.compile(runner) and luau.compile(reporter))
 print("X_AFTERLIFE server and client scripts compile")
 return
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("SurvivalTest",true)
workspace:SetAttribute("AfterlifeInTests",true)
local cfg=game.ReplicatedStorage.Config
for key,value in {Intro=0,Modifier="None",Difficulty="Normal",TownEvents=false,Glimpses=0,Results=12,Supplies_InTests=true} do cfg:SetAttribute(key,value) end
local ask=Instance.new("RemoteFunction",game.ReplicatedStorage)
ask.Name="AfterAsk"
local errors=Instance.new("RemoteEvent",game.ReplicatedStorage)
errors.Name="AfterError"
local s=Instance.new("Script")
s.Name="AfterRunner"
s.Source=runner
s.Parent=game.ServerScriptService
local c=Instance.new("LocalScript")
c.Name="AfterObserver"
c.Source=reporter
c.Parent=game.StarterPlayer.StarterPlayerScripts
print("X_AFTERLIFE",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2,"x_afterlife"))
