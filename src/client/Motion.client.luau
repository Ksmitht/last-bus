-- First-person movement: the torch in your hand, running bob, the look over your shoulder, vaulting, breath and stumbles
-- when you are spent, and the daze after a flashbang.
-- Controls: Space / A / Jump button at a low fence or smashed window vaults (no prompt, no automatic vault).
--  Look back while sprinting: hold C, hold R3 (press the right stick), or hold the "Look back" touch button.
--  C is Call for the Night Caller player only, who never looks back; Z X V, R1 L1 and D-pad left are field items.
-- Models: ReplicatedStorage.PolishArt.Torch<TorchStyle 0..4> and PolishArt.Hand, both pivoted at the barrel's centre with
--  -Z forward. Tuning attributes on PolishArt: ViewOffset (Vector3, added to the pose) and ViewScale (number).
-- Nightfall still owns the light: on/off, brightness, colour, range. This only moves its part (workspace.Torch) to the
--  lens while the hand is on screen. Everything stands down for cutscenes, menus, hiding, being down and spectating.
-- Reduce flicker or the system's reduced motion: no bob, sway, pump or stumble; the hand is still.
-- Camera: our offset is added late in the frame and taken off before the next frame's controls and camera read it.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local Storage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")
local Lighting=game:GetService("Lighting")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Score=require(Storage:WaitForChild("Score"))
local Vaulting=require(Storage:WaitForChild("Vaulting"))
local town=workspace:WaitForChild("Briar Glen")
local V,C,A,U=Vector3.new,CFrame.new,CFrame.Angles,UDim2.new
local rad,sin,abs,pi=math.rad,math.sin,math.abs,math.pi
local FLAT=V(1,0,1)
local BACK=rad(165) -- how far round you look
local LAG=rad(11) -- most the torch trails your view
local now=function() return workspace:GetServerTimeNow() end
local function ease(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function near(rate,dt) return 1-math.exp(-dt*rate) end
local function gentle() return me:GetAttribute("ReduceFlicker")==true or GuiService.ReducedMotionEnabled end
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.RespectCanCollide=true
walls.IgnoreWater=true

-- Screen -----------------------------------------------------------------------------------------------------
local ink,paper,teal,alert=Color3.fromHex("101e26"),Color3.fromHex("fff2d9"),Color3.fromHex("7de6c6"),Color3.fromHex("ff947e")
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="LastBusMotion",ResetOnSpawn=false,DisplayOrder=7,
 ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local hint=new("TextLabel",gui,{Name="Hint",AnchorPoint=Vector2.new(.5,0),Position=U(.5,0,.5,30),Size=U(0,0,0,26),
 AutomaticSize=Enum.AutomaticSize.X,BackgroundColor3=ink,BackgroundTransparency=.25,BorderSizePixel=0,Font=Enum.Font.GothamBold,
 TextSize=13,TextColor3=paper,Text="",Visible=false})
new("UICorner",hint,{CornerRadius=UDim.new(0,6)})
new("UIPadding",hint,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)})
local glance=new("TextButton",gui,{Name="LookBack",Size=U(0,100,0,46),BackgroundColor3=ink,BackgroundTransparency=.14,BorderSizePixel=0,
 Font=Enum.Font.GothamBold,TextSize=14,TextColor3=paper,Text="Look back",Selectable=false,Visible=false})
new("UICorner",glance,{CornerRadius=UDim.new(0,9)})
local glanceScale=new("UIScale",glance,{Scale=1})
local action=new("BindableEvent",gui,{Name="Action"})
local veil=new("ScreenGui",me.PlayerGui,{Name="LastBusDaze",ResetOnSpawn=false,DisplayOrder=-3,IgnoreGuiInset=true,Enabled=false})
local wash=new("Frame",veil,{Name="Wash",Size=U(1,0,1,0),BorderSizePixel=0,BackgroundColor3=Color3.fromHex("c3ced0"),BackgroundTransparency=1})
local blur=new("BlurEffect",Lighting,{Name="Daze",Size=0,Enabled=false})

-- Who and what -----------------------------------------------------------------------------------------------
local char,root,hum
local function body()
 char=me.Character
 root=char and char:FindFirstChild("HumanoidRootPart")
 hum=char and char:FindFirstChildOfClass("Humanoid")
 return root~=nil and hum~=nil
