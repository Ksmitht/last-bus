-- The horror pass, one player: districts start dark and light up with their relay, a far-off Glimpse in the fog
-- (in view, 60-110 studs, gone within 2 s, harmless), a Mimic voice that lures him, Crows (no lure), the dread
-- vignette when he is close, and the capture sequence (black over 0.6 s, held, then back up). Studio test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local reports={}
local latest={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,kind,v)
 if kind=="state" then latest=v else table.insert(reports,{kind,v}) end
end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(170,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night,town=H.crew,H.ai,H.now,H.playRoot,H.night,H.town
 local V=Vector3.new
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={town,workspace.Terrain}
 rays.IgnoreWater=true
 rays.RespectCanCollide=true
 local function sees(a,b) return workspace:Raycast(a+V(0,1.4,0),(b+V(0,1.2,0))-(a+V(0,1.4,0)),rays)==nil end
 local function flat(a,b) return ((b-a)*V(1,0,1)).Magnitude end
 local nav={}
 for _,p in town.Nav:GetChildren() do table.insert(nav,p.Position) end
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 repeat task.wait(.15) until H.active()
 local p=game.Players:GetPlayers()[1]
 local r=playRoot(p)
 assert(r,"no player")
 crew[p].safe=now()+999
 ai:rest(now(),999)
 ai.nextGlimpse=math.huge
 local function lights(lamp)
  local on,n=0,0
  for _,o in lamp:GetDescendants() do if o:IsA("Light") then n+=1 if o.Enabled then on+=1 end end end
  return on,n
 end
 -- 1. Darkness: every district lamp is off at the start of the night; relay mast beacons glow red.
 local byCircuit,beacons={0,0,0},0
 for _,lamp in H.lamps do
  local i=lamp:GetAttribute("Circuit")
  local on,n=lights(lamp)
  if lamp.Name=="Mast beacon" then
   assert(on==n and n>0,"mast beacon dark")
   beacons+=1
  elseif i then
   assert(on==0,"district lamp lit at start: "..lamp:GetFullName())
   byCircuit[i]+=1
  end
 end
 assert(byCircuit[1]>0 and byCircuit[2]>0 and byCircuit[3]>0,"tagged district lamps "..table.concat(byCircuit,","))
 table.insert(checks,string.format("dark start: %d/%d/%d district lamps off, %d beacons",byCircuit[1],byCircuit[2],byCircuit[3],beacons))
 -- 2. Power: repair Market's boxes and switch its relay; only Market lights up.
 local function move(pos,look)
  r.Anchored=true
  r.CFrame=look and CFrame.lookAt(pos,look) or CFrame.new(pos)
 end
 for _,c in town.Cabinets:GetChildren() do
  if c:GetAttribute("Circuit")==1 and c:GetAttribute("Mode")=="Ready" then
   move(c.Position-c.CFrame.LookVector*4)
   H.trigger(c.Use,p)
  end
 end
 local relay=town.Relays.Market
 assert(relay:GetAttribute("Mode")=="Ready","market relay not ready")
 move(relay.Position-relay.CFrame.LookVector*4)
 H.trigger(relay.Use,p)
 assert(night:GetAttribute("Power")==1 and night:GetAttribute("Lit1")==true,"power")
 local litMarket,stillDark=0,0
 for _,lamp in H.lamps do
  local i=lamp:GetAttribute("Circuit")
  local on,n=lights(lamp)
  if lamp.Name~="Mast beacon" and i==1 and not lamp:GetAttribute("Snapped") then
   assert(on==n,"market lamp still dark: "..lamp:GetFullName())
   litMarket+=1
  elseif lamp.Name~="Mast beacon" and (i==2 or i==3) then
   assert(on==0,"other district lit: "..lamp:GetFullName())
   stillDark+=1
  end
 end
 table.insert(checks,string.format("Market relay lit %d lamps, %d others still dark",litMarket,stillDark))
 -- 3. Glimpse: stand on a long, clear street; he shows far ahead in the fog for 1-2 s, then is gone.
 local A,B
 for _,a in nav do
  for _,b in nav do
   local d=flat(a,b)
   if d>=80 and d<=105 and math.abs(a.Y-b.Y)<2 and sees(a,b) then A,B=a,b break end
  end
  if A then break end
 end
 assert(A,"no long clear street")
 move(A,V(B.X,A.Y,B.Z))
 task.wait(.3)
 local shown=false
 for _=1,8 do
  if ai:glimpse(now()) then shown=true break end
 end
 assert(shown and ai.state=="Glimpse" and ai.token:GetAttribute("Mode")=="Glimpse","no glimpse")
 local g=ai.token.Position
 local d=flat(g,r.Position)
 local look=(r.CFrame.LookVector*V(1,0,1)).Unit
 local angle=math.deg(math.acos(math.clamp(look:Dot(((g-r.Position)*V(1,0,1)).Unit),-1,1)))
 assert(d>=58 and d<=112,"glimpse distance "..d)
 assert(angle<=36,"glimpse out of view "..angle)
 assert(sees(r.Position,g),"glimpse hidden behind something")
 local t0=now()
 repeat ai:step(now(),.05) task.wait(.05) until ai.state~="Glimpse" or now()-t0>3
 local held=now()-t0
 ai.nextGlimpse=math.huge
 assert(ai.state=="Quiet" and held>=1 and held<=2.3,"glimpse held "..held.." state "..ai.state)
 assert(crew[p].status=="Playing" and ai.sightings==0,"glimpse must be harmless")
 table.insert(checks,string.format("glimpse %.0f studs, %.0f deg off view, gone after %.1f s",d,angle,held))
 -- 4. Mimic: a voice 30-60 studs out where he can't be seen; he drifts toward it.
 ai.startTime=now()-60
 ai:rest(now(),999)
 local lureBefore=night:GetAttribute("LureTime") or 0
 night:SetAttribute("EventTest","Mimic")
 task.wait(.3)
 assert(night:GetAttribute("LastEvent")=="Mimic","mimic event "..tostring(night:GetAttribute("LastEvent")))
 local lure=night:GetAttribute("LurePos")
 assert(typeof(lure)=="Vector3" and night:GetAttribute("LureTime")>lureBefore,"mimic lure attrs")
 local ld=flat(lure,r.Position)
 assert(ld>=29 and ld<=61,"mimic distance "..ld)
 local hidden=not sees(r.Position,lure)
 local t1=now()+4
 repeat ai:step(now(),.05) task.wait(.05) until (ai.state=="Watch" and ai.investigating) or now()>t1
 assert(ai.state=="Watch" and ai.investigating,"mimic did not lure him: "..tostring(ai.state))
 local d0=flat(ai.token.Position,lure)
 for _=1,40 do ai:step(now(),.075) task.wait(.075) end
 local d1=flat(ai.token.Position,lure)
 assert(d1<d0-3 or ai.state=="Quiet","not walking to the voice "..d0.." -> "..d1)
 table.insert(checks,string.format("mimic %.0f studs (%s), lured him %.0f -> %.0f",ld,hidden and "out of sight" or "in fog",d0,d1))
 -- 5. Crows: heard, but no lure.
 ai:rest(now(),999)
 local lt=night:GetAttribute("LureTime")
 night:SetAttribute("EventTest","Crows")
 task.wait(.3)
 assert(night:GetAttribute("LastEvent")=="Crows" and night:GetAttribute("LureTime")==lt,"crows")
 table.insert(checks,"crows (no lure)")
 -- 6. Dread: the vignette closes in when he watches from close by, and lifts when he goes.
 local C2
 for _,q in nav do if flat(q,A)>=12 and flat(q,A)<=20 and sees(A,q) then C2=q break end end
 assert(C2,"no close street point")
 ai.target=p
 ai.token.CFrame=CFrame.lookAt(C2,V(A.X,C2.Y,A.Z))
 ai:mode("Watch")
 local t2=now()+4
 repeat task.wait(.2) until (latest.dread or 0)>.3 or now()>t2
 assert((latest.dread or 0)>.3,"dread "..tostring(latest.dread))
 local peak=latest.dread
 ai:rest(now(),999)
 t2=now()+5
 repeat task.wait(.2) until (latest.dread or 1)<.1 or now()>t2
 assert((latest.dread or 1)<.1,"dread stuck "..tostring(latest.dread))
 table.insert(checks,string.format("dread vignette %.2f near, lifts after",peak))
 -- 7. Capture: darkness and a whisper, then down.
 table.clear(reports)
 crew[p].safe=0
 H.catch(p)
 assert(crew[p].status=="Down","not down")
 local t3=now()+6
 repeat task.wait(.2) until #reports>0 or now()>t3
 assert(#reports>0,"no capture report")
 local f1,f2,l2,f3=reports[1][2]:match("^([%d%.]+),([%d%.]+),(%a+),([%d%.]+)$")
 f1,f2,f3=tonumber(f1),tonumber(f2),tonumber(f3)
 assert(f1 and f1>.15 and f1<.85,"not fading to black: "..reports[1][2])
 assert(f2<.05 and l2=="false","not black / light still on: "..reports[1][2])
 assert(f3>.5,"never came back: "..reports[1][2])
 table.insert(checks,"capture fade "..reports[1][2])
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local me=game.Players.LocalPlayer
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local signal=game.ReplicatedStorage:WaitForChild("Night"):WaitForChild("Signal")
local gui=me:WaitForChild("PlayerGui"):WaitForChild("LastBus")
local fade=me.PlayerGui:WaitForChild("LastBusFX"):WaitForChild("Fade")
signal.OnClientEvent:Connect(function(kind)
 if kind~="Caught" then return end
 local t0=os.clock()
 local function at(s) repeat task.wait() until os.clock()-t0>=s end
 at(.3) local f1=fade.BackgroundTransparency
 at(1.1) local f2=fade.BackgroundTransparency local l2=tostring(gui:GetAttribute("LightEnabled"))
 at(3.4) local f3=fade.BackgroundTransparency
 remote:FireServer("capture",string.format("%.2f,%.2f,%s,%.2f",f1,f2,l2,f3))
end)
while task.wait(.2) do
 remote:FireServer("state",{dread=gui:GetAttribute("Dread")})
end
]]
print("A_NIGHT",test:ExecuteMultiplayerTestAsync(1,"a_night"))
