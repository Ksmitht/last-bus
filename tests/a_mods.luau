-- Night modifiers and difficulty, one player, several short nights in a row: each modifier's server effect, Nightmare
-- tuning, random modifier picks (chance 1 and 0), and the decoy voice. Config is changed between nights.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",1) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(180,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local night,crew,ai,now=H.night,H.crew,H.ai,H.now
 local total=#H.town.Batteries:GetChildren()
 H.startRound(1)
 repeat task.wait(.1) until H.active()
 local p=game.Players:GetPlayers()[1]
 -- Start the next night with the given modifier/difficulty settings.
 local function night_(modifier,difficulty,chance)
  Config.Modifier,Config.Difficulty,Config.ModifierChance=modifier,difficulty,chance or .5
  local round=night:GetAttribute("Round")
  night:SetAttribute("Ends",now())
  H.startRound(1)
  local t=now()+15
  repeat task.wait(.1) until (H.active() and night:GetAttribute("Round")>round and crew[p] and crew[p].status=="Playing") or now()>t
  assert(H.active() and night:GetAttribute("Round")>round,"next night did not start")
  crew[p].safe=now()+999
  ai:rest(now(),999)
 end
 -- Plain night: nothing changed.
 local base=Config.Glimpses or 5
 assert(night:GetAttribute("Modifier")=="" and night:GetAttribute("Difficulty")=="Normal","plain night")
 assert(night:GetAttribute("Batteries")==total and crew[p].battery>Config.Battery.Max-.5 and ai.lope==1 and ai.maxGlimpses==base,string.format("plain values: batteries %s/%s battery %s lope %s glimpses %s/%s",tostring(night:GetAttribute("Batteries")),tostring(total),tostring(crew[p].battery),tostring(ai.lope),tostring(ai.maxGlimpses),tostring(base)))
 table.insert(checks,"plain: "..total.." batteries, full charge")
 night_("DeadBatteries","Normal")
 assert(night:GetAttribute("Modifier")=="DeadBatteries","dead batteries attr")
 assert(math.abs(crew[p].battery-40)<.5 and math.abs((p:GetAttribute("Battery") or 0)-40)<1,"charge "..crew[p].battery)
 assert(night:GetAttribute("Batteries")==math.round(total*.6),"pickups "..tostring(night:GetAttribute("Batteries")))
 table.insert(checks,"DeadBatteries: 40% charge, "..night:GetAttribute("Batteries").." pickups")
 night_("TwoVoices","Normal")
 local before=night:GetAttribute("SecondVoice") or 0
 night:SetAttribute("EventTest","Mimic")
 local t=now()+3
 repeat task.wait(.1) until (night:GetAttribute("SecondVoice") or 0)>before or now()>t
 assert(night:GetAttribute("LastEvent")=="Mimic" and (night:GetAttribute("SecondVoice") or 0)>before,"no second voice")
 table.insert(checks,"TwoVoices: a second voice answers")
 night_("Restless","Normal")
 assert(ai.maxGlimpses==base+2 and ai.glimpseGap<1,"restless glimpses")
 table.insert(checks,"Restless: "..ai.maxGlimpses.." glimpses, gap x"..ai.glimpseGap)
 night_("ThickFog","Normal")
 assert(night:GetAttribute("Modifier")=="ThickFog","fog attr")
 table.insert(checks,"ThickFog attr (visuals client-side)")
 night_("None","Nightmare")
 assert(night:GetAttribute("Difficulty")=="Nightmare" and night:GetAttribute("Modifier")=="","nightmare attrs")
 assert(ai.nightmare and ai.lope>1.05 and ai.maxGlimpses==base+2 and night:GetAttribute("Batteries")==math.round(total*.6),"nightmare tuning")
 -- Nightmare lope stays below a sprint (21).
 assert(18*ai.lope<21,"nightmare lope too fast")
 local r=H.playRoot(p)
 local last=night:GetAttribute("LastDecoy") or 0
 ai:decoy(r.Position,r.Position+Vector3.new(30,0,0))
 assert((night:GetAttribute("LastDecoy") or 0)>last,"decoy")
 table.insert(checks,string.format("Nightmare: lope x%.2f (%.1f < 21), %d glimpses, %d pickups, decoy voice",ai.lope,18*ai.lope,ai.maxGlimpses,night:GetAttribute("Batteries")))
 night_("","Normal",1)
 local m=night:GetAttribute("Modifier")
 assert(table.find(Config.Modifiers,m),"random pick "..tostring(m))
 night_("","Normal",0)
 assert(night:GetAttribute("Modifier")=="","chance 0")
 table.insert(checks,"random: "..m.." at chance 1, none at chance 0")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("A_MODS",test:ExecuteMultiplayerTestAsync(1,"a_mods"))
