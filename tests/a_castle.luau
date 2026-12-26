-- Pass 5 (lead): fuse box mini-games and the castle.
--  Fuse: a ready box opens a mini-game (client UI shows it), a too-fast "Done" is refused, a "Fail" sparks loudly, a
--  real "Done" repairs; "Cancel" and walking away free the box.
--  Castle: the third relay raises the portcullis (no climax yet); he patrols inside, attacks only up close; a room bolts
--  from inside only, he rattles a bolted door and leaves; empty bolted rooms unbolt; the bus key starts the run, drops
--  when its carrier goes down, and the bus stays locked until the key reaches it.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("Fuse_InTests",true) cfg:SetAttribute("Castle_InTests",true) cfg:SetAttribute("Round",900)
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="Checks"
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local client={}
game.ReplicatedStorage.Checks.OnServerEvent:Connect(function(p,v) client.last=v end)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(260,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night,town,board=H.crew,H.ai,H.now,H.playRoot,H.night,H.town,H.board
 local Castle=H.Castle
 H.startRound(1)
 repeat task.wait(.2) until H.active()
 local p=game.Players:GetPlayers()[1]
 repeat task.wait(.2) until playRoot(p)
 local e=crew[p]
 local r=playRoot(p)
 e.safe=now()+9999
 ai:rest(now(),9999)
 local function move(pos)
  local g=H.ground(pos,4,12) or pos
  r.Anchored=true
  r.CFrame=CFrame.new(g+Vector3.new(0,3,0))
  task.wait(.15)
 end
 local function moveTo(part) move(part.Position-part.CFrame.LookVector*4) end
 local function spark() for _,l in H.log do if l[1]=="Spark" then return true end end return false end
 -- 1. Fuse mini-game ------------------------------------------------------------------------------------------
 local cab
 for _,c in town.Cabinets:GetChildren() do if c:GetAttribute("Mode")=="Ready" and not c:GetAttribute("Behind") then cab=c break end end
 assert(cab,"no ready box")
 moveTo(cab)
 local circuit=({"Market","Juniper","Willow"})[cab:GetAttribute("Circuit")]
 local before=night:GetAttribute(circuit)
 H.trigger(cab.Use,p)
 local f=e.fuse
 assert(f and cab:GetAttribute("FixingBy")==p.UserId and not cab.Use.Enabled and p:GetAttribute("Fixing")==f.kind,"no session")
 local t=now()+3
 repeat task.wait(.1) until (client.last and client.last:find("open "..f.kind,1,true)) or now()>t
 assert(client.last and client.last:find("open "..f.kind,1,true),"client UI: "..tostring(client.last))
 table.insert(checks,"box opens "..f.kind.." ("..client.last..")")
 H.remote(p,"Fuse","Done",f.id)
 assert(cab:GetAttribute("Mode")=="Ready" and e.fuse,"too-fast Done accepted")
 H.noise(p,0) e.noise=0
 H.remote(p,"Fuse","Fail",f.id)
 assert(e.noise>=.9 and spark(),"fail: noise "..e.noise)
 task.wait((Config.Fuse.Min[f.kind] or 1)+.15)
 H.remote(p,"Fuse","Done",f.id)
 assert(cab:GetAttribute("Mode")=="Done" and night:GetAttribute(circuit)==before+1 and not e.fuse and not cab:GetAttribute("FixingBy"),"repair")
 table.insert(checks,"fast Done refused, Fail sparks (noise "..string.format("%.2f",e.noise).."), Done repairs")
 -- Cancel and walk-away free the box; each kind opens on the client.
 local other
 for _,c in town.Cabinets:GetChildren() do if c:GetAttribute("Mode")=="Ready" and not c:GetAttribute("Behind") then other=c break end end
 moveTo(other)
 local seen={}
 for _,kind in {"Skill","Wire","Sequence","Hold"} do
  Config.Fuse.Force=kind
  H.trigger(other.Use,p)
  assert(e.fuse and e.fuse.kind==kind,"force "..kind)
  local id=e.fuse.id
  t=now()+3
  client.last=nil
  repeat task.wait(.1) until (client.last and client.last:find("open "..kind,1,true)) or now()>t
  assert(client.last and client.last:find("open "..kind,1,true),"client "..kind..": "..tostring(client.last))
  table.insert(seen,client.last:match("fits %S+") or "?")
  H.remote(p,"Fuse","Cancel",id)
  assert(not e.fuse and other.Use.Enabled and not other:GetAttribute("FixingBy"),"cancel "..kind)
 end
 Config.Fuse.Force=nil
 H.trigger(other.Use,p)
 assert(e.fuse,"reopen")
 move(other.Position+Vector3.new(0,0,40))
 task.wait(.6)
 assert(not e.fuse and other.Use.Enabled,"walk away")
 table.insert(checks,"4 kinds open on the client ("..table.concat(seen,",").."), cancel and walk-away free the box")
 -- 2. Gate ------------------------------------------------------------------------------------------------------
 assert(night:GetAttribute("CastleOn")==true and night:GetAttribute("BusUnlocked")==false and night:GetAttribute("CastleOpen")==false,"castle night")
 local castle=town.Castle
 local gate=castle.Portcullis
 local home=gate:GetPivot().Position
 Config.Fuse.InTests=false
 for _,group in {town.Cabinets,town.Relays} do
  for _,c in group:GetChildren() do
   if c:GetAttribute("Mode")~="Ready" then continue end
   local lock=c:GetAttribute("Behind")
   if lock then H.unlock(lock) end
   moveTo(c)
   H.trigger(c.Use,p)
  end
 end
 -- Relays become Ready as boxes finish; one more sweep.
 for _,c in town.Relays:GetChildren() do if c:GetAttribute("Mode")=="Ready" then moveTo(c) H.trigger(c.Use,p) end end
 assert(night:GetAttribute("Power")==3,"power "..tostring(night:GetAttribute("Power")))
 assert(night:GetAttribute("CastleOpen")==true and night:GetAttribute("Climax")==false,"gate opens, no run yet")
 task.wait(3.6)
 local h=castle.Slots.Gate:GetAttribute("Height") or 12
 local lifted=gate:GetPivot().Position.Y-home.Y
 assert(lifted>h*.9,"portcullis lift "..lifted)
 table.insert(checks,string.format("third relay opens the gate (lift %.1f), no run yet",lifted))
 -- 3. Patrol ----------------------------------------------------------------------------------------------------
 local slots=castle.Slots
 local inside=nil
 for _,o in slots:GetChildren() do if o.Name=="Patrol" and o:GetAttribute("Floor")==1 then inside=o.Position break end end
 move(inside)
 ai:rest(now(),0)
 t=now()+12
 repeat task.wait(.2) until ai.state=="Patrol" or now()>t
 assert(ai.state=="Patrol" and Castle.inside(ai.token.Position),"patrol start: "..tostring(ai.state))
 local p0=ai.token.Position
 local walked,cries,c0=0,0,ai.token:GetAttribute("CryAt")
 local last=p0
 t=now()+9
 repeat
  task.wait(.2)
  if ai.state=="Patrol" then walked+=(ai.token.Position-last).Magnitude end
  last=ai.token.Position
  if ai.token:GetAttribute("CryAt")~=c0 then cries+=1 c0=ai.token:GetAttribute("CryAt") end
 until now()>t
 assert(walked>12,"patrol walked "..walked)
 table.insert(checks,string.format("patrols inside (walked %.0f studs in 9 s, %d cries, %d points)",walked,cries,night:GetAttribute("Patrols") or 0))
 -- Up close and in sight: he attacks. In sight but far: he doesn't.
 local pts={}
 for _,o in slots:GetChildren() do if o.Name=="Patrol" then table.insert(pts,o.Position) end end
 local near,far
 for _,a in pts do
  for _,b in pts do
   local d=(a-b).Magnitude
   local A,B=ai:ground(a+Vector3.new(0,1,0),1.5),ai:ground(b+Vector3.new(0,1,0),1.5)
   if math.abs(A.Y-B.Y)<2 and ai.clear(A+Vector3.new(0,1.2,0),B+Vector3.new(0,1.2,0)) then
    if d>=22 and d<=40 and not far then far={A,B} end
   end
  end
 end
 -- Up close: a spot 9 studs from a patrol point in a clear, level direction.
 for _,a in pts do
  local A=ai:ground(a+Vector3.new(0,1,0),1.5)
  for k=0,15 do
   local dir=CFrame.Angles(0,k*math.pi/8,0).LookVector
   local B=ai:ground(A+dir*9+Vector3.new(0,1,0),1.5)
   if math.abs(A.Y-B.Y)<1.5 and ai.clear(A+Vector3.new(0,1.2,0),B+Vector3.new(0,1.2,0)) and ai.clear(A,B) then near={A,B} break end
  end
  if near then break end
 end
 assert(far,"no far pair")
 ai.token.CFrame=CFrame.new(far[1])
 move(far[2]-Vector3.new(0,3.1,0))
 e.safe=0
 t=now()+3
 local attacked=false
 repeat task.wait(.1) if ai.state=="Hunt" then attacked=true end
  if ai.state=="Patrol" and (ai.token.Position-r.Position).Magnitude<14 then break end
 until now()>t
 local farD=(far[1]-far[2]).Magnitude
 assert(not attacked or (ai.token.Position-r.Position).Magnitude<14,"attacked from far")
 e.safe=now()+9999
 if near then
  ai:mode("Patrol") ai.patrolGoal={pos=near[1],giveUp=now()+30,wait=now()+30}
  ai.token.CFrame=CFrame.new(near[1])
  move(near[2]-Vector3.new(0,3.1,0))
  e.safe=0
  t=now()+2
  repeat task.wait(.05) until ai.state=="Hunt" or now()>t
  assert(ai.state=="Hunt","no attack up close")
  e.safe=now()+9999
  ai:rest(now(),0)
  table.insert(checks,string.format("no attack at %.0f studs, attacks at %.0f",farD,(near[1]-near[2]).Magnitude))
 else
  table.insert(checks,string.format("no attack at %.0f studs (no near pair to test)",farD))
 end
 -- 4. Bolts -----------------------------------------------------------------------------------------------------
 local d
 for _,x in H.doors do if x.room and not x.panel:GetAttribute("KeyRoom") then d=x break end end
 assert(d and d.bolt,"room door")
 local vol
 for _,o in slots:GetChildren() do if o.Name=="RoomVolume" and o:GetAttribute("Room")==d.room then vol=o break end end
 local roomSpot=(d.closed*CFrame.new(0,-3,-4.5)).Position
 local front=(d.closed*CFrame.new(0,-4.53,4)).Position
 move(front)
 H.trigger(d.bolt,p)
 assert(not d.bolted,"bolted from outside")
 move(roomSpot)
 assert(Castle.inRoom(d,r.Position),"room spot not in room")
 H.trigger(d.bolt,p)
 assert(d.bolted and d.panel:GetAttribute("Bolted") and not d.open and (not d.modifier or d.modifier.PassThrough==false),"bolt")
 move(front)
 local rat=d.panel:GetAttribute("RattleAt")
 H.trigger(d.panel.Use,p)
 assert(d.bolted and not d.open and d.panel:GetAttribute("RattleAt")~=rat,"outside use opened it")
 move(roomSpot)
 table.insert(checks,"bolts from inside only; outside it rattles")
 -- He comes for someone bolted in: rattles, lingers, leaves; they are never caught.
 e.safe=0
 ai:rest(now(),0)
 ai:hunt(now(),p,30,ai:ground(front+Vector3.new(0,1,0)+(front-roomSpot).Unit*14,1.5))
 local rattles,r0=0,d.panel:GetAttribute("RattleAt")
 t=now()+20
 repeat
  task.wait(.1)
  if d.panel:GetAttribute("RattleAt")~=r0 then rattles+=1 r0=d.panel:GetAttribute("RattleAt") end
  if not Castle.inRoom(d,r.Position) then move(roomSpot) end
 until (ai.state~="Hunt" and rattles>0) or now()>t
 assert(rattles>0 and ai.state~="Hunt" and e.status=="Playing" and d.bolted,"rattle: "..rattles.." "..ai.state.." "..e.status)
 e.safe=now()+9999
 table.insert(checks,string.format("he rattled the bolted door %d times and left",rattles))
 H.trigger(d.bolt,p)
 assert(not d.bolted,"unbolt from inside")
 H.trigger(d.bolt,p)
 assert(d.bolted,"re-bolt")
 move(front+Vector3.new(0,0,0)+(front-roomSpot).Unit*3)
 t=now()+6
 repeat task.wait(.2) until not d.bolted or now()>t
 assert(not d.bolted,"empty room stayed bolted")
 table.insert(checks,"unbolts from inside, and by itself once empty")
 -- 5. Key, drop, bus ---------------------------------------------------------------------------------------------
 local key=town["Bus Key"]["Bus key"]
 move(key.Position)
 H.trigger(key.Use,p)
 assert(p:GetAttribute("BusKey")==true and night:GetAttribute("KeyTaken") and night:GetAttribute("Climax")==true and ai.climaxOn,"key starts the run")
 table.insert(checks,"bus key starts the run")
 H.status(p,"Down")
 assert(p:GetAttribute("BusKey")==false and key:GetAttribute("Dropped") and key.Use.Enabled and night:GetAttribute("KeyHolder")=="","drop")
 local dropped=(key.Position-r.Position).Magnitude
 H.stand(p)
 e.safe=now()+9999
 night:SetAttribute("Arrival",now()-.1)
 task.wait(.6)
 move(board.Position+board.CFrame.LookVector*5)
 H.trigger(board.Use,p)
 assert(e.status=="Playing" and night:GetAttribute("BusUnlocked")==false,"boarded a locked bus")
 move(key.Position)
 H.trigger(key.Use,p)
 assert(p:GetAttribute("BusKey")==true,"pick up again")
 move(board.Position+board.CFrame.LookVector*5)
 H.trigger(board.Use,p)
 assert(night:GetAttribute("BusUnlocked")==true and e.status=="Escaped","unlock and board: "..e.status)
 table.insert(checks,string.format("caught carrier drops it (%.1f studs away), locked bus refuses, key unlocks it",dropped))
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local reporter=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
reporter.Source=[[
local remote=game.ReplicatedStorage:WaitForChild("Checks")
local gui=game.Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("FuseGame",60)
local panel=gui:WaitForChild("Panel")
local open=nil
local me=game.Players.LocalPlayer
while true do
 task.wait(.1)
 local id=me:GetAttribute("FuseId")
 if gui.Enabled and id and open~=id then
  task.wait(.3)
  local vp=workspace.CurrentCamera.ViewportSize
  local a,s=panel.AbsolutePosition,panel.AbsoluteSize
  local fits=a.X>=0 and a.Y>=0 and a.X+s.X<=vp.X and a.Y+s.Y<=vp.Y+40
  local kind=game.Players.LocalPlayer:GetAttribute("FuseOpen")
  remote:FireServer(("open %s fits %s [%.0fx%.0f] %s"):format(tostring(kind),tostring(fits),vp.X,vp.Y,panel:FindFirstChild("TextLabel") and panel:FindFirstChildWhichIsA("TextLabel").Text or ""))
  open=id
 end
end
]]
print("A_CASTLE",test:ExecuteMultiplayerTestAsync(1,"a_castle"))
