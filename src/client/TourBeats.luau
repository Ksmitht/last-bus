-- The guided first night: what each prompt says, when it may show and which one goes first. No Roblox services here, so
-- tests/x_guide.luau can run it under Lune. FirstNight.client gathers the state `s` and draws the prompt.
-- Bits are saved (setting GuideBeats): never renumber them, only add.
-- The objective card says WHAT to do next; a prompt says HOW (which button, what it costs). Things that already explain
-- themselves when you find them (flares, spare cells, flashbangs, glow sticks, lockpicks) have no beat here.
local Tour={}
Tour.Auto,Tour.Skipped,Tour.Replay=0,1,2 -- setting GuideMode
-- Words for the three kinds of input: "keys", "pad", "touch".
local function hold(kind) return kind=="touch" and "Hold the prompt" or kind=="pad" and "Hold X" or "Hold E" end
local function toolText(id,name,use,swap)
 return function(kind,s)
  if s.tool==id then
   return (kind=="touch" and "Tap "..name or kind=="pad" and "Press RT" or "Press T").." "..use
  end
  return (kind=="touch" and "Tap Swap" or kind=="pad" and "Press LT" or "Press B").." "..swap
 end
end
local function tool(id) return function(s) return s.kit==true and (s.tools[id] or 0)>0 and s.did.Repair==true end end
-- rank: 1 = now or never, 2 = the step in front of you, 3 = good to know. danger: may show while he is close.
-- rest: seconds on screen before it steps aside for others (it comes back later). seen: seconds that count as learned.
Tour.List={
 {id="Crawl",bit=8,rank=1,danger=true,when=function(s) return s.down end,
  text=function(_,s) return s.solo and "You get up by yourself once. Next time he takes you" or "You can still crawl. The marker points to a teammate" end},
 {id="Hide",bit=6,rank=1,danger=true,rest=14,when=function(s) return s.close and not s.climax and not s.down end,
  text=function(kind) return kind=="touch" and "He's close. Find a closet or bed and hold the prompt"
   or "He's close. Find a closet or bed and "..(kind=="pad" and "hold X" or "hold E").." to hide" end},
 {id="Bus",bit=11,rank=1,danger=true,when=function(s) return s.bus and s.dist<45 end,
  text=function(kind,s) return hold(kind).." at the bus door to "..(s.key and "unlock it and get on" or "get on") end},
 {id="Help",bit=7,rank=1,when=function(s) return s.goal=="Help up" and s.dist<60 end,
  text=function(kind) return kind=="touch" and "Hold the prompt beside them for 2 seconds" or hold(kind).." beside them for 2 seconds to help them up" end},
 {id="Castle",bit=10,rank=2,when=function(s) return s.goal=="Castle gate" or s.goal=="Bus key" end,
  text=function(_,s) return "Taking the bus key starts a "..s.race.."-second race" end},
 {id="Relay",bit=9,rank=2,when=function(s) return s.relay end,
  text=function(kind) return hold(kind).." for 3 seconds at the relay. It's loud" end},
 -- Before Repair: the first box stands right beside the spawn.
 {id="Light",bit=1,rank=2,rest=14,when=function(s) return s.charge>0 and not s.climax end,
  text=function(kind) return (kind=="touch" and "Tap Light" or kind=="pad" and "Press Y" or "Press F").." to switch your flashlight on or off" end},
 {id="Repair",bit=3,rank=2,when=function(s) return s.goal=="Fuse box" and s.dist<=16 end,
  text=function(kind) return kind=="touch" and "Hold the prompt, then win the repair game" or hold(kind).." at the amber box, then win the repair game" end},
 {id="Search",bit=4,rank=2,rest=12,when=function(s) return s.container end,
  text=function(kind) return hold(kind).." to search drawers, fridges and cabinets" end},
 {id="Follow",bit=2,rank=3,rest=30,when=function(s) return s.goal=="Fuse box" and s.dist>16 end,
  text=function() return "Follow the gold marker to the fuse box" end},
 {id="Battery",bit=15,rank=3,rest=12,when=function(s) return s.charge<.3 end,
  text=function() return "Your light is fading. Look for batteries indoors" end},
 {id="Sprint",bit=5,rank=3,rest=14,when=function(s) return s.dist>60 and s.stamina>=50 end,
  text=function(kind) return (kind=="touch" and "Tap Run" or kind=="pad" and "Click the left stick" or "Hold Left Shift").." to sprint. It's loud and drains stamina" end},
 {id="Bottle",bit=12,rank=3,seen=8,when=tool("Bottle"),text=toolText("Bottle","Bottle","to throw a bottle. He goes to the noise","for a bottle. Throw it and he goes to the noise")},
 {id="Camera",bit=13,rank=3,seen=8,when=tool("Camera"),text=toolText("Camera","Flash","for the camera flash. It dazes him up close","for the camera. Its flash dazes him up close")},
 {id="Trap",bit=14,rank=3,seen=8,when=tool("Trap"),text=toolText("Trap","Tripwire","to set a tripwire. It warns you if he trips it","for the tripwire. It warns you if he trips it")},
}
Tour.ById={}
Tour.All=0
for _,b in Tour.List do
 b.mask=bit32.lshift(1,b.bit-1)
 Tour.ById[b.id]=b
 Tour.All=bit32.bor(Tour.All,b.mask)
end
Tour.RestFor=45 -- seconds a rested prompt stays away
-- Doing a later step proves the earlier one.
local implies={Bus="Castle"}
function Tour.has(mask,id) return bit32.band(mask,Tour.ById[id].mask)~=0 end
function Tour.add(mask,id)
 mask=bit32.bor(mask,Tour.ById[id].mask)
 return implies[id] and Tour.add(mask,implies[id]) or mask
end
-- The guide runs until the first completed night, until it is skipped, or for as long as a replay has beats left.
function Tour.on(mode,nights,mask)
 if type(nights)~="number" or mode==Tour.Skipped or bit32.band(mask,Tour.All)==Tour.All then return false end
 return mode==Tour.Replay or nights==0
end
-- The beat to show now, or nil. resting: id -> time it may come back. current keeps its place among equals.
function Tour.pick(s,mask,resting,t,current)
 s.did={Repair=Tour.has(mask,"Repair")}
 local best
 for _,b in Tour.List do
  if Tour.has(mask,b.id) or (s.danger and not b.danger) or (s.climax and b.rank==3) or (resting[b.id] or 0)>t or not b.when(s) then continue end
  if not best or b.rank<best.rank or (b.rank==best.rank and b.id==current) then best=b end
 end
 return best
end
return Tour
