-- The Night Caller. Pose in ground space, then submit the rigid groups together.
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,exp=math.sin,math.cos,math.exp
local body=Instance.new("Model")
body.Name="The Night Caller"
local parts,frames={},{}
local hide,rag,skin,coal="393632","48433c","554d42","201e1b"
local bone,shadow,void="d6cfb3","908775","040506"
local wet,ivory=Enum.Material.SmoothPlastic,Enum.Material.Limestone
local storage=game:GetService("ReplicatedStorage")
local art=storage:WaitForChild("ValleyArt")
local ids=require(storage:WaitForChild("AssetIds"))
local score=require(storage:WaitForChild("Score"))
local config=require(storage:WaitForChild("Config"))
local players=game:GetService("Players")
local shiny=art:FindFirstChild("Hide")
local geometry={}
local meshKeys={Cranium="Calvarium",Bridge="Nasal",Overcoat="Thorax",Biceps="Flexor",Calf="Shank",Hook="Claw"}
local function group() return {} end
local function piece(g,name,offset,w,h,d,color,material,shape)
 local p=Instance.new("Part")
 p.Name=name
 p.Size=V(w,h,d)
 p.Color=Color3.fromHex(color)
 p.Material=material or wet
 if not shape then p.Shape=Enum.PartType.Ball end
 if p.Material==wet and color~=void then
  p.Reflectance=name=="Mucus" and .48 or .115
  if shiny and ids.HideColor then p.MaterialVariant="Glen Hide" end
 end
 p.Anchored=true
 p.CanCollide=false
 p.CanTouch=false
 p.CanQuery=false
 p.CastShadow=w*h*d>.2
 p.Parent=body
 local i=#parts+1
 parts[i]=p
 g[i]=offset
 if meshKeys[name] then geometry[i]=meshKeys[name] end
 return i
end
-- Resolve late assets between appearances. Keep the native rig on failed
-- fetches, including while any mesh is in moderation.
local function install(prototype)
 if not prototype:IsA("MeshPart") then return end
 local good=true
 local ok=pcall(function()
  game:GetService("ContentProvider"):PreloadAsync({prototype},function(_,status)
   if status~=Enum.AssetFetchStatus.Success then good=false end
  end)
 end)
 if not ok or not good then return end
 while body.Parent do task.wait(.4) end
 for i,key in geometry do
  if key~=prototype.Name then continue end
  local old=parts[i]
  local mesh=prototype:Clone()
  mesh.Name=old.Name
  mesh.Size=old.Size
  mesh.Color=old.Color
  mesh.Material=old.Material
  mesh.Reflectance=old.Reflectance
  mesh.CastShadow=old.CastShadow
  if key=="Thorax" then mesh.Size=V(2.73,3.59,1.26) end
  if shiny and mesh.Material==wet then
   local coat=shiny:Clone()
   coat.Color=old.Color
   coat.Parent=mesh
  end
  mesh.Transparency=old.Transparency
  mesh.Parent=body
  parts[i]=mesh
  old:Destroy()
 end
end
local function pose(g,frame)
 for i,offset in g do frames[i]=frame*offset end
end
local function rod(g,a,b,r,color,name)
 local v=b-a
 return piece(g,name,CFrame.lookAt((a+b)/2,b),r,r,v.Magnitude+r*.5,color)
end
local trunk,neck,face=group(),group(),group()
piece(trunk,"Overcoat",C(0,1.27,.1),.9,2.56,.77,hide)
piece(trunk,"Haunch",C(0,.05,.03),1.54,1.11,1.07,hide)
piece(trunk,"Keel",C(0,1.99,.11),1.76,1.74,1.09,coal)
piece(trunk,"Withers",C(0,2.55,.13),2.81,1.05,1.33,hide)
piece(trunk,"Sternum",C(0,2.07,-.47)*A(-.19,0,0),.15,1.16,.16,skin)
for i=0,10 do
 local f=i/10
 local radius=.19+.09*f
 piece(trunk,"Vertebra",C(0,.23+f*2.55,.51+.25*f+.083*cos(7*f))*A(-.38,0,0),radius,.27,.43,"61564a")
