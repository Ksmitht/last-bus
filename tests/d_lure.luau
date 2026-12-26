-- Pass 4 part 2 (Opus-D): the mimic lure must draw him every time. Fires the Mimic event 40 times: 24 from different street
-- spots, then 16 from a_night's long clear street (every other one with the player loud first, as after switching on a relay) and checks he emerges and walks
-- toward the voice within 4 s each time. Prints the drift history for any miss. One player, Classic, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(380,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,ai,now,playRoot,town=H.crew,H.night,H.ai,H.now,H.playRoot,H.town
 local V=Vector3.new
 local function flat(a,b) return ((b-a)*V(1,0,1)).Magnitude end
 H.startRound(1)
 repeat task.wait(.15) until H.active()
 local p=game.Players:GetPlayers()[1]
 local r=playRoot(p)
 assert(r,"no player")
 crew[p].safe=now()+999
 ai.nextGlimpse=math.huge
 ai.startTime=now()-60
 local spots={}
 for _,n in town.Nav:GetChildren() do
  if not n:GetAttribute("Ford") and not n:GetAttribute("Bridge") and H.wading(n.Position)<=.05 then table.insert(spots,n.Position) end
 end
 local mid=Vector3.zero
 for _,q in spots do mid+=q/#spots end
 table.sort(spots,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 -- a_night's long clear street (same search): the player always stands at A there.
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={town,workspace.Terrain}
 rays.IgnoreWater=true
 rays.RespectCanCollide=true
 local function sees(a,b) return workspace:Raycast(a+V(0,1.4,0),(b+V(0,1.2,0))-(a+V(0,1.4,0)),rays)==nil end
 local nav={}
 for _,n in town.Nav:GetChildren() do table.insert(nav,n.Position) end
 local m2=Vector3.zero
 for _,q in nav do m2+=q/#nav end
 table.sort(nav,function(x,y) return (x-m2).Magnitude<(y-m2).Magnitude end)
 local A
 for _,a in nav do
  for _,b in nav do
   local d=flat(a,b)
   if d>=80 and d<=105 and math.abs(a.Y-b.Y)<2 and sees(a,b) then A=a break end
  end
  if A then break end
 end
 local runs,hits,misses,slow=40,0,{},0
 local times={}
 for i=1,runs do
  local at=if i>24 and A then A else spots[1+((i-1)*7)%math.min(#spots,160)]
  -- Settle: quiet, no drift in flight.
  ai:rest(now(),999)
  local t=os.clock()+6
  while ai.drifting and os.clock()<t do task.wait(.05) end
  ai:rest(now(),999)
  r.Anchored=true
  r.CFrame=CFrame.new(at+V(0,3,0))
  crew[p].noise=0 p:SetAttribute("Noise",0)
  task.wait(.4)
  if i%2==0 then H.noise(p,1) end
  ai.driftHistory={}
  local before=night:GetAttribute("LureTime") or 0
  night:SetAttribute("EventTest","Mimic")
  task.wait(.1)
  local lure=night:GetAttribute("LurePos")
  local t0=now()
  repeat ai:step(now(),.05) task.wait(.05) until (ai.state=="Watch" and ai.investigating) or now()-t0>4
  local got=ai.state=="Watch" and ai.investigating
  if got then
   hits+=1
   table.insert(times,now()-t0)
   if now()-t0>2.5 then slow+=1 end
  else
   local hist={}
   for _,h in ai.driftHistory or {} do table.insert(hist,string.format("%s:%s %.2fs [%s]",h[1],h[2],h[3],h[4])) end
   table.insert(misses,string.format("#%d%s lure %.0f studs state %s wet %.2f :: %s",i,i%2==0 and " loud" or "",
    lure and flat(lure,at) or -1,tostring(ai.state)..(ai.state=="Stare" and ai.stareInfo and ":"..tostring(ai.stareInfo.why) or ""),lure and H.wading(lure) or -1,table.concat(hist," ; ")))
  end
 end
 -- Noise drift: a loud player (no voice) draws him in within 1.2 s, from 16 street spots.
 local noiseHits,noiseMiss=0,{}
 for i=1,16 do
  local at=spots[1+((i-1)*11)%math.min(#spots,160)]
  ai:rest(now(),999)
  local t=os.clock()+6
  while ai.drifting and os.clock()<t do task.wait(.05) end
  ai:rest(now(),999)
  r.Anchored=true
  r.CFrame=CFrame.new(at+V(0,3,0))
  crew[p].noise=0 p:SetAttribute("Noise",0)
  task.wait(.4)
  ai.noiseAt=0
  ai.driftHistory={}
  H.noise(p,.95)
  task.wait(1.2)
  if (ai.state=="Stare" or (ai.state=="Watch" and ai.investigating)) and ai.target==p then noiseHits+=1 else
   local hist={}
   for _,h in ai.driftHistory or {} do table.insert(hist,string.format("%s:%s %.2fs [%s]",h[1],h[2],h[3],h[4])) end
   table.insert(noiseMiss,string.format("noise #%d at %.0f,%.0f,%.0f state %s :: %s",i,at.X,at.Y,at.Z,tostring(ai.state),table.concat(hist," ; ")))
  end
 end
 table.sort(times)
 table.insert(checks,string.format("%d/%d lured, median %.2f s, max %.2f s, slow %d",hits,runs,times[math.ceil(#times/2)] or -1,times[#times] or -1,slow))
 for _,m in misses do table.insert(checks,"MISS "..m) end
 table.insert(checks,string.format("noise %d/16",noiseHits))
 for _,m in noiseMiss do table.insert(checks,"MISS "..m) end
 assert(hits==runs and noiseHits==16,"missed: mimic "..(runs-hits).." of "..runs..", noise "..(16-noiseHits).." of 16")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("D_LURE",test:ExecuteMultiplayerTestAsync(1,"d_lure"))
