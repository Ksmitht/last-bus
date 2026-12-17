local test=game:GetService("StudioTestService")
local s=Instance.new("Script")
s.Source=[[
local test=game:GetService("StudioTestService")
local queue={}
game.ReplicatedStorage.RemoteEvent.OnServerEvent:Connect(function(p,msg) queue[p.Name]=msg end)
for j=1,35 do
 task.wait(1)
 local count=0 for _ in pairs(queue) do count+=1 end
 if count>=2 then break end
end
test:EndTest(game.HttpService:JSONEncode(queue))
]]
s.Parent=game.ServerScriptService
Instance.new("RemoteEvent",game.ReplicatedStorage)
local c=Instance.new("LocalScript")
c.Source=[[
local ok,msg=pcall(function()
local w=Instance.new("AudioStreamWriter",workspace)
local device=Instance.new("AudioDeviceOutput",workspace)
local wire=Instance.new("Wire",w)
wire.SourceInstance=w wire.TargetInstance=device task.wait(.1)
return table.concat({w.SampleRate,w.Layout.Name,w.WindowSize.Name,w:Space(),w:Write({buffer.create(256)})},"/")
end)
game.ReplicatedStorage.RemoteEvent:FireServer(tostring(msg))
]]
c.Parent=game.StarterPlayer.StarterPlayerScripts
print("MULTIPLAYER", test:ExecuteMultiplayerTestAsync(2, "Probe"))
