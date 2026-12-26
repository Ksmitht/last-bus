-- Rules and tuning for exploration (Field.server): the supply vans, the attic and cellar, the notes, the distress signal
-- and the three field items. No Roblox services in here, so it also runs under Lune.
--   Flash  flashbang, thrown: blinds the Night Caller for a moment (Rounds.FieldAction "Flash").
--   Pick   lockpick: opens an ordinary locked door without its key (Rounds.FieldAction "Pick").
--   Glow   glow stick, thrown: lies there and lights the place for GlowTime s.
local Book={}
Book.Kinds={"Flash","Pick","Glow"}
Book.Max={Flash=2,Pick=2,Glow=3} -- pocket size per kind
Book.Give={Flash=1,Pick=1,Glow=2} -- how many one find holds
Book.Loot={
 Van={Flash=24,Pick=30,Glow=46},
 Rare={Flash=50,Pick=38,Glow=12}, -- attic and cellar: two different items per person
}
-- Throwing: step length (s), pull (studs/s2), and per kind the speed and the longest flight (s).
Book.Dt=1/20
Book.Pull=62
Book.Speed={Flash=36,Glow=34}
Book.Flight={Flash=1.1,Glow=4}
Book.GlowTime=90
Book.GlowEach,Book.GlowAll=3,24 -- lit at once, per person and in the whole town
Book.PickTime=2.6
-- Attic and cellar: Stay s inside, then you're put out; Rest s before the next visit (either room), Visits per night.
-- Camped = he waits within that range of the way out: you get Hold s more, and are safe for a moment if he still does.
Book.Stay,Book.Rest,Book.Visits=40,45,4
Book.Warn={12,5}
Book.Chase,Book.Camped,Book.Hold=32,20,6
-- The distress signal: seconds of tuning with no notes, less per note the team has read, never under Least.
Book.Tune={Base=24,Note=3,Least=9,Reach=12}
Book.Tickets=25 -- FieldBonus for every survivor of the night
Book.Notes={
 {"Power went at dusk. The old radio still works. I left it under the roof, {attic}.","If we call for help on it, somebody will come.  Sam P."},
 {"Supply vans came when the lines died. Both drivers walked off after a voice.","The antenna coil is still in the van {van}."},
 {"I hid the spare crystal in the cellar, {cellar}. Take it to the radio.","Don't stay down there. He listens at the top of the steps.  Ida"},
 {"It called me in Evan's voice. Evan was standing right next to me.","He counts how long you hide. Then he comes to the hatch."},
 {"Coil, crystal, then turn the dial slowly. Route 07 still listens at night.","The more of these notes you read, the faster you find the channel."},
}
function Book.shuffle(list,rng)
 for i=#list,2,-1 do
  local j=rng:NextInteger(1,i)
  list[i],list[j]=list[j],list[i]
 end
 return list
end
-- The vans in town tonight: at least one, never all of them (if there are several), more for a bigger group.
function Book.vans(names,survivors,rng)
 local list=Book.shuffle(table.clone(names),rng)
 local most=math.max(1,#list-1)
 local keep=survivors>=4 and most or rng:NextInteger(1,most)
 local out={}
 for i=1,math.min(keep,#list) do out[i]=list[i] end
 return out
end
-- How many people a cache can serve. Everyone may take from each cache once a night.
function Book.stock(rare,survivors)
 if rare then return math.clamp(1+math.ceil(survivors/2),2,6) end
 return math.clamp(2+math.ceil(survivors/2),3,8)
end
-- Up to n different kinds that still fit in the pocket (kind -> count).
function Book.roll(odds,pocket,n,rng)
 local out={}
 for _=1,n do
  local total=0
  local function open(k) return (pocket[k] or 0)<Book.Max[k] and not table.find(out,k) end
  for _,k in Book.Kinds do if open(k) then total+=odds[k] end end
  if total<=0 then break end
  local roll,choice=rng:NextNumber(0,total),nil
  for _,k in Book.Kinds do
   if not open(k) then continue end
   choice=k
   roll-=odds[k]
   if roll<0 then break end
  end
  table.insert(out,choice)
 end
 return out
end
function Book.tuneTime(notes) return math.max(Book.Tune.Least,Book.Tune.Base-Book.Tune.Note*notes) end
-- A note's two pages, with the places filled in ({attic}, {cellar}, {van}).
function Book.note(i,places)
 local out={}
 for k,page in Book.Notes[i] or Book.Notes[1] do
  out[k]=page:gsub("{(%w+)}",function(name) return places[name] or "somewhere in town" end)
 end
 return out
end
-- The flight of a thrown thing: positions Dt s apart. cast(a,b) returns a hit (Position, Normal) or nil. It bounces
-- softly and stops when it lies still or the time is up. Returns the points and whether it came to rest.
function Book.trace(from,velocity,seconds,cast)
 local points={from}
 local pos,v=from,velocity
 for _=1,math.ceil(seconds/Book.Dt-1e-6) do
  v-=Vector3.new(0,Book.Pull*Book.Dt,0)
  local goal=pos+v*Book.Dt
  local hit=cast(pos,goal)
  if hit then
   local n=hit.Normal
   pos=hit.Position+n*.15
   v=(v-n*(2*v:Dot(n)))*.36
   table.insert(points,pos)
   if n.Y>.6 and v.Magnitude<7 then return points,true end
  else
   pos=goal
   table.insert(points,pos)
  end
 end
 return points,false
end
return Book