end
for _,s in {-1,1} do
 piece(trunk,"Scapula",C(.68*s,2.36,.52)*A(.15,0,-s*.38),.84,1.73,.46,rag)
 rod(trunk,V(0,2.33,-.57),V(1.3*s,2.73,-.27),.23,skin,"Clavicle")
 rod(trunk,V(.67*s,-.14,.17),V(.28*s,1.51,.32),.32,rag,"Flank")
 for j=0,5 do
  local r=1.08-j*.083
  local y=2.39-j*.222
  local outer=V(r*s,y,-.12)
  rod(trunk,V(.087*s,y-.15,-.55+j*.034),outer,.145,rag,"Rib")
  rod(trunk,outer,V(.42*s,y+.1,.49),.167,skin,"Rib")
 end
end
piece(neck,"Nape",C(),.65,.73,2.02,hide)
for _,s in {-1,1} do
 piece(neck,"Sinew",C(.24*s,-.11,0)*A(0,.06*s,0),.19,.22,1.97,skin)
end
for j=-2,2 do piece(neck,"Spine",C(0,.31,j*.31),.35,.32,.26,rag) end

-- Long nasal bones, broken zygomatic arches and recessed eyes. Local -Z is forward.
piece(face,"Cranium",C(0,.08,.07),1.46,1.44,1.43,bone,ivory)
piece(face,"Brow plate",C(0,.27,-.41)*A(-.23,0,0),1.34,.86,.83,bone,ivory)
piece(face,"Bridge",C(0,-.35,-.77)*A(-.63,0,0),.73,.77,1.94,bone,ivory)
piece(face,"Nasal cavity",C(0,-.93,-1.45)*A(-.64,0,0),.34,.43,.47,void)
piece(face,"Palate",C(0,-.87,-.82)*A(-.39,0,0),.5,.21,1.19,shadow,ivory)
for _,s in {-1,1} do
 piece(face,"Temple",C(s*.57,.04,-.25),.55,.91,1.05,shadow,ivory)
 piece(face,"Orbit",C(s*.51,.02,-.577)*A(0,-s*.39,s*.22),.76,.83,.56,bone,ivory)
 piece(face,"Socket",C(s*.51,-.01,-.69)*A(0,-s*.32,s*.26),.63,.66,.48,void)
 piece(face,"Pinpoint",C(s*.479,-.025,-.935),.062,.067,.055,"b7d5c7",Enum.Material.Neon)
 piece(face,"Brow",C(s*.48,.32,-.75)*A(0,-s*.35,s*.28),.89,.18,.31,bone,ivory)
 piece(face,"Cheek",C(s*.56,-.37,-.51)*A(-.42,-s*.29,0),.26,.28,.97,bone,ivory)
 piece(face,"Rostrum",C(s*.204,-.72,-1.19)*A(-.66,s*.07,0),.184,.4,1.14,bone,ivory)
 piece(face,"Jaw",C(s*.31,-.75,-.73)*A(-.56,s*.15,0),.139,.2,1.5,shadow,ivory)
 for j=0,2 do
  piece(face,"Molar",C(s*.26,-.83-j*.075,-.87-j*.16)*A(-.32,0,0),.114,.26,.158,bone,ivory,"block")
 end
