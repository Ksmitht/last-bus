-- Personal discoveries. A tape stays in the world so everyone can collect it.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Progress=require(script.Parent:WaitForChild("Progress"))
local Rules=require(Storage:WaitForChild("Rewards"))
local town=workspace:WaitForChild("Briar Glen")
local night=Storage:WaitForChild("Night")
local signal=night:WaitForChild("Signal")
local walls=RaycastParams.new()
walls.FilterType=Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances={town,workspace.Terrain}
walls.RespectCanCollide=true
walls.IgnoreWater=true
local function playerRoot(p)
 if night:GetAttribute("Phase")~="Night" or p:GetAttribute("InDepot") or p:GetAttribute("Status")~="Playing"
  or p:GetAttribute("Role")=="Keeper" or not Progress.data[p] then return end
 return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end
local function news(p,text) signal:FireClient(p,"News",text) end
local function clear(root,point,target)
 local origin=root.Position+Vector3.new(0,1,0)
 local hit=workspace:Raycast(origin,point-origin,walls)
 return not hit or hit.Instance==target or (hit.Position-point).Magnitude<.35
end
local last=setmetatable({},{__mode="k"})
local function use(p,part,prompt)
 local root=playerRoot(p)
 if not root or not prompt.Enabled or p:GetAttribute("FieldRoom")~="Underground" or p:GetAttribute("Hiding")
  or p:GetAttribute("Carrying") or p:GetAttribute("Venting") or p:GetAttribute("SecurityFeed")
  or os.clock()-(last[p] or -10)<.4 then return end
 if (root.Position-part.Position).Magnitude>math.min(prompt.MaxActivationDistance+1.5,14) or not clear(root,part.Position,part) then return end
 last[p]=os.clock()
 local archive=Progress.data[p].Rewards.Archive
 if part.Name=="Tape" then
  local index=part:GetAttribute("Index")
  local tape=Rules.Tapes[index]
  if not tape then return end
  local added=Progress.discover(p,"Tape"..index)
  news(p,added and ("VHS %d/6  •  %s  •  Replay at the depot"):format(Rules.tapes(Progress.data[p].Rewards.Archive),tape[2]) or "Already in your journal")
  return
 end
 if p:GetAttribute("ArchiveEnding") then news(p,"The circuit is set  •  Catch the bus") return end
 local truth=part.Name=="Decoder"
 local need=truth and #Rules.Tapes or 2
 if Rules.tapes(archive)<need then news(p,("Find %d tapes first  •  %d collected"):format(need,Rules.tapes(archive))) return end
 p:SetAttribute("ArchiveEnding",truth and "Truth" or "Release")
 news(p,truth and "Black box decoded  •  Get the recording out on the bus" or "The seal clicks open  •  Something is moving below")
end
task.spawn(function()
 local expansion=town:WaitForChild("Expansion",60)
 local story=expansion and expansion:WaitForChild("Story",60)
 if not story then return end
 for _,part in story:GetDescendants() do
  local prompt=part:FindFirstChild("Use")
  if part:IsA("BasePart") and (part.Name=="Tape" or part.Name=="Seal" or part.Name=="Decoder")
   and prompt and prompt:IsA("ProximityPrompt") then
   prompt.Triggered:Connect(function(p) use(p,part,prompt) end)
  end
 end
 if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("LastBusTest") then
  local test=Instance.new("BindableFunction")
  test.Name="Test"
  test.OnInvoke=function(p,part)
   assert(part:IsDescendantOf(story),"unknown archive object")
   use(p,part,part.Use)
  end
  test.Parent=script
 end
end)

-- Weekly restrictions apply only to the player who signed up. Other players can use their usual controls.
local week
local function phase()
 local name=night:GetAttribute("Phase")
 if name=="Starting" then
  for _,p in Players:GetPlayers() do
   p:SetAttribute("ArchiveEnding",nil)
   p:SetAttribute("WeeklySprint",nil)
  end
 elseif name=="Night" then
  week=Rules.week(Rules.day(os.time()))
  local current=week
  task.delay(6,function()
   if week~=current or night:GetAttribute("Phase")~="Night" then return end
   for _,p in Players:GetPlayers() do
    if not playerRoot(p) then continue end
    local r=Progress.data[p].Rewards
    if r.Weekly==week and r.Completed<week and not (Rules.contract(week).Item=="Torch4" and p:GetAttribute("WeeklySprint")) then
     news(p,"Weekly  •  "..Rules.contract(week).Text)
    end
   end
  end)
 end
end
night:GetAttributeChangedSignal("Phase"):Connect(phase)
phase()
signal.OnServerEvent:Connect(function(p,kind,on)
 if kind~="Sprint" or on~=true or p:GetAttribute("WeeklySprint") or not playerRoot(p) then return end
 p:SetAttribute("WeeklySprint",true)
 local r=Progress.data[p].Rewards
 if week and r.Weekly==week and r.Completed<week and Rules.contract(week).Item=="Torch4" then
  news(p,"Sprint used  •  Retry Quiet feet next night")
 end
end)

-- Observe the real AI. A nearby witness needs an unobstructed view and a body in the valley.
local function observe(id,token)
 for _,p in Players:GetPlayers() do
  local root=playerRoot(p)
  if not root or (p:GetAttribute("FieldRoom") or "")~="" or p:GetAttribute("Hiding") then continue end
  if Progress.data[p].Rewards.Archive[id] or (token.Position-root.Position).Magnitude>75 then continue end
  if clear(root,token.Position,token) and Progress.discover(p,id) then
   for _,note in Rules.Notes do
    if note[1]==id then news(p,"New journal entry  •  "..note[2]) break end
   end
  end
 end
end
local marks=town:FindFirstChild("Marks") or workspace
local lastBeam,lastHide
while true do
 task.wait(.2)
 if night:GetAttribute("Phase")~="Night" then lastBeam,lastHide=nil,nil continue end
 local token=marks:FindFirstChild("Presence")
 local mode=token and token:GetAttribute("Mode")
 if not mode or mode=="Quiet" then continue end
 if mode=="Ceiling" or mode=="Sprawl" or mode=="Doorway" then observe(mode,token) end
 if token:GetAttribute("Peek") then observe("Peek",token) end
 if night:GetAttribute("Stare") or token:GetAttribute("Act")=="Lunge" then observe("Stare",token) end
 if token:GetAttribute("Act")=="Flinch" then
  local t=workspace:GetServerTimeNow()
  if (token:GetAttribute("BlindedUntil") or 0)>t then observe("Flash",token)
  elseif t-(night:GetAttribute("PowerReaction") or 0)<2 then observe("Flinch",token) end
 end
 local beam,hide=night:GetAttribute("BeamProvoked"),night:GetAttribute("LearnedHide")
 if beam and beam~=lastBeam and beam>0 then observe("Beam",token) end
 if hide and hide~=lastHide and hide~="" then observe("Pattern",token) end
 lastBeam,lastHide=beam,hide
end
