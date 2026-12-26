-- Afterlife on the client: the bar an eliminated player gets, and what everyone sees of their hints.
-- Rules, energy and targets belong to Afterlife.server. The CCTV view is Survival.client's (attribute SecurityFeed).
-- Keys: Z flicker, X whisper, C reveal, T cameras. Gamepad: X, A, B, D-pad up. Touch: tap. The follow camera keeps
-- Q / E, F, LB / RB and Y; the free camera keeps WASD, Shift, the sticks and the triggers.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Storage=game:GetService("ReplicatedStorage")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local remote=night:WaitForChild("Afterlife",120)
if not remote or remote:GetAttribute("Off") then return end
local Score=require(Storage:WaitForChild("Score"))
local pg=me:WaitForChild("PlayerGui")
local V,C,U,hex=Vector3.new,CFrame.new,UDim2.new,Color3.fromHex
local ink,paper,gold,teal,muted=hex("101e26"),hex("fff2d9"),hex("ffc273"),hex("7de6c6"),hex("8b9a9f")
local bold,mono=Enum.Font.GothamBold,Enum.Font.Code
local now=function() return workspace:GetServerTimeNow() end
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function gentle() return me:GetAttribute("ReduceFlicker")==true or Gui.ReducedMotionEnabled end
local function nightOn() return night:GetAttribute("Phase")=="Night" end

-- What everyone sees ------------------------------------------------------------------------------------------
-- Graphics writes a lamp's brightness only when it changes, in any order relative to this script. So remember the last
-- value it wrote, show a share of it, and put that value back at the end.
local flickers={}
local dull=Color3.fromRGB(55,54,50)
local function overlay(o,key,blend)
 local base,mine=o[key],nil
 return function(level)
  if o[key]~=mine then base=o[key] end
  o[key]=blend(base,level)
  mine=o[key] -- read back: properties round
 end,function()
  if o[key]==mine then o[key]=base end
 end
end
local function endFlicker(lamp)
 local f=flickers[lamp]
 if not f then return end
 flickers[lamp]=nil
 for _,x in f.parts do x[2]() end
end
local function flicker(lamp)
 if typeof(lamp)~="Instance" or not lamp:IsA("BasePart") or flickers[lamp] then return end
 local light=lamp:FindFirstChildWhichIsA("Light")
 if not light or not light.Enabled then return end
 local f={at=os.clock(),light=light,soft=gentle(),parts={}}
 table.insert(f.parts,{overlay(light,"Brightness",function(v,k) return v*k end)})
 if lamp.Name~="Fascia" then table.insert(f.parts,{overlay(lamp,"Color",function(v,k) return dull:Lerp(v,k) end)}) end
 flickers[lamp]=f
 Score.play("Buzz",lamp,.5,.8)
end
-- Three even dips. His own flicker is ragged and has no rhythm, so the living can tell them apart.
local function stepFlickers()
 for lamp,f in flickers do
  local span=f.soft and 4.5 or 2.7
  local u=(os.clock()-f.at)/span
  if u>=1 or not nightOn() or not lamp.Parent or f.light.Parent~=lamp or not f.light.Enabled or lamp:GetAttribute("Snapped") then
   endFlicker(lamp)
   continue
  end
  local level=1-(f.soft and .45 or .93)*math.sin(u*3*math.pi)^2
  for _,x in f.parts do x[1](level) end
 end
end

