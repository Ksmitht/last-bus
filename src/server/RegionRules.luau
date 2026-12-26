-- No Instances or clock here. The server supplies the current round, geometry and RNG.
local Rules={}

Rules.events={"Blood Moon","Heavy Fog","Blackout","False Evacuation","Earthquake","Silent Night"}
Rules.seconds={["Blood Moon"]=55,["Heavy Fog"]=42,Blackout=34,["False Evacuation"]=46,Earthquake=52,["Silent Night"]=38}
Rules.opening=90
Rules.finale=45
Rules.air=72
Rules.rest=18

-- Draw without replacement. In particular, save Blood Moon for when he can actually hunt.
function Rules.draw(deck,rng,remaining,unleashed,hunter,power)
 local choices={}
 for i,name in deck do
  if name=="Blood Moon" and (hunter or not unleashed) then continue end
  if name=="Blackout" and power<1 then continue end
  if remaining>=Rules.seconds[name]+Rules.finale then table.insert(choices,i) end
 end
 if #choices==0 then return nil end
 return table.remove(deck,choices[rng:NextInteger(1,#choices)])
end

-- Only inward routes can close. Cap closures so every variant keeps a choice of entrances.
-- Authored closures take precedence over the fallback (opposite ends of sorted links).
function Rules.closures(links,map)
 local closed={}
 if #links<2 or (map~="Floodplain" and map~="Quarantine") then return closed end
 local limit=math.max(1,#links-2)
 local count=0
 for _,link in links do
  if link.closedOn==map and count<limit then
   closed[link.id]=true
   count+=1
  end
 end
 if count==0 then
  for i=1,math.max(1,math.floor(#links/3)) do
   closed[links[map=="Floodplain" and i or #links-i+1].id]=true
  end
 end
 return closed
end

return Rules
