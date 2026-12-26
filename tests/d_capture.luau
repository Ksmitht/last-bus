-- Pass 4 (Opus-D): first catch = Down and crawling, rescue while crawling, final catch = Taken (anchored drag, then Out
-- and cleanup), token Act/Cry attributes, dry drag paths and lure spots near the fords, and the forgiving numbers.
-- Two players, Classic, test hook.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local Config=require(game.ReplicatedStorage.Config)
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(150,function() finish("timeout") end)
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,night,ai,now,playRoot,catch=H.crew,H.night,H.ai,H.now,H.playRoot,H.catch
 local V=Vector3.new
 local function flat(a,b) return ((b-a)*V(1,0,1)).Magnitude end
 -- 1. The forgiving numbers (notes/opus-d.md lists the old values).
 assert(Config.Unleash==240,"unleash "..tostring(Config.Unleash))
 assert(Config.Rescue.Window==50 and Config.Rescue.Solo==5 and Config.Rescue.Immunity==16,"rescue numbers")
 assert(Config.Chase.Lope==17 and Config.Chase.LopeLate==18 and Config.Chase.SlowFor==2 and Config.Chase.GiveUp==7,"chase numbers")
 assert(Config.Crawl.Speed==2.5 and Config.Taken.Duration==4.2 and Config.Lunge.Reach==5.2,"crawl/taken/lunge numbers")
 table.insert(checks,"numbers")
 H.startRound(2)
 repeat task.wait(.2) until H.active()
 local a,b=unpack(Players:GetPlayers())
 assert(a and b and playRoot(a) and playRoot(b),"two players did not spawn")
 assert(night:GetAttribute("Need")==2,"need for 2: "..tostring(night:GetAttribute("Need")))
 local nav={}
 for _,p in H.town.Nav:GetChildren() do if not p:GetAttribute("Ford") then table.insert(nav,p.Position) end end
 local mid=Vector3.zero
 for _,q in nav do mid+=q/#nav end
 table.sort(nav,function(x,y) return (x-mid).Magnitude<(y-mid).Magnitude end)
 local street=nav[1]
 local function place(p,pos,anchor)
  local r=playRoot(p)
  r.Anchored=anchor and true or false
  r.CFrame=CFrame.new(pos+V(0,3,0))
 end
 place(a,street,true)
 place(b,street+V(30,0,0),true)
 task.wait(1)
 -- 2. First catch: Down, crawling (unanchored, crawl speed, no jump), the rescue prompt rides the body.
 crew[a].safe=0
 local info=catch(a,street+V(3,0,0))
 assert(type(info)=="table" and not info.final,"first catch should not be final")
 assert(crew[a].status=="Down" and a:GetAttribute("Status")=="Down","down")
 local r=crew[a].root
 local hum=crew[a].hum
 assert(r and not r.Anchored,"downed root should be free to crawl")
 assert(a:GetAttribute("DownAt") and math.abs(a:GetAttribute("DownAt")-now())<1,"DownAt")
 task.wait(.5)
 assert(math.abs(hum.WalkSpeed-Config.Crawl.Speed)<.01,"crawl speed "..hum.WalkSpeed)
 assert((hum.UseJumpPower and hum.JumpPower or hum.JumpHeight)==0,"can jump while down")
 local deadline=a:GetAttribute("Deadline")
 assert(deadline and math.abs(deadline-now()-Config.Rescue.Window)<1.5,"rescue window "..tostring(deadline and deadline-now()))
 local prompt=crew[a].rescue
 assert(prompt and prompt.Parent and prompt:IsDescendantOf(a.Character),"rescue prompt on the body")
 -- Crawl a few studs: the prompt goes with him.
 r.CFrame=r.CFrame+V(0,0,6)
 task.wait(.3)
 assert(prompt.Parent and prompt:IsDescendantOf(a.Character),"prompt left behind")
 table.insert(checks,"down + crawling")
 -- 3. Rescue while crawling.
 place(b,r.Position+V(3,-3,0),true)
 H.trigger(prompt,b)
 assert(crew[a].status=="Playing" and crew[a].used,"rescue")
 assert(a:GetAttribute("StoodAt") and a:GetAttribute("DownAt")==nil,"StoodAt/DownAt")
 assert(crew[a].safe and crew[a].safe-now()>Config.Rescue.Immunity-1.5,"immunity "..tostring(crew[a].safe and crew[a].safe-now()))
 assert(not prompt.Parent,"rescue prompt kept")
 task.wait(.4)
 assert(hum.WalkSpeed>=12,"walk speed after rescue "..hum.WalkSpeed)
 assert(math.abs(hum.JumpHeight-Config.Jump.Height)<.01 and hum.JumpPower>0,"jump after rescue "..hum.JumpHeight)
 table.insert(checks,"rescue while crawling, jump back")
 -- 4. Act and Cry attributes on the token.
 local tok=ai.token
 ai:act("Lunge",street,.3)
 assert(tok:GetAttribute("Act")=="Lunge" and math.abs(tok:GetAttribute("ActAt")-now())<.5 and tok:GetAttribute("ActTarget")==street,"act")
 task.wait(.5)
 assert(tok:GetAttribute("Act")=="","act not cleared")
 assert(ai:cry("Howl",10,true)==true and tok:GetAttribute("Cry")=="Howl" and math.abs(tok:GetAttribute("CryAt")-now())<.5,"cry")
 assert(ai:cry("Shriek",10)==false and tok:GetAttribute("Cry")=="Howl","cries need 3 s between them")
 assert(ai:cry("Howl",10)==false,"same cry repeats too soon")
 table.insert(checks,"act + cry attributes")
 -- 4b. Distant cries: a new kind, far from every survivor, and the next one 15-30 s later.
 do
  local F=Config.FarCry
  local kinds,far={},math.huge
  for i=1,6 do
   ai.farAt=now()-1
   local stamp=tok:GetAttribute("FarCryAt")
   assert(ai:farCry(now())==true,"far cry "..i)
   assert(tok:GetAttribute("FarCryAt")~=stamp and typeof(tok:GetAttribute("FarCryPos"))=="Vector3","far cry attrs")
   local kind=tok:GetAttribute("FarCry")
   assert(kinds[#kinds]~=kind,"far cry repeated "..kind)
   table.insert(kinds,kind)
   local fp=tok:GetAttribute("FarCryPos")
   for _,q in game.Players:GetPlayers() do
    local r=q.Character and q.Character:FindFirstChild("HumanoidRootPart")
    if r and q:GetAttribute("Status")=="Playing" then far=math.min(far,((r.Position-fp)*Vector3.new(1,0,1)).Magnitude) end
   end
   local gap=ai.farAt-now()
   assert(gap>=F.Min-.1 and gap<=F.Max+.1,"far cry gap "..gap)
  end
  assert(far>=F.Near*.8-.5,"far cry too close "..far)
  table.insert(checks,string.format("far cries %s (nearest %.0f studs)",table.concat(kinds,","),far))
 end
 -- 5. Drag paths stay dry near every ford; lure spots never stand in the river.
 local wet=(Config.Wade or {}).Depth or .6
 local fords,dragged,lured=0,0,0
 for _,n in H.town.Nav:GetChildren() do
  if not n:GetAttribute("Ford") then continue end
  fords+=1
  for k=0,5 do
   local dir=Vector3.new(math.cos(k),0,math.sin(k))
   local start=n.Position+dir*10
   if H.wading(start)>wet then continue end
   local D=H.dragPath(start,start-dir*4,true)
   if D.Magnitude>.1 then
    dragged+=1
    assert(H.wading(start+D)<=wet,"drag ends in the river at "..tostring(start+D))
   end
  end
  for _=1,8 do
   local spot=ai:unseen(n.Position,30,26)
   if spot then lured+=1 assert(H.wading(spot)<=wet,"lure spot in the river "..tostring(spot)) end
  end
 end
 table.insert(checks,string.format("dry routes: %d fords, %d drags, %d lure spots",fords,dragged,lured))
 -- 6. Final catch: Taken. Anchored, dragged along TakenFrom -> TakenTo, then Out and cleaned up.
 place(a,street,true)
 place(b,street+V(40,0,0),true)
 task.wait(.3)
 crew[a].safe=0
 a:SetAttribute("LightOn",true)
 local from=street+V(-3,0,0)
 info=catch(a,from)
 assert(type(info)=="table" and info.final,"second catch should be final")
 assert(crew[a].status=="Taken" and a:GetAttribute("Status")=="Taken","taken: "..tostring(crew[a].status))
 assert(a:GetAttribute("LightOn")==false and a:GetAttribute("Revealed")~=true,"light/reveal while taken")
 local tf,tt,ta=a:GetAttribute("TakenFrom"),a:GetAttribute("TakenTo"),a:GetAttribute("TakenAt")
 assert(typeof(tf)=="Vector3" and typeof(tt)=="Vector3" and ta,"taken attributes")
 local D=(tt-tf)*V(1,0,1)
 assert(D.Magnitude<=Config.Taken.Distance+.1,"drag too long "..D.Magnitude)
 assert(H.taking()==1,"taking count")
 r=crew[a].root
 assert(r and r.Anchored,"taken root anchored")
 local p0=r.Position
 task.wait(Config.Taken.Hold+.1)
 assert(flat(r.Position,p0)<1,"moved during the hold")
 task.wait((Config.Taken.Duration-Config.Taken.Hold)*.6)
 local moved=flat(r.Position,p0)
 assert(D.Magnitude<1 or moved>D.Magnitude*.3,"not dragged: "..moved.." of "..D.Magnitude)
 assert(r.CFrame.UpVector.Y>.9,"root should stay upright")
 assert(H.wading(r.Position)<=wet,"dragged into the river")
 assert(night:GetAttribute("Phase")=="Night","night ended mid drag")
 local t=now()+4
 repeat task.wait(.1) until crew[a].status=="Out" or now()>t
 assert(crew[a].status=="Out" and a:GetAttribute("Status")=="Out","out after the drag")
 task.wait(.2)
 assert(not playRoot(a) and (a.Character==nil or a.Character.Parent==nil),"character not cleaned up")
 assert(H.taking()==0,"taking not cleared")
 assert(tok:GetAttribute("Cry")=="Taken","Taken cry")
 table.insert(checks,string.format("taken: drag %.1f studs, out, cleaned up",D.Magnitude))
 -- 7. Grid sizing (Classic): 1 + one per 3 players, 2..5 per district.
 local want={[1]=2,[2]=2,[6]=3,[9]=4,[12]=5,[30]=5}
 for n,need in want do
  H.resetGrid(n)
  assert(night:GetAttribute("Need")==need,n.." players need "..tostring(night:GetAttribute("Need")).." want "..need)
 end
 table.insert(checks,"grid sizes")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
print("D_CAPTURE",test:ExecuteMultiplayerTestAsync(2,"d_capture"))