local signs={}
local function whisper(pos,normal,dir)
 local cam=workspace.CurrentCamera
 if not cam or (cam.CFrame.Position-pos).Magnitude>110 then return end
 local up=math.abs(normal.Y)>.8 and dir or V(0,1,0)
 up-=normal*up:Dot(normal)
 up=up.Magnitude>.01 and up.Unit or normal:Cross(V(1,0,0)).Unit
 local base=CFrame.fromMatrix(pos+normal*.05,up:Cross(normal),up,normal)
 local model=new("Model",nil,{Name="Frost sign"})
 local parts={}
 local function piece(size,cf,material,rest)
  local part=new("Part",model,{Size=size,CFrame=base*cf,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,
   Material=material,Color=hex("bfe9ff"),Transparency=1})
  table.insert(parts,{part=part,rest=rest})
  return part
 end
 local A=function(z) return CFrame.Angles(0,0,math.rad(z)) end
 local palm=piece(V(1,.95,.04),C(),Enum.Material.Neon,.42)
 for i,length in {.8,1,.94,.72} do
  piece(V(.2,length,.04),C((i-2.5)*.27,.5,0)*A((2.5-i)*7)*C(0,length/2,0),Enum.Material.Neon,.42)
 end
 piece(V(.22,.72,.04),C(-.48,-.2,0)*A(52)*C(0,.36,0),Enum.Material.Neon,.42)
 local rime=piece(V(.03,4.6,4.6),C(0,.2,-.02)*CFrame.Angles(0,math.pi/2,0),Enum.Material.Ice,.72)
 rime.Shape=Enum.PartType.Cylinder
 local glow=new("PointLight",palm,{Color=hex("a5dcff"),Range=9,Brightness=0,Shadows=false})
 local mist=new("ParticleEmitter",palm,{Texture="rbxasset://textures/particles/smoke_main.dds",Color=ColorSequence.new(hex("cfeeff")),
  Rate=me:GetAttribute("LowQuality") and 2 or 6,Lifetime=NumberRange.new(1.6,2.6),Speed=NumberRange.new(.3,.8),LightEmission=.25,
  EmissionDirection=Enum.NormalId.Back,SpreadAngle=Vector2.new(35,35),Size=NumberSequence.new(.5,1.9),
  Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.3,.83),NumberSequenceKeypoint.new(1,1)})})
 model.Parent=workspace
 table.insert(signs,{model=model,parts=parts,glow=glow,mist=mist,at=os.clock()})
 Score.play("Breath",palm,.85,.72)
end
local function stepSigns()
 for i=#signs,1,-1 do
  local s=signs[i]
  local t=os.clock()-s.at
  if t>=8 or not nightOn() then
   s.model:Destroy()
   table.remove(signs,i)
   continue
  end
  local k=math.clamp(t/.8,0,1)*math.clamp((8-t)/2.5,0,1)
  for _,x in s.parts do x.part.Transparency=1-(1-x.rest)*k end
  s.glow.Brightness=.9*k
  s.mist.Enabled=t<5.5
 end
end

local find=nil
local function endFind()
 if find then find.mark:Destroy() find=nil end
end
local function reveal(item,untilTime)
 endFind()
 if typeof(item)~="Instance" or type(untilTime)~="number" then return end
 local mark=new("Highlight",pg,{Name="AfterlifeFind",Adornee=item,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop,FillColor=hex("a5dcff"),
  FillTransparency=1,OutlineColor=hex("d6f1ff"),OutlineTransparency=1})
 find={mark=mark,item=item,from=now(),finish=untilTime}
end
local function stepFind()
 if not find then return end
 local t,item=now(),find.item
 if t>=find.finish or not nightOn() or not item.Parent or item:GetAttribute("Open") or item:GetAttribute("Taken") then endFind() return end
 local k=math.clamp((t-find.from)/.4,0,1)*math.clamp(find.finish-t,0,1)
 find.mark.OutlineTransparency=1-k
 find.mark.FillTransparency=1-.22*k
end

