local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Actions=game:GetService("ContextActionService")
local Run=game:GetService("RunService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local remote=night:WaitForChild("Concourse")
local maps=require(Storage:WaitForChild("DepotMaps"))
local arcade=require(script.Parent:WaitForChild("DepotArcade"))
local lobby=workspace:WaitForChild("Briar Glen"):WaitForChild("Lobby")
local annex=lobby:WaitForChild("Annex")
local bays=lobby:WaitForChild("Bays")
local K=Enum.KeyCode
local hex,px=Color3.fromHex,UDim2.fromOffset
local mint,amber,paper,ink,slate="7de6c6","ffc273","fff2d9","101e26","28414a"
local function pad() return Input.PreferredInput==Enum.PreferredInput.Gamepad end
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent
 return o
end
local function label(parent,str,x,y,w,h,size,tint)
 return new("TextLabel",parent,{BackgroundTransparency=1,Position=px(x,y),Size=px(w,h),Text=str,
  TextSize=size,Font=Enum.Font.GothamMedium,TextWrapped=true,TextColor3=hex(tint or paper)})
end
local function button(parent,str,x,y,w,h,callback)
 local b=new("TextButton",parent,{Text=str,Font=Enum.Font.GothamBold,TextSize=16,TextColor3=hex(paper),
  BackgroundColor3=hex(slate),BorderSizePixel=0,Position=px(x,y),Size=px(w,h),Selectable=true})
 new("UICorner",b,{CornerRadius=UDim.new(0,7)})
 b.Activated:Connect(callback)
 return b
end
local gui=new("ScreenGui",me:WaitForChild("PlayerGui"),{Name="Concourse",DisplayOrder=23,ResetOnSpawn=false,
 ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local root=new("Frame",gui,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local page=new("Frame",root,{Name="Station",Visible=false,BorderSizePixel=0,BackgroundColor3=hex(ink),SelectionGroup=true})
local toast=label(root,"",0,0,420,52,15,amber)
toast.Name="Notice"
toast.Visible=false
toast.AnchorPoint=Vector2.new(.5,.5)
toast.Position=UDim2.fromScale(.5,.2)
toast.BackgroundColor3=hex(ink)
toast.BackgroundTransparency=.04
toast.ZIndex=5
new("UICorner",toast,{CornerRadius=UDim.new(0,8)})
local untilTime=0
local function notice(text)
 toast.Text=text
 toast.Visible=true
 untilTime=os.clock()+3
end

local station,scale,origin,first,step,input,cleanup
local openedAt=0
local function close()
 if not station then return end
 Actions:UnbindAction("DepotStation")
 if Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(page) then Gui.SelectedObject=nil end
 if cleanup then cleanup() end
 page.Visible=false
 page:ClearAllChildren()
 station,scale,origin,first,step,input,cleanup=nil,nil,nil,nil,nil,nil,nil
 me:SetAttribute("ConcourseOpen",nil)
end
local function quit()
 if station=="TrainHide" then remote:FireServer("Exit") else close() end
end

local function ballot()
 local choices={}
 for i,name in maps do
  local b=button(page,name,20,60+54*(i-1),406,46,function() remote:FireServer("Map",name) end)
  b.Name=name
  choices[i]=b
 end
 first=choices[table.find(maps,me:GetAttribute("MapVote")) or 1]
 local result=label(page,"",18,222,410,48,15,amber)
 label(page,"Your vote follows you into a circle. Ties go to the first rider who picked a tied map.",22,272,402,56,14)
 step=function()
  local id=me:GetAttribute("Bay")
  local myVote=me:GetAttribute("MapVote")
  local lines={}
  for _,bay in bays:GetChildren() do
   table.insert(lines,("Bay 0%s  •  %s"):format(bay.Name,bay:GetAttribute("Map") or maps[1]))
  end
  table.sort(lines)
  result.Text=table.concat(lines,"      ")
  for i,b in choices do
   local totals={}
   for _,bay in bays:GetChildren() do
    if not id or id==bay.Name then
     table.insert(totals,("0%s: %d"):format(bay.Name,bay:GetAttribute("MapVotes"..i) or 0))
    end
   end
   table.sort(totals)
   b.BackgroundColor3=hex(myVote==maps[i] and "226551" or slate)
   b.Text=(myVote==maps[i] and "✓  " or "")..maps[i].."     /     Bay "..table.concat(totals,"    ")
  end
 end
end

local function party()
 local hint=label(page,"",20,52,406,52,15,mint)
 local list=new("ScrollingFrame",page,{Name="Passengers",Position=px(20,110),Size=px(406,158),
  BorderSizePixel=0,BackgroundColor3=hex("0b161c"),CanvasSize=px(0,0),ScrollBarThickness=5})
 local footer=new("Frame",page,{Position=px(20,280),Size=px(406,46),BackgroundTransparency=1})
 -- Invite.client puts its button here. The list gives up the space only while there is one.
 local friends=new("Frame",page,{Name="RobloxFriends",Position=px(20,230),Size=px(406,42),BackgroundTransparency=1,Visible=false})
 local previous
 step=function()
  local hostId=me:GetAttribute("PartyHostId")
  local host=hostId and Players:GetPlayerByUserId(hostId)
  local leader=host==me
  local inviteId=me:GetAttribute("PartyInvite")
  local from=inviteId and Players:GetPlayerByUserId(inviteId)
  local joined,guests={},{}
  local outside=(leader or not hostId and not from) and friends:FindFirstChildOfClass("TextButton")~=nil
  friends.Visible=outside
  list.Size=px(406,outside and 112 or 158)
  local signature={tostring(hostId),tostring(from),tostring(me:GetAttribute("Bay")),tostring(outside)}
  for _,p in Players:GetPlayers() do
   if hostId and p:GetAttribute("PartyHostId")==hostId then
    table.insert(joined,p)
    table.insert(signature,"+"..p.Name..tostring(p:GetAttribute("Bay")))
   elseif leader and p:GetAttribute("InDepot") and not p:GetAttribute("PartyHostId")
    and not p:GetAttribute("Bay") and not p:GetAttribute("Departing") then
    table.insert(guests,p)
    table.insert(signature,p.Name)
   end
  end
  local stamp=table.concat(signature,"/")
  if previous==stamp then return end
  previous=stamp
  list:ClearAllChildren()
  footer:ClearAllChildren()
  local function send(action,target)
   return function() remote:FireServer(action,target) end
  end
  if hostId then
   hint.Text=leader and "Invite friends here, then lead everyone into an empty circle. You start when all have walked in."
    or "Follow @"..(host and host.Name or "host").." into the same circle to board together."
   local y=0
   for _,p in joined do
    local bay=p:GetAttribute("Bay")
    label(list,(p==host and "★  " or "").."@"..p.Name..(bay and "   /   Bay 0"..bay or "   /   Waiting"),4,y,390,36,15,p==host and amber or paper)
    y+=36
   end
   first=button(footer,leader and "Disband party" or "Leave party",0,0,406,46,send("Leave"))
   if leader and #guests==0 then label(list,"No other riders in this depot are free.",4,y,390,40,15,mint) y+=40 end
   for i,p in guests do
    local b=button(list,"Invite  @"..p.Name,6,y,388,42,send("Invite",p))
    if i==1 then first=b end
    y+=48
   end
   list.CanvasSize=px(0,y)
  elseif from then
   hint.Text="@"..from.Name.." invited you to a private party."
   label(list,"Only invited riders can board this bus.\nWalk into your host’s circle after joining.",20,16,366,120,17)
   first=button(footer,"Accept",0,0,198,46,send("Accept",from))
   button(footer,"Decline",208,0,198,46,send("Decline",from))
  else
   hint.Text="PRIVATE BUS    /    INVITATION ONLY"
   label(list,"Invite friends who are in this depot.\n\nThe first circle you enter together stays private until you leave or start.",
    20,outside and 4 or 12,366,outside and 104 or 132,outside and 16 or 17)
   first=button(footer,"Create private party",0,0,406,46,send("Create"))
  end
  if not hostId then list.CanvasSize=px(0,0) list.CanvasPosition=Vector2.zero end
  if pad() then Gui.SelectedObject=first end
 end
end

local function equipment()
 local aim=new("Attachment",workspace.Terrain,{Name="PracticeLamp"})
 local lamp=new("SpotLight",aim,{Angle=56,Range=36,Brightness=4,Enabled=false,Color=hex("fff1cf")})
 local flare=new("PointLight",aim,{Range=18,Brightness=3,Enabled=false,Color=hex("ff613d")})
 local charge,seconds,cell=50,0,true
 local function toggle() lamp.Enabled=charge>0 and not lamp.Enabled end
 local function light() if seconds<=0 then seconds=10 end end
 local status=label(page,"",8,0,430,34,15,mint)
 local torch=button(page,"F  •  Torch",10,36,145,46,toggle)
 local burn=button(page,"R  •  Flare",163,36,145,46,light)
 input=function(k)
  if k==K.F or k==K.ButtonY then toggle()
  elseif k==K.R or k==K.DPadRight then light() end
 end
 step=function(dt)
  aim.WorldCFrame=workspace.CurrentCamera.CFrame
  seconds=math.max(0,seconds-dt)
  flare.Enabled=seconds>0
  if lamp.Enabled then
   charge=math.max(0,charge-10*dt)
   if charge<=20 and cell then
    charge+=50
    cell=false
    notice("Spare cell fitted automatically  •  +50 charge")
   elseif charge<=0 then lamp.Enabled=false end
  end
  torch.Text=(pad() and "Y" or "F").."  •  Torch "..math.ceil(charge).."%"
  burn.Text=(pad() and "D-right" or "R").."  •  Flare"
  status.Text=seconds>0 and ("Flare protection  /  %ds left in this drill"):format(math.ceil(seconds))
   or cell and "Switch on the torch. Watch the spare cell kick in."
   or "Light a flare for ten seconds of safety in town."
 end
 cleanup=function() aim:Destroy() end
end

local function locker(entry)
 local closet=annex.TrainHide
 local dir=(entry-closet.Position)*Vector3.new(1,0,1)
 local look=dir.Magnitude>.1 and dir.Unit or closet.CFrame.LookVector
 local eye=closet.Position+Vector3.yAxis*1.35+look*(math.min(closet.Size.X,closet.Size.Z)/2+.32)
 local top=new("Frame",root,{Size=UDim2.fromScale(1,.38),BorderSizePixel=0,BackgroundColor3=hex("080d10"),ZIndex=0})
 local bottom=top:Clone()
 bottom.Position=UDim2.fromScale(0,.62)
 bottom.Parent=root
 label(page,"Stay quiet. Hide before he sees you.",8,4,430,28,16,mint)
 first=button(page,"E  /  B     Leave hiding spot",10,36,426,46,quit)
 step=function()
  workspace.CurrentCamera.CFrame=CFrame.lookAt(eye,eye+look)
 end
 cleanup=function() top:Destroy() bottom:Destroy() end
end

local function keys(_,state,object)
 if state==Enum.UserInputState.Begin and not Input:GetFocusedTextBox() then
  local k=object.KeyCode
  if k==K.ButtonB or k==K.Backspace or k==K.E then quit()
  elseif input then input(k) end
 end
 return Enum.ContextActionResult.Sink
end

local titles={Party="Private parties",Ballot="Map vote",Arcade="NIGHT SHIFT   /   07"}
local function open(kind,entry)
 if not me:GetAttribute("InDepot") or me:GetAttribute("BusFilm") or me:GetAttribute("FuseOpen") then return end
 if station or me:GetAttribute("Departing") then return end
 station=kind
 openedAt=os.clock()
 me:SetAttribute("ConcourseOpen",kind)
 local small=kind=="TrainGear" or kind=="TrainHide"
 local modal=kind~="TrainGear"
 page.Size=px(446,small and 92 or 342)
 page.AnchorPoint=Vector2.new(.5,small and 1 or .5)
 page.Position=small and UDim2.new(.5,0,1,-10) or UDim2.fromScale(.5,.5)
 page.Visible=true
 scale=new("UIScale",page,{Scale=1})
 new("UICorner",page,{CornerRadius=UDim.new(0,10)})
 local back
 if kind~="TrainHide" then
  local closeLabel=pad() and "B  •  Back" or Input.PreferredInput==Enum.PreferredInput.Touch and "Close" or "E  •  Close"
  back=button(page,closeLabel,small and 316 or 326,small and 36 or 10,small and 120 or 100,small and 46 or 40,quit)
  back.Selectable=kind~="Arcade"
  back.Modal=modal
 end
 if titles[kind] then
  local title=label(page,titles[kind],20,10,298,40,22,amber)
  title.TextXAlignment=Enum.TextXAlignment.Left
 end
 local binds={K.ButtonB,K.Backspace,K.E,K.ButtonX,K.Tab,K.ButtonSelect,K.O,K.H,K.B}
 if kind=="Arcade" then
  origin=annex.Arcade
  input,step=arcade(page,button,label)
  for _,k in {K.A,K.D,K.W,K.S,K.Left,K.Right,K.DPadLeft,K.DPadRight,K.ButtonL1,K.ButtonR1,K.Space,K.Return,K.ButtonA,K.Thumbstick1} do
   table.insert(binds,k)
  end
 elseif kind=="Party" then party()
 elseif kind=="Ballot" then ballot()
 elseif kind=="TrainHide" then locker(entry) first.Modal=true
 elseif kind=="TrainGear" then
  origin=annex.TrainGear
  equipment()
  for _,k in {K.F,K.R,K.ButtonY,K.DPadRight} do table.insert(binds,k) end
 end
 Gui.SelectedObject=nil
 Actions:BindActionAtPriority("DepotStation",keys,false,3100,table.unpack(binds))
 if step then step(0) end
 if pad() and first then Gui.SelectedObject=first end
end

new("BindableEvent",gui,{Name="Open"}).Event:Connect(open)
remote.OnClientEvent:Connect(function(kind,value)
 if kind=="Notice" then notice(value)
 elseif kind=="Emerge" then
  if station=="TrainHide" then close() end
 else open(kind,value) end
end)
me:GetAttributeChangedSignal("PartyInvite"):Connect(function()
 if me:GetAttribute("PartyInvite") then notice("Party invitation received. Open Party to answer.") end
end)
me:GetAttributeChangedSignal("BoardedAt"):Connect(function()
 if me:GetAttribute("BoardedAt") then
  close()
  task.defer(function() notice("MAP SELECTED    /    "..(me:GetAttribute("BoardingMap") or maps[1])) end)
 end
end)
Input.JumpRequest:Connect(function()
 local r=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
 if r and not station and me:GetAttribute("InDepot") and (r.Position-annex.TrainVault.Position).Magnitude<7 then
  remote:FireServer("Jump")
 end
end)

local elapsed=0
Run:BindToRenderStep("DepotStation",Enum.RenderPriority.Camera.Value+2,function(dt)
 if toast.Visible then
  toast.Visible=os.clock()<untilTime
  toast.Size=px(math.min(420,math.max(120,root.AbsoluteSize.X-20)),52)
 end
 if not station then return end
 local r=me.Character and me.Character:FindFirstChild("HumanoidRootPart")
 -- The server's open event can arrive before the new Training attribute or root position.
 local settled=os.clock()-openedAt>1
 if not r or not me:GetAttribute("InDepot") or me:GetAttribute("Departing") or me:GetAttribute("FuseOpen") or me:GetAttribute("BusFilm")
  or (origin and ((settled and (r.Position-origin.Position).Magnitude>12) or me:GetAttribute("Bay")))
  or (settled and station=="TrainHide" and me:GetAttribute("Training")~="Hide") then close() return end
 local area=root.AbsoluteSize
 scale.Scale=math.clamp(math.min((area.X-18)/446,(area.Y-16)/page.Size.Y.Offset),.4,1.22)
 elapsed+=dt
 if station~="Party" and station~="Ballot" or elapsed>=.15 then
  elapsed=0
  if step then step(dt) end
 end
 if pad() and first and (not Gui.SelectedObject or not Gui.SelectedObject:IsDescendantOf(page)) then Gui.SelectedObject=first end
end)
