-- Doors turn here, once per frame, on their real parts. The server marks a swing on the panel (SwingTo = hinge angle,
-- SwingAt = server time it began, 0 = at once; Shut = the closed frame), lets people through from the first moment and
-- moves its own leaf to the same place when the swing is over. The latch push and the rebound are World.client's.
local Run=game:GetService("RunService")
local Config=require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local folder=workspace:WaitForChild("Briar Glen"):WaitForChild("Doors")
local C,A=CFrame.new,CFrame.Angles
local moving={}
local connection
local function pose(panel,shut,angle)
 panel.Parent:PivotTo(shut*C(-3,0,0)*A(0,angle,0)*C(3,0,0))
end
local function frame()
 local t=os.clock()
 for panel,m in moving do
  if not panel:IsDescendantOf(workspace) then moving[panel]=nil continue end
  local u=math.clamp((t-m.start)/m.time,0,1)
  -- It gives at the latch, then the weight carries it.
  pose(panel,m.shut,m.from+(m.to-m.from)*(1-math.cos(math.pi*u^1.12))/2)
  if u>=1 then moving[panel]=nil end
 end
 if not next(moving) then connection:Disconnect() connection=nil end
end
local function swing(panel)
 local shut,to,at=panel:GetAttribute("Shut"),panel:GetAttribute("SwingTo"),panel:GetAttribute("SwingAt")
 if typeof(shut)~="CFrame" or type(to)~="number" or type(at)~="number" or not panel.Parent then return end
 local time=(Config.Door or {}).Swing or .58
 -- Already over (it streamed in late), or a reset between rounds.
 if workspace:GetServerTimeNow()-at>time+1 then
  moving[panel]=nil
  pose(panel,shut,to)
  return
 end
 local _,from=shut:ToObjectSpace(panel.CFrame):ToOrientation()
 moving[panel]={shut=shut,from=from,to=to,start=os.clock(),time=time}
 connection=connection or Run.PreRender:Connect(frame)
end
local function watch(panel)
 if panel.Name~="Panel" or not panel:IsA("BasePart") then return end
 panel:GetAttributeChangedSignal("SwingAt"):Connect(function() swing(panel) end)
end
folder.DescendantAdded:Connect(watch)
for _,o in folder:GetDescendants() do watch(o) end
