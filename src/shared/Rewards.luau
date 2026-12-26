-- Tickets, survivor levels, daily challenges, achievements, titles and gear: the catalogue and the rules.
-- No engine calls, so the server, the client and the offline test all run the same code. Saved ids (gear, titles,
-- achievements, challenges) must stay stable. A saved "Rewards" record r is made by Rewards.normal; every other
-- function that takes r changes it in place, and the server decides when.
local R={}

-- Gear -------------------------------------------------------------------------------------------------------
R.Slots={
 {Id="Torch",Name="Flashlight",Base="Standard light"},
 {Id="Pack",Name="Backpack",Base="No pack"},
 {Id="Coat",Name="Outfit",Base="Your own clothes"},
}
R.Sets={
 {Name="Fieldwork",Hex="53604c",Trim="d4c7a2"},
 {Name="Rescue",Hex="c85522",Trim="ffe39b"},
 {Name="Night Line",Hex="252931",Trim="ddb369"},
 {Name="Signal",Hex="153d48",Trim="75e4d2"},
}
R.Items={}
R.ItemById={}
-- Style is the number in the PolishArt model name and in the player attributes TorchStyle / PackStyle / CoatStyle.
local function item(slot,style,name,cost,level,blurb)
 local o={Id=slot..style,Slot=slot,Style=style,Name=name,Cost=cost,Level=level,Blurb=blurb}
 table.insert(R.Items,o)
 R.ItemById[o.Id]=o
end
item("Torch",1,"Ranger Torch",90,1,"Canvas green, with a lens guard.")
item("Torch",2,"Rescue Beacon",240,4,"Bright orange, easy to find.")
item("Torch",3,"Conductor's Lamp",520,8,"Black enamel and brass fins.")
item("Pack",1,"Canvas Rucksack",140,1,"Bedroll, canteen, room for more.")
item("Pack",2,"Rescue Pack",320,4,"First aid on your back.")
item("Pack",3,"Conductor's Satchel",680,8,"Black leather, brass studs.")
item("Coat",1,"Field Jacket",180,1,"Waxed canvas for wet nights.")
item("Coat",2,"Rescue Jacket",400,4,"Reflective stripes, deep pockets.")
item("Coat",3,"Night Line Coat",850,8,"What the last crew of Route 07 wore.")
item("Torch",4,"Signal Torch",0,1,"Earned on a weekly run.")
item("Pack",4,"Signal Pack",0,1,"Earned on a weekly run.")
item("Coat",4,"Signal Coat",0,1,"Earned on a weekly run.")
for _,id in {"Torch4","Pack4","Coat4"} do R.ItemById[id].Weekly=true end

-- Captions are kept here so the server can validate tape IDs without loading the journal UI.
R.Tapes={
 {"Hospital","The empty cot","02:11  The driver wakes up asking for his passengers.","We tell him everyone got off. He counts the beds twice.","At dawn, his cot is empty. The call light stays on."},
 {"Sewers","Under the road","We found the bus radio under six feet of water.","I pulled the cells. Dispatch kept calling.","A man answered from inside the drain. He knew my stop."},
 {"Police","Missing persons","Six people vanished after the crash. Six voices on the line.","The driver keeps asking us to switch off the transmitter.","Someone cut the last ten seconds off every call."},
 {"School","The roll call","When the siren test starts, the children say their names.","One more voice answers after the last child.","The teacher asks who it is. Every light goes out."},
 {"Bunker","Maintenance log","The black box plays the missing seconds in reverse.","The driver says he is keeping something down here.","The seal is wired backwards. The release button says REPAIR."},
 {"Cemetery","Seventh name","Six graves. Seven shadows in the camera light.","The driver stands between us and the extra shadow.","He mouths two words. Leave. Now."},
}
R.Notes={
 {"Stare","The warning","His head turns before a strike. Break sight around a corner and save a sprint for the lunge."},
 {"Flinch","The power grid","Restoring power makes him shield his eyes. Time a relay switch to give a teammate room."},
 {"Flash","Light shock","A nearby flashbang blinds him if he can see the burst. Throw it into the open."},
 {"Peek","Around the corner","He watches from cover. Look back before you cross a long street."},
 {"Beam","The beam","A steady beam attracts his attention. Turn the light off when he faces you."},
 {"Pattern","A familiar hiding place","He remembers where people hide. Change cover before he checks again."},
 {"Ceiling","Above the door","He can cling overhead. Check the ceiling before walking under him."},
 {"Sprawl","Low to the ground","He can lie still. Give a motionless figure room to move."},
 {"Doorway","Threshold","He waits in doorways. Plan a second route through a broken window."},
}
R.Endings={
 {"Escape","The last bus","The doors close. In the window, the last light in town blinks out."},
 {"Truth","The truth","The missing seconds play. The driver was guarding the valley. The voice on the line belongs to what he trapped."},
 {"Release","One extra rider","You repaired the wrong circuit. Something followed you out, and it knows every stop."},
}
R.Discoveries={}
for i in R.Tapes do R.Discoveries["Tape"..i]=true end
for _,note in R.Notes do R.Discoveries[note[1]]=true end
function R.tapes(archive)
 local count=0
 for i in R.Tapes do if archive["Tape"..i] then count+=1 end end
 return count
