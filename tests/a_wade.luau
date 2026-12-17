-- Wading + valley gameplay (pass 3, Opus-G's list): player wading speed (walk/sprint x0.55, Hunter x0.7, dry = normal),
-- AI token wading step (x0.7), sight blocked by a hill crest (ai.clear hits Terrain), minimap River/Valley frames (night
-- map + lobby preview), LowQuality defaults OFF (incl. a ForceTouch client), splash caption for a wading teammate.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Lobby",8) cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local rem=Instance.new("RemoteEvent",game.ReplicatedStorage)
rem.Name="WadeTest"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local rem=game.ReplicatedStorage.WadeTest
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(240,function() finish("timeout") end)
local reports={}
rem.OnServerEvent:Connect(function(p,kind,data) reports[p.Name..":"..kind]=data end)
local function waitReport(p,kind,limit)
 local t=os.clock()
 while not reports[p.Name..":"..kind] and os.clock()-t<(limit or 15) do task.wait(.1) end
 return reports[p.Name..":"..kind]
end
local ok,err=pcall(function()
 assert(H.waitTerrain(60),"TerrainReady")
 repeat task.wait() until H.ready
 task.spawn(function()
  while not H.active() do
   if H.night:GetAttribute("Phase")=="Lobby" and #Players:GetPlayers()<2 then H.night:SetAttribute("Ends",H.now()+6) end
   task.wait(.2)
  end
 end)
 local Land=require(game.ReplicatedStorage:WaitForChild("Land",5))
 local town,night,ai,now,crew,playRoot=H.town,H.night,H.ai,H.now,H.crew,H.playRoot
 repeat task.wait(.2) until H.active()
 local a,b=unpack(Players:GetPlayers())
 assert(a and b and playRoot(a) and playRoot(b),"two players did not spawn")
 for _,p in {a,b} do crew[p].safe=now()+1e6 end
 ai:rest(now(),1e6)
 -- Lobby preview (reported during the lobby) and night minimap + LowQuality (reported at night start).
 for _,p in {a,b} do
  local lob=waitReport(p,"lobby",5)
  local nt=waitReport(p,"night",15)
  assert(nt,"no night report from "..p.Name)
  assert(nt.lqGui==false and nt.lqMe==false,("LowQuality not off for %s (gui %s, player %s, touch %s)"):format(p.Name,tostring(nt.lqGui),tostring(nt.lqMe),tostring(nt.touch)))
  assert(nt.river>=10 and nt.valley>=10,("night map for %s: River %d Valley %d"):format(p.Name,nt.river,nt.valley))
  assert(lob and lob.river>=10 and lob.valley>=10,("lobby preview for %s: %s"):format(p.Name,lob and ("River "..lob.river.." Valley "..lob.valley) or "no report"))
  table.insert(checks,("%s map River %d Valley %d, lobby %d/%d, LowQuality off%s"):format(p.Name,nt.river,nt.valley,lob.river,lob.valley,nt.touch and " (touch)" or ""))
 end
 -- Player wading speed.
 local function stand(p,pos)
  local r=playRoot(p)
  local g=H.ground(pos,30,60)
  r.Anchored=true
  r.CFrame=CFrame.new((g or pos)+Vector3.new(0,3,0))
  task.wait(.2)
  r.Anchored=false
  pcall(function() r:SetNetworkOwner(p) end)
 end
 local W=Vector3.new(Land.channel(3),0,3)
 local hum=crew[a].hum or playRoot(a).Parent:FindFirstChildOfClass("Humanoid")
 local function speed(label)
  task.wait(.6)
  return hum.WalkSpeed,a:GetAttribute("Wading")
 end
 -- dry reference: nearest dry Nav point to the ford spot
 local dryPos
 for _,n in H.nav() do
  if Land.inWater(n.Position)==0 and not n:GetAttribute("Bridge") and (not dryPos or (n.Position-W).Magnitude<(dryPos-W).Magnitude) then dryPos=n.Position end
 end
 stand(a,dryPos)
 local dryWalk,dryWet=speed()
 stand(a,W)
 local wetWalk,wetFlag=speed()
 H.remote(a,"Sprint",true)
 local wetRun=speed()
 H.remote(a,"Sprint",false)
 local role=crew[a].role
 crew[a].role="Keeper"
 local kWet=speed()
 stand(a,dryPos)
 local kDry,kFlag=speed()
 crew[a].role=role
 local back=speed()
 local line=("wade walk %.2f run %.2f dry %.2f (Wading %s/%s) hunter %.2f/%.2f"):format(wetWalk,wetRun,dryWalk,tostring(wetFlag),tostring(dryWet),kWet,kDry)
 assert(wetFlag==true and dryWet==false and kFlag==false,"Wading flag wrong: "..line)
 assert(math.abs(dryWalk-13)<.05 and math.abs(back-13)<.05,"dry speed not 13: "..line)
 assert(math.abs(wetWalk-13*.55)<.1,"wading walk not 13*0.55: "..line)
 assert(math.abs(wetRun-21*.55)<.15,"wading sprint not 21*0.55: "..line)
 assert(math.abs(kWet/kDry-.7)<.03,"hunter wading not x0.7: "..line)
 table.insert(checks,line)
 -- Splash caption: b (Captions on) on the bank watching a walk through the river.
 b:SetAttribute("Captions",true)
 stand(b,dryPos)
 stand(a,W)
 reports[b.Name..":splash"]=nil
 rem:FireClient(a,"walk",{W+Vector3.new(0,3,14),W+Vector3.new(0,3,-14),W+Vector3.new(0,3,14)})
 task.wait(5)
 rem:FireClient(b,"splash")
 local sp=waitReport(b,"splash",6)
 assert(sp,"no splash report")
 assert(sp.last and sp.caption and sp.caption:find("Splashing",1,true),("splash caption: LastSplash %s caption %s"):format(tostring(sp.last),tostring(sp.caption)))
 table.insert(checks,"splash caption '"..sp.caption.."'")
 -- AI wading step.
 local function step(from,goal)
  ai.token.CFrame=CFrame.new(from)
  ai.points=nil
  local before=ai.token.Position
  ai:walk(now(),.1,goal,10,true)
  return ((ai.token.Position-before)*Vector3.new(1,0,1)).Magnitude,ai.token:GetAttribute("Wading")
 end
 local up=Vector3.new(Land.channel(13),0,13)
 local wetStep,tokenWet=step(W+Vector3.new(0,3.1,0),up+Vector3.new(0,3.1,0))
 local far
 for _,n in H.nav() do
  local d=(n.Position-dryPos).Magnitude
  if d>12 and d<45 and Land.inWater(n.Position)==0 and not n:GetAttribute("Ford") and not n:GetAttribute("Bridge") and math.abs(n.Position.Y-dryPos.Y)<3 then far=n.Position break end
 end
 assert(far,"no dry street segment for the AI step")
 local dryStep,tokenDry=step(dryPos,far)
 local aline=("AI step wet %.2f dry %.2f (x%.2f) Wading %s/%s"):format(wetStep,dryStep,wetStep/math.max(dryStep,1e-3),tostring(tokenWet),tostring(tokenDry))
 assert(tokenWet==true and not tokenDry,"token Wading flag: "..aline)
 assert(dryStep>.5 and math.abs(wetStep/dryStep-.7)<.08,"AI wading step not x0.7: "..aline)
 table.insert(checks,aline)
 -- Terrain occlusion: two points with a hill crest between them.
 local tr=RaycastParams.new() tr.FilterType=Enum.RaycastFilterType.Include tr.FilterDescendantsInstances={workspace.Terrain} tr.IgnoreWater=true
 local A,B
 local nav=H.nav()
 for _,x in nav do
  for _,y in nav do
   local d=((x.Position-y.Position)*Vector3.new(1,0,1)).Magnitude
   if d>50 and d<220 then
    local e1,e2=x.Position+Vector3.new(0,1.4,0),y.Position+Vector3.new(0,1.2,0)
    if workspace:Raycast(e1,e2-e1,tr) then A,B=e1,e2 break end
   end
  end
  if A then break end
 end
 if not A then
  -- No ridge between streets: look from a street out over the first crest on the hills.
  local centre=Vector3.zero
  for _,n in nav do centre+=n.Position/#nav end
  for _,n in nav do
   local dir=((n.Position-centre)*Vector3.new(1,0,1))
   if dir.Magnitude<1 then continue end
   dir=dir.Unit
   local crest,peak=nil,-1e9
   for d=10,300,4 do
    local q=n.Position+dir*d
    local h=Land.height(q.X,q.Z)
    if h>peak then peak,crest=h,d elseif peak-h>12 and crest then
     local e1=n.Position+Vector3.new(0,1.4,0)
     local g=H.ground(Vector3.new(q.X,h+5,q.Z),20,80)
     if g then
      local e2=g+Vector3.new(0,1.2,0)
      if workspace:Raycast(e1,e2-e1,tr) then A,B=e1,e2 end
     end
     break
    end
   end
   if A then break end
  end
 end
 assert(A,"no pair of points with a terrain crest between them")
 assert(not ai.clear(A,B),"ai.clear sees through the hill from "..tostring(A).." to "..tostring(B))
 table.insert(checks,("hill blocks sight (%.0f studs)"):format((A-B).Magnitude))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[=[
local me=game.Players.LocalPlayer
local rem=game.ReplicatedStorage:WaitForChild("WadeTest")
local night=game.ReplicatedStorage:WaitForChild("Night")
local gui=me.PlayerGui:WaitForChild("LastBus",30)
local touch=me.Name:sub(-1)=="2"
if touch and gui then gui:SetAttribute("ForceTouch",true) end
local captionsSeen={}
if gui then gui:GetAttributeChangedSignal("Caption"):Connect(function() table.insert(captionsSeen,tostring(gui:GetAttribute("Caption"))) end) end
local function count(root,skip)
 local r,v=0,0
 for _,o in root:GetDescendants() do
  if skip and o:IsDescendantOf(skip) then continue end
  if o.Name=="River" then r+=1 elseif o.Name=="Valley" then v+=1 end
 end
 return r,v
end
task.spawn(function()
 repeat task.wait(.25) until night:GetAttribute("Phase")=="Lobby"
 task.wait(3)
 local r,v=count(me.PlayerGui,gui)
 rem:FireServer("lobby",{river=r,valley=v})
end)
task.spawn(function()
 repeat task.wait(.25) until night:GetAttribute("Phase")=="Night" and me:GetAttribute("Status")=="Playing"
 task.wait(2)
 local map=gui and gui:FindFirstChild("Map",true)
 local r,v=0,0
 if map then r,v=count(map) end
 rem:FireServer("night",{lqGui=gui and gui:GetAttribute("LowQuality"),lqMe=me:GetAttribute("LowQuality"),touch=touch,river=r,valley=v})
end)
rem.OnClientEvent:Connect(function(kind,data)
 if kind=="walk" then
  pcall(function() require(me.PlayerScripts:WaitForChild("PlayerModule",2)):GetControls():Disable() end)
  local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
  local r=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
  if not (h and r) then return end
  for _,pt in data do
   local t=os.clock()
   repeat h:MoveTo(pt) task.wait(.5) until ((pt-r.Position)*Vector3.new(1,0,1)).Magnitude<2.5 or os.clock()-t>5
  end
 elseif kind=="splash" then
  local hit=nil
  for _,c in captionsSeen do if c:find("Splashing",1,true) then hit=c end end
  rem:FireServer("splash",{last=gui and gui:GetAttribute("LastSplash"),caption=hit or ("none of: "..table.concat(captionsSeen,"; "))})
 end
end)
]=]
print("A_WADE",test:ExecuteMultiplayerTestAsync(2,"a_wade"))