end
local function busy()
 if me:GetAttribute("FuseOpen") then return true end
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 if not hud then return true end
 if hud:GetAttribute("PaperOpen") then return true end
 local screen=hud:FindFirstChild("Root")
 for _,name in {"Map","SettingsPanel"} do
  local panel=screen and screen:FindFirstChild(name)
  if panel and panel.Visible then return true end
 end
 return false
end
-- On your feet, in your own eyes, with nobody else directing the camera.
local function playing(cam)
 return body() and night:GetAttribute("Phase")=="Night" and me:GetAttribute("Status")=="Playing" and me:GetAttribute("Role")~="Keeper"
  and not me:GetAttribute("Hiding") and not me:GetAttribute("InDepot") and not me:GetAttribute("FuseOpen")
  and me:GetAttribute("IntroDone")~=false and hum.Health>0
  and cam.CameraType==Enum.CameraType.Custom and cam.CameraSubject==hum
end
local on,blocked=false,true -- refreshed every frame
local base,last -- the camera before and after our offset
local exhausted=false
local function energy() return me:GetAttribute("Energy") or 100 end
local function sprinting()
 if not on or not root or root.Anchored then return false end
 local wet=me:GetAttribute("Wading") and ((Config.Wade or {}).Player or .55) or 1
 return hum.WalkSpeed/wet>(Config.Move.Walk+Config.Move.Sprint)/2 and (root.AssemblyLinearVelocity*FLAT).Magnitude>3
end

-- Vaulting ---------------------------------------------------------------------------------------------------
local remote
task.spawn(function() remote=night:WaitForChild("Vault",60) end)
local vaults={} -- player -> vault being played
local target
local pending,held,was,hop=nil,false,false,false
local tapped=false -- Action "vault"
local function seek()
 if not on or blocked or not remote or vaults[me] or root.Anchored then return nil end
 local cam=workspace.CurrentCamera
 local look=(base or cam.CFrame).LookVector*FLAT -- where you run, not the look over your shoulder
 if look.Magnitude<.05 then return nil end
 local stand=Vaulting.stand(root,hum)
 local plan=Vaulting.find(town,root.Position,look.Unit,stand)
 if not plan and hum.MoveDirection.Magnitude>.3 then plan=Vaulting.find(town,root.Position,hum.MoveDirection.Unit,stand) end
 return plan
end
local function winded() return exhausted or energy()<Vaulting.Cost end
local function ready() return not winded() and now()>=(me:GetAttribute("VaultReadyAt") or 0) end
-- Runs just after the control script has set hum.Jump, so the same key, button and touch control all work.
local function controls()
 if not on or blocked then
  pending,held,was,hop,tapped=nil,false,false,false,false
  return
 end
 local wants=hum.Jump
 if (wants and not was or tapped) and not vaults[me] and not pending then
  target=seek()
  if target and ready() then
   remote:FireServer(target.part)
   pending=os.clock()
   held=true
  end
 end
 was=wants
 tapped=false
 if pending and os.clock()-pending>.6 then pending=nil end
 -- Keep the ordinary hop out of it until the key is let go.
 if held and not wants and not pending and not vaults[me] then held=false end
 if held then hum.Jump=false elseif hop then hum.Jump=true end
 hop=false
end
local function feet(r,h) return r.Position-V(0,Vaulting.stand(r,h)-.12,0) end
local function begin(p,plan)
 local c=p.Character
 local r=c and c:FindFirstChild("HumanoidRootPart")
 local h=c and c:FindFirstChildOfClass("Humanoid")
 if p==me then pending=nil end
 if not r or not h or type(plan)~="table" then return end
 local v={plan=plan,root=r,hum=h,char=c,from=r.CFrame,began=os.clock(),joints={},p=0}
 for _,j in c:GetDescendants() do
  if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then v.joints[j.Name]=j end
 end
 -- Once only: from here the server's own Anchored=false is what ends it.
 r.Anchored=true
 vaults[p]=v
 Score.jump(feet(r,h),plan.kind=="Window" and Enum.Material.Wood or plan.part and plan.part.Material or Enum.Material.Wood,false)
 if p==me then Score.play("Rustle",SoundService,.42,1.3,true) end
