-- P1: the Night Caller never pops in or out. The client samples the rendered model's opacity after the server shows
-- him (Watch) and after he leaves (Quiet), plus a lure investigation where he must appear out of every player's view.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local reports={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,v) table.insert(reports,v) end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(130,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night=H.crew,H.ai,H.now,H.playRoot,H.night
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
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 crew[p].safe=now()+999
 local r=playRoot(p)
 r.Anchored=true
 local A,B=pair(30,36)
 local L
 -- A lure on dry ground well away from the river crossings (the game never calls from a ford).
 local fords={}
 for _,n in H.town.Nav:GetChildren() do if n:GetAttribute("Ford") then table.insert(fords,n.Position) end end
 local function nearFord(q) for _,f in fords do if flat(q,f)<28 then return true end end return false end
 for _,q in nav do if flat(q,A)>=38 and flat(q,A)<=55 and not nearFord(q) then L=q break end end
 assert(L,"no lure spot")
 r.CFrame=CFrame.lookAt(A,Vector3.new(B.X,A.Y,B.Z))
 task.wait(1.5)
 ai:rest(now(),999)
 task.wait(3)
 table.clear(reports)
 ai.target=p
 ai.token.CFrame=CFrame.lookAt(B,Vector3.new(A.X,B.Y,A.Z))
 ai:mode("Watch")
 ai.nextTime=now()+3
 local t=now()+8
 repeat task.wait(.2) until #reports>=2 or now()>t
 assert(#reports>=2,"client reports: "..#reports)
 local function nums(s)
  local mode,list=s:match("^(%a+) (.*)$")
  local out={}
  for v in list:gmatch("[^,]+") do table.insert(out,tonumber(v)) end
  return mode,out
 end
 local m1,a=nums(reports[1])
 local m2,b=nums(reports[2])
 table.insert(checks,reports[1].." / "..reports[2])
 assert(m1=="Watch" and a[1]>.8 and a[2]>.2 and a[2]<.8 and a[3]<.05,"fade in: "..reports[1])
 assert(m2=="Quiet" and b[1]>=0 and b[1]<.3 and b[2]>.1 and b[2]<.6 and b[4]==-1,"fade out: "..reports[2])
 table.insert(checks,"fade in + walk-off fade out")
 -- Lure: he emerges somewhere no player can see, then walks toward the lure.
 ai:rest(now(),999)
 ai.startTime=now()-60
 task.wait(2.5)
 night:SetAttribute("LurePos",L)
 night:SetAttribute("LureTime",now())
 -- Sample the emergence spot the moment he appears; after that he is allowed to walk into view.
 local waitUntil=now()+6
 repeat task.wait() until (ai.state=="Watch" and ai.investigating) or now()>waitUntil
 assert(ai.state=="Watch" and ai.investigating,"lure ignored: "..tostring(ai.state).." drift "..tostring(ai.driftLog).." lure "..tostring(L))
 local start=ai.token.Position
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={H.town,workspace.Terrain}
 rays.IgnoreWater=true
 local eye=r.Position+Vector3.new(0,1.4,0)
 local hit=workspace:Raycast(eye,start+Vector3.new(0,1.2,0)-eye,rays)
 assert(hit or (start-eye).Magnitude>=95,"emerged in plain view at "..tostring(start))
 -- He heads for the sound, or the nearest dry bank when the lure is out in the river (ai.goal).
 local G=ai.goal or L
 local d0=(start-G).Magnitude
 task.wait(3)
 local d1=(ai.token.Position-G).Magnitude
 assert(d1<d0-4 or ai.state=="Quiet","not walking to lure "..d0.." -> "..d1.." state "..tostring(ai.state)
  .." walk "..tostring(ai.token:GetAttribute("Walk")).." points "..tostring(ai.points and #ai.points).." wp "..tostring(ai.waypoint)
  .." drift "..tostring(ai.driftLog).." lure "..tostring(L).." goal "..tostring(G))
 table.insert(checks,string.format("lure: emerged unseen %.0f studs from lure, now %.0f",d0,d1))
 -- Noise: a loud player brings him. He appears a few strides away and stares; if he decides to leave he never
 -- comes closer.
 ai:rest(now(),999)
 ai.noiseAt=0
 task.wait(2.5)
 H.noise(p,.95)
 task.wait(1.2)
 local hist={}
 for _,h in ai.driftHistory or {} do table.insert(hist,string.format("%s:%s %.2fs [%s]",h[1],h[2],h[3],h[4])) end
 assert(((ai.state=="Stare") or (ai.state=="Watch" and ai.investigating and ai.stopAt>=16)) and ai.target==p,"noise ignored: "..tostring(ai.state).." at "..tostring(r.Position).." drifts "..table.concat(hist," ; "))
 local appeared=(ai.token.Position-r.Position).Magnitude
 ai.forceAttack=false
 t=now()+12
 local closest=1e9
 repeat task.wait(.1) closest=math.min(closest,(ai.token.Position-r.Position).Magnitude) until ai.state=="Quiet" or now()>t
 ai.forceAttack=nil
 assert(closest>=14 and crew[p].status=="Playing","came too close: "..closest)
 table.insert(checks,string.format("noise stare: appeared %.0f studs away, closest %.0f, then left",appeared,closest))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[[
local town=workspace:WaitForChild("Briar Glen")
local marks=town:WaitForChild("Marks",30)
local token=marks and marks:WaitForChild("Presence",30) or workspace:WaitForChild("Presence")
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local function sample()
 local m=workspace:FindFirstChild("The Night Caller")
 local p=m and m:FindFirstChild("Overcoat")
 return p and p.Transparency or -1
end
local busy=false
token:GetAttributeChangedSignal("Mode"):Connect(function()
 local mode=token:GetAttribute("Mode")
 if busy then return end
 busy=true
 local t0=os.clock()
 local s={}
 for _,at in {.05,.5,1.6,2.6} do
  repeat task.wait() until os.clock()-t0>=at
  table.insert(s,string.format("%.2f",sample()))
 end
 remote:FireServer(tostring(mode).." "..table.concat(s,","))
 busy=false
end)
]]
print("A_EFFIGY",test:ExecuteMultiplayerTestAsync(1,"a_effigy"))
