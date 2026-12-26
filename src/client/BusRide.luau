-- Route 07 on film: the bus that pulls out past the depot window when your host starts the round, the window seat after
-- you board, and the drive into the fog that ends the night. Everything is a local copy on a Stagecraft stage.
-- Nightfall calls step() once per frame, before it picks a camera, and ride() while you sit on the bus.
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Storage=game:GetService("ReplicatedStorage")
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local Score=require(Storage:WaitForChild("Score"))
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local town=workspace:WaitForChild("Briar Glen")
local V,C,Angles=Vector3.new,CFrame.new,CFrame.Angles
local span,unit=Stagecraft.span,Stagecraft.unit
local pi=math.pi
local BLACK,AMBER,PAPER=Color3.fromHex("06090b"),Color3.fromHex("ffbd60"),Color3.fromHex("fff2d9")
local WHEEL=2.44 -- tyre radius; both axles sit at x = +-13
local SEATS={-17.91,-13.34,-8.77,-4.2,.37,4.94,9.51}
local COATS={"b96a22","3f6b5c","8c3f3a","41597d","8a7a4a","5d4a70","4a5a61"}
-- Bus space: +X is the front, -Z the door side, Y = 0 the road. My seat is by the fifth window on the door side.
local EYE=V(2.05,7.7,-4.1)
-- lens: this module set the field of view this frame; free: Nightfall's ghost camera is on.
local Bus={lens=false,seated=true,free=false}
local film,ride -- the shot that owns the screen; the seat after boarding
local seen={phase=nil,board=nil,bay=nil,horn=math.huge}
local function now() return workspace:GetServerTimeNow() end
-- Ground height. Where a bridge has not streamed in the ray finds only the riverbed; the survey's grade is the deck.
local survey
local function floorAt(x,z)
 if survey==nil then
  local module=Storage:FindFirstChild("Land")
  survey=module and require(module) or false
 end
 local y=Stagecraft.ground(x,z)
 return survey and math.max(y,survey.grade(x,z)-.35) or y
end

-- Screen: shutter, letterbox, two lines of text ----------------------------------------------------------------
local ui={shade=0,goal=0,rate=4,bars=0}
local function buildScreen()
 local gui=Instance.new("ScreenGui")
 gui.Name="BusFilm"
 gui.ResetOnSpawn=false
 gui.IgnoreGuiInset=true
 gui.DisplayOrder=21
 gui.Enabled=false
 local function frame(name,anchor)
  local f=Instance.new("Frame")
  f.Name=name
  f.BorderSizePixel=0
  f.BackgroundColor3=BLACK
  f.AnchorPoint=Vector2.new(0,anchor)
  f.Position=UDim2.fromScale(0,anchor)
  f.Size=UDim2.fromScale(1,0)
  f.Parent=gui
  return f
 end
 local function line(name,y,height,font,tint,most)
  local t=Instance.new("TextLabel")
  t.Name=name
  t.BackgroundTransparency=1
  t.Position=UDim2.fromScale(.06,y)
  t.Size=UDim2.fromScale(.88,height)
  t.Font=font
  t.TextColor3=tint
  t.TextScaled=true
  t.TextStrokeTransparency=.6
  t.ZIndex=4
  t.Text=""
  local limit=Instance.new("UITextSizeConstraint")
  limit.MaxTextSize=most
  limit.Parent=t
  t.Parent=gui
  return t
 end
 ui.gui=gui
 ui.cover=frame("Shade",0)
 ui.cover.Size=UDim2.fromScale(1,1)
 ui.cover.ZIndex=3
 ui.top,ui.bottom=frame("Top",0),frame("Bottom",1)
 ui.line=line("Line",.79,.062,Enum.Font.GothamBold,PAPER,40)
 ui.note=line("Note",.855,.034,Enum.Font.Code,AMBER,21)
 ui.hint=line("Skip",.93,.025,Enum.Font.GothamMedium,PAPER,16)
 gui.Parent=me:WaitForChild("PlayerGui")
end
local function words(line,note) ui.line.Text=line or "" ui.note.Text=note or "" end
local function shutter(goal,rate) ui.goal,ui.rate=goal,rate end
local function paintScreen(dt)
 if not ui.gui then return end
 ui.shade+=math.clamp(ui.goal-ui.shade,-ui.rate*dt,ui.rate*dt)
 local bars=film and not film.card and 1 or 0
 ui.bars+=math.clamp(bars-ui.bars,-dt*3,dt*3)
 ui.cover.BackgroundTransparency=1-ui.shade
 ui.top.Size=UDim2.fromScale(1,.085*ui.bars)
 ui.bottom.Size=UDim2.fromScale(1,.085*ui.bars)
 ui.gui.Enabled=film~=nil or ui.shade>.002 or ui.bars>.002
end

-- The coach ----------------------------------------------------------------------------------------------------
local function template()
 local art=Storage:FindFirstChild("PolishArt")
 local coach=art and art:FindFirstChild("Coach")
 return coach and coach:IsA("Model") and coach or Stagecraft.template("Wreck")
