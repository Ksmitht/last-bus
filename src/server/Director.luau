-- Paces the optional scares of a Classic night: who gets one, which one, and when. No Instances or clock in here, so
-- tests/x_director.luau can play thousands of nights in Lune. Director.server feeds it once a second and
-- Events.server asks it what to stage (Director.live; nil = the plain timers run, exactly as without a director).
--
-- It never adds scares and never changes how often the Night Caller is drawn to one:
--   * The plain timers keep running here. Every time one is due it leaves a ticket, and only a ticket can be spent.
--   * The kinds come off the plain rotation too. The director holds the next few and only chooses their order.
--   * A ticket remembers whether he was free to hear a lure when it was due (HEAR s, as Keeper:lure). If so it is spent
--     while he is free again; if he was busy then, it makes its sound without drawing him.
--   * Knocking on a door (the one encounter that is a lure) keeps its place in the order the plain picker rolled.
local Director={}
Director.__index=Director
Director.live=nil -- tonight's director, set by Director.server

local HEAR=8 -- a lure is good for this long
local ROOM=12 -- between any two optional scares (Night.ScareAt)
local SPACE=24 -- between two of the same sort, when catching up
local HAND=3
local STALE=150 -- stop waiting for him to be free after this long (at once in the castle: he hears no lures there)
-- How frightening each one is, 0-1.
local EVENTS={Crows=.15,Dog=.3,Alarm=.4,Phone=.55,Howl=.6,Lamp=.7,Mimic=.95}
local SIGHTS={Static=.15,Footsteps=.4,Surge=.55,Waiting=.7,Stranger=.8,Runner=.95}
Director.Lures={Phone=true,Alarm=true,Dog=true,Lamp=true,Howl=true,Mimic=true}

function Director.new(rng,t,options)
 options=options or {}
 local d=setmetatable({rng=rng,start=t,last=t,
  lead=options.Lead or 26,aloneFor=options.Alone or 25,silence=options.Silence or .3,relief=options.Relief or 20,
  people={},active=0,wave="Build",waveAt=t,ease=0,struggle=0,tension=0,quiet=0,scareAt=-math.huge,
  events={},sights={},hand={},lastDue=-math.huge,lastEvent=-math.huge,lastSight=-math.huge,
  hushUntil=0,nextHush=t+70,doubles=0,nextDouble=t+150,
  count={events=0,sights=0,heard=0,deaf=0,hushes=0,empty=0}},Director)
 return d
end

-- What the server saw since the last call. snap: listening (he would follow a lure now), hunting, staring, castle (he
-- patrols it), shown (he is anywhere in the open), region (event name), climax, progress and elapsed (0-1 of the night),
-- scareAt (other features), people {[id]={near=studs to the closest teammate or nil, noise, x, z}}: everyone standing.
function Director:observe(t,snap)
 local dt=math.clamp(t-self.last,0,3)
 self.last=t
 self.snap=snap
 self.scareAt=math.max(self.scareAt,snap.scareAt or -math.huge)
 local n,cx,cz=0,0,0
 for id,s in snap.people do
  local p=self.people[id]
  if not p then p={tension=0,alone=0} self.people[id]=p end
  p.x,p.z,p.here=s.x,s.z,true
  n+=1 cx+=s.x cz+=s.z
  p.alone=if s.near and s.near>45 then p.alone+dt else math.max(0,p.alone-dt*3)
  p.tension=math.clamp(p.tension*.5^(dt/40)+dt*(.006*(s.noise or 0)+(p.alone>self.aloneFor and .004 or 0)
   +(snap.hunting and .03 or 0)),0,1)
 end
 for id,p in self.people do
  if not snap.people[id] then p.here=false p.alone=0 p.tension*=.5^(dt/40) end
 end
 self.active=n
 self.cx,self.cz=n>0 and cx/n or 0,n>0 and cz/n or 0
 local top,sum,reach=0,0,0
 for _,p in self.people do
  if p.here then
   top=math.max(top,p.tension) sum+=p.tension
   reach=math.max(reach,math.sqrt((p.x-self.cx)^2+(p.z-self.cz)^2))
  end
 end
 self.bunched=n>=2 and reach<26
 self.tension=n>0 and top*.5+sum/n*.5 or 0
 self.struggle*=.5^(dt/110)
 self.ease=math.clamp((snap.progress-snap.elapsed*1.1)*1.8+.1-self.struggle,-1,1)
 -- Build, peak, relief.
 if snap.climax then
  self.quiet,self.hushUntil=0,0
  self:enter(t,"Peak")
 elseif snap.hunting then
  self:enter(t,"Peak")
  self:calm(t)
 elseif self.wave=="Peak" then
  if self.quiet>t then self:enter(t,"Relief")
  elseif t-self.waveAt>25 then self:calm(t) self:enter(t,"Relief") end
 elseif self.wave=="Relief" then
  if t>=self.quiet then self:enter(t,"Build") end
 elseif self.tension>=.6 then self:enter(t,"Peak") end
 if self.hushUntil>t and self:loud() then self.hushUntil=0 end
