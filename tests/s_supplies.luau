-- Supplies in a real match with two clients: starting items, every searchable container reached and opened from where a
-- player stands, one find per container, self-used cells, flares (server immunity, light on the other client), the HUD row
-- clear of the main HUD, and a clean reset. Rules and odds are covered without Studio by tests\s_offline.luau.
-- Needs a place built with Searchables and Rounds.GrantSupply.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("TownEvents",false) cfg:SetAttribute("Supplies_InTests",true)
local report=Instance.new("RemoteEvent")
report.Name="SupplyReport"
report.Parent=game.ReplicatedStorage
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(170,function() finish("timeout") end)
local seen={}
game.ReplicatedStorage.SupplyReport.OnServerEvent:Connect(function(p,s) seen[p]=s end)
local function until_(what,f,limit)
 local t=os.clock()+(limit or 5)
 repeat if f() then return end task.wait(.1) until os.clock()>t
 error(what,0)
end
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,town,night,now,playRoot=H.crew,H.town,H.night,H.now,H.playRoot
 assert(game.ServerScriptService.Rounds:FindFirstChild("GrantSupply"),"Rounds.GrantSupply is missing")
 assert(town:FindFirstChild("Searchables"),"no Searchables in this place")
 H.startRound(2)
 until_("round did not start",function() return H.active() and #Players:GetPlayers()>=2 end,40)
 local a,b=unpack(Players:GetPlayers())
 until_("supplies did not start",function() return game.ServerScriptService.Supplies:FindFirstChild("Test") end)
 local api=game.ServerScriptService.Supplies.Test
 H.ai:rest(now(),999)
 for _,p in {a,b} do crew[p].safe=now()+999 end
 local function pocket(p) return {p:GetAttribute("SupplyCell") or 0,p:GetAttribute("SupplyThermos") or 0,p:GetAttribute("SupplyFlare") or 0} end
 local function total(p) local t=pocket(p) return t[1]+t[2]+t[3] end
 -- 1. Starting items
 until_("no starting item",function() return (a:GetAttribute("StartItem") or "")~="" and (b:GetAttribute("StartItem") or "")~="" end)
 local x,y=a:GetAttribute("StartItem"),b:GetAttribute("StartItem")
 assert(x~=y,"both started with "..x)
 for _,p in {a,b} do assert(p:GetAttribute("StartItem")=="Walkie" and p:GetAttribute("Walkie")==true or total(p)==1,"start "..p:GetAttribute("StartItem")) end
 table.insert(checks,"start "..x.."+"..y)
 for _,p in {a,b} do until_("no start card on "..p.Name,function() return seen[p] and seen[p].started end,20) end
 table.insert(checks,"start card on both clients")
 -- 2. Every container, from the floor in front of it
 local empty={Cell=0,Thermos=0,Flare=0}
 api:Invoke("pocket",b,empty)
 local boxes=town.Searchables:GetChildren()
 assert(api:Invoke("count")==#boxes and #boxes>0,"registered "..api:Invoke("count").." of "..#boxes)
 local bad={}
 for _,m in boxes do
  local handle=m.Front:FindFirstChild("Handle",true)
  assert(handle.Use.Enabled,"prompt off: "..m.Name)
  local out=(m.Front:GetPivot():VectorToWorldSpace(Vector3.new(0,0,1))*Vector3.new(1,0,1)).Unit
  local stand=handle.Position+out*3.2
  local floor=H.ground(stand,.5,12)
  local root=playRoot(a)
  root.Anchored=true
  root.CFrame=CFrame.lookAt((floor or stand-Vector3.new(0,3,0))+Vector3.new(0,3,0),(floor or stand-Vector3.new(0,3,0))+Vector3.new(0,3,0)-out)
  api:Invoke("pocket",a,empty)
  api:Invoke("loot",a,m,"Cell")
  task.wait(.4)
  if not floor or api:Invoke("search",a,m)~=true or not m:GetAttribute("Open") or handle.Use.Enabled or pocket(a)[1]~=1 then table.insert(bad,m.Name) end
 end
 assert(#bad==0,"can't be searched: "..table.concat(bad,", "))
 table.insert(checks,#boxes.." containers searched")
 -- 3. The last one stands open on the client of whoever is next to it; nothing left in it for the other player
 local last=boxes[#boxes]
 until_("front did not open on the client",function() return seen[a].open[last.Name] end,8)
 local r=playRoot(b)
 r.Anchored=true
 r.CFrame=playRoot(a).CFrame
 task.wait(.4)
 assert(api:Invoke("search",b,last)==false and total(b)==0,"one container gave twice")
 r.CFrame+=Vector3.new(0,0,40)
 api:Invoke("loot",b,last,"Flare")
 assert(api:Invoke("search",b,last)==false,"searched from 40 studs")
 api:Invoke("loot",b,last,nil)
 table.insert(checks,"opens on the client, one find, reach")
 -- 4. A cell slots in by itself
 api:Invoke("pocket",a,{Cell=1})
 crew[a].battery=5
 a:SetAttribute("Battery",5)
 until_("the spare cell was not used",function() return pocket(a)[1]==0 and crew[a].battery>40 end)
 table.insert(checks,"spare cell")
 -- 5. A flare
 crew[a].safe=0
 api:Invoke("pocket",a,{Flare=2})
 assert(api:Invoke("flare",a)==true and api:Invoke("flare",a)==false and pocket(a)[3]==1,"flare")
 assert(math.abs(crew[a].safe-now()-10)<.6 and math.abs(a:GetAttribute("FlareUntil")-now()-10)<.6,"immunity "..crew[a].safe-now())
 r.CFrame=playRoot(a).CFrame+Vector3.new(0,0,3)
 until_("flare light not seen by the other client",function() return seen[b].flares>0 end)
 until_("flare chip",function() return seen[a].chip end)
 assert(seen[a].overlap=="","supplies cover the HUD: "..seen[a].overlap)
 crew[a].safe=now()+999
 table.insert(checks,"flare, HUD clear")
 -- 6. Everything is put back
 night:SetAttribute("Ends",now())
 until_("round did not end",function() return night:GetAttribute("Phase")=="Lobby" end,25)
 task.wait(.5)
 assert(total(a)==0 and total(b)==0 and a:GetAttribute("FlareUntil")==0,"pockets kept")
 for _,m in boxes do assert(not m:GetAttribute("Open") and not m.Front:FindFirstChild("Handle",true).Use.Enabled,"still open: "..m.Name) end
 until_("fronts still open on the client",function() return next(seen[a].open)==nil end)
 assert(not seen[a].gui,"supplies shown in the lobby")
 table.insert(checks,"reset")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="SupplyReporter"
client.Source=[=[
local me=game.Players.LocalPlayer
local folder=workspace:WaitForChild("Briar Glen"):WaitForChild("Searchables")
local homes={}
for _,m in folder:GetChildren() do homes[m]=m:WaitForChild("Front"):GetPivot() end
folder.ChildAdded:Connect(function(m) homes[m]=m:WaitForChild("Front"):GetPivot() end)
local started=false
local function meets(a,b)
 local p,q,s,t=a.AbsolutePosition,b.AbsolutePosition,a.AbsoluteSize,b.AbsoluteSize
 return p.X<q.X+t.X and q.X<p.X+s.X and p.Y<q.Y+t.Y and q.Y<p.Y+s.Y
end
while task.wait(.2) do
 local s={open={},flares=0,overlap="",chip=false,gui=false}
 for m,home in homes do
  local now=m.Front:GetPivot()
  if (now.Position-home.Position).Magnitude>1 or now.LookVector:Dot(home.LookVector)<.3 then s.open[m.Name]=true end
 end
 for _,p in game.Players:GetPlayers() do
  local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  local f=root and root:FindFirstChild("Flare")
  if p~=me and f and f:FindFirstChildWhichIsA("PointLight") then s.flares+=1 end
 end
 local gui=me.PlayerGui:FindFirstChild("LastBusSupplies")
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 if gui then
  s.gui=gui.Enabled
  if (gui:GetAttribute("LastSupply") or ""):sub(1,5)=="Start" then started=true end
  s.chip=gui.Enabled and gui.Tray.Row.Flare.Visible
  local root=hud and hud:FindFirstChild("Root")
  for _,name in {"Goal","District","Status","Pack","Settings","NoteButton"} do
   local o=root and root:FindFirstChild(name)
   if s.chip and o and o.Visible and meets(gui.Tray.Row.Flare,o) then s.overlap=name end
  end
 end
 s.started=started
 game.ReplicatedStorage.SupplyReport:FireServer(s)
end
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("S_SUPPLIES",test:ExecuteMultiplayerTestAsync(2,"s_supplies"))
