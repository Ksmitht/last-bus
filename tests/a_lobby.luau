-- Lobby circles, host hand-off and mode votes, then a Hunter-mode round: one player is the Night Caller,
-- strikes (cooldown) and calls a Blackout (lamps die, reveal + cooldown); the round ends with the Keeper's win. Three players, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("HunterMinPlayers",3) cfg:SetAttribute("TownEvents",false)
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
task.delay(190,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,town,night,now,playRoot,ai=H.crew,H.town,H.night,H.now,H.playRoot,H.ai
 -- Street points from town.Nav (shared map marks) instead of fixed coordinates.
 local rays=RaycastParams.new()
 rays.FilterType=Enum.RaycastFilterType.Include
 rays.FilterDescendantsInstances={H.town,workspace.Terrain}
 rays.IgnoreWater=true
 rays.RespectCanCollide=true
 local function sees(a,b) return workspace:Raycast(a+Vector3.new(0,1.4,0),(b+Vector3.new(0,1.2,0))-(a+Vector3.new(0,1.4,0)),rays)==nil end
 local nav={}
 for _,p in H.town.Nav:GetChildren() do table.insert(nav,p.Position) end
 assert(#nav>10,"no Nav street points")
 -- Central streets first (the edges run into woods and dead ends).
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 local function flat(a,b) return ((b-a)*Vector3.new(1,0,1)).Magnitude end
 -- Two street points lo..hi studs apart with a clear sightline (optionally at least `away` studs from `from`).
 local function pair(lo,hi,from,away)
  for _,a in nav do
   if from and flat(a,from)<(away or 0) then continue end
   for _,b in nav do
    local d=flat(a,b)
    if d>=lo and d<=hi and math.abs(a.Y-b.Y)<2 and sees(a,b) then return a,b end
   end
  end
  error("no clear street pair "..lo.."-"..hi)
 end
 local function farFrom(p,lo)
  for _,a in nav do if flat(a,p)>=lo then return a end end
  error("no street point "..lo.." from "..tostring(p))
 end
 local V=Vector3.new
 repeat task.wait(.2) until night:GetAttribute("Phase")=="Lobby" and #Players:GetPlayers()>=3
 local ps=Players:GetPlayers()
 -- Everyone stands in the depot waiting room.
 local floor=town.Lobby.Floor
 local t=now()+20
 local inside
 repeat
  task.wait(.3)
  inside=0
  for _,p in ps do
   local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
   if r then
    local l=floor.CFrame:PointToObjectSpace(r.Position)
    if math.abs(l.X)<floor.Size.X/2 and math.abs(l.Z)<floor.Size.Z/2 and l.Y>0 and l.Y<8 then inside+=1 end
   end
  end
 until inside==3 or now()>t
 assert(inside==3,"waiting room: "..inside)
 local a,b,c=ps[1],ps[2],ps[3]
 local first,second=town.Lobby.Bays["1"],town.Lobby.Bays["2"]
 local function enter(p,pad)
  local r=p.Character.HumanoidRootPart
  r.Anchored=true
  r.CFrame=CFrame.new(pad.Position+V(0,3,0))
  task.wait(.25)
 end
 for _,p in ps do assert(not p:GetAttribute("Bay"),"spawned in circle") end
 H.remote(a,"StartRound","1")
 enter(b,first) enter(a,first) enter(c,second)
 assert(first:GetAttribute("HostId")==b.UserId and first:GetAttribute("Count")==2,"host by entry order")
 H.remote(c,"Difficulty","Nightmare")
 H.remote(a,"StartRound","1")
 H.remote(b,"StartRound","2")
 for _,p in ps do H.remote(p,"Ready",true) end
 task.wait(.4)
 assert(night:GetAttribute("Phase")=="Lobby" and first:GetAttribute("Difficulty")=="Normal" and second:GetAttribute("Difficulty")=="Nightmare","invalid start or vote leaked")
 enter(b,floor)
 assert(first:GetAttribute("HostId")==a.UserId and not b:GetAttribute("Bay"),"host hand-off")
 H.remote(b,"StartRound","1")
 enter(b,first) enter(c,first)
 assert(c:GetAttribute("DiffVote")=="" and second:GetAttribute("Count")==0,"changing circles")
 table.insert(checks,"3 in depot, host hand-off, isolated votes")
 -- Votes: leader wins, ties and bad votes stay Classic.
 H.remote(a,"Vote","Hunter")
 task.wait(.5)
 assert(first:GetAttribute("Mode")=="Hunter","one Hunter vote leads")
 H.remote(b,"Vote","Classic") H.remote(c,"Vote","Classic")
 task.wait(.5)
 assert(first:GetAttribute("Mode")=="Classic","classic majority")
 H.remote(c,"Vote","Bogus")
 assert(c:GetAttribute("Vote")=="Classic","bogus vote accepted")
 H.remote(b,"Vote","Hunter") H.remote(c,"Vote","Hunter")
 task.wait(.5)
 assert(first:GetAttribute("Mode")=="Hunter","hunter majority")
 table.insert(checks,"votes")
 task.wait(19)
 assert(night:GetAttribute("Phase")=="Lobby","automatic start")
 H.remote(a,"StartRound","1")
 table.insert(checks,"manual start only")
 repeat task.wait(.2) until H.active()
 assert(night:GetAttribute("Mode")=="Hunter","mode "..tostring(night:GetAttribute("Mode")))
 local keeper=H.keeper()
 local survivors={}
 for _,p in ps do
  if p==keeper then assert(p:GetAttribute("Role")=="Keeper","keeper role") else
   assert(p:GetAttribute("Role")=="Survivor","survivor role")
   table.insert(survivors,p)
  end
 end
 assert(keeper and #survivors==2,"one keeper")
 assert(night:GetAttribute("Need")==2,"grid sized for survivors")
 -- His character is hidden; the Presence token rides him.
 local kr=playRoot(keeper)
 for _,o in keeper.Character:GetDescendants() do
  if o:IsA("BasePart") then assert(o.Transparency==1,"keeper visible: "..o.Name) end
 end
 local function move(p,pos,look)
  local root=playRoot(p)
  root.Anchored=true
  root.CFrame=look and CFrame.lookAt(pos,look) or CFrame.new(pos)
 end
 -- A clear stretch of street to act out the Hunter scenes on.
 local K,K2=pair(10,30)
 local fwd=((K2-K)*V(1,0,1)).Unit
 move(keeper,K,K+fwd)
 task.wait(.5)
 assert((ai.token.Position-kr.Position).Magnitude<1,"token not on keeper")
 assert(ai.token:GetAttribute("Mode")=="Watch","standing keeper should be Watch: "..tostring(ai.token:GetAttribute("Mode")))
 -- Pass 4: the Night Caller player plays in third person (zoom 8-16); survivors keep the default camera.
 local SP=game:GetService("StarterPlayer")
 assert(keeper.CameraMode==Enum.CameraMode.Classic and keeper.CameraMinZoomDistance==8 and keeper.CameraMaxZoomDistance==16,"keeper camera "..tostring(keeper.CameraMode).." "..keeper.CameraMinZoomDistance.."-"..keeper.CameraMaxZoomDistance)
 for _,s in survivors do assert(s.CameraMode==SP.CameraMode and s.CameraMaxZoomDistance==SP.CameraMaxZoomDistance,"survivor camera changed") end
 table.insert(checks,"keeper third person")
 table.insert(checks,"hunter round: roles, hidden keeper, token follows")
 -- Hunter balance: speed and Blackout cooldown scale with 2 survivors; Call throws a mimic voice, with a cooldown.
 assert(math.abs(night:GetAttribute("HunterScale")-.94)<.001,"hunter scale "..tostring(night:GetAttribute("HunterScale")))
 assert(night:GetAttribute("BlackoutCooldown")==45,"blackout cooldown "..tostring(night:GetAttribute("BlackoutCooldown")))
 assert(H.call(keeper,K+fwd*200)==false,"far call")
 assert(H.call(keeper,K+fwd*40)==true and night:GetAttribute("LastEvent")=="Call" and keeper:GetAttribute("CallAt")-now()>29,"call")
 assert(H.call(keeper,K+fwd*20)==false,"call cooldown")
 assert(H.call(survivors[1],K)==false,"survivor call")
 -- Climax in Hunter mode: no AI change, the Night Caller player gets +10% speed.
 task.wait(.3)
 local hum=keeper.Character:FindFirstChildOfClass("Humanoid")
 local slow=hum.WalkSpeed
 H.climax()
 task.wait(.3)
 assert(math.abs(slow-require(game.ReplicatedStorage.Config).Move.KeeperWalk*.94)<.05 and math.abs(hum.WalkSpeed/slow-1.1)<.01,"hunter climax speed "..slow.." -> "..hum.WalkSpeed)
 assert(night:GetAttribute("Climax")==true and not ai.climaxOn,"hunter climax")
 table.insert(checks,string.format("hunter scale .94, Blackout 45 s, Call + cooldown, climax speed %.2f -> %.2f",slow,hum.WalkSpeed))
 -- No prompts for the Night Caller.
 local cab
 for _,x in town.Cabinets:GetChildren() do if x:GetAttribute("Mode")=="Ready" then cab=x break end end
 move(keeper,cab.Position-cab.CFrame.LookVector*4)
 H.trigger(cab.Use,keeper)
 assert(cab:GetAttribute("Mode")=="Ready","keeper used a prompt")
 -- Blackout: every lamp within 70 studs of a survivor dies for 4 s, survivors are revealed, 40 s cooldown.
 move(keeper,K,K+fwd)
 local spots={}
 for _,s in survivors do table.insert(spots,playRoot(s).Position) end
 local function nearSurvivor(lamp)
  for _,q in spots do if (lamp.Position-q).Magnitude<=70 then return true end end
  return false
 end
 local litNear=0
 for _,lamp in H.lamps do
  if nearSurvivor(lamp) then
   for _,o in lamp:GetDescendants() do if o:IsA("Light") and o.Enabled then litNear+=1 break end end
  end
 end
 local before=#H.log
 H.remote(keeper,"Blackout")
 local fired=0
 for k=before+1,#H.log do if H.log[k][1]=="Blackout" then fired+=1 end end
 assert(fired==1 and keeper:GetAttribute("BlackoutAt")>now()+38,"blackout")
 for _,s in survivors do assert(s:GetAttribute("Revealed")==true,"reveal") end
 local dark=0
 for _,lamp in H.lamps do
  if nearSurvivor(lamp) then
   dark+=1
   for _,o in lamp:GetDescendants() do
    if o:IsA("Light") then assert(not o.Enabled,"lamp still lit in blackout: "..lamp:GetFullName()) end
   end
  end
 end
 assert(dark>0 and litNear>0 and night:GetAttribute("BlackoutLamps")==dark,"blackout lamps "..dark.." lit "..litNear.." attr "..tostring(night:GetAttribute("BlackoutLamps")))
 H.remote(keeper,"Blackout")
 local again=0
 for _,e in H.log do if e[1]=="Blackout" then again+=1 end end
 assert(again==1,"blackout cooldown")
 H.remote(survivors[1],"Blackout")
 H.remote(survivors[1],"Strike")
 task.wait(4.3)
 for _,s in survivors do assert(s:GetAttribute("Revealed")==false,"reveal ends") end
 local restored=0
 for _,lamp in H.lamps do
  for _,o in lamp:GetDescendants() do
   if o:IsA("Light") then assert(o.Enabled==H.wantLamp(lamp),"lamp not restored: "..lamp:GetFullName()) if o.Enabled and nearSurvivor(lamp) then restored+=1 end end
  end
 end
 assert(restored>=litNear,"lit lamps back "..restored.."/"..litNear)
 table.insert(checks,string.format("blackout: %d lamps dark (%d were lit), reveal, restore, cooldown",dark,litNear))
 -- Strike: in front, within reach, with a 1.5 s cooldown; never behind him.
 local s1,s2=survivors[1],survivors[2]
 -- Reveal on noise: a survivor sprinting within Config.Reveal.Range of him shows for Reveal.Noise s.
 do
  local R=require(game.ReplicatedStorage.Config).Reveal
  move(s1,K+fwd*20) move(s2,K-fwd*40)
  task.wait(.4)
  assert(s1:GetAttribute("Revealed")==false,"revealed while quiet")
  crew[s1].revealUntil=nil
  H.noise(s1,1)
  local tR=now()+2
  repeat task.wait(.1) until s1:GetAttribute("Revealed")==true or now()>tR
  assert(s1:GetAttribute("Revealed")==true,"loud survivor not revealed")
  tR=now()+R.Noise+6
  repeat task.wait(.2) until s1:GetAttribute("Revealed")==false or now()>tR
  assert(s1:GetAttribute("Revealed")==false,"noise reveal did not end")
  table.insert(checks,"reveal on noise")
 end
 -- Sense: every Sense.Every s each survivor in the open is Sensed for Sense.Show s (and told); never the Night Caller.
 do
  local S=require(game.ReplicatedStorage.Config).Sense
  local t0=night:GetAttribute("SenseAt") or 0
  local tS=now()+S.Every+1.5
  repeat task.wait(.05) until (night:GetAttribute("SenseAt") or 0)>t0 or now()>tS
  local at=night:GetAttribute("SenseAt") or 0
  assert(at>t0,"no sense pulse")
  task.wait(.3)
  for _,s in survivors do assert(s:GetAttribute("Sensed")==true,"survivor not sensed") end
  assert(keeper:GetAttribute("Sensed")~=true,"keeper sensed")
  local tE=now()+S.Show+1.5
  repeat task.wait(.05) until s1:GetAttribute("Sensed")==false or now()>tE
  assert(s1:GetAttribute("Sensed")==false,"sense did not end")
  local held=now()-at
  assert(held>=S.Show-.3 and held<=S.Show+.6,"sense lasted "..held)
  local nextAt=at+S.Every
  tS=nextAt+1.5
  repeat task.wait(.05) until (night:GetAttribute("SenseAt") or 0)>at or now()>tS
  local gap=(night:GetAttribute("SenseAt") or 0)-at
  assert(math.abs(gap-S.Every)<.4,"sense gap "..gap)
  table.insert(checks,string.format("sense pulse every %.1fs for %.1fs",gap,held))
 end
 -- Strike acts: Lunge at once, then Grab on a hit (ActAt is server time).
 local acts={}
 local actConn=ai.token:GetAttributeChangedSignal("Act"):Connect(function() table.insert(acts,ai.token:GetAttribute("Act")) end)
 move(s1,K+fwd*3)
 move(s2,K-fwd*4)
 H.remote(keeper,"Strike")
 assert(crew[s1].status=="Down","strike in front")
 assert(s1:GetAttribute("DownAt") and not crew[s1].root.Anchored and math.abs(crew[s1].hum.WalkSpeed-require(game.ReplicatedStorage.Config).Crawl.Speed)<.01,"struck survivor should crawl")
 assert(crew[s2].status=="Playing","struck behind")
 move(s2,K+fwd*2.5)
 H.remote(keeper,"Strike")
 assert(crew[s2].status=="Playing","strike cooldown")
 task.wait(1.6)
 H.remote(keeper,"Strike")
 assert(crew[s2].status=="Down","second strike")
 local cap=0
 for _,e in H.log do if e[1]=="Captured" then cap+=1 end end
 assert(cap>=2,"Captured events")
 task.wait(1.4)
 actConn:Disconnect()
 local seq=table.concat(acts,",")
 assert(seq:find("Lunge",1,true) and seq:find("Grab",1,true) and ai.token:GetAttribute("Act")=="","strike acts: "..seq)
 table.insert(checks,"strike + cooldown + Captured")
 -- Nobody left standing: the Night Caller wins.
 t=now()+3
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Results" or now()>t
 assert(night:GetAttribute("Phase")=="Results" and night:GetAttribute("Winner")=="Keeper","winner "..tostring(night:GetAttribute("Winner")))
 table.insert(checks,"keeper wins")
 task.wait(.5)
 assert(keeper.CameraMode==game:GetService("StarterPlayer").CameraMode and keeper.CameraMaxZoomDistance==game:GetService("StarterPlayer").CameraMaxZoomDistance,"keeper camera not restored")
 table.insert(checks,"camera restored")
 -- Next lobby: votes reset, nobody votes -> Classic.
 repeat task.wait(.2) until night:GetAttribute("Phase")=="Lobby"
 task.wait(.6)
 assert(first:GetAttribute("Mode")=="Classic" and a:GetAttribute("Vote")=="" and not a:GetAttribute("Bay"),"lobby reset")
 table.insert(checks,"next lobby defaults to Classic")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("A_LOBBY",test:ExecuteMultiplayerTestAsync(3,"a_lobby"))