end
task.spawn(function()
 repeat task.wait(.1) until remote
 remote.OnClientEvent:Connect(function(what,a,plan)
  if what=="Go" then begin(a,plan)
  elseif what=="Stop" then vaults[a]=nil
  elseif what=="No" then
   gui:SetAttribute("Refused",a)
   -- Nothing to vault after all: hop, as the button says.
   if pending and a~="cooldown" and a~="winded" then hop,held=true,false end
   pending=nil
  end
 end)
end)
-- The server moves the real body; everyone draws the same arc smoothly in between its updates.
local function carry()
 for p,v in vaults do
  if p.Character~=v.char or not v.root:IsDescendantOf(workspace) then vaults[p]=nil continue end
  local plan=v.plan
  -- Already set down by the server.
  if not v.root.Anchored then
   if not v.landed then Score.jump(feet(v.root,v.hum),Enum.Material.Ground,true) end
   vaults[p]=nil
   continue
  end
  local t=(now()-plan.at)/plan.time
  v.p=math.clamp(t,0,1)
  if t>=1 then
   if not v.landed then
    v.landed=true
    local hit=workspace:Raycast(plan.land,V(0,-6,0),walls)
    Score.jump(feet(v.root,v.hum),hit and hit.Material or Enum.Material.Ground,true)
   end
   if t>2 then vaults[p]=nil continue end
  end
  local mix=ease((os.clock()-v.began)/.15)
  local pos=v.from.Position:Lerp(Vaulting.path(plan,v.p),mix)
  v.root.CFrame=v.from.Rotation:Lerp(CFrame.lookAt(Vector3.zero,plan.dir),mix)+pos
 end
end
-- Knees up and a hand on the rail, for whoever is watching.
Run.PreSimulation:Connect(function()
 for p,v in vaults do
  if p==me then continue end
  local tuck=sin(pi*math.clamp(v.p,0,1))
  for name,turn in {RightHip=A(1.25*tuck,0,0),LeftHip=A(.8*tuck,0,0),RightKnee=A(-1.5*tuck,0,0),LeftKnee=A(-1.2*tuck,0,0),
   LeftShoulder=A(.9*tuck,0,-.25*tuck),Waist=A(-.3*tuck,0,0)} do
   local joint=v.joints[name]
   if joint and joint.Parent then joint.Transform*=turn end
  end
 end
end)

-- Looking back -----------------------------------------------------------------------------------------------
local looking={} -- which inputs are held
local turned=0 -- 0 ahead, 1 behind
local steer=nil -- the Humanoid whose AutoRotate we switched off
local function glancing() return next(looking)~=nil end
Input.InputBegan:Connect(function(input,used)
 if input.KeyCode==Enum.KeyCode.C and not used and not Input:GetFocusedTextBox() then looking.C=true
 elseif input.KeyCode==Enum.KeyCode.ButtonR3 then looking.R3=true end -- the camera script marks R3 as used
end)
Input.InputEnded:Connect(function(input)
 if input.KeyCode==Enum.KeyCode.C then looking.C=nil
 elseif input.KeyCode==Enum.KeyCode.ButtonR3 then looking.R3=nil end
 if input==looking.Touch then looking.Touch=nil end
end)
glance.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then looking.Touch=input end
end)
Input.WindowFocusReleased:Connect(function() table.clear(looking) end)
action.Event:Connect(function(what,value)
 if what=="vault" then tapped=true elseif what=="look" then looking.Action=value==true or nil end
end)
local function face(auto)
 if auto then
  if steer then steer.AutoRotate=true end
  steer=nil
 elseif not steer and hum then
  steer=hum
  hum.AutoRotate=false -- else the body turns with the view and you run at him
 end
end

-- The torch in your hand -------------------------------------------------------------------------------------
local view -- {model, parts, offsets, frames, lens, tint, fill, style}
local wrong=0 -- next try when the art is missing
local function drop()
 if view then view.model:Destroy() end
 view=nil
