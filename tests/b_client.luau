-- Agent B client test: a stub server (Rounds disabled) drives the contract signals/attributes and checks each client's state.
local test=game:GetService("StudioTestService")
local sss=game:GetService("ServerScriptService")
for _,s in sss:GetChildren() do
 if s:IsA("Script") and not ({Weather=true,Events=true,ChatRange=true,Terrain=true})[s.Name] then s.Enabled=false end
end
local tcsOk=pcall(function() game:GetService("TextChatService").ChatVersion=Enum.ChatVersion.TextChatService end)
print("TextChatService switch",tcsOk)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="ClientState"
local stub=Instance.new("Script",sss)
stub.Name="BStub"
stub.Source=[==[
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local Lighting=game:GetService("Lighting")
local night=game.ReplicatedStorage.Night
local signal=night.Signal
local town=workspace["Briar Glen"]
-- Terrain map: positions are relative to Marks.PlayerSpawn and stood on the ground (town + Terrain) by raycast.
local H=require(game.ServerScriptService:WaitForChild("Hook"))
H.waitTerrain(60)
local spawnMark=town:FindFirstChild("Marks") and town.Marks:FindFirstChild("PlayerSpawn")
local base=spawnMark and spawnMark.Position or Vector3.new(0,4,150)
local function at(dx,dz)
 local p=base+Vector3.new(dx,0,dz)
 local g=H.ground(Vector3.new(p.X,base.Y,p.Z),120,200)
 return CFrame.new(g and g+Vector3.new(0,3,0) or p)
end
local function farNav(d)
 local best,err=nil,math.huge
 for _,n in H.nav() do
  local e=math.abs(((n.Position-base)*Vector3.new(1,0,1)).Magnitude-d)
  if e<err then best,err=n,e end
 end
 return best and CFrame.new(best.Position) or at(-70,-296)
end
local now=function() return workspace:GetServerTimeNow() end
local checks={}
local done=false
local function finish(s) if done then return end done=true test:EndTest(table.concat(checks," | ").." >> "..tostring(s)) end
task.delay(210,function() finish("timeout") end)
local token=Instance.new("Part") token.Name="Presence" token.Anchored=true token.CanCollide=false token.Transparency=1
token.Size=Vector3.new(1,1,1) token.Position=Vector3.new(0,-500,0) token:SetAttribute("Mode","Quiet") token.Parent=workspace
local state={}
local received={}
game.ReplicatedStorage.ClientState.OnServerEvent:Connect(function(p,s) state[p]=s end)
signal.OnServerEvent:Connect(function(p,kind,a) table.insert(received,p.Name..":"..tostring(kind)..":"..tostring(a)) end)
local function waitFor(p,label,pred,t)
 local limit=os.clock()+(t or 6)
 while os.clock()<limit do
  local s=state[p]
  if s and pred(s) then table.insert(checks,label) return s end
  task.wait(.15)
 end
 local s=state[p] or {}
 local dump={}
 for k,v in s do table.insert(dump,k.."="..tostring(v)) end
 error(label.." failed for "..p.Name..": "..table.concat(dump,"; "),0)
end
local ok,err=pcall(function()
 Players.CharacterAutoLoads=false
 night:SetAttribute("Phase","Waiting")
 local t=os.clock()
 repeat task.wait(.2) until #Players:GetPlayers()>=2 or os.clock()-t>40
 local a,b=unpack(Players:GetPlayers())
 assert(a and b,"two clients")
 for i,p in {a,b} do
  p:SetAttribute("Status","Loading")
  p:LoadCharacter()
  p.Character:PivotTo(at(i*6,0))
 end
 for _,p in {a,b} do waitFor(p,"hud "..p.Name,function(s) return s.rendered end,25) end
 -- Night HUD, flashlight, pack.
 night:SetAttribute("Round",1) night:SetAttribute("Mode","Classic")
 night:SetAttribute("Power",0) night:SetAttribute("Need",2) night:SetAttribute("Ends",now()+600)
 for _,p in {a,b} do
  p:SetAttribute("Status","Playing") p:SetAttribute("Battery",100) p:SetAttribute("Torch","cfe3ff")
  p:SetAttribute("Keys","") p:SetAttribute("Noise",.5)
 end
 a:SetAttribute("Walkie",true)
 night:SetAttribute("Phase","Night")
 waitFor(a,"light on + torch color",function(s) return s.light and s.color=="cfe3ff" end)
 -- The how-to-win paper never opens by itself, only on demand.
 task.wait(1.5)
 assert(state[a].PaperOpen~=true and state[b].PaperOpen~=true,"paper opened by itself")
 game.ReplicatedStorage.ClientState:FireClient(a,"paper",true)
 waitFor(a,"how-to-win paper",function(s) return s.PaperOpen==true and tostring(s.PaperText or ""):find("HOW TO SURVIVE") ~= nil end)
 waitFor(a,"paper text fits",function(s) return typeof(s.PaperOverflow)=="number" and s.PaperOverflow<=0 end)
 game.ReplicatedStorage.ClientState:FireClient(a,"paper",false)
 waitFor(a,"paper put away",function(s) return s.PaperOpen~=true end)
 -- He breaks in: each kind throws its pieces near the frame and cleans up after itself.
 for _,kind in {"Glass","Wood"} do
  signal:FireAllClients("Breach",a.Character.HumanoidRootPart.CFrame*CFrame.new(0,2,-14),kind)
  waitFor(a,"breach "..kind,function(s) return s.breach==kind and s.pieces>=10 end,3)
  waitFor(a,"breach "..kind.." warns",function(s) return s.toast:find("RUN!",1,true) end,3)
  waitFor(a,"breach "..kind.." swept",function(s) return s.breach=="" end,9)
 end
 waitFor(a,"pack noise/walkie",function(s) return math.abs(s.noise-.5)<.01 and s.radio=="Walkie-talkie" and s.held=="No keys" end)
 waitFor(a,"buttons",function(s) return s.buttons=="Map,Light,Ping,Run" end)
 local sent=false
 for _,r in received do if r==a.Name..":Light:true" then sent=true end end
 assert(sent,"client did not FireServer Light true: "..table.concat(received,","))
 table.insert(checks,"Light sent")
 a:SetAttribute("Keys","Pharmacy,Church")
 waitFor(a,"keys",function(s) return s.held:find("Pharmacy") and s.held:find("Church") end)
 a:SetAttribute("Battery",10)
 waitFor(a,"battery bar",function(s) return math.abs(s.charge-.1)<.02 end)
 a:SetAttribute("LightOn",false) a:SetAttribute("Battery",0)
 waitFor(a,"obeys LightOn",function(s) return not s.light end)
 -- Minimap reveal + ping.
 local cab,far=nil,0
 for _,c in town.Cabinets:GetChildren() do local d=(c.Position-a.Character.HumanoidRootPart.Position).Magnitude if d>far then cab,far=c,d end end
 cab:SetAttribute("Mode","Ready")
 waitFor(a,"far cabinet hidden",function(s) return s.known[cab.Name]==false end)
 signal:FireAllClients("Ping",cab,b)
 waitFor(a,"ping marker + reveal",function(s) return s.pingBoard[cab.Name] and s.known[cab.Name]==true end)
 -- Hiding.
 local hides=town:FindFirstChild("Hides")
 local spot=hides and hides:FindFirstChildWhichIsA("BasePart",true)
 if not spot then
  spot=Instance.new("Part") spot.Name="Test closet" spot.Anchored=true spot.Size=Vector3.new(4,8,3)
  spot.CFrame=at(40,0) spot.Parent=workspace
  local v=Instance.new("Attachment") v.Name="View" v.CFrame=CFrame.new(0,2,0) v.Parent=spot
 end
 spot:SetAttribute("TestSpot",true)
 a:SetAttribute("Hiding",true)
 signal:FireClient(a,"Hide",spot)
 waitFor(a,"hidden view + muffle",function(s) return s.hiding and s.muffled and s.view<1.5 and s.buttons=="Leave" end)
 token:SetAttribute("Mode","Hunt") token.Position=spot.Position+Vector3.new(10,0,0)
 waitFor(a,"heartbeat rises near",function(s) return s.heartbeat>.3 end)
 token:SetAttribute("Mode","Quiet") token.Position=Vector3.new(0,-500,0)
 a:SetAttribute("Hiding",false)
 signal:FireClient(a,"Unhide")
 waitFor(a,"unhide restores",function(s) return not s.hiding and not s.muffled and s.camType=="Custom" end)
 -- Capture feedback.
 local ra=a.Character.HumanoidRootPart
 signal:FireClient(b,"Caught")
 signal:FireAllClients("Captured",b,ra.Position+Vector3.new(20,0,0))
 waitFor(b,"victim fade",function(s) return s.fade<.9 end,3)
 waitFor(a,"nearby capture toast",function(s) return s.toast:find(b.DisplayName.." was taken nearby",1,true) end,3)
 -- Blackout (Hunter mode power): survivors get a toast and their flashlight cuts out.
 signal:FireAllClients("Blackout",ra.Position+Vector3.new(80,0,0))
 waitFor(a,"blackout toast + torch out",function(s) return s.toast:find("lights die",1,true) and not s.light end,3)
 -- Town events.
 night:SetAttribute("EventTest","Phone")
 waitFor(a,"town event heard",function(s) return s.lastEvent=="Phone" end)
 assert(typeof(night:GetAttribute("LurePos"))=="Vector3" and now()-night:GetAttribute("LureTime")<5,"lure attrs")
 table.insert(checks,"lure attrs")
 b.Character:PivotTo(farNav(304))
 local before={}
 for _,o in town:GetDescendants() do if o:IsA("PointLight") then before[o]=o.Enabled end end
 night:SetAttribute("EventTest","Lamp")
 task.wait(1.2)
 local off=0
 for o,e in before do if e and not o.Enabled then off+=1 end end
 assert(night:GetAttribute("LastEvent")~="Lamp" or off>=1,"lamp snapped")
 table.insert(checks,"event "..tostring(night:GetAttribute("LastEvent")).." lights off "..off)
 -- Hunter mode.
 night:SetAttribute("Mode","Hunter")
 a:SetAttribute("Role","Keeper") b:SetAttribute("Role","Survivor") b:SetAttribute("Revealed",true)
 a:SetAttribute("BlackoutAt",now()+20)
 waitFor(a,"keeper hud + vision + reveal",function(s) return s.keeper and s.highlight and not s.light and s.buttons=="Map,Run,Strike,Blackout,Call" end)
 waitFor(b,"survivor sees no reveal",function(s) return not s.highlight and not s.keeper end)
 b:SetAttribute("Revealed",false)
 waitFor(a,"reveal cleared",function(s) return not s.highlight end)
 -- The Night Caller player only sees survivors within Reveal.See studs, unless they are Revealed or Sensed.
 b.Character:PivotTo(a.Character:GetPivot()*CFrame.new(0,0,-60))
 waitFor(a,"far survivor unseen",function(s) return s.unseen==1 and s.cloaked end)
 b:SetAttribute("Sensed",true)
 waitFor(a,"sensed survivor shows",function(s) return s.unseen==0 and not s.cloaked and s.highlight end)
 b:SetAttribute("Sensed",false)
 waitFor(a,"unseen again",function(s) return s.unseen==1 and s.cloaked end)
 b.Character:PivotTo(a.Character:GetPivot()*CFrame.new(0,0,-12))
 waitFor(a,"close survivor seen",function(s) return s.unseen==0 and not s.cloaked end)
 night:SetAttribute("Mode","Classic") a:SetAttribute("Role","Survivor")
 -- Spectate.
 a:SetAttribute("Status","Out")
 b.Character:PivotTo(at(10,0))
 waitFor(a,"spectate label",function(s) return s.goal:find("Watching",1,true) and s.goal:find(b.DisplayName,1,true) and s.buttons=="Prev,Next,Fly" end)
 -- Weather (server + client).
 local mist=Lighting:FindFirstChildOfClass("Atmosphere")
 local sky=Lighting:FindFirstChildOfClass("Sky")
 night:SetAttribute("WeatherNext","Clear") night:SetAttribute("Phase","Starting")
 task.wait(.3)
 local d0,m0=mist.Density,sky.MoonAngularSize
 night:SetAttribute("Phase","Night")
 task.wait(.2)
 night:SetAttribute("WeatherNext","Rain") night:SetAttribute("Phase","Starting")
 task.wait(.3)
 assert(night:GetAttribute("Weather")=="Rain" and mist.Density>d0,"rain lighting")
 night:SetAttribute("Phase","Night")
 waitFor(a,"rain particles",function(s) return s.rain end)
 night:SetAttribute("Phase","Results") task.wait(.1)
 night:SetAttribute("WeatherNext","FullMoon") night:SetAttribute("Phase","Starting")
 task.wait(.3)
 assert(night:GetAttribute("Weather")=="FullMoon" and sky.MoonAngularSize>m0*1.2 and math.abs(mist.Density-(d0-.07))<.001,"full moon "..tostring(night:GetAttribute("Weather")).." moon "..sky.MoonAngularSize.."/"..m0.." density "..mist.Density.."/"..d0)
 night:SetAttribute("Phase","Results") task.wait(.1)
 night:SetAttribute("WeatherNext","Clear") night:SetAttribute("Phase","Starting")
 task.wait(.3)
 assert(math.abs(mist.Density-d0)<.001 and sky.MoonAngularSize==m0,"weather restore")
 table.insert(checks,"weather rain/moon/restore")
 local lampsBack=true
 for o,e in before do if o.Parent and o.Enabled~=e and o.Parent.Parent~=town.Grid then lampsBack=false end end
 assert(lampsBack,"porch lights restored after night")
 table.insert(checks,"lights restored")
 -- Proximity chat rule.
 local check=game.ServerScriptService.ChatRange.Check
 night:SetAttribute("Phase","Night")
 a:SetAttribute("Status","Playing") b:SetAttribute("Status","Playing")
 a.Character:PivotTo(at(0,0)) b.Character:PivotTo(at(0,(game.ReplicatedStorage.Config and require(game.ReplicatedStorage.Config).ChatRange or 60)+30))
 task.wait(.2)
 a:SetAttribute("Walkie",false)
 assert(check:Invoke(a,b)==false,"far players hear each other")
 a:SetAttribute("Walkie",true) b:SetAttribute("Walkie",true)
 assert(check:Invoke(a,b)==true,"walkie")
 a:SetAttribute("Walkie",false)
 b.Character:PivotTo(at(10,0))
 task.wait(.2)
 assert(check:Invoke(a,b)==true,"near")
 a:SetAttribute("Status","Out")
 assert(check:Invoke(a,b)==false and check:Invoke(b,a)==true,"spectator isolation")
 night:SetAttribute("Phase","Lobby")
 assert(check:Invoke(a,b)==true,"lobby open chat")
 table.insert(checks,"chat range rules ("..tostring(game:GetService("TextChatService").ChatVersion)..")")
 if game:GetService("TextChatService").ChatVersion==Enum.ChatVersion.TextChatService then
  -- Real TextChatService pipeline: the callback must be consulted with the right verdicts. Receipt on the other
  -- client is asserted only if a lobby control message gets through (local Studio test servers may not deliver).
  local cr=game.ServerScriptService.ChatRange
  local function say(text,want)
   cr:SetAttribute("Last",nil)
   game.ReplicatedStorage.ClientState:FireClient(a,"say",text)
   local t=os.clock()
   repeat task.wait(.2) until cr:GetAttribute("Last") or os.clock()-t>8
   local last=tostring(cr:GetAttribute("Last"))
   assert(last==a.Name..">"..b.Name.."="..tostring(want),text.." verdict "..last)
  end
  a:SetAttribute("Walkie",false) b:SetAttribute("Walkie",false)
  say("lobbymsg",true)
  task.wait(2)
  local delivers=state[b].got:find("lobbymsg",1,true)~=nil
  night:SetAttribute("Phase","Night")
  a:SetAttribute("Status","Playing") b:SetAttribute("Status","Playing")
  b.Character:PivotTo(at(0,180))
  task.wait(.3)
  say("farmsg",false)
  b.Character:PivotTo(at(10,0))
  task.wait(.3)
  say("nearmsg",true)
  if delivers then
   waitFor(b,"near message received",function(s) return s.got:find("nearmsg",1,true) end,8)
   assert(not state[b].got:find("farmsg",1,true),"far message received")
  end
  table.insert(checks,"TextChatService verdicts far=false near=true"..(delivers and ", receipt verified" or ", receipt not observable in local test"))
  night:SetAttribute("Phase","Lobby")
 end
 -- Lobby UI.
 a:SetAttribute("Status","Waiting") b:SetAttribute("Status","Waiting")
 a:SetAttribute("TotalEscapes",1)
 waitFor(a,"lobby panel",function(s) return s.lobby and not s.title and s.walkIn and s.hunterGrey and s.swatches=="Warm,Moon,Escape 3 times,Escape 6 times,Escape 10 times" end)
 for _,p in {a,b} do
  local s=state[p]
  table.insert(checks,p.Name.." errors["..s.errors.."]")
  assert(s.errors=="","client errors")
 end
end)
finish(ok and "OK" or err)
]==]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[==[
local me=game.Players.LocalPlayer
local issues={}
game:GetService("LogService").MessageOut:Connect(function(line,kind)
 if kind==Enum.MessageType.MessageError and not line:find("CoreGui",1,true) and not line:find("[Roblox]",1,true) and #issues<4 then table.insert(issues,line) end
end)
local got={}
local tcs=game:GetService("TextChatService")
tcs.MessageReceived:Connect(function(m) table.insert(got,m.Text) end)
game.ReplicatedStorage.ClientState.OnClientEvent:Connect(function(kind,text)
 if kind=="paper" then me.PlayerGui.LastBus.Paper:Fire(text) end
 if kind=="say" then pcall(function() tcs:WaitForChild("TextChannels"):WaitForChild("RBXGeneral"):SendAsync(text) end) end
end)
local town=workspace:WaitForChild("Briar Glen")
-- One report per 0.2 s. Wrapped in pcall: a model still streaming in (Cabinets, Rain cloud) must not stop reporting for good.
local function report()
 local _=0
 local gui=me.PlayerGui:FindFirstChild("LastBus")
 local lobby=me.PlayerGui:FindFirstChild("LastBusLobby")
 local s={rendered=gui and gui:GetAttribute("Rendered")==true,errors=table.concat(issues," / "),got=table.concat(got,",")}
 if gui then
  for _,k in {"Hiding","LightEnabled","LightColor","Muffled","KeeperVision","Toast","Goal","Held","Radio","Noise","Charge","Buttons","LastTownEvent","PaperOpen","PaperText","PaperOverflow"} do s[k]=gui:GetAttribute(k) end
  s.hiding=s.Hiding s.light=s.LightEnabled s.color=s.LightColor and s.LightColor:lower() s.muffled=s.Muffled s.keeper=s.KeeperVision s.toast=s.Toast or ""
  s.goal=s.Goal or "" s.held=s.Held or "" s.radio=s.Radio or "" s.noise=s.Noise or -1 s.charge=s.Charge or -1 s.buttons=s.Buttons or "" s.lastEvent=s.LastTownEvent
  s.fade=gui.Parent.LastBusFX.Fade.BackgroundTransparency
  s.title=gui.Root.Title.Visible
 end
 local cam=workspace.CurrentCamera
 s.camType=cam.CameraType.Name
 local view=nil
 for _,o in workspace:GetDescendants() do if o.Name=="View" and o:IsA("Attachment") and o.Parent:GetAttribute("TestSpot") then view=o end end
 s.view=view and (cam.CFrame.Position-view.WorldPosition).Magnitude or 999
 local hb=game.SoundService:FindFirstChild("Heartbeat")
 s.heartbeat=hb and hb.Volume or 0
 s.known,s.pingBoard={}, {}
 local map=gui and gui.Root:FindFirstChild("Map")
 for _,c in town.Cabinets:GetChildren() do s.pingBoard[c.Name]=c:FindFirstChild("Ping")~=nil end
 local kn=gui and gui:GetAttribute("Known") or ""
 for _,c in town.Cabinets:GetChildren() do s.known[c.Name]=kn:find(","..c.Name..",",1,true)~=nil end
 local debris=workspace:FindFirstChild("Breach")
 local burst=debris and debris:FindFirstChildOfClass("Model")
 s.breach=debris and debris:GetAttribute("Kind") or ""
 s.pieces=burst and #burst:GetChildren() or 0
 s.highlight=false
 for _,p in game.Players:GetPlayers() do if p~=me and p.Character and p.Character:FindFirstChild("Revealed") then s.highlight=true end end
 s.unseen=gui and gui:GetAttribute("Unseen") or -1
 s.cloaked=false
 for _,p in game.Players:GetPlayers() do
  local head=p~=me and p.Character and p.Character:FindFirstChild("Head")
  if head and head.LocalTransparencyModifier>=1 then s.cloaked=true end
 end
 s.rain=workspace:FindFirstChild("Rain cloud") and workspace["Rain cloud"].Rain.Enabled or false
 if lobby then
  s.lobby=lobby.Enabled
  local card=lobby.Root.Lobby
  for _,o in card:GetChildren() do
   if o.Name=="StartRound" then s.walkIn=o.Text=="Find a circle" end
   if o:IsA("TextButton") and o.Text=="Hunter" then s.hunterGrey=o.TextColor3:ToHex():lower()=="5c6b70" end
  end
  local sw={}
  for _,o in card:GetChildren() do if o:IsA("TextButton") and o:FindFirstChild("Chip") then table.insert(sw,{o.Position.X.Offset,(o.Text:gsub("^%s+",""))}) end end
  table.sort(sw,function(x,y) return x[1]<y[1] end)
  local names={} for _,x in sw do table.insert(names,x[2]) end
  s.swatches=table.concat(names,",")
 end
 game.ReplicatedStorage.ClientState:FireServer(s)
end
local lastErr=""
while task.wait(.2) do
 local ok,err=pcall(report)
 if not ok and tostring(err)~=lastErr then lastErr=tostring(err) print("b_client reporter retry: "..lastErr) end
end
]==]
print("B_CLIENT",test:ExecuteMultiplayerTestAsync(2,"Briar Glen"))
