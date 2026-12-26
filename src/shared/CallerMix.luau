-- Local mix decisions only. Score owns every Sound, position and caption.
-- Use the render clock for all envelopes so there are no delayed tasks to cancel.
local CallerMix={}
CallerMix.__index=CallerMix

local styles={
 Stalker={gain=.46,gap=1.6},
 Brute={gain=1.25,gap=.83},
 Trickster={gain=.69,gap=1.32},
 Searcher={gain=1,gap=.94},
 Listener={gain=.8,gap=1.18},
}
local neutral={gain=1,gap=1}
local breathing={Watch=true,Glass=true,Hunt=true,Patrol=true}
-- Keep the mouth free for a whole vocal, including a little travel time.
local holds={
 Stare=3.9,Shriek=2.95,Howl=4.95,Groan=4.5,Taken=6,
 Breath=2.55,Click=1.05,Rattle=1.7,Retreat=6,Help=2.6,Scratch=3.7,Mimic=3.6,
}

function CallerMix.new(state)
 local self=setmetatable({state=state or game:GetService("ReplicatedStorage"):WaitForChild("Night")},CallerMix)
 self:reset()
 return self
end

function CallerMix:reset()
 self.music,self.crickets=1,1
 self.live,self.scored=false,false
 self.time,self.blocked,self.nextBreath=0,0,0
 self.gain,self.speed=nil,nil
 self.cutAt=nil
 self.skipStare=false
end

function CallerMix:cue(kind,distance)
 if not self.live or distance>90 then return end
 local duration=holds[kind]
 if duration then
  self.gain,self.speed=nil,nil
  self.blocked=math.max(self.blocked,self.time+duration)
 end
 if kind=="Stare" and distance<66 and self.scored then
  -- Break the score just before the earliest possible attack (three seconds).
  -- Skip alternate stares so the silence never promises a charge.
  if not self.skipStare then self.cutAt=self.time+1.68 end
  self.skipStare=not self.skipStare
 elseif kind=="Shriek" or kind=="Taken" then
  self.cutAt=nil
 end
end

function CallerMix:update(dt,distance,hunting,scared,token,night)
 -- Nightfall passes a live-round boolean here, including its local depot check.
 -- A Hunter player's position must never leak through automatic AI cues.
 if not night or not token or self.state:GetAttribute("Mode")=="Hunter" then
  if self.live then self:reset() end
  return
 end
 self.live=true
 self.time+=dt
 self.gain,self.speed=nil,nil
 local mode=token:GetAttribute("Mode")
 local near=breathing[mode] and distance<90
 -- The opening stare can happen before the score unlocks. Save the first cut
 -- for an encounter where there's music to interrupt.
 self.scored=scared or self.state:GetAttribute("Climax")
 local chirp=near and math.clamp((distance-55)/35,0,1) or 1
 self.crickets+=(chirp-self.crickets)*(1-math.exp(-dt*(chirp<self.crickets and 14 or .95)))

 if self.cutAt and (not near or hunting or mode~="Watch" or self.time>=self.cutAt+1.38) then
  self.cutAt=nil
 end
 if self.cutAt and self.time>=self.cutAt and self.scored then
  self.music=0
 else
  self.music+=(1-self.music)*(1-math.exp(-dt*3))
 end

 -- Do not start a breath on a fleeting glimpse or the first frame of a scare.
 if not near or distance>=42 then
  self.nextBreath=math.max(self.nextBreath,self.time+.95)
  return
 end
 if self.nextBreath==0 then self.nextBreath=self.time+.95 end
 if self.time<self.blocked or self.time<self.nextBreath then return end
 local style=styles[self.state:GetAttribute("CallerStyle")] or neutral
 local power=math.clamp(self.state:GetAttribute("Power") or 0,0,3)
 local stage=math.clamp(self.state:GetAttribute("Desperation") or 0,0,3)
 local close=math.clamp((42-distance)/32,0,1)
 local drive=.13*power+.06*stage+.14*close+(hunting and .29 or 0)
 self.gain=(.38+.3*drive+.12*close)*style.gain
 self.speed=.92+.26*drive
 -- CallerDoor lasts 1.94s at normal speed. Leave room for its tail even at peak desperation.
 self.nextBreath=self.time+math.max(1.94/self.speed+.32,(5.7-3.45*drive)*style.gap)
end

function CallerMix:takeBreath()
 local gain,speed=self.gain,self.speed
 self.gain,self.speed=nil,nil
 return gain,speed
end

return CallerMix