end
local function build(style)
 local art=Storage:FindFirstChild("PolishArt")
 local source=art and (art:FindFirstChild("Torch"..style) or art:FindFirstChild("Torch0"))
 if not source then return end
 drop()
 local v={model=Instance.new("Model"),parts={},offsets={},frames={},lens={},style=style,art=art}
 v.model.Name="Viewmodel"
 for _,piece in {source,art:FindFirstChild("Hand") or false} do
  if not piece then continue end
  local copy=piece:Clone()
  local size=art:GetAttribute("ViewScale")
  if type(size)=="number" and size>0 then copy:ScaleTo(copy:GetScale()*size) end
  local pivot=copy:GetPivot()
  for _,o in copy:GetDescendants() do
   if o:IsA("BasePart") then
    o.Anchored=true o.CanCollide=false o.CanQuery=false o.CanTouch=false o.CastShadow=false o.Massless=true
    table.insert(v.parts,o)
    table.insert(v.offsets,pivot:ToObjectSpace(o.CFrame))
    if piece==source and o.Material==Enum.Material.Neon then table.insert(v.lens,{part=o,color=o.Color}) end
   elseif o:IsA("JointInstance") or o:IsA("Constraint") or o:IsA("WeldConstraint") or o:IsA("LuaSourceContainer") or o:IsA("Light")
    or o:IsA("Sound") or o:IsA("ProximityPrompt") then o:Destroy() end
  end
  copy.Parent=v.model
 end
 -- The beam starts at the lens, so the hand itself needs a little light of its own.
 local lamp=new("Part",v.model,{Name="Fill",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,CastShadow=false,
  Transparency=1,Size=V(.05,.05,.05)})
 v.fill=new("PointLight",lamp,{Range=3.2,Brightness=.45,Shadows=false,Color=Color3.fromHex("ffeac4"),Enabled=false})
 table.insert(v.parts,lamp)
 table.insert(v.offsets,C(-.35,.75,.55))
 view=v
end
local torch,spot,breath,home
local function light()
 if torch and torch.Parent then return true end
 torch=workspace:FindFirstChild("Torch")
 spot=torch and torch:FindFirstChildOfClass("SpotLight")
 breath=torch and torch:FindFirstChild("Breath")
 home=breath and breath.CFrame
 return spot~=nil
end
local raised,lowered,back,run,stride=0,0,0,0,0
local aim=CFrame.identity
local function hold(cam,shown,dt,soft)
 local style=math.clamp(math.floor(tonumber(me:GetAttribute("TorchStyle")) or 0),0,4)
 if (not view or view.style~=style) and os.clock()>=wrong then
  wrong=os.clock()+1
  build(style)
 end
 if not light() then return end
 local lit=spot.Enabled
 raised=math.min(1,raised+dt/.45)
 lowered+=((lit and 0 or 1)-lowered)*near(8,dt)
 -- The hand trails quick turns, then catches up.
 local look=shown.Rotation
 aim=soft and look or aim:Lerp(look,near(turned>0 and 20 or 13,dt))
 local axis,angle=look:ToObjectSpace(aim):ToAxisAngle()
 local rel=angle>1e-3 and CFrame.fromAxisAngle(axis,math.min(angle,LAG)) or CFrame.identity
 aim=look*rel
 local t=os.clock()
 local swing=CFrame.identity
 local dx,dy=0,0
 if not soft then
  local tired=exhausted and 2.2 or 1
  swing=A(rad(.35*tired)*sin(t*1.7)+rad(1.5)*run*sin(stride*2),rad(.45*tired)*sin(t*1.1)+rad(2)*run*sin(stride),rad(1.6)*run*sin(stride))
  dx,dy=.05*run*sin(stride),-.045*run*abs(sin(stride))+.012*tired*sin(t*1.7)
 end
 -- Close to a wall, draw the torch in rather than through it.
 local ahead=workspace:Raycast(shown.Position,shown.LookVector*3.4,walls)
 back+=((ahead and math.clamp(3.4-ahead.Distance,0,1.5) or 0)-back)*near(14,dt)
 local v=vaults[me]
 local reach=v and sin(pi*v.p) or 0
 local rest=1-ease(raised)
 local half=math.tan(rad(cam.FieldOfView)/2)*cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)*1.7
 local extra=view and view.art:GetAttribute("ViewOffset")
 local place=V(math.min(.72,half*.55)+dx,-.68+dy-back*.12-lowered*.28-rest*1.3-(exhausted and .1 or 0)-reach*.22,-1.7+back+reach*.25)
 if typeof(extra)=="Vector3" then place+=extra end
 local grip=shown*C(place)*rel*swing*A(rad(3)-lowered*.42-rest*.7+reach*.55+back*.16,rad(4),-reach*.3)
 if view then
  if view.model.Parent~=cam then view.model.Parent=cam end
  for i,offset in view.offsets do view.frames[i]=grip*offset end
  workspace:BulkMoveTo(view.parts,view.frames,Enum.BulkMoveMode.FireCFrameChanged)
  view.fill.Enabled=lit
  view.fill.Color=spot.Color
  -- The glass shows what the beam is doing, including Nightfall's own dimming.
  local full=tonumber(me:GetAttribute("SkinBrightness")) or 0
  local glow=lit and math.clamp(spot.Brightness/(full>0 and full or 2.4),0,1) or 0
  if abs(glow-(view.glow or -1))>.03 or view.tint~=spot.Color then
   view.glow,view.tint=glow,spot.Color
   for _,l in view.lens do
    l.part.Material=glow>0 and Enum.Material.Neon or Enum.Material.Glass
    l.part.Color=Color3.fromHex("39434a"):Lerp(l.color:Lerp(spot.Color,.35),glow)
   end
  end
 end
 -- The beam leaves the glass, but never from the far side of a wall, and meets the middle of the view.
 local muzzle=view and (grip*C(0,0,-1.25)).Position or (shown*C(.2,-.3,-.36)).Position
 local out=muzzle-shown.Position
 local hit=workspace:Raycast(shown.Position,out,walls)
 if hit then muzzle=shown.Position+out.Unit*math.max(.1,hit.Distance-.3) end
 local beam=look*rel*swing
 torch.CFrame=CFrame.lookAt(muzzle,shown.Position+beam.LookVector*40,shown.UpVector)
 if breath then breath.WorldCFrame=shown*C(0,-.6,-1.46) end
