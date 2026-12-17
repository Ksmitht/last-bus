-- Proximity text chat. During the night, playing players (Playing/Down) hear each other within Config.ChatRange;
-- walkie holders (player attr Walkie) hear each other anywhere. Spectators (Out/Escaped/Waiting/Loading) talk only
-- among themselves but can still read the living. Outside the night (lobby, results) everyone talks freely.
-- ServerScriptService.ChatRange.Check (BindableFunction) exposes the rule for tests: Check(sender, receiver) -> bool.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local TextChat=game:GetService("TextChatService")
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local living={Playing=true,Down=true}
local function pos(p)
 local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 return r and r.Position
end
local function allowed(from,to)
 if from==to then return true end
 if night:GetAttribute("Phase")~="Night" then return true end
 local a,b=living[from:GetAttribute("Status")],living[to:GetAttribute("Status")]
 if not a then return not b end
 if not b then return true end
 if from:GetAttribute("Walkie") and to:GetAttribute("Walkie") then return true end
 local p,q=pos(from),pos(to)
 return p~=nil and q~=nil and (p-q).Magnitude<=(Config.ChatRange or 60)
end
local check=Instance.new("BindableFunction")
check.Name="Check"
check.OnInvoke=allowed
check.Parent=script
local function hook(channel)
 if not channel:IsA("TextChannel") then return end
 if channel.Name:sub(1,10)~="RBXGeneral" and channel.Name:sub(1,7)~="RBXTeam" then return end
 channel.ShouldDeliverCallback=function(message,target)
  local source=message.TextSource
  if not source or not target then return true end
  local from,to=Players:GetPlayerByUserId(source.UserId),Players:GetPlayerByUserId(target.UserId)
  if not from or not to then return true end
  local ok,result=pcall(allowed,from,to)
  script:SetAttribute("Last",from.Name..">"..to.Name.."="..tostring(not ok or result))
  return not ok or result
 end
end
task.spawn(function()
 local channels=TextChat:WaitForChild("TextChannels",30)
 if not channels then return end
 channels.ChildAdded:Connect(hook)
 for _,c in channels:GetChildren() do hook(c) end
end)
