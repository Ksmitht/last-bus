-- "Invite Roblox friends" in the depot's Party panel. It opens Roblox's own invite window, with Roblox's own wording.
-- Concourse.client draws the panel and leaves a slot for the button.
if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("InviteInTests") then return end
local Social=game:GetService("SocialService")
local Players=game:GetService("Players")
local me=Players.LocalPlayer
local night=game:GetService("ReplicatedStorage"):WaitForChild("Night")
local studio=game:GetService("RunService"):IsStudio() and not workspace:GetAttribute("InviteInTests")
local color=Color3.fromHex
local COOLDOWN,FRESH,PATIENCE=12,120,12 -- s between prompts, s an answer stays good, s to wait for one
local code,kind,limit=nil,"Public",math.huge
local answer,askedAt,asking=nil,-math.huge,nil -- answer: "yes" | "no" | "alone" | "failed"
local readyAt=0
night:WaitForChild("RobloxInvite").OnClientEvent:Connect(function(c,k,n)
 code,kind,limit=c,k,n>0 and n or math.huge
end)

local function inDepot()
 return me:GetAttribute("InDepot")==true and not me:GetAttribute("Departing") and me:GetAttribute("Status")=="Waiting"
end
-- Ask Roblox at most once at a time, and keep the answer for a while.
local function ask()
 local age=os.clock()-askedAt
 if studio or asking and age<PATIENCE or not asking and answer and age<(answer=="failed" and COOLDOWN or FRESH) then return end
 local mine={}
 asking,askedAt,answer=mine,os.clock(),nil
 local function done(result)
  if asking~=mine then return end
  asking,answer=nil,result
 end
 task.delay(PATIENCE,done,"failed")
 task.spawn(function()
  local ok,can=pcall(function() return Social:CanSendGameInviteAsync(me) end)
  if not ok then done("failed") return end
  if not can then done("no") return end
  -- Best effort: if the list doesn't load, let Roblox's window speak for itself.
  local listed,page=pcall(function() return Players:GetFriendsAsync(me.UserId):GetCurrentPage() end)
  done(listed and #page==0 and "alone" or "yes")
 end)
end
-- What the button says, and whether it can be pressed.
local function state()
 if studio then return "Roblox invites work in the published game" end
 if kind=="Reserved" then return "Friends can't join this server" end
 if #Players:GetPlayers()>=limit then return "This depot is full" end
 if answer=="no" then return "Roblox invites aren't available to you here" end
 if answer=="alone" then return "Add friends on Roblox to invite them" end
 local left=readyAt-os.clock()
 if left>0 then return ("Invite more in %d s"):format(math.ceil(left)) end
 if answer=="failed" then
  return os.clock()-askedAt<COOLDOWN and "Couldn't reach Roblox. Wait a moment" or "Couldn't reach Roblox. Try again",os.clock()-askedAt>=COOLDOWN
 end
 if answer~="yes" then return "Checking Roblox invites…" end
 return kind=="Private" and "Invite Roblox friends with access" or "Invite Roblox friends",true
end
local function press()
 local _,can=state()
 if not can or not inDepot() then return end
 if answer~="yes" then ask() return end
 readyAt=os.clock()+COOLDOWN
 local ok=pcall(function()
  local options=Instance.new("ExperienceInviteOptions")
  if code then options.LaunchData="party:"..code end
  Social:PromptGameInvite(me,options)
 end)
 if not ok then readyAt,answer,askedAt=0,"failed",os.clock() end
end

local function fill(slot)
 local b=Instance.new("TextButton")
 b.Name="InviteRoblox"
 b.Size=UDim2.fromScale(1,1)
 b.Font=Enum.Font.GothamBold
 b.TextSize=16
 b.BorderSizePixel=0
 b.Selectable=true
 local corner=Instance.new("UICorner")
 corner.CornerRadius=UDim.new(0,7)
 corner.Parent=b
 b.Activated:Connect(press)
 local function paint()
  local text,can=state()
  b.Text=text
  b.AutoButtonColor=can==true
  b.BackgroundColor3=color(can and "226551" or "1b2a31")
  b.TextColor3=color(can and "fff2d9" or "a1b8bb")
 end
 paint()
 b.Parent=slot
 while b:IsDescendantOf(me) and me:GetAttribute("ConcourseOpen")=="Party" and inDepot() do
  if answer~="failed" then ask() end
  paint()
  task.wait(.2)
 end
 b:Destroy()
end
local function open()
 if me:GetAttribute("ConcourseOpen")~="Party" then return end
 local page=me:WaitForChild("PlayerGui"):WaitForChild("Concourse"):WaitForChild("Frame"):WaitForChild("Station")
 local slot=page:WaitForChild("RobloxFriends",3)
 if not slot or slot:FindFirstChild("InviteRoblox") then return end
 ask()
 fill(slot)
end
me:GetAttributeChangedSignal("ConcourseOpen"):Connect(open)
open()