end
local function putAway()
 raised,back,lowered=0,0,0
 if view and view.model.Parent then view.model.Parent=nil end
 if breath and home and breath.CFrame~=home then breath.CFrame=home end
end

-- Breath and stumbling ---------------------------------------------------------------------------------------
local nextBreath,out,nextTrip,tripAt,lean=0,false,0,-9,1
local function strain(soft)
 local e=energy()
 if e<=0 then exhausted=true elseif e>=Config.Move.Recover then exhausted=false end
 if not on then nextTrip=0 return end
 local t=os.clock()
 if (exhausted or e<35) and t>=nextBreath then
  out=not out
  local gain=exhausted and .85 or .2+.35*(1-e/35)
  Score.play(out and "Exhale" or "Breath",SoundService,gain,exhausted and 1.25 or 1.1,true)
  nextBreath=t+(exhausted and .95 or 1.5)*(.92+math.random()*.16)
 end
 local moving=(root.AssemblyLinearVelocity*FLAT).Magnitude>4 and hum.FloorMaterial~=Enum.Material.Air
 if not exhausted or not moving or vaults[me] then nextTrip=0 return end
 if nextTrip==0 then nextTrip=t+.4 end
 if t<nextTrip then return end
 nextTrip=t+1.3+math.random()*.9
 lean=-lean
 if not soft then tripAt=t end
 Score.step(feet(root,hum),hum.FloorMaterial,19,lean>0,true)
 Score.play("Rustle",SoundService,.3,1.1,true)
 gui:SetAttribute("Stumbles",(gui:GetAttribute("Stumbles") or 0)+1)
end

-- Camera -----------------------------------------------------------------------------------------------------
local function clear()
 if base and last then
  local cam=workspace.CurrentCamera
  -- Only if nobody has moved it since.
  if cam and (cam.CFrame.Position-last.Position).Magnitude<.01 and cam.CFrame.LookVector:Dot(last.LookVector)>.99999 then cam.CFrame=base end
 end
 base,last=nil,nil