end
local limbs={}
for _,s in {-1,1} do
 local l={arm=group(),fore=group(),hand=group(),thigh=group(),shin=group(),hock=group(),foot=group()}
 limbs[s]=l
 local function limb(g,len,r,upper)
  piece(g,"Joint",C(),r,r*1.15,r,upper and hide or skin)
  piece(g,"Tendon",C(0,0,-len*.5),r*.52,r*.62,len+.25,upper and hide or rag)
  piece(g,upper and "Biceps" or "Calf",C(0,0,-len*.43),r*.94,r,len*.96,upper and rag or hide)
  piece(g,"Cord",C(.07,r*.29,-len*.5)*A(.06,0,0),r*.19,r*.22,len*.91,skin)
 end
 limb(l.arm,2.55,.66,true)
 limb(l.fore,2.61,.405,false)
 limb(l.thigh,2.13,.79,true)
 limb(l.shin,1.88,.54,false)
 limb(l.hock,1.39,.32,false)
 piece(l.hand,"Palm",C(0,-.18,0),.52,.78,.34,rag)
 local tips={}
 for j=1,4 do
  local x=(j-2.5)*.128
  local knuckle=V(x*1.74,-1.22+.13*math.abs(j-2.4),-.047)
  local tip=knuckle+V(-s*.046,-.47,-.24)
  rod(l.hand,V(x,-.33,0),knuckle,.111,skin,"Finger")
  piece(l.hand,"Knuckle",C(knuckle),.127,.155,.14,rag)
  rod(l.hand,knuckle,tip,.099,rag,"Hook")
  tips[j]=tip
  if j>1 then
   local dip=(tip+tips[j-1])*.5-V(0,j==3 and .21 or .074,0)
   rod(l.hand,tips[j-1],dip,.024,"8d9784","Mucus")
   rod(l.hand,dip,tip,.022,"809888","Mucus")
  end
 end
 rod(l.hand,V(-s*.15,-.08,0),V(-s*.49,-.78,-.23),.15,skin,"Thumb")
 l.drop=piece(l.hand,"Droplet",C(tips[2]),.058,.17,.058,"9aa59a")
 piece(l.foot,"Hock",C(0,.11,.16)*A(.48,0,0),.44,.57,.86,hide)
 for j=-1,1 do piece(l.foot,"Toe",C(.15*j,-.1,-.277)*A(0,-.12*j,0),.194,.3,.83,rag) end
end
art.ChildAdded:Connect(install)
for _,o in art:GetChildren() do if o:IsA("MeshPart") then task.spawn(install,o) end end
-- Analytic two-link joints. Project a bend direction onto the plane normal to the reach.
local function bend(a,b,pole,u,v)
 local delta=b-a
 local d=delta.Magnitude
 local dir=delta/d
 local along=(d*d+u*u-v*v)/(2*d)
 return a+dir*along+(pole-dir*dir:Dot(pole)).Unit*math.sqrt(math.max(0,u*u-along*along))
end
local function segment(g,root,a,b)
 pose(g,root*CFrame.lookAt(a,b,Vector3.xAxis))
end
-- One cycle covers 8.5 studs. During stance the paw moves back exactly as
-- far as the root advances, then arcs forward in the recovery phase.
local cycleLength=8.5
local function contact(distance)
 local travel=distance%cycleLength
 if travel<3.2 then return travel-1.6,0 end
 local f=(travel-3.2)/(cycleLength-3.2)
 return 1.6-3.2*f*f*(3-2*f),sin(math.pi*f)^2
