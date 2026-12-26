-- Two Studio clients. Invoke the same server handlers as the physical annex prompts,
-- then send votes and invitations over the actual remotes. Never auto-board via Hook.startRound.
local server=[=[
local test=game:GetService("StudioTestService")
local players=game:GetService("Players")
local H=require(game.ServerScriptService.Hook)
local report=game.ReplicatedStorage.DepotReport
local states,notes,done,stage={},{},false,"loading"
local function finish(msg)
 if done then return end
 done=true
 test:EndTest(table.concat(notes," | ").." >> "..msg)
end
task.delay(190,function() finish("FAIL timeout at "..stage) end)
report.OnServerEvent:Connect(function(p,s) states[p]=s end)
local function waitFor(what,check,seconds)
 stage=what
 local untilTime=os.clock()+(seconds or 7)
 repeat
  if check() then return end
  task.wait(.06)
 until os.clock()>untilTime
 local details={}
 for p,s in states do
  table.insert(details,p.Name.." "..game:GetService("HttpService"):JSONEncode(s))
 end
 error(what.." "..table.concat(details," / "),2)
end
local ok,err=pcall(function()
 waitFor("depot startup",function()
  return H.ready and H.concourse and #players:GetPlayers()==2 and H.night:GetAttribute("Phase")=="Lobby"
 end,60)
 local a,b=unpack(players:GetPlayers())
 local night,annex=H.night,H.town.Lobby.Annex
 local pad=H.town.Lobby.Bays["1"]
 local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
 local function move(p,pos,anchor)
  local r=root(p)
  r.Anchored=anchor or false
  if not anchor then r:SetNetworkOwner(nil) end
  r.CFrame=CFrame.new(pos)
  r.AssemblyLinearVelocity=Vector3.zero
 end
 local function station(p,id)
  local part=annex[id]
  local dir=id=="TrainVault" and Vector3.zAxis or part.CFrame.LookVector
  local pos=part.Position+dir*3.5
  move(p,Vector3.new(pos.X,annex.TrainLand.Position.Y+3,pos.Z))
  task.wait(.26)
  assert(part.Use.Enabled,id.." prompt disabled")
  H.concourse.use(p,part)
  if id~="Vending" and id~="TrainVault" then
   waitFor(id.." panel",function()
    local s=states[p]
    return s.open==id and s.visible and not s.lobby and not s.prompts
   end)
  end
 end
 local function close(p)
  report:FireClient(p,"Key","E")
  waitFor("station cleanup",function()
   local s=states[p]
   return s.open=="" and not s.visible and s.lobby and s.prompts and not s.lamp
  end)
 end
 local function send(p,kind,target)
  task.wait(.21)
  report:FireClient(p,"Action",kind,target)
 end
 local function inside(p,x) move(p,pad.Position+Vector3.new(x,3,0),true) end
 local function outside(p) move(p,H.town.Lobby.Floor.Position+Vector3.new(0,3.25,4),true) end
 local function waiting()
  task.wait(.55)
  assert(night:GetAttribute("Phase")=="Lobby" and not H.active() and not a:GetAttribute("Departing") and not b:GetAttribute("Departing"),"unrequested launch")
 end
 for _,p in {a,b} do
  waitFor("clients ready",function() return p:GetAttribute("InDepot") and root(p) and states[p] and states[p].lobby end,42)
 end
 assert(H.waitTerrain(45))
 waiting()
 H.concourse.use(a,annex.Vending)
 assert(not a:GetAttribute("DepotDrink"),"vending works across depot")
 station(a,"Vending")
 assert(a:GetAttribute("DepotDrink") and not b:GetAttribute("DepotDrink"),"private drink")
 local visitor=H.concourse.sighting()
 assert(visitor.Parent==annex and (visitor:GetPivot().Position-annex.WindowWatch.Position).Magnitude<.1,"visitor position")
 for _,part in visitor:GetDescendants() do
  if part:IsA("BasePart") then assert(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch,"visitor collision") end
 end
 station(a,"Arcade")
 report:FireClient(a,"Key","Space")
 report:FireClient(a,"Key","Left")
 waitFor("arcade steering",function() return states[a].steered end)
 close(a)
 station(a,"TrainGear")
 report:FireClient(a,"Key","F")
 report:FireClient(a,"Key","R")
 waitFor("equipment drill",function() return states[a].lights end)
 close(a)
 station(a,"TrainHide")
 assert(root(a).Anchored and not annex.TrainHide.Use.Enabled and a:GetAttribute("Training")=="Hide","hide")
 close(a)
 assert(not root(a).Anchored and annex.TrainHide.Use.Enabled and not a:GetAttribute("Training"),"exit hiding")
 station(a,"TrainVault")
 assert(((root(a).Position-annex.TrainLand.Position)*Vector3.new(1,0,1)).Magnitude<1 and not root(a).Anchored and not a:GetAttribute("Training"),"vault")
 waitFor("visitor left",function() return visitor.Parent==nil end)
 table.insert(notes,"vending, visitor, arcade, lights, locker, vault")
 station(a,"Ballot")
 send(a,"Map","Bad map")
 task.wait(.3)
 assert(a:GetAttribute("MapVote")==nil,"invalid map")
 send(a,"Map","Floodplain")
 waitFor("map vote",function() return a:GetAttribute("MapVote")=="Floodplain" and states[a].voted end)
 close(a)
 station(a,"Party")
 send(a,"Create")
 waitFor("private party",function() return a:GetAttribute("PartyHostId")==a.UserId and states[a].inviting end)
 close(a)
 inside(a,-1.2)
 waitFor("private circle",function() return pad:GetAttribute("HostId")==a.UserId and pad:GetAttribute("Private") end)
 inside(b,1.2)
 waitFor("outsider refused",function() return b:GetAttribute("BayBlocked")=="Private party" and not b:GetAttribute("Bay") end)
 outside(b)
 waitFor("cleared blocked state",function() return not b:GetAttribute("BayBlocked") end)
 send(a,"Invite",b)
 waitFor("invite",function() return b:GetAttribute("PartyInvite")==a.UserId end)
 report:FireClient(b,"Panel","Party")
 waitFor("accept button",function() return states[b].accept end)
 send(b,"Accept",a)
 waitFor("joined outside",function() return b:GetAttribute("PartyHostId")==a.UserId and pad:GetAttribute("PartyMissing")==1 and not b:GetAttribute("Bay") end)
 close(b)
 H.remote(a,"StartRound","1")
 waiting()
 send(b,"Map","Quarantine")
 waitFor("guest vote",function() return b:GetAttribute("MapVote")=="Quarantine" end)
 inside(b,1.2)
 waitFor("tied vote follows first rider",function()
  return pad:GetAttribute("Count")==2 and pad:GetAttribute("MapVotes2")==1 and pad:GetAttribute("MapVotes3")==1
   and pad:GetAttribute("Map")=="Floodplain" and states[a].start=="Start round" and states[b].start=="Waiting for host"
 end)
 H.remote(b,"StartRound","1")
 waiting()
 outside(a)
 waitFor("private host leaves circle",function() return pad:GetAttribute("Count")==0 and not b:GetAttribute("Bay") end)
 inside(b,1.2)
 waitFor("guest cannot host",function() return b:GetAttribute("BayBlocked")=="Follow your party host" end)
 inside(a,-1.2)
 waitFor("both walked in",function() return pad:GetAttribute("Count")==2 and pad:GetAttribute("HostId")==a.UserId end)
 waiting()
 table.insert(notes,"private party, invite, tie, host and guest gates, no auto-start")
 H.remote(a,"StartRound","1")
 waitFor("night",function() return H.active() and H.playRoot(a) and H.playRoot(b) end,40)
 assert(night:GetAttribute("Map")=="Floodplain" and night:GetAttribute("Roster")==2,"wrong roster or map")
 for _,p in {a,b} do assert(p:GetAttribute("BoardingMap")=="Floodplain" and not p:GetAttribute("Bay"),"boarding map") end
 local e=H.crew[a]
 assert(a:GetAttribute("DepotDrink"),"drink lost in transit")
 e.energy=15
 a:SetAttribute("Energy",15)
 waitFor("one refill",function() return e.energy>90 and not a:GetAttribute("DepotDrink") end)
 e.energy=15
 a:SetAttribute("Energy",15)
 task.wait(.5)
 assert(e.energy<50,"second refill")
 table.insert(notes,"host launch, chosen map, one refill")
end)
finish(ok and "OK" or "FAIL "..tostring(err))
]=]

