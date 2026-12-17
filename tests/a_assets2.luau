-- AssetIds fallbacks (pass 3): "nil" = AssetIds replaced by an empty table (nothing uploaded / everything in review);
-- "bogus" (a_assets2) = every lookup returns an id that cannot load (rbxassetid://1). Either way the night must start,
-- the town, the Night Caller (shown in Watch mode next to the player) and the HUD render, with no script errors on
-- server or client (failed loads may warn, never error). Also reports how many names the shipped AssetIds resolves.
-- tests/a_assets2.luau is this file with MODE="bogus" (one Studio session per run).
local MODE="bogus"
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",3) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local ids=game.ReplicatedStorage:FindFirstChild("AssetIds")
local shipped=0
if ids then
 local okr,t=pcall(require,ids)
 if okr and type(t)=="table" then for k,v in t do if type(v)=="string" and v:find("^rbxassetid://%d+$") then shipped+=1 end end end
end
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="AssetReport"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local errors,fetchErrors={},0
game:GetService("LogService").MessageOut:Connect(function(line,kind)
 if kind~=Enum.MessageType.MessageError or line:find("TestRunner",1,true) then return end
 -- Engine content-fetch errors for ids that cannot load are expected in the bogus run: counted, not failures.
 if line:find("ContentProvider",1,true) or line:find("could not fetch",1,true) or line:find("Failed to load",1,true) then fetchErrors+=1 return end
 if #errors<4 then table.insert(errors,line:sub(1,160)) end
end)
local report
game.ReplicatedStorage.AssetReport.OnServerEvent:Connect(function(_,r) report=r end)
local done=false
local function finish(s) if done then return end done=true test:EndTest(s) end
task.delay(150,function() finish("timeout") end)
local ok,err=pcall(function()
 local ready=H.waitTerrain(60)
 repeat task.wait() until H.ready
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 local r=H.playRoot(p)
 H.crew[p].safe=H.now()+1e6
 local spot=r.Position+r.CFrame.LookVector*14
 H.ai.token.CFrame=CFrame.lookAt(spot,Vector3.new(r.Position.X,spot.Y,r.Position.Z))
 H.ai.target=p
 H.ai:mode("Watch")
 H.ai.nextTime=H.now()+1e6
 local t=os.clock()
 repeat task.wait(.25) until report or os.clock()-t>45
 assert(report,"client never reported")
 local caller=report.caller -- built on the client (Effigy)
 local town=workspace:FindFirstChild("Briar Glen")
 assert(town and #town:GetDescendants()>1000,"town missing")
 assert(#errors==0,"server errors: "..table.concat(errors," / "))
 assert(report.errors=="","client errors: "..report.errors)
 assert(caller>0,"The Night Caller model missing on the client (token mode "..tostring(H.ai.token:GetAttribute("Mode"))..")")
 assert(report.hud=="true","HUD not rendered ("..report.hud..")")
 assert(#errors==0,"server errors: "..table.concat(errors," / "))
 assert(report.errors=="","client errors: "..report.errors)
 return ("terrain %s, town %d, caller parts %d, hud ok, no script errors (asset fetch errors %d)"):format(tostring(ready),#town:GetDescendants(),caller,fetchErrors)
end)
finish(tostring(ok).." "..tostring(err))
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local me=game.Players.LocalPlayer
local issues={}
game:GetService("LogService").MessageOut:Connect(function(line,kind)
 if kind==Enum.MessageType.MessageError and not line:find("CoreGui",1,true) and not line:find("[Roblox]",1,true) and not line:find("ContentProvider",1,true) and not line:find("could not fetch",1,true) and not line:find("Failed to load",1,true) and #issues<3 then table.insert(issues,line:sub(1,160)) end
end)
local night=game.ReplicatedStorage:WaitForChild("Night")
repeat task.wait(.25) until night:GetAttribute("Phase")=="Night" and me:GetAttribute("Status")=="Playing"
local t=os.clock()
repeat task.wait(.5) until (os.clock()-t>6 and workspace:FindFirstChild("The Night Caller",true)) or os.clock()-t>25
local gui=me.PlayerGui:FindFirstChild("LastBus")
game.ReplicatedStorage:WaitForChild("AssetReport"):FireServer({hud=tostring(gui and gui:GetAttribute("Rendered") and true),errors=table.concat(issues," / "),caller=(function() local m=workspace:FindFirstChild("The Night Caller",true) return m and #m:GetDescendants()+1 or 0 end)()})
]=]
local SOURCES={
 ["nil"]="return {_model={}}",
 bogus=[[local bad="rbxassetid://1"
return setmetatable({_model=setmetatable({},{__index=function() return bad end})},{__index=function(_,k) if type(k)=="string" and k:sub(1,1)~="_" then return bad end return nil end})]],
}
if not ids then ids=Instance.new("ModuleScript") ids.Name="AssetIds" ids.Parent=game.ReplicatedStorage end
ids.Source=SOURCES[MODE]
print("A_ASSETS "..MODE.." (shipped ids "..shipped..") "..tostring(test:ExecuteMultiplayerTestAsync(1,"a_assets "..MODE)))
