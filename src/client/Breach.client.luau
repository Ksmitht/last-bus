-- He comes through a window or a door (Night.Signal "Breach", frame, "Glass" or "Wood"). The server hides the real pane
-- or door; this throws the pieces into the room and makes the noise. The frame's LookVector is the way they fly.
local me=game:GetService("Players").LocalPlayer
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Stagecraft=require(script.Parent:WaitForChild("Stagecraft"))
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local RANGE=170
-- sound name, gain, speed, delay
local NOISE={
 Glass={{"Boom",.75,1.15,0},{"GlassTap",1.5,.62,0},{"GlassTap2",1.4,.86,.03},{"ValleySnap",.8,1.45,.05},{"GlassTap2",.8,1.5,.31},{"GlassTap",.55,1.9,.52}},
 Wood={{"Boom",1.05,.86,0},{"ValleySnap",1.4,.72,0},{"DoorShut",1.3,.6,.03},{"ValleySnap",1,1.12,.11},{"DoorCreak",.8,1.5,.16},{"Step2",.6,1.5,.47}},
}
local SPEED={Glass=26,Wood=31}
local SCALE={Glass=1.15,Wood=1.32}
local CAPTION={Glass="A window shatters",Wood="A door splinters"}

local function breach(frame,kind)
 if typeof(frame)~="CFrame" or not NOISE[kind] then return end
 if me:GetAttribute("InDepot") or night:GetAttribute("Phase")~="Night" then return end
 local cam=workspace.CurrentCamera
 if not cam or (cam.CFrame.Position-frame.Position).Magnitude>RANGE then return end
 local stage=Stagecraft.new("Breach")
 stage.folder:SetAttribute("Kind",kind)
 local elapsed,nextNoise=0,1
 local step
 local function finish()
  step:Disconnect()
  stage:destroy()
 end
 step=Run.PreRender:Connect(function(dt)
  elapsed+=dt
  stage:step(dt)
  local due=NOISE[kind][nextNoise]
  while due and elapsed>=due[4] do
   nextNoise+=1
   stage:sound(due[1],frame.Position,due[2],due[3],RANGE)
   due=NOISE[kind][nextNoise]
  end
  -- The pieces are gone, or the night is over.
  if (elapsed>1.5 and not stage:busy()) or night:GetAttribute("Phase")~="Night" or me:GetAttribute("InDepot") then finish() end
 end)
 Stagecraft.caption(CAPTION[kind],frame.Position)
 local source=Stagecraft.template(kind.."Burst")
 if source and not stage.dead then
  local inside=frame.Position+frame.LookVector*4
  stage:shatter(source,frame,{speed=SPEED[kind],scale=SCALE[kind],floor=Stagecraft.ground(inside.X,inside.Z,frame.Y-4)})
 end
end
signal.OnClientEvent:Connect(function(kind,frame,what)
 if kind=="Breach" then breach(frame,what) end
end)
