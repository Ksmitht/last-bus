-- Exploration in a real match with two clients: the built geometry (every prompt reachable from standing room, both hatch
-- landings clear), tonight's vans, notes, attic and cellar (time limit, rest, refusals), the distress signal with bonus
-- and charge, flashbang against the real Night Caller, glow stick, lockpick on a real door, the item row clear of the HUD
-- at six screen sizes, and the reset. Needs a place built with town.Field, PolishArt and Rounds.FieldAction.
-- Problems that don't stop the run are collected, so one run lists all of them.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0) cfg:SetAttribute("TownEvents",false)
cfg:SetAttribute("Field_InTests",true)
local report=Instance.new("RemoteEvent")
report.Name="FieldReport"
report.Parent=game.ReplicatedStorage
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local Book=require(game.ServerScriptService:WaitForChild("FieldBook"))
local Config=require(game.ReplicatedStorage.Config)
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local V=Vector3.new
local checks,bad,result={},{},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ")..(#bad>0 and " || PROBLEMS "..table.concat(bad,"; ") or "").." >> "..tostring(s))
end
task.delay(280,function() finish("timeout") end)
local function note(ok,what) if not ok then table.insert(bad,what) end return ok end
local function until_(what,f,limit)
 local t=os.clock()+(limit or 5)
 repeat if f() then return end task.wait(.1) until os.clock()>t
 error(what,0)
