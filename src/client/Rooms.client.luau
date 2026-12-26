-- Follow the listener, including spectator and security cameras.
if workspace:GetAttribute("LastBusTest") and not workspace:GetAttribute("RoomsInTests") then return end
local storage=game:GetService("ReplicatedStorage")
local me=game:GetService("Players").LocalPlayer
local night=storage:WaitForChild("Night")
local sounds=require(storage:WaitForChild("Sounds"))
local score=require(storage:WaitForChild("Score"))

-- Local offsets from each Floor's centre (half a stud below the walking surface).
local sites={
 WardAir={room="Hospital",offset=Vector3.new(0,9,0)},
 DrainRun={room="Sewers",offset=Vector3.new(6,.8,0)},
 DispatchFan={room="Police",offset=Vector3.new(-14,5.7,-13)},
 LockerDraft={room="School",offset=Vector3.new(-19.2,6.6,0)},
 SealPlant={room="Bunker",offset=Vector3.new(0,6.5,-2)},
 VaultAir={room="Cemetery",offset=Vector3.new(0,8,0)},
 ColaCooler={offset=Vector3.zero},
}
for name in sites do
 if not sounds[name] then sites[name]=nil end
end
if not next(sites) then return end

local tracks={}
local function stop(name)
 local track=tracks[name]
 track.sound:Stop()
 track.point:Destroy()
 tracks[name]=nil
end
local function clear()
 for name in tracks do stop(name) end
end
for _,key in {"Phase","Mode","Round"} do night:GetAttributeChangedSignal(key):Connect(clear) end
me:GetAttributeChangedSignal("InDepot"):Connect(clear)
me.CharacterRemoving:Connect(clear)
me.CharacterAdded:Connect(clear)
me.AncestryChanged:Connect(clear)
script.Destroying:Connect(clear)

local function nearest(eye)
 local town=workspace:FindFirstChild("Briar Glen")
 if not town then return end
 local phase=night:GetAttribute("Phase")
 if phase=="Night" and night:GetAttribute("Mode")~="Classic" then return end
 if phase~="Night" and phase~="Lobby" then return end
 if phase=="Lobby" or me:GetAttribute("InDepot") then
  local lobby=town:FindFirstChild("Lobby")
  local annex=lobby and lobby:FindFirstChild("Annex")
  local part=annex and annex:FindFirstChild("Vending")
  if sites.ColaCooler and part and (eye-part.Position).Magnitude<sounds.ColaCooler.max then
   return "ColaCooler",part
  end
  return
 end
 local expansion=town:FindFirstChild("Expansion")
 local arch=expansion and expansion:FindFirstChild("Architecture")
 if not arch then return end
 local closest,anchor,best=nil,nil,math.huge
 for name,site in sites do
  if not site.room or score.failed[name] then continue end
  local room=arch:FindFirstChild(site.room)
  local floor=room and room:FindFirstChild("Floor")
  if floor then
   local d=(eye-floor.CFrame:PointToWorldSpace(site.offset)).Magnitude
   if d<sounds[name].max and d<best then closest,anchor,best=name,floor,d end
  end
 end
 return closest,anchor
end

local elapsed=0
game:GetService("RunService").Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<.05 then return end
 local step=math.min(1,elapsed/.32)
 elapsed=0
 local camera=workspace.CurrentCamera
 if not camera then clear() return end
 local wanted,part=nearest(camera.CFrame.Position)
 for name,track in tracks do
  if score.failed[name] or not track.point:IsDescendantOf(workspace) or
   (name==wanted and track.point.Parent~=part) then stop(name) end
 end
 if wanted and not tracks[wanted] and not score.failed[wanted] then
  local point=Instance.new("Attachment")
  point.Name="Room tone"
  point.Position=sites[wanted].offset
  point.Parent=part
  local sound=score.play(wanted,point,0)
  if sound then tracks[wanted]={point=point,sound=sound,fade=0} else point:Destroy() end
 end
 for name,track in tracks do
  track.fade=math.clamp(track.fade+(name==wanted and step or -step),0,1)
  if track.fade==0 then stop(name) else
   local gain=sites[name].room and score.roomGain or 1
   track.sound.Volume=sounds[name].volume*track.fade*gain
  end
 end
end)