end

-- Monday 00:00 UTC. A contract belongs to the week when the player set out.
function R.week(day) return (day+3)//7+1 end
local contracts={
 {Name="Quiet feet",Text="Escape without pressing sprint.",Item="Torch4",test=function(n) return not n.sprinted end},
 {Name="No second chances",Text="Escape without being caught.",Item="Pack4",test=function(n) return n.caught==0 end},
 {Name="Eight minutes",Text="Escape within eight minutes.",Item="Coat4",test=function(n) return n.survived>0 and n.survived<=480 end},
}
function R.contract(week) return contracts[week%#contracts+1] end

-- Levels -----------------------------------------------------------------------------------------------------
R.MaxLevel=50
R.LevelTickets=25
-- Level, experience into it, experience it needs (0 at the top).
function R.level(xp)
 local level,left=1,xp
 while level<R.MaxLevel do
  local need=100+40*(level-1)
  if left<need then return level,left,need end
  left-=need
  level+=1
 end
 return level,0,0
end

-- Achievements: hard escapes only. n = the night (see R.night), s = lifetime stats including tonight.
R.AchievementTickets=75
R.AchievementXP=150
R.Achievements={
 {Id="Untouched",Name="Untouchable",Text="Escape a Nightmare night without being caught.",
  test=function(n) return n.nightmare and n.caught==0 end},
 {Id="Solo",Name="Nobody Else Coming",Text="Escape a Nightmare night on your own.",
  test=function(n) return n.nightmare and n.roster==1 end},
 {Id="LastSeat",Name="The Last Seat",Text="Be the only one to escape from a group of four or more.",
  test=function(n) return n.roster>=4 and n.escaped==1 end},
 {Id="LastSecond",Name="Doors Closing",Text="Board with 10 seconds or less before the bus leaves.",
  test=function(n) return n.left~=nil and n.left<=10 end},
 {Id="Express",Name="Express Service",Text="Escape within 7 minutes.",
  test=function(n) return n.survived<=420 end},
 {Id="Hunted",Name="Not Tonight",Text="Escape Hunter mode uncaught in a group of four or more.",
  test=function(n) return n.hunter and n.roster>=4 and n.caught==0 end},
 {Id="Everyone",Name="Nobody Left Behind",Text="Escape Nightmare with your whole group of three or more.",
  test=function(n) return n.nightmare and not n.hunter and n.roster>=3 and n.escaped>=n.roster end},
 {Id="Fumes",Name="Running on Fumes",Text="Escape a Nightmare night with dead batteries.",
  test=function(n) return n.nightmare and n.modifier=="DeadBatteries" end},
 {Id="Medic",Name="Field Medic",Text="Help teammates up three times in one night, then escape.",
  test=function(n) return n.rescues>=3 end},
 {Id="Streak",Name="Route Regular",Text="Escape five nights in a row.",
  test=function(_,s) return s.Streak>=5 end},
}
R.AchievementById={}
for _,a in R.Achievements do R.AchievementById[a.Id]=a end

-- Titles: worn under your name in the depot. Unlocked by level or by an achievement.
R.Titles={
 {Id="Arrival",Name="New Arrival",Level=1},
 {Id="Walker",Name="Night Walker",Level=3},
 {Id="Runner",Name="Fuse Runner",Level=6},
 {Id="Fogproof",Name="Fogproof",Level=10},
 {Id="Lamplighter",Name="Lamplighter",Level=15},
 {Id="Local",Name="Briar Glen Local",Level=22},
 {Id="Crew",Name="Route 07 Crew",Level=30},
 {Id="Legend",Name="The One Who Waited",Level=50},
 {Id="Dispatcher",Name="Last Dispatcher",Prestige=1,Hint="Prestige once"},
 {Id="Guardian",Name="Keeper of the Seal",Prestige=3,Hint="Prestige three times"},
 {Id="Witness",Name="Witness",Ending="Truth",Hint="Discover the truth"},
}
for _,a in R.Achievements do table.insert(R.Titles,{Id=a.Id,Name=a.Name,Achievement=a.Id}) end
R.TitleById={}
for _,t in R.Titles do R.TitleById[t.Id]=t end

-- Daily challenges: one from each row a day, the same three for everyone, new at 00:00 UTC. All can be done alone.
-- Unit: how many of the stat make one on screen.
R.DailyXP=60
local pools={
 {
  {Id="Boxes4",Text="Repair 4 fuse boxes",Stat="Boxes",Goal=4,Tickets=25},
  {Id="Relays2",Text="Switch on 2 relays",Stat="Relays",Goal=2,Tickets=25},
  {Id="Keys2",Text="Find 2 keys",Stat="Keys",Goal=2,Tickets=25},
  {Id="Boxes6",Text="Repair 6 fuse boxes",Stat="Boxes",Goal=6,Tickets=35},
 },
 {
  {Id="Nights2",Text="Play 2 nights to the end",Stat="Nights",Goal=2,Tickets=25},
  {Id="Minutes15",Text="Stay out there for 15 minutes",Stat="Seconds",Goal=900,Unit=60,Tickets=30},
  {Id="Nights3",Text="Play 3 nights to the end",Stat="Nights",Goal=3,Tickets=35},
 },
 {
  {Id="Escape1",Text="Escape on the last bus",Stat="Escapes",Goal=1,Tickets=45},
  {Id="Clean1",Text="Escape without being caught",Stat="Clean",Goal=1,Tickets=55},
  {Id="Nightmare1",Text="Play a Nightmare night to the end",Stat="Nightmare",Goal=1,Tickets=45},
  {Id="Escape2",Text="Escape twice",Stat="Escapes",Goal=2,Tickets=70},
  {Id="Relay3",Text="Switch on 3 relays",Stat="Relays",Goal=3,Tickets=45},
 },
}
function R.day(time) return time//86400 end
function R.challenges(day)
 local list={}
 for i,pool in pools do list[i]=pool[day%#pool+1] end
 return list
end

-- Records ----------------------------------------------------------------------------------------------------
R.Stats={"Nights","Escapes","Clean","Nightmare","Streak","BestStreak","Boxes","Relays","Keys","Rescues","Caught","Takes","Seconds","Field","Best"}
local function num(v,most)
 if type(v)~="number" or v~=v then return 0 end
 return math.clamp(math.floor(v),0,most or 1e12) -- room for a Unix time
end
local function tab(v) return type(v)=="table" and v or {} end
local function flags(v,value)
 local out={}
 for k,x in tab(v) do if type(k)=="string" and x then out[k]=if value=="number" then num(x) else true end end
 return out
end
-- A clean copy of a saved record. Without one (a player from before tickets existed) their escapes and rescues count
-- towards a starting level.
function R.normal(saved,escapes,rescues)
 local old=type(saved)=="table"
 local s=tab(saved)
 local equip,daily,stats,last=tab(s.Equip),tab(s.Daily),tab(s.Stats),tab(s.Last)
 local r={
  Tickets=num(s.Tickets),Earned=num(s.Earned),
  XP=if old then num(s.XP) else math.min(5000,num(escapes)*120+num(rescues)*40),
  Owned=flags(s.Owned),Ach=flags(s.Ach,"number"),
  Archive=flags(s.Archive),Prestige=num(s.Prestige),Weekly=num(s.Weekly),Completed=num(s.Completed),
  Equip={},Stats={},
  Daily={Day=num(daily.Day),Have=flags(daily.Have,"number"),Done=flags(daily.Done)},
 }
 for _,k in {"Torch","Pack","Coat","Title"} do r.Equip[k]=type(equip[k])=="string" and equip[k] or "" end
 for _,k in R.Stats do r.Stats[k]=num(stats[k]) end
 if type(last.Lines)=="table" then
  r.Last={Time=num(last.Time),Total=num(last.Total),XP=num(last.XP),Outcome=tostring(last.Outcome or ""),Lines={}}
  for i,line in last.Lines do
   if type(i)=="number" and i<=16 and type(line)=="table" then table.insert(r.Last.Lines,{Name=tostring(line.Name or ""),Value=num(line.Value)}) end
  end
 end
 return r
end

-- What you wear: 0 = the default. An id that isn't owned (or isn't known to this version) counts as the default.
function R.style(r,slot)
 local id=r.Equip[slot]
 local o=R.ItemById[id]
 return o and o.Slot==slot and r.Owned[id] and o.Style or 0
end
function R.titleOpen(r,id)
 local t=R.TitleById[id]
 if not t then return false end
 if t.Achievement then return r.Ach[t.Achievement]~=nil end
 if t.Prestige then return (r.Prestige or 0)>=t.Prestige end
 if t.Ending then return (r.Archive or {})[t.Ending]==true end
 return (r.Prestige or 0)>0 or R.level(r.XP)>=t.Level
end
function R.title(r)
 local id=r.Equip.Title
 return R.titleOpen(r,id) and R.TitleById[id].Name or ""
end

function R.canBuy(r,id)
 local o=type(id)=="string" and R.ItemById[id]
 if not o then return false,"That isn't for sale." end
 if r.Owned[id] then return false,"You already own the "..o.Name.."." end
 if o.Weekly then return false,"Earn this on its weekly run in Challenges." end
 if R.level(r.XP)<o.Level then return false,"Reach level "..o.Level.." first." end
 if r.Tickets<o.Cost then return false,"You need "..(o.Cost-r.Tickets).." more tickets." end
 return true,o.Name.." is yours."
end
function R.prestige(r,expected)
 if expected~=r.Prestige or R.level(r.XP)<R.MaxLevel then return false,"Reach level 50 first." end
 r.XP=0
 r.Prestige+=1
 return true,"Prestige "..r.Prestige.." earned. Your titles and gear are safe."
end
function R.emote(r,id)
 return id=="Shiver" and R.tapes(r.Archive)>0 or id=="Salute" and r.Prestige>0
end
-- Buying puts it on.
function R.buy(r,id)
 local ok,message=R.canBuy(r,id)
 if ok then
  local o=R.ItemById[id]
  r.Tickets-=o.Cost
  r.Owned[id]=true
  r.Equip[o.Slot]=id
 end
 return ok,message
end
-- slot: Torch, Pack, Coat or Title. id "" = the default.
function R.equip(r,slot,id)
 if type(slot)~="string" or type(id)~="string" or r.Equip[slot]==nil then return false,"That can't be worn." end
 if id~="" then
  if slot=="Title" then
   if not R.titleOpen(r,id) then return false,"You haven't earned that title yet." end
  else
   local o=R.ItemById[id]
   if not o or o.Slot~=slot or not r.Owned[id] then return false,"You don't own that yet." end
  end
 end
 r.Equip[slot]=id
 return true,""
end

-- Today's three challenges with progress.
function R.today(r,day)
 local same=r.Daily.Day==day
 local list={}
 for i,c in R.challenges(day) do
  list[i]={Id=c.Id,Have=same and math.min(c.Goal,r.Daily.Have[c.Id] or 0) or 0,Done=same and r.Daily.Done[c.Id]==true}
 end
 return list
end

-- What a night pays, before challenges, achievements and levels. Showing up pays a little, helping pays more.
R.Pay={
 Show={"You showed up",8},Escaped={"Caught the last bus",35},Clean={"Never caught",10},
 Boxes={"Fuse boxes",6,5},Relays={"Relays",10,3},Rescues={"Teammates helped up",12,4},Keys={"Keys found",5,4},
 Takes={"Survivors taken",8,12},Nobody={"Nobody got away",25},Minutes={"Minutes out there",1,12},Field={"Exploration",1,40},
}
R.Pay.Least=60 -- seconds out there before standing around pays anything
function R.pay(n)
 local lines,total={},0
 local function add(entry,count)
  local each,cap=entry[2],entry[3]
  local k=math.min(count or 1,cap or 1)
  if k<=0 then return end
  local value=k*each
  total+=value
  table.insert(lines,{Name=entry[1]..(cap and each>1 and count>1 and "  ×"..count or ""),Value=value})
 end
 local P=R.Pay
 local helped=n.boxes+n.relays+n.rescues+n.keys+n.takes+n.field>0 or n.outcome=="Escaped"
 if not helped and n.survived<P.Least then return lines,0 end
 add(P.Show)
 if n.keeper then
  add(P.Takes,n.takes)
  if n.takes>0 and n.escaped==0 then add(P.Nobody) end
 else
  if n.outcome=="Escaped" then
   add(P.Escaped)
   if n.caught==0 then add(P.Clean) end
  end
  add(P.Boxes,n.boxes)
  add(P.Relays,n.relays)
  add(P.Rescues,n.rescues)
  add(P.Keys,n.keys)
  add(P.Field,n.field)
 end
 add(P.Minutes,n.survived//60)
 if n.nightmare then
  local extra=total//2
  total+=extra
  table.insert(lines,{Name="Nightmare  +50%",Value=extra})
 end
 return lines,total
end

-- A tidy night from the raw summary (Rounds' NightSummary) and what the server knew about the round. Bad or missing
-- numbers become 0. c: day, time, mode, difficulty, modifier, roster, escaped, field, left (seconds before the bus left).
function R.describe(summary,c)
 local s,o=tab(summary),tab(c)
 local n={day=num(o.day),time=num(o.time),field=num(o.field,R.Pay.Field[3]),roster=math.max(1,num(o.roster,100)),escaped=num(o.escaped,100),
  nightmare=o.difficulty=="Nightmare",hunter=o.mode=="Hunter",modifier=tostring(o.modifier or ""),
  left=type(o.left)=="number" and o.left==o.left and math.max(0,o.left) or nil,
  keeper=s.role=="Keeper",outcome=(s.outcome=="Escaped" or s.outcome=="Taken") and s.outcome or "Missed"}
 for _,k in {"boxes","relays","rescues","keys","caught","takes"} do n[k]=num(s[k],100) end
 n.survived=num(s.survived,7200)
 n.ending=o.ending=="Truth" and "Truth" or o.ending=="Release" and "Release" or "Escape"
 n.week=num(o.week)
 n.sprinted=o.sprinted==true
 return n
end

-- Pay a night into r. Returns a report for the results screen, or nil when there was nothing to pay (the night then
-- counts for nothing: no stats, no challenge progress).
function R.night(r,n)
 local lines,total=R.pay(n)
 if total<=0 then return nil end
 local s=r.Stats
 local escaped=n.outcome=="Escaped" and not n.keeper
 local clean=escaped and n.caught==0
 local gains={Nights=1,Escapes=escaped and 1 or 0,Clean=clean and 1 or 0,Nightmare=n.nightmare and 1 or 0,Boxes=n.boxes,Relays=n.relays,
  Keys=n.keys,Rescues=n.rescues,Caught=n.caught,Takes=n.takes,Seconds=n.survived,Field=n.field}
 for k,v in gains do s[k]+=v end
 -- A night as the Night Caller neither breaks nor extends a streak.
 if not n.keeper then
  s.Streak=escaped and s.Streak+1 or 0
  s.BestStreak=math.max(s.BestStreak,s.Streak)
 end
 local xp=total*2
 local report={lines=lines,daily={},ach={},from=(R.level(r.XP)),before=r.XP}
 -- Challenges. A night that ended before the saved day (another server was ahead) changes nothing.
 local D=r.Daily
 if n.day>D.Day then D.Day=n.day D.Have={} D.Done={} end
 if n.day==D.Day then
  for _,c in R.challenges(n.day) do
   if D.Done[c.Id] then continue end
   D.Have[c.Id]=(D.Have[c.Id] or 0)+(gains[c.Stat] or 0)
   if D.Have[c.Id]>=c.Goal then
    D.Done[c.Id]=true
    total+=c.Tickets
    xp+=R.DailyXP
    table.insert(lines,{Name="Challenge: "..c.Text,Value=c.Tickets})
    table.insert(report.daily,c.Id)
   end
  end
 end
 if escaped then
  r.Archive[n.ending or "Escape"]=true
  if n.week and n.week>r.Completed and r.Weekly==n.week then
   local rule=R.contract(n.week)
   if rule.test(n) then
    r.Completed=n.week
    report.weekly=R.ItemById[rule.Item].Name
    r.Owned[rule.Item]=true
    total+=100
    xp+=200
    table.insert(lines,{Name="Weekly • "..report.weekly,Value=100})
   end
  end
  for _,a in R.Achievements do
   if not r.Ach[a.Id] and a.test(n,s) then
    r.Ach[a.Id]=math.max(1,n.time)
    total+=R.AchievementTickets
    xp+=R.AchievementXP
    table.insert(lines,{Name="Achievement: "..a.Name,Value=R.AchievementTickets})
    table.insert(report.ach,a.Id)
   end
  end
 end
 r.XP+=xp
 report.to=(R.level(r.XP))
 if report.to>report.from then
  local bonus=(report.to-report.from)*R.LevelTickets
  total+=bonus
  table.insert(lines,{Name="Level "..report.to,Value=bonus})
 end
 r.Tickets+=total
 r.Earned+=total
 s.Best=math.max(s.Best,total)
 report.total,report.xp,report.after,report.balance=total,xp,r.XP,r.Tickets
 r.Last={Time=n.time,Total=total,XP=xp,Outcome=n.keeper and "Night Caller" or n.outcome,Lines=lines}
 return report
end
return R