end
-- Plant one segmented wet print per alternating stride. The ground normal
-- sets the sole plane even on tilted decks and stairs. No replicated parts.
local contacts={}
local trace=Instance.new("Folder")
trace.Name="Wet tracks"
trace.Parent=workspace
local rays=RaycastParams.new()
rays.FilterType=Enum.RaycastFilterType.Include
rays.RespectCanCollide=true
local function imprint(foot)
 local town=workspace:FindFirstChild("Briar Glen")
 if not town then return end
 rays.FilterDescendantsInstances={town,workspace.Terrain}
 local hit=workspace:Raycast(foot.Position+V(0,1.85,0),V(0,-5.6,0),rays)
 if not hit or hit.Normal.Y<.6 or hit.Material==Enum.Material.Water then return end
 local right=foot.LookVector:Cross(hit.Normal)
 if right.Magnitude<.05 then return end
 local basis=CFrame.fromMatrix(hit.Position+hit.Normal*.027,right.Unit,hit.Normal)
 local printModel=Instance.new("Model")
 printModel.Name="Spoor"
 local function mark(x,z,w,d,yaw)
  local p=Instance.new("Part")
  p.Name="Slime"
  p.Anchored=true
  p.CanCollide=false
  p.CanTouch=false
  p.CanQuery=false
  p.CastShadow=false
  p.Size=V(w,.046,d)
  p.Shape=Enum.PartType.Ball
  p.Color=Color3.fromRGB(27,35,31)
  p.Material=Enum.Material.SmoothPlastic
  p.Reflectance=.39
  p.Transparency=.14
  p.CFrame=basis*C(x,0,z)*A(0,yaw,0)
  p.Parent=printModel
 end
 mark(0,0,.49,.93,0)
 for j=-1,1 do mark(.18*j,-.56,.142,.43-.045*math.abs(j),-.19*j) end
 mark(.064,.66,.16,.87,-.12)
 printModel.Parent=trace
 table.insert(contacts,{model=printModel,age=0})
 if #contacts>140 then table.remove(contacts,1).model:Destroy() end
end
local lastPrint,step,clock=0,1,0
local function fade(dt)
 clock+=dt
 if clock<.2 then return end
 for k=#contacts,1,-1 do
  local track=contacts[k]
  track.age+=clock
  if track.age>=30 then
   track.model:Destroy()
   table.remove(contacts,k)
  elseif track.age>12 then
   local alpha=.14+.86*((track.age-12)/18)^1.45
   for _,p in track.model:GetChildren() do p.Transparency=alpha end
  end
 end
 clock=0
