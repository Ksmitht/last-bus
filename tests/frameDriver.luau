-- For Studio RunScript sessions which never render. Injected by scripts/frameTests.ps1 and
-- scripts/frameSuite.ps1 into a temporary copy of the test only. No simulated camera, inputs or results.
do
 local module=Instance.new("ModuleScript")
 module.Name="TestFrames"
 module.Source=[==[
local run=game:GetService("RunService")
local calls={}
local last=os.clock()
local warned=false
local adapter={}
function adapter:BindToRenderStep(key,priority,callback)
 calls[key]={order=priority,callback=callback}
 run:BindToRenderStep(key,priority,function(dt)
  last=os.clock()
  callback(dt)
 end)
end
function adapter:UnbindFromRenderStep(key)
 calls[key]=nil
 run:UnbindFromRenderStep(key)
end
-- RunService frame events used through :Connect.
local signals={}
local function signal(name)
 return {Connect=function(_,callback)
  local entry={callback=callback,Connected=true}
  signals[entry]=true
  local real=run[name]:Connect(function(dt)
   last=os.clock()
   callback(dt)
  end)
  function entry:Disconnect()
   signals[entry]=nil
   entry.Connected=false
   real:Disconnect()
  end
  return entry
 end}
end
adapter.PreRender=signal("PreRender")
adapter.RenderStepped=signal("RenderStepped")
run.Heartbeat:Connect(function(dt)
 if os.clock()-last<.5 then return end
 if not warned then warned=true print("TestFrames: no frames, advancing bound callbacks on Heartbeat") end
 local entries={}
 for _,v in pairs(calls) do table.insert(entries,v) end
 table.sort(entries,function(a,b) return a.order<b.order end)
 for _,v in entries do
  local ok,err=pcall(v.callback,dt)
  if not ok then task.defer(error,err) end
 end
 local live={}
 for entry in pairs(signals) do table.insert(live,entry) end
 for _,entry in live do
  if signals[entry] then
   local ok,err=pcall(entry.callback,dt)
   if not ok then task.defer(error,err) end
  end
 end
end)
return adapter
]==]
 module.Parent=game.ReplicatedStorage
 for _,source in game.StarterPlayer.StarterPlayerScripts:GetChildren() do
  if not source:IsA("LocalScript") then continue end
  local code=source.Source
  local proxy='require(game.ReplicatedStorage:WaitForChild("TestFrames"))'
  code=code:gsub('[Rr]un:BindToRenderStep%(',proxy..':BindToRenderStep(')
  code=code:gsub('[Rr]un:UnbindFromRenderStep%(',proxy..':UnbindFromRenderStep(')
  code=code:gsub('[Rr]un%.PreRender:Connect%(',proxy..'.PreRender:Connect(')
  code=code:gsub('[Rr]un%.RenderStepped:Connect%(',proxy..'.RenderStepped:Connect(')
  if code~=source.Source then source.Source=code end
 end
end
