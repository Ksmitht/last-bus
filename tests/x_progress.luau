-- Lune checks the unlock rules. Studio runs two clients through the same bus ride
-- with different circuits, a private store, and the real interaction handlers.
if not game then
 local R=require("../src/shared/Rewards")
 assert(R.week(3)+1==R.week(4) and R.week(4)==R.week(10) and R.week(11)==R.week(4)+1)
 local function pay(r,w,outcome,caught,t,sprinted,ending)
  return R.night(r,R.describe({outcome=outcome,caught=caught,survived=t},{day=20000,week=w,sprinted=sprinted,ending=ending}))
 end
 local seen={}
 for w=3000,3002 do
  local item=R.contract(w).Item
  assert(not seen[item])
  seen[item]=true
  local r=R.normal({Tickets=8000,XP=70000})
  assert(not R.buy(r,item))
  assert(not pay(r,w,"Escaped",0,359,false,"Escape").weekly)
  r.Weekly=w
  assert(not pay(r,w,"Taken",0,189,false,"Release").weekly and not r.Archive.Release)
  assert(not pay(r,w,"Escaped",1,481,true,"Escape").weekly and not r.Owned[item])
  assert(not pay(r,w+1,"Escaped",0,322,false,"Escape").weekly)
  local report=pay(r,w,"Escaped",0,480,false,"Truth")
  assert(report.weekly==R.ItemById[item].Name and r.Completed==w and r.Owned[item])
  assert(not pay(r,w,"Escaped",0,340,false,"Release").weekly)
  assert(R.titleOpen(r,"Witness") and r.Archive.Truth and r.Archive.Escape and r.Archive.Release)
  local slot=R.ItemById[item].Slot
  assert(R.equip(r,slot,item))
  assert(not R.emote(r,"Salute") and not R.emote(r,"Shiver") and not R.emote(r,"fake"))
  for i=1,6 do r.Archive["Tape"..i]=true assert(R.tapes(r.Archive)==i) end
  assert(R.emote(r,"Shiver"))
  local balance=r.Tickets
  for i=1,3 do
   r.XP=60000
   assert(not R.prestige(r,i) and R.prestige(r,i-1) and not R.prestige(r,i-1))
   r=R.normal(r)
   assert(r.Tickets==balance and r.XP==0 and R.style(r,slot)==4 and R.tapes(r.Archive)==6)
   assert(R.emote(r,"Salute") and R.titleOpen(r,"Legend") and R.titleOpen(r,"Dispatcher") and R.titleOpen(r,"Guardian")==(i>=3))
  end
 end
 print("PASS: three weekly contracts, endings, journal, cosmetic unlocks and prestige")
 return
