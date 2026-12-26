-- What captions say and when they may say it. No services or instances here, so the rules can be tested on their own.
-- Captions.client listens to Score, asks these rules, and draws the lines.
local Rules={}

-- Every sound worth a caption, by Score cue: words, importance, and an optional group whose lines replace each other.
-- 3 = danger, 2 = someone needs you or something changed, 1 = good to know.
-- Written as what it SOUNDS like. A voice or step that isn't real gets the same words as one that is.
-- flat: the sound may also come from all around you. Then no direction is given, because nobody could hear one.
Rules.cues={
 -- The Night Caller
 Breath={"Heavy breathing",3},Growl={"A low growl",3},Stare={"Two clicks and a rising growl",3},
 Shriek={"A piercing shriek",3},Click={"A jaw clicks twice",3},Rattle={"Something rattles",3},Lunge={"Something lunges",3},
 Grab={"Claws seize someone",3},Whisper={"A rasp at your ear",3},Scratch={"Claws scrape the glass",3},
 Glass={"Tapping on glass",3},Knock={"Knocking",3},Drag={"Something is dragged away",3},
 Retreat={"Footsteps moving away",3,"heavy"},Howl={"A long howl",2},Groan={"A long groan",2},Taken={"A long cry fades away",2},
 Unleashed={"A deep groan fills the town",3},Blackout={"The lights die",3,nil,true},
 -- Voices
 Mimic={"A voice calls out",2},Help={"A voice cries “Help me!”",2},Plea={"A voice pleads, then roars",2},
 Bawl={"A roaring scream",2},Wail={"A long wail",2},Scream={"Someone cries out",2,"cry"},Captured={"Someone cries out",2,"cry"},
 ["A whisper in the distance"]={"A faint whisper",1},Snap={"A branch snaps",1},Chitter={"Rapid clicking",1},
 -- Doors, tools and power
 Door={"A door creaks",1},Rattling={"A locked door rattles",2},Tripwire={"A tripwire snaps",3},
 Shatter={"Glass breaks",2},Barricade={"A barricade falls",3},Bang={"A loud bang",2},Spark={"Sparks crack",2},
 Switch={"A switch clunks",1,"power"},Fuse={"A fuse snaps into place",1},Power={"Power hums back on",2,"power"},
 Relay={"A relay clanks",1,"power"},Battery={"Your flashlight flickers",1},
 -- Teammates
 Footsteps={"Footsteps",1,"steps"},Creak={"Floorboards creak",1,"steps"},Jump={"Feet land hard",1,"steps"},
 Splash={"Splashing through water",1,"water"},Wade={"Splashing into water",1,"water"},Crawl={"Someone crawls",2},
 Collapse={"A body hits the ground",2},Ping={"A ping",2,nil,true},Walkie={"Radio static",2,"radio"},
 -- The town
 Phone={"A phone rings",2},Alarm={"An alarm wails",2},Siren={"A siren wails",2},Horn={"A bus horn sounds",2},
 Radio={"Radio static",2,"radio"},Dog={"A dog barks",1},Crows={"Crows burst into the air",1},Lamp={"A light pops",1},
 Boom={"A deep rumble",2},Heartbeat={"Your heart races",2},
}
-- The same words must never tell a listener more than the ear does.
Rules.heavy={"Heavy footsteps",3,"heavy"}
Rules.running={"Heavy running footsteps",3,"heavy"}
-- Lines other scripts write themselves (the HUD's Caption event). Anything not listed is shown as written.
Rules.lines={
 ["Someone runs"]={"Someone runs",2,"steps"},["A house alarm goes off"]={"An alarm wails",2},
 ["A window shatters"]={"A window shatters",3},["A door splinters"]={"A door splinters",3},["Bones crack"]={"Bones crack",3},
 ["Someone knocks"]={"Knocking",3},["A knock from inside"]={"Knocking",3},
 ["Slow, dragging breath"]={"Slow, dragging breath",2},["The lights buzz and go out"]={"The lights buzz and die",2},
 ["Something else on the television"]={"Whispering",1},
 -- Weather and the hum of the town aren't captioned.
 Thunder=false,["A refrigerator hums"]=false,["A vending machine hums"]=false,["A sign buzzes"]=false,["Television static"]=false,
}
-- Recordings that only ever mean one thing: repeats and long ones keep their caption up without a new cue.
Rules.recordings={Phone="Phone",Alarm="Alarm",Dog="Dog",Caw="Crows",Caw2="Crows",Siren="Siren",Horn="Horn"}
Rules.lasting={Alarm=true,Siren=true,RadioStatic=true}
-- Under your own feet these are your own.
Rules.steps={Footsteps=true,Creak=true,Jump=true,Splash=true,Wade=true}

-- written: the words came from another script, so unknown ones are shown as they are. Unknown Score cues stay silent.
function Rules.find(kind,written)
 local spec=Rules.cues[kind]
 if spec or not written then return spec end
 spec=Rules.lines[kind]
 if spec==nil then return {kind,1} end
 return spec or nil
end

-- Hearing -----------------------------------------------------------------------------------------------------
Rules.floor=.012 -- quieter than this is lost under the wind
-- Share of a sound's volume left at a distance, as Roblox rolls it off.
function Rules.rolloff(mode,distance,near,far)
 near=math.max(near,.01)
 if distance<=near then return 1 end
 local inverse=near/distance
 if mode=="Inverse" then return inverse end
 if distance>=far then return 0 end
 local linear=(far-distance)/(far-near)
 if mode=="Linear" then return linear end
 if mode=="LinearSquare" then return linear*linear end
 return math.min(inverse,linear*linear)
end

-- Where a sound is from where you look: only a direction, never how far. right is the camera's RightVector.
function Rules.direction(offset,right)
 local x=offset.X*right.X+offset.Z*right.Z
 -- Forward on the ground, even while looking straight down.
 local z=offset.X*right.Z-offset.Z*right.X
 local flat=math.sqrt(x*x+z*z)
 if math.abs(offset.Y)>7 and math.abs(offset.Y)>flat then return offset.Y>0 and "above" or "below" end
 if flat<1 then return nil end
 local angle=math.deg(math.atan2(x,z))
 if math.abs(angle)<=45 then return "ahead" elseif math.abs(angle)>=135 then return "behind you" end
 return angle<0 and "left" or "right"
end
function Rules.compose(text,direction) return direction and text..", "..direction or text end

-- The lines on screen -----------------------------------------------------------------------------------------
Rules.limit=3
Rules.life=3.5
Rules.fade=.5
local Board={}
Board.__index=Board
function Rules.board() return setmetatable({lines={},order=0},Board) end
-- spec from the tables above, direction or nil, pos or nil. Returns the line, or nil if more important ones fill the board.
function Board:add(t,spec,direction,pos)
 local text,level,group=spec[1],spec[2],spec[3] or spec[1]
 for _,line in self.lines do
  if line.group~=group then continue end
  local same=line.direction==direction or not direction or not line.direction or (pos and line.pos and (pos-line.pos).Magnitude<25)
  if not same then continue end
  line.expires=math.max(line.expires,t+Rules.life)
  -- One event can raise several cues: the most telling one stays.
  if level<line.level and t-line.changed<1.2 then return line end
  if text~=line.text or (direction and direction~=line.direction and t-line.changed>.4) then
   line.text,line.level,line.direction=text,level,direction or line.direction
   line.changed=t
  end
  line.pos=pos or line.pos
  return line
 end
 self.order+=1
 local line={text=text,level=level,group=group,direction=direction,pos=pos,born=t,changed=t,expires=t+Rules.life,order=self.order}
 if #self.lines>=Rules.limit then
  local worst
  for i,other in self.lines do
   local w=worst and self.lines[worst]
   if not w or other.level<w.level or (other.level==w.level and other.changed<w.changed) then worst=i end
  end
  local w=self.lines[worst]
  if w.level>level or (w.level==level and t-w.born<1) then return nil end
  table.remove(self.lines,worst)
 end
 table.insert(self.lines,line)
 return line
end
-- Drops what is over. True if a line went away.
function Board:step(t)
 local changed=false
 for i=#self.lines,1,-1 do
  if t>=self.lines[i].expires then table.remove(self.lines,i) changed=true end
 end
 return changed
end
function Board:clear() table.clear(self.lines) end
return Rules
