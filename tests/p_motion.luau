-- Movement, two clients: vaulting a street fence, a garden fence and a smashed window (server rules: reach, whole glass,
-- solid cover, locked buildings, stamina, cooldown), the same vault asked for by a client and seen by the other one,
-- the torch in hand, looking back at a sprint, exhaustion, reduced motion and the daze.
-- Needs a place built with PolishArt, Vaulting, Vault and Motion. Not covered: the real Space / A / touch / C / R3
-- presses (the client's Action event stands in for them), and how it looks and feels.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="MotionReport"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local Vaulting=require(game.ReplicatedStorage:WaitForChild("Vaulting"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local remote=game.ReplicatedStorage.MotionReport
local V,C,FLAT=Vector3.new,CFrame.new,Vector3.new(1,0,1)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(200,function() finish("timeout") end)
local seen={}
remote.OnServerEvent:Connect(function(p,s) seen[p]=s end)
local function until_(what,f,limit)
 local t=os.clock()+(limit or 5)
 repeat if f() then return end task.wait(.05) until os.clock()>t
 error(what,0)
end
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,town,night,now,playRoot=H.crew,H.town,H.night,H.now,H.playRoot
 assert(game.ReplicatedStorage:FindFirstChild("PolishArt"),"no PolishArt in this place")
 H.startRound(2)
 until_("round did not start",function() return H.active() and #Players:GetPlayers()>=2 end,40)
 H.ai:rest(now(),1e6)
 local a,b=unpack(Players:GetPlayers())
 for _,p in {a,b} do crew[p].safe=now()+1e6 end
 local api=game.ServerScriptService:WaitForChild("Vault"):WaitForChild("Test",10)
 assert(api,"Vault.Test is missing")
 local r=playRoot(a)
 local stand=Vaulting.stand(r,crew[a].hum)
 until_("no reports",function() return seen[a] and seen[b] end,20)
 -- A plan starting `out` studs from one face of a part (side 1 = its +Z).
 local function from(part,side,out,x)
  local spot=(part.CFrame*C(x or 0,0,side*(part.Size.Z/2+(out or 2.4)))).Position
  local floor=H.ground(V(spot.X,part.Position.Y,spot.Z),1,9)
  if not floor then return nil,"floor" end
  return Vaulting.plan(town,part,floor+V(0,stand,0),stand)
 end
 local function put(p,pos,dir)
  local root=playRoot(p)
  root.Anchored=true
  root.CFrame=CFrame.lookAt(pos,pos+dir)
  root.AssemblyLinearVelocity=Vector3.zero
  task.wait(1) -- let the area stream in
  root.Anchored=false
  task.wait(.4)
 end
 local function fresh() crew[a].energy=100 crew[a].tired=false api:Invoke("rest",a) end
 local function vault(part) return api:Invoke("vault",a,part) end
 local function refuse(part,why)
  fresh()
  local done,got=vault(part)
  assert(done==false and got==why,"expected "..why..", got "..tostring(got or done))
 end
 -- Follows a vault that has begun and checks where it ended.
 local function follow(plan,what)
  local top=-1e9
  local t=os.clock()
  repeat top=math.max(top,r.Position.Y) task.wait() until not r.Anchored or os.clock()-t>3
  assert(not r.Anchored,what..": left hanging")
  assert(top>plan.peak-.6,what..": went through, not over")
  task.wait(.5)
  local off=r.Position-plan.land
  assert((off*FLAT).Magnitude<2 and math.abs(off.Y)<1.5,what..": landed "..tostring(off).." off")
  assert(crew[a].status=="Playing" and crew[a].hum.Health>0,what..": hurt")
 end
 local function pick(list)
  for _,f in list do
   local go=from(f,1)
   local back=from(f,-1)
   if go and back then return f,go,back end
  end
 end
 -- 1. A street fence there and back, and what it costs
 local fences={}
 for _,o in town.Streets:GetDescendants() do if o.Name=="Fence" and Vaulting.kind(town,o)=="Fence" then table.insert(fences,o) end end
 local fence,go=pick(fences)
 assert(fence,"no street fence to vault out of "..#fences)
 put(b,go.start-go.dir*7,go.dir)
 put(a,go.start,go.dir)
 fresh()
 local done,why=vault(fence)
 assert(done==true,"street fence: "..tostring(why))
 assert(crew[a].energy<100-Vaulting.Cost+2,"stamina not charged: "..crew[a].energy)
 assert(vault(fence)==false,"two vaults at once")
 follow(go,"street fence")
 done,why=vault(fence)
 assert(done==false and why=="cooldown","no cooldown: "..tostring(why))
 api:Invoke("rest",a)
 crew[a].energy=Vaulting.Cost-6 crew[a].tired=false
 done,why=vault(fence)
 assert(done==false and why=="winded","vaulted while spent: "..tostring(why))
 table.insert(checks,"street fence, cost, cooldown")
 -- 2. Solid cover and distance
 put(a,go.start,go.dir)
 local block=Instance.new("Part")
 block.Anchored=true
 block.Size=V(26,14,9)
 block.CFrame=fence.CFrame.Rotation+(fence.Position+go.dir*(fence.Size.Z/2+.6+4.5))
 block.Parent=town
 refuse(fence,"blocked")
 block:Destroy()
 put(a,go.start-go.dir*6,go.dir)
 refuse(fence,"reach")
 refuse(town.Streets,"target")
 table.insert(checks,"cover and reach refused")
 -- 3. A garden fence
 local garden={}
 for _,o in town.Lots:GetDescendants() do if o:IsA("BasePart") and Vaulting.kind(town,o)=="Fence" then table.insert(garden,o) end end
 local low,over=pick(garden)
 assert(low,"no garden fence to vault out of "..#garden)
 put(a,over.start,over.dir)
 fresh()
 done,why=vault(low)
 assert(done==true,"garden fence: "..tostring(why))
 follow(over,"garden fence")
 table.insert(checks,low.Name.." in a garden")
 -- 4. Windows: whole glass holds, smashed glass lets you through, never into a locked building but always out of one
 local locks={}
 for _,m in town.Doors:GetChildren() do
  local panel=m:FindFirstChild("Panel")
  if panel and panel:GetAttribute("Locked")==true then locks[m.Name]=true end
 end
 assert(next(locks),"no locked building tonight")
 local free,shut
 for _,w in town.Windows:GetChildren() do
  if not w:IsA("BasePart") or w:GetAttribute("Upper") or (locks[w.Name] and shut) or (not locks[w.Name] and free) then continue end
  assert(Vaulting.kind(town,w)==nil,"whole glass is a way through")
  assert(H.Breach.pane(w,w.Position),"pane would not break")
  local inside=from(w,-1)
  local outside,reason=from(w,1)
  if locks[w.Name] then
   if inside then assert(not outside and reason=="locked","a way into a locked building: "..tostring(reason)) shut={w,inside} end
  elseif inside and outside then free={w,outside} end
 end
 assert(free and shut,"no window to test "..tostring(free).." "..tostring(shut))
 put(a,free[2].start,free[2].dir)
 fresh()
 done,why=vault(free[1])
 assert(done==true,"window: "..tostring(why))
 follow(free[2],"window")
 local w,out=shut[1],shut[2]
 put(a,out.land,-out.dir)
 refuse(w,"locked")
 put(a,out.start,out.dir)
 fresh()
 done,why=vault(w)
 assert(done==true,"out of a locked building: "..tostring(why))
 follow(out,"out of a locked building")
 table.insert(checks,"windows, "..w.Name.." locked from outside")
 -- 5. Asked for by the client itself, watched by the other
 put(b,go.start-go.dir*7,go.dir)
 put(a,go.start,go.dir)
 fresh()
 remote:FireClient(a,"face",go.dir)
 until_("the hint did not name the fence",function() return seen[a].target=="Fence" end,8)
 remote:FireClient(b,"reset")
 task.wait(.3)
 remote:FireClient(a,"act","vault")
 until_("the client's vault did not begin: "..tostring(seen[a].refused),function() return r.Anchored end,3)
 follow(go,"client vault")
 until_("the other client did not see it",function() return seen[b].high>go.peak-.7 end,3)
 table.insert(checks,"client vault seen by the other")
 -- 6. The torch in hand
 until_("no torch in hand",function() return seen[a].view==0 end)
 until_("the light left the hand",function() return seen[a].gap>.3 and seen[a].gap<4.2 and seen[a].beam>.93 end)
 a:SetAttribute("TorchStyle",2)
 until_("torch style ignored",function() return seen[a].view==2 end)
 a:SetAttribute("Hiding",true)
 until_("hand shown while hiding",function() return seen[a].view==-1 end)
 a:SetAttribute("Hiding",false)
 a:SetAttribute("TorchStyle",0)
 until_("the hand did not come back",function() return seen[a].view==0 end)
 table.insert(checks,"torch in hand")
 -- 7. Looking back along the fence at a sprint: you keep running the same way
 local along=(fence.CFrame.RightVector*FLAT).Unit
 local lane=go.start-go.dir*2
 local function sprint(gentle)
  a:SetAttribute("ReduceFlicker",gentle)
  crew[a].energy=100 crew[a].tired=false
  put(a,lane-along*8,along)
  remote:FireClient(a,"face",along)
  remote:FireClient(a,"run",along)
  H.remote(a,"Sprint",true)
  task.wait(.5)
  remote:FireClient(a,"reset")
 end
 sprint(false)
 remote:FireClient(a,"act","look",true)
 until_("did not look back",function() return seen[a].turned>=1 and seen[a].look:Dot(along)<-.8 end,3)
 assert((r.AssemblyLinearVelocity*FLAT):Dot(along)>8,"looking back turned the runner round")
 assert(seen[a].auto==false,"the body would turn with the view")
 remote:FireClient(a,"act","look",false)
 until_("stuck looking back",function() return seen[a].turned<=0 and seen[a].look:Dot(along)>.8 and seen[a].auto end,3)
 local bob=seen[a].roll
 assert(bob>.001,"no camera motion at a sprint "..bob)
 sprint(true)
 task.wait(.7)
 assert(seen[a].roll<.0005,"camera rolls with motion reduced "..seen[a].roll)
 H.remote(a,"Sprint",false)
 remote:FireClient(a,"run",nil)
 a:SetAttribute("ReduceFlicker",false)
 table.insert(checks,string.format("look back, bob %.4f, still when reduced",bob))
 -- 8. Spent, then recovered
 crew[a].energy=0 crew[a].tired=true
 until_("not out of breath",function() return seen[a].tired end)
 until_("never got its breath back",function() return not seen[a].tired and crew[a].energy>=Config.Move.Recover end,8)
 table.insert(checks,"breath")
 -- 9. Daze: comes up, clears by itself
 a:SetAttribute("BlindedUntil",now()+2.5)
 until_("no daze",function() return seen[a].daze>.8 and seen[a].wash end,2)
 until_("daze stayed",function() return seen[a].daze==0 and not seen[a].wash end,4)
 assert(not seen[b].wash,"dazed the wrong player")
 a:SetAttribute("BlindedUntil",nil)
 table.insert(checks,"daze")
 -- 10. Nothing left over in the lobby
 night:SetAttribute("Ends",now())
 until_("round did not end",function() return night:GetAttribute("Phase")=="Lobby" end,25)
 until_("hand shown in the lobby",function() return seen[a].view==-1 and seen[b].view==-1 and seen[a].target=="" and seen[a].auto end)
 table.insert(checks,"lobby clean")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Name="MotionReporter"
client.Source=[=[
local Run=game:GetService("RunService")
local me=game.Players.LocalPlayer
local remote=game.ReplicatedStorage:WaitForChild("MotionReport")
local gui=me:WaitForChild("PlayerGui"):WaitForChild("LastBusMotion",60)
local daze=me.PlayerGui:WaitForChild("LastBusDaze",60)
local heading,high,roll=nil,-1e9,0
remote.OnClientEvent:Connect(function(what,x,y)
 if what=="face" then
  local cam=workspace.CurrentCamera
  cam.CFrame=CFrame.lookAt(cam.CFrame.Position,cam.CFrame.Position+x)
 elseif what=="run" then heading=x
 elseif what=="reset" then high,roll=-1e9,0
 elseif what=="act" then gui.Action:Fire(x,y) end
end)
Run.PreAnimation:Connect(function()
 local hum=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 if heading and hum then hum:Move(heading) end
end)
local sent=0
Run.Heartbeat:Connect(function()
 local cam=workspace.CurrentCamera
 local other
 for _,p in game.Players:GetPlayers() do if p~=me then other=p end end
 local o=other and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
 if o then high=math.max(high,o.Position.Y) end
 roll=math.max(roll,math.abs(cam.CFrame.RightVector.Y))
 if os.clock()-sent<.1 then return end
 sent=os.clock()
 local torch=workspace:FindFirstChild("Torch")
 local hum=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 remote:FireServer({high=high,roll=roll,look=cam.CFrame.LookVector,view=gui:GetAttribute("Viewmodel") or -1,
  turned=gui:GetAttribute("Turned") or 0,target=gui:GetAttribute("Target") or "",tired=gui:GetAttribute("Exhausted")==true,
  daze=gui:GetAttribute("Daze") or 0,wash=daze.Enabled,refused=gui:GetAttribute("Refused"),auto=hum~=nil and hum.AutoRotate,
  gap=torch and (torch.Position-cam.CFrame.Position).Magnitude or 0,beam=torch and torch.CFrame.LookVector:Dot(cam.CFrame.LookVector) or 0})
end)
]=]
print("P_MOTION",test:ExecuteMultiplayerTestAsync(2,"p_motion"))