end
Run:BindToRenderStep("MotionClear",Enum.RenderPriority.First.Value,function()
 clear()
 local cam=workspace.CurrentCamera
 on=cam~=nil and playing(cam)
 blocked=busy()
end)
Run:BindToRenderStep("MotionControls",Enum.RenderPriority.Input.Value+1,function()
 controls()
 carry()
end)
local arrow
Run:BindToRenderStep("MotionView",Enum.RenderPriority.Camera.Value+4,function(dt)
 local cam=workspace.CurrentCamera
 if not cam then return end
 on=playing(cam)
 local soft=gentle()
 strain(soft)
 local want=on and not blocked and not vaults[me] and glancing() and sprinting()
 turned=on and math.clamp(turned+(want and dt or -dt)/(soft and .34 or .19),0,1) or 0
 face(turned<=0)
 if not on then
  run=0
  putAway()
  return
 end
 local speed=root.Anchored and 0 or (root.AssemblyLinearVelocity*FLAT).Magnitude
 local grounded=hum.FloorMaterial~=Enum.Material.Air
 run+=((grounded and math.clamp((speed-3)/(Config.Move.Sprint-3),0,1) or 0)-run)*near(8,dt)
 stride+=speed*dt*.52
 local cf=cam.CFrame
 local shown=cf
 if turned>0 then shown=C(cf.Position)*A(0,ease(turned)*BACK,0)*cf.Rotation end
 if not soft then
  local lift=run*run -- barely there at a walk
  local roll,pitch,dip=-.32*lift*sin(stride),0,0
  local trip=os.clock()-tripAt
  if trip<.6 then
   local w=sin(pi*trip/.6)*(1-trip/.6*.4)
   roll+=2.4*w*lean pitch-=2.2*w dip-=.2*w
  end
  local v=vaults[me]
  if v then
   roll+=2.6*sin(pi*v.p)
   pitch-=3.2*sin(pi*v.p)
  end
  shown=shown*C(.035*lift*sin(stride),-.06*lift*abs(sin(stride))+dip,0)*A(rad(pitch),0,rad(roll))
 end
 if shown~=cf then
  base,last=cf,shown
  cam.CFrame=shown
 end
 hold(cam,shown,dt,soft)
 -- The edge arrow was worked out for the way you were facing.
 if turned>.1 then
  if not arrow or not arrow.Parent then
   local fx=me.PlayerGui:FindFirstChild("LastBusFX")
   arrow=fx and fx:FindFirstChild("GuideArrow")
  end
  if arrow then arrow.Visible=false end
 end
end)

-- Daze: a pale, soft wash that comes up once and clears once. Field.client draws the flash itself, above the HUD.
local daze=0
local function dazed(dt,soft)
 local left=(me:GetAttribute("BlindedUntil") or 0)-now()
 local live=night:GetAttribute("Phase")=="Night" and me:GetAttribute("Status")=="Playing"
 local goal=live and math.clamp(left/1.1,0,1) or 0
 daze=goal>daze and math.min(goal,daze+dt/(soft and .9 or .35)) or live and goal or math.max(0,daze-dt/.4)
 local show=daze>.004
 veil.Enabled=show
 blur.Enabled=show
 wash.BackgroundTransparency=1-ease(daze)*(soft and .42 or .62)
 blur.Size=ease(daze)*(soft and 9 or 20)
end

-- A few times a second: what can be vaulted, the hint, the touch button.
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 dazed(dt,gentle())
 elapsed+=dt
 if elapsed<.1 then return end
 elapsed=0
 target=seek()
 local kind=Input.PreferredInput
 local touch=kind==Enum.PreferredInput.Touch
 hint.Visible=target~=nil
 if target then
  local tired=winded()
  hint.Text=tired and "CATCH YOUR BREATH" or (touch and "JUMP" or kind==Enum.PreferredInput.Gamepad and "A" or "SPACE").."  •  VAULT"
  hint.TextColor3=tired and alert or paper
 end
 -- Beside the top row of the action buttons, at their size.
 local hud=me.PlayerGui:FindFirstChild("LastBus")
 local screen=hud and hud:FindFirstChild("Root")
 local buttons=screen and screen:FindFirstChild("Buttons")
 local show=touch and buttons~=nil and on and not blocked and (sprinting() or looking.Touch~=nil)
 glance.Visible=show
 if show then
  local size=buttons:FindFirstChildOfClass("UIScale")
  local k=size and size.Scale or 1
  local at=buttons.AbsolutePosition-gui.AbsolutePosition
  glanceScale.Scale=k
  glance.Position=U(0,at.X-106*k,0,at.Y)
  glance.TextColor3=turned>0 and teal or paper
 elseif looking.Touch then
  looking.Touch=nil
 end
 -- For the tests.
 gui:SetAttribute("Viewmodel",view and view.model.Parent and view.style or -1)
 gui:SetAttribute("Turned",math.floor(turned*100)/100)
 gui:SetAttribute("Target",target and target.kind or "")
 gui:SetAttribute("Exhausted",exhausted)
 gui:SetAttribute("Daze",math.floor(daze*100)/100)
end)
