-- Agent B HUD layout test: lays the HUD out for several viewports (keyboard + touch) in every HUD state and checks
-- that visible panels stay on screen, never overlap each other, keep clear of the Roblox chat window (desktop) and the
-- touch jump button, and that unwrapped text fits. Viewport height excludes GuiService:GetGuiInset() (top bar).
local test=game:GetService("StudioTestService")
local sss=game:GetService("ServerScriptService")
for _,s in sss:GetChildren() do
 if s:IsA("Script") and not ({Weather=true,Events=true,ChatRange=true,Terrain=true})[s.Name] then s.Enabled=false end
end
local remote=Instance.new("RemoteEvent",game.ReplicatedStorage)
remote.Name="LayoutReport"
local stub=Instance.new("Script",sss)
stub.Source=[==[
local test=game:GetService("StudioTestService")
local Players=game:GetService("Players")
local night=game.ReplicatedStorage.Night
task.delay(180,function() test:EndTest("timeout") end)
game.ReplicatedStorage.LayoutReport.OnServerEvent:Connect(function(_,s) test:EndTest(s) end)
local token=Instance.new("Part") token.Name="Presence" token.Anchored=true token.CanCollide=false token.Transparency=1
token.Position=Vector3.new(0,-500,0) token:SetAttribute("Mode","Quiet") token.Parent=workspace
Players.CharacterAutoLoads=false
night:SetAttribute("Phase","Waiting")
local p repeat task.wait(.2) p=Players:GetPlayers()[1] until p
p:LoadCharacter()
do
 local H=require(game.ServerScriptService:WaitForChild("Hook"))
 H.waitTerrain(60)
 local town=workspace["Briar Glen"]
 local m=town:FindFirstChild("Marks") and town.Marks:FindFirstChild("PlayerSpawn")
 local base=m and m.Position or Vector3.new(0,4,150)
 local g=H.ground(base,20,60)
 p.Character:PivotTo(CFrame.new(g and g+Vector3.new(0,3,0) or base))
end
night:SetAttribute("Ends",workspace:GetServerTimeNow()+600) night:SetAttribute("Need",2) night:SetAttribute("Power",0)
p:SetAttribute("Battery",80) p:SetAttribute("Keys","Pharmacy,Church") p:SetAttribute("Walkie",true) p:SetAttribute("Noise",.4)
]==]
local client=Instance.new("LocalScript",game.StarterPlayer.StarterPlayerScripts)
client.Source=[==[
local me=game.Players.LocalPlayer
local GuiService=game:GetService("GuiService")
local TextChat=game:GetService("TextChatService")
local night=game.ReplicatedStorage:WaitForChild("Night")
local pg=me:WaitForChild("PlayerGui")
local gui=pg:WaitForChild("LastBus")
local lobby=pg:WaitForChild("LastBusLobby")
repeat task.wait(.2) until gui:GetAttribute("Rendered")
local inset=GuiService:GetGuiInset()
-- A hidden Studio window reports no top bar; model the 58px Roblox top bar so layouts are checked conservatively.
if inset.Y<1 then inset=Vector2.new(0,58) end
local cfg=TextChat:FindFirstChildOfClass("ChatWindowConfiguration")
local chatInfo=cfg and string.format("chat %s pos %s size %s",tostring(cfg.Enabled),tostring(cfg.AbsolutePosition),tostring(cfg.AbsoluteSize)) or "no chat config"
local fails,count,rects={},0,{}
local function rect(o,base) local p=o.AbsolutePosition-base.AbsolutePosition return p.X,p.Y,o.AbsoluteSize.X,o.AbsoluteSize.Y end
local function hit(a,b) return a[1]<b[1]+b[3]-1 and b[1]<a[1]+a[3]-1 and a[2]<b[2]+b[4]-1 and b[2]<a[2]+a[4]-1 end
local function check(tag,W,H,touch,full)
 local list={}
 for _,g in {gui,lobby} do
  if not g.Enabled then continue end
  local root=g.Root
  for _,o in root:GetChildren() do
   if o:IsA("GuiObject") and o:GetAttribute("Panel") and o.Visible and o.AbsoluteSize.X>0 then
    local x,y,w,h=rect(o,root)
    table.insert(list,{x,y,w,h,name=o.Name,obj=o})
   end
  end
 end
 local zones={}
 local zone=gui:GetAttribute("ChatZone")
 if not touch and typeof(zone)=="Vector2" and zone.X>0 then table.insert(zones,{0,0,zone.X,zone.Y,name="chat window"}) end
 if touch then
  local small=math.min(full.X,full.Y)<=500
  local js=small and 70 or 120
  table.insert(zones,{full.X-(small and 95 or 170),full.Y-(small and 90 or 210)-inset.Y,js,js,name="jump button"})
 end
 local names={}
 for i,a in list do
  table.insert(names,a.name)
  if a[1]<-1 or a[2]<-1 or a[1]+a[3]>W+1 or a[2]+a[4]>H+1 then table.insert(fails,tag.." "..a.name.." off-screen") end
  for j=i+1,#list do if hit(a,list[j]) then table.insert(fails,tag.." "..a.name.."×"..list[j].name) end end
  for _,z in zones do if hit(a,z) then table.insert(fails,tag.." "..a.name.."×"..z.name) end end
  for _,t in a.obj:GetDescendants() do
   if (t:IsA("TextLabel") or t:IsA("TextButton")) and t.Visible and t.Text~="" and t.TextTruncate==Enum.TextTruncate.None and not t.TextScaled then
    local shown=true local q=t
    while q and q~=a.obj do if q:IsA("GuiObject") and not q.Visible then shown=false end q=q.Parent end
    if shown and not t.TextFits then table.insert(fails,tag.." text overflow '"..t.Text.."' in "..a.name) end
   end
  end
 end
 count+=1
 local out={}
 for _,a in list do table.insert(out,{a.name,math.floor(a[1]),math.floor(a[2]),math.floor(a[3]),math.floor(a[4])}) end
 for _,z in zones do table.insert(out,{"~"..z.name,math.floor(z[1]),math.floor(z[2]),math.floor(z[3]),math.floor(z[4])}) end
 rects[tag]={W,H,out}
 return table.concat(names,"+")
end
local function setup(phase,status,extra)
 night:SetAttribute("Phase",phase)
 me:SetAttribute("Status",status)
 night:SetAttribute("Mode",extra=="keeper" and "Hunter" or "Classic")
 me:SetAttribute("Role",extra=="keeper" and "Keeper" or nil)
 gui.Root.Map.Visible=false
end
local sizes={{1920,1080,false},{1280,720,false},{1024,768,false},{844,390,true},{1024,768,true},{1280,720,true},{1920,1080,true}}
local states={
 {"night",function() setup("Night","Playing") end},
 {"map",function() setup("Night","Playing") task.wait(.15) gui.Root.Map.Visible=true end},
 {"keeper",function() setup("Night","Playing","keeper") end},
 {"spectate",function() setup("Night","Out") end},
 {"results",function() setup("Results","Waiting") end},
 {"lobby",function() setup("Lobby","Waiting") end},
 {"circle",function()
  setup("Lobby","Waiting")
  local pad=workspace["Briar Glen"].Lobby.Bays["1"]
  pad:SetAttribute("HostId",me.UserId)
  pad:SetAttribute("Count",12)
  me:SetAttribute("Bay","1")
 end},
}
local seen={}
for _,st in states do
 for _,sz in sizes do
  st[2]()
  local full=Vector2.new(sz[1],sz[2])
  local area=Vector2.new(sz[1],sz[2]-inset.Y)
  gui:SetAttribute("ForceTouch",sz[3])
  gui:SetAttribute("TestViewport",area)
  lobby:SetAttribute("TestViewport",area)
  if st[1]~="map" then gui.Toast:Fire("Find amber fuse boxes indoors. Switch on each relay.",20) end
  task.wait(.45)
  local tag=st[1].."@"..sz[1].."x"..sz[2]..(sz[3] and "T" or "K")
  local names=check(tag,area.X,area.Y,sz[3],full)
  if sz[1]==844 or (sz[1]==1920 and not sz[3]) then table.insert(seen,tag.."["..names.."]") end
 end
end
local summary=string.format("LAYOUT %d layouts, inset %s, %s | %s",count,tostring(inset),chatInfo,table.concat(seen," "))
game.ReplicatedStorage.LayoutReport:FireServer(summary.." >> "..(#fails==0 and "OK" or "FAIL "..#fails..": "..table.concat(fails,"; ",1,math.min(#fails,25))).."\nRECTS "..game:GetService("HttpService"):JSONEncode(rects))
]==]
print("B_LAYOUT",test:ExecuteMultiplayerTestAsync(1,"Briar Glen"))