local client=[=[
local me=game.Players.LocalPlayer
local report=game.ReplicatedStorage:WaitForChild("DepotReport")
local phase="waiting for Concourse"
local lastError
game:GetService("LogService").MessageOut:Connect(function(message,kind)
 if kind==Enum.MessageType.MessageError and (message:find("Concourse") or message:find("Depot") or message:find("Lobby")) then
  lastError=message:sub(1,240)
 end
end)
task.spawn(function()
 while phase do
  report:FireServer({startup=phase,err=lastError})
  task.wait(.5)
 end
end)
local remote=game.ReplicatedStorage:WaitForChild("Night"):WaitForChild("Concourse")
local gui=me:WaitForChild("PlayerGui")
phase="waiting for station GUI"
local station=gui:WaitForChild("Concourse")
phase="waiting for station keys"
local key=station:WaitForChild("TestKey")
phase="waiting for lobby"
local lobby=gui:WaitForChild("LastBusLobby")
local page=station:WaitForChild("Frame"):WaitForChild("Station")
local main=lobby:WaitForChild("Root"):WaitForChild("Lobby"):WaitForChild("StartRound")
phase=nil
report.OnClientEvent:Connect(function(mode,value,arg)
 if mode=="Key" then key:Fire(Enum.KeyCode[value])
 elseif mode=="Action" then remote:FireServer(value,arg)
 elseif mode=="Panel" then station.Open:Fire(value) end
end)
local steered=false
while task.wait(.09) do
 local lamp=workspace.Terrain:FindFirstChild("PracticeLamp")
 local state={open=me:GetAttribute("ConcourseOpen") or "",visible=page.Visible,
  prompts=game:GetService("ProximityPromptService").Enabled,lamp=lamp~=nil,
  lobby=lobby.Enabled and lobby:GetAttribute("Rendered")==true and lobby.Root.Visible,
  start=main.Text,err=lastError}
 if lamp then state.lights=lamp.SpotLight.Enabled and lamp.PointLight.Enabled end
 for _,v in page:GetDescendants() do
  if v:IsA("TextButton") then
   if v.Name=="Floodplain" and v.Text:find("✓",1,true) then state.voted=true end
   if v.Text:find("Invite  @",1,true) then state.inviting=true end
   if v.Text=="Accept" then state.accept=true end
  elseif v:IsA("TextLabel") and v.Text=="07" and v.Parent.Position.X.Offset==20 then steered=true end
 end
 state.steered=steered
 report:FireServer(state)
end
]=]
-- Inject a keyboard bridge only into the Studio test copy.
local bridge=[=[
new("BindableEvent",gui,{Name="TestKey"}).Event:Connect(function(key)
 keys("DepotStation",Enum.UserInputState.Begin,{KeyCode=key})
end)
]=]
if not game then
 local luau=require("@lune/luau")
 local fs=require("@lune/fs")
 local rb=require("@lune/roblox")
 local C,V=rb.CFrame.new,rb.Vector3.new
 assert(luau.compile(client) and luau.compile(server) and luau.compile(fs.readFile("src/client/Concourse.client.luau").."\n"..bridge))
 local function object(data)
  function data:GetAttribute(k) return self[k] end
  function data:SetAttribute(k,v) self[k]=v end
  return data
 end
 local function bay(id,x)
  return object({Name=id,Position=V(x,0,0),CFrame=C(x,0,0)*rb.CFrame.Angles(0,0,math.pi/2),Size=V(.04,8.4,8.4),Board={Lettering={Type={}}}})
 end
 local first,second=bay("1",0),bay("2",12)
 local lobby={Bays={GetChildren=function() return {first,second} end},Floor={CFrame=C(6,0,6),Size=V(48,.3,26)}}
 local players={PlayerRemoving={Connect=function() end}}
 local function rider(i)
  local ch={Parent=true,HumanoidRootPart={Position=V(0,3,8)}}
  function ch:FindFirstChild(k) return self[k] end
  function ch:FindFirstChildOfClass() return {Health=100} end
  function ch:PivotTo(cf) self.HumanoidRootPart.Position=cf.Position end
  return object({UserId=i,Name="Rider"..i,DisplayName="Rider"..i,InDepot=true,Parent=players,Character=ch,
   IsA=function(_,class) return class=="Player" end})
 end
 local a,b,c=rider(1),rider(2),rider(3)
 local storage={Night=object({}),Config={Cap=3,HunterMinPlayers=3},DepotMaps=require("../src/shared/DepotMaps")}
 local modules={}
 local env={workspace={["Briar Glen"]={Lobby=lobby}},script={Parent=modules},
  game={ReplicatedStorage=storage,GetService=function() return players end},CFrame=rb.CFrame,
  typeof=function(v) return type(v)=="table" and v.UserId and "Instance" or type(v) end,
  task={delay=function() end},require=function(x) return x end}
 local function load(name)
  return luau.load(fs.readFile("src/server/"..name..".luau"),{environment=env,injectGlobals=true})()
 end
 modules.Depot=load("Depot")
 local d,parties=modules.Depot,load("DepotParties")
 local function update(x,y,z)
  for p,v in {[a]=x,[b]=y,[c]=z} do p.Character.HumanoidRootPart.Position=V(v,3,0) end
  d.update({a,b,c})
 end
 parties.action(a,"Create")
 update(0,0,12)
 assert(first.Count==1 and first.Private and b.BayBlocked=="Private party" and second.HostId==3)
 update(0,6,12)
 parties.action(a,"Invite",b)
 parties.action(b,"Accept",a)
 update(0,6,12)
 assert(first.PartyMissing==1 and not d.board(a,"1"))
 a.MapVote,b.MapVote="Floodplain","Quarantine"
 update(0,0,12)
 assert(first.Count==2 and first.Map=="Floodplain" and not d.board(b,"1"))
 update(6,0,12)
 assert(first.Count==0 and not b.Bay)
 update(0,0,12)
 local group=d.board(a,"1")
 assert(#group==2 and b.BoardingMap=="Floodplain" and c.Bay=="2")
 parties.action(a,"Leave")
 assert(not a.PartyHostId and not b.PartyHostId)
 update(0,0,0)
 assert(first.Count==3 and first.Map=="Floodplain")
 update(6,0,0)
 assert(first.HostId==2 and first.Map=="Quarantine")
 print("X_LOBBY embedded scripts compile; private and public circles, vote tie, handoff, host launch pass")
 return
end
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
for key,value in {Intro=0,Modifier="None",Difficulty="Normal",TownEvents=false,Glimpses=0} do cfg:SetAttribute(key,value) end
local scripts=game.StarterPlayer.StarterPlayerScripts
scripts.Concourse.Source=scripts.Concourse.Source.."\n"..bridge
Instance.new("RemoteEvent",game.ReplicatedStorage).Name="DepotReport"
local runner=Instance.new("Script")
runner.Name="DepotRunner"
runner.Source=server
runner.Parent=game.ServerScriptService
local observer=Instance.new("LocalScript")
observer.Name="DepotObserver"
observer.Source=client
observer.Parent=scripts
print("X_LOBBY",game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2,"x_lobby"))