end
local function smooth(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
-- The empty strike opens wide on the rebound. A catch instead turns the
-- palms in, sinks through the knees and tucks the elbows toward the ribs.
local function draw(root,t,distance,low,glass,stamp,act,age,target,weight,victim)
 local strike=act=="Lunge"
 local haul=act=="Drag"
 local seize=act=="Grab"
 local recoil=strike and smooth((age-.22)/.14) or 0
 local gather=seize and smooth(age/.43) or 0
 local drag=haul and weight or 0
 local force=weight*(strike and (1-recoil*.52) or 1)
 low+=(.31-low)*weight
 local stride=distance*(2*math.pi/cycleLength)
 local breath=sin(t*1.34)*.047
 local arc=sin(stride*2)
 local hip=V(0,4.5+breath-low*(2.27+.18*arc),.22+low*1.23)
 hip+=V(0,-force*(.51+.32*gather)-drag*.16*arc,-force*(strike and 1.45 or .62))
 local spine=C(hip)*A(-.17-low*1.1+low*.083*arc-glass*.38,0,low*.085*cos(stride))
 spine*=A(-force*(strike and .46 or .35),force*(.1-.19*gather),drag*.095*cos(stride))
 pose(trunk,root*spine)
 local nape=spine*V(0,2.71,.05)
 local cycle=t%4.9
 local twitch=math.exp(-((cycle-.4)*14)^2)-.6*math.exp(-((cycle-.54)*20)^2)
 local tilt=(1-low)*(.17+.12*math.tanh(6*sin(t*.67))+.21*twitch)
 local skull=nape+V(.14*tilt,1.73-1.37*low+breath-.57*glass,-.81-.97*low)
 skull+=V(0,-force*(.64+.31*gather),-.49*force)
 pose(neck,root*CFrame.lookAt((nape+skull)/2,skull))
 pose(face,root*C(skull)*A(.045+.25*low+.09*twitch-force*(.21+.32*gather),.056*sin(t*.83)+.13*twitch,tilt-.25*force))
 for s,l in limbs do
  local shoulder=spine*V(1.29*s,2.59,-.12)
  local phase=distance+(s==1 and 0 or cycleLength*.5)
  local reach,lift=contact(phase)
  local rear,kick=contact(phase+3.26)
  local wrist=shoulder+V(.28*s,-5.04,-.36)
  wrist=wrist:Lerp(V(1.41*s,.6+lift*1.24,-2.18+reach),low)
  local palm=A(1.14*low,.27*s,s*.07)
  if weight>0 then
   local goal
   if strike then
    goal=shoulder+V(s*(.32+recoil*2.83),-1.1-recoil*1.3,-4.92+2.5*recoil)
   elseif seize then
    goal=V(math.clamp(target.X,-2,2)+s*(1.12-.58*gather),
     math.clamp(target.Y+.55-1.65*gather,1.38,5),math.clamp(target.Z,-6.4,-2.3)+gather*.48)
   else
    -- A route can veer around a wall. Follow the posed ankles, not the
    -- destination in ActTarget (which is behind the Caller).
    local foot=victim and victim:FindFirstChild(s==1 and "RightFoot" or "LeftFoot")
    goal=foot and root:PointToObjectSpace(foot.Position)+V(s*.1,.59,0)
     or V(s*.51,1.18+.12*arc,-2.55+.21*arc)
   end
   local delta=goal-shoulder
   if delta.Magnitude>5.14 then goal=shoulder+delta.Unit*5.14 end
   wrist=wrist:Lerp(goal,weight)
   palm=palm:Lerp(A(strike and 1.48 or .47,s*(strike and .32 or 1.1),-s*(.23+.55*gather)),weight)
  end
  local elbow=bend(shoulder,wrist,V(.42*s,0,1),2.55,2.61)
  segment(l.arm,root,shoulder,elbow)
  segment(l.fore,root,elbow,wrist)
  pose(l.hand,root*C(wrist)*palm)
  local drip=((t+s*.95)%3.4)/3.4
  local fall=math.max(0,(drip-.82)/.18)
  frames[l.drop]+=V(0,-drip*.12-fall*fall*2.24,0)
  local pelvis=hip+V(.54*s,0,0)
  local ankle=V(s*(.73+.15*low),.25+low*.89*kick,.24+s*.16+low*(1.81+rear))
  if weight>0 then
   local back,rise=contact(-phase)
   ankle=ankle:Lerp(V(.88*s,.25+drag*.65*rise,.53+s*.47+drag*back),weight)
  end
  local hock=ankle+V(.04*s,1.16-.23*low,.77+.25*low)
  local knee=bend(pelvis,hock,V(.55*s,.1,-1),2.13,1.88)
  knee=V(knee.X,math.max(.64,knee.Y),knee.Z)
  segment(l.thigh,root,pelvis,knee)
  segment(l.shin,root,knee,hock)
  segment(l.hock,root,hock,ankle)
  local foot=root*C(ankle)*A(0,-s*.18,0)
  pose(l.foot,foot)
  if stamp==s then imprint(foot) end
 end
end

local root,last,alpha,age,stride,low,elapsed=nil,nil,0,0,0,0,0
local painted,nextDrop=-1,0
local lastAct,lastAt,victim
local function draggedBody(destination)
 for _,p in players:GetPlayers() do
  if p:GetAttribute("Status")=="Taken" and p:GetAttribute("TakenTo")==destination then return p.Character end
 end
 return nil
end
return function(token,dt)
 fade(dt)
 local mode=token and token:GetAttribute("Mode")
 local visible=mode and mode~="Quiet"
 if visible then
  if not root or (root.Position-token.Position).Magnitude>18 or (mode~=last and (mode=="Glimpse" or last=="Glimpse")) then
   root=token.CFrame
   alpha=0
   low=mode=="Hunt" and 1 or 0
   stride=0
   age=0
   lastPrint=0
   step=1
  elseif mode~=last then age=0 end
  last=mode
  age+=dt
  alpha=math.min(1,alpha+dt/(mode=="Glimpse" and .24 or mode=="Glass" and .16 or 1.3))
  local prev=root.Position
  root=root:Lerp(token.CFrame,1-exp(-dt*22))
  local travel=((root.Position-prev)*V(1,0,1)).Magnitude
  stride=(stride+travel)%cycleLength
  if mode=="Hunt" or token:GetAttribute("Walk")==true then lastPrint+=travel end
 elseif root then
  alpha=math.max(0,alpha-dt/(last=="Glimpse" and .29 or last=="Glass" and .8 or 1.8))
  if alpha<=0 then body.Parent=nil; root=nil; last=nil; return end
 else return end
 local running=mode=="Hunt" or (visible and token:GetAttribute("Walk")==true)
 if visible then low+=((running and 1 or 0)-low)*(1-exp(-dt*(running and 12 or 6))) end
 elapsed+=dt
 -- Limit distant motion, but always sample short fades and fast movement.
 local cam=workspace.CurrentCamera
 if alpha==1 and painted==1 and cam and (cam.CFrame.Position-root.Position).Magnitude>55 and elapsed<1/24 then return end
 elapsed=0
 local glass=last=="Glass" and 1 or 0
 local silhouette=last=="Glimpse"
 local opacity=alpha*(silhouette and .78 or 1)
 if painted~=opacity then
  for _,p in parts do p.Transparency=1-opacity*(p.Name=="Mucus" and .68 or 1) end
  painted=opacity
 end
 -- Crouch behind glass so the sockets stay in the opening, then fall below the sill.
 local drop=glass*(visible and math.max(0,1-age*3.6)^2*5 or (1-alpha)^2*6)
 if not visible and glass==0 and not silhouette then drop=(1-alpha)^2*4.5 end
 local stamp
 if visible and running and not silhouette and glass==0 and lastPrint>=cycleLength*.5 then
  lastPrint%=cycleLength*.5
  stamp=step
  step=-step
 end
 local now=os.clock()
 local act=visible and token:GetAttribute("Act")
 local at=act and token:GetAttribute("ActAt")
 local seconds=at and math.max(0,workspace:GetServerTimeNow()-at) or 0
 local weight=0
 local ground=root*C(0,-3.1-drop-glass*.6,glass*2.27)
 local target=V(0,3,-4)
 if at and (act=="Lunge" or act=="Grab" or act=="Drag") then
  local pos=token:GetAttribute("ActTarget")
  if typeof(pos)=="Vector3" then target=ground:PointToObjectSpace(pos) end
  if act=="Lunge" then
   weight=smooth(seconds/.14)*smooth((config.Lunge.Show-seconds)/.13)
  elseif act=="Grab" then
   weight=smooth((seconds+.055)/.15)*smooth((config.Lunge.Grab-seconds)/.18)
  else
   if lastAt~=at or not victim or not victim.Parent then victim=draggedBody(pos) end
   weight=smooth(seconds/.19)*smooth((config.Taken.Duration-config.Taken.Hold-seconds)/.24)
  end
  if act~="Drag" then
   local aim=(target*V(1,0,1))
   if typeof(pos)=="Vector3" and aim.Magnitude>.4 then
    ground*=C():Lerp(CFrame.lookAt(Vector3.zero,aim),weight)
    target=ground:PointToObjectSpace(pos)
   end
  end
  if (lastAct~=act or lastAt~=at) and seconds<.45 then
   if act=="Lunge" and type(score.lunge)=="function" then score.lunge(root.Position) end
   if act=="Grab" and type(score.grab)=="function" then score.grab(root.Position) end
  end
  lastAct,lastAt=act,at
 end
 if act~="Drag" then victim=nil end
 draw(ground,now,stride,low,glass,stamp,act,seconds,target,weight,victim)
 if visible and not silhouette and alpha==1 and cam and (cam.CFrame.Position-root.Position).Magnitude<24 and now>=nextDrop then
  nextDrop=now+3.4
  score.drip(root.Position-V(0,2.95,0))
 end
 if not body.Parent then body.Parent=workspace end
 workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
end
