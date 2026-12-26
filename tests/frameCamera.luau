-- Added by scripts/frameSuite.ps1 only. Roblox's own camera script never runs without frames, which leaves the camera
-- at the spawn. While nothing renders and no script has taken the camera, keep it at the head and leave its aim alone.
do
 local follow=Instance.new("LocalScript")
 follow.Name="TestCamera"
 follow.Source=[==[
local run=game:GetService("RunService")
local last=os.clock()
run.PreRender:Connect(function() last=os.clock() end)
run.Heartbeat:Connect(function()
 if os.clock()-last<.5 then return end
 local cam=workspace.CurrentCamera
 local char=game.Players.LocalPlayer.Character
 local head=char and char:FindFirstChild("Head")
 if not head or cam.CameraType~=Enum.CameraType.Custom then return end
 if (cam.CFrame.Position-head.Position).Magnitude>15 then cam.CFrame=cam.CFrame.Rotation+head.Position end
end)
]==]
 follow.Parent=game.StarterPlayer.StarterPlayerScripts
end
