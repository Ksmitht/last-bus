-- Proximity voice (Roblox Audio API, VoiceChatService.UseAudioApi on, default voice off): one AudioDeviceInput
-- "Voice" per player. Each client wires them (Voice.client): spatial within Config.VoiceRange, walkie to walkie with a
-- radio filter, and ghosts (out or on the bus) among themselves. Players without voice simply never transmit.
local Players=game:GetService("Players")
local function joined(p)
 if p:FindFirstChild("Voice") then return end
 local ok=pcall(function()
  local input=Instance.new("AudioDeviceInput")
  input.Name="Voice"
  input.Player=p
  input.Parent=p
 end)
 if not ok then p:SetAttribute("VoiceSetup",false) end
end
Players.PlayerAdded:Connect(joined)
for _,p in Players:GetPlayers() do joined(p) end
