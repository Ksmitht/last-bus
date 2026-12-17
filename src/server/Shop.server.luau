-- Shop: game passes (flashlight skins, lobby emotes), skin selection (saved in Progress) and the held flashlight model.
-- Pass ids live in Config.Passes; 0 means "not set up yet" and the shop answers "coming soon". Ownership is published
-- as player attrs OwnsFlashlightSkins / OwnsEmotes; Studio tests grant passes through the Hook (hook.grant).
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Market=game:GetService("MarketplaceService")
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local Config=require(Storage:WaitForChild("Config"))
local Progress=require(script.Parent:WaitForChild("Progress"))
local hook=Run:IsStudio() and workspace:GetAttribute("LastBusTest") and require(script.Parent:WaitForChild("Hook")) or nil
-- Skins come from the shared Skins module (array of {Id, Name, Beam, Brightness, Free?, build(parent) -> Model}).
local Skins={}
local refreshSkin
task.spawn(function()
 local module=Storage:WaitForChild("Skins",30)
 if not module then return end
 local ok,list=pcall(require,module)
 if ok and type(list)=="table" then Skins=list end
 for _,p in Players:GetPlayers() do task.spawn(refreshSkin,p) end
end)
local function skinById(id)
 if type(id)~="string" or id=="" then return nil end
 if type(Skins.byId)=="table" and Skins.byId[id] then return Skins.byId[id] end
 for _,s in ipairs(Skins) do if s.Id==id then return s end end
 return nil
end
local function owns(p,pass) return p:GetAttribute("Owns"..pass)==true end
local function allowed(p,skin) return skin~=nil and (skin.Free==true or owns(p,"FlashlightSkins")) end
-- The selected skin is built on the character's right hand (others see it; first person hides your own).
refreshSkin=function(p)
 local skin=skinById(p:GetAttribute("Skin"))
 if not allowed(p,skin) then skin=nil end
 p:SetAttribute("SkinBeam",skin and typeof(skin.Beam)=="Color3" and skin.Beam:ToHex() or "")
 p:SetAttribute("SkinBrightness",skin and tonumber(skin.Brightness) or 0)
 local char=p.Character
 if not char then return end
 local old=char:FindFirstChild("HeldLight")
 if old then old:Destroy() end
 if not skin or type(skin.build)~="function" then return end
 local hand=char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
 if not hand then return end
 local ok,model=pcall(skin.build,char)
 if not ok or typeof(model)~="Instance" or not model:IsA("Model") then
  if ok and typeof(model)=="Instance" then model:Destroy() end
  return
 end
 model.Name="HeldLight"
 local grip=model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart",true)
 if not grip then model:Destroy() return end
 for _,o in model:GetDescendants() do
  if o:IsA("BasePart") then o.Anchored=false o.Massless=true o.CanCollide=false o.CanQuery=false o.CanTouch=false end
 end
 local attach=hand:FindFirstChild("RightGripAttachment")
 local weld=Instance.new("Weld")
 weld.Name="Grip"
 weld.Part0=hand
 weld.Part1=grip
 weld.C0=(attach and attach.CFrame or CFrame.new(0,-1,0))*CFrame.Angles(-math.pi/2,0,0)
 weld.Parent=grip
 model.Parent=char
end
local function grant(p,pass)
 if not Config.Passes[pass] then return false end
 p:SetAttribute("Owns"..pass,true)
 if pass=="FlashlightSkins" then refreshSkin(p) end
 return true
end
local function joined(p)
 for pass in Config.Passes do p:SetAttribute("Owns"..pass,false) end
 p:GetAttributeChangedSignal("Skin"):Connect(function() refreshSkin(p) end)
 p.CharacterAdded:Connect(function(c)
  c:WaitForChild("Humanoid",8)
  task.defer(refreshSkin,p)
 end)
 for pass,id in Config.Passes do
  if id and id>0 then
   task.spawn(function()
    local ok,has=pcall(function() return Market:UserOwnsGamePassAsync(p.UserId,id) end)
    if ok and has and p.Parent then grant(p,pass) end
   end)
  end
 end
end
Players.PlayerAdded:Connect(joined)
for _,p in Players:GetPlayers() do joined(p) end
Market.PromptGamePassPurchaseFinished:Connect(function(p,id,bought)
 if not bought then return end
 for pass,pid in Config.Passes do
  if pid==id and pid>0 then
   grant(p,pass)
   signal:FireClient(p,"News","Thank you!  •  Unlocked")
  end
 end
end)
local function selectSkin(p,id)
 if id=="" then return Progress.skin(p,"") end
 local skin=skinById(id)
 if not allowed(p,skin) then return false end
 return Progress.skin(p,id)
end
signal.OnServerEvent:Connect(function(p,action,a)
 if action=="Buy" then
  local id=type(a)=="string" and Config.Passes[a]
  if not id then return end
  if id>0 then
   pcall(function() Market:PromptGamePassPurchase(p,id) end)
  else
   signal:FireClient(p,"News","The shop opens soon  •  Coming soon")
  end
 elseif action=="Skin" then
  selectSkin(p,a)
 end
end)
if hook then
 hook.grant,hook.selectSkin,hook.skinById,hook.refreshSkin=grant,selectSkin,skinById,refreshSkin
 hook.skins=function() return Skins end
end
