-- TerrainReady gating (pass 3): with the Terrain script disabled, Rounds must not sit out the 60 s wait (Lobby within
-- 15 s) and TerrainReady stays unset. (Generator on: a_terrain checks TerrainReady comes before Starting.)
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local t0=os.clock()
local test=game:GetService("StudioTestService")
local night=game.ReplicatedStorage:WaitForChild("Night")
local gen=game.ServerScriptService:FindFirstChild("Terrain")
local enabled=gen and gen.Enabled
local readyAt,startingAt,lobbyAt
if workspace:GetAttribute("TerrainReady") then readyAt=0 end
workspace:GetAttributeChangedSignal("TerrainReady"):Connect(function() if workspace:GetAttribute("TerrainReady") and not readyAt then readyAt=os.clock()-t0 end end)
local function onPhase()
 local p=night:GetAttribute("Phase")
 if p=="Lobby" and not lobbyAt then lobbyAt=os.clock()-t0 end
 if p=="Starting" and not startingAt then startingAt=os.clock()-t0 end
end
night:GetAttributeChangedSignal("Phase"):Connect(onPhase)
onPhase()
require(game.ServerScriptService.Hook).startRound(1)
local limit=os.clock()+90
repeat task.wait(.1) until (startingAt and (readyAt or not enabled)) or os.clock()>limit
local fmt=function(v) return v and ("%.1fs"):format(v) or "never" end
local line=("generator %s: TerrainReady %s, Lobby %s, Starting %s"):format(enabled and "on" or "off",fmt(readyAt),fmt(lobbyAt),fmt(startingAt))
if enabled then
 if not (readyAt and startingAt and readyAt<=startingAt) then test:EndTest(line.." >> FAIL: started before terrain") return end
else
 if not (lobbyAt and lobbyAt<15) then test:EndTest(line.." >> FAIL: waited for a generator that is off") return end
 if workspace:GetAttribute("TerrainReady") then test:EndTest(line.." >> FAIL: TerrainReady set with generator off") return end
end
test:EndTest(line.." >> OK")
]=]
runner.Parent=game.ServerScriptService
-- One session per Studio run (a second ExecuteMultiplayerTestAsync returns nil), so this test covers the generator-off
-- case; the generator-on ordering (TerrainReady before Starting) is checked in a_terrain.
local gen=game.ServerScriptService:FindFirstChild("Terrain")
if gen then gen.Enabled=false end
print("A_GATE "..(gen and "" or "(no Terrain script) ")..tostring(test:ExecuteMultiplayerTestAsync(1,"a_gate")))
