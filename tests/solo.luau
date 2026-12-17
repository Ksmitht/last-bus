-- Solo: automatic recovery, grace, second capture, 12-player grid scaling. Uses the Studio test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
task.delay(105,function() test:EndTest("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,town,playRoot,catch=H.crew,H.night,H.town,H.playRoot,H.catch
 repeat task.wait(.15) until H.active()
 local p=game.Players:GetPlayers()[1]
 assert(playRoot(p),"no player")
 assert(night:GetAttribute("Need")==2)
 catch(p)
 assert(crew[p].status=="Down")
 task.wait(6)
 assert(playRoot(p) and crew[p].used,"no recovery")
 catch(p)
 assert(playRoot(p),"no grace")
 crew[p].safe=0
 catch(p)
 assert(crew[p].status=="Taken","no second capture: "..tostring(crew[p].status))
 assert(night:GetAttribute("Phase")=="Night","night ended before the drag finished")
 local entry,tOut=crew[p],H.now()+8
 repeat task.wait(.05) until entry.status=="Out" or H.now()>tOut
 assert(entry.status=="Out" and p:GetAttribute("Status")=="Out" and not playRoot(p),"not out after the drag: "..tostring(entry.status))
 task.wait(.5)
 assert(night:GetAttribute("Phase")=="Results")
 H.resetGrid(12)
 assert(night:GetAttribute("Need")==5,"need "..tostring(night:GetAttribute("Need")))
 local ready=0
 for _,c in town.Cabinets:GetChildren() do if c:GetAttribute("Mode")=="Ready" then assert(c.Use.Enabled,"ready box disabled") ready+=1 end end
 assert(ready==15,"ready boxes "..ready)
 return "recovery, immunity, second capture, Taken then Out, 12-player grid (5 per district) OK"
end)
test:EndTest(tostring(ok).." "..tostring(err))
]=]
runner.Parent=game.ServerScriptService
print("SOLO",test:ExecuteMultiplayerTestAsync(1,"solo"))
