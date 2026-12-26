-- Short security recordings reconstructed from the room where each cassette was found.
-- One viewport and one room copy exist while a recording runs. No world camera or lighting changes.
local Run=game:GetService("RunService")
local Gui=game:GetService("GuiService")
local Input=game:GetService("UserInputService")
local player=game.Players.LocalPlayer
local V,U,hex=Vector3.new,UDim2.new,Color3.fromHex
local shots={
 Hospital={V(2,8,-13),V(11,4,0),V(-11,4,0)},
 Sewers={V(-1,7,15),V(9,2,1),V(-10,3,-8)},
 Police={V(-3,9,4),V(16,4,-10),V(18,3,1)},
 School={V(2,9,15),V(14,4,-9),V(-19,4,-5)},
 Bunker={V(-4,8,-16),V(-16,6,-2),V(15,6,-2)},
 Cemetery={V(2,10,-16),V(-13,3,1),V(13,4,10)},
}
local function new(kind,parent,settings)
 local o=Instance.new(kind)
 for k,v in settings do o[k]=v end
 o.Parent=parent
 return o
end
return function(panel,index,tape,stop)
 local reduced=player:GetAttribute("ReduceFlicker") or Gui.ReducedMotionEnabled
 local town=workspace:FindFirstChild("Briar Glen")
 local expansion=town and town:FindFirstChild("Expansion")
 local rooms=expansion and expansion:FindFirstChild("Architecture")
 local room=rooms and rooms:FindFirstChild(tape[1])
 local shot=shots[tape[1]]
 local screen=new("TextButton",panel,{Name="Recording",Text="",AutoButtonColor=false,BackgroundColor3=hex("081217"),
  BorderSizePixel=0,Position=U(0,16,0,68),Size=U(1,-32,1,-82),Selectable=true,ZIndex=9,ClipsDescendants=true})
 local view=new("ViewportFrame",screen,{Name="Footage",Size=U(1,0,1,0),BackgroundColor3=hex("152629"),BorderSizePixel=0,
  Ambient=hex("859b96"),LightColor=hex("d1fff8"),LightDirection=V(.3,-1,-.64),ImageColor3=hex("95dbc9")})
 local cam=new("Camera",view,{FieldOfView=61})
 view.CurrentCamera=cam
 local origin
 if room and shot and room:FindFirstChild("Floor") then
  origin=room.Floor.CFrame*CFrame.new(0,room.Floor.Size.Y*.5,0)
  local copy=room:Clone()
  for _,o in copy:GetDescendants() do
   if o:IsA("Light") or o:IsA("SurfaceGui") or o:IsA("ProximityPrompt") then o:Destroy() end
  end
  copy.Parent=view
 end
 local function title(name,y,height,font,color,max)
  local t=new("TextLabel",screen,{Name=name,BackgroundColor3=hex("081217"),BackgroundTransparency=.18,BorderSizePixel=0,
   Size=U(1,0,0,height),Position=y,TextScaled=true,TextWrapped=true,TextColor3=hex(color),Font=font,Text="",ZIndex=4})
  new("UIPadding",t,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)})
  new("UITextSizeConstraint",t,{MaxTextSize=max,MinTextSize=10})
  return t
 end
 local head=title("Counter",U(),28,Enum.Font.Code,"99f4d4",15)
 local caption=title("Transcript",U(0,0,1,-62),62,Enum.Font.GothamMedium,"fff2d9",19)
 local line=new("Frame",screen,{BackgroundColor3=hex("cceee4"),BackgroundTransparency=.86,Size=U(1,0,0,2),BorderSizePixel=0,Visible=not reduced})
 local marker=new("Frame",screen,{Name="Time",Position=U(0,0,1,-3),BackgroundColor3=hex("71e4c9"),Size=U(),BorderSizePixel=0,ZIndex=5})
 local pad=Input.PreferredInput==Enum.PreferredInput.Gamepad
 local before=Gui.SelectedObject
 for _,d in {"Up","Down","Left","Right"} do screen["NextSelection"..d]=screen end
 if pad then Gui.SelectedObject=screen end
 screen.Activated:Connect(stop)
 local start=os.clock()
 local function update()
  local t=os.clock()-start
  if t>=12 then stop() return end
  -- Reframe once, then tighten on the first detail. No hard cuts on reduced motion.
  local cut=math.floor(t/4)
  if origin then
   local eye,aim=shot[1],shot[2]
   if not reduced and cut==1 then aim=shot[3] end
   local zoom=reduced and 0 or (cut==2 and .32 or 0)+.085*(t%4)/4
   cam.CFrame=origin*CFrame.lookAt(eye:Lerp(aim,zoom),aim)
  end
  line.Position=U(0,0,t*.31%1,0)
  marker.Size=U(t/12,0,0,3)
  local top=("▶  %02d  /  %s   00:%02d   ■  STOP"):format(index,tape[1]:upper(),math.floor(t))
  if top~=head.Text then head.Text=top end
  if caption.Text~=tape[cut+3] then caption.Text=tape[cut+3] end
 end
 update()
 local connection=Run.PreRender:Connect(update)
 return function()
  connection:Disconnect()
  if pad and Gui.SelectedObject==screen and before and before.Parent and before~=screen then Gui.SelectedObject=before end
  screen:Destroy()
 end
end