-- The bar ------------------------------------------------------------------------------------------------------
local gui=new("ScreenGui",pg,{Name="LastBusAfterlife",ResetOnSpawn=false,DisplayOrder=8,Enabled=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local W,H=376,74
local tray=new("Frame",gui,{Name="Tray",BackgroundColor3=ink,BackgroundTransparency=.15,BorderSizePixel=0,Size=U(0,W,0,H)})
new("UICorner",tray,{CornerRadius=UDim.new(0,9)})
local scale=new("UIScale",tray,{Scale=1})
local function label(parent,name,x,y,w,h,size,tint,font,align)
 return new("TextLabel",parent,{Name=name,BackgroundTransparency=1,Position=U(0,x,0,y),Size=U(0,w,0,h),Text="",TextSize=size,TextColor3=tint,
  Font=font,TextXAlignment=align or Enum.TextXAlignment.Left})
end
label(tray,"Heading",10,5,132,12,11,teal,mono).Text="HELP THE LIVING"
local count=label(tray,"Energy",W-72,5,62,12,11,gold,mono,Enum.TextXAlignment.Right)
local rail=new("Frame",tray,{Name="Rail",BackgroundColor3=hex("36474e"),BorderSizePixel=0,Position=U(0,146,0,9),Size=U(0,W-146-78,0,5)})
new("UICorner",rail,{CornerRadius=UDim.new(0,3)})
local fill=new("Frame",rail,{Name="Fill",BackgroundColor3=teal,BorderSizePixel=0,Size=U(0,0,1,0)})
new("UICorner",fill,{CornerRadius=UDim.new(0,3)})
local K=Enum.KeyCode
local POWERS={
 {"Flicker","Z","X",K.Z,K.ButtonX},
 {"Whisper","X","A",K.X,K.ButtonA},
 {"Reveal","C","B",K.C,K.ButtonB},
 {"Cameras","T","↑",K.T,K.DPadUp},
}
local buttons,binds={}, {}
for i,p in POWERS do
 local b=new("TextButton",tray,{Name=p[1],Position=U(0,8+(i-1)*91,0,22),Size=U(0,87,0,46),BackgroundColor3=hex("26363d"),BackgroundTransparency=.1,
  BorderSizePixel=0,Text="",Selectable=false})
 new("UICorner",b,{CornerRadius=UDim.new(0,8)})
 local center=Enum.TextXAlignment.Center
 buttons[p[1]]={frame=b,name=label(b,"Title",0,6,87,18,14,paper,bold,center),note=label(b,"Note",0,26,87,13,11,muted,mono,center),key=p[2],pad=p[3]}
 binds[p[4]],binds[p[5]]=p[1],p[1]
end
local function hud() return pg:FindFirstChild("LastBus") end
local function say(text,seconds)
 local h=hud()
 local toast=h and h:FindFirstChild("Toast")
 gui:SetAttribute("LastLine",text)
 if toast and toast:IsA("BindableEvent") then toast:Fire(text,seconds or 3) end
end
local function out()
 return nightOn() and night:GetAttribute("Mode")=="Classic" and me:GetAttribute("Status")=="Out" and me:GetAttribute("Role")~="Keeper"
  and not me:GetAttribute("InDepot")
end
-- The teammate on screen. In the free camera, whoever is closest to it.
local function watched()
 local h,cam=hud(),workspace.CurrentCamera
 local id=h and not h:GetAttribute("FreeCam") and h:GetAttribute("Watching")
 local best,bd=nil,math.huge
 for _,p in Players:GetPlayers() do
  local status=p:GetAttribute("Status")
  local r=p~=me and (status=="Playing" or status=="Down") and p:GetAttribute("Role")~="Keeper" and p.Character
   and p.Character:FindFirstChild("HumanoidRootPart")
  if not r then continue end
  if p.UserId==id then return p end
  local d=cam and (r.Position-cam.CFrame.Position).Magnitude or 0
  if d<bd then best,bd=p,d end
 end
 return best
end
local function left(kind) return math.max(0,(me:GetAttribute("After"..kind) or 0)-now()) end
local pressed=0
local function use(kind)
 if not gui.Enabled or not out() or os.clock()-pressed<.4 then return end
 pressed=os.clock()
 if left(kind)>0 then say(kind.." needs "..math.ceil(left(kind)).." more seconds",2) return end
 if (remote:GetAttribute("Energy") or 0)<(remote:GetAttribute(kind) or 0) then say("Not enough energy yet. Everyone who is out shares it.",3) return end
 if kind=="Whisper" then
  local cf=workspace.CurrentCamera.CFrame
  remote:FireServer(kind,cf.Position,cf.LookVector)
 elseif kind=="Cameras" then remote:FireServer(kind)
 else
  local p=watched()
  if p then remote:FireServer(kind,p) else say("There's nobody left to help",3) end
 end
end
for kind,b in buttons do b.frame.Activated:Connect(function() use(kind) end) end
new("BindableEvent",gui,{Name="Use"}).Event:Connect(use)
Input.InputBegan:Connect(function(k,processed)
 local kind=binds[k.KeyCode]
 if not kind or Input:GetFocusedTextBox() then return end
 -- The default jump control claims A even when there is nobody to jump.
 if processed and not (k.KeyCode==K.ButtonA and not Gui.SelectedObject and not Gui.MenuIsOpen) then return end
 use(kind)
end)
local reasons={
 Energy="Not enough energy yet. Everyone who is out shares it.",
 Gone="They're gone. Watch someone else.",
 Lamp="No lit lamp near them",
 Find="Nothing left to find near them",
 Far="Aim at a wall or the ground close to a teammate",
 Quiet="The fog won't carry it yet. Try again in a moment.",
}
remote.OnClientEvent:Connect(function(kind,a,b,c)
 if kind=="No" then if reasons[a] then say(reasons[a],3) end return end
 if not nightOn() or me:GetAttribute("InDepot") then return end
 if kind=="Flicker" then flicker(a) elseif kind=="Whisper" then whisper(a,b,c) elseif kind=="Reveal" then reveal(a,b) end
end)

-- Bottom centre if there is room, else the nearest place clear of the HUD, the chat, the thumbstick and the view.
local function place(screen,zone)
 local size,origin=screen.AbsoluteSize,screen.AbsolutePosition-gui.AbsolutePosition
 local touch=Input.PreferredInput==Enum.PreferredInput.Touch or hud():GetAttribute("ForceTouch")==true
 local s=math.clamp(math.min(size.X/790,size.Y/480),touch and .84 or .72,1.1)
 local w,h=W*s,H*s
 local blocks={}
 local function block(x,y,bw,bh) table.insert(blocks,{x-6,y-6,x+bw+6,y+bh+6}) end
 for _,o in screen:GetChildren() do
  if o:IsA("GuiObject") and o:GetAttribute("Panel") and (o.Visible or o.Name=="Toast") then
   local a=o.AbsolutePosition-screen.AbsolutePosition
   block(a.X,a.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y)
  end
 end
 if typeof(zone)=="Vector2" and zone.Y>0 then block(0,0,zone.X,zone.Y) end
 block(size.X/2-55,size.Y/2-42,110,84)
 if touch then
  local small=math.min(size.X,size.Y)<=500
  block(0,size.Y-(small and 140 or 260),small and 150 or 250,small and 140 or 260)
  block(size.X-(small and 95 or 170),size.Y-(small and 90 or 210),small and 95 or 170,small and 90 or 210)
 end
 local best,bx,by=math.huge,12,12
 local xs,ys={size.X/2-w/2,16,size.X-w-16},{size.Y-h-16,12}
 for _,b in blocks do
  table.insert(xs,b[1]-w) table.insert(xs,b[3])
  table.insert(ys,b[2]-h) table.insert(ys,b[4])
 end
 for _,x in xs do
  if x<8 or x+w>size.X-8 then continue end
  for _,y in ys do
   if y<8 or y+h>size.Y-8 then continue end
   local cost=math.abs(x+w/2-size.X/2)+(size.Y-y-h)*.6
   for _,b in blocks do
    cost+=math.max(0,math.min(x+w,b[3])-math.max(x,b[1]))*math.max(0,math.min(y+h,b[4])-math.max(y,b[2]))*10
   end
   if cost<best then best,bx,by=cost,x,y end
  end
 end
 scale.Scale=s
 tray.Position=U(0,origin.X+bx,0,origin.Y+by)
end
local greeted=nil
local function refresh()
 local h=hud()
 local screen=h and h:FindFirstChild("Root")
 local on=screen~=nil and out() and h:GetAttribute("HudVisible")==true and not h:GetAttribute("PaperOpen") and not me:GetAttribute("SecurityFeed")
 gui.Enabled=on
 if not on then return end
 if greeted~=night:GetAttribute("Round") then
  greeted=night:GetAttribute("Round")
  say("You can still help. Flicker a lamp, leave a sign or point out supplies.",6)
 end
 place(screen,h:GetAttribute("ChatZone"))
 local energy,max=remote:GetAttribute("Energy") or 0,remote:GetAttribute("Max") or 100
 fill.Size=U(math.clamp(energy/max,0,1),0,1,0)
 count.Text=energy.." / "..max
 local input=Input.PreferredInput
 for _,p in POWERS do
  local b=buttons[p[1]]
  local cost,wait=remote:GetAttribute(p[1]) or 0,left(p[1])
  local key=input==Enum.PreferredInput.Touch and "" or (input==Enum.PreferredInput.Gamepad and b.pad or b.key).."  "
  local ready=wait<=0 and energy>=cost
  b.name.Text=key..p[1]
  b.name.TextColor3=ready and paper or muted
  b.note.Text=cost==0 and "FREE" or wait>0 and math.ceil(wait).." S" or cost.." ENERGY"
  b.note.TextColor3=ready and gold or muted
 end
end
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 stepFlickers()
 stepSigns()
 stepFind()
 elapsed+=dt
 if elapsed<.1 then return end
 elapsed=0
 refresh()
end)
