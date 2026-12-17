-- Proximity voice wiring (Audio API). Each player has a server-made AudioDeviceInput "Voice" (Voice.server).
-- For every other player this client builds three routes and opens or closes them with faders:
--   near:   Voice -> fader -> AudioEmitter on their character (heard through our AudioListener, gone by VoiceRange)
--   walkie: Voice -> band-pass -> distortion -> fader -> our speakers (both of you carry a walkie, both alive)
--   ghost:  Voice -> fader -> our speakers (both of you are out of the night, or on the bus)
-- The living never hear ghosts. Players without voice never transmit, so nothing here needs them; in Studio tests
-- (no voice) everything is still built, and the routing decision is mirrored in attrs for the tests.
local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local me=Players.LocalPlayer
local night=Storage:WaitForChild("Night")
local Config=require(Storage:WaitForChild("Config"))
local Score=require(Storage:WaitForChild("Score"))
local range=Config.VoiceRange or 60
local living={Playing=true,Down=true}
local function new(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props or {} do o[k]=v end
 o.Parent=parent
 return o
end
local function wire(a,b,parent) return new("Wire",parent,{SourceInstance=a,TargetInstance=b}) end
local rig=new("Folder",script,{Name="VoiceRig"})
local ok=pcall(function()
 rig:SetAttribute("Ready",false)
 local out=new("AudioDeviceOutput",rig,{Name="Speakers"})
 local listener=new("AudioListener",rig,{Name="Ears"})
 wire(listener,out,rig)
 rig:SetAttribute("Ready",true)
end)
if not ok then rig:SetAttribute("Ready",false) return end
local speakers,ears=rig.Speakers,rig.Ears
-- The listener rides the camera (first person, spectators and the ghost camera alike).
local function placeEars()
 local cam=workspace.CurrentCamera
 if cam and ears.Parent~=cam then ears.Parent=cam end
end
placeEars()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placeEars)
local links={}
local function teardown(p)
 local l=links[p]
 if not l then return end
 l.folder:Destroy()
 if l.emitter then l.emitter:Destroy() end
 links[p]=nil
end
local function build(p,input)
 teardown(p)
 local folder=new("Folder",rig,{Name=p.Name})
 local l={folder=folder,input=input}
 l.nearFader=new("AudioFader",folder,{Name="Near",Volume=0})
 wire(input,l.nearFader,folder)
 local filter=new("AudioFilter",folder,{Name="Radio",FilterType=Enum.AudioFilterType.Bandpass,Frequency=1700,Q=1.1})
 local crunch=new("AudioDistortion",folder,{Name="Crunch",Level=.32})
 l.walkieFader=new("AudioFader",folder,{Name="Walkie",Volume=0})
 wire(input,filter,folder) wire(filter,crunch,folder) wire(crunch,l.walkieFader,folder) wire(l.walkieFader,speakers,folder)
 l.ghostFader=new("AudioFader",folder,{Name="Ghost",Volume=0})
 wire(input,l.ghostFader,folder) wire(l.ghostFader,speakers,folder)
 links[p]=l
end
local function emitterFor(l,p)
 local char=p.Character
 local head=char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
 if not head then
  if l.emitter then l.emitter:Destroy() l.emitter=nil end
  return nil
 end
 if l.emitter and l.emitter.Parent==head then return l.emitter end
 if l.emitter then l.emitter:Destroy() end
 local emitter=new("AudioEmitter",head,{Name="VoiceEmitter"})
 pcall(function() emitter:SetDistanceAttenuation({[0]=1,[range*.35]=.7,[range*.75]=.2,[range]=0}) end)
 wire(l.nearFader,emitter,l.folder)
 l.emitter=emitter
 return emitter
end
-- Who hears whom right now: "near" (spatial), "walkie" (radio), "ghost" (out together) or "" (nothing).
local function routes(from)
 local phase=night:GetAttribute("Phase")
 if phase~="Night" then return true,false,false end
 local a,b=living[from:GetAttribute("Status")],living[me:GetAttribute("Status")]
 if a and b then
  return true,from:GetAttribute("Walkie")==true and me:GetAttribute("Walkie")==true,false
 end
 if a and not b then return true,false,false end -- ghosts can listen in on the living nearby (watch only)
 if not a and not b then return false,false,true end
 return false,false,false -- the living never hear ghosts
end
local talking={}
local acc=0
Run.Heartbeat:Connect(function(dt)
 acc+=dt
 if acc<.25 then return end
 acc=0
 placeEars()
 local summary={}
 for _,p in Players:GetPlayers() do
  if p==me then continue end
  local input=p:FindFirstChild("Voice")
  if not input or not input:IsA("AudioDeviceInput") then teardown(p) continue end
  local l=links[p]
  if not l or l.input~=input then build(p,input) l=links[p] end
  local near,walkie,ghost=routes(p)
  local emitter=near and emitterFor(l,p)
  l.nearFader.Volume=emitter and 1 or 0
  l.walkieFader.Volume=walkie and 1.15 or 0
  l.ghostFader.Volume=ghost and 1 or 0
  -- A burst of static when a walkie channel opens (Score.walkie, if the mix provides it).
  if walkie and not talking[p] and type(Score.walkie)=="function" then pcall(Score.walkie) end
  talking[p]=walkie or nil
  table.insert(summary,p.Name..":"..(emitter and "near" or "")..(walkie and "+walkie" or "")..(ghost and "ghost" or ""))
 end
 table.sort(summary)
 rig:SetAttribute("Routes",table.concat(summary,","))
end)
Players.PlayerRemoving:Connect(function(p) teardown(p) talking[p]=nil end)
