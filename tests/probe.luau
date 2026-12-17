print("STUDIO_CHECK", game.PlaceId)
local ok, writer = pcall(Instance.new, "AudioStreamWriter")
print("Audio stream support",ok,writer)
print("TEST",game:GetService("StudioTestService"))