end
-- move(frame, distance, open): frame is the road under the middle of the bus; distance turns the wheels; open 0-1
-- slides the doors. clear(on) takes the sign and most of the tint off the windows for someone sitting inside.
local function newCoach(stage,frame,dark)
 local source=template()
 if not source then return nil end
 local prop=stage:prop(source,frame)
 local model=prop.model
 model.Name="Route 07"
 local damage=model:FindFirstChild("Damage")
 if damage then damage:Destroy() end
 local home=prop.frame
 local parts,offsets,frames,wheels,doors,built={}, {}, {}, {}, {}, {}
 local glass,sign={},{}
 for _,p in model:GetDescendants() do
  if p:IsA("BasePart") then
   local at=home:ToObjectSpace(p.CFrame)
   table.insert(parts,p)
   offsets[#parts]=at
   built[p]=p.Transparency
   if p.Name=="Tyre" or p.Name=="Rim" or p.Name=="Hub" or p.Name=="Lug" then
    wheels[#parts]=C(at.X>0 and 13 or -13,WHEEL,0)
   elseif p.Name=="Pane" or p.Name=="Seal" then
    doors[#parts]=at.X>18 and 1 or -1
   elseif p.Name=="Window" and at.Z<0 then
    table.insert(glass,p)
   elseif p.Name=="Side route" then
    table.insert(sign,p)
   end
   -- A dark bus: only the headlights and the driver's lamp still work.
   if dark and p.Name=="Tube" then
    p.Material=Enum.Material.Glass
    p.Color=Color3.fromHex("3c4144")
    local bulb=p:FindFirstChildWhichIsA("Light")
    if bulb then bulb:Destroy() end
   end
  end
 end
 local coach={model=model,frame=frame,root=model.PrimaryPart or parts[1],solid=1}
 function coach.move(at,distance,open)
  coach.frame=at
  local turn=Angles(0,0,-(distance or 0)/WHEEL)
  for i,offset in offsets do
   local axle=wheels[i]
   if axle then
    frames[i]=at*axle*turn*axle:Inverse()*offset
   elseif doors[i] and open and open>0 then
    frames[i]=at*C(doors[i]*1.35*open,0,-.12*open)*offset
   else
    frames[i]=at*offset
   end
  end
  workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
 end
 function coach.clear(on)
  if coach.open==on then return end
  coach.open=on
  for _,p in glass do p.Transparency=on and .95 or built[p] end
  for _,p in sign do
   p.Transparency=on and 1 or built[p]
   for _,o in p:GetChildren() do if o:IsA("SurfaceGui") then o.Enabled=not on end end
  end
 end
 -- 1 = as built, 0 = gone in the fog.
 function coach.fade(level)
  if math.abs(level-coach.solid)<.02 and level>0 or level==coach.solid then return end
  coach.solid=level
  for p,old in built do p.Transparency=1-(1-old)*level end
  for _,o in model:GetDescendants() do
   if o:IsA("Light") then o.Enabled=level>.35 elseif o:IsA("SurfaceGui") then o.Enabled=level>.35 end
  end
 end
 return coach
end

-- The recording is short; keep it turning. Score removes it after 40 s, so a long ride asks again.
local function engine(stage,part,gain,speed,range)
 local s=stage:sound("Engine",part,gain,speed,range)
 if s then s.Looped=true end
 return s
end

-- People in the seats. side: -1 = door side, 1 = the far side. The first figures fill the visible windows.
local function newRiders(stage,count,side,keepClear)
 local source=Stagecraft.template("Passenger")
 local riders={}
 if not source then return riders end
 local order={5,3,6,2,4,7,1}
 local most=Stagecraft.simple() and 3 or 7
 for i=1,math.min(count,most) do
  local seat=order[i]
  local z=side*3.32
  if keepClear and seat==5 then z=-z end
  local figure=stage:figure(source)
  local pack=figure.drop({"Rucksack","Flap","Buckle","Strap"})
  if pack then pack.model:Destroy() end
  local coat=Color3.fromHex(COATS[(i-1)%#COATS+1])
  for _,p in figure.model:GetDescendants() do
   if p:IsA("BasePart") and (p.Name=="Coat" or p.Name=="Hem" or p.Name=="Hood" or p.Name=="LeftArm" or p.Name=="RightArm") then p.Color=coat end
  end
  table.insert(riders,{figure=figure,at=C(SEATS[seat]+.1,2.71,z)*Angles(0,-pi/2,0),offset=i*1.7})
 end
 return riders
end
local function seatRiders(riders,frame,t)
 for _,r in riders do
  local sway=math.sin(t*1.7+r.offset)*.035
  r.figure.pose(frame*r.at,{LeftLeg=pi/2,RightLeg=pi/2,LeftArm=.55+sway,RightArm=.5-sway},sway*.5)
 end
end

-- Roads --------------------------------------------------------------------------------------------------------
-- Stand the bus on the ground under both axles. The survey is close; the ray only corrects small steps.
local function seatOnRoad(pos,forward)
 local flat=V(forward.X,0,forward.Z).Unit
 local a,b=pos+flat*13,pos-flat*13
 local ya,yb=floorAt(a.X,a.Z),floorAt(b.X,b.Z)
 local x=(V(a.X,ya,a.Z)-V(b.X,yb,b.Z)).Unit
 local z=x:Cross(Vector3.yAxis).Unit
 return CFrame.fromMatrix(V(pos.X,(ya+yb)/2,pos.Z),x,z:Cross(x),z)
end
local function route()
 local module=Storage:FindFirstChild("Land")
 local land=module and require(module)
 local line=land and land.crossings and land.crossings[4]
 if not line then return nil end
 local lengths,total={0},0
 for i=2,#line do
  total+=((line[i]-line[i-1])*V(1,0,1)).Magnitude
  lengths[i]=total
 end
 local road={length=total,start=lengths[3]}
 function road.point(s)
  for i=2,#line do
   if s<=lengths[i] or i==#line then return line[i-1]:Lerp(line[i],(s-lengths[i-1])/(lengths[i]-lengths[i-1])) end
  end
  return line[#line]
 end
 function road.heading(s)
  local d=(road.point(s+17)-road.point(s-17))*V(1,0,1)
  return d.Unit
 end
 return road
end

-- Shared shot tools --------------------------------------------------------------------------------------------
local function look(cam,eye,aim,fov,roll)
 local size=cam.ViewportSize
 local aspect=size.X/math.max(1,size.Y)
 Bus.lens=true
 cam.CameraType=Enum.CameraType.Scriptable
 -- Narrow and upright screens see a wider angle so the bus still fits.
 cam.FieldOfView=math.min(100,fov*math.clamp(1.6/aspect,1,1.6))
 cam.CFrame=CFrame.lookAt(eye,aim)*Angles(0,0,roll or 0)
 cam.Focus=C(aim)
end
local function stream(pos)
 task.spawn(function() pcall(function() me:RequestStreamAroundAsync(pos,3) end) end)
end
local function stopBus() return town:FindFirstChild("Last Bus") end
local function stopFrame()
 local bus=stopBus()
 return bus and bus:GetPivot()*C(0,-3.38,0)
end
local function finish(cam)
 local f=film
 if not f then return end
 film=nil
 me:SetAttribute("BusFilm",nil)
 for _,c in f.events do c:Disconnect() end
 local ok,err=pcall(f.stage.destroy,f.stage)
 if not ok then warn("Last Bus film cleanup: "..tostring(err)) end
 if cam then cam.FieldOfView=71 end
 words()
 ui.hint.Text=""
 shutter(0,3.2)
end
local function begin(kind,run)
 if not ui.gui then buildScreen() end
 local stage=Stagecraft.new("Bus film "..kind)
 film={kind=kind,run=run,stage=stage,clock=os.clock(),t=0,beats={},events={},card=false}
 me:SetAttribute("BusFilm",kind)
 return film
end
-- Runs an action once, when the shot reaches a time.
local function at(f,time,action) table.insert(f.beats,{time=time,action=action}) end

-- 1. The depot window ------------------------------------------------------------------------------------------
local function depotFilm(boarded)
 local lobby=town:FindFirstChild("Lobby")
 local mark=lobby and lobby:FindFirstChild("Departure")
 local floor=lobby and lobby:FindFirstChild("Floor")
 if not (mark and mark:IsA("BasePart") and floor and floor:IsA("BasePart") and template()) then return end
 -- The road lies lower than the waiting room, so the camera is measured from the floor and the bus from its mark.
 local origin,room=mark.CFrame,floor.CFrame
 local party=0
 for _,p in Players:GetPlayers() do if p:GetAttribute("BoardedAt")==boarded then party+=1 end end
 local bay=seen.bay
 local f
 f=begin("Depot",function(cam,dt)
  local t=f.t
  local phase=night:GetAttribute("Phase")
  if phase=="Intro" or phase=="Night" or phase=="Results" or me:GetAttribute("TravelError") then return finish(cam) end
  -- The group never left (everyone else quit, for example): give the room back.
  if phase=="Lobby" and not me:GetAttribute("Departing") and t>4.6 then return finish(cam) end
  if t>(me:GetAttribute("Departing") and 45 or 20) then return finish(cam) end
  if t<.16 then return end
  if not f.coach then
   f.coach=newCoach(f.stage,origin)
   f.riders=newRiders(f.stage,party,1)
   f.engine=engine(f.stage,f.coach.root,.95,.82,130)
   shutter(0,4.2)
   words("ROUTE 07",bay and ("BAY 0%s   •   NOW DEPARTING"):format(bay) or "NOW DEPARTING")
  end
  -- Nobody walks through the shot.
  if t>=(f.cloak or 0) then
   f.cloak=t+.25
   for _,p in Players:GetPlayers() do if p.Character then f.stage:hide(p.Character) end end
  end
  if t<4.4 then
   local go=math.max(0,t-.75)
   local x=7*go*go
   local rock=Stagecraft.gentle() and 0 or math.sin(t*2.6)*.006*span(t,.7,1.2)*(1-span(t,2,3))
   local pose=x>1 and seatOnRoad(origin*V(x,0,0),origin.RightVector) or origin
   -- Leave the mark smoothly: the first studs blend from the marked height to the road.
   pose=origin*C(x,0,0):Lerp(origin:ToObjectSpace(pose),span(x,1,14))
   f.coach.move(pose*Angles(rock,0,span(t,.75,1.3)*(1-span(t,1.5,2.5))*.012),x)
   seatRiders(f.riders,f.coach.frame,t)
   if f.engine then f.engine.PlaybackSpeed=.82+.42*unit(go/2.4) end
   local drift=span(t,0,4)
   look(cam,(room*C(-3.4,6.2-.2*drift,-9.2-1.4*drift)).Position,(origin*C(x*.5-1,5.5,0)).Position,62)
  end
  if t>3.2 and not f.hold then
   f.hold=true
   shutter(1,1.6)
  end
  if t>4.4 then
   local map=me:GetAttribute("BoardingMap") or night:GetAttribute("Map") or "Briar Glen"
   words("ROUTE 07",map:upper()..string.rep(".",math.floor(t*2)%4))
   if f.engine then f.stage:hush(f.engine,1.2) f.engine=nil end
  end
 end)
 f.clock-=math.clamp(now()-boarded,0,.4)
 shutter(1,8)
 local stage=f.stage
 at(f,.3,function() stage:sound("DoorShut",origin.Position+V(8,5,0),.9,.7,90) end)
 at(f,.55,function() stage:sound("AirBrake",origin.Position+V(-8,2,0),.9,1.05,130) end)
 at(f,1.05,function() stage:sound("Horn",origin.Position+V(20,6,0),.4,1.04,150) end)
end

-- 2. The window seat -------------------------------------------------------------------------------------------
local function leaveSeat(cam)
 local r=ride
 if not r then return end
 ride=nil
 for _,c in r.events do c:Disconnect() end
 local ok,err=pcall(r.stage.destroy,r.stage)
 if not ok then warn("Last Bus seat cleanup: "..tostring(err)) end
 if r.mouse then Input.MouseBehavior=Enum.MouseBehavior.Default end
 if cam then cam.FieldOfView=71 end
end
local function takeSeat()
 local origin=stopFrame()
 if not origin or not template() then return end
 local stage=Stagecraft.new("Bus seat")
 local r={stage=stage,origin=origin,t=0,yaw=0,pitch=0,dx=0,dy=0,stick=Vector2.zero,events={},aim=nil,shown=0}
 ride=r
 stage:hide(stopBus())
 r.coach=newCoach(stage,origin)
 r.riders={}
 table.insert(r.events,Input.InputChanged:Connect(function(k,processed)
  if k.KeyCode==Enum.KeyCode.Thumbstick2 then r.stick=Vector2.new(k.Position.X,k.Position.Y)
  elseif k.UserInputType==Enum.UserInputType.Touch and not processed then r.dx+=k.Delta.X*.28 r.dy+=k.Delta.Y*.22 end
 end))
 stream(origin.Position)
end
local function boardedCount()
 local n=0
 for _,p in Players:GetPlayers() do if p:GetAttribute("Status")=="Escaped" then n+=1 end end
 return n
end
-- Everyone still out there, nearest to the door first.
local function runners(door)
 local list={}
 for _,p in Players:GetPlayers() do
  local s=p:GetAttribute("Status")
  local r=p~=me and p:GetAttribute("Role")~="Keeper" and (s=="Playing" or s=="Down") and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if r then table.insert(list,{player=p,root=r,far=(r.Position-door).Magnitude,down=s=="Down"}) end
 end
 table.sort(list,function(a,b) return a.far<b.far end)
 return list
end
-- The seat camera. index is Nightfall's Prev / Next counter. Returns the title and the note for the HUD, or nil when
-- there is no seat to sit in.
local function seatView(cam,dt,index)
 local r=ride
 if not r or not r.coach or not Bus.seated then return nil end
 local door=(r.origin*C(18,3,-9)).Position
 local list=runners(door)
 local pick
 for i,o in list do if o.player==r.target then pick=i end end
 if index~=r.index and r.index and pick and #list>0 then
  pick=(pick-1+(index>r.index and 1 or -1))%#list+1
 end
 r.index=index
 local target=list[pick or 1]
 r.target=target and target.player
 -- Look out of the window at them; drag, right mouse or the right stick turns your head.
 local eye=r.origin*C(EYE)
 local swing=not Stagecraft.gentle() and math.sin(r.t*1.3)*.006 or 0
 local wanted,pitch,far=0,-.05,70
 if target then
  local p=eye:PointToObjectSpace(target.root.Position+V(0,1,0))
  wanted=p.Z<-1 and math.atan2(-p.X,-p.Z) or (p.X>0 and -1.05 or 1.05)
  far=math.max(6,p.Magnitude)
  pitch=math.atan2(p.Y,math.max(6,V(p.X,0,p.Z).Magnitude))
 end
 local holding=Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
 if holding or r.mouse then
  r.mouse=holding
  Input.MouseBehavior=holding and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
 end
 if holding then
  local m=Input:GetMouseDelta()
  r.dx+=m.X*.25 r.dy+=m.Y*.25
 end
 if r.stick.Magnitude>.15 then r.dx+=r.stick.X*dt*110 r.dy-=r.stick.Y*dt*80 end
 if r.dx~=0 or r.dy~=0 then r.touched=r.t end
 r.yaw=math.clamp(r.yaw-math.rad(r.dx),-1.6,1.6)
 r.pitch=math.clamp(r.pitch-math.rad(r.dy),-.7,.6)
 r.dx,r.dy=0,0
 -- Let go for a while and your eyes return to the runner.
 if r.t-(r.touched or -9)>2.5 then
  local back=1-math.exp(-dt*1.6)
  r.yaw-=r.yaw*back r.pitch-=r.pitch*back
 end
 local goal=Vector2.new(math.clamp(wanted,-1.05,1.05)+r.yaw,math.clamp(pitch,-.45,.2)+r.pitch)
 r.aim=r.aim and r.aim:Lerp(goal,1-math.exp(-dt*4)) or goal
 local fov=math.clamp(66-(far-20)*.3,42,66)
 r.fov=r.fov and r.fov+(fov-r.fov)*(1-math.exp(-dt*2)) or fov
 local head=eye*Angles(0,r.aim.X,0)*Angles(r.aim.Y+swing,0,0)
 look(cam,head.Position,(head*C(0,0,-20)).Position,r.fov)
 if not target then return "On the bus","NOBODY ELSE IS OUT THERE" end
 local title=("%s   /   %d m from the door%s"):format(target.player.DisplayName,math.floor(target.far*.28+.5),target.down and "   /   DOWN" or "")
 local ends=night:GetAttribute("ClimaxEnd") or 0
 return title,ends>0 and night:GetAttribute("Climax") and ("LEAVES IN %ds"):format(math.max(0,math.ceil(ends-now()))) or "ON THE BUS"
end
function Bus.ride(cam,dt,index)
 local ok,title,note=pcall(seatView,cam,dt,index)
 if ok then return title,note end
 warn("Last Bus seat: "..tostring(title))
 leaveSeat(cam)
 seen.noSeat=true
 return nil
end
function Bus.toggle() Bus.seated=not Bus.seated end
function Bus.riding() return ride~=nil and ride.coach~=nil end

-- 3. The bus leaves --------------------------------------------------------------------------------------------
-- outcome: All = every survivor is on board, Some = people were left behind, None = it runs empty.
local function tally()
 local aboard=math.max(night:GetAttribute("Escaped") or 0,night:GetAttribute("RiderCount") or 0)
 local crew=(night:GetAttribute("Roster") or 0)-(night:GetAttribute("Mode")=="Hunter" and 1 or 0)
 return aboard,math.max(crew,aboard,1)
end
local function outroWords(outcome,aboard,crew,status,ending)
 if ending=="Truth" then return "THE TRUTH","HE GUARDED THE SEAL. THE VOICE CAME FROM BELOW." end
 if ending=="Release" then return "ONE EXTRA RIDER","THE SEAL IS OPEN. IT KNOWS EVERY STOP." end
 local count=("%d OF %d ON ROUTE 07"):format(aboard,crew)
 if outcome=="All" then return crew==1 and "YOU MADE IT" or "EVERYONE IS ON BOARD",count end
 if outcome=="None" then return "ROUTE 07 RUNS EMPTY",(night:GetAttribute("ClimaxEnd") or 0)>0 and "NOBODY REACHED THE DOORS" or "IT DID NOT STOP" end
 if me:GetAttribute("Role")=="Keeper" then return "THE BUS GOT AWAY",count end
 return status=="Escaped" and "NOT EVERYONE MADE IT" or "THE BUS LEFT WITHOUT YOU",count
end
local function outroFilm(status)
 local origin=stopFrame()
 local road=route()
 if not origin or not road or not template() then return end
 local aboard,crew=tally()
 local outcome=aboard==0 and "None" or aboard>=crew and "All" or "Some"
 -- Someone who was taken is not on the road any more; someone who was only late is.
 local late=false
 for _,p in Players:GetPlayers() do
  if p:GetAttribute("Status")=="Out" and not p:GetAttribute("TakenAt") and p:GetAttribute("Role")~="Keeper" then late=true end
 end
 local ends=night:GetAttribute("Ends") or now()+9
 local total=math.max(1,ends-now())
 local length=math.clamp(total*.46,1.2,6.5)
 local stopped=(night:GetAttribute("ClimaxEnd") or 0)>0
 local cut=stopped and length*.42 or 0
 local inside=status=="Escaped"
 local ending=inside and (me:GetAttribute("ArchiveEnding") or "Escape") or nil
 me:SetAttribute("BusEnding",ending)
 local f
 local camAt=road.start+2
 local function openRoad()
  f.onRoad=true
  if f.stowaway then f.stowaway.model:Destroy() f.stowaway=nil end
  if inside then f.coach.clear(false) end
  if f.runner then f.runner.show(false) end
  engine(f.stage,f.coach.root,1,1.06,190)
  local heading=road.heading(camAt)
  local base=road.point(camAt)
  local side=V(heading.Z,0,-heading.X)
  local eye=base+side*4.6
  f.eye=V(eye.X,floorAt(eye.X,eye.Z)+3.1,eye.Z)
  -- Mist lies across the road where the bus disappears.
  if not Stagecraft.simple() then
   for i=1,3 do
    local p=road.point(camAt+58+i*24)
    local point=f.stage:point(V(p.X,floorAt(p.X,p.Z)+4,p.Z))
    local e=Instance.new("ParticleEmitter")
    e.Name="Road mist"
    e.Texture="rbxasset://textures/particles/smoke_main.dds"
    e.Color=ColorSequence.new(Color3.fromHex("7f919b"))
    e.LightInfluence=.7
    e.Size=NumberSequence.new(17,26)
    e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.3,.78),NumberSequenceKeypoint.new(1,1)})
    e.Lifetime=NumberRange.new(5,8)
    e.Rate=5
    e.Speed=NumberRange.new(.6,2)
    e.SpreadAngle=Vector2.new(180,14)
    e.RotSpeed=NumberRange.new(-9,9)
    e.Parent=point
    e:Emit(9)
   end
  end
 end
 f=begin("Outro",function(cam,dt)
  local t=f.t
  local left=ends-now()
  if not f.card and t>=length then f.card=true words() ui.hint.Text="" end
  if left<.45 and total>4 then shutter(1,3) end
  if t<cut then
   -- At the stop: the doors close, the bus leans on its springs and rolls.
   local go=unit((t-cut*.16)/(cut*.84))
   local distance=23*go*go
   -- It eases off the kerb so the mirrors clear the stop sign.
   local kerb=1.1*span(go,.1,.6)
   local pose=origin*C(distance,0,kerb)
   if distance>1 then
    pose=origin*C(distance,0,kerb):Lerp(origin:ToObjectSpace(seatOnRoad(pose.Position,origin.RightVector)),span(distance,1,12))
   end
   f.coach.move(pose*Angles(0,0,span(go,0,.25)*(1-span(go,.4,.9))*.013),distance,1-span(t,0,cut*.16))
   seatRiders(f.riders,f.coach.frame,t)
   if f.runner then
    -- They run beside the windows, fall behind and stop.
    local ran=17*math.min(t,cut*.72)+4*(1-math.exp(-math.max(0,t-cut*.72)*3))
    local spot=origin*V(-9+ran,0,-11.5)
    local stand=C(spot.X,floorAt(spot.X,spot.Z),spot.Z)*origin.Rotation*Angles(0,-pi/2,0)
    if t<cut*.72 then f.runner.stride(stand,ran,.95,.2)
    else f.runner.pose(stand,{RightArm=2.5*span(t,cut*.72,cut*.9),LeftArm=.2},.04) end
   end
   if f.watcher then f.watcher:feet(f.watchAt) end
   if f.stowaway then
    -- A slow push down the aisle. The visitor stays behind the last rows, even while the coach rolls.
    local frame=f.coach.frame
    local mark=f.coach.model.PassengerSpot.CFrame
    f.stowaway.move(mark*Angles(-.12*go,0,.04*go))
    local eye=frame*V(-2-4*go,7.4,0)
    look(cam,eye,mark*V(0,5.8,0),56-10*go)
   elseif inside and ending=="Truth" and f.watcher then
    -- The recovered recording gives the rider a last look at the one who stayed behind.
    local eye=(f.coach.frame*C(EYE)).Position
    look(cam,eye,f.watchAt*V(0,4.4,0),54-8*go)
   elseif inside then
    local eye=f.coach.frame*C(EYE)
    look(cam,eye.Position,(eye*C(-3.5-distance*.42,-1.6,-12)).Position,64)
   else
    look(cam,(origin*C(-6,5.4+go,-34)).Position,(origin*C(3+distance*.55,4.7,0)).Position,58)
   end
   return
  end
  if not f.onRoad then openRoad() end
  -- On the road: past the camera and into the fog. Later the same shot stays behind the results card.
  local real=t-cut
  local u=real*3.8/math.max(.6,length-cut)
  local s=8*u+6.4*u*u
  local place=camAt+26+s
  if place<road.length-24 and f.coach.solid>0 then
   -- Keep to the town side of the road, clear of the depot wall.
   local heading=road.heading(place)
   local frame=seatOnRoad(road.point(place)+V(heading.Z,0,-heading.X)*1.8,heading)
   -- Kerbs and patches in the road must not snap the whole bus.
   f.last=f.last and f.last:Lerp(frame,1-math.exp(-dt*14)) or frame
   f.coach.move(C(frame.Position)*f.last.Rotation,s)
   f.coach.fade(1-span(26+s,62,118))
   for _,r in f.riders do r.figure.fade(f.coach.solid) end
   seatRiders(f.riders,f.coach.frame,t)
  elseif f.coach.solid>0 then
   f.coach.fade(0)
   for _,r in f.riders do r.figure.show(false) end
  end
  if f.watcher then
   -- He steps out onto the road once the tail lights are past.
   if not f.crossed and s>34 then
    f.crossed=true
    local p=road.point(camAt+37)
    f.watchAt=CFrame.lookAt(V(p.X,floorAt(p.X,p.Z),p.Z),V(f.eye.X,floorAt(p.X,p.Z),f.eye.Z))
    f.watcher:feet(f.watchAt)
    f.watcher:show("Watch")
   end
  end
  local far=math.min(26+s,96)
  local ahead=road.point(camAt+far)
  local aim=V(ahead.X,f.eye.Y+1.6-span(far,30,96)*.8,ahead.Z)
  f.aim=f.aim and f.aim:Lerp(aim,1-math.exp(-dt*5)) or aim
  look(cam,f.eye+V(0,math.min(1.4,real*.12),0),f.aim,54-8*span(u,.6,4))
 end)
 f.stage:hide(assert(stopBus()))
 for _,p in Players:GetPlayers() do if p.Character then f.stage:hide(p.Character) end end
 f.coach=newCoach(f.stage,origin,outcome=="None")
 f.riders=newRiders(f.stage,inside and aboard-1 or aboard,-1,inside)
 if inside then f.coach.clear(true) end
 if stopped and late then
  local source=Stagecraft.template("Passenger")
  f.runner=source and f.stage:figure(source)
 end
 if ending=="Release" then
  local art=Storage:FindFirstChild("ExpansionArt")
  local visitor=art and art:FindFirstChild("Visitor")
  local mark=f.coach.model:FindFirstChild("PassengerSpot")
  if visitor and mark then
   local rider=visitor:Clone()
   rider:ScaleTo(rider:GetScale()*.88) -- under the luggage rack
   f.stowaway=f.stage:prop(rider,mark.CFrame)
   rider:Destroy()
   for _,p in f.coach.model:GetChildren() do
    if p.Name=="Tube" and p:IsA("BasePart") then
     p.Color=Color3.fromHex("eb6640")
     local bulb=p:FindFirstChildWhichIsA("Light")
     if bulb then bulb.Color=p.Color end
    end
   end
  end
 elseif outcome~="All" or ending=="Truth" then
  f.watcher=f.stage:nightCaller()
  local spot=origin*(ending=="Truth" and V(3,0,-25) or V(6,0,-50))
  f.watchAt=C(spot.X,floorAt(spot.X,spot.Z),spot.Z)*origin.Rotation*Angles(0,pi,0)
  f.watcher:feet(f.watchAt)
  if stopped then f.watcher:show("Watch") end
 end
 words(outroWords(outcome,aboard,crew,status,ending))
 local touch=Input.PreferredInput==Enum.PreferredInput.Touch
 ui.hint.Text=touch and "Tap to continue" or Input.PreferredInput==Enum.PreferredInput.Gamepad and "A   Continue" or "Space   Continue"
 table.insert(f.events,Input.InputBegan:Connect(function(k,processed)
  if f.card or f.t<.8 or (processed and k.UserInputType~=Enum.UserInputType.Touch) then return end
  if k.KeyCode==Enum.KeyCode.Space or k.KeyCode==Enum.KeyCode.ButtonA or k.UserInputType==Enum.UserInputType.Touch then f.skip=true end
 end))
 f.length,f.cut,f.outcome=length,cut,outcome
 me:SetAttribute("BusOutcome",outcome)
 local stage=f.stage
 if stopped then
  stage:sound("DoorShut",(origin*C(18,5,-6)).Position,1,.7,110)
  at(f,cut*.14,function() stage:sound("AirBrake",(origin*C(-9,2,0)).Position,.95,1,130) end)
  at(f,cut*.18,function() f.engine=engine(stage,f.coach.root,.9,.86,150) end)
  at(f,cut,function() if f.engine then stage:hush(f.engine,.3) f.engine=nil end end)
 end
 at(f,cut+(length-cut)*.42,function() stage:sound("Horn",f.coach.root,.5,.94,260) end)
 stream(road.point(camAt+40))
end

-- The last seconds: two long horn blasts and a line for everyone still running.
local function deadline(phase,status)
 local ends=night:GetAttribute("ClimaxEnd") or 0
 local arrival=night:GetAttribute("Arrival") or 0
 if phase~="Night" or not night:GetAttribute("Climax") or ends<=0 then seen.horn=math.huge return end
 local left=ends-now()
 local before=seen.horn
 seen.horn=left
 if before==math.huge or arrival<=0 or now()<arrival then return end
 local bus=stopBus()
 local where=bus and (bus:FindFirstChild("Board") or bus.PrimaryPart)
 if not where then return end
 for _,mark in {20,10,5} do
  if before>mark and left<=mark then
   Bus.blasts=(Bus.blasts or 0)+1
   local function blast(speed)
    local s=Score.play("Horn",where,1.1,speed)
    if s then s.RollOffMinDistance=60 s.RollOffMaxDistance=520 end
   end
   blast(.97)
   task.delay(mark==5 and .42 or .8,blast,.93)
   if status=="Playing" or status=="Down" then
    Stagecraft.toast(mark==5 and "The doors are closing!" or ("Last call  •  The bus leaves in %d seconds"):format(mark),3)
   end
  end
 end
end

-- Called every frame. Returns "film" (a shot owns the screen), "card" (a shot plays behind the results) or nil.
function Bus.step(cam,dt)
 Bus.lens=false
 local phase=night:GetAttribute("Phase")
 local status=me:GetAttribute("Status")
 local depot=me:GetAttribute("InDepot")==true
 local bay=me:GetAttribute("Bay")
 if bay then seen.bay=bay end
 local boarded=me:GetAttribute("BoardedAt")
 local changed=phase~=seen.phase
 if changed then
  -- Phase and each rider's Status replicate on different instances. A last-second
  -- boarding can land a frame after Results, especially when everybody got on.
  seen.outroPending=phase=="Results" and seen.phase=="Night" and not depot
  if phase~="Results" then me:SetAttribute("BusEnding",nil) end
 end
 seen.phase=phase
 local ok,err=pcall(function()
  if boarded~=seen.board then
   seen.board=boarded
   if type(boarded)=="number" and phase=="Lobby" and math.abs(now()-boarded)<3 then
    if film then finish(cam) end
    depotFilm(boarded)
   end
  end
  local riding=phase=="Night" and status=="Escaped" and not depot
  if riding and not ride and not seen.noSeat then
   Bus.seated=true
   takeSeat()
   seen.noSeat=ride==nil
  elseif not riding then
   seen.noSeat=nil
   if ride then leaveSeat(cam) end
  end
  if seen.outroPending and not depot and (status=="Escaped" or status=="Out" or status=="Taken") then
   seen.outroPending=false
   if film then finish(cam) end
   outroFilm(status)
  end
  if film and film.kind=="Outro" and (phase~="Results" or depot) then finish(cam) end
  deadline(phase,status)
  if ride then
   ride.t+=dt
   ride.stage:step(dt)
   if ride.t>=ride.shown then
    ride.shown=ride.t+.5
    -- Other scripts light the real bus; keep it out of the copy's way.
    for o in ride.stage.hidden do if o:IsA("BasePart") and o.LocalTransparencyModifier<1 then o.LocalTransparencyModifier=1 end end
    if not ride.engine or not ride.engine.Parent then ride.engine=engine(ride.stage,ride.coach.root,.32,.7,70) end
    local others=boardedCount()-1
    if others>#ride.riders and #ride.riders<(Stagecraft.simple() and 3 or 7) then
     for _,r in ride.riders do r.figure.model:Destroy() end
     ride.riders=newRiders(ride.stage,others,-1,true)
    end
    seatRiders(ride.riders,ride.origin,ride.t)
   end
   ride.coach.clear(Bus.seated and not Bus.free)
  end
  local f=film
  if not f then return end
  f.t=os.clock()-f.clock
  if f.skip then
   f.skip=nil
   if f.t<f.cut then f.clock-=f.cut-f.t f.t=f.cut end
   f.card=true
   words()
   ui.hint.Text=""
  end
  for i=#f.beats,1,-1 do
   local beat=f.beats[i]
   if f.t>=beat.time then
    table.remove(f.beats,i)
    beat.action()
   end
  end
  f.stage:step(dt)
  f.run(cam,dt)
 end)
 if not ok then
  warn("Last Bus film: "..tostring(err))
  -- A missing prop must never hold the camera.
  if film then finish(cam) end
  if ride then leaveSeat(cam) seen.noSeat=true end
 end
 paintScreen(dt)
 -- Other panels read this: "Depot" / "Outro" while a shot owns the screen, "Card" while it plays behind the results.
 local shown=film and (film.card and "Card" or film.kind) or nil
 if me:GetAttribute("BusFilm")~=shown then me:SetAttribute("BusFilm",shown) end
 return film and (film.card and "card" or "film") or nil
end
return Bus