end
-- What each client heard on Night.Field ("Moved:Cellar:In"), what it saw, and the answer to the layout request.
local heard,saw,layout={},{},nil
local report=game.ReplicatedStorage.FieldReport
report.OnServerEvent:Connect(function(p,kind,x)
 if kind=="heard" then
  heard[p]=heard[p] or {}
  table.insert(heard[p],x)
 elseif kind=="saw" then
  saw[p]=saw[p] or {}
  saw[p][x]=true
 else layout=x end
end)
local function count(p,s)
 local n=0
 for _,x in heard[p] or {} do if x:sub(1,#s)==s then n+=1 end end
 return n
end
local function hears(p,s,limit) until_(p.Name.." did not hear "..s,function() return count(p,s)>0 end,limit) end
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local crew,ai,now,playRoot,night,town=H.crew,H.ai,H.now,H.playRoot,H.night,H.town
 local field=assert(town:FindFirstChild("Field"),"no town.Field in this place")
 assert(game.ServerScriptService.Rounds:FindFirstChild("FieldAction"),"Rounds.FieldAction is missing")
 local api=game.ServerScriptService:WaitForChild("Field"):WaitForChild("Test",10)
 assert(api,"Field.server did not start")
 -- Room for a standing person at a floor point.
 local over=OverlapParams.new()
 over.FilterType=Enum.RaycastFilterType.Include
 over.FilterDescendantsInstances={town}
 over.RespectCanCollide=true
 local function roomy(floor) return #workspace:GetPartBoundsInBox(CFrame.new(floor+V(0,2.8,0)),V(1.8,4.4,1.8),over)==0 end
 local function put(p,pos,look)
  local r=playRoot(p)
  r.Anchored=true
  r.CFrame=look and CFrame.lookAt(pos,V(look.X,pos.Y,look.Z)) or CFrame.new(pos)
 end
 -- Stand p on a free bit of floor from which the server accepts `part`'s prompt. Returns the root position.
 local function stand(p,part,owner)
  for _,d in {4,5.5,3,7} do
   for k=0,15 do
    local a=k*math.pi/8
    local floor=H.ground(part.Position+V(math.cos(a)*d,0,math.sin(a)*d),1,12)
    if floor and roomy(floor) then
     put(p,floor+V(0,3,0),part.Position)
     if api:Invoke("reach",p,part,owner) then return floor+V(0,3,0) end
    end
   end
  end
  return nil
 end
 -- 1. Before the night: everything built, everything off
 local names={"AtticIn","AtticOut","CellarIn","CellarOut","Note1","Note2","Note3","Note4","Note5"}
 local parts={}
 for _,n in names do table.insert(parts,(assert(field:FindFirstChild(n),"missing "..n))) end
 for _,n in {"Van1","Van2","Van3","Attic","Cellar"} do table.insert(parts,(assert(field:FindFirstChild(n) and field[n]:FindFirstChild("Cache"),"missing "..n..".Cache"))) end
 local function off(when) for _,x in parts do note(not x.Use.Enabled,"prompt on "..when..": "..x:GetFullName()) end end
 off("before the round")
 for i=1,3 do note(field["Van"..i]:GetAttribute("Active")==false,"Van"..i.." parked before the round") end
 for i=1,4 do
  local at=parts[i].Landing.WorldPosition
  local floor=H.ground(at,0,8)
  note(floor and math.abs(at.Y-floor.Y-3)<1.2,names[i].." landing is "..(floor and string.format("%.1f",at.Y-floor.Y) or "nowhere").." above the floor")
  note(floor and roomy(floor),names[i].." landing is blocked")
 end
 local s=api:Invoke("state")
 assert(s.rooms==2 and s.notes==5 and s.caches==5 and s.radio,"set up: "..s.rooms.." rooms, "..s.notes.." notes, "..s.caches.." caches")
 for _,n in {"Flashbang","Lockpick","GlowStick"} do
  local m=game.ReplicatedStorage:FindFirstChild("PolishArt") and game.ReplicatedStorage.PolishArt:FindFirstChild(n)
  note(m and m.PrimaryPart,"PolishArt."..n.." or its PrimaryPart is missing")
 end
 table.insert(checks,"geometry")
 -- 2. The night starts
 H.startRound(2)
 until_("round did not start",function() return H.active() and #Players:GetPlayers()>=2 end,40)
 local a,b=unpack(Players:GetPlayers())
 ai:rest(now(),1e6)
 for _,p in {a,b} do crew[p].safe=now()+1e6 end
 until_("no pockets",function() return a:GetAttribute("FieldRoom")=="" and b:GetAttribute("FieldRoom")=="" and field.Note1.Use.Enabled end)
 local empty,full={Flash=0,Pick=0,Glow=0},{Flash=2,Pick=2,Glow=3}
 local function carried(p) return p:GetAttribute("FieldFlash")+p:GetAttribute("FieldPick")+p:GetAttribute("FieldGlow") end
 s=api:Invoke("state")
 assert(#s.vans>=1 and #s.vans<=2,#s.vans.." vans in town")
 for i=1,3 do
  local van=field["Van"..i]
  local active=table.find(s.vans,van.Name)~=nil
  note(van.Cache.Use.Enabled==active,van.Name.." prompt")
  local solid,visible=0,0
  for _,o in van:GetDescendants() do
   if o:IsA("BasePart") then
    if o.CanCollide then solid+=1 end
    if o.Transparency<1 then visible+=1 end
   end
  end
  if active then note(solid>0 and visible>0,van.Name.." is parked but not there") else note(solid==0 and visible==0,van.Name.." should be gone: "..solid.." solid, "..visible.." visible") end
 end
 -- 3. Vans: from the ground beside them, one share each
 for i,name in s.vans do
  local van=field[name]
  api:Invoke("pocket",a,empty)
  if not note(stand(a,van.Cache,van),name.." cache can't be reached") then continue end
  note(api:Invoke("search",a,name)==true and carried(a)>0,name.." gave nothing")
  task.wait(.6)
  local had=carried(a)
  note(api:Invoke("search",a,name)==false and carried(a)==had,name.." gave the same person twice")
  if i==1 then
   api:Invoke("pocket",b,empty)
   put(b,playRoot(a).Position)
   note(api:Invoke("search",b,name)==true and carried(b)>0,name.." had nothing for the second person")
   put(b,playRoot(a).Position+V(0,0,60))
   task.wait(.6)
   note(api:Invoke("search",b,name)==false,name.." searched from 60 studs")
  end
 end
 hears(a,"Found")
 assert(night:GetAttribute("FieldCoil")==true,"no antenna coil in "..table.concat(s.vans,"+")..", it is in "..tostring(s.coil))
 hears(b,"Signal:Coil")
 table.insert(checks,table.concat(s.vans,"+").." searched")
 -- 4. Notes
 local read=0
 for i=1,5 do
  task.wait(.6)
  if note(stand(a,field["Note"..i]),"Note"..i.." can't be reached") and note(api:Invoke("read",a,i)==true,"Note"..i.." can't be read") then
   read+=1
   hears(a,"Note:"..i)
  end
 end
 note(night:GetAttribute("FieldNotes")==read,"note count "..tostring(night:GetAttribute("FieldNotes")))
 table.insert(checks,read.." notes")
 -- 5. The cellar: refusals, crystal, time limit, rest
 local function into(p,name)
  task.wait(.9)
  api:Invoke("rested",p)
  assert(stand(p,field[name.."In"]),name.."In can't be reached")
  assert(api:Invoke("enter",p,name)==true,"can't enter the "..name)
  assert((playRoot(p).Position-field[name.."Out"].Landing.WorldPosition).Magnitude<3,name..": arrived somewhere else")
  assert(p:GetAttribute("FieldRoom")==name and p:GetAttribute("FieldLeave")>now(),name.." attributes")
 end
 assert(stand(a,field.CellarIn),"CellarIn can't be reached")
 local token,home=ai.token,ai.token.CFrame
 token.CFrame=CFrame.new(playRoot(a).Position+V(12,0,0))
 token:SetAttribute("Mode","Hunt")
 local slipped=api:Invoke("enter",a,"Cellar")
 token:SetAttribute("Mode","Quiet")
 token.CFrame=home
 assert(slipped==false,"slipped into the cellar mid-chase")
 hears(a,"No:Chased")
 a:SetAttribute("BusKey",true)
 slipped=api:Invoke("enter",a,"Cellar")
 a:SetAttribute("BusKey",false)
 assert(slipped==false,"took the bus key into the cellar")
 hears(a,"No:Key")
 into(a,"Cellar")
 hears(a,"Moved:Cellar:In")
 note(H.sense(a)==nil,"the Night Caller senses someone in the cellar")
 assert(stand(a,field.Cellar.Cache,field.Cellar),"the cellar cache can't be reached")
 api:Invoke("pocket",a,empty)
 assert(api:Invoke("search",a,"Cellar")==true and night:GetAttribute("FieldCrystal")==true,"no crystal in the cellar")
 note(carried(a)>=2,"the cellar cache gave "..carried(a))
 assert(stand(a,field.CellarOut),"CellarOut can't be reached")
 api:Invoke("hurry",a,2)
 hears(a,"Warn:Cellar")
 hears(a,"Moved:Cellar:Forced")
 assert(a:GetAttribute("FieldRoom")=="" and (playRoot(a).Position-field.CellarIn.Landing.WorldPosition).Magnitude<3,"the time limit left them inside")
 task.wait(.9)
 stand(a,field.CellarIn)
 assert(api:Invoke("enter",a,"Cellar")==false,"straight back in without a rest")
 hears(a,"No:Rest")
 table.insert(checks,"cellar")
 -- 6. The attic: radio, bonus and charge for both, and the way out
 Book.Tune={Base=4,Note=0,Least=4,Reach=Book.Tune.Reach}
 into(a,"Attic")
 assert(stand(a,field.Attic.Cache,field.Attic),"the attic cache can't be reached")
 for _,p in {a,b} do crew[p].battery=40 end
 api:Invoke("search",a,"Attic")
 hears(a,"Tuning")
 until_("the signal was not sent",function() return night:GetAttribute("FieldSent")==true end,9)
 for _,p in {a,b} do
  assert(p:GetAttribute("FieldBonus")==Book.Tickets,p.Name.." bonus "..tostring(p:GetAttribute("FieldBonus")))
  hears(p,"Signal:Sent")
  note(crew[p].battery>40+Config.Reward-8,p.Name.." battery "..math.floor(crew[p].battery).." after the reward")
 end
 assert(stand(a,field.AtticOut),"AtticOut can't be reached")
 assert(api:Invoke("exit",a,"Attic")==true and a:GetAttribute("FieldRoom")=="","can't leave the attic")
 assert((playRoot(a).Position-field.AtticIn.Landing.WorldPosition).Magnitude<3,"left the attic to somewhere else")
 table.insert(checks,"signal sent")
 -- 7. The item row, with everything in it
 api:Invoke("pocket",b,full)
 task.wait(.5)
 report:FireClient(b,"layout")
 until_("no layout answer",function() return layout end,20)
 for _,x in layout.problems do note(false,x) end
 table.insert(checks,"row at "..layout.sizes.." sizes")
 -- 8. Throwing, in the open: two level points 16 studs apart with sky above
 local spots={}
 for _,n in H.nav() do
  local p1=H.ground(n.Position,3,20)
  if not p1 or not roomy(p1) or workspace:Raycast(p1+V(0,1,0),V(0,60,0),H.rays()) then continue end
  for k=0,3 do
   local dir=V(math.cos(k*math.pi/2),0,math.sin(k*math.pi/2))
   local p2=H.ground(p1+dir*16,3,20)
   if p2 and math.abs(p2.Y-p1.Y)<1 and roomy(p2) and ai.clear(p1+V(0,3,0),p2+V(0,3,0)) then table.insert(spots,{p1,p2,dir}) break end
  end
  if #spots>=4 then break end
 end
 assert(#spots>0,"no open ground found for the throws")
 local look=(spots[1][3]-V(0,.35,0)).Unit
 put(a,spots[1][1]+V(0,3,0),spots[1][2])
 put(b,spots[1][1]+V(0,3,0)-spots[1][3]*4,spots[1][2])
 api:Invoke("pocket",a,full)
 assert(api:Invoke("throw",a,"Glow",look)==true and a:GetAttribute("FieldGlow")==2,"glow stick not thrown")
 assert(api:Invoke("throw",a,"Glow",look)==false,"no pause between throws")
 until_("the glow stick did not land",function() return #workspace.FieldLoose:GetChildren()==1 end,6)
 local stick=workspace.FieldLoose:GetChildren()[1]
 local floor=H.ground(stick:GetPivot().Position,2,6)
 note(floor and math.abs(stick:GetPivot().Position.Y-floor.Y)<.8,"the glow stick hangs in the air")
 note(stick:FindFirstChildWhichIsA("PointLight",true),"the glow stick gives no light")
 local blinded=false
 for _,x in spots do
  put(a,x[1]+V(0,3,0),x[2])
  put(b,x[1]+V(0,3,0)-x[3]*4,x[2])
  api:Invoke("pocket",a,full)
  task.wait(1)
  local before=count(a,"Hit")
  ai:hunt(now(),a,20,ai:ground(x[2]+V(0,1,0),1))
  task.wait(.15)
  assert(api:Invoke("throw",a,"Flash",(x[3]-V(0,.35,0)).Unit)==true and a:GetAttribute("FieldFlash")==1,"flashbang not thrown")
  local t=os.clock()
  repeat task.wait(.1) blinded=count(a,"Hit")>before until blinded or os.clock()-t>3
  if blinded then
   note((ai.token:GetAttribute("BlindedUntil") or 0)>now(),"a hit, but he isn't blinded")
   break
  end
  ai:rest(now(),1e6)
 end
 ai:rest(now(),1e6)
 assert(blinded,"the flashbang never hit him in "..#spots.." tries")
 for _,k in {"flying","flash"} do until_("client never saw "..k,function() return saw[b] and saw[b][k] end) end
 table.insert(checks,"glow stick and flashbang")
 -- 9. A lockpick on a real locked door
 local opened,tried=nil,0
 for _,d in H.doors do
  if not d.lockId or d.room or d.bolt or d.open or d.panel:GetAttribute("Locked")~=true then continue end
  tried+=1
  if not stand(a,d.panel,d.panel.Parent) then continue end
  api:Invoke("pocket",a,{Pick=1})
  -- FieldUse clears on the server before the client's report of the outcome arrives, so wait for that report too.
  local function outcomes() return count(a,"Picked")+count(a,"PickFail")+count(a,"PickStop") end
  local before,picked=outcomes(),count(a,"Picked")
  assert(api:Invoke("pick",a)==true and a:GetAttribute("FieldUse")=="Pick","the lockpick did not start on "..d.site)
  until_("picking never ended",function() return a:GetAttribute("FieldUse")=="" end,Book.PickTime+3)
  until_("no answer about the lock on "..d.site,function() return outcomes()>before end)
  if count(a,"Picked")>picked then opened=d break end
 end
 assert(opened,"no locked door could be picked ("..tried.." tried)")
 assert(opened.panel:GetAttribute("Locked")~=true and a:GetAttribute("FieldPick")==0,"picked "..opened.site..", but locked or pick kept")
 table.insert(checks,"picked "..opened.site)
 -- 10. The end: the bonus stays readable at Results, the rest goes; the next night starts clean
 night:SetAttribute("Ends",now())
 until_("no results",function() return night:GetAttribute("Phase")=="Results" end,25)
 for _,p in {a,b} do assert(p:GetAttribute("FieldBonus")==Book.Tickets,"bonus gone before Results") end
 task.wait(.5)
 off("at Results")
 note(#workspace.FieldLoose:GetChildren()==0,"glow sticks left over")
 note(carried(a)==0 and carried(b)==0,"pockets kept")
 until_("no lobby",function() return night:GetAttribute("Phase")=="Lobby" end,25)
 H.startRound(2)
 until_("second round did not start",function() return H.active() and field.Note1.Use.Enabled end,40)
 for _,p in {a,b} do assert(p:GetAttribute("FieldBonus")==0,"bonus kept into the next night") end
 assert(not night:GetAttribute("FieldSent") and not night:GetAttribute("FieldCoil") and night:GetAttribute("FieldNotes")==0,"signal kept into the next night")
 table.insert(checks,"reset")
end)
finish(ok and (#bad==0 and "OK" or "FAIL "..#bad.." problems") or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="FieldReporter"
client.Source=[=[
local me=game.Players.LocalPlayer
local report=game.ReplicatedStorage:WaitForChild("FieldReport")
local remote=game.ReplicatedStorage:WaitForChild("Night"):WaitForChild("Field")
remote.OnClientEvent:Connect(function(...)
 local t={}
 for i=1,math.min(3,select("#",...)) do t[i]=tostring((select(i,...))) end
 report:FireServer("heard",table.concat(t,":"))
end)
local pg=me:WaitForChild("PlayerGui")
local gui,hud=pg:WaitForChild("LastBusField"),pg:WaitForChild("LastBus")
task.spawn(function()
 local props,sheet=workspace:WaitForChild("FieldFX"),pg:WaitForChild("LastBusFieldFX"):WaitForChild("Sheet")
 props.ChildAdded:Connect(function() report:FireServer("saw","flying") end)
 sheet:GetPropertyChangedSignal("Visible"):Connect(function()
  -- Black is the fade through a hatch, bright is a flashbang.
  if sheet.Visible and sheet.BackgroundColor3.G>.4 then report:FireServer("saw","flash") end
 end)
end)
-- The row must be on screen and clear of every HUD panel, the supplies, the chat window and the jump button.
report.OnClientEvent:Connect(function()
 local root=hud:WaitForChild("Root")
 local problems={}
 local sizes={{1920,1080,false},{1280,720,false},{1024,768,false},{844,390,true},{1024,768,true},{1280,720,true}}
 local function rect(o)
  local p,s=o.AbsolutePosition-root.AbsolutePosition,o.AbsoluteSize
  return {p.X,p.Y,s.X,s.Y}
 end
 local function meets(p,q) return p[1]<q[1]+q[3]-1 and q[1]<p[1]+p[3]-1 and p[2]<q[2]+q[4]-1 and q[2]<p[2]+p[4]-1 end
 for _,z in sizes do
  local W,H=z[1],z[2]-58
  local tag=z[1].."x"..z[2]..(z[3] and " touch" or "")
  hud:SetAttribute("ForceTouch",z[3])
  hud:SetAttribute("TestViewport",Vector2.new(W,H))
  task.wait(.9)
  local taken={}
  for _,o in root:GetChildren() do
   if o:IsA("GuiObject") and o:GetAttribute("Panel") and o.Visible and o.AbsoluteSize.X>0 then table.insert(taken,{o.Name,rect(o)}) end
  end
  local other=pg:FindFirstChild("LastBusSupplies")
  if other and other.Enabled then
   for _,o in other.Tray.Row:GetChildren() do
    if o:IsA("GuiObject") and o.Visible then table.insert(taken,{"supplies "..o.Name,rect(o)}) end
   end
  end
  local chat=hud:GetAttribute("ChatZone")
  if z[3] then
   local small=math.min(z[1],z[2])<=500
   local js=small and 70 or 120
   table.insert(taken,{"jump button",{z[1]-(small and 95 or 170),z[2]-(small and 90 or 210)-58,js,js}})
  elseif typeof(chat)=="Vector2" and chat.X>0 then table.insert(taken,{"chat",{0,0,chat.X,chat.Y}}) end
  local shown=0
  for _,chip in gui.Row:GetChildren() do
   if not chip:IsA("GuiObject") or not chip.Visible then continue end
   shown+=1
   local r=rect(chip)
   if r[1]<-1 or r[2]<-1 or r[1]+r[3]>W+1 or r[2]+r[4]>H+1 then table.insert(problems,tag.." "..chip.Name.." off-screen") end
   for _,o in taken do if meets(r,o[2]) then table.insert(problems,tag.." "..chip.Name.."×"..o[1]) end end
  end
  if not gui.Enabled or shown<4 then table.insert(problems,tag.." shows "..shown.." of 4 chips") end
 end
 hud:SetAttribute("TestViewport",nil)
 hud:SetAttribute("ForceTouch",nil)
 report:FireServer("layout",{problems=problems,sizes=#sizes})
end)
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("P_FIELD",test:ExecuteMultiplayerTestAsync(2,"p_field"))
