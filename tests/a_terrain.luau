-- Valley terrain (pass 3): TerrainReady within budget, water present, river wading (a real client walks across a ford:
-- never Swimming, Wading attr set, slowed, loud), bridge crossing stays dry, slope chase (the Night Caller catches a
-- player up a lane), and the Keeper's path over the hills from KeeperStart. Positions come from Nav/Marks/Land only.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local walk=Instance.new("RemoteEvent",game.ReplicatedStorage)
walk.Name="TerrainWalk"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local clock0=os.clock()
-- Gating: TerrainReady must come before the first "Starting" phase (players spawn on the terrain).
local readyAt,startingAt=workspace:GetAttribute("TerrainReady") and 0 or nil,nil
workspace:GetAttributeChangedSignal("TerrainReady"):Connect(function() if workspace:GetAttribute("TerrainReady") and not readyAt then readyAt=os.clock()-clock0 end end)
local nightState=game.ReplicatedStorage:WaitForChild("Night")
nightState:GetAttributeChangedSignal("Phase"):Connect(function() if nightState:GetAttribute("Phase")=="Starting" and not startingAt then startingAt=os.clock()-clock0 end end)
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Paths=game:GetService("PathfindingService")
local walk=game.ReplicatedStorage.TerrainWalk
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(240,function() finish("timeout") end)
local ok,err=pcall(function()
 local ready,waited=H.waitTerrain(60)
 assert(ready,"TerrainReady not set within 60 s (attr "..tostring(workspace:GetAttribute("TerrainReady"))..")")
 local t0=os.clock()
 assert(waited<=60,"terrain took "..waited)
 table.insert(checks,("TerrainReady %.1fs"):format(os.clock()-clock0))
 repeat task.wait() until H.ready
 local town,night,ai,now,crew,playRoot=H.town,H.night,H.ai,H.now,H.crew,H.playRoot
 local Land=require(game.ReplicatedStorage:WaitForChild("Land",5))
 assert(Land and Land.inWater,"Land.inWater missing")
 local T=workspace.Terrain
 -- Occupied extent: farthest terrain hit straight down along the four axes from the valley centre.
 local tr=RaycastParams.new() tr.FilterType=Enum.RaycastFilterType.Include tr.FilterDescendantsInstances={T}
 local reach={}
 for _,dir in {Vector3.xAxis,-Vector3.xAxis,Vector3.zAxis,-Vector3.zAxis} do
  local far=0
  for d=0,3000,32 do
   if workspace:Raycast(dir*d+Vector3.new(0,900,0),Vector3.new(0,-1800,0),tr) then far=d end
  end
  table.insert(reach,far)
 end
 table.insert(checks,("terrain extent %dx%d"):format(reach[1]+reach[2],reach[3]+reach[4]))
 -- Water voxels along the river centre line.
 local wet,dry=0,0
 for i=1,#Land.river.points,6 do
  local q=Land.river.points[i]
  local mats=T:ReadVoxels(Region3.new(q-Vector3.new(2,4,2),q+Vector3.new(2,0,2)):ExpandToGrid(4),4)
  local found=false
  for x=1,mats.Size.X do for y=1,mats.Size.Y do for z=1,mats.Size.Z do if mats[x][y][z]==Enum.Material.Water then found=true end end end end
  if found then wet+=1 else dry+=1 end
 end
 assert(wet>=dry*2,"river voxels: water at "..wet.." samples, none at "..dry)
 table.insert(checks,"river water "..wet.."/"..(wet+dry))

 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 assert(p and playRoot(p),"player did not spawn")
 assert(readyAt and startingAt and readyAt<=startingAt,("gating: TerrainReady %s, Starting %s"):format(tostring(readyAt),tostring(startingAt)))
 table.insert(checks,("gated (ready %.1fs < starting %.1fs)"):format(readyAt,startingAt))
 -- Keep the AI out of the way for the walking checks.
 crew[p].safe=now()+1e6
 ai:rest(now(),1e6)
 local root=playRoot(p)
 local function ground(pos)
  local g=H.ground(Vector3.new(pos.X,pos.Y,pos.Z),30,60)
  return g and g+Vector3.new(0,3,0) or pos
 end
 local function place(pos)
  root.Anchored=true
  root.CFrame=CFrame.new(pos)
  task.wait(.3)
  root.Anchored=false
  pcall(function() root:SetNetworkOwner(p) end)
  task.wait(.5)
 end
 local function flat(a,b) return ((b-a)*Vector3.new(1,0,1)).Magnitude end
 local report
 walk.OnServerEvent:Connect(function(pl,r) if pl==p then report=r end end)
 local function run(route,limit,label)
  report=nil
  local wadingSeen,loud=false,0
  walk:FireClient(p,route,limit)
  local t=os.clock()
  while not report and os.clock()-t<limit+8 do
   if p:GetAttribute("Wading") then wadingSeen=true end
   loud=math.max(loud,p:GetAttribute("Noise") or 0)
   task.wait(.1)
  end
  assert(report,label..": client never reported")
  report.wadingSeen,report.loud=wadingSeen,loud
  return report
 end
 local nav=H.nav()
 assert(#nav>10,"no Nav")
 -- 1. Ford: a Nav point with Ford=true; walk from a dry point on one bank, through the ford, to a dry point on the other.
 local fords=H.nav("Ford")
 assert(#fords>=2,"need >= 2 Ford nav points, found "..#fords)
 local crossed=0
 local detail={}
 -- One Ford point per distinct crossing (Ford points closer than 40 studs belong to the same crossing).
 -- Keep the deepest point of each crossing (its middle), so the walk really goes bank -> water -> other bank.
 local distinct={}
 for _,f in fords do
  local near=false
  for i,g in distinct do
   if flat(f.Position,g.Position)<40 then
    near=true
    if Land.inWater(f.Position)>Land.inWater(g.Position) then distinct[i]=f end
   end
  end
  if not near then table.insert(distinct,f) end
 end
 table.insert(checks,("fords %d points / %d crossings"):format(#fords,#distinct))
 assert(#distinct>=2,"need >= 2 separate wade crossings, found "..#distinct)
 for fi,ford in distinct do
  if fi>2 then break end
  local fp=ford.Position
  -- Dry Nav points 12-45 studs from the ford on opposite sides (river or creek, whatever the crossing direction).
  local dry={}
  for _,n in nav do
   local q=n.Position
   if Land.inWater(q)==0 and flat(q,fp)>12 and flat(q,fp)<45 then table.insert(dry,q) end
  end
  local a,b,score
  for _,x in dry do
   for _,y in dry do
    local u,v=((x-fp)*Vector3.new(1,0,1)).Unit,((y-fp)*Vector3.new(1,0,1)).Unit
    local s=u:Dot(v)*30+flat(x,fp)+flat(y,fp)
    if u:Dot(v)<-.6 and (not score or s<score) then a,b,score=x,y,s end
   end
  end
  assert(a and b,"ford "..ford.Name.." at "..tostring(fp).." has no dry Nav on opposite banks within 45 studs ("..#dry.." dry nearby)")
  place(ground(a))
  local r=run({ground(fp),ground(b)},30,"ford "..ford.Name)
  table.insert(detail,("%s reached %d/%d swim %d depth %.1f wet %.1f dry %.1f wading %s noise %.2f"):format(
   ford.Name,r.reached,r.n,r.swim,r.maxDepth,r.wetSpeed,r.drySpeed,tostring(r.wadingSeen),r.loud))
  assert(r.reached==r.n,"ford "..ford.Name.." not crossed: "..detail[#detail].." end "..tostring(r.endPos))
  assert(r.swim==0,"swimming state in the river: "..detail[#detail])
  assert(r.maxDepth>.6,"never actually in water: "..detail[#detail])
  assert(r.wadingSeen,"server never set Wading: "..detail[#detail])
  assert(r.wetSpeed>1 and r.wetSpeed<r.drySpeed*.8,"not slowed in water: "..detail[#detail])
  assert(r.loud>=.5,"wading not loud: "..detail[#detail])
  crossed+=1
 end
 table.insert(checks,"fords "..crossed..": "..table.concat(detail,"; "))
 -- 2. Bridge: walk the deck end to end; never in water.
 local all=H.nav("Bridge")
 assert(#all>=2,"need Bridge nav points, found "..#all)
 -- Group deck points into bridges (points within 40 studs of each other), walk the first two bridges.
 local bridges={}
 for _,x in all do
  local home
  for _,g in bridges do for _,y in g do if flat(x.Position,y.Position)<40 then home=g end end end
  if home then table.insert(home,x) else table.insert(bridges,{x}) end
 end
 local bdetails={}
 for bi,deck in bridges do
  if bi>2 then break end
  local ends={deck[1],deck[1]}
  local best=0
  for _,x in deck do for _,y in deck do local d=flat(x.Position,y.Position) if d>best then best,ends=d,{x,y} end end end
  local A,B=ends[1].Position,ends[2].Position
  local dir=best>0 and ((B-A)*Vector3.new(1,0,1)).Unit or Vector3.xAxis
  local route={}
  local list={}
  for _,x in deck do table.insert(list,x.Position) end
  table.sort(list,function(x,y) return (x-A):Dot(dir)<(y-A):Dot(dir) end)
  for _,q in list do table.insert(route,ground(q)) end
  -- step off onto dry land beyond the far end
  local beyond=ground(B+dir*14)
  if Land.inWater(beyond)==0 then table.insert(route,beyond) end
  place(ground(A-dir*12))
  local r=run(route,40,"bridge")
  local bdetail=("%d pts %.0f studs reached %d/%d swim %d depth %.1f"):format(#deck,best,r.reached,r.n,r.swim,r.maxDepth)
  assert(r.reached==r.n,"bridge not crossed: "..bdetail.." end "..tostring(r.endPos))
  assert(r.maxDepth==0 and r.swim==0,"wet on the bridge: "..bdetail)
  table.insert(bdetails,bdetail)
 end
 table.insert(checks,("bridges %d, walked: %s"):format(#bridges,table.concat(bdetails,"; ")))
 -- 3. Keeper paths over the hills: KeeperStart -> every relay and the highest Nav point (the AI's own agent size).
 local ks=town.Marks:FindFirstChild("KeeperStart")
 assert(ks,"no Marks.KeeperStart")
 local high=nav[1]
 for _,n in nav do if n.Position.Y>high.Position.Y then high=n end end
 local targets={{"high nav",high.Position}}
 for _,rl in town.Relays:GetChildren() do table.insert(targets,{"relay "..rl.Name,rl.Position-rl.CFrame.LookVector*4}) end
 local from=ground(ks.Position)-Vector3.new(0,3,0)
 local fails,lens={},{}
 for _,tg in targets do
  local path=Paths:CreatePath({AgentRadius=1.7,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5,Costs={Water=3}})
  local okp=pcall(function() path:ComputeAsync(from,ground(tg[2])-Vector3.new(0,3,0)) end)
  if okp and path.Status==Enum.PathStatus.Success then
   local w=path:GetWaypoints()
   local len=0
   for i=2,#w do len+=(w[i].Position-w[i-1].Position).Magnitude end
   table.insert(lens,("%s %d"):format(tg[1],len))
  else table.insert(fails,tg[1]) end
 end
 assert(#fails==0,"Keeper path fails: "..table.concat(fails,", "))
 table.insert(checks,("keeper paths (high nav Y %.0f): %s"):format(high.Position.Y,table.concat(lens,", ")))
 -- 4. Slope chase: player up a lane, the Night Caller 25-45 studs below; he must catch them.
 local P,Q,rise
 for _,x in nav do
  for _,y in nav do
   local d=flat(x.Position,y.Position)
   local up=x.Position.Y-y.Position.Y
   if d>=25 and d<=45 and up>=6 and up/d<=.6 and (not rise or up>rise) and Land.inWater(x.Position)==0 and Land.inWater(y.Position)==0 then P,Q,rise=x.Position,y.Position,up end
  end
 end
 assert(P,"no slope pair (25-45 studs apart, >= 6 studs rise) in Nav")
 crew[p].safe=0
 place(ground(P))
 root.Anchored=true
 ai.points=nil
 ai:hunt(now(),p,30)
 -- hunt() starts him at a random unseen spot; put him back at the foot of the slope so the chase is uphill.
 ai.token.CFrame=CFrame.new(ground(Q))
 local t=now()+14
 repeat task.wait(.15) until crew[p].status=="Down" or now()>t
 assert(crew[p].status=="Down",("slope chase failed: %.0f studs up, AI %s at %s, player %s"):format(rise,tostring(ai.state),tostring(ai.token.Position),tostring(P)))
 table.insert(checks,("slope chase %.0f studs rise caught in %.1fs"):format(rise,14-(t-now())))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local me=game.Players.LocalPlayer
local Run=game:GetService("RunService")
local walk=game.ReplicatedStorage:WaitForChild("TerrainWalk")
local Land
walk.OnClientEvent:Connect(function(route,limit)
 Land=Land or require(game.ReplicatedStorage:WaitForChild("Land"))
 pcall(function() require(me.PlayerScripts:WaitForChild("PlayerModule",2)):GetControls():Disable() end)
 local c=me.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 local r=c and c:FindFirstChild("HumanoidRootPart")
 if not (h and r) then walk:FireServer({reached=0,n=#route,swim=0,maxDepth=0,wetSpeed=0,drySpeed=0,endPos="no character"}) return end
 local swim,maxDepth,wetT,wetD,dryT,dryD=0,0,0,0,0,0
 local last=r.Position
 local hb=Run.Heartbeat:Connect(function(dt)
  local p=r.Position
  local d=Land.inWater(p)
  maxDepth=math.max(maxDepth,d)
  local step=((p-last)*Vector3.new(1,0,1)).Magnitude
  last=p
  if h:GetState()==Enum.HumanoidStateType.Swimming then swim+=1 end
  if step>4 then return end -- teleport
  if d>.6 then wetT+=dt wetD+=step elseif d==0 then dryT+=dt dryD+=step end
 end)
 local reached=0
 local t0=os.clock()
 for _,pt in route do
  local done=false
  while not done and os.clock()-t0<limit do
   h:MoveTo(pt)
   local t1=os.clock()
   while os.clock()-t1<2 do
    if ((pt-r.Position)*Vector3.new(1,0,1)).Magnitude<2.5 then done=true break end
    task.wait()
   end
  end
  if not done then break end
  reached+=1
 end
 hb:Disconnect()
 h:MoveTo(r.Position)
 walk:FireServer({reached=reached,n=#route,swim=swim,maxDepth=maxDepth,wetSpeed=wetT>.3 and wetD/wetT or 0,drySpeed=dryT>.3 and dryD/dryT or 0,endPos=tostring(r.Position)})
end)
]=]
print("A_TERRAIN",test:ExecuteMultiplayerTestAsync(1,"a_terrain"))
