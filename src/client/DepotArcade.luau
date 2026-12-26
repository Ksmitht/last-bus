-- Night Shift. Steer the little bus through gaps in the roadworks.
-- Scores last for this session and never grant currency.
local best=0
local hex=Color3.fromHex
local K=Enum.KeyCode
local controls=game:GetService("UserInputService")
local function actionLabel(text)
 local input=controls.PreferredInput
 if input==Enum.PreferredInput.Touch then return text end
 return text..(input==Enum.PreferredInput.Gamepad and "  /  A" or "  /  Space")
end
return function(page,button,label)
 local function block(parent,x,y,w,h,tint)
  local part=Instance.new("Frame")
  part.Position=UDim2.fromOffset(x,y)
  part.Size=UDim2.fromOffset(w,h)
  part.BackgroundColor3=hex(tint)
  part.BorderSizePixel=0
  part.Parent=parent
  return part
 end
 local road=block(page,20,64,240,256,"0b141c")
 road.ClipsDescendants=true
 local dashes={}
 for _,x in {80,160} do
  for i=-1,8 do table.insert(dashes,{block(road,x-1,0,3,16,"40555b"),x,i*32}) end
 end
 local function center(lane) return lane*80-40 end
 local bus=block(road,100,192,40,53,"f8bc57")
 block(bus,4,6,32,12,"193644")
 block(bus,4,36,32,8,"193644")
 for _,x in {5,27} do
  block(bus,x,0,8,4,"fff7d8")
  block(bus,x,49,8,4,"dd5041")
 end
 label(bus,"07",0,17,40,20,17,"122833")
 local obstacles={}
 for lane=1,3 do
  local b=block(road,center(lane)-32,-28,64,24,"c34b40")
  for i=0,3 do block(b,5+15*i,4,7,16,"ffe1b8").Rotation=30 end
  obstacles[lane]=b
 end
 local score=label(page,"",268,58,172,38,20,"ffc273")
 local record=label(page,"",268,94,172,23,15,"7de6c6")
 label(page,"Dodge the red gates.\nA / D  •  D-pad",264,126,176,56,15)
 local lane,points,y,playing,scroll=2,0,-28,false,0
 local function wave()
  y=-28
  local gap=math.random(1,3)
  local second=points<4 and gap%3+1 or gap
  for i,b in obstacles do
   b.Visible=i~=gap and i~=second
   b.Position=UDim2.fromOffset(center(i)-32,y)
  end
 end
 local function steer(step)
  if not playing then return end
  lane=math.clamp(lane+step,1,3)
  bus.Position=UDim2.fromOffset(center(lane)-20,192)
 end
 local play
 local function start()
  if playing then return end
  points,lane,playing=0,2,true
  bus.BackgroundColor3=hex("f8bc57")
  play.Visible=false
  steer(0)
  wave()
 end
 play=button(page,actionLabel("Start"),274,190,152,48,start)
 local left=button(page,"◀",274,258,72,62,function() steer(-1) end)
 local right=button(page,"▶",354,258,72,62,function() steer(1) end)
 for _,b in {play,left,right} do b.Selectable=false end
 local function input(k)
  if k==K.ButtonA or k==K.Space or k==K.Return then start()
  elseif k==K.A or k==K.Left or k==K.DPadLeft or k==K.ButtonL1 then steer(-1)
  elseif k==K.D or k==K.Right or k==K.DPadRight or k==K.ButtonR1 then steer(1) end
 end
 local function step(dt)
  score.Text=("SCORE  %03d"):format(points)
  record.Text=("BEST  %03d"):format(best)
  if not playing then return end
  local move=math.min(.08,dt)*math.min(440,162+points*13)
  scroll=(scroll+move)%32
  for _,dash in dashes do dash[1].Position=UDim2.fromOffset(dash[2],dash[3]+scroll) end
  local prev=y
  y+=move
  for i,b in obstacles do b.Position=UDim2.fromOffset(center(i)-32,y) end
  if y+24>192 and prev<245 and obstacles[lane].Visible then
   playing=false
   bus.BackgroundColor3=hex("ff7660")
   play.Text=actionLabel("Retry")
   play.Visible=true
  elseif y>256 then
   points+=1
   best=math.max(points,best)
   wave()
  end
 end
 return input,step
end