end
function Director:enter(t,wave)
 if self.wave~=wave then self.wave,self.waveAt=wave,t end
end
-- Hold every optional scare for a while (Night.Quiet). Longer when the night is going badly, but shorter when one chase
-- after another has left several waiting.
function Director:calm(t,extra)
 local waiting=math.max(1,#self.events+#self.sights-1)
 self.quiet=math.max(self.quiet,t+(self.relief*(1-.25*self.ease)+(extra or 0))/waiting^1.5)
end
-- He, or the region, is making the sound just now: no silence of ours on top of it.
function Director:loud()
 local s=self.snap
 return not s or s.hunting or s.staring or s.shown or s.climax or (s.region or "")~=""
end
-- "Stare", "Chase", "Catch" (id = whom), "Scare" (an optional one; id may be nil), "Relay".
local BUMP={Stare={.3,.08},Chase={.55,.2},Catch={.85,.35},Scare={.16,.05},Relay={.1,.1}}
function Director:note(t,kind,id)
 local b=BUMP[kind]
 for who,p in self.people do
  if p.here or who==id then p.tension=math.min(1,p.tension+(who==id and b[1] or b[2])) end
 end
 if kind=="Catch" then
  self.struggle=math.min(1.2,self.struggle+.55)
  if not (self.snap and self.snap.climax) then self:calm(t,6) end
 elseif kind=="Scare" then self.scareAt=math.max(self.scareAt,t) end
end
-- How strong the next one should be, 0-1: grows along the wave, more if the group is cruising.
function Director:want(t)
 local ramp=self.wave=="Build" and math.clamp((t-self.waveAt)/80,0,1) or .4
 return math.clamp(.3+.4*ramp+.35*self.ease,0,1)
end
-- How long a ticket is kept back: a few seconds when it is going easily, much longer when it isn't.
function Director:hold()
 return HEAR+(self.ease>0 and 5*(1-self.ease) or 5-13*self.ease)
end
local function nearest(list,scores,want,rng)
 local best,score
 for i,k in list do
  local s=math.abs((scores[k] or .5)-want)+rng:NextNumber()*.25
  if not best or s<score then best,score=i,s end
 end
 return best
end
-- The next kind of town event, out of a small hand dealt from the plain rotation. Nothing is held back for long.
function Director:card(t,pool)
 while #self.hand<HAND do table.insert(self.hand,{kind=pool[self.rng:NextInteger(1,#pool)],turns=0}) end
 local pick
 for i,c in self.hand do
  c.turns+=1
  if not pick and c.turns>=HAND then pick=i end
 end
 if not pick then
  local kinds={}
  for i,c in self.hand do kinds[i]=c.kind end
  pick=nearest(kinds,EVENTS,self:want(t),self.rng)
 end
 return table.remove(self.hand,pick).kind
end
-- Someone who has been on their own too long (only means something in a group).
function Director:lonely()
 if self.active<2 then return nil end
 local best,longest
 for id,p in self.people do
  if p.here and p.alone>=self.aloneFor and (not longest or p.alone>longest) then best,longest=id,p.alone end
 end
 return best
end
-- Away from where the last one came from, while everyone stands together.
function Director:turned()
 return self.bunched and self.lastWay or nil
end
function Director:happened(t,id,x,z)
 self:note(t,"Scare",id)
 if x and self.active>0 then
  local dx,dz=x-self.cx,z-self.cz
  local m=math.sqrt(dx*dx+dz*dz)
  if m>1 then self.lastWay={x=dx/m,z=dz/m} end
 end
 -- They start waiting again, so it goes round when several are on their own.
 if self.people[id] then self.people[id].alone=0 end
end

-- What Events passes along for one encounter. people() orders whom to try, kinds() orders what to try on them.
function Director:sightAsk(t,ticket)
 local ask={quiet=not ticket.heard}
 local lonely=self:lonely()
 local want=self:want(t)
 local kept
 -- Reorder, but never move anything past the lure: the chance that it is the first that fits stays what it was.
 local function order(list)
  local at=table.find(list,"Door") or #list+1
  local out={}
  for _,range in {{1,at-1},{at+1,#list}} do
   local part=table.move(list,range[1],range[2],1,{})
   -- The plain picker put the last three kinds at the back; keep that.
   while #part>0 do
    local fresh={}
    for _,k in part do if not (ask.recent and table.find(ask.recent,k)) then table.insert(fresh,k) end end
    local from=#fresh>0 and fresh or part
    local k=from[nearest(from,SIGHTS,want,self.rng)]
    table.remove(part,table.find(part,k))
    table.insert(out,k)
   end
   if range[1]==1 and at<=#list then table.insert(out,"Door") end
  end
  return out
 end
 function ask.people(all)
  local way=self:turned()
  local list=table.clone(all)
  if way and #list>1 then
   -- Whoever is looking the other way sees this one (but not the same person twice running).
   local again=self.lastWho
   local function score(s) return (s.look and s.look.X*way.x+s.look.Z*way.z or 0)+(s.p.UserId==again and 9 or 0) end
   table.sort(list,function(a,b) return score(a)<score(b) end)
  end
  if lonely then
   for _,s in all do if s.p.UserId==lonely then table.insert(list,1,s) ask.eerie=true break end end
  end
  return list
 end
 -- Someone alone only gets the harmless ones. If the lure was to come first, or none of the others fit, it goes to
 -- whoever would have had it.
 function ask.kinds(list,i)
  if ask.eerie and i==1 then
   local all=order(list)
   local at=table.find(all,"Door") or #all+1
   kept=table.move(all,at,#all,1,{})
   return table.move(all,1,at-1,1,{})
  elseif ask.eerie and i==2 and #kept>0 then return kept end
  return order(list)
 end
 return ask
end

-- Once a second from Events. api: pool() plain rotation, gap() and sightGap() plain pauses, hunted(), first and
-- firstSight (when the plain timers first fire), event(kind,ask) and sight(ask) -> kind,id,x,z or nil.
function Director:tick(t,api)
 local snap=self.snap
 if not snap then return end
 self.eventAt=self.eventAt or api.first
 self.sightAt=self.sightAt or api.firstSight
 if t>=self.eventAt then
  table.insert(self.events,{at=t})
  self.eventAt=t+api.gap()-(self.led and 0 or self.lead) -- room to be early as well as late
  self.led=true
  self.lastDue=t
 end
 if t>=self.sightAt then
  if snap.climax or api.hunted() or t-self.lastDue<6 then self.sightAt=t+7
  else
   table.insert(self.sights,{at=t})
   self.sightAt=t+api.sightGap()-(self.ledSight and 0 or self.lead)
   self.ledSight=true
  end
 end
 for _,list in {self.events,self.sights} do
  for _,c in list do if t-c.at<=HEAR and snap.listening then c.heard=true end end
 end
 if snap.climax then
  table.clear(self.sights)
  if #self.events>0 then self:event(t,api,table.remove(self.events,1),true) end
  return
 end
 if t<self.hushUntil then return end
 if self.after then
  local after=self.after
  self.after=nil
  -- Sometimes the silence was all there was.
  if after.empty then
   after.ticket.wait=t+self.rng:NextNumber(9,16)
   self.count.empty+=1
   return
  end
 end
 if t<self.quiet or t-self.scareAt<ROOM or snap.hunting then return end
 if snap.staring and #self.events+#self.sights<3 then return end
 -- The oldest one that suits this moment. One that should draw him waits until he is free; the others go ahead of it.
 local function ready(list,lastOne)
  if t-lastOne<(#list>2 and ROOM or SPACE) then return nil end
  local hold=#list>1 and HEAR+1 or self:hold()
  for i,c in list do
   if t-c.at>=hold and t>=(c.wait or 0) and (not c.heard or snap.listening or snap.castle or t-c.at>STALE) then return c,i end
  end
  return nil
 end
 local a,ai=ready(self.events,self.lastEvent)
 local b,bi=ready(self.sights,self.lastSight)
 local ticket=if a and b then (a.at<=b.at and a or b) else a or b
 if not ticket then return end
 -- A breath of real silence first, now and then.
 if not ticket.hushed and t>=self.nextHush and not self:loud() and #self.events+#self.sights<4 and self.rng:NextNumber()<self.silence then
  ticket.hushed=true
  self.hushUntil=t+self.rng:NextNumber(3,5)
  self.nextHush=t+self.rng:NextNumber(95,160)
  self.after={ticket=ticket,empty=self.rng:NextNumber()<.3}
  self.count.hushes+=1
  return
 end
 ticket.hushed=true
 if ticket==a then
  table.remove(self.events,ai)
  self:event(t,api,ticket)
 else
  local ask=self:sightAsk(t,ticket)
  local kind,id,x,z=api.sight(ask)
  if kind then
   table.remove(self.sights,bi)
   self.lastSight=t
   self.lastWho=id
   self.count.sights+=1
   if kind=="Door" then self:lured(ticket) end
   self:happened(t,id,x,z)
  else
   -- No room for any of them here: the plain timer would have waited too.
   ticket.wait=t+7
   self.sightAt+=7
  end
 end
end
function Director:lured(ticket)
 local key=ticket.heard and "heard" or "deaf"
 self.count[key]+=1
end
function Director:event(t,api,ticket,plain)
 local kind=self:card(t,api.pool())
 local ask={quiet=not plain and not ticket.heard,away=self:turned(),who=kind=="Crows" and self:lonely() or nil}
 local got,id,x,z=api.event(kind,ask)
 if not got then return end
 self.lastEvent=t
 self.count.events+=1
 if Director.Lures[got] then self:lured(ticket) end
 self:happened(t,id,x,z)
end

-- May ask the Double feature for one (player attribute DoubleWanted): someone on their own, in a night that is building.
function Director:double(t)
 local s=self.snap
 if not s or self.doubles>=2 or t<self.nextDouble or self.wave~="Build" or t-self.waveAt<25 or self.ease<-.2 then return nil end
 if t<self.quiet or t-self.scareAt<ROOM or t<self.hushUntil or self:loud() then return nil end
 local id=self:lonely()
 if not id then return nil end
 self.doubles+=1
 self.nextDouble=t+200
 return id
end
-- Haunts flips a coin between trying a doorway and a ceiling first. Two flips are kept, and only their order is chosen:
-- the doorway (he may stare if you walk up) while it goes well, the ceiling while it doesn't.
function Director:haunt(used)
 local c=self.coins
 if not c then c={self.rng:NextNumber()<.5,self.rng:NextNumber()<.5} self.coins=c self.coinKept=0 end
 if used and self.coin then
  local i=table.find(c,self.coin=="Doorway") or 1
  self.coinKept=i==1 and 0 or self.coinKept+1
  table.remove(c,i)
  table.insert(c,self.rng:NextNumber()<.5)
 end
 local i=self.coinKept>=2 and 1 or table.find(c,self.ease>=0) or 1
 self.coin=c[i] and "Doorway" or "Ceiling"
 return self.coin
end
return Director
