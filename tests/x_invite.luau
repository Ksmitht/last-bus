-- Two Studio clients. Roblox's SocialService is replaced by a stand-in: Studio has no invite window. The panel, the
-- launch data, the server's checks and the resulting party offer are the real ones.
local server=[=[
local test=game:GetService("StudioTestService")
local H=require(game.ServerScriptService.Hook)
local tell=game.ReplicatedStorage.InviteTest
local states,notes,done={},{},false
local function finish(msg)
 if done then return end
 done=true
 test:EndTest(table.concat(notes," | ").." >> "..msg)
end
task.delay(180,function() finish("FAIL timeout") end)
tell.OnServerEvent:Connect(function(p,s) states[p]=s end)
local function waitFor(what,check,seconds)
 local limit=os.clock()+(seconds or 8)
 repeat if check() then return end task.wait(.05) until os.clock()>limit
 local seen={}
 for p,s in states do table.insert(seen,p.Name.." "..game:GetService("HttpService"):JSONEncode(s)) end
 error(what.." "..table.concat(seen," / "),2)
end
local ok,err=pcall(function()
 waitFor("startup",function() return H.ready and H.concourse and H.invites and #game.Players:GetPlayers()==2 end,60)
 local a,b=unpack(game.Players:GetPlayers())
 local night=H.night
 local remote=night:WaitForChild("RobloxInvite")
 for _,p in {a,b} do waitFor("client",function() return p:GetAttribute("InDepot") and states[p] end,45) end
 local function says(p,text,can)
  waitFor("expected '"..text.."'",function() local s=states[p] return s.text and s.text:find(text,1,true) and s.can==can and s.shown end)
 end
 local function mode(value,friends)
  tell:FireClient(a,"Mode",value,friends or 3)
 end
 tell:FireClient(a,"Panel","Party")
 says(a,"Invite Roblox friends",true)
 assert(states[a].fits,"button overlaps the panel")
 local code=H.invites.code(a)
 assert(#code==32 and code~=H.invites.code(b),"codes")
 tell:FireClient(a,"Press")
 waitFor("prompt",function() return states[a].prompts==1 end)
 assert(states[a].launch=="party:"..code and states[a].plain,"launch data or custom text")
 says(a,"Invite more in",false)
 tell:FireClient(a,"Press")
 task.wait(.4)
 assert(states[a].prompts==1,"cooldown")
 says(a,"Invite Roblox friends",true)
 table.insert(notes,"prompt, launch data, cooldown")
 mode("no") says(a,"aren't available",false)
 mode("error") says(a,"Couldn't reach Roblox",false)
 mode("yes") says(a,"Try again",true)
 tell:FireClient(a,"Press") says(a,"Invite Roblox friends",true)
 mode("hang") says(a,"Checking",false) says(a,"Try again",true)
 mode("yes",0) says(a,"Try again",true)
 tell:FireClient(a,"Press") says(a,"Add friends on Roblox",false)
 mode("yes") says(a,"Invite Roblox friends",true)
 mode("prompt") tell:FireClient(a,"Press") says(a,"Couldn't reach Roblox",false)
 mode("yes") says(a,"Try again",true)
 tell:FireClient(a,"Press") says(a,"Invite Roblox friends",true)
 table.insert(notes,"refused, failed, slow, no friends, prompt error")
 remote:FireClient(a,code,"Public",2) says(a,"depot is full",false)
 remote:FireClient(a,code,"Reserved",12) says(a,"can't join this server",false)
 remote:FireClient(a,code,"Private",12) says(a,"friends with access",true)
 remote:FireClient(a,code,"Public",12) says(a,"Invite Roblox friends",true)
 table.insert(notes,"full, reserved and private servers")

 local arrive=H.invites.arrive
 local function yes() return true end
 local function no() return false end
 for _,data in {"party:"..code:sub(2),"party:"..string.rep("0",32),"party:"..a.UserId,'{"senderUserID":1}',string.rep("x",200),"party:"..H.invites.code(b)} do
  assert(arrive(b,data,yes)=="ignored","accepted "..data)
 end
 assert(arrive(b,5,yes)=="ignored" and arrive(b,nil,yes)=="ignored","type")
 assert(arrive(b,"party:"..code,no)=="ignored","not friends")
 assert(not b:GetAttribute("PartyInvite"),"offer from bad data")
 local result
 task.spawn(function() result=arrive(b,"party:"..code,yes) end)
 waitFor("host told",function() return states[a].notice:find("Create a party",1,true) end)
 assert(not b:GetAttribute("PartyInvite") and not a:GetAttribute("PartyHostId"),"party made without the host")
 H.concourse.action(a,"Create")
 waitFor("offer",function() return result=="offered" and b:GetAttribute("PartyInvite")==a.UserId end)
 assert(not b:GetAttribute("PartyHostId") and not b:GetAttribute("Bay"),"joined without asking")
 says(a,"Invite Roblox friends",true)
 tell:FireClient(b,"Panel","Party")
 waitFor("answer buttons",function() return states[b].accept and not states[b].shown end)
 H.concourse.action(b,"Decline",a)
 assert(not b:GetAttribute("PartyInvite") and not b:GetAttribute("PartyHostId"),"decline")
 says(b,"Invite Roblox friends",true)
 assert(arrive(b,"party:"..code,yes)=="offered","second arrival")
 H.concourse.action(b,"Accept",a)
 waitFor("guest panel",function() return b:GetAttribute("PartyHostId")==a.UserId and not states[b].shown end)
 assert(arrive(b,"party:"..code,yes)=="elsewhere","already in a party")
 H.remote(b,"StartRound","1")
 task.wait(.5)
 assert(night:GetAttribute("Phase")=="Lobby" and not a:GetAttribute("Departing"),"round started")
 table.insert(notes,"bad codes, strangers, offer, decline, accept, no auto-start")
 H.concourse.action(b,"Leave")
 a:SetAttribute("Departing",true)
 waitFor("gone while boarding",function() return not states[a].text end)
 tell:FireClient(a,"Panel","Party")
 local before=states[a].prompts
 tell:FireClient(a,"Press")
 assert(arrive(b,"party:"..code,yes)=="expired" and not b:GetAttribute("PartyInvite"),"offer while the host leaves")
 assert(not states[a].text and states[a].prompts==before,"invite while boarding")
 a:SetAttribute("Departing",nil)
 table.insert(notes,"depot only")
 for _,p in {a,b} do assert(not states[p].err,states[p].err) end
end)
finish(ok and "OK" or "FAIL "..tostring(err))
]=]
local client=[=[
local me=game.Players.LocalPlayer
local tell=game.ReplicatedStorage:WaitForChild("InviteTest")
local stand=require(game.ReplicatedStorage:WaitForChild("StandIn"))
local problem
game:GetService("ScriptContext").Error:Connect(function(message,trace)
 if trace:find("Invite") or trace:find("Concourse") then problem=message end
end)
local gui=me:WaitForChild("PlayerGui"):WaitForChild("Concourse")
local page=gui:WaitForChild("Frame"):WaitForChild("Station")
tell.OnClientEvent:Connect(function(what,x,y)
 if what=="Panel" then gui:WaitForChild("Open"):Fire(x)
 elseif what=="Mode" then stand.mode,stand.friends=x,y
 elseif what=="Press" then stand.press() end
end)
while true do
 local s={prompts=stand.prompts,launch=stand.launch,plain=stand.plain,err=problem,notice=gui.Frame.Notice.Text}
 local slot=page:FindFirstChild("RobloxFriends")
 local b=slot and slot:FindFirstChild("InviteRoblox")
 if b then
  local list=page:FindFirstChild("Passengers")
  s.text,s.can,s.shown=b.Text,b.AutoButtonColor,slot.Visible
  local top,bottom=slot.Position.Y.Offset,slot.Position.Y.Offset+slot.Size.Y.Offset
  s.fits=list and list.Position.Y.Offset+list.Size.Y.Offset<=top and bottom<=280 and slot.Size.Y.Offset>=42
 end
 for _,o in page:GetDescendants() do if o:IsA("TextButton") and o.Text=="Accept" then s.accept=true end end
 tell:FireServer(s)
 task.wait(.08)
end
]=]
local standIn=[=[
local m={mode="yes",friends=3,prompts=0}
function m:CanSendGameInviteAsync()
 task.wait(.1)
 if m.mode=="error" then error("HTTP 429") end
 if m.mode=="hang" then task.wait(20) end
 return m.mode~="no"
end
function m:PromptGameInvite(_,options)
 if m.mode=="prompt" then error("not now") end
 m.prompts+=1
 m.launch=options.LaunchData
 m.plain=options.PromptMessage=="" and options.InviteMessageId=="" and options.InviteUser==0
end
function m:GetFriendsAsync()
 return {GetCurrentPage=function() return table.create(m.friends,{Id=1}) end}
end
return m
]=]
if not game then
 local luau=require("@lune/luau")
 assert(luau.compile(server) and luau.compile(client) and luau.compile(standIn))
 print("X_INVITE scripts compile")
 return
end
local function swap(s,old,new)
 local a,b=s.Source:find(old,1,true)
 assert(a,"not found: "..old)
 s.Source=s.Source:sub(1,a-1)..new..s.Source:sub(b+1)
end
workspace:SetAttribute("LastBusTest",true)
workspace:SetAttribute("InviteInTests",true)
local cfg=game.ReplicatedStorage.Config
for k,v in {Intro=0,Modifier="None",TownEvents=false,Glimpses=0} do cfg:SetAttribute(k,v) end
local scripts=game.StarterPlayer.StarterPlayerScripts
local module=Instance.new("ModuleScript")
module.Name="StandIn"
module.Source=standIn
module.Parent=game.ReplicatedStorage
swap(scripts.Invite,'game:GetService("SocialService")','require(game:GetService("ReplicatedStorage"):WaitForChild("StandIn"))')
swap(scripts.Invite,"Players:GetFriendsAsync","Social:GetFriendsAsync")
swap(scripts.Invite,"PATIENCE=12,120,12","PATIENCE=1.6,2,1.5")
scripts.Invite.Source..="\nSocial.press=press\n"
swap(game.ServerScriptService.Invites,"WAIT=90","WAIT=5")
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="InviteTest"
local runner=Instance.new("Script")
runner.Name="InviteRunner"
runner.Source=server
runner.Parent=game.ServerScriptService
local observer=Instance.new("LocalScript")
observer.Name="InviteObserver"
observer.Source=client
observer.Parent=scripts
print("X_INVITE",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2,"x_invite"))
