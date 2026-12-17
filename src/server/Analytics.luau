-- Analytics (AnalyticsService): a night funnel per player, district progression and custom events.
-- Every call is skipped in Studio and pcall'd live, so analytics can never break a round.
-- Analytics.log keeps the last 200 calls (method, player, name) for tests.
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Analytics={log={},sessions={}}
local service
pcall(function() service=game:GetService("AnalyticsService") end)
Analytics.live=not Run:IsStudio() and service~=nil
local function send(name,method,p,...)
 table.insert(Analytics.log,{method,p and p.Name or "",name})
 if #Analytics.log>200 then table.remove(Analytics.log,1) end
 if not Analytics.live or not p or not p.Parent then return end
 local args=table.pack(...)
 task.spawn(function()
  pcall(function() service[method](service,p,table.unpack(args,1,args.n)) end)
 end)
end
-- Funnel "Night": 1 Round start, 2 First repair, 3 First relay, 4 Second relay, 5 Climax, 6 Boarded.
local steps={"Round start","First repair","First relay","Second relay","Climax","Boarded"}
local reached={}
function Analytics.step(p,step,fields)
 local session=Analytics.sessions[p]
 if not session then return end
 reached[p]=reached[p] or {}
 if reached[p][step] then return end
 reached[p][step]=true
 send(steps[step],"LogFunnelStepEvent",p,"Night",session,step,steps[step],fields)
end
function Analytics.stepAll(step,fields)
 for p in Analytics.sessions do Analytics.step(p,step,fields) end
end
function Analytics.event(p,name,value,fields)
 send(name,"LogCustomEvent",p,name,value or 1,fields)
end
function Analytics.roundStart(players,fields)
 table.clear(reached)
 table.clear(Analytics.sessions)
 for _,p in players do
  Analytics.sessions[p]=Http:GenerateGUID(false)
  Analytics.step(p,1,fields)
  Analytics.event(p,"Difficulty_"..tostring(fields.Difficulty),1,fields)
  if fields.Modifier~="" then Analytics.event(p,"Modifier_"..tostring(fields.Modifier),1,fields) end
 end
end
-- District progression: level = districts lit (1-3).
function Analytics.relay(p,level,name)
 send("District "..level,"LogProgressionCompleteEvent",p,"Districts",level,name)
end
-- End of a player's night: "Boarded", "Caught" (with the district count), "Lost" (bus left) or "QuitMidRound".
function Analytics.finish(p,outcome,fields)
 if not Analytics.sessions[p] then return end
 Analytics.event(p,outcome,1,fields)
 Analytics.sessions[p]=nil
 reached[p]=nil
end
return Analytics
