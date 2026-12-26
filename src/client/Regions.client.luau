-- Keep the base weather, accessibility settings and spectator camera independent.
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local me=game:GetService("Players").LocalPlayer
local run=game:GetService("RunService")
local stage=require(script.Parent:WaitForChild("Stagecraft"))
local score=require(Storage:WaitForChild("Score"))
local school=workspace:WaitForChild("Briar Glen"):WaitForChild("Expansion"):WaitForChild("Architecture"):WaitForChild("School")
local grade=Instance.new("ColorCorrectionEffect")
grade.Name="LowerLine"
grade.Enabled=false
grade.Parent=game:GetService("Lighting")
local colors={["Blood Moon"]="ff9b86",["Heavy Fog"]="cedbd7",Blackout="abc0dc",["Silent Night"]="bbcdde"}
local tips={
 ["Blood Moon"]="His chases are faster. Save your sprint.",
 ["Heavy Fog"]="Follow the lights. Stay close to your crew.",
 Blackout="Emergency lights mark the way underground.",
 ["False Evacuation"]="A second bus appeared. Check the stop before boarding.",
 Earthquake="Fallen rubble blocks the roads. Look for a detour.",
 ["Silent Night"]="Listen for his footsteps.",
}
local active,at="",0
local function playing()
 return night:GetAttribute("Phase")=="Night" and not me:GetAttribute("InDepot")
end
local function refresh()
 local event=playing() and night:GetAttribute("RegionEvent") or ""
 if event==active then return end
 active=event
 at=os.clock()
 grade.Enabled=colors[event]~=nil
 if grade.Enabled then
  grade.TintColor=Color3.fromHex(colors[event])
  grade.Saturation=event=="Blood Moon" and .08 or -.17
  grade.Brightness=event=="Blackout" and -.045 or 0
 end
 if tips[event] then stage.toast(event:upper().."    •    "..tips[event],5) end
 if event=="Earthquake" and workspace.CurrentCamera then score.event("Boom",workspace.CurrentCamera.CFrame.Position) end
end
for _,key in {"Phase","RegionEvent"} do night:GetAttributeChangedSignal(key):Connect(refresh) end
me:GetAttributeChangedSignal("InDepot"):Connect(refresh)
night:WaitForChild("RegionNotice").OnClientEvent:Connect(function(text) stage.toast(text,4) end)
refresh()
run:BindToRenderStep("Ground tremor",Enum.RenderPriority.Camera.Value+7,function()
 if active~="Earthquake" or stage.gentle() or me:GetAttribute("SecurityFeed") or me:GetAttribute("BusFilm") then return end
 local t=os.clock()-at
 local cam=workspace.CurrentCamera
 if cam and t<3.3 then
  local fall=(1-t/3.3)^2
  cam.CFrame*=CFrame.Angles(.016*math.sin(35*t)*fall,0,.011*math.sin(27*t)*fall)
 end
end)
local chairs,lights={},{}
for _,o in school:GetChildren() do
 if o.Name=="Chair" then table.insert(chairs,{o,o:GetPivot()})
 elseif o.Name=="SchoolTube" then table.insert(lights,o.Glow) end
end
local inside,last=false,0
run.Heartbeat:Connect(function()
 if os.clock()-last<.05 then return end
 last=os.clock()
 local cam=workspace.CurrentCamera
 local near=playing() and cam and (cam.CFrame.Position-Vector3.new(-72,-160,34)).Magnitude<34
 if not near and not inside then return end
 inside=near
 local t=workspace:GetServerTimeNow()
 for i,lamp in lights do
  local f=(t+i*.13)%11
  lamp.Brightness=if not near or stage.gentle() or f>1 then 2.46 else 1.4+math.cos(f*9)*.94
 end
 for i,row in chairs do
  local p=((t+i*3.7)%23)
  local amount=near and math.clamp(math.min(p,9-p)*1.8,0,1) or 0
  if amount==row[3] then continue end
  row[3]=amount
  row[1]:PivotTo(row[2]*CFrame.new(0,0,amount*1.87)*CFrame.Angles(0,.41*amount,0))
 end
end)
