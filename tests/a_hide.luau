-- Hiding, noise targeting, Captured event and ground following (upstairs chase). Two players, Studio test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",6) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(170,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
-- Hold the lobby open until both clients have joined.
task.spawn(function()
 while not H.active() do
  if H.night:GetAttribute("Phase")=="Lobby" and #game:GetService("Players"):GetPlayers()<2 then H.night:SetAttribute("Ends",H.now()+3) end
  task.wait(.2)
 end
end)
local ok,err=pcall(function()
 local crew,town,night,ai,now,playRoot=H.crew,H.town,H.night,H.ai,H.now,H.playRoot
 -- Street points from town.Nav (shared map marks) instead of fixed coordinates.
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={H.town,workspace.Terrain}
 rays.IgnoreWater=true
 rays.RespectCanCollide=true
 local function sees(a,b) return workspace:Raycast(a+Vector3.new(0,1.4,0),(b+Vector3.new(0,1.2,0))-(a+Vector3.new(0,1.4,0)),rays)==nil end
 local nav={}
 for _,p in H.town.Nav:GetChildren() do table.insert(nav,p.Position) end
 assert(#nav>10,"no Nav street points")
 -- Central streets first (the edges run into woods and dead ends).
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 local function flat(a,b) return ((b-a)*Vector3.new(1,0,1)).Magnitude end
 -- Two street points lo..hi studs apart with a clear sightline (optionally at least `away` studs from `from`).
 local function pair(lo,hi,from,away)
  for _,a in nav do
   if from and flat(a,from)<(away or 0) then continue end
   for _,b in nav do
    local d=flat(a,b)
    if d>=lo and d<=hi and math.abs(a.Y-b.Y)<2 and sees(a,b) then return a,b end
   end
  end
  error("no clear street pair "..lo.."-"..hi)
 end
 local function farFrom(p,lo)
  for _,a in nav do if flat(a,p)>=lo then return a end end
  error("no street point "..lo.." from "..tostring(p))
 end
 repeat task.wait(.2) until H.active() and #Players:GetPlayers()>=2
 local a,b=unpack(Players:GetPlayers())
 assert(playRoot(a) and playRoot(b),"two players did not spawn")
 local function move(p,pos,look)
  local root=playRoot(p)
  root.Anchored=true
  root.CFrame=look and CFrame.lookAt(pos,look) or CFrame.new(pos)
 end
 local function logged(kind,who)
  for _,e in H.log do if e[1]==kind and (not who or e[2]==who) then return e end end
 end
 local V=Vector3.new
 -- Noise: a loud player is the one he picks; a louder, closer player pulls him off a quiet target.
 local A=nav[math.ceil(#nav/2)]
 move(a,A) move(b,farFrom(A,55))
 ai.sightings=3 ai.startTime=now()-100 ai.counts={} ai.lastWindow=now()
 H.noise(a,.95)
 crew[b].noise=0 b:SetAttribute("Noise",0)
 ai:rest(now(),-1)
 ai:step(now(),.05)
 assert(ai.state=="Hunt" and ai.target==a,"loud target: "..tostring(ai.state).." "..tostring(ai.target))
 assert(a:GetAttribute("Noise")>=.9,"noise attr")
 crew[a].noise=0 a:SetAttribute("Noise",0)
 local T,Bn=pair(12,18)
 move(a,farFrom(T,120))
 move(b,Bn)
 ai.token.CFrame=CFrame.new(T+V(0,.1,0))
 H.noise(b,.9)
 ai.listenTime=0
 ai:step(now(),.05)
 assert(ai.target==b,"redirect to louder, closer player")
 table.insert(checks,"noise targeting + redirect")
 -- Hiding unseen: he can't perceive or catch a hidden player, even standing next to the spot.
 ai:rest(now(),30)
 local spot
 for _,s in town.Hides:GetChildren() do
  if s.Name=="Wardrobe" and s.Position.Y<8 and not s:GetAttribute("Occupant") then
   local stand=s.Position+s.CFrame.LookVector*(s.Size.Z/2+2)
   if math.abs(stand.Z)<200 and s.Parent then spot=s break end
  end
 end
 assert(spot,"no wardrobe")
 local stand=Vector3.new(0,spot.Position.Y-.95,0)+(spot.Position+spot.CFrame.LookVector*(spot.Size.Z/2+2))*Vector3.new(1,0,1)
 crew[b].safe=now()+60
 move(a,stand,spot.Position)
 H.trigger(spot.Use,a)
 assert(a:GetAttribute("Hiding")==true and crew[a].hiding==spot and H.sense(a)==nil,"hide")
 assert(spot:GetAttribute("Occupant")==a.UserId and not spot.Use.Enabled,"occupied")
 ai.target=a
 ai:mode("Hunt")
 ai.chaseStart=now()-5
 ai.nextTime=now()+6
 ai.token.CFrame=CFrame.new(stand+V(0,.3,0)+spot.CFrame.LookVector*3)
 task.wait(3)
 assert(crew[a].status=="Playing" and crew[a].hiding==spot,"hidden player was caught: "..crew[a].status)
 table.insert(checks,"hidden player safe")
 H.remote(a,"Unhide")
 assert(a:GetAttribute("Hiding")==false and not crew[a].hiding and not crew[a].root.Anchored and spot.Use.Enabled,"unhide")
 assert((crew[a].root.Position-stand).Magnitude<3,"unhide position")
 table.insert(checks,"unhide restores")
 -- Seen hiding: he walks over and drags them out (a capture, with the Captured broadcast).
 ai:rest(now(),30)
 task.wait(.3)
 move(a,stand,spot.Position)
 ai.target=a
 ai:mode("Hunt")
 ai.chaseStart=now()-5
 ai.nextTime=now()+8
 ai.token.CFrame=CFrame.new(stand+V(0,.3,0)+spot.CFrame.LookVector*7)
 H.trigger(spot.Use,a)
 assert(crew[a].drag,"he should have seen that")
 local t=now()+5
 repeat task.wait(.1) until crew[a].status=="Down" or now()>t
 assert(crew[a].status=="Down","not dragged out: "..crew[a].status)
 assert(a:GetAttribute("Hiding")==false and not spot:GetAttribute("Occupant"),"spot released")
 local cap=logged("Captured",a)
 assert(cap and typeof(cap[3])=="Vector3","Captured event")
 table.insert(checks,"seen hiding -> dragged out + Captured")
 H.stand(a)
 crew[a].safe=now()+60
 move(a,farFrom(stand,120))
 -- Ground following: he climbs the stairs of a two-storey house and catches a player upstairs.
 local upper
 for _,c in town.Cabinets:GetChildren() do if c.Position.Y>10 then upper=c break end end
 assert(upper,"no upstairs cabinet")
 crew[b].safe=0
 local up=upper.Position-upper.CFrame.LookVector*4
 move(b,up)
 local lot=upper:GetAttribute("Lot")
 H.unlock("17 Juniper")
 local outside=ai:ground(lot+(upper.CFrame.LookVector*-1)*0+Vector3.new(0,6,0),0)
 -- start just outside the front door of that house
 local frontDoor
 for _,d in H.doors do
  if d.site==upper.Name and (not frontDoor or (d.closed.Position-lot):Dot(upper.CFrame.LookVector)<(frontDoor.closed.Position-lot):Dot(upper.CFrame.LookVector)) then frontDoor=d end
 end
 local outward=(frontDoor.closed.Position-lot)*Vector3.new(1,0,1)
 local startPos=frontDoor.closed.Position+outward.Unit*7
 ai:rest(now(),30)
 ai.target=b
 ai:mode("Hunt")
 ai.token.CFrame=CFrame.new(ai:ground(startPos+V(0,4,0),0))
 ai.chaseStart=now()-5
 ai.nextTime=now()+30
 ai.routeTime=0
 local maxY=0
 t=now()+25
 repeat task.wait(.1) maxY=math.max(maxY,ai.token.Position.Y) until crew[b].status=="Down" or now()>t
 assert(crew[b].status=="Down","upstairs chase failed: token at "..tostring(ai.token.Position).." maxY "..maxY.." target "..tostring(up))
 assert(maxY>12,"token never went upstairs: "..maxY)
 table.insert(checks,string.format("upstairs chase caught at y=%.1f",ai.token.Position.Y))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("A_HIDE",test:ExecuteMultiplayerTestAsync(2,"a_hide"))
