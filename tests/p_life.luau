-- ValleyLife with two clients: nothing runs in the depot; signs, televisions, hidden writing and hums follow the lamps of
-- their district; car alarms, curtains, newspapers, a teammate's breath and lightning; what Low quality and Reduce flicker
-- take away; the drawn static and the looped stand-ins when the snow texture, the hum or the hiss is missing; and
-- everything is put back after the night. Needs a place built with town.Details, PolishArt and OpeningArt.
local test=game:GetService("StudioTestService")
workspace:SetAttribute("LastBusTest",true)
local cfg=game.ReplicatedStorage.Config
cfg:SetAttribute("Intro",0) cfg:SetAttribute("Modifier","None") cfg:SetAttribute("Difficulty","Normal")
cfg:SetAttribute("Results",3) cfg:SetAttribute("Glimpses",0)
cfg:SetAttribute("EventGapMin",900) cfg:SetAttribute("EventGapMax",901)
cfg:SetAttribute("EncounterFirst",900)
for _,name in {"LifeReport","LifeOrder"} do
 local remote=Instance.new("RemoteEvent")
 remote.Name=name
 remote.Parent=game.ReplicatedStorage
end
local runner=Instance.new("Script")
runner.Name="TestRunner"
runner.Source=[=[
local H=require(game.ServerScriptService:WaitForChild("Hook"))
local test=game:GetService("StudioTestService")
local Storage=game.ReplicatedStorage
local V=Vector3.new
local checks,result={},false
local function finish(s)
 if result then return end
 result=true
 test:EndTest(table.concat(checks," | ").." >> "..tostring(s))
end
task.delay(330,function() finish("timeout") end)
local seen={}
Storage.LifeReport.OnServerEvent:Connect(function(p,s) seen[p]=s end)
local function order(p,...) Storage.LifeOrder:FireClient(p,...) end
local function dump(s)
 local list={}
 for k,v in s or {} do table.insert(list,k.."="..tostring(v)) end
 table.sort(list)
 return table.concat(list," ")
end
-- Waits until test(report) holds for this player, or fails with the last report.
local function expect(p,label,limit,f)
 local stop=os.clock()+limit
 repeat task.wait(.1) until (seen[p] and f(seen[p])) or os.clock()>stop
 assert(seen[p] and f(seen[p]),label.." ("..dump(seen[p])..")")
end
repeat task.wait() until H.ready
assert(H.waitTerrain(60) or workspace:GetAttribute("TerrainReady")==nil,"TerrainReady not set within 60 s")
local ok,err=pcall(function()
 local night,town,now=H.night,H.town,H.now
 local details=town:FindFirstChild("Details")
 assert(details and Storage:FindFirstChild("PolishArt") and Storage:FindFirstChild("OpeningArt"),"this place lacks Details, PolishArt or OpeningArt")
 -- 1. The depot
 repeat task.wait(.1) until #game.Players:GetPlayers()==2
 local a,b=table.unpack(game.Players:GetPlayers())
 for _,p in {a,b} do expect(p,"active in the depot",25,function(s) return s.Live==false and s.pieces==0 and s.moved<.01 end) end
 table.insert(checks,"depot quiet")
 H.startRound(2)
 repeat task.wait(.2) until H.active()
 H.ai:rest(now(),999)
 for _,p in {a,b} do H.crew[p].safe=now()+999 end
 night:SetAttribute("Weather","FullMoon") -- no strikes of its own
 local function stand(p,pos,at)
  local root=H.playRoot(p)
  root.Anchored=true
  local g=H.ground(pos,3) or pos-V(0,3,0)
  local feet=g+V(0,3,0)
  root.CFrame=CFrame.lookAt(feet,V(at.X,feet.Y,at.Z))
 end
 local function lamps(i,on)
  for _,lamp in H.lamps do
   if lamp:GetAttribute("Circuit")~=i or lamp.Name=="Mast beacon" then continue end
   for _,o in lamp:GetDescendants() do if o:IsA("Light") then o.Enabled=on end end
  end
  H.powered[i]=on
  night:SetAttribute("Lit"..i,on)
 end
 local function find(name,circuit)
  for _,p in details:GetChildren() do
   if p.Name==name and (not circuit or p:GetAttribute("Circuit")==circuit) then return p end
  end
  error("no "..name.." in Details")
 end
 -- The nearest open spot on the walking routes at least near studs away.
 local function spot(pos,near)
  local best,bd
  for _,q in H.nav() do
   local d=(q.Position-pos).Magnitude
   if d>=near and (not bd or d<bd) and not q:GetAttribute("Ford") and not q:GetAttribute("Indoor")
    and not workspace:Raycast(q.Position,V(0,45,0),H.rays()) then best,bd=q.Position,d end
  end
  return best,bd
 end
 for i=1,3 do lamps(i,false) end
 -- 2. A television and hidden writing in district 2
 local tv=find("Television",2)
 local secret=find("Secret",2)
 stand(a,tv.Position+tv.CFrame.LookVector*8,tv.Position)
 stand(b,tv.Position+tv.CFrame.LookVector*8+tv.CFrame.RightVector*4,tv.Position)
 order(a,"Watch",tv,secret)
 expect(a,"not dark without power",8,function(s) return s.Live and s.Screens==0 and s.Secrets==0 and not s.picture and not s.writing end)
 lamps(2,true)
 expect(a,"no television",10,function(s) return s.Screens>=1 and s.Screens<=2 and s.picture and s.bright end)
 -- A hidden Studio window may never load pictures. Drawn static must be there exactly as long as the picture isn't.
 local limit=os.clock()+6
 repeat task.wait(.1) until seen[a].snow or os.clock()>limit
 expect(a,"static picture and drawn static disagree",3,function(s) return s.snow~=s.drawn end)
 local loaded=seen[a].snow
 table.insert(checks,loaded and "static picture loaded" or "static picture not loaded, drawn instead")
 -- Take the texture away: the static is drawn, opaque and moving.
 order(a,"Texture",false)
 -- Long enough to outlast a scheduled transmission, which thins the static.
 expect(a,"no static without the texture",12,function(s) return not s.snow and s.drawn and s.veil<.4 end)
 order(a,"Still")
 expect(a,"the drawn static stands still",3,function(s) return s.slid>.1 end)
 assert(seen[a].staticParts<=30,"drawn static has "..seen[a].staticParts.." instances")
 -- Reduce flicker: it only creeps.
 order(a,"Me","ReduceFlicker",true)
 task.wait(1)
 order(a,"Still")
 task.wait(2)
 assert(seen[a].drawn and seen[a].slid>0 and seen[a].slid<.03,"gentle drawn static: "..dump(seen[a]))
 order(a,"Me","ReduceFlicker",nil)
 table.insert(checks,"drawn static")
 -- The same for the sound of it
 order(a,"Lose","RadioStatic")
 expect(a,"no hiss without the recording",8,function(s) return s.hiss end)
 table.insert(checks,"hiss stand-in")
 expect(a,"hidden writing did not appear",10,function(s) return s.Secrets>0 and s.writing end)
 for _,name in {"Hall","Stop","House"} do
  order(a,"Folder","Footage",name)
  expect(a,"no footage "..name,4,function(s) return s.Broadcast==name and s.film and s.drawn and s.veil>.5 and (name=="House" or s.actor) end)
  expect(a,name.." never ended",12,function(s) return s.Broadcast~=name end)
 end
 order(a,"Texture",true)
 if loaded then expect(a,"the texture never came back",5,function(s) return s.snow and not s.drawn end) end
 lamps(2,false)
 expect(a,"television or writing outlived the power",4,function(s) return s.Screens==0 and s.Secrets==0 and not s.picture and not s.writing end)
 table.insert(checks,"television, footage, secret")
 -- 3. Signs, vending machines, hum
 local sign=find("ShopLight",1)
 local vend=find("VendGlow",1)
 stand(a,(vend.CFrame*CFrame.new(0,0,5)).Position,vend.Position)
 order(a,"Watch",tv,secret,sign,vend)
 expect(a,"a sign shines without power",6,function(s) return s.Signs==0 and not s.sign and not s.vend end)
 lamps(1,true)
 expect(a,"signs did not light",10,function(s) return s.sign and s.vend and s.Signs>=2 and s.SignLights>=1 and s.SignLights<=4 end)
 expect(a,"nothing hums",8,function(s) return s.Hums>=1 and s.Hums<=3 end)
 table.insert(checks,seen[a].noHum and "signs (hum recording did not load)" or "signs and hum")
 order(a,"Lose","Hum")
 expect(a,"no hum without the recording",8,function(s) return s.Hums>=1 and s.Hums<=3 and s.hum end)
 table.insert(checks,"hum stand-in")
 lamps(1,false)
 expect(a,"signs outlived the power",4,function(s) return s.Signs==0 and not s.sign and not s.vend end)
 -- 4. Alarm: lights and sound from the same car
 local cars={}
 for _,m in town.Streets:GetChildren() do if m.Name=="Abandoned sedan" then table.insert(cars,m) end end
 assert(#cars>0,"no abandoned cars")
 local car=cars[1]
 stand(a,(car.Body.CFrame*CFrame.new(0,3,24)).Position,car.Body.Position)
 order(a,"Car",car.Body.Position)
 expect(a,"the car is not known",10,function(s) return s.Cars>=1 and s.Beams<=2 end)
 night.TownEvent:FireAllClients("Alarm",car.Body.Position+V(4,0,2))
 local rang=os.clock()
 expect(a,"no alarm lights",3,function(s) return s.Alarm==1 and s.lens and s.Beams>=1 end)
 expect(a,"the alarm does not sound at the car",3,function(s) return s.siren and s.siren<3 end)
 local function lasts(label)
  task.wait(math.max(0,rang+6.5-os.clock()))
  -- Polled: the lamps are dark for a moment in every flash.
  expect(a,label..": lights and sound do not last together",1.5,function(s) return s.Alarm==1 and s.lens and s.siren and s.siren<3 end)
  expect(a,label.." never stopped",6,function(r) return r.Alarm==0 and not r.siren end)
 end
 local voice=seen[a].voice
 lasts("the alarm")
 table.insert(checks,"alarm ("..voice..")")
 -- The same without the recording, and while the car hasn't streamed in: the sound is where the server says, no other
 -- car answers, and the right one does once it is there.
 order(a,"Lose","Alarm")
 order(a,"Away",car)
 task.wait(2) -- longer than ValleyCars takes to look again
 night.TownEvent:FireAllClients("Alarm",car.Body.Position)
 rang=os.clock()
 expect(a,"no alarm without the recording",3,function(s) return s.siren and s.siren<.1 and s.voice=="stand-in" end)
 task.wait(1)
 assert(seen[a].Alarm==0,"another car took the alarm: "..dump(seen[a]))
 order(a,"Back")
 expect(a,"the car does not answer once it is there",3,function(s) return s.Alarm==1 and s.lens end)
 lasts("the stand-in alarm")
 table.insert(checks,"alarm stand-in, late car")
 -- An event 30 studs from any car: nothing is dragged over to it.
 local lone
 for i=0,23 do
  local p=car.Body.Position+CFrame.Angles(0,math.rad(i*15),0)*V(0,0,30)
  local clear=true
  for _,m in cars do if ((m.Body.Position-p)*V(1,0,1)).Magnitude<15 then clear=false end end
  if clear then lone=p break end
 end
 assert(lone,"no clear place near the car")
 order(a,"Car",lone)
 night.TownEvent:FireAllClients("Alarm",lone)
 expect(a,"the alarm moved to a car it does not belong to",3,function(s) return s.siren and s.siren<.1 end)
 task.wait(1)
 assert(seen[a].Alarm==0 and seen[a].siren and seen[a].siren<.1,"a distant car took the alarm: "..dump(seen[a]))
 table.insert(checks,"no wrong car")
 -- 5. Curtains and newspapers, from the street
 local curtain=find("Curtain")
 local street,away=spot(curtain.Position,14)
 assert(street and away<55,"no street spot near a curtain")
 stand(a,street,curtain.Position)
 stand(b,street+V(6,0,0),curtain.Position)
 order(a,"Reset")
 expect(a,"curtains hang still",10,function(s) return s.Curtains>=1 and s.Curtains<=10 and s.swing>.004 end)
 task.wait(3)
 assert(seen[a].swing<.35,"a curtain swings "..seen[a].swing.." rad")
 expect(a,"no newspaper in 30 s",30,function(s) return s.Papers>=1 and s.papers>=1 end)
 assert(seen[a].Papers<=5 and seen[a].solid==0,"newspapers: "..dump(seen[a]))
 table.insert(checks,("curtains %.3f rad, newspapers"):format(seen[a].swing))
 -- 6. Breath of the other player only
 expect(a,"a teammate has no breath",5,function(s) return s.Breaths==1 end)
 order(a,"Hide",b,true)
 expect(a,"breath gives a hiding teammate away",3,function(s) return s.Breaths==0 end)
 order(a,"Hide",b,false)
 table.insert(checks,"breath")
 -- 7. Lightning. The figures need open ground with a clear view, so try several places.
 local shown,tries=false,0
 local nav=H.nav()
 local rng=Random.new(11)
 for _=1,45 do
  local q=nav[rng:NextInteger(1,#nav)]
  if q:GetAttribute("Ford") or workspace:Raycast(q.Position,V(0,45,0),H.rays()) then continue end
  tries+=1
  local angle=rng:NextNumber(0,math.pi*2)
  stand(a,q.Position,q.Position+V(math.cos(angle),0,math.sin(angle))*10)
  task.wait(.8)
  order(a,"Strike")
  local before=seen[a].Strikes
  expect(a,"no strike",3,function(s) return s.Strikes>before end)
  task.wait(2)
  local s=seen[a]
  assert(s.pulses>=1 and s.pulses<=2,"a strike has "..s.pulses.." flashes")
  assert(s.restored,"lightning did not give the light back: "..dump(s))
  assert(s.Figures==0 and s.standing==0,"figures stayed after the flash")
  assert(s.solid==0,"a figure can be touched")
  if s.nearest then
   assert(s.nearest>26,"a figure stood "..s.nearest.." studs away")
   shown=true
   table.insert(checks,("lightning, figure at %d studs (%d tries)"):format(s.nearest,tries))
   break
  end
 end
 assert(shown,"no figure in "..tries.." strikes")
 -- 8. Reduce flicker: one weak swell
 order(a,"Me","ReduceFlicker",true)
 task.wait(.5)
 order(a,"Strike")
 task.wait(3)
 assert(seen[a].pulses==1 and seen[a].flash>0 and seen[a].flash<=.45 and seen[a].restored,"gentle strike: "..dump(seen[a]))
 order(a,"Me","ReduceFlicker",nil)
 table.insert(checks,"reduce flicker")
 -- 9. Low quality at the busiest place
 for i=1,3 do lamps(i,true) end
 stand(a,tv.Position+tv.CFrame.LookVector*8,tv.Position)
 stand(b,tv.Position+tv.CFrame.LookVector*8+tv.CFrame.RightVector*4,tv.Position)
 expect(a,"light budget",10,function(s) return s.Screens>=1 and s.lights<=8 end)
 table.insert(checks,"lights "..seen[a].lights)
 order(a,"Me","LowQuality",true)
 expect(a,"low quality budget",8,function(s)
  return s.Screens==1 and s.Breaths==0 and s.Curtains<=4 and s.Beams<=1 and s.SignLights<=2 and s.Hums<=1 and s.lights<=4
 end)
 table.insert(checks,"low "..seen[a].lights)
 order(a,"Me","LowQuality",nil)
 -- 10. Nothing outlives the night
 night:SetAttribute("Ends",now())
 limit=now()+25
 repeat task.wait(.1) until night:GetAttribute("Phase")=="Lobby" or now()>limit
 for _,p in {a,b} do
  expect(p,"left over after the night",8,function(s)
   return s.Live==false and s.pieces==0 and s.moved<.01 and s.standing==0 and not s.picture and not s.writing
  end)
  assert(seen[p].errors=="","client errors: "..seen[p].errors)
 end
 table.insert(checks,"cleaned up")
end)
finish(ok and "OK" or err)
]=]
runner.Parent=game.ServerScriptService
local client=Instance.new("LocalScript")
client.Name="LifeReporter"
client.Source=[=[
local Lighting=game:GetService("Lighting")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local me=game:GetService("Players").LocalPlayer
local folder=workspace:WaitForChild("Valley life")
local town=workspace:WaitForChild("Briar Glen")
local Score=require(Storage:WaitForChild("Score"))
local errors=""
game:GetService("LogService").MessageOut:Connect(function(text,kind)
 if text:find("Last Bus valley life",1,true) or (kind==Enum.MessageType.MessageError and text:find("Valley%u")) then errors=text end
end)
local homes={}
local function curtain(p) if p.Name=="Curtain" then homes[p]=p.CFrame end end
local details=town:WaitForChild("Details",20)
if details then
 for _,p in details:GetChildren() do curtain(p) end
 details.ChildAdded:Connect(curtain)
end
local tv,secret,sign,vend,car
local swing=0
local base,pulses,flash,nearest,rising={},0,0,nil,false
local orders={}
function orders.Watch(...) tv,secret,sign,vend=... end
function orders.Car(pos) car=pos end
-- Takes a car away on this client only, as if it hadn't streamed in.
local gone,home
function orders.Away(m)
 gone,home=m,m.Parent
 m.Parent=nil
end
function orders.Back() gone.Parent=home end
function orders.Reset() swing=0 end
function orders.Folder(name,value) folder:SetAttribute(name,value) end
function orders.Me(name,value) me:SetAttribute(name,value) end
function orders.Hide(p,on) p:SetAttribute("Hiding",on and "Test" or nil) end
-- Without the texture every snow layer of the watched set points at a file that doesn't exist.
local textures={}
local missing=false
function orders.Texture(on) missing=not on end
function orders.Lose(name) Score.fail(name) end
local slid,last=0,nil
function orders.Still() slid,last=0,nil end
-- True if a looped source of this name is playing its bundled stand-in audibly.
local function stands(name)
 for _,p in folder:GetChildren() do
  local s=p.Name==name.." source" and p:FindFirstChildWhichIsA("Sound",true)
  if s and s.SoundId=="rbxasset://sounds/action_falling.ogg" and s.Looped and s.IsLoaded and s.Playing and s.Volume>.01 then return true end
 end
 return false
end
function orders.Strike()
 base={FogColor=Lighting.FogColor,OutdoorAmbient=Lighting.OutdoorAmbient}
 pulses,flash,nearest,rising=0,0,nil,false
 folder:SetAttribute("Strike",true)
end
Storage:WaitForChild("LifeOrder").OnClientEvent:Connect(function(name,...) orders[name](...) end)
local function figures()
 local list={}
 local stage=workspace:FindFirstChild("Valley figures")
 for _,m in stage and stage:GetChildren() or {} do if m:IsA("Model") then table.insert(list,m) end end
 return list
end
local touched=0
Run.RenderStepped:Connect(function()
 local grade=Lighting:FindFirstChild("Lightning")
 local level=grade and grade.Enabled and grade.Brightness/.12 or 0
 flash=math.max(flash,level)
 if level>.25 and not rising then
  rising=true
  pulses+=1
 elseif level<.12 then rising=false end
 for _,m in figures() do
  local d=((m:GetPivot().Position-workspace.CurrentCamera.CFrame.Position)*Vector3.new(1,0,1)).Magnitude
  nearest=math.min(nearest or d,d)
  for _,o in m:GetDescendants() do if o:IsA("BasePart") and (o.CanCollide or o.CanTouch or o.CanQuery) then touched+=1 end end
 end
end)
local function lit(p) return p~=nil and p.Material==Enum.Material.Neon end
while task.wait(.12) do
 local s=folder:GetAttributes()
 s.errors=errors
 s.pieces=#folder:GetChildren()
 s.lights,s.papers,s.solid=0,0,touched
 for _,o in folder:GetDescendants() do
  if o:IsA("Light") then s.lights+=1
  elseif o:IsA("BasePart") and (o.CanCollide or o.CanTouch or o.CanQuery) then s.solid+=1 end
  if o.Name=="Newspaper" then s.papers+=1 end
 end
 s.moved=0
 for p,home in homes do
  local _,angle=home:ToObjectSpace(p.CFrame):ToAxisAngle()
  s.moved=math.max(s.moved,math.abs(angle))
 end
 swing=math.max(swing,s.moved)
 s.swing=swing
 local gui=tv and tv:FindFirstChild("Broadcast")
 local tube=gui and gui:FindFirstChild("Tube")
 s.picture=tube~=nil
 if tube then
  s.bright=tube.Size.Y.Scale>.9
  s.snow=true
  for _,o in tube:GetChildren() do
   if o.Name~="Snow" then continue end
   textures[o]=textures[o] or o.Image
   local want=missing and "rbxasset://textures/last_bus_missing.dds" or textures[o]
   if o.Image~=want then o.Image=want end
   s.snow=s.snow and o.IsLoaded
  end
  local static=tube:FindFirstChild("Static")
  local row=static and static:FindFirstChild("Row")
  s.drawn=row~=nil and static.Visible
  if row then
   s.veil=row.BackgroundTransparency
   s.staticParts=#static:GetDescendants()+1
   local x=row.Position.X.Scale
   if last then slid=math.max(slid,math.abs(x-last)) end
   last=x
   s.slid=slid
  end
  s.film=tube.Film.Visible
  local view=tube.Film:FindFirstChildOfClass("ViewportFrame")
  s.actor=view~=nil and view:FindFirstChildWhichIsA("Model")~=nil
 end
 local letters=secret and secret:FindFirstChild("Lettering")
 s.writing=letters~=nil and letters.Enabled and secret.LocalTransparencyModifier<.05 and letters.Type.TextTransparency<.1
 s.sign,s.vend=lit(sign),lit(vend)
 s.noHum=Score.failed.Hum==true
 s.hum,s.hiss=stands("Hum"),stands("RadioStatic")
 s.standing=#figures()
 s.pulses,s.flash,s.nearest=pulses,flash,nearest
 s.restored=true
 for key,value in base do
  local current=Lighting[key]
  if math.abs(current.R-value.R)+math.abs(current.G-value.G)+math.abs(current.B-value.B)>.01 then s.restored=false end
 end
 if car then
  for _,m in town.Streets:GetChildren() do
   local body=m.Name=="Abandoned sedan" and m:FindFirstChild("Body")
   if body and (body.Position-car).Magnitude<2 then
    for _,p in m:GetChildren() do if p.Name=="Lens" and lit(p) then s.lens=true end end
   end
  end
  for _,o in workspace.Terrain:GetChildren() do
   local wail=o:IsA("Attachment") and o:FindFirstChild("Alarm")
   if wail and wail.IsLoaded and wail.Playing and wail.Volume>.01 then
    s.siren=(o.WorldPosition-car).Magnitude
    s.voice=wail.SoundId:find("rbxasset://",1,true) and "stand-in" or "recording"
   end
  end
 end
 Storage.LifeReport:FireServer(s)
end
]=]
client.Parent=game:GetService("StarterPlayer").StarterPlayerScripts
print("P_LIFE",test:ExecuteMultiplayerTestAsync(2,"p_life"))