end
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local storage=game.ReplicatedStorage
for k,v in {Intro=0,Climax=14,Results=12,TownEvents=false,Glimpses=0,Modifier="None"} do storage.Config:SetAttribute(k,v) end
local remote=Instance.new("RemoteEvent")
remote.Name="ArchiveReport"
remote.Parent=storage
local client=Instance.new("LocalScript")
client.Source=[=[
local storage=game.ReplicatedStorage
local me=game.Players.LocalPlayer
local remote=storage:WaitForChild("ArchiveReport")
local seen={}
local log=game:GetService("LogService")
local function record(m,t)
 if t==Enum.MessageType.MessageError and (m:find("Gestures") or m:find("Rewards") or m:find("BusRide") or m:find("Nightfall") or m:find("TapeDeck")) then seen.err=seen.err or m end
 if t==Enum.MessageType.MessageWarning and m:find("Last Bus film",1,true) then seen.err=seen.err or m end
end
log.MessageOut:Connect(record)
for _,entry in log:GetLogHistory() do record(entry.message,entry.messageType) end
local gui=me:WaitForChild("PlayerGui")
local rewards=gui:WaitForChild("LastBusRewards")
remote.OnClientEvent:Connect(function(name)
 if name~="Replay" then rewards.Show:Fire(name) return end
 local play=require(script.Parent.TapeDeck)
 local book=rewards.Root.Book
 for i,tape in require(storage.Rewards).Tapes do
  local done
  done=play(book,i,tape,function() done() end)
  task.wait(.1)
  local recording=book.Recording
  assert(recording.Footage.CurrentCamera and recording.Footage:FindFirstChild(tape[1]),"missing room "..tape[1])
  assert(recording.Transcript.Text==tape[3],"wrong transcript")
  done()
  assert(not book:FindFirstChild("Recording"),"recording not cleared")
 end
 seen.played=true
end)
while task.wait(.12) do
 local page=rewards.Root.Book.JournalPage
 if me:GetAttribute("BusFilm")=="Outro" and gui:FindFirstChild("BusFilm") then
  seen.ending=me:GetAttribute("BusEnding")
  seen.caption=gui.BusFilm.Line.Text
 end
 seen.open=rewards:GetAttribute("Open")
 seen.tape=page.Tape1.Body.Text
 seen.ready=rewards:GetAttribute("Rendered")
 seen.gesture=seen.gesture or gui:FindFirstChild("DepotGesture")~=nil
 seen.film=me:GetAttribute("BusFilm")
 seen.hud=gui:FindFirstChild("LastBus")~=nil
 seen.status=me:GetAttribute("Status")
 seen.phase=storage.Night:GetAttribute("Phase")
 seen.choice=me:GetAttribute("ArchiveEnding")
 seen.outcome=me:GetAttribute("BusOutcome")
 seen.rendered=me:GetAttribute("BusEnding")
 remote:FireServer(seen)
end
]=]
client.Parent=game.StarterPlayer.StarterPlayerScripts
local runner=Instance.new("Script")
runner.Source=[=[
local test=game:GetService("StudioTestService")
local H=require(game.ServerScriptService.Hook)
local report=game.ReplicatedStorage.ArchiveReport
local Players=game.Players
local seen,checks={},{}
local finished
local function finish(text)
 if finished then return end
 finished=true
 test:EndTest(table.concat(checks," | ").." >> "..text)
end
local function waitFor(name,fn,limit)
 local ends=os.clock()+(limit or 10)
 repeat task.wait(.1) if fn() then return end until os.clock()>ends
 local details={}
 for p,state in seen do table.insert(details,p.Name.." "..game.HttpService:JSONEncode(state)) end
 error("timed out waiting for "..name.." in "..tostring(H.night and H.night:GetAttribute("Phase")).." / "..table.concat(details," / "),0)
end
task.delay(190,function() finish("timeout") end)
report.OnServerEvent:Connect(function(p,state) seen[p]=state end)
local ok,err=pcall(function()
 waitFor("hook",function() return H.ready and H.Rewards end,30)
 local night,P,R=H.night,H.Progress,H.Rewards
 local data={}
 P.store={GetAsync=function(_,k) return data[k] end,UpdateAsync=function(_,k,f) data[k]=f(data[k]) or data[k] return data[k] end}
 waitFor("two clients",function()
  local all=Players:GetPlayers()
  for _,p in all do if not (seen[p] and seen[p].ready and p:GetAttribute("InDepot")) then return false end end
  return #all==2
 end,80)
 local a,b=unpack(Players:GetPlayers())
 local T=H.town.Lobby.Trophy
 assert(T.PrimaryPart.Use and T.PrimaryPart.Use.Enabled,"trophy")
 local cups={}
 for _,o in T:GetDescendants() do if o.Name=="Award" then cups[o:GetAttribute("Index")]=true end end
 assert(#cups==10,"award display")
 for _,p in {a,b} do
  data["p_"..p.UserId]={Rewards={Tickets=120,XP=60000}}
  P.setting(p,"Brightness",.372)
  P.save(p)
  assert(p:GetAttribute("SurvivorLevel")==50,"mock store")
 end
 assert(R.request(a,"Prestige",0) and a:GetAttribute("Prestige")==1 and a:GetAttribute("SurvivorLevel")==1,"prestige")
 task.wait(.35)
 assert(R.request(a,"Gesture","Salute") and not R.request(b,"Gesture","Shiver"),"emote rules")
 waitFor("gesture portrait",function() return seen[a].gesture end)
 task.wait(.3)
 assert(R.request(a,"Weekly",true),"weekly")
 report:FireClient(a,"Journal")
 waitFor("blank journal",function() return seen[a].open=="Journal" and seen[a].tape=="Missing tape" end)
 report:FireClient(a)
 table.insert(checks,"prestige, trophy, portrait and weekly")
 H.startRound(2)
 waitFor("night",H.active,35)
 H.ai:rest(H.now(),999)
 for _,p in {a,b} do H.crew[p].safe=H.now()+999 end
 local story=H.town.Expansion.Story
 local archive=game.ServerScriptService.Archive:WaitForChild("Test",5)
 local regions=game.ServerScriptService.Regions:WaitForChild("Test",5)
 local tapes={}
 for _,part in story:GetChildren() do
  if part.Name=="Tape" then
   local i=part:GetAttribute("Index")
   assert(part.Use and part:GetAttribute("Place")==R.rules.Tapes[i][1] and not tapes[i],"VHS label")
   tapes[i]=part
  end
 end
 assert(#tapes==6,"six VHS")
 local gate
 for _,part in H.town.Expansion.Regions:GetChildren() do
  if part.Name=="Gate" and part.Position.Y> -100 and part.Use.Enabled then gate=part break end
 end
 assert(gate,"surface gate")
 for _,p in {a,b} do
  local root=H.crew[p].root
  root.Anchored=true
  root.CFrame=gate:GetAttribute("Landing")
  assert(regions:Invoke("use",p,gate),"travel")
  archive:Invoke(p,tapes[6])
  assert(p:GetAttribute("TapeCount")==0,"claimed from a distance")
 end
 local function use(p,part)
  task.wait(.5)
  local root=H.crew[p].root
  local pos=part.Position+part.CFrame.LookVector*3.5
  root.CFrame=CFrame.new(pos.X,-161,pos.Z)
  archive:Invoke(p,part)
 end
 use(a,story.Seal)
 assert(not a:GetAttribute("ArchiveEnding"),"no tapes")
 for i=1,6 do
  use(a,tapes[i])
  assert(a:GetAttribute("TapeCount")==i,"tape "..i)
  if i==1 then
   use(a,tapes[i])
   assert(a:GetAttribute("TapeCount")==1 and b:GetAttribute("TapeCount")==0,"personal archive")
  end
  if i<=2 then use(b,tapes[i]) end
 end
 use(b,story.Decoder)
 assert(b:GetAttribute("TapeCount")==2 and not b:GetAttribute("ArchiveEnding"),"not enough tapes")
 use(a,story.Decoder)
 use(a,story.Seal)
 use(b,story.Seal)
 assert(a:GetAttribute("ArchiveEnding")=="Truth" and b:GetAttribute("ArchiveEnding")=="Release","circuit selection")
 table.insert(checks,"six tapes, repeat claim, distance, circuits")
 H.climax()
 waitFor("bus",function() return H.board.Use.Enabled and a:GetAttribute("FieldRoom")~="Underground" end)
 night:SetAttribute("BusUnlocked",true)
 for _,p in {a,b} do
  H.crew[p].root.CFrame=H.board.CFrame*CFrame.new(0,0,-4)
  H.trigger(H.board.Use,p)
  assert(p:GetAttribute("Status")=="Escaped","boarding")
 end
 waitFor("two films",function() return seen[a].ending=="Truth" and seen[b].ending=="Release" end)
 assert(seen[a].caption=="THE TRUTH" and seen[b].caption=="ONE EXTRA RIDER","wrong ending captions")
 local ra,rb=R.state(a),R.state(b)
 assert(ra.archive.Truth and not ra.archive.Release and rb.archive.Release and not rb.archive.Truth,"ending paid")
 assert(ra.completed==ra.weekly and ra.completed>0,"weekly payout")
 table.insert(checks,"individual films and payout")
 waitFor("depot reset",function() return a:GetAttribute("InDepot") and b:GetAttribute("InDepot") and not seen[a].film end,26)
 report:FireClient(a,"Journal")
 waitFor("recording",function() return seen[a].open=="Journal" and seen[a].tape:find("The empty cot") end)
 report:FireClient(a,"Replay")
 waitFor("six tape viewports",function() return seen[a].played end)
 for _,s in seen do assert(not s.err,s.err) end
 table.insert(checks,"journal persists")
end)
finish(ok and "OK" or "FAIL "..tostring(err))
]=]
runner.Parent=game.ServerScriptService
print("X_PROGRESS",test:ExecuteMultiplayerTestAsync(2,"x_progress"))

