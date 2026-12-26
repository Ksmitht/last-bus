-- Rules for survivor supplies, without any Roblox services so tests\s_offline.luau can run them under Lune.
--   Cell     a spare flashlight cell; slots in by itself when the charge runs low (GrantSupply "Battery").
--   Thermos  drunk by itself when you are out of breath (GrantSupply "Stamina").
--   Flare    lit by hand: he can't take you for FlareTime s (GrantSupply "Safe").
--   Walkie   handed over at once (GrantSupply "Walkie").   Clue = where a key is.   None = nothing in there.
local Book={}
Book.Max={Cell=2,Thermos=2,Flare=2} -- pocket size per kind
Book.Grant={Cell="Battery",Thermos="Stamina",Flare="Safe",Walkie="Walkie"}
Book.FlareTime=10
Book.LowCharge=.12 -- share of a full battery that uses a Cell
Book.LowEnergy=10 -- of 100; just before Rounds marks a runner as tired
Book.Start={"Cell","Thermos","Flare","Walkie"}
Book.StartSolo={"Cell","Thermos","Flare"} -- a walkie needs someone to talk to
Book.Kinds={"Cell","Thermos","Flare","Walkie","Clue","None"}
Book.Loot={
 Drawer={Cell=34,Thermos=6,Flare=10,Walkie=8,Clue=24,None=18},
 Fridge={Cell=4,Thermos=66,Flare=2,Walkie=0,Clue=6,None=22},
 Cabinet={Cell=26,Thermos=18,Flare=24,Walkie=10,Clue=8,None=14},
}
function Book.shuffle(list,rng)
 for i=#list,2,-1 do
  local j=rng:NextInteger(1,i)
  list[i],list[j]=list[j],list[i]
 end
 return list
end
-- Deals every entry once before any repeats, so a group starts with different things.
function Book.bag(list,rng)
 local left={}
 return function()
  if #left==0 then left=Book.shuffle(table.clone(list),rng) end
  return table.remove(left)
 end
end
-- One loot kind per container, decided at the start of the night. Strong finds are capped by group size.
function Book.deal(kinds,survivors,rng)
 local room={Flare=survivors+2,Walkie=survivors>1 and math.ceil(survivors/2) or 0,Clue=4}
 local order,out={}, {}
 for i in kinds do table.insert(order,i) end
 for _,i in Book.shuffle(order,rng) do
  local odds=Book.Loot[kinds[i]] or Book.Loot.Cabinet
  local total=0
  for _,k in Book.Kinds do if (room[k] or 1)>0 then total+=odds[k] end end
  local roll=rng:NextNumber(0,total)
  local pick="None"
  for _,k in Book.Kinds do
   if (room[k] or 1)<=0 or odds[k]<=0 then continue end
   pick=k
   roll-=odds[k]
   if roll<0 then break end
  end
  if room[pick] then room[pick]-=1 end
  out[i]=pick
 end
 return out
end
return Book
